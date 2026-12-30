import SwiftUI

/// Adds someone new, or edits someone already in the sky.
struct PersonEditor: View {
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Person
    @State private var groups: Set<UUID> = []
    @State private var confirmsDelete = false
    @FocusState private var nameFocused: Bool

    init(person: Person) { _draft = State(initialValue: person) }

    private var isNew: Bool { store.person(draft.id) == nil }
    private var name: String { draft.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $draft.name).focused($nameFocused).textContentType(.name)
                    TextField("Phone", text: $draft.phone).keyboardType(.phonePad)
                    TextField("Email", text: $draft.email)
                        .keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    birthday
                }
                .listRowBackground(Theme.panel)

                Section {
                    Picker("Orbit", selection: $draft.orbit) {
                        ForEach(Orbit.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Picker("Stay in touch", selection: $draft.cadenceDays) {
                        Text("\(draft.orbit.rhythm) (orbit default)").tag(Int?.none)
                        ForEach(Rhythm.choices, id: \.self) { Text(Rhythm.label(days: $0)).tag(Int?.some($0)) }
                    }
                } header: { Text("How close") }
                .listRowBackground(Theme.panel)

                Section("Remember") {
                    Picker("Where you met", selection: $draft.meetingPlace) {
                        ForEach(MeetingPlace.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    TextField("Notes", text: $draft.notes, axis: .vertical).lineLimit(2...8)
                }
                .listRowBackground(Theme.panel)

                if !store.constellations.isEmpty {
                    Section("Constellations") {
                        ForEach(store.constellations) { group in
                            check(group.name, color: group.hue.color, on: groups.contains(group.id)) {
                                groups.formSymmetricDifference([group.id])
                            }
                        }
                    }
                    .listRowBackground(Theme.panel)
                }

                let others = store.people.filter { $0.id != draft.id }.sorted { $0.name < $1.name }
                if !others.isEmpty {
                    Section {
                        NavigationLink {
                            PeoplePicker(title: "Who do they know?", people: others, selection: $draft.connections)
                        } label: {
                            LabeledContent("Knows", value: draft.connections.isEmpty ? "Nobody yet" : "\(draft.connections.count)")
                        }
                    }
                    .listRowBackground(Theme.panel)
                }

                if !isNew {
                    Section {
                        Button("Remove from sky", role: .destructive) { confirmsDelete = true }
                    }
                    .listRowBackground(Theme.panel)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.void)
            .fontWidth(.condensed)
            .navigationTitle(isNew ? "New person" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(name.isEmpty) }
            }
            .confirmationDialog("Remove \(name)?", isPresented: $confirmsDelete, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    if sky.selected == draft.id { sky.selected = nil }
                    store.delete(draft.id)
                    dismiss()
                }
            } message: {
                Text("Their notes and timeline are deleted too. This can't be undone.")
            }
        }
        .presentationBackground(Theme.void)
        .onAppear {
            groups = Set(store.constellations(of: draft.id).map(\.id))
            nameFocused = draft.name.isEmpty
        }
    }

    @ViewBuilder private var birthday: some View {
        Toggle("Birthday", isOn: Binding(
            get: { draft.birthday != nil },
            set: { draft.birthday = $0 ? Birthday(month: 1, day: 1) : nil }
        ))
        if let current = draft.birthday {
            HStack {
                Picker("Month", selection: Binding(
                    get: { current.month },
                    set: { draft.birthday = Birthday(month: $0, day: min(current.day, Self.days(in: $0))) }
                )) {
                    ForEach(1...12, id: \.self) { Text(Calendar.current.monthSymbols[$0 - 1]).tag($0) }
                }
                Picker("Day", selection: Binding(
                    get: { current.day }, set: { draft.birthday = Birthday(month: current.month, day: $0) }
                )) {
                    ForEach(1...Self.days(in: current.month), id: \.self) { Text("\($0)").tag($0) }
                }
            }
            .labelsHidden()
        }
    }

    private static func days(in month: Int) -> Int {
        switch month {
        case 2: 29
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    private func check(_ title: String, color: Color, on: Bool, toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            HStack {
                Circle().fill(color).frame(width: 10, height: 10)
                Text(title).foregroundStyle(Theme.ink)
                Spacer()
                if on { Image(systemName: "checkmark").foregroundStyle(Theme.mint) }
            }
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func save() {
        draft.name = name
        // Only what this form edits, so moments logged meanwhile are kept.
        var person = store.person(draft.id) ?? draft
        person.name = draft.name
        person.phone = draft.phone
        person.email = draft.email.trimmingCharacters(in: .whitespaces)
        person.birthday = draft.birthday
        person.orbit = draft.orbit
        person.cadenceDays = draft.cadenceDays
        person.meetingPlace = draft.meetingPlace
        person.notes = draft.notes
        person.connections = draft.connections
        store.add(person)
        store.setConstellations(groups, for: person.id)
        dismiss()
    }
}

struct PeoplePicker: View {
    let title: String
    let people: [Person]
    @Binding var selection: Set<UUID>
    @State private var search = ""

    var body: some View {
        List(people.filter { search.isEmpty || $0.name.localizedStandardContains(search) }) { person in
            let on = selection.contains(person.id)
            Button { selection.formSymmetricDifference([person.id]) } label: {
                HStack {
                    Text(person.name).foregroundStyle(Theme.ink)
                    Spacer()
                    if on { Image(systemName: "checkmark").foregroundStyle(Theme.mint) }
                }
            }
            .accessibilityAddTraits(on ? .isSelected : [])
            .listRowBackground(Theme.panel)
        }
        .searchable(text: $search)
        .scrollContentBackground(.hidden)
        .background(Theme.void)
        .fontWidth(.condensed)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
