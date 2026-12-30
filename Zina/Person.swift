// Person.swift
import Foundation

struct Person: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var meetingPlace: MeetingPlace
    var connections: Set<UUID>  // IDs of people they know

    /// 1 is closest to you, `Orbit.allCases.count` is furthest.
    var orbit: Orbit
    /// Where the star sits on its orbit, in radians. The store fills this in.
    var angle: Double?
    /// Overrides how often you want to be in touch. `nil` uses the orbit's rhythm.
    var cadenceDays: Int?

    var phone: String
    var email: String
    var birthday: Birthday?
    var notes: String
    var interactions: [Interaction]
    var addedAt: Date
    var isSample: Bool

    init(
        id: UUID = UUID(),
        name: String,
        meetingPlace: MeetingPlace = .other,
        connections: Set<UUID> = [],
        orbit: Orbit = .circle,
        angle: Double? = nil,
        cadenceDays: Int? = nil,
        phone: String = "",
        email: String = "",
        birthday: Birthday? = nil,
        notes: String = "",
        interactions: [Interaction] = [],
        addedAt: Date = .now,
        isSample: Bool = false
    ) {
        self.id = id
        self.name = name
        self.meetingPlace = meetingPlace
        self.connections = connections
        self.orbit = orbit
        self.angle = angle
        self.cadenceDays = cadenceDays
        self.phone = phone
        self.email = email
        self.birthday = birthday
        self.notes = notes
        self.interactions = interactions
        self.addedAt = addedAt
        self.isSample = isSample
    }

    // Files written by the first version only hold id, name, meetingPlace and connections.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        meetingPlace = (try? c.decode(MeetingPlace.self, forKey: .meetingPlace)) ?? .other
        connections = try c.decodeIfPresent(Set<UUID>.self, forKey: .connections) ?? []
        orbit = try c.decodeIfPresent(Orbit.self, forKey: .orbit) ?? .circle
        angle = try c.decodeIfPresent(Double.self, forKey: .angle)
        cadenceDays = try c.decodeIfPresent(Int.self, forKey: .cadenceDays)
        phone = try c.decodeIfPresent(String.self, forKey: .phone) ?? ""
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        birthday = try c.decodeIfPresent(Birthday.self, forKey: .birthday)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        interactions = try c.decodeIfPresent([Interaction].self, forKey: .interactions) ?? []
        addedAt = try c.decodeIfPresent(Date.self, forKey: .addedAt) ?? .now
        isSample = try c.decodeIfPresent(Bool.self, forKey: .isSample) ?? false
    }
}

enum MeetingPlace: String, CaseIterable, Codable {
    case party = "Party"
    case work = "Work"
    case school = "School Event"
    case conference = "Conference"
    case socialMedia = "Social Media"
    case other = "Other"
}

/// How close someone is to you, and how often you want to be in touch.
enum Orbit: Int, CaseIterable, Codable, Identifiable {
    case inner = 1, close, circle, outer

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .inner: "Inner"
        case .close: "Close"
        case .circle: "Circle"
        case .outer: "Outer"
        }
    }

    var cadenceDays: Int {
        switch self {
        case .inner: 7
        case .close: 30
        case .circle: 90
        case .outer: 180
        }
    }

    var rhythm: String { Rhythm.label(days: cadenceDays) }
}

enum Rhythm {
    static let choices = [7, 14, 30, 60, 90, 180, 365]

    static func label(days: Int) -> String {
        switch days {
        case 7: "Every week"
        case 14: "Every 2 weeks"
        case 30: "Every month"
        case 60: "Every 2 months"
        case 90: "Every 3 months"
        case 180: "Every 6 months"
        case 365: "Every year"
        default: "Every \(days) days"
        }
    }
}

struct Interaction: Identifiable, Codable, Equatable {
    enum Kind: String, CaseIterable, Codable, Identifiable {
        case caughtUp, call, message, note

        var id: String { rawValue }

        var title: String {
            switch self {
            case .caughtUp: "Caught up"
            case .call: "Call"
            case .message: "Message"
            case .note: "Note only"
            }
        }

        var symbol: String {
            switch self {
            case .caughtUp: "cup.and.saucer"
            case .call: "phone"
            case .message: "bubble.left"
            case .note: "note.text"
            }
        }

        /// A note is something to remember. It doesn't count as being in touch.
        var countsAsContact: Bool { self != .note }
    }

    var id = UUID()
    var date: Date = .now
    var kind: Kind
    var text: String = ""
}

struct Birthday: Codable, Equatable {
    var month: Int
    var day: Int

    /// The next time this birthday comes round, today included.
    func next(from now: Date = .now, calendar: Calendar = .current) -> Date? {
        let today = calendar.startOfDay(for: now)
        let year = calendar.component(.year, from: today)
        for y in [year, year + 1] {
            // 29 February rolls to 1 March in a common year.
            if let date = calendar.date(from: DateComponents(year: y, month: month, day: day)), date >= today {
                return date
            }
        }
        return nil
    }
}

/// A named, coloured group of people, drawn as lines between their stars.
struct Constellation: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var hue: Hue
    var members: Set<UUID> = []
    var isSample = false

    enum Hue: String, CaseIterable, Codable, Identifiable {
        case coral, mint, green, orange, citron, violet
        var id: String { rawValue }
    }
}

// MARK: - Drift

enum Warmth: Int, CaseIterable {
    case warm, cooling, drifting

    var title: String {
        switch self {
        case .warm: "In touch"
        case .cooling: "Cooling"
        case .drifting: "Drifting"
        }
    }
}

extension Person {
    var rhythmDays: Int { max(1, cadenceDays ?? orbit.cadenceDays) }

    /// The last time you were in touch. Someone new counts from the day you added them.
    var lastContact: Date {
        interactions.filter { $0.kind.countsAsContact }.map(\.date).max() ?? addedAt
    }

    var hasBeenContacted: Bool { interactions.contains { $0.kind.countsAsContact } }

    var dueDate: Date { lastContact.addingTimeInterval(Double(rhythmDays) * 86_400) }

    func daysSinceContact(now: Date = .now) -> Int {
        max(0, Int(now.timeIntervalSince(lastContact) / 86_400))
    }

    /// 0 just after contact, 1 when their rhythm says it's time, above 1 when overdue.
    func drift(now: Date = .now) -> Double {
        max(0, now.timeIntervalSince(lastContact) / (Double(rhythmDays) * 86_400))
    }

    func warmth(now: Date = .now) -> Warmth {
        switch drift(now: now) {
        case ..<0.7: .warm
        case ..<1: .cooling
        default: .drifting
        }
    }

    /// How far a star has slipped outward, as a fraction of the gap to the next orbit.
    func slip(now: Date = .now) -> Double {
        min(1, max(0, (drift(now: now) - 1) / 1.5)) * 0.42
    }

    var firstName: String { name.split(separator: " ").first.map(String.init) ?? name }

    func agoLabel(now: Date = .now) -> String {
        let label = sinceLabel(now: now)
        return label == "today" ? label : "\(label) ago"
    }

    func sinceLabel(now: Date = .now) -> String {
        let d = daysSinceContact(now: now)
        switch d {
        case 0: return "today"
        case ..<14: return "\(d)d"
        case ..<60: return "\(d / 7)w"
        case ..<730: return "\(d / 30)mo"
        default: return "\(d / 365)y"
        }
    }
}
