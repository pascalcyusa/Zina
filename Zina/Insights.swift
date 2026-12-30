// Insights.swift
import Foundation

/// Finds who a typed line is about, so "Coffee with Maya" can be logged in one go.
enum QuickLog {
    struct Match: Equatable {
        /// People the text clearly names.
        var certain: [UUID] = []
        /// People who share a first name that was typed without a surname.
        var possible: [UUID] = []
    }

    static func words(_ text: String) -> [String] {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .lowercased()
            .replacingOccurrences(of: "'s", with: "")
            .replacingOccurrences(of: "’s", with: "")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    static func match(_ text: String, in people: [Person]) -> Match {
        let typed = words(text)
        guard !typed.isEmpty else { return Match() }
        var match = Match()
        var claimed = Set<Int>()

        for person in people.sorted(by: { $0.name.count > $1.name.count }) {
            let name = words(person.name)
            guard name.count > 1, typed.count >= name.count else { continue }
            for start in 0...(typed.count - name.count)
            where Array(typed[start..<start + name.count]) == name {
                let range = Set(start..<start + name.count)
                guard claimed.isDisjoint(with: range) else { continue }
                claimed.formUnion(range)
                if !match.certain.contains(person.id) { match.certain.append(person.id) }
            }
        }

        for (index, word) in typed.enumerated() where !claimed.contains(index) {
            let hits = people.filter { words($0.name).first == word && !match.certain.contains($0.id) }
            if hits.count == 1 {
                match.certain.append(hits[0].id)
            } else {
                match.possible += hits.map(\.id).filter { !match.possible.contains($0) }
            }
        }
        return match
    }

    static func kind(of text: String) -> Interaction.Kind {
        let typed = Set(words(text))
        if !typed.isDisjoint(with: ["call", "called", "phone", "phoned", "rang", "facetime"]) { return .call }
        if !typed.isDisjoint(with: ["text", "texted", "message", "messaged", "dm", "email", "emailed", "wrote"]) { return .message }
        if !typed.isDisjoint(with: ["note", "remember"]) { return .note }
        return .caughtUp
    }
}

struct Introduction: Identifiable, Equatable {
    let first: UUID
    let second: UUID
    let mutuals: [UUID]
    var id: String { first.uuidString + second.uuidString }
}

struct Insights: Equatable {
    struct UpcomingBirthday: Identifiable, Equatable {
        let id: UUID
        let date: Date
    }

    var reachOut: [UUID] = []
    var birthdays: [UpcomingBirthday] = []
    var introductions: [Introduction] = []
    var connector: UUID?
    var counts: [Warmth: Int] = [:]

    init() {}

    init(people: [Person], now: Date = .now, calendar: Calendar = .current) {
        counts = Dictionary(grouping: people) { $0.warmth(now: now) }.mapValues(\.count)

        // Being late with someone close matters more than being late with someone distant.
        func urgency(_ p: Person) -> Double { min(p.drift(now: now), 4) / Double(p.orbit.rawValue).squareRoot() }
        reachOut = people.filter { $0.drift(now: now) >= 1 }
            .sorted { urgency($0) > urgency($1) }
            .prefix(5).map(\.id)

        let horizon = now.addingTimeInterval(45 * 86_400)
        birthdays = people.compactMap { p in
            p.birthday?.next(from: now, calendar: calendar).map { UpcomingBirthday(id: p.id, date: $0) }
        }
        .filter { $0.date <= horizon }
        .sorted { $0.date < $1.date }

        connector = people.filter { $0.connections.count > 1 }
            .max { $0.connections.count < $1.connections.count }?.id

        introductions = Self.introductions(people)
    }

    /// Pairs who don't know each other but have at least two people in common.
    static func introductions(_ people: [Person]) -> [Introduction] {
        let order = Dictionary(uniqueKeysWithValues: people.enumerated().map { ($1.id, $0) })
        struct Pair: Hashable { let a: Int, b: Int }
        var shared: [Pair: [UUID]] = [:]
        for person in people {
            let known = person.connections.compactMap { order[$0] }.sorted()
            for (i, a) in known.enumerated() {
                for b in known[(i + 1)...] where !people[a].connections.contains(people[b].id) {
                    shared[Pair(a: a, b: b), default: []].append(person.id)
                }
            }
        }
        return shared.filter { $0.value.count >= 2 }
            .sorted { ($1.value.count, $0.key.a, $0.key.b) < ($0.value.count, $1.key.a, $1.key.b) }
            .prefix(4)
            .map { Introduction(first: people[$0.key.a].id, second: people[$0.key.b].id, mutuals: $0.value) }
    }
}
