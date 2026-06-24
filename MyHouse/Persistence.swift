import CoreData
import CloudKit

// The Core Data + CloudKit stack. Uses NSPersistentCloudKitContainer with TWO stores:
//  • private — your own data, synced across your devices (and the share owner's copy)
//  • shared  — data other people have shared INTO your account
// This split is what makes cross-account sharing (you <-> your wife) possible.
final class PersistenceController {
    static let shared = PersistenceController()

    let container: NSPersistentCloudKitContainer
    private(set) var privateStore: NSPersistentStore!
    private(set) var sharedStore: NSPersistentStore!

    static let cloudContainerID = "iCloud.net.cloudaid.myhouse"

    init(inMemory: Bool = false) {
        container = NSPersistentCloudKitContainer(name: "Model")

        guard let privateDesc = container.persistentStoreDescriptions.first else {
            fatalError("Missing persistent store description")
        }
        let baseURL = NSPersistentContainer.defaultDirectoryURL()
        let privateURL = baseURL.appendingPathComponent("private.sqlite")
        let sharedURL = baseURL.appendingPathComponent("shared.sqlite")

        if inMemory {
            privateDesc.url = URL(fileURLWithPath: "/dev/null")
        } else {
            privateDesc.url = privateURL
        }

        // Required for CloudKit: history tracking + remote-change notifications.
        privateDesc.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        privateDesc.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)

        let privateOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: Self.cloudContainerID)
        privateOptions.databaseScope = .private
        privateDesc.cloudKitContainerOptions = privateOptions

        // Second store for records shared into this account.
        guard let sharedDesc = privateDesc.copy() as? NSPersistentStoreDescription else {
            fatalError("Could not copy store description")
        }
        sharedDesc.url = inMemory ? URL(fileURLWithPath: "/dev/null/2") : sharedURL
        let sharedOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: Self.cloudContainerID)
        sharedOptions.databaseScope = .shared
        sharedDesc.cloudKitContainerOptions = sharedOptions

        container.persistentStoreDescriptions = [privateDesc, sharedDesc]

        container.loadPersistentStores { [weak self] desc, error in
            if let error {
                // Don't crash the whole app on CloudKit hiccups — log and continue local.
                print("⚠️ Store load error: \(error)")
                return
            }
            guard let self else { return }
            if let opts = desc.cloudKitContainerOptions {
                if opts.databaseScope == .private,
                   let url = desc.url, let store = self.container.persistentStoreCoordinator.persistentStore(for: url) {
                    self.privateStore = store
                } else if opts.databaseScope == .shared,
                          let url = desc.url, let store = self.container.persistentStoreCoordinator.persistentStore(for: url) {
                    self.sharedStore = store
                }
            }
        }

        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        try? container.viewContext.setQueryGenerationFrom(.current)
    }

    var viewContext: NSManagedObjectContext { container.viewContext }

    func save() {
        let ctx = container.viewContext
        guard ctx.hasChanges else { return }
        do { try ctx.save() } catch { print("⚠️ Save error: \(error)") }
    }

    // MARK: - The single House root (everything hangs off it so one share covers it all)

    @discardableResult
    func ensureHouse() -> House {
        let req = House.fetchRequest()
        req.fetchLimit = 1
        if let existing = try? viewContext.fetch(req).first { return existing }
        let house = House(context: viewContext)
        house.name = "My House"
        house.createdAt = Date()
        save()
        return house
    }

    // MARK: - Demo seed (only when launched with -seedDemo)

    func seedDemoIfNeeded() {
        let house = ensureHouse()
        let areq = Asset.fetchRequest()
        if ((try? viewContext.count(for: areq)) ?? 0) > 0 { return }
        let cal = Calendar.current
        func daysAgo(_ d: Int) -> Date { cal.date(byAdding: .day, value: -d, to: Date())! }
        func year(_ y: Int) -> Date { cal.date(from: DateComponents(year: y, month: 6, day: 1))! }

        let furnace = Asset(context: viewContext, name: "Furnace", category: "HVAC / Heating & Cooling",
                            installedOn: year(2011), lifespanYears: 18); furnace.house = house
        let wh = Asset(context: viewContext, name: "Water heater", category: "Plumbing",
                       installedOn: year(2016), lifespanYears: 10); wh.house = house
        let roof = Asset(context: viewContext, name: "Roof", category: "Roof & Gutters",
                         installedOn: year(2006), lifespanYears: 22); roof.house = house

        let t1 = MaintenanceTask(context: viewContext, title: "Replace furnace filter", category: "HVAC",
                                 intervalCount: 3, intervalUnit: .month, lastDone: daysAgo(120), asset: furnace); t1.house = house
        let t2 = MaintenanceTask(context: viewContext, title: "Test smoke & CO detectors", category: "Safety",
                                 intervalCount: 1, intervalUnit: .month, lastDone: daysAgo(26)); t2.house = house
        let t3 = MaintenanceTask(context: viewContext, title: "Flush water heater", category: "Plumbing",
                                 intervalCount: 1, intervalUnit: .year, lastDone: daysAgo(345), asset: wh); t3.house = house
        let t4 = MaintenanceTask(context: viewContext, title: "Clean gutters", category: "Exterior",
                                 intervalCount: 6, intervalUnit: .month, lastDone: daysAgo(205)); t4.house = house
        _ = (t1, t2, t3, t4, roof)

        let note = Note(context: viewContext, title: "How to open the pool",
                        body: "1. Remove & clean the cover.\n2. Reconnect the pump and filter.\n3. Shock and balance chemistry.")
        note.house = house
        note.mutableSetValue(forKey: "tags").add(tagNamed("pool", context: viewContext))

        let pro = Contractor(context: viewContext, name: "Mike’s Pools", trade: "Pool", phone: "555-0142")
        pro.house = house

        let water = Place(context: viewContext, title: "Main water shutoff", kind: .shutoff,
                          location: "Basement, behind the furnace — red wheel valve",
                          details: "Turn clockwise to shut off. Lefty-loosey is ON.", shutoff: .water)
        water.house = house
        let gas = Place(context: viewContext, title: "Main gas shutoff", kind: .shutoff,
                        location: "Outside, left wall by the meter",
                        details: "Use a wrench, quarter turn so the lever is across the pipe.", shutoff: .gas)
        gas.house = house
        let panel = Place(context: viewContext, title: "Electrical panel", kind: .panel,
                          location: "Garage, right of the door"); panel.house = house
        for (n, lbl) in [(1, "Kitchen counter outlets"), (2, "Living room + hall"), (3, "Furnace"), (4, "Master bedroom")] {
            let b = Breaker(context: viewContext); b.number = Int32(n); b.label = lbl; b.place = panel
        }
        let attic = Place(context: viewContext, title: "Attic hatch", kind: .access,
                          location: "Back of the upstairs hall closet, push up the panel"); attic.house = house
        let wifi = Place(context: viewContext, title: "Wi-Fi password", kind: .code,
                         details: "Network: Casa_Mousavi — Password: keep-this-private", isSecret: true)
        wifi.house = house
        save()
    }

    // MARK: - Sharing

    /// Returns an existing share for the house, or creates a new one.
    func shareForHouse() async throws -> (CKShare, CKContainer) {
        let house = ensureHouse()
        let ckContainer = CKContainer(identifier: Self.cloudContainerID)

        // Already shared?
        if let existing = try? container.fetchShares(matching: [house.objectID])[house.objectID] {
            return (existing, ckContainer)
        }
        let (_, share, _) = try await container.share([house], to: nil)
        share[CKShare.SystemFieldKey.title] = "My House" as CKRecordValue
        return (share, ckContainer)
    }

    /// The existing share for the house, if it's already being shared.
    func existingShare() -> CKShare? {
        let house = ensureHouse()
        return try? container.fetchShares(matching: [house.objectID])[house.objectID]
    }

    var cloudKitContainer: CKContainer { CKContainer(identifier: Self.cloudContainerID) }

    /// Accept a share invitation (called when the other person taps the invite link).
    func acceptShare(metadata: CKShare.Metadata) {
        guard let sharedStore else { return }
        container.acceptShareInvitations(from: [metadata], into: sharedStore) { _, error in
            if let error { print("⚠️ Accept share error: \(error)") }
        }
    }
}
