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
        VStack(spacing: 0) {
            ZStack {
                if store.tab == 1 {
                    StatsView()
                } else if store.tab == 2 {
                    SettingsView()
                } else {
                    OverviewView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            BottomBar(selection: $store.tab)
        }
        .preferredColorScheme(Appearance(rawValue: appearance)?.scheme)
        .onChange(of: phase) { value in
            if value == .active {
                store.isForeground = true
                store.refreshTokenState()
                store.burstRefresh()
                Task { await store.discover(force: false) }
            } else {
                store.isForeground = false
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


struct BottomBar: View {
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 0) {
            item(0, "square.grid.2x2.fill", "总览")
            item(1, "chart.bar.fill", "统计")
            item(2, "slider.horizontal.3", "设置")
        }
        .padding(.top, 7)
        .padding(.bottom, 4)
        .background(
            Theme.card
                .ignoresSafeArea(edges: .bottom)
                .overlay(
                    Rectangle()
                        .fill(Theme.stroke)
                        .frame(height: 1),
                    alignment: .top
                )
        )
    }

    private func item(_ index: Int, _ icon: String, _ title: String) -> some View {
        Button {
            selection = index
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundColor(selection == index ? Theme.accent : Theme.dim)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}
