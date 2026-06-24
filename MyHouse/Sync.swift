import SwiftUI
import CoreData

// Watches NSPersistentCloudKitContainer's sync events so we can show a live status.
@MainActor
final class SyncMonitor: ObservableObject {
    static let shared = SyncMonitor()
    @Published var syncing = false
    @Published var lastSync: Date?

    private init() {
        NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification,
            object: nil, queue: .main
        ) { [weak self] note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event else { return }
            MainActor.assumeIsolated {
                if event.endDate == nil {
                    self?.syncing = true
                } else {
                    self?.syncing = false
                    if event.succeeded { self?.lastSync = event.endDate }
                }
            }
        }
    }
}

struct SyncBadge: View {
    @ObservedObject private var monitor = SyncMonitor.shared
    var body: some View {
        HStack(spacing: 5) {
            if monitor.syncing {
                ProgressView().controlSize(.mini)
                Text("Syncing…")
            } else {
                Image(systemName: "checkmark.icloud")
                Text("Synced")
            }
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(Brand.inkSecondary)
    }
}
