import SwiftUI
import CoreData

struct Section_<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StatusDot: View {
    let status: HealthStatus
    var body: some View {
        Circle()
            .fill(status.tint)
            .frame(width: 9, height: 9)
            .overlay(Circle().stroke(status.tint.opacity(0.25), lineWidth: 4).scaleEffect(1.9))
    }
}

struct TaskRow: View {
    @Environment(\.managedObjectContext) private var context
    @ObservedObject var task: MaintenanceTask

    var body: some View {
        NavigationLink {
            TaskDetail(task: task)
        } label: {
            HStack(spacing: 14) {
                StatusDot(status: task.status.color)
                VStack(alignment: .leading, spacing: 3) {
                    Text(task.title).font(.system(size: 16, weight: .medium)).foregroundStyle(Brand.ink)
                    Text(subtitle).font(.system(size: 13)).foregroundStyle(Brand.inkSecondary)
                }
                Spacer(minLength: 8)
                Button {
                    withAnimation { task.markDone(context: context) }
                    PersistenceController.shared.save()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Brand.green)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Brand.green.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
            .luxCard()
        }
        .buttonStyle(.plain)
    }

    private var subtitle: String {
        if let asset = task.asset { return "\(asset.name) · " + dueText }
        return dueText.isEmpty ? "Not scheduled" : dueText.trimmingCharacters(in: .whitespaces)
    }
    private var dueText: String {
        switch task.status {
        case .overdue:
            if let d = task.daysLeft { return "Overdue by \(-d) day\(-d == 1 ? "" : "s")" }
            return "Overdue"
        case .soon, .ok:
            if let d = task.daysLeft { return d == 0 ? "Due today" : "Due in \(d) day\(d == 1 ? "" : "s")" }
            return ""
        case .unscheduled:
            if !task.isScheduled, let s = task.season { return "\(s.emoji) \(s.rawValue) task" }
            return "Tap to set last done"
        }
    }
}

struct ReplacementRow: View {
    @ObservedObject var asset: Asset
    var body: some View {
        NavigationLink {
            AssetDetail(asset: asset)
        } label: {
            HStack(spacing: 14) {
                StatusDot(status: replacementStatus)
                VStack(alignment: .leading, spacing: 3) {
                    Text(asset.name).font(.system(size: 16, weight: .medium)).foregroundStyle(Brand.ink)
                    if let y = asset.replacementYear {
                        Text("Plan to replace around \(String(y))").font(.system(size: 13)).foregroundStyle(Brand.inkSecondary)
                    }
                }
                Spacer()
                if let y = asset.replacementYear {
                    Text(String(y)).font(.display(18, .medium)).foregroundStyle(Brand.gold)
                }
            }
            .luxCard()
        }
        .buttonStyle(.plain)
    }
    private var replacementStatus: HealthStatus {
        guard let y = asset.replacementYear else { return .green }
        let now = Calendar.current.component(.year, from: Date())
        if y <= now { return .red }
        if y - now <= 2 { return .amber }
        return .green
    }
}

// A category chooser: preset list + any categories already in use + a custom entry.
struct CategoryField: View {
    @Binding var category: String
    var used: [String] = []
    @State private var showCustom = false
    @State private var customText = ""

    private var options: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for c in Catalog.itemCategories + used where !c.isEmpty && seen.insert(c).inserted { out.append(c) }
        if !category.isEmpty && seen.insert(category).inserted { out.append(category) }
        return out
    }

    var body: some View {
        Menu {
            ForEach(options, id: \.self) { c in
                Button { category = c } label: {
                    if c == category { Label(c, systemImage: "checkmark") } else { Text(c) }
                }
            }
            Divider()
            Button { showCustom = true } label: { Label("Custom…", systemImage: "plus") }
            if !category.isEmpty {
                Button(role: .destructive) { category = "" } label: { Label("Clear", systemImage: "xmark") }
            }
        } label: {
            HStack {
                Text("Category")
                Spacer()
                Text(category.isEmpty ? "Choose" : category)
                    .foregroundStyle(category.isEmpty ? .secondary : .primary)
                Image(systemName: "chevron.up.chevron.down").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .alert("New category", isPresented: $showCustom) {
            TextField("Category name", text: $customText)
            Button("Add") {
                let t = customText.trimmingCharacters(in: .whitespaces)
                if !t.isEmpty { category = t }
                customText = ""
            }
            Button("Cancel", role: .cancel) { customText = "" }
        }
    }
}

struct TagChip: View {
    let text: String
    var body: some View {
        Text("#\(text)")
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background(Capsule().fill(Brand.gold.opacity(0.12)))
            .overlay(Capsule().strokeBorder(Brand.gold.opacity(0.25), lineWidth: 0.6))
            .foregroundStyle(Brand.gold)
    }
}
