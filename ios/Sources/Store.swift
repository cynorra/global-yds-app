import SwiftUI

/// Everything that stays on the device.
final class Store: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var onboarded: Bool { didSet { defaults.set(onboarded, forKey: "onboarded") } }
    @Published var targetExam: String { didSet { defaults.set(targetExam, forKey: "targetExam") } }
    @Published var theme: String { didSet { defaults.set(theme, forKey: "theme") } }
    @Published var learned: Set<String> { didSet { defaults.set(Array(learned), forKey: "learned") } }
    @Published private(set) var reviewedToday = 0
    @Published private(set) var streak = 0
    @Published private var boxes: [String: Int]

    let dailyGoal = 15

    init() {
        onboarded = defaults.bool(forKey: "onboarded")
        targetExam = defaults.string(forKey: "targetExam") ?? "ALL"
        theme = defaults.string(forKey: "theme") ?? "system"
        learned = Set(defaults.stringArray(forKey: "learned") ?? [])
        boxes = defaults.dictionary(forKey: "srsBoxes") as? [String: Int] ?? [:]
        refreshDay()
    }

    var colorScheme: ColorScheme? {
        theme == "light" ? .light : theme == "dark" ? .dark : nil
    }

    private static func day(_ offset: Int = 0) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date())
    }

    func refreshDay() {
        let last = defaults.string(forKey: "reviewDay")
        reviewedToday = last == Self.day() ? defaults.integer(forKey: "reviewCount") : 0
        streak = last == Self.day() || last == Self.day(-1) ? defaults.integer(forKey: "reviewStreak") : 0
    }

    func box(_ id: String) -> Int { boxes[id] ?? 0 }

    func recordReview(_ id: String, easy: Bool) {
        refreshDay()
        if defaults.string(forKey: "reviewDay") != Self.day() {
            streak += 1
            defaults.set(Self.day(), forKey: "reviewDay")
        }
        reviewedToday += 1
        boxes[id] = easy ? min(box(id) + 1, 5) : 1
        defaults.set(reviewedToday, forKey: "reviewCount")
        defaults.set(streak, forKey: "reviewStreak")
        defaults.set(boxes, forKey: "srsBoxes")
    }
}
