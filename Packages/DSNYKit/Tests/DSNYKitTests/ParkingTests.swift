import Foundation
import Testing
@testable import DSNYKit

@Suite("Alternate side parking")
struct ParkingTests {
    let calendar = Calendar.newYork
    let newYear = ParkingDay(
        dayID: "20270101", statusValue: "SUSPENDED",
        details: "Alternate side parking and meters are suspended for New Year's Day.", exceptionName: "New Year's Day 2027"
    )

    func service(_ days: [ParkingDay]) -> ServiceCalendar { ServiceCalendar(days: [], parking: days) }

    @Test("Parses parking alongside collections")
    func parsing() throws {
        let service = try ServiceCalendarService.parse(Fixture.data("service-calendar-thanksgiving.json"))
        #expect(service.parking.map(\.dayID) == ["20261124"])
        #expect(service.parking.first?.status == .inEffect)
        #expect(ParkingStatus(apiValue: "NEW") == .unknown)
        #expect(newYear.name == "New Year's Day")
    }

    @Test("A calendar cached before parking existed still loads")
    func oldCache() throws {
        let json = #"{"days":[{"dayID":"20261126","statusValue":"SUSPENDED"}],"fetchedAt":0}"#
        let decoded = try JSONDecoder().decode(ServiceCalendar.self, from: Data(json.utf8))
        #expect(decoded.days.count == 1)
        #expect(decoded.parking.isEmpty)
    }

    @Test("Suspensions skip Sundays and past days")
    func suspensions() {
        let service = service([
            ParkingDay(dayID: "20261225", statusValue: "SUSPENDED"),
            ParkingDay(dayID: "20261227", statusValue: "NOT IN EFFECT"),
            newYear
        ])
        let result = service.parkingSuspensions(from: calendar.date(2026, 12, 27), calendar: calendar)
        #expect(result.map(\.day) == [newYear])
    }

    @Test("Alert fires at 6 PM the evening before, and not once that has passed")
    func scheduled() throws {
        let service = service([newYear])
        let alerts = ServiceAlertPlanner.parkingAlerts(service: service, now: calendar.date(2026, 12, 27), calendar: calendar)
        let alert = try #require(alerts.first)
        #expect(alerts.count == 1)
        #expect(alert.fireDate == calendar.date(2026, 12, 31, hour: 18))
        #expect(alert.title == "Tomorrow: Alternate Side Parking Suspended")
        #expect(alert.body == newYear.details)
        #expect(ServiceAlertPlanner.parkingAlerts(service: service, now: calendar.date(2026, 12, 31, hour: 19), calendar: calendar).isEmpty)
    }

    @Test("Late announcements alert once, without doubling the scheduled alert")
    func breaking() {
        let before = service([ParkingDay(dayID: "20270101", statusValue: "IN EFFECT")])
        let after = service([newYear])
        let evening = calendar.date(2026, 12, 31, hour: 20)
        #expect(ServiceAlertPlanner.breakingParkingAlerts(old: before, new: after, now: evening, calendar: calendar).count == 1)
        // The 6 PM alert will still cover this one.
        #expect(ServiceAlertPlanner.breakingParkingAlerts(old: before, new: after, now: calendar.date(2026, 12, 31), calendar: calendar).isEmpty)
        // Already known, or no earlier parking data to compare with.
        #expect(ServiceAlertPlanner.breakingParkingAlerts(old: after, new: after, now: evening, calendar: calendar).isEmpty)
        #expect(ServiceAlertPlanner.breakingParkingAlerts(old: service([]), new: after, now: evening, calendar: calendar).isEmpty)
    }
}

@Suite("Review prompt")
struct ReviewPolicyTests {
    let now = Calendar.newYork.date(2026, 12, 27)
    func daysAgo(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

    @Test("Asks only established reminder users, and rarely")
    func policy() {
        #expect(ReviewPolicy.shouldAsk(oldestReminderAddress: daysAgo(14), activeDays: 4, lastPrompt: nil, now: now))
        #expect(!ReviewPolicy.shouldAsk(oldestReminderAddress: nil, activeDays: 40, lastPrompt: nil, now: now))
        #expect(!ReviewPolicy.shouldAsk(oldestReminderAddress: daysAgo(13), activeDays: 4, lastPrompt: nil, now: now))
        #expect(!ReviewPolicy.shouldAsk(oldestReminderAddress: daysAgo(30), activeDays: 3, lastPrompt: nil, now: now))
        #expect(!ReviewPolicy.shouldAsk(oldestReminderAddress: daysAgo(300), activeDays: 40, lastPrompt: daysAgo(119), now: now))
        #expect(ReviewPolicy.shouldAsk(oldestReminderAddress: daysAgo(300), activeDays: 40, lastPrompt: daysAgo(120), now: now))
    }
}
