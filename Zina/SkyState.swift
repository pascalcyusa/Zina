// SkyState.swift
// What the interface is currently showing. Nothing here is saved.
import SwiftUI

@MainActor
@Observable
final class SkyState {
    enum Tab: String, CaseIterable { case people, sky, discover }

    struct Toast: Identifiable {
        let id = UUID()
        let text: String
        var undo: (() -> Void)?
    }

    /// A star that has just been logged glides back to its orbit.
    struct Flare {
        let ids: Set<UUID>
        let start: Date
        let slips: [UUID: Double]
        static let duration = 1.6
    }

    var tab: Tab = .sky
    var selected: UUID?
    var moving: UUID?
    var detail: Person?
    var editing: Person?
    var showsMenu = false
    var showsPicker = false

    var search = ""
    var proximity = false
    var hues: Set<Constellation.Hue> = []
    var maxOrbit = Orbit.allCases.count
    var toast: Toast?
    var flare: Flare?

    var isFiltered: Bool { !hues.isEmpty || maxOrbit < Orbit.allCases.count }

    func clearFilters() {
        hues = []
        maxOrbit = Orbit.allCases.count
    }

    func shows(_ person: Person, in constellations: [Constellation]) -> Bool {
        guard person.orbit.rawValue <= maxOrbit else { return false }
        return hues.isEmpty || constellations.contains { hues.contains($0.hue) && $0.members.contains(person.id) }
    }

    func matchesSearch(_ person: Person) -> Bool {
        let query = search.trimmingCharacters(in: .whitespaces)
        return query.isEmpty || person.name.localizedStandardContains(query)
    }

    /// Logs contact, plays the star's return, and offers an undo.
    func log(_ kind: Interaction.Kind, text: String = "", for ids: [UUID], in store: PersonStore) {
        let people = ids.compactMap { store.person($0) }
        guard !people.isEmpty else { return }
        let slips = Dictionary(uniqueKeysWithValues: people.map { ($0.id, $0.slip()) })
        let logged = store.log(kind, text: text, for: ids)
        if kind.countsAsContact { flare = Flare(ids: Set(ids), start: .now, slips: slips) }
        let names = people.map(\.firstName).formatted(.list(type: .and))
        toast = Toast(text: kind == .note ? "Note saved for \(names)" : "Logged with \(names)") { [weak self] in
            store.removeInteractions(logged)
            self?.flare = nil
        }
    }

    func show(_ id: UUID) {
        tab = .sky
        moving = nil
        selected = id
    }
}

extension Person {
    private static func digits(_ s: String) -> String { s.filter { $0.isNumber || $0 == "+" } }

    var messageURL: URL? {
        let number = Self.digits(phone)
        if !number.isEmpty { return URL(string: "sms:\(number)") }
        return mailURL
    }

    var callURL: URL? {
        let number = Self.digits(phone)
        return number.isEmpty ? nil : URL(string: "tel:\(number)")
    }

    var mailURL: URL? {
        guard !email.isEmpty else { return nil }
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = email
        return parts.url
    }
}
