import SwiftUI

struct GrammarView: View {
    @State private var topics: [GrammarTopic] = []

    var body: some View {
        List(topics) { topic in
            NavigationLink(topic.title) { GrammarDetail(topic: topic) }
        }
        .overlay { if topics.isEmpty { ProgressView() } }
        .navigationTitle(L("topic_grammar"))
        .task { topics = await Backend.grammar() }
    }
}

private struct GrammarDetail: View {
    let topic: GrammarTopic
    @State private var explanation: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(topic.title).font(.title2.bold())
                if let explanation { Text(explanation).card() } else { ProgressView() }
                if let example = topic.exampleSentence, !example.isEmpty {
                    Text(example).italic().card()
                    Button { Speaker.say(example) } label: { Image(systemName: "speaker.wave.2.fill") }
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .task {
            explanation = await Backend.explanation(of: topic)
        }
    }
}

struct ReadingView: View {
    @State private var passages: [ReadingPassage] = []

    var body: some View {
        List(passages) { passage in
            NavigationLink(passage.title) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(passage.title).font(.system(.title2, design: .serif).bold())
                        Text(passage.bodyText).font(.system(.body, design: .serif)).lineSpacing(6)
                            .textSelection(.enabled)
                    }
                    .padding(20)
                }
            }
        }
        .overlay { if passages.isEmpty { ProgressView() } }
        .navigationTitle(L("topic_reading"))
        .task { passages = await Backend.passages() }
    }
}
