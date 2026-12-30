import Capacitor
import EventKit
import UIKit
import UserNotifications

/// Puts planned meals in a calendar and the shopping list in Reminders.
/// Only events and reminders that ProTeen added itself are ever changed or removed.
@objc(ProTeenCalendarPlugin)
public class ProTeenCalendarPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "ProTeenCalendarPlugin"
    public let jsName = "ProTeenCalendar"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "choose", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "replaceEvents", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "syncShopping", returnType: CAPPluginReturnPromise)
    ]

    private static let marker = URL(string: "proteen://meal")
    private static let footer = "Added by ProTeen" // some accounts drop an event's URL
    private let store = EKEventStore()
    private let queue = DispatchQueue(label: "com.itsshriks.proteen.calendar")

    // MARK: Calendar

    /// Lets the user pick a calendar ({type: "event"}) or reminders list ({type: "reminder"}).
    /// Answers {id}, where an empty id means a new one called "ProTeen", or {} if cancelled.
    @objc func choose(_ call: CAPPluginCall) {
        let type: EKEntityType = call.getString("type") == "reminder" ? .reminder : .event
        let last = call.getString("selected")
        withAccess(to: type, call) {
            let calendars = self.writableCalendars(for: type)
            let own = self.savedCalendar(for: type)
            let accounts = Dictionary(grouping: calendars) { $0.source?.sourceIdentifier ?? "" }
            let groups = accounts.map { id, list in
                CalendarPicker.Group(
                    id: id, title: list.first?.source?.title ?? "",
                    calendars: list.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending })
            }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }

            // Last choice, else an existing shopping list, else ProTeen's own
            var selected = calendars.first { $0.calendarIdentifier == last }
            if selected == nil, last == nil, type == .reminder {
                selected = calendars.first {
                    $0.title.range(of: "shopping|grocer|einkauf", options: [.regularExpression, .caseInsensitive]) != nil
                }
            }
            let choice = (selected ?? own)?.calendarIdentifier ?? CalendarPicker.newId

            DispatchQueue.main.async {
                guard let host = self.bridge?.viewController, host.presentedViewController == nil else {
                    call.resolve()
                    return
                }
                let sheet = CalendarPickerController(type: type, groups: groups, offersNew: own == nil, selected: choice) { id in
                    guard let id else { return call.resolve() }
                    let title = calendars.first { $0.calendarIdentifier == id }?.title ?? "ProTeen"
                    call.resolve(["id": id, "title": title])
                }
                host.present(sheet, animated: true)
            }
        }
    }

    /// {from, to, calendar, events: [{title, notes, start, end}]}, all times in milliseconds since 1970.
    /// An empty calendar id means ProTeen's own calendar.
    @objc func replaceEvents(_ call: CAPPluginCall) {
        guard let from = call.getDouble("from"), let to = call.getDouble("to"), to > from,
              let events = call.getArray("events") as? [JSObject] else {
            call.reject("Invalid calendar data")
            return
        }
        let calendar = call.getString("calendar") ?? ""
        withAccess(to: .event, call) {
            try self.replace(events, from: Self.date(from), to: Self.date(to), calendarId: calendar)
            call.resolve(["count": events.count])
        }
    }

    private func replace(_ events: [JSObject], from: Date, to: Date, calendarId: String) throws {
        // Find the calendar before changing anything
        var target: EKCalendar?
        if !events.isEmpty {
            target = try calendarId.isEmpty ? ownCalendar(for: .event) : store.calendar(withIdentifier: calendarId)
            guard target != nil else { throw Self.error("That calendar isn't available any more. Choose another one.") }
        }

        // Look in every calendar, so the week moves when another calendar is chosen
        let calendars = writableCalendars(for: .event)
        if !calendars.isEmpty {
            let range = store.predicateForEvents(withStart: from, end: to, calendars: calendars)
            for old in store.events(matching: range) where old.startDate >= from && Self.isOwn(old) {
                try store.remove(old, span: .thisEvent, commit: false)
            }
        }
        for item in events {
            guard let title = item["title"] as? String,
                  let start = (item["start"] as? NSNumber)?.doubleValue,
                  let end = (item["end"] as? NSNumber)?.doubleValue else { continue }
            let event = EKEvent(eventStore: store)
            event.calendar = target
            event.title = title
            event.notes = (item["notes"] as? String ?? "") + "\n\n" + Self.footer
            event.startDate = Self.date(start)
            event.endDate = Self.date(end)
            event.url = Self.marker
            try store.save(event, span: .thisEvent, commit: false)
        }
        try store.commit()
    }

    private static func isOwn(_ event: EKEvent) -> Bool {
        event.url == marker || event.notes?.hasSuffix(footer) == true
    }

    private func writableCalendars(for type: EKEntityType) -> [EKCalendar] {
        store.calendars(for: type).filter { $0.allowsContentModifications }
    }

    // MARK: Reminders

    /// {list, items: [{title, names, lines, offer}]}: everything still to buy. `lines` says when each
    /// meal is cooked and `names` are other spellings of the ingredient. An empty list id means
    /// ProTeen's own list. Answers {count, existing, list}.
    @objc func syncShopping(_ call: CAPPluginCall) {
        guard let items = call.getArray("items") as? [JSObject] else {
            call.reject("Invalid shopping list")
            return
        }
        let id = call.getString("list") ?? ""
        withAccess(to: .reminder, call) {
            guard let list = try id.isEmpty ? self.ownCalendar(for: .reminder) : self.store.calendar(withIdentifier: id) else {
                throw Self.error("That list isn't available any more. Choose another one.")
            }
            self.store.fetchReminders(matching: self.store.predicateForReminders(in: nil)) { found in
                self.run(call) {
                    let (count, existing) = try self.sync(items, with: found ?? [], in: list)
                    call.resolve(["count": count, "existing": existing, "list": list.title])
                }
            }
        }
    }

    private func sync(_ items: [JSObject], with found: [EKReminder], in list: EKCalendar) throws -> (Int, Int) {
        var open: [String: EKReminder] = [:]   // added by ProTeen, still to buy
        var bought: [String: Set<String>] = [:] // added by ProTeen and ticked: the meals it was for
        var others = Set<String>()              // the user's own open items in this list
        for reminder in found {
            let name = Self.normalized(reminder.title ?? "")
            let here = reminder.calendar?.calendarIdentifier == list.calendarIdentifier
            if !Self.isOwn(reminder) {
                if here && !reminder.isCompleted { others.insert(name) }
            } else if reminder.isCompleted {
                bought[name, default: []].formUnion((reminder.notes ?? "").components(separatedBy: "\n"))
            } else if here && open[name] == nil {
                open[name] = reminder
            } else {
                try store.remove(reminder, commit: false) // another list was chosen, or a duplicate
            }
        }

        var count = 0, existing = 0
        for item in items {
            guard let title = item["title"] as? String else { continue }
            let name = Self.normalized(title)
            let lines = (item["lines"] as? [String] ?? []).filter { bought[name]?.contains($0) != true }
            guard !lines.isEmpty else { continue }
            let names = Set((item["names"] as? [String] ?? []).map(Self.normalized) + [name])
            guard names.isDisjoint(with: others) else {
                existing += 1
                continue
            }
            let reminder = open.removeValue(forKey: name) ?? EKReminder(eventStore: store)
            reminder.calendar = list
            reminder.title = title
            let offer = item["offer"] as? String ?? ""
            reminder.notes = (lines + (offer.isEmpty ? [] : [offer]) + [Self.footer]).joined(separator: "\n")
            try store.save(reminder, commit: false)
            count += 1
        }
        for reminder in open.values { try store.remove(reminder, commit: false) } // not needed any more
        try store.commit()
        return (count, existing)
    }

    private static func isOwn(_ reminder: EKReminder) -> Bool {
        guard let notes = reminder.notes else { return false }
        // The first version ended its notes with the week instead
        return notes.hasSuffix(footer) || notes.range(of: "\nProTeen week [0-9-]+$", options: .regularExpression) != nil
    }

    /// "Tomatoes ", "tomatoes" and "Tomato" all count as the same item
    private static func normalized(_ name: String) -> String {
        var name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        if name.hasSuffix("oes") { name.removeLast(2) } else if name.hasSuffix("s") && !name.hasSuffix("ss") { name.removeLast() }
        return name
    }

    // MARK: Helpers

    /// Asks for access if needed, then runs the work off the main thread
    private func withAccess(to type: EKEntityType, _ call: CAPPluginCall, _ work: @escaping () throws -> Void) {
        let done: (Bool, Error?) -> Void = { granted, _ in
            guard granted else {
                let name = type == .event ? "Calendar" : "Reminders"
                let setting = type == .event ? "Calendars" : "Reminders"
                call.reject("\(name) access is off. Turn it on in Settings > Apps > ProTeen > \(setting).", "DENIED")
                return
            }
            self.run(call, work)
        }
        // Full access is needed to find and update what was added earlier
        if #available(iOS 17.0, *) {
            if type == .event {
                store.requestFullAccessToEvents(completion: done)
            } else {
                store.requestFullAccessToReminders(completion: done)
            }
        } else {
            store.requestAccess(to: type, completion: done)
        }
    }

    private func run(_ call: CAPPluginCall, _ work: @escaping () throws -> Void) {
        queue.async {
            do {
                try work()
            } catch {
                self.store.reset() // drop everything that wasn't committed
                call.reject(error.localizedDescription)
            }
        }
    }

    private static func date(_ milliseconds: Double) -> Date {
        Date(timeIntervalSince1970: milliseconds / 1000)
    }

    private static func error(_ message: String) -> NSError {
        NSError(domain: "ProTeen", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private static func key(for type: EKEntityType) -> String {
        type == .event ? "proteen-calendar-id" : "proteen-reminders-id"
    }

    private func savedCalendar(for type: EKEntityType) -> EKCalendar? {
        let defaults = UserDefaults.standard
        if let id = defaults.string(forKey: Self.key(for: type)), let calendar = store.calendar(withIdentifier: id) {
            return calendar
        }
        // After reinstalling the app, carry on with the one from before
        let calendar = store.calendars(for: type).first { $0.title == "ProTeen" && $0.allowsContentModifications }
        if let calendar { defaults.set(calendar.calendarIdentifier, forKey: Self.key(for: type)) }
        return calendar
    }

    /// The calendar or reminders list called "ProTeen", created when it's first needed
    private func ownCalendar(for type: EKEntityType) throws -> EKCalendar {
        if let calendar = savedCalendar(for: type) { return calendar }

        // Prefer the account that new entries normally go to (such as iCloud). Some accounts
        // don't let apps add calendars, so fall back to one kept on this device.
        let usual = type == .event ? store.defaultCalendarForNewEvents : store.defaultCalendarForNewReminders()
        let sources = [usual?.source].compactMap { $0 }
            + store.sources.filter { $0.sourceType == .local || $0.sourceType == .calDAV }
        var lastError: Error?
        for source in sources {
            let calendar = EKCalendar(for: type, eventStore: store)
            calendar.title = "ProTeen"
            calendar.cgColor = UIColor(red: 0.18, green: 0.48, blue: 0.31, alpha: 1).cgColor
            calendar.source = source
            do {
                try store.saveCalendar(calendar, commit: true)
                UserDefaults.standard.set(calendar.calendarIdentifier, forKey: Self.key(for: type))
                return calendar
            } catch {
                lastError = error
            }
        }
        throw lastError ?? Self.error("No account on this device allows new calendars.")
    }
}

/// Registers the plugins that are part of this app rather than an npm package
class ProTeenViewController: CAPBridgeViewController {
    private let tabs = ProTeenTabsPlugin()
    private let loading = ProTeenLoadingPlugin()

    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(ProTeenCalendarPlugin())
        bridge?.registerPluginInstance(ProTeenHealthPlugin())
        bridge?.registerPluginInstance(tabs)
        bridge?.registerPluginInstance(loading)
        // Earlier versions planned notifications days ahead, and iOS keeps those after an update
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        loading.show(over: view)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        tabs.layout()
    }
}
