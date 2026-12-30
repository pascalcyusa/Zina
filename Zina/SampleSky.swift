// SampleSky.swift
// Made-up people, so the app can be explored before adding anyone real.
import Foundation

enum SampleSky {
    static func make(now: Date = .now, calendar: Calendar = .current) -> (people: [Person], constellations: [Constellation]) {
        typealias Row = (name: String, orbit: Orbit, angle: Double, days: Double, kind: Interaction.Kind, text: String, place: MeetingPlace)
        // Angles are degrees, clockwise from the right.
        let rows: [Row] = [
            ("Maya Lindqvist", .inner, 250, 2, .caughtUp, "Coffee. She starts the new studio job in March.", .school),
            ("Theo Marsh", .inner, 60, 11, .call, "Long call about the move.", .school),
            ("Amara Obi", .close, 200, 9, .caughtUp, "Dinner at her place, met her sister.", .party),
            ("Jonas Weber", .close, 318, 26, .message, "Sent him the climbing gym link.", .work),
            ("Priya Raman", .close, 88, 64, .caughtUp, "Talked about her pottery class.", .work),
            ("Luca Ferri", .circle, 232, 20, .caughtUp, "Ran into him at the market.", .party),
            ("Ines Duarte", .circle, 285, 74, .call, "She is looking for a co-founder.", .conference),
            ("Noah Kim", .circle, 350, 35, .message, "Shared the reading list.", .socialMedia),
            ("Sofia Haddad", .circle, 42, 190, .caughtUp, "Her exhibition opening.", .party),
            ("Elias Berg", .circle, 135, 50, .caughtUp, "Lunch near the office.", .work),
            ("Ruth Adeyemi", .outer, 210, 60, .message, "Congratulated her on the award.", .conference),
            ("Kenji Mori", .outer, 262, 150, .caughtUp, "Panel on city design.", .conference),
            ("Clara Novak", .outer, 325, 400, .call, "Asked about the Prague trip.", .school),
            ("Omar Saleh", .outer, 15, 90, .message, "Traded playlists.", .socialMedia),
            ("Hana Suzuki", .outer, 108, 130, .caughtUp, "Workshop weekend.", .conference),
        ]
        var people = rows.map { row in
            Person(
                name: row.name, meetingPlace: row.place, orbit: row.orbit,
                angle: row.angle * .pi / 180,
                interactions: [Interaction(date: now.addingTimeInterval(-row.days * 86_400), kind: row.kind, text: row.text)],
                addedAt: now.addingTimeInterval(-500 * 86_400), isSample: true
            )
        }

        func link(_ pairs: [(Int, Int)]) {
            for (a, b) in pairs {
                people[a].connections.insert(people[b].id)
                people[b].connections.insert(people[a].id)
            }
        }
        link([(0, 1), (0, 2), (1, 2), (0, 12), (1, 12), (2, 5), (0, 5), (5, 8), (2, 8),
              (3, 4), (4, 9), (3, 9), (6, 10), (6, 11), (10, 14), (11, 14), (3, 6), (7, 13)])

        func birthday(inDays days: Double) -> Birthday {
            let c = calendar.dateComponents([.month, .day], from: now.addingTimeInterval(days * 86_400))
            return Birthday(month: c.month ?? 1, day: c.day ?? 1)
        }
        people[0].birthday = birthday(inDays: 9)
        people[9].birthday = birthday(inDays: 23)
        people[0].notes = "Allergic to walnuts. Loves small galleries and long walks."
        people[4].notes = "Ask how the kiln is going."

        func group(_ name: String, _ hue: Constellation.Hue, _ members: [Int]) -> Constellation {
            Constellation(name: name, hue: hue, members: Set(members.map { people[$0].id }), isSample: true)
        }
        return (people, [
            group("Old friends", .coral, [0, 1, 2, 12]),
            group("Studio", .mint, [3, 4, 9]),
            group("Founders", .citron, [6, 10, 11, 14]),
            group("Sunday market", .violet, [5, 8]),
        ])
    }
}
