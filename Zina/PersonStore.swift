// PersonStore.swift
import Foundation
import Observation

struct SkyArchive: Codable {
    var version = 2
    var people: [Person]
    var constellations: [Constellation]
}

@MainActor
@Observable
final class PersonStore {
    private(set) var people: [Person] = []
    private(set) var constellations: [Constellation] = []
    /// Shown to the user when saved data could not be read or written.
    var problem: String?

    /// Goes up on every change, so views can recompute only when needed.
    private(set) var revision = 0

    @ObservationIgnored private let directory: URL
    @ObservationIgnored private var canSave = true
    @ObservationIgnored var onChange: (([Person]) -> Void)?

    private var archiveURL: URL { directory.appendingPathComponent("zina.json") }
    /// Written by the first version of the app. Read once and then left alone as a backup.
    private var legacyURL: URL { directory.appendingPathComponent("savedPeople.json") }

    init(directory: URL? = nil) {
        self.directory = directory
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        load()
    }

    // MARK: Lookup

    func person(_ id: UUID?) -> Person? {
        guard let id else { return nil }
        return people.first { $0.id == id }
    }

    func constellations(of id: UUID) -> [Constellation] {
        constellations.filter { $0.members.contains(id) }
    }

    var hasSamples: Bool { people.contains(where: \.isSample) }

    // MARK: People

    func add(_ person: Person) {
        guard !people.contains(where: { $0.id == person.id }) else { return update(person) }
        var new = person
        new.connections.remove(new.id)
        if new.angle == nil { new.angle = freeAngle(on: new.orbit) }
        people.append(new)
        syncConnections(of: new)
        commit()
    }

    func update(_ person: Person) {
        guard let index = people.firstIndex(where: { $0.id == person.id }) else { return }
        var new = person
        new.connections.remove(new.id)
        if new.orbit != people[index].orbit, new.angle == people[index].angle {
            new.angle = freeAngle(on: new.orbit)
        }
        people[index] = new
        syncConnections(of: new)
        commit()
    }

    func delete(_ id: UUID) {
        remove([id])
        commit()
    }

    func move(_ id: UUID, to orbit: Orbit, angle: Double) {
        guard let index = people.firstIndex(where: { $0.id == id }) else { return }
        people[index].orbit = orbit
        people[index].angle = angle
        commit()
    }

    // MARK: Interactions

    @discardableResult
    func log(_ kind: Interaction.Kind, text: String = "", date: Date = .now, for ids: [UUID]) -> [UUID] {
        var logged: [UUID] = []
        for id in ids {
            guard let index = people.firstIndex(where: { $0.id == id }) else { continue }
            let entry = Interaction(date: date, kind: kind, text: text)
            people[index].interactions.append(entry)
            logged.append(entry.id)
        }
        if !logged.isEmpty { commit() }
        return logged
    }

    func removeInteractions(_ ids: [UUID]) {
        let gone = Set(ids)
        for index in people.indices {
            people[index].interactions.removeAll { gone.contains($0.id) }
        }
        commit()
    }

    // MARK: Constellations

    func save(_ constellation: Constellation) {
        if let index = constellations.firstIndex(where: { $0.id == constellation.id }) {
            constellations[index] = constellation
        } else {
            constellations.append(constellation)
        }
        commit()
    }

    func deleteConstellation(_ id: UUID) {
        constellations.removeAll { $0.id == id }
        commit()
    }

    func setConstellations(_ ids: Set<UUID>, for person: UUID) {
        for index in constellations.indices {
            if ids.contains(constellations[index].id) {
                constellations[index].members.insert(person)
            } else {
                constellations[index].members.remove(person)
            }
        }
        commit()
    }

    // MARK: Sample sky

    func addSamples(now: Date = .now) {
        guard !hasSamples else { return }
        let sample = SampleSky.make(now: now)
        for var person in sample.people {
            person.angle = person.angle ?? freeAngle(on: person.orbit)
            people.append(person)
        }
        constellations += sample.constellations
        commit()
    }

    func removeSamples() {
        remove(Set(people.filter(\.isSample).map(\.id)))
        // Keep a sample constellation if real people have joined it.
        constellations.removeAll { $0.isSample && $0.members.isEmpty }
        commit()
    }

    // MARK: Internals

    private func remove(_ ids: Set<UUID>) {
        people.removeAll { ids.contains($0.id) }
        for index in people.indices { people[index].connections.subtract(ids) }
        for index in constellations.indices { constellations[index].members.subtract(ids) }
    }

    /// Knowing someone goes both ways.
    private func syncConnections(of person: Person) {
        for index in people.indices where people[index].id != person.id {
            if person.connections.contains(people[index].id) {
                people[index].connections.insert(person.id)
            } else {
                people[index].connections.remove(person.id)
            }
        }
    }

    private func freeAngle(on orbit: Orbit) -> Double {
        SkyLayout.freeAngle(among: people.filter { $0.orbit == orbit }.compactMap(\.angle), orbit: orbit)
    }

    private func commit() {
        revision += 1
        write()
        onChange?(people)
    }

    private func write() {
        guard canSave else { return }
        do {
            let data = try JSONEncoder().encode(SkyArchive(people: people, constellations: constellations))
            try data.write(to: archiveURL, options: .atomic)
        } catch {
            problem = "Your last change could not be saved. \(error.localizedDescription)"
        }
    }

    private func load() {
        let files = FileManager.default
        do {
            if files.fileExists(atPath: archiveURL.path) {
                let archive = try JSONDecoder().decode(SkyArchive.self, from: Data(contentsOf: archiveURL))
                people = archive.people
                constellations = archive.constellations
            } else if files.fileExists(atPath: legacyURL.path) {
                people = try JSONDecoder().decode([Person].self, from: Data(contentsOf: legacyURL))
                placeAll()
                write()
            }
            placeAll()
        } catch {
            // Never save over a file we failed to read: keep a copy first, or stop saving.
            let source = files.fileExists(atPath: archiveURL.path) ? archiveURL : legacyURL
            let copy = directory.appendingPathComponent("zina-unreadable-\(Int(Date.now.timeIntervalSince1970)).json")
            do {
                try files.copyItem(at: source, to: copy)
                problem = "Your saved people could not be read. A copy was kept as \(copy.lastPathComponent)."
            } catch {
                canSave = false
                problem = "Your saved people could not be read, so nothing new will be saved until that is fixed."
            }
        }
    }

    private func placeAll() {
        for index in people.indices where people[index].angle == nil {
            people[index].angle = freeAngle(on: people[index].orbit)
        }
    }
}
