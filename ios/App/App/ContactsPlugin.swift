import Capacitor
import Contacts

@objc(ContactsPlugin)
public class ContactsPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "ContactsPlugin"
    public let jsName = "NativeContacts"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "getPermissionStatus", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestPermission", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getContacts", returnType: CAPPluginReturnPromise)
    ]

    private let store = CNContactStore()

    @objc func getPermissionStatus(_ call: CAPPluginCall) {
        call.resolve(["status": statusName(CNContactStore.authorizationStatus(for: .contacts))])
    }

    @objc func requestPermission(_ call: CAPPluginCall) {
        let current = CNContactStore.authorizationStatus(for: .contacts)
        if current != .notDetermined {
            call.resolve(["status": statusName(current)])
            return
        }

        store.requestAccess(for: .contacts) { [weak self] _, error in
            DispatchQueue.main.async {
                if let error {
                    call.reject("Contacts permission failed", nil, error)
                    return
                }
                call.resolve(["status": self?.statusName(CNContactStore.authorizationStatus(for: .contacts)) ?? "denied"])
            }
        }
    }

    @objc func getContacts(_ call: CAPPluginCall) {
        let status = CNContactStore.authorizationStatus(for: .contacts)
        guard hasContactAccess(status) else {
            call.reject("Contacts permission is required")
            return
        }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let keys = [
                CNContactIdentifierKey,
                CNContactGivenNameKey,
                CNContactMiddleNameKey,
                CNContactFamilyNameKey,
                CNContactPhoneNumbersKey,
                CNContactEmailAddressesKey
            ] as [CNKeyDescriptor]
            let request = CNContactFetchRequest(keysToFetch: keys)
            request.unifyResults = true
            var contacts: [[String: Any]] = []

            do {
                try self.store.enumerateContacts(with: request) { contact, _ in
                    let fullName = [contact.givenName, contact.middleName, contact.familyName]
                        .filter { !$0.isEmpty }
                        .joined(separator: " ")
                    contacts.append([
                        "identifier": contact.identifier,
                        "name": [fullName],
                        "tel": contact.phoneNumbers.map { $0.value.stringValue },
                        "email": contact.emailAddresses.map { $0.value as String }
                    ])
                }
                DispatchQueue.main.async { call.resolve(["contacts": contacts]) }
            } catch {
                DispatchQueue.main.async { call.reject("Contacts could not be read", nil, error) }
            }
        }
    }

    private func statusName(_ status: CNAuthorizationStatus) -> String {
        if #available(iOS 18.0, *), status == .limited { return "limited" }
        switch status {
        case .authorized: return "authorized"
        case .denied: return "denied"
        case .restricted: return "restricted"
        case .notDetermined: return "prompt"
        default: return "unknown"
        }
    }

    private func hasContactAccess(_ status: CNAuthorizationStatus) -> Bool {
        if status == .authorized { return true }
        if #available(iOS 18.0, *), status == .limited { return true }
        return false
    }
}
