import SwiftUI
import CoreData

// MARK: - Step model

// The data the wizard inspects to decide what's already done.
struct WizardData {
    let places: [Place]
    let assets: [Asset]
    let tasks: [MaintenanceTask]
    let contractors: [Contractor]
}

struct SetupStep: Identifiable {
    let id: String
    let section: String
    let title: String
    let help: String
    let icon: String
    let isDone: (WizardData) -> Bool
    let destination: () -> AnyView
}

func parseSkipped(_ s: String) -> Set<String> {
    Set(s.split(separator: ",").map(String.init))
}

// Helpers for the checks.
private func hasShutoff(_ d: WizardData, _ t: ShutoffType) -> Bool { d.places.contains { $0.shutoffRaw == t.rawValue } }
private func hasPlace(_ d: WizardData, titled s: String) -> Bool { d.places.contains { $0.title.lowercased().contains(s) } }
private func hasPlace(_ d: WizardData, kind: PlaceKind) -> Bool { d.places.contains { $0.kind == kind } }
private func hasAsset(_ d: WizardData, named s: String) -> Bool { d.assets.contains { $0.name.lowercased().contains(s) } }
private func hasTask(_ d: WizardData, titled s: String) -> Bool { d.tasks.contains { $0.title.lowercased().contains(s) } }
private func hasPro(_ d: WizardData, trade s: String) -> Bool { d.contractors.contains { $0.trade.lowercased().contains(s) } }

private func place(_ kind: PlaceKind, _ shutoff: ShutoffType?, _ title: String) -> AnyView {
    AnyView(NavigationStack { AddPlaceForm(presetKind: kind, presetShutoff: shutoff, presetTitle: title) })
}
private func asset(_ name: String, _ category: String, _ life: Int) -> AnyView {
    AnyView(NavigationStack { AssetForm(presetName: name, presetCategory: category, presetLifespan: life) })
}
private func pro(_ trade: String) -> AnyView {
    AnyView(NavigationStack { ContractorForm(presetTrade: trade) })
}
private func quickTask(_ title: String, _ help: String, _ taskTitle: String, _ category: String, _ count: Int, _ unit: IntervalUnit) -> AnyView {
    AnyView(NavigationStack { QuickTaskStep(title: title, help: help, taskTitle: taskTitle, category: category, count: count, unit: unit) })
}

// The curated, priority-ordered setup. Safety first (saves life & money), then your
// big systems, then the facts everyone forgets, then your people and paperwork.
let setupSteps: [SetupStep] = [
    // 1) Safety first
    .init(id: "water", section: "Safety first", title: "Main water shutoff",
          help: "A burst pipe floods a room in minutes. Find the valve — usually basement/crawlspace near the meter — snap a photo, note how to turn it.",
          icon: "drop.triangle.fill", isDone: { hasShutoff($0, .water) },
          destination: { place(.shutoff, .water, "Main water shutoff") }),
    .init(id: "gas", section: "Safety first", title: "Main gas shutoff",
          help: "If you ever smell gas, you need this fast. It's usually outside by the meter. Photo + how to turn it with a wrench.",
          icon: "flame.fill", isDone: { hasShutoff($0, .gas) },
          destination: { place(.shutoff, .gas, "Main gas shutoff") }),
    .init(id: "panel", section: "Safety first", title: "Electrical panel",
          help: "Where's the breaker box, and what does each switch control? Map it once so a midnight trip is a 5-second fix.",
          icon: "bolt.fill", isDone: { hasPlace($0, kind: .panel) },
          destination: { place(.panel, nil, "Electrical panel") }),
    .init(id: "detectors", section: "Safety first", title: "Smoke & CO detectors",
          help: "Add a monthly reminder to test them. The single cheapest thing that saves lives.",
          icon: "sensor.fill", isDone: { hasTask($0, titled: "detector") },
          destination: { quickTask("Smoke & CO detectors", "We'll add a monthly reminder to press test on each unit.", "Test smoke & CO detectors", "Safety", 1, .month) }),
    .init(id: "extinguisher", section: "Safety first", title: "Fire extinguisher",
          help: "Where is it? Make sure everyone knows. Snap a photo of its location.",
          icon: "flame.circle.fill", isDone: { hasPlace($0, titled: "extinguisher") },
          destination: { place(.safety, nil, "Fire extinguisher") }),

    // 2) Your big systems
    .init(id: "furnace", section: "Your big systems", title: "Furnace / heating",
          help: "Note the install year so we can forecast replacement, and the filter size you always forget at the store.",
          icon: "wind", isDone: { hasAsset($0, named: "furnace") },
          destination: { asset("Furnace", "HVAC / Heating & Cooling", 18) }),
    .init(id: "water_heater", section: "Your big systems", title: "Water heater",
          help: "Install year + location. Tanks last ~8–12 years — we'll warn you before it floods the basement.",
          icon: "drop.fill", isDone: { hasAsset($0, named: "water heater") },
          destination: { asset("Water heater", "Plumbing", 10) }),
    .init(id: "ac", section: "Your big systems", title: "Air conditioning",
          help: "Add your AC with its install year for a replacement outlook.",
          icon: "snowflake", isDone: { hasAsset($0, named: "central ac") },
          destination: { asset("Central AC", "HVAC / Heating & Cooling", 13) }),
    .init(id: "roof", section: "Your big systems", title: "Roof",
          help: "When was it installed? Asphalt lasts ~20–25 years — good to plan ahead for a big expense.",
          icon: "house.fill", isDone: { hasAsset($0, named: "roof") },
          destination: { asset("Roof", "Roof & Gutters", 22) }),
    .init(id: "filter", section: "Your big systems", title: "Furnace filter reminder",
          help: "We'll remind you every 3 months so airflow stays clean and bills stay low.",
          icon: "aqi.medium", isDone: { hasTask($0, titled: "filter") },
          destination: { quickTask("Furnace filter", "We'll add a reminder every 3 months to replace it.", "Replace furnace filter", "HVAC", 3, .month) }),

    // 3) Don't-forget info
    .init(id: "wifi", section: "Don't-forget info", title: "Wi-Fi password",
          help: "Stop hunting for it. Save the network + password (kept private behind Face ID).",
          icon: "wifi", isDone: { hasPlace($0, titled: "wi-fi") || hasPlace($0, titled: "wifi") },
          destination: { place(.code, nil, "Wi-Fi password") }),
    .init(id: "alarm", section: "Don't-forget info", title: "Alarm code & company",
          help: "The master code and who monitors it — a nightmare to recover when forgotten.",
          icon: "shield.lefthalf.filled", isDone: { hasPlace($0, titled: "alarm") },
          destination: { place(.code, nil, "Alarm code") }),
    .init(id: "paint", section: "Don't-forget info", title: "Paint colors",
          help: "Brand, color name, and sheen per room — so touch-ups match years later.",
          icon: "paintpalette.fill", isDone: { hasPlace($0, titled: "paint") },
          destination: { place(.spec, nil, "Paint colors") }),
    .init(id: "attic", section: "Don't-forget info", title: "Attic / crawlspace access",
          help: "Where's the hatch? Pros (and future-you) will thank you.",
          icon: "door.left.hand.open", isDone: { hasPlace($0, kind: .access) },
          destination: { place(.access, nil, "Attic access") }),

    // 4) Your people
    .init(id: "plumber", section: "Your people", title: "Your plumber",
          help: "Save a trusted plumber so a 2am leak isn't a frantic Google search.",
          icon: "wrench.fill", isDone: { hasPro($0, trade: "plumb") },
          destination: { pro("Plumber") }),
    .init(id: "electrician", section: "Your people", title: "Your electrician",
          help: "One tap to call when a circuit misbehaves.",
          icon: "bolt.fill", isDone: { hasPro($0, trade: "electric") },
          destination: { pro("Electrician") }),
    .init(id: "hvac_pro", section: "Your people", title: "Your HVAC tech",
          help: "For the seasonal tune-ups and the inevitable summer breakdown.",
          icon: "fan.fill", isDone: { hasPro($0, trade: "hvac") },
          destination: { pro("HVAC") }),

    // 5) Paperwork
    .init(id: "insurance", section: "Paperwork", title: "Home insurance",
          help: "Policy number + agent's contact — exactly what you need in a hurry after damage.",
          icon: "doc.text.fill", isDone: { hasPlace($0, titled: "insurance") },
          destination: { place(.document, nil, "Home insurance policy") }),
]

// MARK: - Progress

func wizardDoneCount(_ data: WizardData, skipped: Set<String>) -> Int {
    setupSteps.filter { $0.isDone(data) || skipped.contains($0.id) }.count
}

// MARK: - Quick task step (used by the wizard to add a reminder in one tap)

struct QuickTaskStep: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    let title: String
    let help: String
    let taskTitle: String
    let category: String
    let count: Int
    let unit: IntervalUnit

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "calendar.badge.clock").font(.system(size: 44)).foregroundStyle(Brand.accent)
                .padding(.top, 40)
            Text(title).font(.display(24, .bold)).foregroundStyle(Brand.ink)
            Text(help).font(.system(size: 15)).foregroundStyle(Brand.inkSecondary)
                .multilineTextAlignment(.center).padding(.horizontal, 24)
            Spacer()
            Button {
                let t = MaintenanceTask(context: context, title: taskTitle, category: category,
                                        intervalCount: count, intervalUnit: unit, lastDone: Date())
                t.house = PersistenceController.shared.ensureHouse()
                PersistenceController.shared.save()
                dismiss()
            } label: { Text("Add to my schedule") }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 20)
            Button("Not now") { dismiss() }
                .foregroundStyle(Brand.inkSecondary).padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity)
        .background(Brand.bg.ignoresSafeArea())
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - The wizard screen

struct SetupWizardView: View {
    @FetchRequest(sortDescriptors: []) private var places: FetchedResults<Place>
    @FetchRequest(sortDescriptors: []) private var assets: FetchedResults<Asset>
    @FetchRequest(sortDescriptors: []) private var tasks: FetchedResults<MaintenanceTask>
    @FetchRequest(sortDescriptors: []) private var contractors: FetchedResults<Contractor>
    @AppStorage("wizardSkipped") private var skippedRaw = ""
    @State private var activeStep: SetupStep?

    private var data: WizardData {
        WizardData(places: Array(places), assets: Array(assets), tasks: Array(tasks), contractors: Array(contractors))
    }
    private var skipped: Set<String> { parseSkipped(skippedRaw) }
    private var done: Int { wizardDoneCount(data, skipped: skipped) }
    private var total: Int { setupSteps.count }

    private var sections: [String] {
        var seen = Set<String>(); var out: [String] = []
        for s in setupSteps where seen.insert(s.section).inserted { out.append(s.section) }
        return out
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                WizardHeader(done: done, total: total)

                ForEach(sections, id: \.self) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(section)
                        ForEach(setupSteps.filter { $0.section == section }) { step in
                            WizardRow(
                                step: step,
                                state: state(for: step),
                                onOpen: { activeStep = step },
                                onSkip: { skip(step.id) },
                                onUndo: { unskip(step.id) }
                            )
                        }
                    }
                }

                if done < total {
                    Button { skipAllRemaining() } label: {
                        Text("Skip the rest for now").frame(maxWidth: .infinity)
                    }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Brand.inkSecondary)
                    .padding(.vertical, 8)
                }
            }
            .padding(20).padding(.bottom, 84)
        }
        .luxBackground()
        .navigationTitle("Set up your home")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $activeStep) { step in step.destination() }
    }

    private func state(for step: SetupStep) -> WizardRowState {
        if step.isDone(data) { return .done }
        if skipped.contains(step.id) { return .skipped }
        return .todo
    }
    private func skip(_ id: String) { var s = skipped; s.insert(id); skippedRaw = s.sorted().joined(separator: ",") }
    private func unskip(_ id: String) { var s = skipped; s.remove(id); skippedRaw = s.sorted().joined(separator: ",") }
    private func skipAllRemaining() {
        var s = skipped
        for step in setupSteps where !step.isDone(data) { s.insert(step.id) }
        skippedRaw = s.sorted().joined(separator: ",")
    }
}

struct WizardHeader: View {
    let done: Int
    let total: Int
    private var pct: Int { total == 0 ? 0 : Int(Double(done) / Double(total) * 100) }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(done >= total ? "All set 🎉" : "Let's set up your home")
                    .font(.display(24, .bold)).foregroundStyle(Brand.ink)
                Spacer()
                Text("\(done)/\(total)").font(.system(size: 15, weight: .bold)).foregroundStyle(Brand.accent)
            }
            ProgressBar(fraction: total == 0 ? 0 : Double(done) / Double(total))
            Text(done >= total
                 ? "Everything important is captured. You can revisit any of these anytime."
                 : "\(pct)% done — do a few now, come back for the rest. No rush.")
                .font(.system(size: 14)).foregroundStyle(Brand.inkSecondary)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Brand.surface))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Brand.line, lineWidth: 0.6))
    }
}

struct ProgressBar: View {
    let fraction: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Brand.surfaceAlt).frame(height: 10)
                Capsule()
                    .fill(LinearGradient(colors: [Brand.heroTop, Brand.accent], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(10, geo.size.width * fraction), height: 10)
            }
        }
        .frame(height: 10)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: fraction)
    }
}

enum WizardRowState { case done, skipped, todo }

private struct WizardRow: View {
    let step: SetupStep
    let state: WizardRowState
    let onOpen: () -> Void
    let onSkip: () -> Void
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(stateColor.opacity(0.14)).frame(width: 40, height: 40)
                Image(systemName: state == .done ? "checkmark" : step.icon)
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(stateColor)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(step.title).font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(state == .skipped ? Brand.inkSecondary : Brand.ink)
                Text(state == .done ? "Saved" : (state == .skipped ? "Skipped — tap to revisit" : step.help))
                    .font(.system(size: 13)).foregroundStyle(Brand.inkSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
            trailing
        }
        .luxCard(padding: 14)
        .contentShape(Rectangle())
        .onTapGesture { if state != .done { onOpen() } }
    }

    @ViewBuilder private var trailing: some View {
        switch state {
        case .done:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.green)
        case .todo:
            Button(action: onSkip) { Text("Skip").font(.system(size: 13, weight: .medium)) }
                .buttonStyle(.plain).foregroundStyle(Brand.inkSecondary)
        case .skipped:
            Button(action: onUndo) { Text("Undo").font(.system(size: 13, weight: .medium)) }
                .buttonStyle(.plain).foregroundStyle(Brand.accent)
        }
    }

    private var stateColor: Color {
        switch state {
        case .done: return Brand.green
        case .skipped: return Brand.inkSecondary
        case .todo: return Brand.accent
        }
    }
}

// MARK: - Dashboard progress card

struct WizardProgressCard: View {
    let done: Int
    let total: Int
    private var pct: Int { total == 0 ? 0 : Int(Double(done) / Double(total) * 100) }

    var body: some View {
        NavigationLink {
            SetupWizardView()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "sparkles").foregroundStyle(.white)
                    Text("Finish setting up your home").font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                    Spacer()
                    Text("\(done)/\(total)").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                }
                ProgressBar(fraction: total == 0 ? 0 : Double(done) / Double(total))
                    .opacity(0.95)
                Text("\(pct)% done · tap to continue — the important stuff first")
                    .font(.system(size: 13)).foregroundStyle(.white.opacity(0.85))
            }
            .padding(18)
            .background(LinearGradient(colors: [Brand.heroTop, Brand.heroBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Brand.accent.opacity(0.3), radius: 14, y: 8)
        }
        .buttonStyle(.plain)
    }
}
