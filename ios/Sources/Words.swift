import AVFoundation
import SwiftUI

enum Speaker {
    private static let synth = AVSpeechSynthesizer()

    static func say(_ text: String) {
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .duckOthers)
        synth.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        synth.speak(utterance)
    }
}

struct FilterBar: View {
    @Binding var selection: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("ALL", L("chip_all_exams"))
                ForEach(ExamType.all) { chip($0.code, "\($0.flag) \($0.name)") }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
    }

    private func chip(_ code: String, _ label: String) -> some View {
        Button(label) { selection = code }
            .font(.footnote.bold())
            .padding(.horizontal, 12).padding(.vertical, 7)
            .foregroundStyle(selection == code ? Color.white : Color.primary)
            .background(selection == code ? Color(red: 0.11, green: 0.31, blue: 0.85) : Theme.card, in: Capsule())
            .buttonStyle(.plain)
    }
}

struct WordsView: View {
    @EnvironmentObject var store: Store
    @State private var words = Backend.seedWords
    @State private var filter = "ALL"

    private var visible: [Word] {
        words.filter { !store.learned.contains($0.id) && (filter == "ALL" || $0.targetExam == filter || $0.targetExam == "ALL") }
    }

    var body: some View {
        VStack(spacing: 0) {
            FilterBar(selection: $filter)
            List {
                NavigationLink {
                    FlashcardsView()
                } label: {
                    Label(L("flash_title"), systemImage: "rectangle.on.rectangle.angled").font(.headline)
                }
                if visible.isEmpty {
                    Text(L("vocabulary_empty_subtitle")).foregroundStyle(.secondary)
                }
                ForEach(visible) { word in
                    WordRow(word: word)
                        .swipeActions {
                            Button(L("vocab_learned_action")) {
                                store.learned.insert(word.id)
                                Backend.recordActivity()
                            }
                            .tint(Theme.emerald)
                        }
                }
            }
        }
        .background(Theme.background)
        .navigationTitle(L("nav_words"))
        .onAppear { filter = store.targetExam }
        .task {
            let extra = await Backend.extraWords()
            words = Backend.seedWords + extra
        }
    }
}

private struct WordRow: View {
    let word: Word
    @State private var meaning: String?
    @State private var open = false

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(word.englishWord).font(.headline)
                if open {
                    if let meaning { Text(meaning).foregroundStyle(Theme.primary) }
                    Text(word.exampleSentence ?? "").font(.subheadline).italic().foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button { Speaker.say(word.englishWord) } label: { Image(systemName: "speaker.wave.2.fill") }
                .buttonStyle(.borderless)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation { open.toggle() }
            if open && meaning == nil { Task { meaning = await Backend.meaning(of: word) } }
        }
    }
}

struct FlashcardsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var deck: [Word] = []
    @State private var index = 0
    @State private var flipped = false
    @State private var angle = 0.0
    @State private var meaning: String?

    var body: some View {
        VStack(spacing: 16) {
            if deck.indices.contains(index) {
                let word = deck[index]
                HStack {
                    Text(L("home_cards", store.reviewedToday, store.dailyGoal))
                    Spacer()
                    Text("\(index + 1) / \(deck.count)")
                }
                .font(.footnote.bold()).foregroundStyle(.secondary)
                ProgressView(value: Double(index + 1), total: Double(deck.count))
                VStack(spacing: 16) {
                    Text(L("flash_stage", max(1, store.box(word.id)))).font(.caption).foregroundStyle(.secondary)
                    Text(word.englishWord).font(.system(size: 38, weight: .bold, design: .serif))
                        .multilineTextAlignment(.center).minimumScaleFactor(0.5)
                    if flipped {
                        if let meaning { Text(meaning).font(.title3).foregroundStyle(Theme.primary) }
                        Text(word.exampleSentence ?? "").italic().multilineTextAlignment(.center)
                    } else {
                        Text(L("flash_tap")).font(.footnote).foregroundStyle(.secondary)
                    }
                    Button { Speaker.say(word.englishWord) } label: {
                        Image(systemName: "speaker.wave.2.circle.fill").font(.system(size: 40))
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
                .rotation3DEffect(.degrees(angle), axis: (0, 1, 0))
                .onTapGesture(perform: flip)
                HStack(spacing: 10) {
                    rate(L("flash_hard"), .red, easy: false, requeue: 2)
                    rate(L("flash_review"), Theme.amber, easy: false, requeue: 5)
                    rate(L("flash_easy"), Theme.emerald, easy: true, requeue: 0)
                }
            } else if !deck.isEmpty {
                Text("🎉").font(.system(size: 70))
                Text(L("flash_done")).font(.title2.bold())
                Button(L("common_close")) { dismiss() }.buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        .background(Theme.background)
        .navigationTitle(L("flash_title"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard deck.isEmpty else { return }
            let all = Backend.seedWords
            let mine = all.filter { store.targetExam == "ALL" || $0.targetExam == store.targetExam }
            deck = (mine.isEmpty ? all : mine).shuffled().sorted { store.box($0.id) < store.box($1.id) }
        }
    }

    private func flip() {
        withAnimation(.easeIn(duration: 0.14)) { angle = 90 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            flipped.toggle()
            angle = -90
            withAnimation(.easeOut(duration: 0.16)) { angle = 0 }
        }
        guard meaning == nil, deck.indices.contains(index) else { return }
        let word = deck[index]
        Task {
            let result = await Backend.meaning(of: word)
            if deck.indices.contains(index), deck[index].id == word.id { meaning = result }
        }
    }

    private func rate(_ title: String, _ color: Color, easy: Bool, requeue: Int) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            let current = deck[index]
            store.recordReview(current.id, easy: easy)
            if requeue > 0 && index + requeue < deck.count { deck.insert(current, at: index + requeue) }
            flipped = false
            meaning = nil
            index += 1
        } label: {
            Text(title).bold().frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent).controlSize(.large).tint(color)
    }
}
