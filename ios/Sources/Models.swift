import Foundation

func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }
func L(_ key: String, _ args: CVarArg...) -> String {
    String(format: NSLocalizedString(key, comment: ""), arguments: args)
}

var deviceLanguage: String { Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "en" }

struct Question: Codable, Hashable, Identifiable {
    var id: String
    var text: String
    var options: [String]
    var correctOptionIndex: Int
    var explanation: String?
}

struct Exam: Identifiable, Hashable {
    var id: String
    var title: String
    var totalQuestions: Int
    var durationMinutes: Int
    var examType: String
    var levelBadge: String
    var difficulty: String
}

struct SeedExam: Codable {
    var id: String
    var title: String
    var durationMinutes: Int?
    var examType: String?
    var levelBadge: String?
    var difficulty: String?
    var questions: [Question]

    var exam: Exam {
        Exam(id: id, title: title, totalQuestions: questions.count, durationMinutes: durationMinutes ?? 15,
             examType: examType ?? "ALL", levelBadge: levelBadge ?? "B2", difficulty: difficulty ?? "Medium")
    }
}

struct Word: Codable, Identifiable, Hashable {
    var id: String
    var englishWord: String
    var turkishMeaning: String?
    var exampleSentence: String?
    var targetExam: String?
}

struct GrammarTopic: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var explanation: String
    var exampleSentence: String?
}

struct ReadingPassage: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var bodyText: String
}

struct Leader: Identifiable {
    var id: String
    var username: String
    var totalScore: Int
}

struct ExamType: Identifiable, Hashable {
    let code: String
    let name: String
    let flag: String
    var id: String { code }

    static let all: [ExamType] = [
        .init(code: "IELTS", name: "IELTS", flag: "🇬🇧"), .init(code: "TOEFL", name: "TOEFL iBT", flag: "🇺🇸"),
        .init(code: "PTE", name: "PTE Academic", flag: "⚡"), .init(code: "TOEIC", name: "TOEIC", flag: "🇯🇵"),
        .init(code: "CAMBRIDGE", name: "Cambridge", flag: "🇪🇺"), .init(code: "SAT", name: "SAT / ACT", flag: "🎓"),
        .init(code: "DET", name: "Duolingo Test", flag: "🦉"), .init(code: "EIKEN", name: "EIKEN", flag: "🌸"),
        .init(code: "GRE", name: "GRE / GMAT", flag: "🏛️"), .init(code: "YDS", name: "YDS / YÖKDİL", flag: "🇹🇷"),
    ]
}

func bundled<T: Decodable>(_ name: String, as type: T.Type) -> T? {
    guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
          let data = try? Data(contentsOf: url) else { return nil }
    return try? JSONDecoder().decode(T.self, from: data)
}
