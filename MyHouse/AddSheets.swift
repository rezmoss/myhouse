import SwiftUI
import CoreData
import PhotosUI

struct AddSheet: View {
    enum Kind: String, CaseIterable {
        case note = "Note", task = "Schedule", item = "Item", pro = "Pro"
    }
    @Environment(\.dismiss) private var dismiss
    @State private var kind: Kind = .note

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $kind) {
                    ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding()

                switch kind {
                case .note: NoteForm()
                case .task: MaintenanceForm()
                case .item: AssetForm()
                case .pro:  ContractorForm()
                }
            }
            .navigationTitle("Add")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}

// MARK: - Note form

struct NoteForm: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var body_ = ""
    @State private var tagText = ""
    @State private var picks: [PhotosPickerItem] = []
    @State private var media: [LoadedMedia] = []
    @State private var people: [PendingPerson] = []

    var body: some View {
        Form {
            Section {
                TextField("Title (optional)", text: $title)
                TextField("Write anything — steps, a phone number, a reminder…", text: $body_, axis: .vertical)
                    .lineLimit(4...10)
            }
            MediaPickerSection(picks: $picks, loaded: $media)
            Section("Tags") {
                TextField("e.g. pool, plumber, warranty", text: $tagText).autocorrectionDisabled()
                Text("Comma-separated. Tags make things easy to find later.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            PeopleEditorSection(people: $people)
        }
        .luxForm()
        .safeAreaInset(edge: .bottom) {
            SaveBar(disabled: title.isEmpty && body_.isEmpty && media.isEmpty, action: save)
        }
    }

    private func save() {
        let note = Note(context: context, title: title.trimmingCharacters(in: .whitespaces),
                        body: body_.trimmingCharacters(in: .whitespaces))
        note.house = PersistenceController.shared.ensureHouse()
        for m in media { let p = Photo(context: context, data: m.data, isVideo: m.isVideo); p.note = note }
        for name in parseTags(tagText) {
            note.mutableSetValue(forKey: "tags").add(tagNamed(name, context: context))
        }
        for person in people {
            let link = ContactLink(context: context, roleLabel: person.role, contractor: person.contractor)
            link.note = note
        }
        PersistenceController.shared.save()
        dismiss()
    }
}

// MARK: - Maintenance schedule form

struct MaintenanceForm: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Asset.name, ascending: true)])
    private var assets: FetchedResults<Asset>

    @State private var title = ""
    @State private var category = ""
    @State private var hasSchedule = true
    @State private var count = 3
    @State private var unit: IntervalUnit = .month
    @State private var lastDone = Date()
    @State private var knowsLastDone = true
    @State private var asset: Asset?
    @State private var notes = ""
    @State private var picks: [PhotosPickerItem] = []
    @State private var media: [LoadedMedia] = []
    @State private var people: [PendingPerson] = []

    var body: some View {
        Form {
            Section {
                TextField("Task, e.g. Replace furnace filter", text: $title)
                TextField("Category (optional)", text: $category)
            }
            Section("Schedule") {
                Toggle("Repeats on a schedule", isOn: $hasSchedule)
                if hasSchedule {
                    HStack {
                        Text("Every")
                        Stepper(value: $count, in: 1...99) { Text("\(count)").bold() }
                    }
                    Picker("Unit", selection: $unit) {
                        ForEach(IntervalUnit.allCases) { u in Text(u.name(count).capitalized).tag(u) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("I know when it was last done", isOn: $knowsLastDone)
                    if knowsLastDone {
                        DatePicker("Last done", selection: $lastDone, displayedComponents: .date)
                    }
                }
            }
            if !assets.isEmpty {
                Section("Attach to a thing (optional)") {
                    Picker("Item", selection: $asset) {
                        Text("None").tag(Asset?.none)
                        ForEach(assets) { a in Text(a.name).tag(Optional(a)) }
                    }
                }
            }
            MediaPickerSection(picks: $picks, loaded: $media)
            PeopleEditorSection(people: $people)
            Section("Notes / how-to (optional)") {
                TextField("Steps, tips, the contractor's advice…", text: $notes, axis: .vertical)
                    .lineLimit(3...8)
            }
        }
        .luxForm()
        .safeAreaInset(edge: .bottom) { SaveBar(disabled: title.isEmpty, action: save) }
    }

    private func save() {
        let task = MaintenanceTask(context: context,
            title: title.trimmingCharacters(in: .whitespaces),
            category: category,
            intervalCount: hasSchedule ? count : 0,
            intervalUnit: unit,
            lastDone: (hasSchedule && knowsLastDone) ? lastDone : nil,
            notes: notes,
            asset: asset)
        task.house = PersistenceController.shared.ensureHouse()
        for m in media { let p = Photo(context: context, data: m.data, isVideo: m.isVideo); p.task = task }
        for person in people {
            let link = ContactLink(context: context, roleLabel: person.role, contractor: person.contractor)
            link.task = task
        }
        PersistenceController.shared.save()
        dismiss()
    }
}

// MARK: - Item (asset) form

struct AssetForm: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Asset.name, ascending: true)])
    private var existing: FetchedResults<Asset>
    var presetName = ""
    var presetCategory = ""
    var presetLifespan = 0
    @State private var started = false
    @State private var name = ""
    @State private var category = ""
    @State private var brand = ""
    @State private var model = ""
    @State private var hasInstall = false
    @State private var installedOn = Date()
    @State private var lifespan = 0
    @State private var notes = ""
    @State private var picks: [PhotosPickerItem] = []
    @State private var media: [LoadedMedia] = []
    @State private var people: [PendingPerson] = []

    var body: some View {
        Form {
            Section {
                TextField("Name, e.g. Water heater", text: $name)
                CategoryField(category: $category, used: usedCategories)
            }
            Section("Details (all optional)") {
                TextField("Brand", text: $brand)
                TextField("Model / serial", text: $model)
                Toggle("I know the install date", isOn: $hasInstall)
                if hasInstall {
                    DatePicker("Installed", selection: $installedOn, displayedComponents: .date)
                    Stepper(lifespan > 0 ? "Lifespan: \(lifespan) yr" : "Lifespan: not set",
                            value: $lifespan, in: 0...50)
                    if lifespan > 0 {
                        Text("Replacement outlook around \(String(Calendar.current.component(.year, from: installedOn) + lifespan)).")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            MediaPickerSection(picks: $picks, loaded: $media)
            PeopleEditorSection(people: $people)
            Section("Notes (optional)") {
                TextField("Anything to remember", text: $notes, axis: .vertical).lineLimit(2...6)
            }
        }
        .luxForm()
        .safeAreaInset(edge: .bottom) { SaveBar(disabled: name.isEmpty, action: save) }
        .onAppear {
            guard !started else { return }
            started = true
            if !presetName.isEmpty { name = presetName }
            if !presetCategory.isEmpty { category = presetCategory }
            if presetLifespan > 0 { lifespan = presetLifespan; hasInstall = true }
        }
    }

    private var usedCategories: [String] {
        Array(Set(existing.map(\.category))).filter { !$0.isEmpty }.sorted()
    }

    private func save() {
        let a = Asset(context: context, name: name.trimmingCharacters(in: .whitespaces),
                      category: category, brand: brand, model: model,
                      installedOn: hasInstall ? installedOn : nil,
                      lifespanYears: hasInstall ? lifespan : 0, notes: notes)
        a.house = PersistenceController.shared.ensureHouse()
        for m in media { let p = Photo(context: context, data: m.data, isVideo: m.isVideo); p.asset = a }
        for person in people {
            let link = ContactLink(context: context, roleLabel: person.role, contractor: person.contractor)
            link.asset = a
        }
        PersistenceController.shared.save()
        dismiss()
    }
}

struct SaveBar: View {
    let disabled: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) { Text("Save") }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(.ultraThinMaterial)
            .disabled(disabled)
            .opacity(disabled ? 0.55 : 1)
    }
}

// MARK: - Catalog picker

struct CatalogSheet: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var added = Set<String>()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Tap to add. Nothing here is added until you choose it — edit or remove any of it later.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Items in a home") {
                    ForEach(Catalog.assets) { item in
                        SuggestionRow(title: item.name, hint: item.hint,
                                      added: added.contains(item.name)) {
                            let a = Asset(context: context, name: item.name, category: item.category,
                                          lifespanYears: item.lifespanYears)
                            a.house = PersistenceController.shared.ensureHouse()
                            PersistenceController.shared.save()
                            added.insert(item.name)
                        }
                    }
                }
                Section("Maintenance schedule") {
                    ForEach(Catalog.tasks) { item in
                        SuggestionRow(title: item.title, hint: subtitle(item),
                                      added: added.contains(item.title)) {
                            let t = MaintenanceTask(context: context, title: item.title, category: item.category,
                                                    intervalCount: item.count, intervalUnit: item.unit, season: item.season)
                            t.house = PersistenceController.shared.ensureHouse()
                            PersistenceController.shared.save()
                            added.insert(item.title)
                        }
                    }
                }
            }
            .navigationTitle("Suggestions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func subtitle(_ t: CatalogTask) -> String {
        if t.count == 0, let s = t.season { return "\(s.emoji) \(s.rawValue) · \(t.hint)" }
        return "Every \(t.count) \(t.unit.name(t.count)) · \(t.hint)"
    }
}

struct SuggestionRow: View {
    let title: String
    let hint: String
    let added: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary)
                    Text(hint).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
                    .foregroundStyle(added ? .green : Color.accentColor)
            }
        }
    }
}

// MARK: - tag helpers

func parseTags(_ s: String) -> [String] {
    s.split(separator: ",")
        .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        .filter { !$0.isEmpty }
}

func tagNamed(_ name: String, context: NSManagedObjectContext) -> Tag {
    let req = Tag.fetchRequest()
    req.predicate = NSPredicate(format: "name == %@", name)
    req.fetchLimit = 1
    if let existing = try? context.fetch(req).first { return existing }
    let t = Tag(context: context)
    t.name = name
    return t
}
