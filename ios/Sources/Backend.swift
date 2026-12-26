import FirebaseAuth
import FirebaseFirestore
import FirebaseRemoteConfig
import Foundation

/// The same Firestore documents the Android app reads and writes. Content in the bundle
/// keeps the app usable when a request fails.
enum Backend {
    static var db: Firestore { Firestore.firestore() }
    static var uid: String? { Auth.auth().currentUser?.uid }

    static let seedExams: [SeedExam] = bundled("exams_bank", as: [SeedExam].self) ?? []
    static let seedWords: [Word] = bundled("words_bank", as: [Word].self) ?? []

    static func configureRemote() {
        let remote = RemoteConfig.remoteConfig()
        remote.setDefaults(["interstitial_ad_enabled": true as NSObject])
        remote.fetchAndActivate()
    }

    static var interstitialEnabled: Bool {
        RemoteConfig.remoteConfig().configValue(forKey: "interstitial_ad_enabled").boolValue
    }

    // MARK: Translation

    /// Looks in the shared per-language cache first; translates and stores it once otherwise.
    static func translated(_ text: String, from: String, cache: String, id: String,
                           field: String, document: @escaping (String) -> [String: Any]) async -> String {
        let lang = deviceLanguage
        guard lang != from, !text.isEmpty else { return text }
        let ref = db.collection(cache).document(lang).collection("items").document(id)
        if let cached = try? await ref.getDocument().data()?[field] as? String, !cached.isEmpty {
            return cached
        }
        guard let result = await translate(text, pair: "\(from)|\(lang)") else { return text }
        try? await ref.setData(document(result))
        return result
    }

    private static func translate(_ text: String, pair: String) async -> String? {
        var components = URLComponents(string: "https://api.mymemory.translated.net/get")!
        components.queryItems = [.init(name: "q", value: text), .init(name: "langpair", value: pair)]
        guard text.count <= 500, let url = components.url,
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (json["responseStatus"] as? Int) == 200,
              let body = json["responseData"] as? [String: Any],
              let result = body["translatedText"] as? String, !result.isEmpty else { return nil }
        return result
    }

    // MARK: Content

    static func exams() async -> [Exam] {
        var list: [Exam] = []
        if let snapshot = try? await db.collection("exams").getDocuments() {
            list = snapshot.documents.map { doc in
                let d = doc.data()
                let seed = seedExams.first { $0.id == doc.documentID }
                return Exam(id: doc.documentID,
                            title: d["title"] as? String ?? seed?.title ?? doc.documentID,
                            totalQuestions: d["totalQuestions"] as? Int ?? seed?.questions.count ?? 0,
                            durationMinutes: d["durationMinutes"] as? Int ?? 15,
                            examType: d["examType"] as? String ?? seed?.examType ?? "ALL",
                            levelBadge: d["levelBadge"] as? String ?? seed?.levelBadge ?? "B2",
                            difficulty: d["difficulty"] as? String ?? seed?.difficulty ?? "Medium")
            }
        }
        let known = Set(list.map(\.id))
        list += seedExams.filter { !known.contains($0.id) }.map(\.exam)
        // Newest "Exam of the Day" first, then the fixed bank.
        let daily = list.filter { $0.id.hasPrefix("exam-daily") }.sorted { $0.id > $1.id }
        return await withTranslatedTitles(Array(daily.prefix(7)) + list.filter { !$0.id.hasPrefix("exam-daily") })
    }

    private static func withTranslatedTitles(_ exams: [Exam]) async -> [Exam] {
        let lang = deviceLanguage
        guard lang != "tr" else { return exams }
        let cache = db.collection("exam_titles").document(lang).collection("items")
        var titles: [String: String] = [:]
        if let snapshot = try? await cache.getDocuments() {
            for doc in snapshot.documents { titles[doc.documentID] = doc.data()["title"] as? String }
        }
        var result = exams
        for i in result.indices {
            let id = result[i].id
            if let title = titles[id] {
                result[i].title = title
            } else if let title = await translate(result[i].title, pair: "tr|\(lang)") {
                result[i].title = title
                try? await cache.document(id).setData(["title": title])
            }
        }
        return result
    }

    static func questions(examId: String) async -> [Question] {
        let pool = seedExams.flatMap(\.questions)
        if examId == "MICRO" { return Array(pool.shuffled().prefix(8)) }
        if examId == "MISTAKES" { return await mistakes() }
        if let seed = seedExams.first(where: { $0.id == examId }) { return seed.questions }
        guard let snapshot = try? await db.collection("exams").document(examId).collection("questions").getDocuments()
        else { return [] }
        return snapshot.documents.compactMap { question($0.documentID, $0.data()) }
    }

    private static func question(_ id: String, _ d: [String: Any]) -> Question? {
        guard let text = d["text"] as? String, let options = d["options"] as? [String] else { return nil }
        return Question(id: d["id"] as? String ?? id, text: text, options: options,
                        correctOptionIndex: d["correctOptionIndex"] as? Int ?? 0,
                        explanation: d["explanation"] as? String)
    }

    static func extraWords() async -> [Word] {
        guard let snapshot = try? await db.collection("word_bank").getDocuments() else { return [] }
        let known = Set(seedWords.map(\.id))
        let names = Set(seedWords.map { $0.englishWord.lowercased() })
        return snapshot.documents.compactMap { doc in
            let d = doc.data()
            guard let word = d["englishWord"] as? String, !known.contains(doc.documentID),
                  !names.contains(word.lowercased()) else { return nil }
            return Word(id: doc.documentID, englishWord: word, turkishMeaning: nil,
                        exampleSentence: d["exampleSentence"] as? String, targetExam: d["targetExam"] as? String)
        }
    }

    static func meaning(of word: Word) async -> String? {
        let lang = deviceLanguage
        if lang == "en" { return nil }
        if lang == "tr", let meaning = word.turkishMeaning, !meaning.isEmpty { return meaning }
        let result = await translated(word.englishWord, from: "en", cache: "words", id: word.id,
                                      field: "turkishMeaning") { meaning in
            ["id": word.id, "englishWord": word.englishWord, "turkishMeaning": meaning,
             "exampleSentence": word.exampleSentence ?? "", "targetExam": word.targetExam ?? "ALL",
             "isLearned": false]
        }
        return result == word.englishWord ? nil : result
    }

    static func grammar() async -> [GrammarTopic] {
        var list = bundled("grammar", as: [GrammarTopic].self) ?? []
        if let snapshot = try? await db.collection("grammar_topics").getDocuments() {
            let known = Set(list.map(\.id))
            list += snapshot.documents.compactMap { doc in
                let d = doc.data()
                guard !known.contains(doc.documentID), let title = d["title"] as? String,
                      let explanation = d["explanation"] as? String else { return nil }
                return GrammarTopic(id: doc.documentID, title: title, explanation: explanation,
                                    exampleSentence: d["exampleSentence"] as? String)
            }
        }
        return list.sorted { (Int($0.id) ?? .max) < (Int($1.id) ?? .max) }
    }

    static func explanation(of topic: GrammarTopic) async -> String {
        await translated(topic.explanation, from: "tr", cache: "grammar_explanations", id: topic.id,
                         field: "explanation") { text in
            ["id": topic.id, "title": topic.title, "explanation": text,
             "exampleSentence": topic.exampleSentence ?? ""]
        }
    }

    static func passages() async -> [ReadingPassage] {
        var list = bundled("reading", as: [ReadingPassage].self) ?? []
        if let snapshot = try? await db.collection("reading_passages").getDocuments() {
            let known = Set(list.map(\.id))
            list += snapshot.documents.compactMap { doc in
                let d = doc.data()
                guard !known.contains(doc.documentID), let title = d["title"] as? String,
                      let body = d["bodyText"] as? String else { return nil }
                return ReadingPassage(id: doc.documentID, title: title, bodyText: body)
            }
        }
        return list
    }

    // MARK: User data

    static var username: String {
        guard let user = Auth.auth().currentUser, !user.isAnonymous else { return L("guest_name") }
        let words = (user.displayName ?? "").split(separator: " ")
        if let first = words.first {
            return words.count > 1 ? "\(first) \(words[words.count - 1].prefix(1))." : String(first)
        }
        guard let email = user.email, !email.hasSuffix("@privaterelay.appleid.com") else {
            return "Learner \(user.uid.prefix(4))"
        }
        return "\(email.prefix(3))***"
    }

    private static func userDoc(_ uid: String) -> DocumentReference { db.collection("users").document(uid) }

    /// Exam id to score.
    static func attempts() async -> [(id: String, score: Int, date: Double)] {
        guard let uid, let snapshot = try? await userDoc(uid).collection("examAttempts").getDocuments() else { return [] }
        return snapshot.documents.map {
            ($0.documentID, $0.data()["score"] as? Int ?? 0, ($0.data()["completedAt"] as? NSNumber)?.doubleValue ?? 0)
        }.sorted { $0.date < $1.date }
    }

    private static var now: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
    private static let day: Int64 = 86_400_000

    static func mistakes() async -> [Question] {
        guard let uid, let snapshot = try? await userDoc(uid).collection("mistakes").getDocuments() else { return [] }
        let due = snapshot.documents
            .map { ($0, ($0.data()["nextReviewAt"] as? NSNumber)?.int64Value ?? 0) }
            .filter { $0.1 <= now }
            .sorted { $0.1 < $1.1 }
        return due.compactMap { question($0.0.documentID, $0.0.data()) }
    }

    // Writes are not awaited: Firestore queues them, so finishing an exam offline still works.
    static func submit(examId: String, title: String, score: Int, mistakes: [Question]) {
        guard let uid else { return }
        userDoc(uid).collection("examAttempts").document(examId).setData(
            ["examId": examId, "examTitle": title, "score": score, "completedAt": now])
        userDoc(uid).setData(
            ["id": uid, "username": username, "totalScore": FieldValue.increment(Int64(score))], merge: true)
        for q in mistakes where !q.id.isEmpty {
            userDoc(uid).collection("mistakes").document(q.id).setData(
                ["id": q.id, "text": q.text, "options": q.options, "correctOptionIndex": q.correctOptionIndex,
                 "explanation": q.explanation ?? "", "correctStreak": 0, "nextReviewAt": now + day,
                 "wrongCount": FieldValue.increment(Int64(1))], merge: true)
        }
        recordActivity()
    }

    static func review(questionId: String, correct: Bool) async {
        guard let uid else { return }
        let ref = userDoc(uid).collection("mistakes").document(questionId)
        if !correct {
            ref.setData(["correctStreak": 0, "nextReviewAt": now + day,
                         "wrongCount": FieldValue.increment(Int64(1))], merge: true, completion: nil)
            return
        }
        let data = try? await ref.getDocument().data()
        let streak = data?["correctStreak"] as? Int ?? 0
        if streak + 1 >= 2 {
            ref.delete(completion: nil)
        } else {
            ref.setData(["correctStreak": streak + 1, "nextReviewAt": now + 3 * day], merge: true, completion: nil)
        }
    }

    private static func utcDay(_ offset: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date().addingTimeInterval(Double(offset) * 86_400))
    }

    static func recordActivity() {
        guard let uid else { return }
        let ref = userDoc(uid)
        ref.getDocument { snapshot, _ in
            let d = snapshot?.data()
            let last = d?["lastActiveDate"] as? String
            if last == utcDay(0) { return }
            let current = last == utcDay(-1) ? (d?["currentStreak"] as? Int ?? 0) + 1 : 1
            ref.setData(["lastActiveDate": utcDay(0), "currentStreak": current,
                         "longestStreak": max(d?["longestStreak"] as? Int ?? 0, current)], merge: true)
        }
    }

    static func streak() async -> (current: Int, longest: Int) {
        guard let uid, let d = try? await userDoc(uid).getDocument().data() else { return (0, 0) }
        let last = d["lastActiveDate"] as? String
        let alive = last == utcDay(0) || last == utcDay(-1)
        return (alive ? d["currentStreak"] as? Int ?? 0 : 0, d["longestStreak"] as? Int ?? 0)
    }

    static func leaders() async throws -> [Leader] {
        let snapshot = try await db.collection("users").order(by: "totalScore", descending: true).limit(to: 50).getDocuments()
        return snapshot.documents.map {
            let name = $0.data()["username"] as? String ?? ""
            return Leader(id: $0.documentID, username: name.isEmpty ? L("guest_name") : name,
                          totalScore: $0.data()["totalScore"] as? Int ?? 0)
        }
    }

    static func deleteAccount() async throws {
        guard let user = Auth.auth().currentUser else { return }
        // Firebase refuses to delete a stale login; find that out before removing any data.
        if let last = user.metadata.lastSignInDate, !user.isAnonymous, !AppleAccount.isLinked(user), Date().timeIntervalSince(last) > 240 {
            throw NSError(domain: "account", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: L("account_delete_reauth_required")])
        }
        // Apple users confirm with Apple again, which also lets us revoke the app's access.
        if AppleAccount.isLinked(user) { try await AppleAccount.confirmAndRevoke(user) }
        let doc = userDoc(user.uid)
        for name in ["examAttempts", "mistakes"] {
            if let snapshot = try? await doc.collection(name).getDocuments() {
                for item in snapshot.documents { try? await item.reference.delete() }
            }
        }
        try? await doc.delete()
        try await user.delete()
    }
}
