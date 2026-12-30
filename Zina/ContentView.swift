//
//  ContentView.swift
//  Zina
//
//  Created by Pascal Cyusa on 12/24/24.
//

import SwiftUI

struct ContentView: View {
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky

    var body: some View {
        @Bindable var sky = sky
        @Bindable var store = store
        ZStack {
            StarfieldBackground()
            Group {
                if store.people.isEmpty {
                    EmptySky()
                } else {
                    switch sky.tab {
                    case .people: ContactListView()
                    case .sky: OrbitMapView().ignoresSafeArea(.keyboard)
                    case .discover: DiscoveryView()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) { SkyHeader() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {
                if let toast = sky.toast { ToastView(toast: toast) }
                if !store.people.isEmpty, sky.moving == nil { QuickLogBar() }
                SkyDock()
            }
            .padding(.bottom, 6)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .background {
                // Lists fade out before they reach the dock.
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: Theme.void.opacity(0.94), location: 0.4), .init(color: Theme.void, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .padding(.top, -28)
                    .opacity(sky.tab == .sky || store.people.isEmpty ? 0 : 1)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .animation(.snappy(duration: 0.25), value: sky.toast?.id)
        .foregroundStyle(Theme.ink)
        .background(ContactPicker(isPresented: $sky.showsPicker) { picked in
            let count = store.importContacts(picked)
            sky.toast = .init(text: count == 0 ? "Everyone you picked is already here" : "Added \(count) to your sky")
        })
        .sheet(item: $sky.detail) { PersonDetailView(id: $0.id) }
        .sheet(item: $sky.editing) { PersonEditor(person: $0) }
        .sheet(isPresented: $sky.showsMenu) { SkyMenu() }
        .alert("Saved data", isPresented: .init(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } })) {
            Button("OK") {}
        } message: {
            Text(store.problem ?? "")
        }
    }
}

// MARK: - Header

struct SkyHeader: View {
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky

    var body: some View {
        @Bindable var sky = sky
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: -2) {
                Text(store.people.count, format: .number).type(.headline, .semibold)
                Text(store.people.count == 1 ? "person" : "people").type(.caption)
            }
            .foregroundStyle(Theme.mint)
            .frame(width: 68, alignment: .leading)
            .accessibilityElement(children: .combine)

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.dim)
                TextField("Search", text: $sky.search, prompt: Text("Find someone").foregroundStyle(Theme.dim))
                    .accessibilityLabel("Search")
                    .type(.body)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit {
                        if sky.tab == .sky, !sky.search.isEmpty {
                            sky.selected = store.people.first(where: sky.matchesSearch)?.id
                        }
                    }
                if !sky.search.isEmpty {
                    Button("Clear search", systemImage: "xmark.circle.fill") { sky.search = "" }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(Theme.dim)
                }
            }
            .frame(maxWidth: 360, minHeight: 48)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)

            Button { sky.showsMenu = true } label: {
                Image(systemName: sky.isFiltered ? "hexagon.fill" : "hexagon")
                    .font(.system(size: 25, weight: .light))
                    .overlay { Circle().strokeBorder(lineWidth: 1.4).frame(width: 9, height: 9) }
                    .foregroundStyle(Theme.mint)
                    .frame(width: 48, height: 48)
            }
            .frame(width: 68, alignment: .trailing)
            .accessibilityLabel("Sky menu")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background {
            HeaderShape(sideWidth: 84, drop: 58)
                .fill(LinearGradient(colors: [Theme.panel, Theme.raised], startPoint: .top, endPoint: .bottom))
                .overlay(HeaderShape(sideWidth: 84, drop: 58).stroke(Theme.line, lineWidth: 1))
                .ignoresSafeArea(edges: .top)
        }
        .background {
            // Lists fade out before they reach the count and the menu button.
            LinearGradient(stops: [.init(color: Theme.void, location: 0), .init(color: Theme.void.opacity(0.94), location: 0.75), .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .padding(.bottom, -20)
                .opacity(sky.tab == .sky || store.people.isEmpty ? 0 : 1)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// A panel that hangs down in the middle, leaving the corners open to the sky.
struct HeaderShape: Shape {
    let sideWidth: CGFloat
    let drop: CGFloat

    func path(in r: CGRect) -> Path {
        let shoulder = r.maxY - drop, curve: CGFloat = 34
        var p = Path()
        p.move(to: CGPoint(x: r.minX - 2, y: r.minY - 2))
        p.addLine(to: CGPoint(x: r.maxX + 2, y: r.minY - 2))
        p.addLine(to: CGPoint(x: r.maxX + 2, y: shoulder))
        p.addLine(to: CGPoint(x: r.maxX - sideWidth + curve, y: shoulder))
        p.addCurve(to: CGPoint(x: r.maxX - sideWidth - curve, y: r.maxY),
                   control1: CGPoint(x: r.maxX - sideWidth, y: shoulder), control2: CGPoint(x: r.maxX - sideWidth, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + sideWidth + curve, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.minX + sideWidth - curve, y: shoulder),
                   control1: CGPoint(x: r.minX + sideWidth, y: r.maxY), control2: CGPoint(x: r.minX + sideWidth, y: shoulder))
        p.addLine(to: CGPoint(x: r.minX - 2, y: shoulder))
        p.closeSubpath()
        return p
    }
}

// MARK: - Dock

struct SkyDock: View {
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky

    /// The bar's shoulders and the side buttons share one height, corner and label line. Only the sun rises above it.
    static let base: CGFloat = 60, rise: CGFloat = 14, radius: CGFloat = 20

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Menu {
                Button("New person", systemImage: "person.badge.plus") { sky.editing = Person(name: "") }
                Button("Choose from Contacts", systemImage: "person.crop.rectangle.stack") { sky.showsPicker = true }
            } label: {
                sideButton("plus", "Add", active: false)
            }

            HStack(spacing: 0) {
                tab(.people, "People") { symbol("list.bullet") }
                tab(.sky, "Sky") { SunGlyph(active: sky.tab == .sky) }
                tab(.discover, "Discover") { symbol("sparkle.magnifyingglass") }
            }
            .frame(height: Self.base + Self.rise)
            .background {
                DockShape().fill(Theme.panelFill).overlay(DockShape().stroke(Theme.line, lineWidth: 1))
            }

            Button {
                sky.proximity.toggle()
                sky.selected = nil
                if sky.proximity { sky.tab = .sky }
            } label: {
                sideButton("gauge.with.needle", "Proximity", active: sky.proximity)
            }
            .accessibilityAddTraits(sky.proximity ? .isSelected : [])
            .disabled(store.people.isEmpty)
        }
        .padding(.horizontal, 16)
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.selection, trigger: sky.tab)
        .sensoryFeedback(.selection, trigger: sky.proximity)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 20, weight: .light)).frame(height: 22)
    }

    /// An icon over its name, standing on the line every dock label shares.
    private func item(_ title: String, @ViewBuilder icon: () -> some View) -> some View {
        VStack(spacing: 4) {
            icon()
            Text(title).type(.caption2).lineLimit(1).minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 10)
    }

    private func sideButton(_ name: String, _ title: String, active: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        return item(title) { symbol(name) }
            .foregroundStyle(active ? Theme.void : Theme.ink)
            .frame(width: Self.base, height: Self.base, alignment: .bottom)
            .background(active ? AnyShapeStyle(Theme.mint) : AnyShapeStyle(Theme.panelFill), in: shape)
            .overlay(shape.stroke(Theme.line, lineWidth: 1))
            .contentShape(shape)
    }

    private func tab(_ tab: SkyState.Tab, _ title: String, @ViewBuilder icon: () -> some View) -> some View {
        Button {
            sky.selected = nil
            sky.moving = nil
            sky.tab = tab
        } label: {
            item(title, icon: icon)
                .foregroundStyle(sky.tab == tab ? (tab == .sky ? Theme.sun : Theme.mint) : Theme.dim)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .contentShape(.rect)
        }
        .accessibilityAddTraits(sky.tab == tab ? .isSelected : [])
    }
}

private struct SunGlyph: View {
    let active: Bool

    var body: some View {
        ZStack {
            Circle().fill(Theme.sun).frame(width: 15, height: 15)
            Circle().strokeBorder(lineWidth: 1).frame(width: 26, height: 26)
            Circle().strokeBorder(lineWidth: 1).frame(width: 38, height: 38)
            Circle().frame(width: 5, height: 5).offset(x: 12.5)
            Circle().frame(width: 5, height: 5).offset(x: -13.1, y: -13.1)
        }
        .frame(width: 38, height: 38)
        .foregroundStyle(active ? Theme.sun : Theme.dim)
        .shadow(color: active ? Theme.ember.opacity(0.8) : .clear, radius: 10)
    }
}

/// A rounded bar with a dome in the middle that follows the sun.
struct DockShape: Shape {
    func path(in r: CGRect) -> Path {
        let side = r.minY + SkyDock.rise, half: CGFloat = 52
        let bar = Path(roundedRect: CGRect(x: r.minX, y: side, width: r.width, height: r.maxY - side),
                       cornerRadius: SkyDock.radius, style: .continuous)
        var dome = Path()
        dome.move(to: CGPoint(x: r.midX - half, y: side))
        dome.addCurve(to: CGPoint(x: r.midX, y: r.minY),
                      control1: CGPoint(x: r.midX - 30, y: side), control2: CGPoint(x: r.midX - 28, y: r.minY))
        dome.addCurve(to: CGPoint(x: r.midX + half, y: side),
                      control1: CGPoint(x: r.midX + 28, y: r.minY), control2: CGPoint(x: r.midX + 30, y: side))
        // Reaches into the bar so the two join without a seam.
        dome.addLine(to: CGPoint(x: r.midX + half, y: side + 10))
        dome.addLine(to: CGPoint(x: r.midX - half, y: side + 10))
        dome.closeSubpath()
        return bar.union(dome)
    }
}

// MARK: - Quick log

/// Type "Coffee with Maya" and it lands on Maya's timeline.
struct QuickLogBar: View {
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky
    @State private var text = ""
    @State private var kind: Interaction.Kind?
    @State private var overrides: [UUID: Bool] = [:]
    @FocusState private var focused: Bool

    var body: some View {
        let match = QuickLog.match(text, in: store.people)
        let chosen = (match.certain + match.possible).filter { overrides[$0] ?? match.certain.contains($0) }
        let shownKind = kind ?? QuickLog.kind(of: text)

        VStack(alignment: .leading, spacing: 8) {
            if !text.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(match.certain + match.possible, id: \.self) { id in
                            if let person = store.person(id) {
                                chip(person, on: chosen.contains(id)) { overrides[id] = !chosen.contains(id) }
                            }
                        }
                        if match == .init() {
                            Text("Type someone's name to log it with them")
                                .type(.footnote).foregroundStyle(Theme.dim).padding(.vertical, 8)
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .scrollIndicators(.hidden)
            }

            HStack(spacing: 11) {
                Menu {
                    Picker("Kind", selection: Binding(get: { shownKind }, set: { kind = $0 })) {
                        ForEach(Interaction.Kind.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                } label: {
                    Image(systemName: shownKind.symbol)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.void)
                        .frame(width: 32, height: 32)
                        .background(Theme.mint, in: .circle)
                }
                .accessibilityLabel("Kind: \(shownKind.title)")

                TextField("Quick log", text: $text, prompt: Text("Coffee with…").foregroundStyle(Theme.dim))
                    .accessibilityLabel("Quick log")
                    .type(.body)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit { submit(chosen, shownKind) }

                Button("Log", systemImage: "arrow.up.circle.fill") { submit(chosen, shownKind) }
                    .labelStyle(.iconOnly)
                    .font(.system(size: 26))
                    .foregroundStyle(chosen.isEmpty ? Theme.dim.opacity(0.4) : Theme.mint)
                    .disabled(chosen.isEmpty)
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 50)
            .panel(radius: 25)
        }
        .padding(.horizontal, 16)
    }

    private func chip(_ person: Person, on: Bool, toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            Label(person.name, systemImage: on ? "checkmark" : "plus")
                .type(.footnote, .medium)
                .foregroundStyle(on ? Theme.void : Theme.ink)
                .padding(.horizontal, 12)
                .frame(minHeight: 34)
                .background(on ? Theme.mint : Theme.raised, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func submit(_ ids: [UUID], _ kind: Interaction.Kind) {
        guard !ids.isEmpty else { return }
        sky.log(kind, text: text.trimmingCharacters(in: .whitespacesAndNewlines), for: ids, in: store)
        text = ""
        self.kind = nil
        overrides = [:]
        focused = false
    }
}

struct ToastView: View {
    let toast: SkyState.Toast
    @Environment(SkyState.self) private var sky

    var body: some View {
        HStack(spacing: 14) {
            Text(toast.text).type(.subheadline, .medium)
            if let undo = toast.undo {
                Button("Undo") {
                    undo()
                    sky.toast = nil
                }
                .type(.subheadline, .semibold)
                .foregroundStyle(Theme.mint)
                .frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 44)
        .panel(radius: 22)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .sensoryFeedback(.success, trigger: toast.id, condition: { _, _ in true })
        .task(id: toast.id) {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled, sky.toast?.id == toast.id { sky.toast = nil }
        }
    }
}

// MARK: - Empty

struct EmptySky: View {
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                ZStack {
                    ForEach(1..<4) { ring in
                        Circle().strokeBorder(Theme.ink.opacity(0.22 - Double(ring) * 0.05), lineWidth: 1)
                            .frame(width: CGFloat(ring) * 74, height: CGFloat(ring) * 74)
                    }
                    StarMark(color: Theme.sun, size: 110)
                }
                .padding(.vertical, 8)
                Text("Your sky is empty").type(.title, .semibold)
                Text("You're the sun. The people you care about orbit you, and drift outward when it has been too long.")
                    .type(.body).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
                VStack(spacing: 12) {
                    Button("Choose from Contacts") { sky.showsPicker = true }
                        .buttonStyle(OutlineButtonStyle(filled: true))
                    Button("Add someone by hand") { sky.editing = Person(name: "") }
                        .buttonStyle(OutlineButtonStyle())
                    Button("Look around with sample people") { store.addSamples() }
                        .type(.subheadline, .medium).foregroundStyle(Theme.mint).frame(minHeight: 44)
                }
            }
            .padding(28)
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

#Preview {
    ContentView()
        .environment(PersonStore(directory: .temporaryDirectory))
        .environment(SkyState())
        .preferredColorScheme(.dark)
}
