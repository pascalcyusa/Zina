import SwiftUI

/// Constellations, modes and filters. Filters apply as you change them.
struct SkyMenu: View {
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Reminders.key) private var remindersOn = false
    @State private var remindersBlocked = false

    var body: some View {
        @Bindable var sky = sky
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        ConstellationsView()
                    } label: {
                        Label("Constellations", systemImage: "point.3.connected.trianglepath.dotted").badge(store.constellations.count)
                    }
                    Toggle(isOn: $sky.proximity) {
                        Label("Proximity mode", systemImage: "gauge.with.needle")
                    }
                    Toggle(isOn: Binding(get: { remindersOn }, set: setReminders)) {
                        Label("Reminders", systemImage: "bell")
                    }
                } footer: {
                    Text(remindersBlocked
                         ? "Notifications are off for Zina. Turn them on in the Settings app, then try again."
                         : "Proximity colours each star by how long it has been. Reminders arrive when someone starts to drift, and on birthdays.")
                }
                .listRowBackground(Theme.panel)

                Section("Show by colour") {
                    HStack(spacing: 0) {
                        ForEach(Constellation.Hue.allCases) { hue in
                            let on = sky.hues.contains(hue)
                            Button { sky.hues.formSymmetricDifference([hue]) } label: {
                                Circle().fill(hue.color).frame(width: 32, height: 32)
                                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: on ? 2 : 0).padding(-4))
                                    .opacity(sky.hues.isEmpty || on ? 1 : 0.4)
                                    .frame(maxWidth: .infinity, minHeight: 48)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(hue.title)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
                .listRowBackground(Theme.panel)

                Section("Show by orbit") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(sky.maxOrbit == Orbit.allCases.count ? "Every orbit" : "Out to \(Orbit(rawValue: sky.maxOrbit)?.title ?? "")")
                        Slider(
                            value: Binding(get: { Double(sky.maxOrbit) }, set: { sky.maxOrbit = Int($0) }),
                            in: 1...Double(Orbit.allCases.count), step: 1
                        ) { Text("Furthest orbit") }
                    }
                    if sky.isFiltered { Button("Clear filters") { sky.clearFilters() } }
                }
                .listRowBackground(Theme.panel)

                if store.hasSamples {
                    Section {
                        Button("Remove sample people", role: .destructive) {
                            sky.selected = nil
                            store.removeSamples()
                        }
                    }
                    .listRowBackground(Theme.panel)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.void)
            .fontWidth(.condensed)
            .navigationTitle("Your sky")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.void)
        .sensoryFeedback(.selection, trigger: sky.maxOrbit)
    }

    private func setReminders(_ on: Bool) {
        remindersBlocked = false
        guard on else { return Reminders.shared.turnOff() }
        Task { remindersBlocked = await !Reminders.shared.turnOn(store.people) }
    }
}

struct ConstellationsView: View {
    @Environment(PersonStore.self) private var store
    @State private var editing: Constellation?

    var body: some View {
        List {
            ForEach(store.constellations) { group in
                Button { editing = group } label: {
                    HStack(spacing: 14) {
                        ConstellationSketch(constellation: group).frame(width: 64, height: 64)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(group.name).type(.body, .medium).foregroundStyle(Theme.ink)
                            Text(group.members.count == 1 ? "1 person" : "\(group.members.count) people")
                                .type(.footnote).foregroundStyle(Theme.dim)
                        }
                    }
                }
                .listRowBackground(Theme.panel)
            }
            .onDelete { offsets in
                offsets.map { store.constellations[$0].id }.forEach(store.deleteConstellation)
            }
        }
        .overlay {
            if store.constellations.isEmpty {
                ContentUnavailableView("No constellations yet", systemImage: "point.3.connected.trianglepath.dotted",
                                       description: Text("Group people who belong together, like a team or old friends, and see them joined by a coloured line."))
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.void)
        .fontWidth(.condensed)
        .navigationTitle("Constellations")
        .toolbar {
            Button("New constellation", systemImage: "plus") {
                let used = Set(store.constellations.map(\.hue))
                editing = Constellation(name: "", hue: Constellation.Hue.allCases.first { !used.contains($0) } ?? .mint)
            }
        }
        .sheet(item: $editing) { ConstellationEditor(draft: $0) }
    }
}

/// The group's real shape in the sky, in miniature.
private struct ConstellationSketch: View {
    let constellation: Constellation
    @Environment(PersonStore.self) private var store

    var body: some View {
        let people = store.people.filter { constellation.members.contains($0.id) }
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            func ring(_ n: Int) -> CGFloat { size.width / 2 * (0.25 + 0.2 * CGFloat(n - 1)) }
            for n in 1...4 {
                let r = ring(n)
                context.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                               with: .color(Theme.ink.opacity(0.13)), lineWidth: 0.5)
            }
            let points = SkyLayout.chain(people.map { p in
                CGPoint(x: c.x + ring(p.orbit.rawValue) * cos(p.angle ?? 0), y: c.y + ring(p.orbit.rawValue) * sin(p.angle ?? 0))
            })
            var line = Path()
            line.addLines(points)
            context.stroke(line, with: .color(constellation.hue.color), lineWidth: 1)
            for p in points {
                context.fill(Path(ellipseIn: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4)), with: .color(Theme.ink))
            }
        }
        .accessibilityHidden(true)
    }
}

struct ConstellationEditor: View {
    @State var draft: Constellation
    @Environment(PersonStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let name = draft.name.trimmingCharacters(in: .whitespaces)
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $draft.name)
                    HStack(spacing: 0) {
                        ForEach(Constellation.Hue.allCases) { hue in
                            Button { draft.hue = hue } label: {
                                Circle().fill(hue.color).frame(width: 30, height: 30)
                                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: draft.hue == hue ? 2 : 0).padding(-4))
                                    .frame(maxWidth: .infinity, minHeight: 48)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(hue.title)
                            .accessibilityAddTraits(draft.hue == hue ? .isSelected : [])
                        }
                    }
                    NavigationLink {
                        PeoplePicker(title: "Who belongs here?", people: store.people.sorted { $0.name < $1.name }, selection: $draft.members)
                    } label: {
                        LabeledContent("People", value: "\(draft.members.count)")
                    }
                }
                .listRowBackground(Theme.panel)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.void)
            .fontWidth(.condensed)
            .navigationTitle(name.isEmpty ? "New constellation" : name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        draft.name = name
                        store.save(draft)
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
        .presentationBackground(Theme.void)
    }
}
