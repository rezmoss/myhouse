import Foundation
import CoreData

// Let SwiftUI use managed objects directly in ForEach / Picker.
extension NSManagedObject: @retroactive Identifiable {}

// MARK: - Enums (unchanged from before)

enum HealthStatus: String {
    case green, amber, red
    var label: String {
        switch self {
        case .green: return "All good"
        case .amber: return "A few things coming up"
        case .red:   return "Needs attention"
        }
    }
}

enum TaskStatus {
    case ok, soon, overdue, unscheduled
    var color: HealthStatus {
        switch self {
        case .overdue: return .red
        case .soon:    return .amber
        default:       return .green
        }
    }
}

enum Season: String, CaseIterable {
    case spring, summer, fall, winter
    var emoji: String {
        switch self {
        case .spring: return "🌷"
        case .summer: return "☀️"
        case .fall:   return "🍂"
        case .winter: return "❄️"
        }
    }
    static var current: Season {
        switch Calendar.current.component(.month, from: Date()) {
        case 3...5:  return .spring
        case 6...8:  return .summer
        case 9...11: return .fall
        default:     return .winter
        }
    }
}

enum IntervalUnit: String, CaseIterable, Identifiable {
    case day, week, month, year
    var id: String { rawValue }
    var component: Calendar.Component {
        switch self {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }
    func name(_ count: Int) -> String { count == 1 ? rawValue : rawValue + "s" }
}

// MARK: - House (the share root)

@objc(House)
final class House: NSManagedObject {
    @NSManaged var name: String
    @NSManaged var createdAt: Date?
    @NSManaged var assets: NSSet?
    @NSManaged var tasks: NSSet?
    @NSManaged var notes: NSSet?
    @NSManaged var contractors: NSSet?
    @NSManaged var places: NSSet?
    @NSManaged var floorPlans: NSSet?

    static func fetchRequest() -> NSFetchRequest<House> { NSFetchRequest<House>(entityName: "House") }
}

// MARK: - Asset

@objc(Asset)
final class Asset: NSManagedObject {
    @NSManaged var name: String
    @NSManaged var category: String
    @NSManaged var brand: String
    @NSManaged var model: String
    @NSManaged var serial: String
    @NSManaged var installedOn: Date?
    @NSManaged var lifespanYears: Int32
    @NSManaged var notes: String
    @NSManaged var createdAt: Date?
    @NSManaged var house: House?
    @NSManaged var tasks: NSSet?
    @NSManaged var photos: NSSet?
    @NSManaged var contacts: NSSet?
    @NSManaged var linkedNotes: NSSet?

    static func fetchRequest() -> NSFetchRequest<Asset> { NSFetchRequest<Asset>(entityName: "Asset") }

    @discardableResult
    convenience init(context: NSManagedObjectContext, name: String, category: String = "",
                     brand: String = "", model: String = "", serial: String = "",
                     installedOn: Date? = nil, lifespanYears: Int = 0, notes: String = "") {
        self.init(context: context)
        self.name = name; self.category = category; self.brand = brand; self.model = model
        self.serial = serial; self.installedOn = installedOn
        self.lifespanYears = Int32(lifespanYears); self.notes = notes; self.createdAt = Date()
    }

    var taskList: [MaintenanceTask] { (tasks as? Set<MaintenanceTask> ?? []).sorted { $0.title < $1.title } }
    var photoList: [Photo] { (photos as? Set<Photo> ?? []).sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) } }
    var contactList: [ContactLink] { Array(contacts as? Set<ContactLink> ?? []) }

    var replacementYear: Int? {
        guard let installedOn, lifespanYears > 0 else { return nil }
        return Calendar.current.component(.year, from: installedOn) + Int(lifespanYears)
    }
}

// MARK: - MaintenanceTask

@objc(MaintenanceTask)
final class MaintenanceTask: NSManagedObject {
    @NSManaged var title: String
    @NSManaged var category: String
    @NSManaged var intervalCount: Int32
    @NSManaged var intervalUnitRaw: String
    @NSManaged var seasonRaw: String
    @NSManaged var lastDone: Date?
    @NSManaged var notes: String
    @NSManaged var createdAt: Date?
    @NSManaged var notifID: String
    @NSManaged var asset: Asset?
    @NSManaged var house: House?
    @NSManaged var history: NSSet?
    @NSManaged var photos: NSSet?
    @NSManaged var contacts: NSSet?

    static func fetchRequest() -> NSFetchRequest<MaintenanceTask> { NSFetchRequest<MaintenanceTask>(entityName: "MaintenanceTask") }

    @discardableResult
    convenience init(context: NSManagedObjectContext, title: String, category: String = "",
                     intervalCount: Int = 0, intervalUnit: IntervalUnit = .month,
                     season: Season? = nil, lastDone: Date? = nil, notes: String = "", asset: Asset? = nil) {
        self.init(context: context)
        self.title = title; self.category = category
        self.intervalCount = Int32(intervalCount); self.intervalUnitRaw = intervalUnit.rawValue
        self.seasonRaw = season?.rawValue ?? ""; self.lastDone = lastDone; self.notes = notes
        self.createdAt = Date(); self.notifID = UUID().uuidString; self.asset = asset
    }

    var historyList: [TaskCompletion] { Array(history as? Set<TaskCompletion> ?? []) }
    var photoList: [Photo] { (photos as? Set<Photo> ?? []).sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) } }
    var contactList: [ContactLink] { Array(contacts as? Set<ContactLink> ?? []) }

    var intervalUnit: IntervalUnit { IntervalUnit(rawValue: intervalUnitRaw) ?? .day }
    var season: Season? { Season(rawValue: seasonRaw) }
    var isScheduled: Bool { intervalCount > 0 }
    var intervalText: String { isScheduled ? "Every \(intervalCount) \(intervalUnit.name(Int(intervalCount)))" : "" }

    var nextDue: Date? {
        guard isScheduled, let lastDone else { return nil }
        return Calendar.current.date(byAdding: intervalUnit.component, value: Int(intervalCount), to: lastDone)
    }
    var daysLeft: Int? {
        guard let nextDue else { return nil }
        let s = Calendar.current.startOfDay(for: Date())
        let e = Calendar.current.startOfDay(for: nextDue)
        return Calendar.current.dateComponents([.day], from: s, to: e).day
    }
    var status: TaskStatus {
        guard isScheduled, lastDone != nil, let d = daysLeft else { return .unscheduled }
        if d < 0 { return .overdue }
        if d <= 30 { return .soon }
        return .ok
    }
    func markDone(on date: Date = Date(), note: String = "", context: NSManagedObjectContext) {
        lastDone = date
        let c = TaskCompletion(context: context)
        c.doneOn = date; c.note = note; c.task = self
    }
}

// MARK: - TaskCompletion

@objc(TaskCompletion)
final class TaskCompletion: NSManagedObject {
    @NSManaged var doneOn: Date?
    @NSManaged var note: String
    @NSManaged var task: MaintenanceTask?
    static func fetchRequest() -> NSFetchRequest<TaskCompletion> { NSFetchRequest<TaskCompletion>(entityName: "TaskCompletion") }
}

// MARK: - Note

@objc(Note)
final class Note: NSManagedObject {
    @NSManaged var title: String
    @NSManaged var body: String
    @NSManaged var createdAt: Date?
    @NSManaged var updatedAt: Date?
    @NSManaged var asset: Asset?
    @NSManaged var house: House?
    @NSManaged var photos: NSSet?
    @NSManaged var tags: NSSet?
    @NSManaged var contacts: NSSet?

    static func fetchRequest() -> NSFetchRequest<Note> { NSFetchRequest<Note>(entityName: "Note") }

    @discardableResult
    convenience init(context: NSManagedObjectContext, title: String = "", body: String = "") {
        self.init(context: context)
        self.title = title; self.body = body; self.createdAt = Date(); self.updatedAt = Date()
    }

    var photoList: [Photo] { (photos as? Set<Photo> ?? []).sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) } }
    var tagList: [Tag] { Array(tags as? Set<Tag> ?? []) }
    var contactList: [ContactLink] { Array(contacts as? Set<ContactLink> ?? []) }
}

// MARK: - Photo

@objc(Photo)
final class Photo: NSManagedObject {
    @NSManaged var data: Data?
    @NSManaged var isVideo: Bool
    @NSManaged var createdAt: Date?
    @NSManaged var note: Note?
    @NSManaged var asset: Asset?
    @NSManaged var task: MaintenanceTask?
    @NSManaged var place: Place?

    static func fetchRequest() -> NSFetchRequest<Photo> { NSFetchRequest<Photo>(entityName: "Photo") }

    @discardableResult
    convenience init(context: NSManagedObjectContext, data: Data, isVideo: Bool = false) {
        self.init(context: context)
        self.data = data; self.isVideo = isVideo; self.createdAt = Date()
    }
}

// MARK: - Tag

@objc(Tag)
final class Tag: NSManagedObject {
    @NSManaged var name: String
    @NSManaged var notes: NSSet?
    static func fetchRequest() -> NSFetchRequest<Tag> { NSFetchRequest<Tag>(entityName: "Tag") }
}

// MARK: - Contractor

@objc(Contractor)
final class Contractor: NSManagedObject {
    @NSManaged var name: String
    @NSManaged var company: String
    @NSManaged var trade: String
    @NSManaged var phone: String
    @NSManaged var email: String
    @NSManaged var notes: String
    @NSManaged var contactIdentifier: String?
    @NSManaged var createdAt: Date?
    @NSManaged var house: House?
    @NSManaged var links: NSSet?

    static func fetchRequest() -> NSFetchRequest<Contractor> { NSFetchRequest<Contractor>(entityName: "Contractor") }

    @discardableResult
    convenience init(context: NSManagedObjectContext, name: String, company: String = "",
                     trade: String = "", phone: String = "", email: String = "",
                     notes: String = "", contactIdentifier: String? = nil) {
        self.init(context: context)
        self.name = name; self.company = company; self.trade = trade; self.phone = phone
        self.email = email; self.notes = notes; self.contactIdentifier = contactIdentifier; self.createdAt = Date()
    }

    var linkList: [ContactLink] { Array(links as? Set<ContactLink> ?? []) }
    var subtitle: String { [trade, company].filter { !$0.isEmpty }.joined(separator: " · ") }
}

// MARK: - ContactLink

@objc(ContactLink)
final class ContactLink: NSManagedObject {
    @NSManaged var roleLabel: String
    @NSManaged var createdAt: Date?
    @NSManaged var contractor: Contractor?
    @NSManaged var asset: Asset?
    @NSManaged var task: MaintenanceTask?
    @NSManaged var note: Note?

    static func fetchRequest() -> NSFetchRequest<ContactLink> { NSFetchRequest<ContactLink>(entityName: "ContactLink") }

    @discardableResult
    convenience init(context: NSManagedObjectContext, roleLabel: String, contractor: Contractor?) {
        self.init(context: context)
        self.roleLabel = roleLabel; self.contractor = contractor; self.createdAt = Date()
    }

    var parentTitle: String {
        if let a = asset { return "🧰 \(a.name)" }
        if let t = task { return "🔧 \(t.title)" }
        if let n = note { return "📝 \(n.title.isEmpty ? "Note" : n.title)" }
        return "—"
    }
}

let roleSuggestions = ["Installer", "Contractor", "Maintenance", "Helper", "Inspector", "Warranty"]

// MARK: - Home Manual: Place + Breaker

enum PlaceKind: String, CaseIterable, Identifiable {
    case shutoff, panel, access, spec, code, key, utility, procedure, document, yard, measurement, safety, other
    var id: String { rawValue }

    var label: String {
        switch self {
        case .shutoff: return "Shutoff"
        case .panel: return "Electrical panel"
        case .access: return "Access point"
        case .spec: return "Spec / size"
        case .code: return "Code / login"
        case .key: return "Key"
        case .utility: return "Utility / account"
        case .procedure: return "How-to"
        case .document: return "Document"
        case .yard: return "Yard / outdoor"
        case .measurement: return "Measurement"
        case .safety: return "Safety"
        case .other: return "Other"
        }
    }
    var icon: String {
        switch self {
        case .shutoff: return "drop.triangle.fill"
        case .panel: return "bolt.fill"
        case .access: return "door.left.hand.open"
        case .spec: return "ruler.fill"
        case .code: return "lock.fill"
        case .key: return "key.fill"
        case .utility: return "bolt.badge.clock.fill"
        case .procedure: return "list.number"
        case .document: return "doc.fill"
        case .yard: return "leaf.fill"
        case .measurement: return "ruler"
        case .safety: return "cross.case.fill"
        case .other: return "mappin.circle.fill"
        }
    }
}

enum ShutoffType: String, CaseIterable, Identifiable {
    case water, gas, electric
    var id: String { rawValue }
    var label: String {
        switch self {
        case .water: return "Water"
        case .gas: return "Gas"
        case .electric: return "Power"
        }
    }
    var icon: String {
        switch self {
        case .water: return "drop.fill"
        case .gas: return "flame.fill"
        case .electric: return "bolt.fill"
        }
    }
}

@objc(Place)
final class Place: NSManagedObject {
    @NSManaged var title: String
    @NSManaged var kindRaw: String
    @NSManaged var location: String
    @NSManaged var details: String
    @NSManaged var shutoffRaw: String
    @NSManaged var isSecret: Bool
    @NSManaged var createdAt: Date?
    @NSManaged var house: House?
    @NSManaged var photos: NSSet?
    @NSManaged var breakers: NSSet?
    @NSManaged var pins: NSSet?

    static func fetchRequest() -> NSFetchRequest<Place> { NSFetchRequest<Place>(entityName: "Place") }

    @discardableResult
    convenience init(context: NSManagedObjectContext, title: String, kind: PlaceKind = .other,
                     location: String = "", details: String = "", shutoff: ShutoffType? = nil,
                     isSecret: Bool = false) {
        self.init(context: context)
        self.title = title; self.kindRaw = kind.rawValue; self.location = location
        self.details = details; self.shutoffRaw = shutoff?.rawValue ?? ""
        self.isSecret = isSecret; self.createdAt = Date()
    }

    var kind: PlaceKind { PlaceKind(rawValue: kindRaw) ?? .other }
    var shutoff: ShutoffType? { ShutoffType(rawValue: shutoffRaw) }
    var photoList: [Photo] { (photos as? Set<Photo> ?? []).sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) } }
    var breakerList: [Breaker] { (breakers as? Set<Breaker> ?? []).sorted { $0.number < $1.number } }
}

@objc(Breaker)
final class Breaker: NSManagedObject {
    @NSManaged var number: Int32
    @NSManaged var label: String
    @NSManaged var notes: String
    @NSManaged var place: Place?

    static func fetchRequest() -> NSFetchRequest<Breaker> { NSFetchRequest<Breaker>(entityName: "Breaker") }
}

@objc(FloorPlan)
final class FloorPlan: NSManagedObject {
    @NSManaged var name: String
    @NSManaged var imageData: Data?
    @NSManaged var createdAt: Date?
    @NSManaged var house: House?
    @NSManaged var pins: NSSet?

    static func fetchRequest() -> NSFetchRequest<FloorPlan> { NSFetchRequest<FloorPlan>(entityName: "FloorPlan") }

    var pinList: [Pin] { (pins as? Set<Pin> ?? []).sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) } }
}

@objc(Pin)
final class Pin: NSManagedObject {
    @NSManaged var x: Double
    @NSManaged var y: Double
    @NSManaged var label: String
    @NSManaged var createdAt: Date?
    @NSManaged var place: Place?
    @NSManaged var plan: FloorPlan?

    static func fetchRequest() -> NSFetchRequest<Pin> { NSFetchRequest<Pin>(entityName: "Pin") }
}
