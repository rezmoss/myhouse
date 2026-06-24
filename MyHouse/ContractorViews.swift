import SwiftUI
import CoreData

// MARK: - Add / edit a contractor

struct ContractorForm: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var company = ""
    @State private var trade = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var notes = ""
    @State private var contactIdentifier: String?
    @State private var alsoSaveToContacts = false
    @State private var showPicker = false
    @State private var started = false

    var presetTrade = ""
    var onSaved: ((Contractor) -> Void)? = nil

    var body: some View {
        Form {
            Section {
                Button { showPicker = true } label: {
                    Label(contactIdentifier == nil ? "Import from Contacts" : "Re-pick from Contacts",
                          systemImage: "person.crop.circle.badge.plus")
                }
            } footer: {
                Text("Pull a pro straight from your phone's Contacts, or just type their info below.")
            }
            Section("Contractor") {
                TextField("Name", text: $name)
                TextField("Trade, e.g. Plumber, HVAC, Pool", text: $trade)
                TextField("Company (optional)", text: $company)
            }
            Section("Contact") {
                TextField("Phone", text: $phone).keyboardType(.phonePad)
                TextField("Email", text: $email).keyboardType(.emailAddress).autocapitalization(.none)
            }
            Section("Notes (optional)") {
                TextField("What they did, rates, advice…", text: $notes, axis: .vertical).lineLimit(2...6)
            }
            if contactIdentifier == nil {
                Section {
                    Toggle("Also save to my Contacts", isOn: $alsoSaveToContacts)
                } footer: {
                    Text("Creates a new card in your phone's Contacts app so you can call them from anywhere.")
                }
            }
        }
        .sheet(isPresented: $showPicker) {
            ContactPicker { picked in
                name = picked.name; company = picked.company
                phone = picked.phone; email = picked.email
                contactIdentifier = picked.identifier
            }
            .ignoresSafeArea()
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: save) { Text("Save").bold().frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).controlSize(.large).padding()
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .luxForm()
        .navigationTitle("New contractor")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !started else { return }
            started = true
            if !presetTrade.isEmpty { trade = presetTrade }
        }
    }

    private func save() {
        let c = Contractor(context: context, name: name.trimmingCharacters(in: .whitespaces),
                           company: company, trade: trade, phone: phone, email: email,
                           notes: notes, contactIdentifier: contactIdentifier)
        c.house = PersistenceController.shared.ensureHouse()
        if alsoSaveToContacts && contactIdentifier == nil {
            ContactsService.createSystemContact(name: c.name, company: company, phone: phone,
                                                email: email, note: notes) { id in
                if let id { DispatchQueue.main.async { c.contactIdentifier = id; PersistenceController.shared.save() } }
            }
        }
        PersistenceController.shared.save()
        onSaved?(c)
        dismiss()
    }
}

// MARK: - Contractor detail

struct ContractorDetail: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var contractor: Contractor

    var body: some View {
        Form {
            Section {
                if !contractor.subtitle.isEmpty {
                    Text(contractor.subtitle).foregroundStyle(.secondary)
                }
                HStack(spacing: 22) {
                    if !contractor.phone.isEmpty {
                        ContactAction(icon: "phone.fill", label: "Call",
                                      url: URL(string: "tel:\(cleanPhone(contractor.phone))"))
                        ContactAction(icon: "message.fill", label: "Text",
                                      url: URL(string: "sms:\(cleanPhone(contractor.phone))"))
                    }
                    if !contractor.email.isEmpty {
                        ContactAction(icon: "envelope.fill", label: "Email",
                                      url: URL(string: "mailto:\(contractor.email)"))
                    }
                }
                .frame(maxWidth: .infinity).padding(.vertical, 4)
            }

            Section("Contractor") {
                TextField("Name", text: $contractor.name)
                TextField("Trade", text: $contractor.trade)
                TextField("Company", text: $contractor.company)
            }
            Section("Contact") {
                TextField("Phone", text: $contractor.phone).keyboardType(.phonePad)
                TextField("Email", text: $contractor.email).keyboardType(.emailAddress).autocapitalization(.none)
            }
            if contractor.contactIdentifier != nil {
                Label("Linked to your Contacts", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
            }
            Section("Notes") {
                TextField("What they did, rates, advice…", text: $contractor.notes, axis: .vertical).lineLimit(2...8)
            }

            let linked = linkedItems
            if !linked.isEmpty {
                Section("Used for") { ForEach(linked, id: \.self) { Text($0) } }
            }

            Section {
                Button(role: .destructive) {
                    context.delete(contractor); PersistenceController.shared.save(); dismiss()
                } label: { Label("Delete contractor", systemImage: "trash") }
            }
        }
        .luxForm()
        .navigationTitle(contractor.name.isEmpty ? "Contractor" : contractor.name)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { PersistenceController.shared.save() }
    }

    private var linkedItems: [String] {
        contractor.linkList.map { link in
            "\(link.parentTitle)\(link.roleLabel.isEmpty ? "" : "  ·  \(link.roleLabel)")"
        }
    }
}

struct ContactAction: View {
    let icon: String
    let label: String
    let url: URL?
    @Environment(\.openURL) private var openURL
    var body: some View {
        Button {
            if let url { openURL(url) }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.title3)
                Text(label).font(.caption)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
    }
}

func cleanPhone(_ s: String) -> String { s.filter { $0.isNumber || $0 == "+" } }

struct ContractorRow: View {
    @ObservedObject var contractor: Contractor
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "person.crop.circle.fill").font(.title2).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(contractor.name).fontWeight(.medium)
                if !contractor.subtitle.isEmpty {
                    Text(contractor.subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if !contractor.phone.isEmpty {
                Image(systemName: "phone.fill").font(.footnote).foregroundStyle(Color.accentColor)
            }
        }
    }
}
