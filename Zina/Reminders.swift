// Reminders.swift
import Foundation
import UserNotifications

/// Local notifications for people who are due a hello, and for birthdays. Nothing leaves the phone.
@MainActor
final class Reminders {
    static let shared = Reminders()
    static let key = "remindersOn"

    private var work: Task<Void, Never>?
    private var isOn: Bool { UserDefaults.standard.bool(forKey: Self.key) }

    /// Returns false when notifications are not allowed for the app.
    func turnOn(_ people: [Person]) async -> Bool {
        let allowed = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        UserDefaults.standard.set(allowed, forKey: Self.key)
        schedule(people)
        return allowed
    }

    func turnOff() {
        UserDefaults.standard.set(false, forKey: Self.key)
        schedule([])
    }

    func schedule(_ people: [Person]) {
        work?.cancel()
        let requests = isOn ? Self.requests(for: people) : []
        work = Task {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            let center = UNUserNotificationCenter.current()
            center.removeAllPendingNotificationRequests()
            for request in requests {
                guard !Task.isCancelled else { return }
                try? await center.add(request)
            }
        }
    }

    private static func requests(for people: [Person], now: Date = .now) -> [UNNotificationRequest] {
        let calendar = Calendar.current
        var planned: [(date: Date, id: String, title: String, body: String)] = []
        for person in people where !person.isSample {
            if let due = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: person.dueDate), due > now {
                planned.append((due, "due-\(person.id)", "\(person.firstName) is starting to drift",
                                "It has been \(person.rhythmDays) days. A short hello brings them back."))
            }
            if let birthday = person.birthday?.next(from: now),
               let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: birthday), morning > now {
                planned.append((morning, "birthday-\(person.id)", "It's \(person.firstName)'s birthday", "Send some light their way."))
            }
        }
        // iOS keeps at most 64 pending notifications per app.
        return planned.sorted { $0.date < $1.date }.prefix(60).map { plan in
            let content = UNMutableNotificationContent()
            content.title = plan.title
            content.body = plan.body
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: plan.date)
            return UNNotificationRequest(identifier: plan.id, content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
        }
    }
}
