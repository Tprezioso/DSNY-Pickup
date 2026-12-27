import Foundation

/// Whether alternate side parking (street cleaning) rules apply on a day.
public enum ParkingStatus: Sendable, Equatable {
    case inEffect
    /// Called off for a holiday or weather. Cars don't have to move for street cleaning.
    case suspended
    /// A day the rules never apply, such as a Sunday.
    case notInEffect
    /// No information, or a status this version doesn't know.
    case unknown

    public init(apiValue: String) {
        switch apiValue.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() {
        case "IN EFFECT": self = .inEffect
        case "SUSPENDED": self = .suspended
        case "NOT IN EFFECT": self = .notInEffect
        default: self = .unknown
        }
    }

    public var title: LocalizedStringResource {
        switch self {
        case .inEffect: "In Effect"
        case .suspended: "Suspended"
        case .notInEffect: "Not in Effect"
        case .unknown: "Check with 311"
        }
    }
}

/// One day of citywide alternate side parking status from the 311 calendar.
public struct ParkingDay: Sendable, Equatable, Codable, Identifiable {
    /// "yyyyMMdd", as in the API.
    public let dayID: String
    public let statusValue: String
    /// e.g. "Alternate side parking is suspended for Lunar New Year. Meters are in effect."
    public let details: String?
    /// The holiday or event as published, e.g. "Lunar New Year 2027".
    public let exceptionName: String?

    public var id: String { dayID }
    public var status: ParkingStatus { ParkingStatus(apiValue: statusValue) }
    /// The holiday or event without its year.
    public var name: String? { exceptionName?.withoutTrailingYear }

    public init(dayID: String, statusValue: String, details: String? = nil, exceptionName: String? = nil) {
        self.dayID = dayID
        self.statusValue = statusValue
        self.details = details
        self.exceptionName = exceptionName
    }
}

/// A day alternate side parking is suspended.
public struct ParkingSuspension: Sendable, Equatable, Identifiable {
    /// Start of the day.
    public let date: Date
    public let day: ParkingDay

    public var id: Date { date }
}

public extension ServiceCalendar {
    func parkingDay(for date: Date, calendar: Calendar = .current) -> ParkingDay? {
        let id = Self.dayID(for: date, calendar: calendar)
        return parking.first { $0.dayID == id }
    }

    /// Suspended days in the next `days` days, starting with today, soonest first.
    func parkingSuspensions(from now: Date = .now, days: Int = ServiceCalendarService.lookaheadDays + 1, calendar: Calendar = .current) -> [ParkingSuspension] {
        let start = calendar.startOfDay(for: now)
        return (0..<days).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start),
                  let day = parkingDay(for: date, calendar: calendar), day.status == .suspended else { return nil }
            return ParkingSuspension(date: date, day: day)
        }
    }
}
