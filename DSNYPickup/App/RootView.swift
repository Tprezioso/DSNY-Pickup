import DSNYKit
import StoreKit
import SwiftUI

struct RootView: View {
    enum Section: Hashable {
        case home, getRidOf, dropOffs, more
    }

    @Environment(AppNavigator.self) private var navigator
    @Environment(AddressStore.self) private var store
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @SceneStorage("selectedTab") private var savedSelection: Section = .home
    @AppStorage("activeDayCount") private var activeDayCount = 0
    /// Seconds since 1970; 0 when never.
    @AppStorage("lastActiveDay") private var lastActiveDay = 0.0
    @AppStorage("lastReviewPrompt") private var lastReviewPrompt = 0.0

    var body: some View {
        @Bindable var navigator = navigator
        TabView(selection: $navigator.selectedTab) {
            Tab("Pickups", systemImage: "calendar", value: .home) {
                HomeView()
            }
            Tab("Get Rid Of", systemImage: "arrow.3.trianglepath", value: .getRidOf) {
                GetRidOfView()
            }
            Tab("Drop-Offs", systemImage: "mappin.and.ellipse", value: .dropOffs) {
                DropOffsView()
            }
            Tab("More", systemImage: "ellipsis.circle", value: .more) {
                MoreView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .sheet(isPresented: $navigator.showsPaywall) {
            ProPaywallView()
        }
        .onAppear {
            #if DEBUG
            if ScreenshotMode.isActive { return }
            #endif
            navigator.selectedTab = savedSelection
        }
        .onChange(of: navigator.selectedTab) { savedSelection = $1 }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            await askForReviewIfDue()
        }
    }

    /// Counts today as an active day, then asks for a rating if reminders have been useful for a while.
    private func askForReviewIfDue() async {
        #if DEBUG
        if ScreenshotMode.isActive { return }
        #endif
        let today = Calendar.current.startOfDay(for: .now).timeIntervalSince1970
        if lastActiveDay != today {
            lastActiveDay = today
            activeDayCount += 1
        }

        // Let the person see what they opened the app for. Cancelled if they leave first.
        guard (try? await Task.sleep(for: .seconds(3))) != nil else { return }
        guard navigator.selectedTab == .home, navigator.homePath.isEmpty, !navigator.showsPaywall, store.refreshError == nil,
              ReviewPolicy.shouldAsk(
                  oldestReminderAddress: store.allAddresses().filter(\.remindersEnabled).map(\.createdAt).min(),
                  activeDays: activeDayCount,
                  lastPrompt: lastReviewPrompt == 0 ? nil : Date(timeIntervalSince1970: lastReviewPrompt)
              ) else { return }
        lastReviewPrompt = Date.now.timeIntervalSince1970
        requestReview()
    }
}

extension RootView.Section: RawRepresentable {
    init?(rawValue: String) {
        switch rawValue {
        case "home": self = .home
        case "getRidOf": self = .getRidOf
        case "dropOffs": self = .dropOffs
        case "more": self = .more
        default: return nil
        }
    }

    var rawValue: String {
        switch self {
        case .home: "home"
        case .getRidOf: "getRidOf"
        case .dropOffs: "dropOffs"
        case .more: "more"
        }
    }
}

#Preview {
    RootView()
        .environment(AddressStore.preview)
        .environment(AppNavigator(store: AddressStore.preview))
        .environment(PurchaseManager())
        .modelContainer(AddressStore.preview.context.container)
}
