import SwiftUI
import Contacts
import ContactsUI

// A plain value we hand back from the system contact picker.
struct PickedContact {
    var identifier: String
    var name: String
    var company: String
    var phone: String
    var email: String
}

// Wraps the system contact picker (out-of-process, needs no permission to read a
// single chosen contact).
struct ContactPicker: UIViewControllerRepresentable {
    var onPick: (PickedContact) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let vc = CNContactPickerViewController()
        vc.delegate = context.coordinator
        return vc
    }
    func updateUIViewController(_ vc: CNContactPickerViewController, context: Context) {}

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let onPick: (PickedContact) -> Void
        init(onPick: @escaping (PickedContact) -> Void) { self.onPick = onPick }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
            let picked = PickedContact(
                identifier: contact.identifier,
                name: name,
                company: contact.organizationName,
                phone: contact.phoneNumbers.first?.value.stringValue ?? "",
                email: (contact.emailAddresses.first?.value as String?) ?? "")
            onPick(picked)
        }
    }
}

enum ContactsService {
    /// Create a real entry in the user's Contacts app. Returns the new contact's
    /// identifier so we can link back to it, or nil if it couldn't be saved.
    static func createSystemContact(name: String, company: String, phone: String,
                                    email: String, note: String,
                                    completion: @escaping (String?) -> Void) {
        let store = CNContactStore()
        store.requestAccess(for: .contacts) { granted, _ in
            guard granted else { completion(nil); return }

            let c = CNMutableContact()
            // Split the name simply: first token = given, rest = family.
            let parts = name.split(separator: " ", maxSplits: 1).map(String.init)
            c.givenName = parts.first ?? name
            c.familyName = parts.count > 1 ? parts[1] : ""
            c.organizationName = company
            if !phone.isEmpty {
                c.phoneNumbers = [CNLabeledValue(label: CNLabelPhoneNumberMain,
                                                 value: CNPhoneNumber(stringValue: phone))]
            }
            if !email.isEmpty {
                c.emailAddresses = [CNLabeledValue(label: CNLabelWork, value: email as NSString)]
            }

            let req = CNSaveRequest()
            req.add(c, toContainerWithIdentifier: nil)
            do {
                try store.execute(req)
                completion(c.identifier)
            } catch {
                completion(nil)
            }
        }
    }
}
