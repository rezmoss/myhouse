import SwiftUI
import CoreData

// A person to attach before the parent object is saved (used in create forms).
struct PendingPerson: Identifiable {
    let id = UUID()
    var role: String
    var contractor: Contractor
}

// MARK: - Create-form version: edits a pending list in @State.

struct PeopleEditorSection: View {
    @Binding var people: [PendingPerson]
    @State private var showAdd = false

    var body: some View {
        Section("People (optional)") {
            ForEach(people) { p in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.contractor.name)
                        Text(p.role).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
            .onDelete { people.remove(atOffsets: $0) }

            Button { showAdd = true } label: {
                Label("Add installer, contractor, helper…", systemImage: "person.badge.plus")
            }
        }
        .sheet(isPresented: $showAdd) {
            AddPersonSheet { role, contractor in
                people.append(PendingPerson(role: role, contractor: contractor))
            }
        }
    }
}

// MARK: - Detail version: writes ContactLink rows straight to the store.

struct PeopleSection: View {
    @Environment(\.managedObjectContext) private var context
    let links: [ContactLink]
    let attach: (ContactLink) -> Void
    @State private var showAdd = false

    var body: some View {
        Section("People") {
            ForEach(links) { link in
                if let c = link.contractor {
                    NavigationLink {
                        ContractorDetail(contractor: c)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.name)
                                Text(link.roleLabel).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !c.phone.isEmpty {
                                Image(systemName: "phone.fill").font(.footnote).foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                }
            }
            .onDelete { idx in
                for i in idx { context.delete(links[i]) }
                PersistenceController.shared.save()
            }

            Button { showAdd = true } label: {
                Label("Add installer, contractor, helper…", systemImage: "person.badge.plus")
            }
        }
        .sheet(isPresented: $showAdd) {
            AddPersonSheet { role, contractor in
                let link = ContactLink(context: context, roleLabel: role, contractor: contractor)
                attach(link)
                PersistenceController.shared.save()
            }
        }
    }
}

// MARK: - Add-person sheet

struct AddPersonSheet: View {
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Contractor.name, ascending: true)])
    private var contractors: FetchedResults<Contractor>
    @State private var role = "Contractor"
    @State private var customRole = ""
    @State private var selected: Contractor?
    @State private var showNew = false

    let onAdd: (String, Contractor) -> Void

    private var finalRole: String {
        let custom = customRole.trimmingCharacters(in: .whitespaces)
        return custom.isEmpty ? role : custom
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Role / label") {
                    Picker("Role", selection: $role) {
                        ForEach(roleSuggestions, id: \.self) { Text($0).tag($0) }
                    }
                    TextField("Or type a custom label", text: $customRole).autocorrectionDisabled()
                }
                Section("Who") {
                    if contractors.isEmpty {
                        Text("No contractors yet — add one.").foregroundStyle(.secondary)
                    } else {
                        Picker("Person", selection: $selected) {
                            Text("Choose…").tag(Contractor?.none)
                            ForEach(contractors) { c in Text(c.name).tag(Optional(c)) }
                        }
                    }
                    Button { showNew = true } label: {
                        Label("New contractor", systemImage: "person.crop.circle.badge.plus")
                    }
                }
            }
            .navigationTitle("Add person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        if let c = selected { onAdd(finalRole, c) }
                        dismiss()
                    }
                    .disabled(selected == nil)
                }
            }
            .sheet(isPresented: $showNew) {
                NavigationStack { ContractorForm(onSaved: { selected = $0 }) }
            }
        }
    }
}
