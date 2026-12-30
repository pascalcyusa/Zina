import SwiftUI

struct PersonDetailView: View {
    let id: UUID
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var editing: Person?
    @State private var entry = ""
    @State private var kind = Interaction.Kind.caughtUp
    @State private var date = Date.now

    var body: some View {
        NavigationStack {
            Group {
                if let person = store.person(id) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 30) {
                            header(person)
                            actions(person)
                            if !person.notes.isEmpty {
                                block("Remember") { Text(person.notes).type(.body) }
                            }
                            logger(person)
                            timeline(person)
                            links(person)
                        }
                        .padding(20)
                        .frame(maxWidth: 680)
                        .frame(maxWidth: .infinity)
                    }
                    .scrollDismissesKeyboard(.interactively)
                } else {
                    Color.clear.onAppear { dismiss() }
                }
            }
            .background(Theme.void)
            .foregroundStyle(Theme.ink)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button("Edit") { editing = store.person(id) } }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .sheet(item: $editing) { PersonEditor(person: $0) }
        .presentationBackground(Theme.void)
    }

    private func header(_ person: Person) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(Theme.ink.opacity(0.12), lineWidth: 3)
                Circle().trim(from: 0, to: max(0.02, 1 - min(1, person.drift())))
                    .stroke(person.warmth().color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                StarMark(color: person.warmth().color, size: 104)
            }
            .frame(width: 120, height: 120)
            .animation(.smooth, value: person.lastContact)
            .accessibilityHidden(true)
            Text(person.name).type(.largeTitle, .semibold).multilineTextAlignment(.center)
            Text("\(person.orbit.title) orbit, \(Rhythm.label(days: person.rhythmDays).lowercased())")
                .type(.subheadline).foregroundStyle(Theme.dim)
            Text(status(person)).type(.subheadline, .medium).foregroundStyle(person.warmth().color)
        }
        .frame(maxWidth: .infinity)
    }

    private func status(_ person: Person) -> String {
        let days = Calendar.current.dateComponents(
            [.day], from: Calendar.current.startOfDay(for: .now), to: Calendar.current.startOfDay(for: person.dueDate)
        ).day ?? 0
        let count = "\(abs(days)) \(abs(days) == 1 ? "day" : "days")"
        return days > 0 ? "Say hello within \(count)" : days == 0 ? "Say hello today" : "Overdue by \(count)"
    }

    private func actions(_ person: Person) -> some View {
        HStack(spacing: 10) {
            contact("Message", "bubble.left", person.messageURL)
            contact("Call", "phone", person.callURL)
            contact("Email", "envelope", person.mailURL)
            Button {
                dismiss()
                sky.show(person.id)
            } label: { tile("In sky", "scope") }
        }
        .buttonStyle(.plain)
    }

    private func contact(_ title: String, _ symbol: String, _ url: URL?) -> some View {
        Button { if let url { openURL(url) } } label: { tile(title, symbol) }
            .disabled(url == nil)
            .opacity(url == nil ? 0.35 : 1)
    }

    private func tile(_ title: String, _ symbol: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 20, weight: .light)).frame(height: 24)
            Text(title).type(.caption)
        }
        .frame(maxWidth: .infinity, minHeight: 68)
        .panel(radius: 16)
        .contentShape(.rect)
    }

    private func logger(_ person: Person) -> some View {
        block("Log a moment") {
            VStack(spacing: 14) {
                Picker("Kind", selection: $kind) {
                    ForEach(Interaction.Kind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                TextField("What happened", text: $entry,
                          prompt: Text("What do you want to remember?").foregroundStyle(Theme.dim), axis: .vertical)
                    .type(.body)
                    .lineLimit(1...5)
                    .frame(minHeight: 40)
                HStack {
                    DatePicker("When", selection: $date, in: ...Date.now, displayedComponents: .date).labelsHidden()
                    Spacer()
                    Button("Save") {
                        store.log(kind, text: entry.trimmingCharacters(in: .whitespacesAndNewlines),
                                  date: Calendar.current.isDateInToday(date) ? .now : date, for: [person.id])
                        entry = ""
                        date = .now
                    }
                    .buttonStyle(OutlineButtonStyle(filled: true))
                    .disabled(kind == .note && entry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(16)
            .panel()
            .sensoryFeedback(.success, trigger: person.interactions.count)
        }
    }

    @ViewBuilder private func timeline(_ person: Person) -> some View {
        if !person.interactions.isEmpty {
            block("Timeline") {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(person.interactions.sorted { $0.date > $1.date }) { item in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: item.kind.symbol)
                                .font(.system(size: 15, weight: .light))
                                .foregroundStyle(Theme.mint)
                                .frame(width: 24, height: 22)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.text.isEmpty ? item.kind.title : item.text).type(.body)
                                Text(item.date, format: .dateTime.day().month().year()).type(.footnote).foregroundStyle(Theme.dim)
                            }
                            Spacer(minLength: 0)
                            Menu {
                                Button("Delete entry", systemImage: "trash", role: .destructive) { store.removeInteractions([item.id]) }
                            } label: {
                                Image(systemName: "ellipsis").foregroundStyle(Theme.dim).frame(width: 44, height: 30)
                            }
                            .accessibilityLabel("Entry options")
                        }
                        .padding(.vertical, 10)
                    }
                }
            }
        }
    }

    @ViewBuilder private func links(_ person: Person) -> some View {
        let groups = store.constellations(of: person.id)
        if !groups.isEmpty {
            block("Constellations") {
                ForEach(groups) { group in
                    Label { Text(group.name).type(.body) } icon: { Circle().fill(group.hue.color).frame(width: 10, height: 10) }
                        .frame(minHeight: 32)
                }
            }
        }
        let known = store.people.filter { person.connections.contains($0.id) }
        if !known.isEmpty {
            block("Knows") {
                Text(known.map(\.name).formatted(.list(type: .and))).type(.body)
            }
        }
    }

    private func block(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).type(.title3, .semibold)
            content()
        }
    }
}
