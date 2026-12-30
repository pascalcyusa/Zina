import SwiftUI

struct ContactListView: View {
    enum Order: String, CaseIterable, Identifiable {
        case orbit = "Orbit", drift = "Most overdue", name = "Name", recent = "Recently added"
        var id: String { rawValue }
    }

    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky
    @AppStorage("listOrder") private var order = Order.orbit

    var body: some View {
        let people = store.people.filter { sky.matchesSearch($0) && sky.shows($0, in: store.constellations) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("People").type(.largeTitle, .semibold)
                    Spacer()
                    Menu {
                        Picker("Sort by", selection: $order) {
                            ForEach(Order.allCases) { Text($0.rawValue).tag($0) }
                        }
                    } label: {
                        Label(order.rawValue, systemImage: "arrow.up.arrow.down")
                            .type(.subheadline, .medium).frame(minHeight: 44)
                    }
                }
                .padding(.bottom, 6)

                if sky.isFiltered {
                    Button("Filters are on. Show everyone") { sky.clearFilters() }
                        .type(.subheadline, .medium).foregroundStyle(Theme.mint).frame(minHeight: 44)
                }
                if people.isEmpty {
                    Text("Nobody matches.").type(.body).foregroundStyle(Theme.dim).padding(.vertical, 30)
                } else if order == .orbit {
                    ForEach(Orbit.allCases) { orbit in
                        let group = people.filter { $0.orbit == orbit }.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
                        if !group.isEmpty {
                            HStack(alignment: .firstTextBaseline) {
                                Text(orbit.title).type(.headline, .semibold)
                                Text(orbit.rhythm).type(.footnote).foregroundStyle(Theme.dim)
                            }
                            .padding(.top, 20)
                            .padding(.bottom, 4)
                            ForEach(group) { row($0) }
                        }
                    }
                } else {
                    ForEach(sorted(people)) { row($0) }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func sorted(_ people: [Person]) -> [Person] {
        let now = Date.now
        switch order {
        case .orbit, .name: return people.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
        case .drift: return people.sorted { $0.drift(now: now) > $1.drift(now: now) }
        case .recent: return people.sorted { $0.addedAt > $1.addedAt }
        }
    }

    private func row(_ person: Person) -> some View {
        Button { sky.detail = person } label: { PersonRow(person: person) }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Log contact", systemImage: "checkmark.circle") { sky.log(.caughtUp, for: [person.id], in: store) }
                Button("Show in sky", systemImage: "scope") { sky.show(person.id) }
                Button("Edit", systemImage: "pencil") { sky.editing = person }
            }
    }
}

struct PersonRow: View {
    let person: Person
    var caption: String?
    @Environment(PersonStore.self) private var store

    var body: some View {
        HStack(spacing: 12) {
            StarMark(color: person.warmth().color, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(person.name).type(.body, .medium)
                Text(caption ?? detail).type(.footnote).foregroundStyle(Theme.dim).lineLimit(1)
            }
            Spacer(minLength: 8)
            HStack(spacing: 4) {
                ForEach(store.constellations(of: person.id).prefix(3)) { group in
                    Circle().fill(group.hue.color).frame(width: 7, height: 7).accessibilityLabel(group.name)
                }
            }
            Text(person.sinceLabel()).type(.footnote, .medium).monospacedDigit()
                .foregroundStyle(person.warmth().color)
                .frame(minWidth: 34, alignment: .trailing)
        }
        .frame(minHeight: 60)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.ink.opacity(0.07)).frame(height: 1).padding(.leading, 52) }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        if let last = person.interactions.max(by: { $0.date < $1.date }) {
            return last.text.isEmpty ? last.kind.title : last.text
        }
        return person.meetingPlace == .other ? "Nothing logged yet" : "Met: \(person.meetingPlace.rawValue)"
    }
}
