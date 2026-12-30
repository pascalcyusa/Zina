import SwiftUI

enum Theme {
    static let void = Color(red: 0.016, green: 0.031, blue: 0.031)
    static let panel = Color(red: 0.035, green: 0.075, blue: 0.071)
    static let raised = Color(red: 0.063, green: 0.118, blue: 0.110)
    static let mint = Color(red: 0.42, green: 0.96, blue: 0.88)
    static let line = Color(red: 0.42, green: 0.96, blue: 0.88).opacity(0.22)
    static let sun = Color(red: 1.0, green: 0.80, blue: 0.50)
    static let ember = Color(red: 1.0, green: 0.54, blue: 0.24)
    static let ink = Color(red: 0.93, green: 0.97, blue: 0.96)
    static let dim = Color(red: 0.60, green: 0.69, blue: 0.67)

    static let panelFill = LinearGradient(colors: [raised, panel], startPoint: .top, endPoint: .bottom)
}

extension Constellation.Hue {
    var color: Color {
        switch self {
        case .coral: Color(red: 0.95, green: 0.33, blue: 0.29)
        case .mint: Color(red: 0.43, green: 0.92, blue: 0.85)
        case .green: Color(red: 0.36, green: 0.80, blue: 0.42)
        case .orange: Color(red: 1.0, green: 0.55, blue: 0.24)
        case .citron: Color(red: 0.92, green: 0.92, blue: 0.50)
        case .violet: Color(red: 0.69, green: 0.45, blue: 0.95)
        }
    }

    var title: String { rawValue.capitalized }
}

extension Warmth {
    var color: Color {
        switch self {
        case .warm: Color(red: 0.36, green: 0.90, blue: 0.56)
        case .cooling: Color(red: 0.95, green: 0.86, blue: 0.40)
        case .drifting: Color(red: 1.0, green: 0.36, blue: 0.31)
        }
    }
}

// MARK: - Shared pieces

extension View {
    /// The app's typeface: the system font, condensed.
    func type(_ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> some View {
        font(.system(style, weight: weight)).fontWidth(.condensed)
    }

    func panel(radius: CGFloat = 20) -> some View {
        background(Theme.panelFill, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Theme.line))
    }
}

struct OutlineButtonStyle: ButtonStyle {
    var filled = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(.body, .medium)
            .foregroundStyle(filled ? Theme.void : Theme.ink)
            .padding(.horizontal, 18)
            .frame(minHeight: 46)
            .background(filled ? Theme.mint : Theme.raised, in: .capsule)
            .overlay(Capsule().strokeBorder(filled ? .clear : Theme.mint.opacity(0.4)))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
            .contentShape(.capsule)
    }
}

/// A single star, used wherever a person appears outside the map.
struct StarMark: View {
    var color: Color = Theme.ink
    var size: CGFloat = 34

    var body: some View {
        Canvas { context, canvas in
            SkyPainter.star(
                in: &context, at: CGPoint(x: canvas.width / 2, y: canvas.height / 2),
                radius: canvas.width * 0.11, color: color, glow: 0.9
            )
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

enum SkyPainter {
    static func star(in context: inout GraphicsContext, at p: CGPoint, radius r: CGFloat, color: Color, glow: Double) {
        let halo = r * 4.2
        context.fill(
            Path(ellipseIn: CGRect(x: p.x - halo, y: p.y - halo, width: halo * 2, height: halo * 2)),
            with: .radialGradient(
                Gradient(colors: [color.opacity(0.42 * glow), color.opacity(0.08 * glow), .clear]),
                center: p, startRadius: 0, endRadius: halo
            )
        )
        // Four soft points, like light through a lens.
        let long = r * 4, thin = r * 0.42
        var flare = Path()
        for (dx, dy) in [(0.0, 1.0), (1.0, 0.0)] {
            flare.move(to: CGPoint(x: p.x - dx * long, y: p.y - dy * long))
            flare.addQuadCurve(to: CGPoint(x: p.x + dx * long, y: p.y + dy * long),
                               control: CGPoint(x: p.x + dy * thin * 2, y: p.y + dx * thin * 2))
            flare.addQuadCurve(to: CGPoint(x: p.x - dx * long, y: p.y - dy * long),
                               control: CGPoint(x: p.x - dy * thin * 2, y: p.y - dx * thin * 2))
        }
        context.fill(flare, with: .radialGradient(
            Gradient(colors: [color.opacity(0.75 * glow), .clear]), center: p, startRadius: 0, endRadius: long
        ))
        context.fill(
            Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
            with: .color(color.opacity(0.45 + 0.55 * glow))
        )
    }
}

/// Fixed dust behind every screen. Drawn once.
struct StarfieldBackground: View {
    var body: some View {
        Canvas { context, size in
            var seed: UInt64 = 0x5A49_4E41
            func next() -> Double {
                seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return Double(seed >> 33) / Double(1 << 31)
            }
            for (x, y, tint) in [(0.18, 0.72, Theme.mint), (0.86, 0.24, Theme.ember)] {
                let c = CGPoint(x: size.width * x, y: size.height * y)
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                    Gradient(colors: [tint.opacity(0.07), .clear]), center: c, startRadius: 0, endRadius: size.height * 0.45
                ))
            }
            for _ in 0..<170 {
                let r = 0.3 + next() * 0.7
                let rect = CGRect(x: next() * size.width, y: next() * size.height, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(Theme.ink.opacity(0.08 + next() * 0.3)))
            }
        }
        .background(Theme.void)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
