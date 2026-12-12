import SwiftUI
import UIKit
import UserNotifications

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    let store = Store()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }

        let root = RootView().environmentObject(store)
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UIHostingController(rootView: root)
        window.makeKeyAndVisible()
        self.window = window

        store.bootstrap()
        return true
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @AppStorage("be4_appearance") private var appearance = "light"

    var body: some View {
        TabView(selection: $store.tab) {
            OverviewView()
                .tabItem { Label("总览", systemImage: "square.grid.2x2.fill") }
                .tag(0)

            StatsView()
                .tabItem { Label("统计", systemImage: "chart.bar.fill") }
                .tag(1)

            SettingsView()
                .tabItem { Label("设置", systemImage: "slider.horizontal.3") }
                .tag(2)
        }
        .accentColor(Theme.accent)
        .preferredColorScheme(Appearance(rawValue: appearance)?.scheme)
        .onChange(of: phase) { value in
            if value == .active {
                store.refreshTokenState()
                Task { await store.discover(force: false) }
            }
        }
    }
}

final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
