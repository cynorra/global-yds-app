import StoreKit
import SwiftUI

private struct ExamStart: Identifiable {
    let id: String
    let title: String
    let minutes: Int
}

struct ExamsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ads: Ads
    @State private var exams: [Exam] = []
    @State private var scores: [String: Int] = [:]
    @State private var mistakeCount = 0
    @State private var filter = "ALL"
    @State private var start: ExamStart?
    @State private var loading = true

    private var visible: [Exam] {
        exams.filter { filter == "ALL" || $0.examType == filter }
    }

    var body: some View {
        VStack(spacing: 0) {
            FilterBar(selection: $filter)
            List {
                Section {
                    Button {
                        start = ExamStart(id: "MICRO", title: L("micro_exam_title"), minutes: 6)
                    } label: {
                        row("bolt.fill", Theme.amber, L("micro_exam_title"), L("micro_exam_desc"))
                    }
                    if mistakeCount > 0 {
                        Button {
                            start = ExamStart(id: "MISTAKES", title: L("mistakes_box_title"), minutes: 15)
                        } label: {
                            row("tray.full.fill", .red, L("mistakes_box_title"), L("mistakes_box_desc", mistakeCount))
                        }
                    }
                }
                Section {
                    if loading { ProgressView().frame(maxWidth: .infinity) }
                    if !loading && visible.isEmpty { Text(L("exam_no_exams")).foregroundStyle(.secondary) }
                    ForEach(visible) { exam in
                        Button {
                            start = ExamStart(id: exam.id, title: exam.title, minutes: exam.durationMinutes)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(exam.title).font(.headline)
                                    Text("\(L("exam_questions", exam.totalQuestions)) · \(L("exam_minutes", exam.durationMinutes)) · \(exam.levelBadge)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if let score = scores[exam.id] {
                                    Text("\(score)%").font(.subheadline.bold())
                                        .foregroundStyle(score >= 60 ? Theme.emerald : Theme.amber)
                                }
                            }
                        }
                    }
                }
            }
            .foregroundStyle(.primary)
        }
        .background(Theme.background)
        .navigationTitle(L("nav_exams"))
        .onAppear { filter = store.targetExam }
        .task { await load() }
        .fullScreenCover(item: $start, onDismiss: { Task { await load() } }) { item in
            ExamTakingView(examId: item.id, title: item.title, minutes: item.minutes)
                .environmentObject(ads)
        }
    }

    private func row(_ icon: String, _ color: Color, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title2).foregroundStyle(color).frame(width: 30)
            VStack(alignment: .leading) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func load() async {
        async let list = Backend.exams()
        async let attempts = Backend.attempts()
        async let mistakes = Backend.mistakes()
        scores = Dictionary(await attempts.map { ($0.id, $0.score) }, uniquingKeysWith: { _, new in new })
        mistakeCount = await mistakes.count
        exams = await list
        loading = false
    }
}

struct ExamTakingView: View {
    let examId: String
    let title: String
    let minutes: Int

    @EnvironmentObject var ads: Ads
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var answers: [Int: Int] = [:]
    @State private var remaining = 0
    @State private var deadline: Date?
    @State private var score: Int?
    @State private var failed = false
    @State private var confirmQuit = false

    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            Group {
                if let score {
                    results(score)
                } else if questions.indices.contains(index) {
                    quiz(questions[index])
                } else if failed {
                    Text(L("error_generic_subtitle")).multilineTextAlignment(.center).padding()
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if score == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L("common_close")) {
                            if answers.isEmpty { dismiss() } else { confirmQuit = true }
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                            .font(.body.monospacedDigit().bold())
                            .foregroundStyle(remaining <= 10 ? Color.red : Theme.primary)
                    }
                }
            }
            .confirmationDialog(L("exam_quit"), isPresented: $confirmQuit, titleVisibility: .visible) {
                Button(L("exam_quit_confirm"), role: .destructive) { dismiss() }
            }
        }
        .task {
            ads.preload()
            questions = await Backend.questions(examId: examId)
            if questions.isEmpty { failed = true; return }
            remaining = minutes * 60
            deadline = Date().addingTimeInterval(Double(remaining))
        }
        // Counting from a deadline stays right after the app was in the background.
        .onReceive(timer) { now in
            guard let deadline, score == nil else { return }
            remaining = max(0, Int(deadline.timeIntervalSince(now).rounded()))
            if remaining == 0 { finish() }
        }
    }

    private func quiz(_ question: Question) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                Text(L("exam_question_counter", index + 1, questions.count)).font(.footnote.bold())
                    .foregroundStyle(.secondary)
                ProgressView(value: Double(index + 1), total: Double(questions.count))
                Text(question.text).font(.title3.weight(.semibold)).card()
                ForEach(question.options.indices, id: \.self) { i in
                    let chosen = answers[index] == i
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        answers[index] = i
                    } label: {
                        HStack(alignment: .top) {
                            Text(String(UnicodeScalar(UInt8(65 + i)))).bold()
                            Text(question.options[i]).multilineTextAlignment(.leading)
                            Spacer()
                        }
                        .padding(14)
                        .foregroundStyle(chosen ? Color.white : Color.primary)
                        .background(chosen ? Color(red: 0.11, green: 0.31, blue: 0.85) : Theme.card,
                                    in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    if index + 1 < questions.count { index += 1 } else { finish() }
                } label: {
                    Text(index + 1 < questions.count ? L("exam_next") : L("exam_finish")).bold()
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(answers[index] == nil)
            }
            .padding(16)
        }
    }

    private func finish() {
        guard score == nil, !questions.isEmpty else { return }
        let wrong = questions.indices.filter { answers[$0] != questions[$0].correctOptionIndex }.map { questions[$0] }
        let percent = (questions.count - wrong.count) * 100 / questions.count
        score = percent
        if examId == "MISTAKES" {
            let all = questions
            let chosen = answers
            Task {
                for i in all.indices {
                    await Backend.review(questionId: all[i].id, correct: chosen[i] == all[i].correctOptionIndex)
                }
                Backend.recordActivity()
            }
        } else {
            // Micro exams get their own id so they add up in the history.
            let id = examId == "MICRO" ? "micro-\(Int(Date().timeIntervalSince1970))" : examId
            Backend.submit(examId: id, title: title, score: percent, mistakes: wrong)
        }
        if percent >= 60 { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }

    private func results(_ percent: Int) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 8) {
                    Text(percent >= 60 ? "🎉" : "💪").font(.system(size: 60))
                    Text(L("exam_result_label")).foregroundStyle(.secondary)
                    Text("\(percent)%").font(.system(size: 56, weight: .bold, design: .rounded))
                        .foregroundStyle(percent >= 60 ? Theme.emerald : Theme.amber)
                    ShareLink(item: L("exam_share_score") + ": \(title) — \(percent)%") {
                        Label(L("exam_share_score"), systemImage: "square.and.arrow.up")
                    }
                }
                .frame(maxWidth: .infinity)
                ForEach(questions.indices, id: \.self) { i in
                    let q = questions[i]
                    let right = answers[i] == q.correctOptionIndex
                    VStack(alignment: .leading, spacing: 6) {
                        Label(q.text, systemImage: right ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(right ? Theme.emerald : Color.red)
                        Text(L("result_your_answer", answers[i].flatMap { option(q, $0) } ?? L("result_blank")))
                        if !right { Text(L("result_correct_answer", option(q, q.correctOptionIndex) ?? "")) }
                        if let why = q.explanation, !why.isEmpty {
                            Text(L("result_explanation", why)).foregroundStyle(.secondary)
                        }
                    }
                    .font(.footnote)
                    .card()
                }
                Button {
                    ads.showInterstitial {
                        if percent >= 60 { requestReview() }
                        dismiss()
                    }
                } label: {
                    Text(L("common_close")).bold().frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
            }
            .padding(16)
        }
    }

    private func option(_ q: Question, _ i: Int) -> String? {
        q.options.indices.contains(i) ? q.options[i] : nil
    }
}
