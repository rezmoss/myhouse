import SwiftUI
import CoreData
import PhotosUI

// MARK: - List / add floor plans

struct FloorPlanHomeView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \FloorPlan.createdAt, ascending: true)])
    private var plans: FetchedResults<FloorPlan>
    @State private var pick: PhotosPickerItem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Add a sketch, photo, or screenshot of your layout, then drop pins on exactly where things are.")
                    .font(.system(size: 14)).foregroundStyle(Brand.inkSecondary)

                ForEach(plans) { plan in
                    NavigationLink { FloorPlanDetail(plan: plan) } label: { FloorPlanCard(plan: plan) }
                        .buttonStyle(.plain)
                }

                PhotosPicker(selection: $pick, matching: .images) {
                    HStack(spacing: 12) {
                        Image(systemName: "plus")
                        Text(plans.isEmpty ? "Add a floor plan" : "Add another floor").font(.system(size: 16, weight: .semibold))
                        Spacer()
                    }
                    .foregroundStyle(Brand.accent)
                    .padding(16).frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Brand.accent.opacity(0.10)))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Brand.accent.opacity(0.25), lineWidth: 0.8))
                }
            }
            .padding(20).padding(.bottom, 84)
        }
        .luxBackground()
        .navigationTitle("Floor plan")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    let plan = FloorPlan(context: context)
                    plan.name = "Floor plan"; plan.imageData = data; plan.createdAt = Date()
                    plan.house = PersistenceController.shared.ensureHouse()
                    PersistenceController.shared.save()
                }
                pick = nil
            }
        }
    }
}

struct FloorPlanCard: View {
    @ObservedObject var plan: FloorPlan
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let d = plan.imageData, let img = UIImage(data: d) {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(height: 160).frame(maxWidth: .infinity).clipped()
            }
            HStack {
                Text(plan.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Brand.ink)
                Spacer()
                Label("\(plan.pinList.count)", systemImage: "mappin")
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(Brand.accent)
            }
            .padding(14)
        }
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Brand.surface))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Brand.line, lineWidth: 0.6))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 6)
    }
}

// MARK: - The interactive canvas

struct FloorPlanDetail: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var plan: FloorPlan
    @State private var addMode = false
    @State private var editing: Pin?
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private var image: UIImage? { plan.imageData.flatMap(UIImage.init(data:)) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text(addMode ? "Tap the plan where the item is." : "Tap a pin to edit it, or tap “Add pin”.")
                    .font(.system(size: 13))
                    .foregroundStyle(addMode ? Brand.accent : Brand.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let img = image {
                    Image(uiImage: img).resizable().scaledToFit()
                        .overlay {
                            GeometryReader { geo in
                                ZStack(alignment: .topLeading) {
                                    if addMode {
                                        Rectangle().fill(Color.black.opacity(0.001))
                                            .contentShape(Rectangle())
                                            .onTapGesture(coordinateSpace: .local) { loc in
                                                addPin(loc.x / geo.size.width, loc.y / geo.size.height)
                                            }
                                    }
                                    ForEach(plan.pinList) { pin in
                                        PinMarker(pin: pin)
                                            .position(x: pin.x * geo.size.width, y: pin.y * geo.size.height)
                                            .onTapGesture { editing = pin }
                                    }
                                }
                            }
                        }
                        .scaleEffect(scale)
                        .offset(offset)
                        .gesture(
                            MagnificationGesture()
                                .onChanged { scale = min(max(lastScale * $0, 1), 5) }
                                .onEnded { _ in lastScale = scale; if scale == 1 { withAnimation { offset = .zero; lastOffset = .zero } } }
                                .simultaneously(with: DragGesture()
                                    .onChanged { v in if scale > 1 { offset = CGSize(width: lastOffset.width + v.translation.width, height: lastOffset.height + v.translation.height) } }
                                    .onEnded { _ in lastOffset = offset })
                        )
                        .onTapGesture(count: 2) {
                            withAnimation { scale = 1; lastScale = 1; offset = .zero; lastOffset = .zero }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Brand.line, lineWidth: 0.6))
                }
            }
            .padding(20).padding(.bottom, 84)
        }
        .luxBackground()
        .navigationTitle(plan.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { withAnimation { addMode.toggle() } } label: {
                    Label(addMode ? "Done" : "Add pin", systemImage: addMode ? "checkmark" : "mappin.and.ellipse")
                        .font(.system(size: 15, weight: .semibold))
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Button(role: .destructive) {
                        context.delete(plan); PersistenceController.shared.save(); dismiss()
                    } label: { Label("Delete floor plan", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(item: $editing) { pin in PinEditor(pin: pin) }
    }

    private func addPin(_ nx: Double, _ ny: Double) {
        let pin = Pin(context: context)
        pin.x = min(max(nx, 0), 1); pin.y = min(max(ny, 0), 1)
        pin.label = ""; pin.createdAt = Date(); pin.plan = plan
        PersistenceController.shared.save()
        addMode = false
        editing = pin
    }
}

struct PinMarker: View {
    @ObservedObject var pin: Pin
    var body: some View {
        VStack(spacing: 3) {
            if !pin.label.isEmpty {
                Text(pin.label)
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(Brand.ink)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Brand.surface))
                    .overlay(Capsule().strokeBorder(Brand.line, lineWidth: 0.6))
                    .fixedSize()
            }
            Image(systemName: "mappin.circle.fill")
                .font(.system(size: 30))
                .foregroundStyle(Brand.accent)
                .background(Circle().fill(.white).padding(4))
                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
        }
    }
}

// MARK: - Edit a pin

struct PinEditor: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var pin: Pin
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Place.title, ascending: true)])
    private var places: FetchedResults<Place>

    var body: some View {
        NavigationStack {
            Form {
                Section("Label") {
                    TextField("e.g. Water shutoff, Attic hatch", text: $pin.label)
                }
                Section("Link to a manual item (optional)") {
                    Picker("Item", selection: $pin.place) {
                        Text("None").tag(Place?.none)
                        ForEach(places) { p in Text(p.title).tag(Optional(p)) }
                    }
                    .onChange(of: pin.place) { _, newValue in
                        if pin.label.isEmpty, let t = newValue?.title { pin.label = t }
                    }
                }
                if let p = pin.place, !p.location.isEmpty {
                    Section("Where") { Text(p.location).foregroundStyle(Brand.inkSecondary) }
                }
                Section {
                    Button(role: .destructive) {
                        context.delete(pin); PersistenceController.shared.save(); dismiss()
                    } label: { Label("Remove pin", systemImage: "trash") }
                }
            }
            .luxForm()
            .navigationTitle("Pin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { PersistenceController.shared.save(); dismiss() }
                }
            }
        }
    }
}
