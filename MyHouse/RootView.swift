import SwiftUI
import CoreData

struct RootView: View {
    @State private var tab = ProcessInfo.processInfo.arguments.contains("-tab2") ? 2 :
        (ProcessInfo.processInfo.arguments.contains("-tab1") ? 1 : 0)
    @State private var showAdd = false
    @FetchRequest(sortDescriptors: []) private var tasks: FetchedResults<MaintenanceTask>

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $tab) {
                DashboardView().tag(0).toolbar(.hidden, for: .tabBar)
                FindView().tag(1).toolbar(.hidden, for: .tabBar)
                HouseView().tag(2).toolbar(.hidden, for: .tabBar)
            }

            FloatingTabBar(selection: $tab) { showAdd = true }
                .padding(.bottom, 4)
        }
        .ignoresSafeArea(.keyboard)
        .sheet(isPresented: $showAdd) { AddSheet() }
        .sheet(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-wizard"))) {
            NavigationStack { SetupWizardView() }
        }
        .task {
            Notifications.configure()
            if !ProcessInfo.processInfo.arguments.contains("-seedDemo") {
                Notifications.requestAuthorization()
            }
            Notifications.sync(tasks: Array(tasks))
        }
        .onChange(of: scheduleSignature) { _, _ in
            Notifications.sync(tasks: Array(tasks))
        }
    }

    private var scheduleSignature: String {
        tasks.map { t in
            "\(t.notifID):\(t.lastDone?.timeIntervalSince1970 ?? 0):\(t.intervalCount):\(t.intervalUnitRaw):\(t.seasonRaw)"
        }
        .joined(separator: ",")
    }
}

// MARK: - Custom floating glass tab bar + FAB

struct FloatingTabBar: View {
    @Binding var selection: Int
    var onAdd: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                tab(0, "house.fill", "Home")
                tab(1, "magnifyingglass", "Find")
                tab(2, "wrench.and.screwdriver.fill", "House")
            }
            .padding(6)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Brand.line.opacity(0.7), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.12), radius: 18, y: 8)

            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(
                        Circle().fill(
                            LinearGradient(colors: [Brand.heroTop, Brand.accent],
                                           startPoint: .top, endPoint: .bottom)
                        )
                    )
                    .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1))
                    .shadow(color: Brand.accent.opacity(0.5), radius: 14, y: 7)
            }
            .accessibilityLabel("Add")
        }
        .padding(.horizontal, 16)
    }

    private func tab(_ index: Int, _ icon: String, _ label: String) -> some View {
        let active = selection == index
        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { selection = index }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 16, weight: .semibold))
                if active {
                    Text(label).font(.system(size: 14, weight: .semibold)).fixedSize()
                }
            }
            .foregroundStyle(active ? Color.white : Brand.inkSecondary)
            .padding(.horizontal, active ? 16 : 13)
            .padding(.vertical, 11)
            .background(
                Capsule().fill(active ? Brand.accent : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }
}
