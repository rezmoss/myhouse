import SwiftUI
import CloudKit
import UIKit

// Prepares the house's CKShare, then shows Apple's standard sharing screen so you can
// invite your wife (or anyone) by Messages/Mail. She taps the link and her copy of the
// app starts syncing the same house.
struct ShareHouseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var prepared: (CKShare, CKContainer)?
    @State private var failed: String?

    var body: some View {
        NavigationStack {
            Group {
                if let prepared {
                    CloudSharingController(share: prepared.0, container: prepared.1) {
                        dismiss()
                    }
                    .ignoresSafeArea()
                } else if let failed {
                    ContentUnavailableView("Couldn’t start sharing", systemImage: "exclamationmark.icloud",
                                           description: Text(failed))
                } else {
                    ProgressView("Preparing share…")
                }
            }
            .navigationTitle("Share house")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .task {
            do {
                prepared = try await PersistenceController.shared.shareForHouse()
            } catch {
                failed = error.localizedDescription
            }
        }
    }
}

// Shows who the house is shared with and lets the owner add / remove people.
struct SharedPeopleView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var share: CKShare?
    @State private var loading = true
    @State private var showManage = false
    @State private var showInvite = false

    var body: some View {
        NavigationStack {
            List {
                if loading {
                    HStack { Spacer(); ProgressView(); Spacer() }
                } else if let share {
                    Section("People on this house") {
                        ForEach(Array(share.participants.enumerated()), id: \.offset) { _, p in
                            ParticipantRow(participant: p)
                        }
                    }
                    Section {
                        Button {
                            showManage = true
                        } label: {
                            Label("Add, remove, or stop sharing", systemImage: "person.2.badge.gearshape")
                        }
                    } footer: {
                        Text("Opens the system sharing screen where you can invite more people, change read/write access, remove someone, or stop sharing entirely.")
                    }
                } else {
                    Section {
                        ContentUnavailableView("Not shared yet", systemImage: "house.and.flag",
                                               description: Text("Invite your partner so you both see and edit the same house."))
                    }
                    Section {
                        Button {
                            showInvite = true
                        } label: {
                            Label("Share this house", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle("Sharing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
            .task { await load() }
            .sheet(isPresented: $showManage, onDismiss: { Task { await load() } }) {
                if let share {
                    CloudSharingController(share: share, container: PersistenceController.shared.cloudKitContainer) {}
                        .ignoresSafeArea()
                }
            }
            .sheet(isPresented: $showInvite, onDismiss: { Task { await load() } }) {
                ShareHouseSheet()
            }
        }
    }

    private func load() async {
        loading = true
        share = PersistenceController.shared.existingShare()
        loading = false
    }
}

struct ParticipantRow: View {
    let participant: CKShare.Participant

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: participant.role == .owner ? "crown.fill" : "person.fill")
                .foregroundStyle(participant.role == .owner ? .orange : .secondary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).fontWeight(.medium)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var name: String {
        if let comps = participant.userIdentity.nameComponents {
            let s = PersonNameComponentsFormatter().string(from: comps)
            if !s.isEmpty { return s }
        }
        if let email = participant.userIdentity.lookupInfo?.emailAddress { return email }
        if let phone = participant.userIdentity.lookupInfo?.phoneNumber { return phone }
        return participant.role == .owner ? "You" : "Invited person"
    }

    private var detail: String {
        let role = participant.role == .owner ? "Owner" :
            (participant.permission == .readWrite ? "Can edit" : "View only")
        let status: String
        switch participant.acceptanceStatus {
        case .accepted: status = "Joined"
        case .pending:  status = "Invited"
        case .removed:  status = "Removed"
        default:        status = ""
        }
        return [role, status].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

// Bridges UICloudSharingController into SwiftUI.
struct CloudSharingController: UIViewControllerRepresentable {
    let share: CKShare
    let container: CKContainer
    var onDone: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    func makeUIViewController(context: Context) -> UICloudSharingController {
        let vc = UICloudSharingController(share: share, container: container)
        vc.delegate = context.coordinator
        vc.availablePermissions = [.allowReadWrite, .allowPrivate]
        return vc
    }
    func updateUIViewController(_ vc: UICloudSharingController, context: Context) {}

    final class Coordinator: NSObject, UICloudSharingControllerDelegate {
        let onDone: () -> Void
        init(onDone: @escaping () -> Void) { self.onDone = onDone }

        func itemTitle(for csc: UICloudSharingController) -> String? { "My House" }
        func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {
            print("⚠️ Share save failed: \(error)")
        }
        func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) { onDone() }
        func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {}
    }
}
