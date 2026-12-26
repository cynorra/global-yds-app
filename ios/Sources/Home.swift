import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                quota
                Text(L("home_select_target_exam")).font(.headline)
                Text(L("home_select_target_exam_desc")).font(.subheadline).foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(ExamType.all) { type in
                            Button {
                                store.targetExam = store.targetExam == type.code ? "ALL" : type.code
                            } label: {
                                VStack(spacing: 6) {
                                    Text(type.flag).font(.title)
                                    Text(type.name).font(.caption.bold())
                                }
                                .frame(width: 100, height: 84)
                                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14)
                                    .stroke(Theme.primary, lineWidth: store.targetExam == type.code ? 2 : 0))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2)
                }
                Text(L("home_study_areas")).font(.headline)
                LazyVGrid(columns: columns, spacing: 12) {
                    tile(L("flash_title"), "rectangle.on.rectangle.angled", .purple) { FlashcardsView() }
                    tile(L("topic_grammar"), "text.badge.checkmark", Theme.emerald) { GrammarView() }
                    tile(L("topic_reading"), "doc.text", Theme.amber) { ReadingView() }
                    tile(L("topic_mock_exam"), "timer", Theme.primary) { ExamsView() }
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle(L("nav_discover"))
    }

    private var quota: some View {
        let left = max(0, store.dailyGoal - store.reviewedToday)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("home_quota")).font(.headline)
                Spacer()
                Text("🔥 " + L("home_streak", store.streak)).font(.subheadline.bold())
            }
            Text(L("home_cards", store.reviewedToday, store.dailyGoal)).font(.largeTitle.bold())
            ProgressView(value: Double(min(store.reviewedToday, store.dailyGoal)), total: Double(store.dailyGoal))
                .tint(.white)
            Text(left == 0 ? L("home_quota_done") : L("home_quota_left", left)).font(.footnote)
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.navy, in: RoundedRectangle(cornerRadius: 20))
    }

    private func tile<Destination: View>(_ title: String, _ icon: String, _ color: Color,
                                         @ViewBuilder to destination: @escaping () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon).font(.title2).foregroundStyle(color)
                Text(title).font(.subheadline.bold()).foregroundStyle(.primary)
            }
            .card()
        }
        .buttonStyle(.plain)
    }
}
