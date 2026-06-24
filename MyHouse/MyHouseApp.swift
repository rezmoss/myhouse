import SwiftUI
import CloudKit

@main
struct MyHouseApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let persistence = PersistenceController.shared

    init() { AppTheme.configure() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.managedObjectContext, persistence.viewContext)
                .tint(Brand.accent)
                .onAppear {
                    persistence.ensureHouse()
                    if ProcessInfo.processInfo.arguments.contains("-seedDemo") {
                        persistence.seedDemoIfNeeded()
                    }
                }
        }
    }
}

// Handles CloudKit share-invitation acceptance (when your wife taps the share link).
final class AppDelegate: NSObject, UIApplicationDelegate {
    // Non-scene fallback.
    func application(_ application: UIApplication,
                     userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        PersistenceController.shared.acceptShare(metadata: cloudKitShareMetadata)
    }

    // SwiftUI apps are scene-based, so route the scene through our own delegate.
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene,
                     userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        PersistenceController.shared.acceptShare(metadata: cloudKitShareMetadata)
    }
}
