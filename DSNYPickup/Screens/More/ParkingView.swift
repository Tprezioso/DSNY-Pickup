import DSNYKit
import SwiftUI

/// Today's citywide alternate side parking status, upcoming suspensions, and the Pro alerts toggle.
struct ParkingView: View {
    static let showsOnHomeKey = "showsParkingOnHome"

    @Environment(AddressStore.self) private var store
    @Environment(PurchaseManager.self) private var purchases
    @Environment(AppNavigator.self) private var navigator
    @AppStorage(AddressStore.parkingAlertsKey, store: SharedModelContainer.defaults) private var alertsEnabled = false
    @AppStorage(ParkingView.showsOnHomeKey) private var showsOnHome = true

    var body: some View {
        let service = store.serviceCalendar
        let suspensions = service.parkingSuspensions()
        List {
            Section {
                if service.parkingDay(for: .now) != nil {
                    ParkingRow(service: service)
                } else {
                    Text("Parking status isn't available right now. Pull down to try again.")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle("Suspension Alerts", systemImage: "bell.badge", isOn: alertsBinding)
                Toggle("Show on Pickups", systemImage: "calendar", isOn: $showsOnHome)
            } footer: {
                if purchases.isPro && alertsEnabled && store.notificationsDenied {
                    Text("Notifications are turned off for DSNY Pickup. Turn them on in Settings to get alerts.")
                } else {
                    Text("An alert at 6 PM the evening before a suspension. iOS decides when the app can check, so snow suspensions may arrive a few hours late.")
                }
            }

            if !suspensions.isEmpty {
                Section {
                    ForEach(suspensions) { SuspensionRow(suspension: $0) }
                } header: {
                    Text("Upcoming Suspensions")
                } footer: {
                    Text("From NYC 311. Other parking rules, including meters on most of these days, still apply. Always check the signs on your block.")
                }
            }
        }
        .navigationTitle("Alternate Side Parking")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await store.refreshServiceCalendar(maxAge: 60)
            await store.syncReminders()
        }
    }

    /// Without Pro the toggle reads off and opens the paywall.
    private var alertsBinding: Binding<Bool> {
        Binding {
            purchases.isPro && alertsEnabled
        } set: { isOn in
            guard purchases.isPro else {
                navigator.showsPaywall = true
                return
            }
            alertsEnabled = isOn
            Task { await store.syncReminders() }
        }
    }
}

/// "Alternate Side Parking: In Effect" with the next suspension underneath.
struct ParkingRow: View {
    let service: ServiceCalendar

    var body: some View {
        // Re-render at midnight, when the status can change.
        TimelineView(.explicit([Date.now] + PickupCalendar.midnights(after: .now, days: 7))) { context in
            content(now: context.date)
        }
    }

    private func content(now: Date) -> some View {
        let today = service.parkingDay(for: now)
        let status = today?.status ?? .unknown
        let next = service.parkingSuspensions(from: now).first { !Calendar.current.isDate($0.date, inSameDayAs: now) }
        return Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Alternate Side Parking")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("Today: \(String(localized: status.title))")
                    .font(.headline)
                if status == .suspended, let name = today?.name {
                    Text(name)
                        .font(.subheadline)
                }
                if let next {
                    Text("Next suspension: \(next.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: "car.fill")
                .foregroundStyle(status == .suspended ? .green : .secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SuspensionRow: View {
    let suspension: ParkingSuspension

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(suspension.date, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(.headline)
            if let text = suspension.day.details ?? suspension.day.name {
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        ParkingView()
    }
    .environment(AddressStore.preview)
    .environment(PurchaseManager())
    .environment(AppNavigator(store: AddressStore.preview))
}
