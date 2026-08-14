import Capacitor
import EventKit

@objc(CalendarPlugin)
public class CalendarPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "CalendarPlugin"
    public let jsName = "NativeCalendar"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "getPermissionStatus", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestPermission", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getEvents", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveEvent", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "deleteEvent", returnType: CAPPluginReturnPromise)
    ]

    private let store = EKEventStore()
    private let formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    @objc func getPermissionStatus(_ call: CAPPluginCall) {
        call.resolve(["status": statusName(EKEventStore.authorizationStatus(for: .event))])
    }

    @objc func requestPermission(_ call: CAPPluginCall) {
        let finish: (Bool, Error?) -> Void = { [weak self] _, error in
            DispatchQueue.main.async {
                if let error { call.reject("Calendar permission failed", nil, error); return }
                call.resolve(["status": self?.statusName(EKEventStore.authorizationStatus(for: .event)) ?? "denied"])
            }
        }
        if #available(iOS 17.0, *) {
            store.requestFullAccessToEvents(completion: finish)
        } else {
            store.requestAccess(to: .event, completion: finish)
        }
    }

    @objc func getEvents(_ call: CAPPluginCall) {
        guard hasFullAccess() else { call.reject("Calendar permission is required"); return }
        let calendar = Calendar.current
        let now = Date()
        let start = call.getString("start").flatMap(parseDate) ?? calendar.date(byAdding: .year, value: -1, to: now)!
        let end = call.getString("end").flatMap(parseDate) ?? calendar.date(byAdding: .year, value: 2, to: now)!
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let events = store.events(matching: predicate).map(eventPayload)
        call.resolve(["events": events])
    }

    @objc func saveEvent(_ call: CAPPluginCall) {
        guard hasFullAccess() else { call.reject("Calendar permission is required"); return }
        guard let title = call.getString("title"), !title.isEmpty,
              let startText = call.getString("start"), let start = parseDate(startText),
              let endText = call.getString("end"), let end = parseDate(endText) else {
            call.reject("A title, start, and end are required"); return
        }
        let suppliedID = call.getString("identifier")
        let event = suppliedID.flatMap { store.event(withIdentifier: $0) } ?? EKEvent(eventStore: store)
        event.title = title
        event.startDate = start
        event.endDate = max(end, start.addingTimeInterval(60))
        event.notes = call.getString("notes")
        if event.calendar == nil { event.calendar = store.defaultCalendarForNewEvents }
        do {
            try store.save(event, span: .thisEvent, commit: true)
            call.resolve(["event": eventPayload(event)])
        } catch { call.reject("Calendar event could not be saved", nil, error) }
    }

    @objc func deleteEvent(_ call: CAPPluginCall) {
        guard hasFullAccess() else { call.reject("Calendar permission is required"); return }
        guard let identifier = call.getString("identifier"), let event = store.event(withIdentifier: identifier) else {
            call.resolve(["deleted": false]); return
        }
        do {
            try store.remove(event, span: .thisEvent, commit: true)
            call.resolve(["deleted": true])
        } catch { call.reject("Calendar event could not be deleted", nil, error) }
    }

    private func parseDate(_ value: String) -> Date? {
        formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
    }

    private func eventPayload(_ event: EKEvent) -> [String: Any] {
        [
            "identifier": event.eventIdentifier ?? "",
            "title": event.title ?? "Untitled event",
            "start": formatter.string(from: event.startDate),
            "end": formatter.string(from: event.endDate),
            "isAllDay": event.isAllDay,
            "calendar": event.calendar?.title ?? "Calendar",
            "notes": event.notes ?? ""
        ]
    }

    private func hasFullAccess() -> Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        if #available(iOS 17.0, *) { return status == .fullAccess }
        return status == .authorized
    }

    private func statusName(_ status: EKAuthorizationStatus) -> String {
        if #available(iOS 17.0, *) {
            if status == .fullAccess { return "authorized" }
            if status == .writeOnly { return "writeOnly" }
        }
        switch status {
        case .authorized: return "authorized"
        case .denied: return "denied"
        case .restricted: return "restricted"
        case .notDetermined: return "prompt"
        default: return "unknown"
        }
    }
}
