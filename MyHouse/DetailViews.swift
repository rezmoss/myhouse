import SwiftUI
import CoreData
import PhotosUI

struct TaskDetail: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var task: MaintenanceTask
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Asset.name, ascending: true)])
    private var allAssets: FetchedResults<Asset>
    @State private var doneDate = Date()
    @State private var doneNote = ""
    @State private var picks: [PhotosPickerItem] = []

    private var scheduled: Binding<Bool> {
        Binding(get: { task.isScheduled },
                set: { task.intervalCount = $0 ? max(1, task.intervalCount) : 0 })
    }
    private var intervalCount: Binding<Int> {
        Binding(get: { Int(task.intervalCount) }, set: { task.intervalCount = Int32($0) })
    }
    private var intervalUnit: Binding<IntervalUnit> {
        Binding(get: { task.intervalUnit }, set: { task.intervalUnitRaw = $0.rawValue })
    }

    var body: some View {
        Form {
            Section {
                TaskHero(task: task, statusText: statusText)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section("Details") {
                TextField("Title", text: $task.title)
                TextField("Category (optional)", text: $task.category)
                Toggle("Repeats on a schedule", isOn: scheduled)
                if task.isScheduled {
                    Stepper("Every \(task.intervalCount) \(task.intervalUnit.name(Int(task.intervalCount)))",
                            value: intervalCount, in: 1...99)
                    Picker("Unit", selection: intervalUnit) {
                        ForEach(IntervalUnit.allCases) { Text($0.name(Int(task.intervalCount)).capitalized).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Picker("On item", selection: $task.asset) {
                    Text("None").tag(Asset?.none)
                    ForEach(allAssets) { Text($0.name).tag(Optional($0)) }
                }
                if let next = task.nextDue {
                    LabeledContent("Next due", value: next.formatted(date: .abbreviated, time: .omitted))
                }
            }

            Section("Mark done") {
                DatePicker("Date", selection: $doneDate, displayedComponents: .date)
                TextField("Note (optional)", text: $doneNote)
                Button {
                    task.markDone(on: doneDate, note: doneNote, context: context)
                    PersistenceController.shared.save()
                    doneNote = ""
                } label: { Label("Mark done", systemImage: "checkmark.circle.fill") }
            }

            mediaSection(photos: task.photoList, picks: $picks) { p in p.task = task }
            PeopleSection(links: task.contactList) { $0.task = task }

            Section("Notes / how-to") {
                TextField("Steps, tips, the contractor's advice…", text: $task.notes, axis: .vertical)
                    .lineLimit(2...10)
            }

            if !task.historyList.isEmpty {
                Section("History") {
                    ForEach(task.historyList.sorted { ($0.doneOn ?? .distantPast) > ($1.doneOn ?? .distantPast) }) { h in
                        VStack(alignment: .leading, spacing: 2) {
                            Text((h.doneOn ?? Date()).formatted(date: .abbreviated, time: .omitted))
                            if !h.note.isEmpty { Text(h.note).font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                }
            }

            Section {
                Button(role: .destructive) {
                    context.delete(task); PersistenceController.shared.save(); dismiss()
                } label: { Label("Delete from schedule", systemImage: "trash") }
            }
        }
        .luxForm()
        .navigationTitle(task.title.isEmpty ? "Task" : task.title)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { PersistenceController.shared.save() }
    }

    private var statusText: String {
        switch task.status {
        case .overdue:
            if let d = task.daysLeft { return "Overdue by \(-d) days" }
            return "Overdue"
        case .soon, .ok:
            if let d = task.daysLeft { return d == 0 ? "Due today" : "Due in \(d) days" }
            return "Scheduled"
        case .unscheduled:
            if !task.isScheduled, let s = task.season { return "\(s.emoji) \(s.rawValue) — seasonal" }
            return "No last-done date yet"
        }
    }
}

struct AssetDetail: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var asset: Asset
    @State private var picks: [PhotosPickerItem] = []

    private var hasInstall: Binding<Bool> {
        Binding(get: { asset.installedOn != nil },
                set: { asset.installedOn = $0 ? (asset.installedOn ?? Date()) : nil })
    }
    private var installedOn: Binding<Date> {
        Binding(get: { asset.installedOn ?? Date() }, set: { asset.installedOn = $0 })
    }
    private var lifespan: Binding<Int> {
        Binding(get: { Int(asset.lifespanYears) }, set: { asset.lifespanYears = Int32($0) })
    }

    var body: some View {
        Form {
            Section {
                AssetHero(asset: asset)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section("Details") {
                TextField("Name", text: $asset.name)
                CategoryField(category: $asset.category)
                TextField("Brand", text: $asset.brand)
                TextField("Model / serial", text: $asset.model)
                Toggle("Track install date & lifespan", isOn: hasInstall)
                if asset.installedOn != nil {
                    DatePicker("Installed", selection: installedOn, displayedComponents: .date)
                    Stepper(asset.lifespanYears > 0 ? "Lifespan: \(asset.lifespanYears) yr" : "Lifespan: not set",
                            value: lifespan, in: 0...50)
                    if let y = asset.replacementYear {
                        LabeledContent("Replace around", value: String(y))
                    }
                }
            }
            Section("Notes") {
                TextField("Anything to remember", text: $asset.notes, axis: .vertical).lineLimit(2...8)
            }

            mediaSection(photos: asset.photoList, picks: $picks) { p in p.asset = asset }
            PeopleSection(links: asset.contactList) { $0.asset = asset }

            if !asset.taskList.isEmpty {
                Section("Maintenance schedule") {
                    ForEach(asset.taskList) { t in NavigationLink(t.title) { TaskDetail(task: t) } }
                }
            }

            Section {
                Button(role: .destructive) {
                    context.delete(asset); PersistenceController.shared.save(); dismiss()
                } label: { Label("Delete item", systemImage: "trash") }
            }
        }
        .luxForm()
        .navigationTitle(asset.name.isEmpty ? "Item" : asset.name)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { PersistenceController.shared.save() }
    }
}

struct NoteDetail: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var note: Note
    @State private var picks: [PhotosPickerItem] = []
    @State private var newTag = ""

    var body: some View {
        Form {
            Section("Note") {
                TextField("Title", text: $note.title)
                TextField("Write anything…", text: $note.body, axis: .vertical).lineLimit(3...15)
            }
            mediaSection(photos: note.photoList, picks: $picks) { p in p.note = note }
            Section("Tags") {
                if !note.tagList.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(note.tagList.sorted { $0.name < $1.name }) { tag in
                                Button {
                                    note.mutableSetValue(forKey: "tags").remove(tag)
                                    PersistenceController.shared.save()
                                } label: {
                                    HStack(spacing: 4) { TagChip(text: tag.name); Image(systemName: "xmark.circle.fill").font(.caption2).foregroundStyle(Brand.inkSecondary) }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                HStack {
                    TextField("Add a tag", text: $newTag).autocorrectionDisabled()
                    Button("Add") {
                        for name in parseTags(newTag) {
                            note.mutableSetValue(forKey: "tags").add(tagNamed(name, context: context))
                        }
                        newTag = ""
                        PersistenceController.shared.save()
                    }
                    .disabled(newTag.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            PeopleSection(links: note.contactList) { $0.note = note }
            Section {
                Text("Saved \((note.createdAt ?? Date()).formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
                Button(role: .destructive) {
                    context.delete(note); PersistenceController.shared.save(); dismiss()
                } label: { Label("Delete note", systemImage: "trash") }
            }
        }
        .luxForm()
        .navigationTitle(note.title.isEmpty ? "Note" : note.title)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { note.updatedAt = Date(); PersistenceController.shared.save() }
    }
}

// MARK: - Detail hero headers

struct AssetHero: View {
    @ObservedObject var asset: Asset
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Image(systemName: icon(for: asset.category))
                    .font(.system(size: 22)).foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(.white.opacity(0.18)))
                Spacer()
                if let y = asset.replacementYear {
                    VStack(spacing: 1) {
                        Text("REPLACE").font(.system(size: 9, weight: .bold)).tracking(1.2)
                            .foregroundStyle(.white.opacity(0.7))
                        Text(String(y)).font(.display(18, .bold)).foregroundStyle(.white)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Capsule().fill(.white.opacity(0.16)))
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(asset.name).font(.display(26, .bold)).foregroundStyle(.white)
                if !asset.category.isEmpty {
                    Text(asset.category).font(.system(size: 14)).foregroundStyle(.white.opacity(0.75))
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Brand.heroTop, Brand.heroBottom],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct TaskHero: View {
    @ObservedObject var task: MaintenanceTask
    let statusText: String
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Circle().fill(task.status.color.tint).frame(width: 8, height: 8)
                Text(statusText.uppercased())
                    .font(.system(size: 11, weight: .bold)).tracking(1)
                    .foregroundStyle(task.status.color.tint)
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Capsule().fill(task.status.color.tint.opacity(0.14)))

            Text(task.title).font(.display(24, .bold)).foregroundStyle(Brand.ink)
            HStack(spacing: 14) {
                if task.isScheduled { heroFact("Repeats", task.intervalText.replacingOccurrences(of: "Every ", with: "")) }
                if let a = task.asset { heroFact("On", a.name) }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Brand.surface))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Brand.line, lineWidth: 0.6))
    }
    private func heroFact(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(k.uppercased()).font(.system(size: 9, weight: .bold)).tracking(1).foregroundStyle(Brand.inkSecondary)
            Text(v).font(.system(size: 13, weight: .medium)).foregroundStyle(Brand.ink)
        }
    }
}

@ViewBuilder
func mediaSection(photos: [Photo], picks: Binding<[PhotosPickerItem]>,
                  assign: @escaping (Photo) -> Void) -> some View {
    MediaSectionView(photos: photos, picks: picks, assign: assign)
}

struct MediaSectionView: View {
    @Environment(\.managedObjectContext) private var context
    let photos: [Photo]
    @Binding var picks: [PhotosPickerItem]
    let assign: (Photo) -> Void

    var body: some View {
        Section("Photos & videos") {
            PhotosPicker(selection: $picks, maxSelectionCount: 10,
                         matching: .any(of: [.images, .videos])) {
                Label("Add photos or videos", systemImage: "camera.fill")
            }
            MediaStrip(photos: photos)
        }
        .onChange(of: picks) { _, newValue in
            Task {
                let loaded = await MediaLoader.load(newValue)
                for m in loaded {
                    let p = Photo(context: context, data: m.data, isVideo: m.isVideo)
                    assign(p)
                }
                PersistenceController.shared.save()
                picks = []
            }
        }
    }
}
