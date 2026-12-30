// ContactPicker.swift
import ContactsUI
import SwiftUI

/// Apple's own contact picker. The app only ever sees the people you choose, so it needs no permission.
struct ContactPicker: UIViewControllerRepresentable {
    @Binding var isPresented: Bool
    let onPick: ([Person]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIViewController { UIViewController() }

    func updateUIViewController(_ host: UIViewController, context: Context) {
        context.coordinator.parent = self
        guard isPresented, host.presentedViewController == nil else { return }
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        DispatchQueue.main.async {
            guard host.presentedViewController == nil, host.view.window != nil else { return }
            host.present(picker, animated: true)
        }
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency CNContactPickerDelegate {
        var parent: ContactPicker
        init(_ parent: ContactPicker) { self.parent = parent }

        func contactPickerDidCancel(_ picker: CNContactPickerViewController) { parent.isPresented = false }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contacts: [CNContact]) {
            parent.isPresented = false
            parent.onPick(contacts.compactMap(Self.person))
        }

        private static func person(_ contact: CNContact) -> Person? {
            let full = [contact.givenName, contact.familyName].filter { !$0.isEmpty }.joined(separator: " ")
            let name = full.isEmpty ? contact.organizationName : full
            guard !name.isEmpty else { return nil }
            var birthday: Birthday?
            if let parts = contact.birthday, let month = parts.month, let day = parts.day {
                birthday = Birthday(month: month, day: day)
            }
            return Person(name: name, phone: contact.phoneNumbers.first?.value.stringValue ?? "",
                          email: contact.emailAddresses.first.map { $0.value as String } ?? "", birthday: birthday)
        }
    }
}

extension PersonStore {
    /// Adds picked contacts and skips anyone already here with the same name and number.
    func importContacts(_ picked: [Person]) -> Int {
        func key(_ p: Person) -> String { p.name.lowercased() + p.phone.filter(\.isNumber) }
        var known = Set(people.map(key))
        let new = picked.filter { known.insert(key($0)).inserted }
        new.forEach(add)
        return new.count
    }
}
