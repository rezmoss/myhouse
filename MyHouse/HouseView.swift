import SwiftUI
import CoreData

struct HouseView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \MaintenanceTask.title, ascending: true)])
    private var tasks: FetchedResults<MaintenanceTask>
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Asset.name, ascending: true)])
    private var assets: FetchedResults<Asset>
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Contractor.name, ascending: true)])
    private var contractors: FetchedResults<Contractor>
    @State private var showCatalog = false
    @State private var showShare = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HouseHeader(items: assets.count, tasks: tasks.count, pros: contractors.count)
                        .padding(.bottom, 2)

                    HStack(spacing: 12) {
                        NavigationLink { EmergencyView() } label: {
                            ManualTile(title: "Emergency", subtitle: "Water · Gas · Power",
                                       icon: "exclamationmark.shield.fill",
                                       colors: [Color(hex: 0xEF4444), Color(hex: 0xB91C1C)])
                        }.buttonStyle(.plain)
                        NavigationLink { PlacesListView() } label: {
                            ManualTile(title: "Home manual", subtitle: "Where things are",
                                       icon: "map.fill",
                                       colors: [Brand.heroTop, Brand.heroBottom])
                        }.buttonStyle(.plain)
                    }

                    Button {
                        showCatalog = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "sparkles")
                            Text("Add from suggestions").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote)
                        }
                        .foregroundStyle(Brand.gold)
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Brand.gold.opacity(0.10))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Brand.gold.opacity(0.25), lineWidth: 0.8))
                        )
                    }

                    if assets.isEmpty && tasks.isEmpty {
                        ContentUnavailableView(
                            "Nothing tracked yet",
                            systemImage: "wrench.and.screwdriver",
                            description: Text("Add only what you care about. Pick from suggestions above, or add your own with ➕. Nothing is required.")
                        )
                        .padding(.top, 30)
                    }

                    if !assets.isEmpty {
                        Section_("Things in your house") {
                            ForEach(assets) { asset in
                                NavigationLink { AssetDetail(asset: asset) } label: { AssetRow(asset: asset) }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !tasks.isEmpty {
                        Section_("Maintenance schedule") {
                            ForEach(tasks) { TaskRow(task: $0) }
                        }
                    }

                    if !contractors.isEmpty {
                        Section_("Contractors") {
                            ForEach(contractors) { c in
                                NavigationLink { ContractorDetail(contractor: c) } label: {
                                    ContractorRow(contractor: c).luxCard()
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 84)
            }
            .luxBackground()
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showShare = true
                    } label: {
                        Image(systemName: "person.2.badge.gearshape")
                    }
                    .accessibilityLabel("Share this house")
                }
            }
            .sheet(isPresented: $showCatalog) { CatalogSheet() }
            .sheet(isPresented: $showShare) { SharedPeopleView() }
        }
    }
}

struct ManualTile: View {
    let title: String
    let subtitle: String
    let icon: String
    let colors: [Color]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
            Spacer(minLength: 8)
            Text(title).font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
            Text(subtitle).font(.system(size: 12)).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .padding(16)
        .background(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: colors[0].opacity(0.3), radius: 12, y: 7)
    }
}

struct HouseHeader: View {
    let items: Int
    let tasks: Int
    let pros: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("My House").font(.display(28, .bold)).foregroundStyle(Brand.ink)
                    Text("Everything under one roof").font(.system(size: 14)).foregroundStyle(Brand.inkSecondary)
                }
                Spacer()
                Image(systemName: "house.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Brand.accent)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Brand.accent.opacity(0.12)))
            }
            HStack(spacing: 10) {
                miniStat(items, "Items")
                miniStat(tasks, "Tasks")
                miniStat(pros, "Pros")
            }
        }
    }
    private func miniStat(_ n: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(n)").font(.display(20, .bold)).foregroundStyle(Brand.ink)
            Text(label).font(.system(size: 12, weight: .medium)).foregroundStyle(Brand.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Brand.surface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Brand.line, lineWidth: 0.6))
    }
}

struct AssetRow: View {
    @ObservedObject var asset: Asset
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon(for: asset.category))
                .font(.system(size: 17))
                .foregroundStyle(Brand.gold)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Brand.gold.opacity(0.10)))
            VStack(alignment: .leading, spacing: 3) {
                Text(asset.name).font(.system(size: 16, weight: .medium)).foregroundStyle(Brand.ink)
                Text(detail).font(.system(size: 13)).foregroundStyle(Brand.inkSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Brand.inkSecondary.opacity(0.5))
        }
        .luxCard()
    }
    private var detail: String {
        var parts: [String] = []
        if !asset.category.isEmpty { parts.append(asset.category) }
        if let y = asset.replacementYear { parts.append("replace ~\(String(y))") }
        let n = asset.taskList.count
        if n > 0 { parts.append("\(n) task\(n == 1 ? "" : "s")") }
        return parts.isEmpty ? "Tap for details" : parts.joined(separator: " · ")
    }
}

func icon(for category: String) -> String {
    switch category {
    case "HVAC", "HVAC / Heating & Cooling": return "wind"
    case "Plumbing", "Water heater": return "drop.fill"
    case "Exterior / Siding", "Roof & Gutters": return "house.fill"
    case "Safety", "Safety & Security": return "flame.fill"
    case "Pool & Spa": return "figure.pool.swim"
    case "Appliances": return "dishwasher.fill"
    case "Interior", "Furniture": return "sofa.fill"
    case "Electrical", "Lighting": return "bolt.fill"
    case "Electronics": return "tv.fill"
    default: return "shippingbox.fill"
    }
}
