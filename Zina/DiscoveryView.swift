import SwiftUI

struct DiscoveryView: View {
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky
    @Environment(\.openURL) private var openURL
    @State private var insights = Insights()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                balance
                if !insights.reachOut.isEmpty { reachOut }
                if !insights.birthdays.isEmpty { birthdays }
                if !insights.introductions.isEmpty { introductions }
                if let person = store.person(insights.connector) { connector(person) }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .onChange(of: store.revision, initial: true) { _, _ in insights = Insights(people: store.people) }
    }

    private var balance: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Discover").type(.largeTitle, .semibold)
            let total = max(1, store.people.count)
            GeometryReader { geometry in
                HStack(spacing: 3) {
                    ForEach(Warmth.allCases, id: \.self) { warmth in
                        let share = CGFloat(insights.counts[warmth] ?? 0) / CGFloat(total)
                        if share > 0 {
                            Capsule().fill(warmth.color).frame(width: max(8, (geometry.size.width - 6) * share))
                        }
                    }
                }
            }
            .frame(height: 8)
            .clipped()
            .accessibilityHidden(true)
            HStack(spacing: 18) {
                ForEach(Warmth.allCases, id: \.self) { warmth in
                    HStack(spacing: 6) {
                        Circle().fill(warmth.color).frame(width: 7, height: 7)
                        Text("\(insights.counts[warmth] ?? 0) \(warmth.title.lowercased())").type(.footnote)
                    }
                }
            }
            .foregroundStyle(Theme.dim)
        }
    }

    private var reachOut: some View {
        section("Bring back into orbit") {
            ForEach(insights.reachOut, id: \.self) { id in
                if let person = store.person(id) {
                    HStack(spacing: 4) {
                        Button { sky.detail = person } label: {
                            PersonRow(person: person, caption: "\(person.orbit.title) orbit, \(Rhythm.label(days: person.rhythmDays).lowercased())")
                        }
                        if let url = person.messageURL {
                            icon("Message \(person.firstName)", "bubble.left") { openURL(url) }
                        }
                        icon("Log contact with \(person.firstName)", "checkmark.circle") {
                            sky.log(.caughtUp, for: [person.id], in: store)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var birthdays: some View {
        section("Birthdays coming up") {
            ForEach(insights.birthdays) { item in
                if let person = store.person(item.id) {
                    Button { sky.detail = person } label: {
                        HStack {
                            Text(person.name).type(.body, .medium)
                            Spacer()
                            Text(item.date, format: .dateTime.day().month(.wide)).type(.subheadline).foregroundStyle(Theme.sun)
                        }
                        .frame(minHeight: 50)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var introductions: some View {
        section("People who should meet") {
            ForEach(insights.introductions) { pair in
                if let a = store.person(pair.first), let b = store.person(pair.second) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("\(a.name) and \(b.name)").type(.body, .medium)
                        Text("Both know \(pair.mutuals.compactMap { store.person($0)?.firstName }.formatted(.list(type: .and))).")
                            .type(.subheadline).foregroundStyle(Theme.dim)
                        Button("They've met") {
                            var updated = a
                            updated.connections.insert(b.id)
                            store.update(updated)
                        }
                        .type(.subheadline, .semibold)
                        .foregroundStyle(Theme.mint)
                        .frame(minHeight: 44)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 4)
                    .panel()
                    .padding(.bottom, 8)
                }
            }
        }
    }

    private func connector(_ person: Person) -> some View {
        section("Your brightest link") {
            Button { sky.show(person.id) } label: {
                Text("\(person.name) knows \(person.connections.count) other people in your sky.")
                    .type(.body)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).type(.title3, .semibold)
            content()
        }
    }

    private func icon(_ label: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(label, systemImage: symbol, action: action)
            .labelStyle(.iconOnly)
            .font(.system(size: 20, weight: .light))
            .foregroundStyle(Theme.mint)
            .frame(width: 44, height: 44)
    }
}
