//
//  ZinaTests.swift
//  ZinaTests
//
//  Created by Pascal Cyusa on 12/24/24.
//

import Foundation
import Testing
@testable import Zina

private let day = 86_400.0

private func folder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor
struct StoreTests {
    @Test func readsPeopleSavedByTheFirstVersion() throws {
        let dir = try folder()
        let a = UUID(), b = UUID()
        let old = """
        [{"id":"\(a)","name":"Ana","meetingPlace":"School Event","connections":["\(b)"]},
         {"id":"\(b)","name":"Ben","meetingPlace":"Party","connections":["\(a)"]}]
        """
        let file = dir.appendingPathComponent("savedPeople.json")
        try Data(old.utf8).write(to: file)

        let store = PersonStore(directory: dir)
        #expect(store.people.map(\.name) == ["Ana", "Ben"])
        #expect(store.people[0].connections == [b])
        #expect(store.people[0].meetingPlace == .school)
        #expect(store.people.allSatisfy { $0.angle != nil && $0.warmth() == .warm })
        #expect(try Data(contentsOf: file) == Data(old.utf8))

        // The date they were carried over must stick, or they would never drift.
        let again = PersonStore(directory: dir)
        #expect(again.people == store.people)
    }

    @Test func keepsACopyOfAFileItCannotRead() throws {
        let dir = try folder()
        try Data("not json".utf8).write(to: dir.appendingPathComponent("zina.json"))
        let store = PersonStore(directory: dir)
        #expect(store.problem != nil)
        store.add(Person(name: "New"))
        let copies = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasPrefix("zina-unreadable") }
        #expect(copies.count == 1)
        #expect(try String(contentsOf: dir.appendingPathComponent(copies[0]), encoding: .utf8) == "not json")
    }

    @Test func knowingSomeoneGoesBothWays() throws {
        let store = PersonStore(directory: try folder())
        let a = Person(name: "A"), b = Person(name: "B")
        store.add(a)
        store.add(b)
        var edited = store.person(a.id)!
        edited.connections = [b.id]
        store.update(edited)
        #expect(store.person(b.id)!.connections == [a.id])
        edited.connections = []
        store.update(edited)
        #expect(store.person(b.id)!.connections.isEmpty)
    }

    @Test func deletingRemovesEveryTrace() throws {
        let store = PersonStore(directory: try folder())
        let a = Person(name: "A")
        store.add(a)
        let b = Person(name: "B", connections: [a.id])
        store.add(b)
        store.save(Constellation(name: "C", hue: .mint, members: [a.id, b.id]))
        store.delete(a.id)
        #expect(store.person(b.id)!.connections.isEmpty)
        #expect(store.constellations[0].members == [b.id])
    }

    @Test func removingSamplesKeepsRealPeople() throws {
        let store = PersonStore(directory: try folder())
        store.add(Person(name: "Real"))
        store.addSamples()
        #expect(store.people.count > 10)
        store.removeSamples()
        #expect(store.people.map(\.name) == ["Real"])
        #expect(store.constellations.isEmpty)
    }

    @Test func loggingCanBeUndone() throws {
        let store = PersonStore(directory: try folder())
        let a = Person(name: "A", addedAt: .now.addingTimeInterval(-300 * day))
        store.add(a)
        #expect(store.person(a.id)!.warmth() == .drifting)
        let ids = store.log(.call, for: [a.id])
        #expect(store.person(a.id)!.warmth() == .warm)
        store.removeInteractions(ids)
        #expect(store.person(a.id)!.warmth() == .drifting)
    }
}

struct DriftTests {
    @Test func warmthFollowsTheRhythm() {
        let now = Date.now
        func person(_ days: Double) -> Person {
            Person(name: "A", orbit: .close, addedAt: now.addingTimeInterval(-days * day))
        }
        #expect(person(10).warmth(now: now) == .warm)
        #expect(person(25).warmth(now: now) == .cooling)
        #expect(person(31).warmth(now: now) == .drifting)
        #expect(person(10).slip(now: now) == 0)
        #expect(person(4000).slip(now: now) < 0.5)
    }

    @Test func aNoteIsNotContact() {
        let old = Date.now.addingTimeInterval(-100 * day)
        let p = Person(name: "A", interactions: [Interaction(kind: .note)], addedAt: old)
        #expect(p.lastContact == old)
    }

    @Test func leapBirthdayStillComesRound() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = calendar.date(from: DateComponents(year: 2027, month: 2, day: 1))!
        let next = Birthday(month: 2, day: 29).next(from: now, calendar: calendar)!
        #expect(calendar.dateComponents([.year, .month, .day], from: next) == DateComponents(year: 2027, month: 3, day: 1))
    }
}

struct LayoutTests {
    let layout = SkyLayout(size: CGSize(width: 390, height: 560))

    @Test func touchFindsTheOrbitItIsOn() {
        for orbit in Orbit.allCases {
            let place = layout.place(at: layout.point(orbit: Double(orbit.rawValue), angle: 1))
            #expect(place.orbit == orbit)
            #expect(abs(place.angle - 1) < 0.0001)
        }
    }

    @Test func zoomKeepsThePointUnderTheFingers() {
        let before = layout.point(orbit: 2, angle: 0.5)
        let after = layout.zoomed(to: 2, around: before).point(orbit: 2, angle: 0.5)
        #expect(abs(before.x - after.x) < 0.001 && abs(before.y - after.y) < 0.001)
    }

    @Test func newStarsTakeTheWidestGap() {
        let angle = SkyLayout.freeAngle(among: [0, 1], orbit: .inner)
        #expect(abs(angle - (1 + (2 * .pi - 1) / 2)) < 0.0001)
    }

    @Test func cardHidesNeitherItsStarNorTheSun() {
        let card = CGSize(width: 252, height: 164)
        for size in [CGSize(width: 402, height: 610), CGSize(width: 375, height: 430)] {
            let layout = SkyLayout(size: size)
            for orbit in Orbit.allCases {
                for step in 0..<24 {
                    let star = layout.point(orbit: Double(orbit.rawValue), angle: Double(step) * .pi / 12)
                    let c = layout.cardCenter(size: card, star: star)
                    let rect = CGRect(x: c.x - 126, y: c.y - 82, width: 252, height: 164)
                    #expect(CGRect(origin: .zero, size: size).contains(rect))
                    #expect(!rect.contains(star), "\(size) \(orbit) step \(step)")
                    #expect(!rect.contains(layout.center), "\(size) \(orbit) step \(step)")
                }
            }
        }
    }

    @Test func chainVisitsEveryStarOnce() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 90, y: 0)]
        let xs = SkyLayout.chain(points).map(\.x)
        #expect(xs == xs.sorted() || xs == xs.sorted(by: >))
        #expect(xs.count == 4)
    }
}

struct InsightTests {
    @Test func quickLogFindsNames() {
        let maya = Person(name: "Maya Lindqvist"), leo = Person(name: "Léo Park"), leo2 = Person(name: "Leo Brandt")
        let all = [maya, leo, leo2]
        #expect(QuickLog.match("Coffee with maya's sister", in: all).certain == [maya.id])
        #expect(Set(QuickLog.match("Called Leo", in: all).possible) == [leo.id, leo2.id])
        #expect(QuickLog.match("Called Leo Brandt", in: all) == .init(certain: [leo2.id]))
        #expect(QuickLog.match("Mayanaise", in: all) == .init())
        #expect(QuickLog.kind(of: "Called Leo") == .call)
        #expect(QuickLog.kind(of: "Recalled something") == .caughtUp)
    }

    @Test func introducesPeopleWithTwoMutuals() {
        var a = Person(name: "A"), b = Person(name: "B"), c = Person(name: "C"), d = Person(name: "D")
        a.connections = [c.id, d.id]; b.connections = [c.id, d.id]
        c.connections = [a.id, b.id]; d.connections = [a.id, b.id]
        c.connections.insert(d.id); d.connections.insert(c.id)
        let found = Insights.introductions([a, b, c, d])
        #expect(found.count == 1)
        #expect(Set([found[0].first, found[0].second]) == [a.id, b.id])
    }

    @Test func closerPeopleComeFirst() {
        let old = Date.now.addingTimeInterval(-2000 * day)
        let far = Person(name: "Far", orbit: .outer, addedAt: old), near = Person(name: "Near", orbit: .inner, addedAt: old)
        #expect(Insights(people: [far, near]).reachOut == [near.id, far.id])
    }
}
