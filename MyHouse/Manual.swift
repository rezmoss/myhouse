import SwiftUI
import CoreData
import PhotosUI
import LocalAuthentication

// MARK: - Emergency screen (Water / Gas / Power)

struct EmergencyView: View {
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Place.createdAt, ascending: true)])
    private var places: FetchedResults<Place>

    private func place(for t: ShutoffType) -> Place? {
        places.first { $0.shutoffRaw == t.rawValue }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("If something's wrong — a burst pipe, a gas smell, sparks — find the shutoff fast. Set these up once when all is calm.")
                    .font(.system(size: 14)).foregroundStyle(Brand.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ForEach(ShutoffType.allCases) { type in
                    EmergencyCard(type: type, place: place(for: type))
                }
            }
            .padding(20)
            .padding(.bottom, 84)
        }
        .luxBackground()
        .navigationTitle("Emergency")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct EmergencyCard: View {
    let type: ShutoffType
    let place: Place?

    private var colors: [Color] {
        switch type {
        case .water:    return [Color(hex: 0x2563EB), Color(hex: 0x1E40AF)]
        case .gas:      return [Color(hex: 0xF97316), Color(hex: 0xC2410C)]
        case .electric: return [Color(hex: 0xF59E0B), Color(hex: 0xB45309)]
        }
    }

    var body: some View {
        NavigationLink {
            if let place { PlaceDetail(place: place) }
            else { AddPlaceForm(presetKind: .shutoff, presetShutoff: type, presetTitle: "Main \(type.label.lowercased()) shutoff") }
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Image(systemName: type.icon).font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 56)
                        .background(Circle().fill(.white.opacity(0.2)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(type.label).font(.display(24, .bold)).foregroundStyle(.white)
                        Text(place == nil ? "Not set — tap to add" :
                                (place!.location.isEmpty ? "Tap for photo & steps" : place!.location))
                            .font(.system(size: 14)).foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: place == nil ? "plus.circle.fill" : "chevron.right")
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: colors[0].opacity(0.35), radius: 14, y: 8)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Places list (the whole manual, grouped by kind)

struct PlacesListView: View {
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Place.title, ascending: true)])
    private var places: FetchedResults<Place>
    @FetchRequest(sortDescriptors: []) private var assets: FetchedResults<Asset>
    @FetchRequest(sortDescriptors: []) private var tasks: FetchedResults<MaintenanceTask>
    @FetchRequest(sortDescriptors: []) private var contractors: FetchedResults<Contractor>
    @State private var showAdd = false

    private var guide: String {
        Handoff.guide(places: Array(places), assets: Array(assets),
                      tasks: Array(tasks), contractors: Array(contractors))
    }

    private var groups: [(PlaceKind, [Place])] {
        PlaceKind.allCases.compactMap { kind in
            let items = places.filter { $0.kind == kind }
            return items.isEmpty ? nil : (kind, items)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                NavigationLink { FloorPlanHomeView() } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "map.fill").font(.system(size: 18)).foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.accent))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Floor plan").font(.system(size: 16, weight: .semibold)).foregroundStyle(Brand.ink)
                            Text("Drop pins where things are").font(.system(size: 13)).foregroundStyle(Brand.inkSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Brand.inkSecondary.opacity(0.5))
                    }
                    .luxCard()
                }
                .buttonStyle(.plain)

                if places.isEmpty {
                    EmptyManual()
                } else {
                    ForEach(groups, id: \.0) { kind, items in
                        Section_(kind.label) {
                            ForEach(items) { PlaceRow(place: $0) }
                        }
                    }
                }
            }
            .padding(20)
            .padding(.bottom, 84)
        }
        .luxBackground()
        .navigationTitle("Home manual")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if !places.isEmpty {
                    ShareLink(item: guide) { Image(systemName: "square.and.arrow.up") }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAdd) { NavigationStack { AddPlaceForm() } }
    }
}

struct EmptyManual: View {
    @State private var showAdd = false
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "map.fill").font(.system(size: 38)).foregroundStyle(Brand.accent)
            Text("Map your home").font(.display(20, .bold)).foregroundStyle(Brand.ink)
            Text("Save where things are and how they work — shutoffs, the attic hatch, the breaker panel, Wi-Fi, paint colors. Find it in seconds, forever.")
                .font(.system(size: 14)).foregroundStyle(Brand.inkSecondary)
                .multilineTextAlignment(.center)
            Button { showAdd = true } label: { Text("Add the first one") }
                .buttonStyle(PrimaryButtonStyle()).padding(.top, 4)
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $showAdd) { NavigationStack { AddPlaceForm() } }
    }
}

struct PlaceRow: View {
    @ObservedObject var place: Place
    var body: some View {
        NavigationLink {
            PlaceDetail(place: place)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: place.kind.icon).font(.system(size: 16))
                    .foregroundStyle(Brand.accent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Brand.accent.opacity(0.12)))
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(place.title).font(.system(size: 16, weight: .medium)).foregroundStyle(Brand.ink)
                        if place.isSecret { Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(Brand.inkSecondary) }
                    }
                    if !place.location.isEmpty {
                        Text(place.location).font(.system(size: 13)).foregroundStyle(Brand.inkSecondary).lineLimit(1)
                    }
                }
                Spacer()
                if !place.photoList.isEmpty {
                    Image(systemName: "photo.fill").font(.caption).foregroundStyle(Brand.inkSecondary.opacity(0.5))
                }
            }
            .luxCard()
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Place detail

struct PlaceDetail: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var place: Place
    @State private var picks: [PhotosPickerItem] = []
    @State private var unlocked = false

    var body: some View {
        Form {
            Section {
                PlaceHero(place: place)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section("Where it is") {
                TextField("e.g. Basement, behind the furnace", text: $place.location, axis: .vertical)
                    .lineLimit(1...3)
            }

            mediaSection(photos: place.photoList, picks: $picks) { p in p.place = place }

            Section(place.kind == .code ? "Details" : "Notes & how-to") {
                if place.isSecret && !unlocked {
                    Button {
                        authenticate { unlocked = $0 }
                    } label: {
                        Label("Unlock with Face ID", systemImage: "lock.fill")
                    }
                } else {
                    TextField("Steps, values, anything to remember…", text: $place.details, axis: .vertical)
                        .lineLimit(3...12)
                }
            }

            if place.kind == .panel {
                BreakerEditor(place: place)
            }

            Section {
                Toggle("Keep private (Face ID)", isOn: $place.isSecret)
                Button(role: .destructive) {
                    context.delete(place); PersistenceController.shared.save(); dismiss()
                } label: { Label("Delete", systemImage: "trash") }
            }
        }
        .luxForm()
        .navigationTitle(place.title)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { PersistenceController.shared.save() }
    }
}

struct PlaceHero: View {
    @ObservedObject var place: Place
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: place.kind.icon).font(.system(size: 24)).foregroundStyle(.white)
                .frame(width: 56, height: 56).background(Circle().fill(.white.opacity(0.2)))
            VStack(alignment: .leading, spacing: 3) {
                Text(place.title).font(.display(22, .bold)).foregroundStyle(.white)
                Text(place.kind.label).font(.system(size: 13)).foregroundStyle(.white.opacity(0.8))
            }
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Brand.heroTop, Brand.heroBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

// MARK: - Breaker mapper

struct BreakerEditor: View {
    @Environment(\.managedObjectContext) private var context
    @ObservedObject var place: Place

    var body: some View {
        Section("Breaker map") {
            ForEach(place.breakerList) { b in
                BreakerRow(breaker: b)
            }
            .onDelete { idx in
                let list = place.breakerList
                for i in idx { context.delete(list[i]) }
                PersistenceController.shared.save()
            }
            Button {
                let b = Breaker(context: context)
                b.number = Int32((place.breakerList.map { Int($0.number) }.max() ?? 0) + 1)
                b.label = ""; b.place = place
                PersistenceController.shared.save()
            } label: { Label("Add breaker", systemImage: "plus") }
        }
    }
}

struct BreakerRow: View {
    @ObservedObject var breaker: Breaker
    var body: some View {
        HStack(spacing: 12) {
            Text("\(breaker.number)")
                .font(.system(size: 14, weight: .bold)).foregroundStyle(Brand.accent)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Brand.accent.opacity(0.12)))
            TextField("What it controls", text: $breaker.label)
                .onSubmit { PersistenceController.shared.save() }
        }
    }
}

// MARK: - Add place

struct AddPlaceForm: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss

    var presetKind: PlaceKind = .shutoff
    var presetShutoff: ShutoffType? = nil
    var presetTitle: String = ""

    @State private var title = ""
    @State private var kind: PlaceKind = .shutoff
    @State private var location = ""
    @State private var details = ""
    @State private var shutoff: ShutoffType? = nil
    @State private var isSecret = false
    @State private var picks: [PhotosPickerItem] = []
    @State private var media: [LoadedMedia] = []
    @State private var started = false

    var body: some View {
        Form {
            Section {
                TextField("Name, e.g. Main water shutoff", text: $title)
                Picker("Type", selection: $kind) {
                    ForEach(PlaceKind.allCases) { Text($0.label).tag($0) }
                }
            }
            if kind == .shutoff {
                Section("Emergency shutoff") {
                    Picker("Shuts off", selection: $shutoff) {
                        Text("Not an emergency shutoff").tag(ShutoffType?.none)
                        ForEach(ShutoffType.allCases) { Text($0.label).tag(Optional($0)) }
                    }
                }
            }
            Section("Where it is") {
                TextField("e.g. Basement, behind the furnace", text: $location, axis: .vertical).lineLimit(1...3)
            }
            MediaPickerSection(picks: $picks, loaded: $media)
            Section("Notes & how-to (optional)") {
                TextField("Steps, values, what to do…", text: $details, axis: .vertical).lineLimit(3...8)
            }
            Section {
                Toggle("Keep private (Face ID)", isOn: $isSecret)
            }
        }
        .luxForm()
        .navigationTitle("Add to manual")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            SaveBar(disabled: title.isEmpty, action: save)
        }
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .onAppear {
            guard !started else { return }
            started = true
            kind = presetKind; shutoff = presetShutoff; title = presetTitle
        }
    }

    private func save() {
        let p = Place(context: context, title: title.trimmingCharacters(in: .whitespaces),
                      kind: kind, location: location, details: details,
                      shutoff: kind == .shutoff ? shutoff : nil, isSecret: isSecret)
        p.house = PersistenceController.shared.ensureHouse()
        for m in media { let ph = Photo(context: context, data: m.data, isVideo: m.isVideo); ph.place = p }
        PersistenceController.shared.save()
        dismiss()
    }
}

// MARK: - Biometric gate

func authenticate(_ completion: @escaping (Bool) -> Void) {
    let ctx = LAContext()
    var err: NSError?
    if ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) {
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock to view this private item") { ok, _ in
            DispatchQueue.main.async { completion(ok) }
        }
    } else {
        completion(true) // no passcode/biometrics set up — don't lock the user out
    }
}
