import Foundation

/// Decides when to ask for an App Store rating: only people who've relied on reminders for a while,
/// and rarely. Pure, so it's unit tested; the app stores the values and shows the prompt.
public enum ReviewPolicy {
    static let minimumReminderDays = 14
    static let minimumActiveDays = 4
    static let minimumDaysBetweenPrompts = 120

    /// - Parameters:
    ///   - oldestReminderAddress: When the oldest address that has reminders on was saved; `nil` if none.
    ///   - activeDays: Distinct days the app has been opened.
    ///   - lastPrompt: When the app last asked, if ever.
    public static func shouldAsk(oldestReminderAddress: Date?, activeDays: Int, lastPrompt: Date?, now: Date = .now) -> Bool {
        guard let oldestReminderAddress, activeDays >= minimumActiveDays,
              days(from: oldestReminderAddress, to: now) >= minimumReminderDays else { return false }
        guard let lastPrompt else { return true }
        return days(from: lastPrompt, to: now) >= minimumDaysBetweenPrompts
    }

    private static func days(from start: Date, to end: Date) -> Int {
        Int(end.timeIntervalSince(start) / 86_400)
    }
}
