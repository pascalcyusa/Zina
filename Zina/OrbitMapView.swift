import SwiftUI

struct OrbitMapView: View {
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var layout = SkyLayout(size: CGSize(width: 390, height: 560))
    @State private var panStart: SkyLayout?
    @State private var pinchStart: SkyLayout?
    @State private var draft: (orbit: Orbit, angle: Double)?

    var body: some View {
        // The canvas draws outside `body`, so read what it depends on here to redraw when Reduce Motion stops the timeline.
        let _ = (store.revision, sky.search, sky.hues, sky.maxOrbit, sky.proximity, sky.moving, draft?.angle)
        GeometryReader { geometry in
            ZStack {
                TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion)) { timeline in
                    Canvas { context, _ in
                        draw(&context, now: reduceMotion ? .now : timeline.date)
                    }
                }
                // Names are drawn between stars, so they can only grow so far. Zooming in makes room.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .contentShape(Rectangle())
                .gesture(tap)
                .simultaneousGesture(drag)
                .simultaneousGesture(pinch)
                .accessibilityLabel("Solar system")
                .accessibilityIdentifier("map")
                .accessibilityChildren {
                    ForEach(visiblePeople) { person in
                        Button("\(person.name), \(person.orbit.title) orbit, \(person.warmth().title)") {
                            sky.selected = person.id
                        }
                    }
                }

                if let person = store.person(sky.selected), sky.moving == nil {
                    StarCard(person: person)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("card")
                        .position(cardPosition(for: person))
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                        .id(person.id)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if layout.scale != 1 || layout.offset != .zero {
                    Button("Recenter", systemImage: "scope") {
                        layout = SkyLayout(size: layout.size)
                    }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(Theme.mint)
                    .frame(width: 46, height: 46)
                    .panel(radius: 23)
                    .padding(14)
                }
            }
            .overlay(alignment: .top) { banner.padding(.top, 10) }
            .onChange(of: geometry.size, initial: true) { _, size in
                layout.size = size
            }
        }
        .animation(.snappy(duration: 0.25), value: sky.selected)
        .animation(.snappy(duration: 0.25), value: sky.moving)
        .onChange(of: sky.moving) { _, _ in draft = nil }
        .sensoryFeedback(.selection, trigger: sky.selected)
        .sensoryFeedback(.impact(weight: .light), trigger: draft?.orbit)
    }

    private var visiblePeople: [Person] {
        store.people.filter { sky.shows($0, in: store.constellations) }
    }

    // MARK: Banner

    @ViewBuilder private var banner: some View {
        if let person = store.person(sky.moving) {
            HStack(spacing: 14) {
                Text(draft.map { "\(person.firstName) to \($0.orbit.title), \($0.orbit.rhythm.lowercased())" }
                     ?? "Drag or tap to place \(person.firstName)")
                    .type(.subheadline, .medium)
                    .foregroundStyle(Theme.ink)
                Button("Cancel") { sky.moving = nil }
                    .foregroundStyle(Theme.dim)
                if let draft {
                    Button("Place") {
                        store.move(person.id, to: draft.orbit, angle: draft.angle)
                        sky.moving = nil
                    }
                    .foregroundStyle(Theme.mint)
                }
            }
            .type(.subheadline, .semibold)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .panel(radius: 22)
        } else if sky.proximity {
            HStack(spacing: 14) {
                ForEach(Warmth.allCases, id: \.self) { warmth in
                    HStack(spacing: 6) {
                        Circle().fill(warmth.color).frame(width: 7, height: 7)
                        Text(warmth.title)
                    }
                }
            }
            .type(.footnote, .medium)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 34)
            .panel(radius: 17)
        } else if sky.isFiltered {
            Button {
                sky.clearFilters()
            } label: {
                Label("\(visiblePeople.count) of \(store.people.count) shown. Clear", systemImage: "xmark")
                    .type(.footnote, .medium)
                    .foregroundStyle(Theme.mint)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .panel(radius: 22)
            }
        }
    }

    // MARK: Gestures

    private var tap: some Gesture {
        SpatialTapGesture().onEnded { value in
            if sky.moving != nil {
                draft = layout.place(at: value.location)
                return
            }
            let now = Date.now
            let nearest = visiblePeople
                .map { (id: $0.id, distance: distance(layout.point(for: $0, now: now), value.location)) }
                .min { $0.distance < $1.distance }
            if let nearest, nearest.distance < 30, nearest.id != sky.selected {
                sky.selected = nearest.id
            } else {
                sky.selected = nil
            }
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                if sky.moving != nil {
                    draft = layout.place(at: value.location)
                    return
                }
                guard pinchStart == nil else {
                    panStart = nil
                    return
                }
                // Picking up mid-drag (after a pinch) must not jump by the distance already travelled.
                let start = panStart ?? layout.panned(by: CGSize(width: -value.translation.width, height: -value.translation.height))
                panStart = start
                layout = start.panned(by: value.translation)
            }
            .onEnded { _ in panStart = nil }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                guard sky.moving == nil else { return }
                let start = pinchStart ?? layout
                pinchStart = start
                layout = start.zoomed(to: start.scale * value.magnification, around: value.startLocation)
            }
            .onEnded { _ in pinchStart = nil }
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    private func cardPosition(for person: Person) -> CGPoint {
        let now = Date.now
        return layout.cardCenter(
            size: StarCard.size, star: layout.point(for: person, now: now),
            others: visiblePeople.filter { $0.id != person.id }.map { layout.point(for: $0, now: now) }
        )
    }

    // MARK: Drawing

    private func draw(_ context: inout GraphicsContext, now: Date) {
        let people = visiblePeople
        var points: [UUID: CGPoint] = [:]
        for person in people { points[person.id] = point(for: person, now: now) }

        drawOrbits(&context)
        drawSun(&context, now: now)

        let focus = sky.moving ?? sky.selected
        let focused = store.person(focus)
        if !sky.proximity {
            drawConstellations(&context, points: points, focus: focus)
        }
        if let focused, let from = points[focused.id] {
            for id in focused.connections {
                guard let to = points[id] else { continue }
                var path = Path()
                path.move(to: from)
                path.addLine(to: to)
                context.stroke(path, with: .color(Theme.ink.opacity(0.45)), style: StrokeStyle(lineWidth: 0.8, dash: [2, 5]))
            }
        }

        let related = related(to: focused)
        // Closest people claim label space first.
        var labels: [CGRect] = []
        for person in people.sorted(by: { rank($0, focus) < rank($1, focus) }) {
            guard let p = points[person.id] else { continue }
            let isDimmed = !sky.matchesSearch(person) || (related.map { !$0.contains(person.id) } ?? false)
            drawStar(&context, person: person, at: p, now: now, dimmed: isDimmed, focused: person.id == focus)
            drawLabel(&context, person: person, at: p, now: now, dimmed: isDimmed, focused: person.id == focus, taken: &labels)
        }
    }

    private func rank(_ person: Person, _ focus: UUID?) -> Int {
        person.id == focus ? 0 : person.orbit.rawValue
    }

    private func related(to person: Person?) -> Set<UUID>? {
        guard let person else { return nil }
        return store.constellations(of: person.id)
            .reduce(person.connections.union([person.id])) { $0.union($1.members) }
    }

    private func point(for person: Person, now: Date) -> CGPoint {
        if person.id == sky.moving, let draft {
            return layout.point(orbit: Double(draft.orbit.rawValue), angle: draft.angle)
        }
        var slip = person.slip(now: now)
        if let flare = sky.flare, let from = flare.slips[person.id], !reduceMotion {
            let t = min(1, max(0, now.timeIntervalSince(flare.start) / SkyState.Flare.duration))
            slip += (from - slip) * pow(1 - t, 3)
        }
        return layout.point(orbit: Double(person.orbit.rawValue) + slip, angle: person.angle ?? 0)
    }

    private func drawOrbits(_ context: inout GraphicsContext) {
        // Orbit names sit in the emptiest direction, clear of the stars.
        let labelAngle = SkyLayout.freeAngle(among: visiblePeople.compactMap(\.angle), orbit: .inner)
        for orbit in Orbit.allCases {
            let r = layout.radius(orbit: Double(orbit.rawValue))
            let c = layout.center
            let ring = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            if sky.moving != nil {
                let target = draft?.orbit == orbit
                context.stroke(ring, with: .color(Theme.mint.opacity(target ? 1 : 0.5)),
                               style: StrokeStyle(lineWidth: target ? 1.6 : 1, dash: [6, 6]))
                let label = Text(orbit.title).font(.caption.weight(.medium)).fontWidth(.condensed)
                    .foregroundStyle(Theme.mint.opacity(target ? 1 : 0.7))
                let resolved = context.resolve(label)
                let size = resolved.measure(in: CGSize(width: 160, height: 40))
                let at = layout.point(orbit: Double(orbit.rawValue), angle: labelAngle)
                let gap = CGRect(x: at.x - size.width / 2 - 3, y: at.y - size.height / 2, width: size.width + 6, height: size.height)
                context.fill(Path(roundedRect: gap, cornerRadius: 4), with: .color(Theme.void.opacity(0.85)))
                context.draw(resolved, at: at)
            } else {
                let beyond = orbit.rawValue > sky.maxOrbit
                context.stroke(ring, with: .color(Theme.ink.opacity(beyond ? 0.05 : 0.2)), lineWidth: 0.8)
            }
        }
    }

    private func drawSun(_ context: inout GraphicsContext, now: Date) {
        let c = layout.center
        let breath = reduceMotion ? 1 : 1 + 0.05 * sin(now.timeIntervalSinceReferenceDate * 0.9)
        let halo = 46 * breath
        context.fill(
            Path(ellipseIn: CGRect(x: c.x - halo, y: c.y - halo, width: halo * 2, height: halo * 2)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: Theme.sun.opacity(0.55), location: 0),
                    .init(color: Theme.ember.opacity(0.16), location: 0.45),
                    .init(color: .clear, location: 1),
                ]), center: c, startRadius: 0, endRadius: halo
            )
        )
        context.fill(
            Path(ellipseIn: CGRect(x: c.x - 12, y: c.y - 12, width: 24, height: 24)),
            with: .radialGradient(Gradient(colors: [.white, Theme.sun]), center: c, startRadius: 2, endRadius: 13)
        )
    }

    private func drawConstellations(_ context: inout GraphicsContext, points: [UUID: CGPoint], focus: UUID?) {
        for constellation in store.constellations {
            guard sky.hues.isEmpty || sky.hues.contains(constellation.hue) else { continue }
            let path = SkyLayout.chain(store.people.filter { constellation.members.contains($0.id) }.compactMap { points[$0.id] })
            guard path.count > 1 else { continue }
            var line = Path()
            line.addLines(path)
            let lit = focus.map { constellation.members.contains($0) }
            let color = constellation.hue.color
            if lit != false {
                context.stroke(line, with: .color(color.opacity(lit == true ? 0.22 : 0.10)),
                               style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            context.stroke(line, with: .color(color.opacity(lit == true ? 1 : lit == false ? 0.12 : 0.6)),
                           style: StrokeStyle(lineWidth: lit == true ? 1.5 : 1, lineJoin: .round))
        }
    }

    private func drawStar(_ context: inout GraphicsContext, person: Person, at p: CGPoint, now: Date, dimmed: Bool, focused: Bool) {
        let warmth = person.warmth(now: now)
        // Light fades as a friendship goes quiet.
        let life = 1 - min(1, person.drift(now: now) / 2) * 0.55
        let phase = Double(person.id.uuid.0) / 40
        let twinkle = reduceMotion ? 1 : 0.92 + 0.08 * sin(now.timeIntervalSinceReferenceDate * 1.4 + phase)
        let color = sky.proximity ? warmth.color : Theme.ink
        SkyPainter.star(in: &context, at: p, radius: focused ? 5.5 : 4.2, color: color,
                        glow: (dimmed ? 0.18 : life) * twinkle)

        if sky.proximity, warmth == .drifting, !dimmed {
            // A ring as well as red, so the state doesn't rely on colour.
            context.stroke(Path(ellipseIn: CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18)),
                           with: .color(warmth.color.opacity(0.8)), lineWidth: 1)
        }
        if focused {
            context.stroke(hexagon(at: p, radius: 14), with: .color(Theme.mint), lineWidth: 1.4)
        }
        if let flare = sky.flare, flare.ids.contains(person.id), !reduceMotion {
            let t = now.timeIntervalSince(flare.start) / SkyState.Flare.duration
            if t >= 0, t < 1 {
                let r = 6 + 34 * t
                context.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                               with: .color(Theme.mint.opacity(1 - t)), lineWidth: 1.5)
            }
        }
    }

    private func hexagon(at p: CGPoint, radius: CGFloat) -> Path {
        var path = Path()
        path.addLines((0..<6).map { i in
            let a = Double(i) * .pi / 3 - .pi / 2
            return CGPoint(x: p.x + radius * cos(a), y: p.y + radius * sin(a))
        })
        path.closeSubpath()
        return path
    }

    private func drawLabel(_ context: inout GraphicsContext, person: Person, at p: CGPoint, now: Date,
                           dimmed: Bool, focused: Bool, taken: inout [CGRect]) {
        let name = layout.scale > 1.6 || focused ? person.name : person.firstName
        let text = sky.proximity ? "\(name)  \(person.sinceLabel(now: now))" : name
        let resolved = context.resolve(
            Text(text).font(.caption2.weight(focused ? .semibold : .medium)).fontWidth(.condensed)
                .foregroundStyle(Theme.ink.opacity(dimmed ? 0.25 : 0.88))
        )
        let size = resolved.measure(in: CGSize(width: 160, height: 40))
        // Below the star, or above it when that spot is taken. If neither fits, zooming in reveals it.
        for y in [p.y + 12, p.y - 12 - size.height] {
            let rect = CGRect(x: p.x - size.width / 2, y: y, width: size.width, height: size.height)
            if focused || !taken.contains(where: { $0.intersects(rect) }) {
                taken.append(rect)
                context.draw(resolved, in: rect)
                return
            }
        }
    }
}

// MARK: - Card

struct StarCard: View {
    static let size = CGSize(width: 252, height: 164)

    let person: Person
    @Environment(PersonStore.self) private var store
    @Environment(SkyState.self) private var sky
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(person.name).type(.headline, .semibold).lineLimit(1)
                    Text("\(person.orbit.title) orbit").type(.subheadline).foregroundStyle(Theme.dim)
                }
                Spacer()
                HStack(spacing: 5) {
                    ForEach(store.constellations(of: person.id).prefix(4)) { group in
                        Circle().fill(group.hue.color).frame(width: 9, height: 9)
                            .accessibilityLabel(group.name)
                    }
                }
                .padding(.top, 6)
            }
            .padding(14)

            Rectangle().fill(Theme.line).frame(height: 1)

            HStack(spacing: 7) {
                Circle().fill(person.warmth().color).frame(width: 7, height: 7)
                Text(person.hasBeenContacted ? "\(person.warmth().title), last contact \(person.agoLabel())"
                     : "Added \(person.agoLabel()), nothing logged yet")
                    .type(.footnote).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 14)
            .padding(.top, 11)

            HStack(spacing: 0) {
                action("Log", "checkmark.circle") {
                    sky.log(.caughtUp, for: [person.id], in: store)
                    sky.selected = nil
                }
                action("Message", "bubble.left") {
                    if let url = person.messageURL { openURL(url) }
                }
                .disabled(person.messageURL == nil)
                .opacity(person.messageURL == nil ? 0.35 : 1)
                action("Move", "arrow.up.and.down.and.arrow.left.and.right") {
                    sky.moving = person.id
                }
                action("Profile", "info.circle") { sky.detail = person }
            }
            .padding(.vertical, 6)
        }
        .foregroundStyle(Theme.ink)
        .frame(width: Self.size.width)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 18))
        .background(Theme.panel.opacity(0.8), in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.mint.opacity(0.45)))
        .shadow(color: .black.opacity(0.5), radius: 18, y: 8)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func action(_ title: String, _ symbol: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 18, weight: .light)).frame(height: 22)
                Text(title).type(.caption)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
