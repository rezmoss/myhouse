import SwiftUI
import CoreData

struct DashboardView: View {
    @FetchRequest(sortDescriptors: []) private var tasks: FetchedResults<MaintenanceTask>
    @FetchRequest(sortDescriptors: []) private var assets: FetchedResults<Asset>
    @FetchRequest(sortDescriptors: []) private var places: FetchedResults<Place>
    @FetchRequest(sortDescriptors: []) private var contractors: FetchedResults<Contractor>
    @AppStorage("wizardSkipped") private var skippedRaw = ""

    private var wizardDone: Int {
        wizardDoneCount(WizardData(places: Array(places), assets: Array(assets),
                                   tasks: Array(tasks), contractors: Array(contractors)),
                        skipped: parseSkipped(skippedRaw))
    }

    private var season: Season { .current }

    private var overdue: [MaintenanceTask] {
        tasks.filter { $0.status == .overdue }.sorted { ($0.daysLeft ?? 0) < ($1.daysLeft ?? 0) }
    }
    private var soon: [MaintenanceTask] {
        tasks.filter { $0.status == .soon }.sorted { ($0.daysLeft ?? 0) < ($1.daysLeft ?? 0) }
    }
    private var seasonal: [MaintenanceTask] {
        tasks.filter { !$0.isScheduled && $0.season == season }
    }
    private var replacements: [Asset] {
        assets.filter { $0.replacementYear != nil }.sorted { ($0.replacementYear ?? 0) < ($1.replacementYear ?? 0) }
    }
    private var upNext: [MaintenanceTask] { Array((overdue + soon + seasonal).prefix(8)) }

    private var health: HealthStatus {
        if !overdue.isEmpty { return .red }
        if !soon.isEmpty || !seasonal.isEmpty { return .amber }
        return .green
    }
    private var attention: Int { overdue.count + soon.count + seasonal.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 26) {
                    HeroPanel(status: health, attention: attention,
                              overdue: overdue.count, things: assets.count, scheduled: tasks.count)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)

                    if wizardDone < setupSteps.count {
                        WizardProgressCard(done: wizardDone, total: setupSteps.count)
                            .padding(.horizontal, 20)
                    }

                    StatStrip(overdue: overdue.count, soon: soon.count + seasonal.count, items: assets.count)
                        .padding(.horizontal, 20)

                    if !upNext.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionLabel("Up next").padding(.horizontal, 24)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    ForEach(upNext) { UpNextCard(task: $0) }
                                }
                                .padding(.horizontal, 20)
                            }
                        }
                    }

                    if !replacements.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionLabel("Replacement outlook").padding(.horizontal, 4)
                            ForEach(replacements.prefix(4)) { ReplacementRow(asset: $0) }
                        }
                        .padding(.horizontal, 20)
                    }

                    if tasks.isEmpty && assets.isEmpty {
                        EmptyHome().padding(.horizontal, 20)
                    }
                }
                .padding(.bottom, 100)
            }
            .luxBackground()
            .navigationTitle("myhouse")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { SyncBadge() } }
        }
    }
}

// MARK: - Hero "concierge" panel (dark gradient, gauge, depth)

struct HeroPanel: View {
    let status: HealthStatus
    let attention: Int
    let overdue: Int
    let things: Int
    let scheduled: Int

    private var headline: String {
        switch status {
        case .green: return "All clear"
        case .amber: return "A few to tend"
        case .red:   return "Needs you"
        }
    }
    private var sub: String {
        if attention == 0 { return "Your home is in good order." }
        if overdue > 0 { return "\(overdue) overdue • \(attention - overdue) coming up." }
        return "\(attention) coming up soon."
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Base gradient
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(
                    LinearGradient(colors: [Brand.heroTop, Brand.heroBottom],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
            // Light glow
            Circle().fill(Color.white.opacity(0.22)).frame(width: 230, height: 230)
                .blur(radius: 70).offset(x: 170, y: -80)
            // Watermark
            Image(systemName: "house.fill")
                .font(.system(size: 190))
                .foregroundStyle(.white.opacity(0.06))
                .offset(x: 150, y: 60)

            HStack(alignment: .center, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("MY HOUSE")
                        .font(.system(size: 11, weight: .semibold)).tracking(2.4)
                        .foregroundStyle(.white.opacity(0.75))
                    Text(headline)
                        .font(.display(34, .bold))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.8)
                    Text(sub)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.62))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Gauge(status: status, attention: attention)
            }
            .padding(26)
        }
        .frame(height: 210)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: .black.opacity(0.28), radius: 22, y: 14)
    }
}

struct Gauge: View {
    let status: HealthStatus
    let attention: Int

    private var fill: CGFloat {
        switch status {
        case .green: return 1.0
        case .amber: return 0.6
        case .red:   return 0.32
        }
    }
    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.10), lineWidth: 9)
            Circle()
                .trim(from: 0, to: fill)
                .stroke(
                    AngularGradient(colors: [status.tint.opacity(0.7), status.tint, .white],
                                    center: .center),
                    style: StrokeStyle(lineWidth: 9, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                if attention == 0 {
                    Image(systemName: "checkmark").font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                } else {
                    Text("\(attention)").font(.display(30, .semibold)).foregroundStyle(.white)
                    Text(attention == 1 ? "item" : "items")
                        .font(.system(size: 10, weight: .medium)).tracking(1)
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
        .frame(width: 92, height: 92)
    }
}

// MARK: - Stat tiles

struct StatStrip: View {
    let overdue: Int
    let soon: Int
    let items: Int
    var body: some View {
        HStack(spacing: 12) {
            StatTile(value: overdue, label: "Overdue", icon: "exclamationmark.triangle.fill",
                     tint: overdue > 0 ? Brand.red : Brand.inkSecondary)
            StatTile(value: soon, label: "Coming up", icon: "clock.fill",
                     tint: soon > 0 ? Brand.amber : Brand.inkSecondary)
            StatTile(value: items, label: "Items", icon: "shippingbox.fill", tint: Brand.gold)
        }
    }
}

struct StatTile: View {
    let value: Int
    let label: String
    let icon: String
    let tint: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).font(.system(size: 15)).foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(Circle().fill(tint.opacity(0.12)))
            Text("\(value)").font(.display(26, .semibold)).foregroundStyle(Brand.ink)
            Text(label).font(.system(size: 12, weight: .medium)).foregroundStyle(Brand.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Brand.surface)
                .shadow(color: .black.opacity(0.05), radius: 10, y: 6)
        )
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Brand.line, lineWidth: 0.6))
    }
}

// MARK: - Up next carousel card

struct UpNextCard: View {
    @Environment(\.managedObjectContext) private var context
    @ObservedObject var task: MaintenanceTask

    var body: some View {
        NavigationLink {
            TaskDetail(task: task)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    StatusDot(status: task.status.color)
                    Spacer()
                    Image(systemName: iconName).font(.system(size: 14)).foregroundStyle(Brand.gold)
                }
                Spacer(minLength: 12)
                Text(task.title)
                    .font(.display(18, .medium)).foregroundStyle(Brand.ink)
                    .lineLimit(2).multilineTextAlignment(.leading)
                Text(due).font(.system(size: 12, weight: .medium)).foregroundStyle(task.status.color.tint)
                    .padding(.top, 6)
                if let a = task.asset {
                    Text(a.name).font(.system(size: 11)).foregroundStyle(Brand.inkSecondary).padding(.top, 2)
                }
            }
            .padding(16)
            .frame(width: 170, height: 150, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Brand.surface)
                    .shadow(color: .black.opacity(0.06), radius: 12, y: 7)
            )
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Brand.line, lineWidth: 0.6))
        }
        .buttonStyle(.plain)
    }

    private var iconName: String {
        switch task.category {
        case "HVAC": return "wind"
        case "Plumbing": return "drop.fill"
        case "Safety": return "flame.fill"
        case "Pool": return "figure.pool.swim"
        case "Exterior": return "house.fill"
        default: return "wrench.adjustable.fill"
        }
    }
    private var due: String {
        switch task.status {
        case .overdue:
            if let d = task.daysLeft { return "Overdue \(-d)d" }
            return "Overdue"
        case .soon, .ok:
            if let d = task.daysLeft { return d == 0 ? "Due today" : "Due in \(d)d" }
            return "Scheduled"
        case .unscheduled:
            if let s = task.season { return "\(s.emoji) \(s.rawValue.capitalized)" }
            return "Seasonal"
        }
    }
}

struct EmptyHome: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "house.lodge")
                .font(.system(size: 40, weight: .light)).foregroundStyle(Brand.gold)
            Text("Your home, beautifully kept.")
                .font(.display(20, .semibold)).foregroundStyle(Brand.ink)
            Text("Tap ➕ to jot a note or snap a photo, or open House to add what you'd like to keep an eye on.")
                .font(.system(size: 14)).foregroundStyle(Brand.inkSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 20).padding(.horizontal, 8)
    }
}
