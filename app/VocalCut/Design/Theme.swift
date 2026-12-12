import SwiftUI

// MARK: - Palette (docs/mockups/main.html :root)

enum Theme {
    static let ink = Color(hex: 0x201D18)
    static let ink2 = Color(hex: 0x6F685E)
    static let ink3 = Color(hex: 0xA39B90)
    static let paper = Color(hex: 0xEFECE5)
    static let window = Color(hex: 0xFBFAF7)
    static let card = Color.white
    static let line = Color(hex: 0xE7E2D9)
    static let lineStrong = Color(hex: 0xD8D1C6)
    static let accent = Color(hex: 0xD64A20)
    static let accentInk = Color(hex: 0xA83614)
    static let accentSoft = Color(hex: 0xFBEAE3)
    static let accentLine = Color(hex: 0xF3D3C7)
    static let green = Color(hex: 0x2E7D4F)
    static let greenSoft = Color(hex: 0xEDF6F0)
    static let greenLine = Color(hex: 0xCFE7D8)
    static let track = Color(hex: 0xEEE9E1)
    static let softFill = Color(hex: 0xF5F2EC)

    static let windowRadius: CGFloat = 18
    static let cardRadius: CGFloat = 14
    static let rowHeight: CGFloat = 62
    static let titlebarHeight: CGFloat = 52
    static let bodyPadding: CGFloat = 24
    static let bodySidePadding: CGFloat = 28

    // Typography
    static let title = Font.system(size: 30, weight: .semibold, design: .default)
    static let titleSerif = Font.system(size: 30, weight: .semibold, design: .serif).italic()
    static let eyebrow = Font.system(size: 10.5, weight: .bold, design: .default)
    static let sub = Font.system(size: 12.5, weight: .regular, design: .default)
    static let sectionTitle = Font.system(size: 14, weight: .bold, design: .default)
    static let meta = Font.system(size: 11.5, weight: .regular, design: .default)
    static let label = Font.system(size: 11.5, weight: .semibold, design: .default)
    static let body = Font.system(size: 12.5, weight: .regular, design: .default)
    static let rowName = Font.system(size: 12.5, weight: .semibold, design: .default)
    static let mono = Font.system(size: 10.5, weight: .regular, design: .monospaced)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

// MARK: - Surfaces

struct CardSurface: ViewModifier {
    var radius: CGFloat = Theme.cardRadius
    func body(content: Content) -> some View {
        content
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.line, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.025), radius: 1, y: 1)
    }
}

extension View {
    func cardSurface(radius: CGFloat = Theme.cardRadius) -> some View {
        modifier(CardSurface(radius: radius))
    }

    func hairlineTop() -> some View {
        overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }

    func hairlineBottom() -> some View {
        overlay(alignment: .bottom) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }
}

// MARK: - Buttons

struct GhostButtonStyle: ButtonStyle {
    var tiny = false
    var onAccent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: tiny ? 11 : 12, weight: .semibold))
            .foregroundStyle(onAccent ? Theme.accentInk : Theme.ink2)
            .padding(.horizontal, tiny ? 10 : 13)
            .frame(height: tiny ? 26 : 31)
            .background(configuration.isPressed ? Color(hex: 0xF2EEE7) : Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Theme.lineStrong, lineWidth: 1)
            )
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 31
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 15)
            .frame(height: height)
            .background(configuration.isPressed ? Theme.accentInk : Theme.accent)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct RoundIconButtonStyle: ButtonStyle {
    var tint: Color = Theme.ink3
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(configuration.isPressed ? Theme.ink : tint)
            .frame(width: 26, height: 26)
            .background(configuration.isPressed ? Theme.softFill : .clear)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Theme.line, lineWidth: 1))
            .contentShape(Circle())
    }
}

struct LinkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(configuration.isPressed ? Theme.ink : Theme.ink2)
            .underline(configuration.isPressed)
    }
}

// MARK: - Segmented control (mockup .seg-control)

struct SegmentedControl<Value: Hashable>: View {
    struct Option: Identifiable {
        let id: Value
        let title: String
        var isEnabled: Bool = true
        init(_ value: Value, _ title: String, isEnabled: Bool = true) {
            self.id = value
            self.title = title
            self.isEnabled = isEnabled
        }
    }

    let options: [Option]
    @Binding var selection: Value
    var compact = false

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let on = option.id == selection
                Button(option.title) {
                    guard option.isEnabled else { return }
                    selection = option.id
                }
                .buttonStyle(.plain)
                .font(.system(size: compact ? 10.5 : 11, weight: .semibold))
                .foregroundStyle(on ? Theme.ink : Theme.ink2)
                .padding(.horizontal, compact ? 8 : 10)
                .frame(height: compact ? 22 : 26)
                .background(on ? Theme.card : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: on ? Color.black.opacity(0.06) : .clear, radius: 2, y: 1)
                .opacity(option.isEnabled ? 1 : 0.4)
                .disabled(!option.isEnabled)
            }
        }
        .padding(3)
        .background(Theme.softFill)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1)
        )
    }
}

// MARK: - Stem chip

struct StemChip: View {
    let title: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(on ? Theme.accentInk : Theme.ink2)
                .padding(.horizontal, 11)
                .frame(height: 26)
                .background(on ? Theme.accentSoft : Theme.card)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(on ? Theme.accentLine : Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Small status dot

struct StatusDot: View {
    var color: Color = Theme.green
    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 6, height: 6)
            .overlay(Circle().stroke(color.opacity(0.25), lineWidth: 3))
    }
}

// MARK: - Decorative waveform

struct WaveBars: View {
    var heights: [CGFloat]
    var color: Color = Theme.ink3

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(Array(heights.enumerated()), id: \.offset) { _, h in
                Capsule()
                    .fill(color.opacity(0.55))
                    .frame(width: 2.5, height: h)
            }
        }
        .frame(height: 32, alignment: .center)
        .accessibilityHidden(true)
    }

    static let dropHeights: [CGFloat] = [
        8, 14, 22, 12, 28, 18, 25, 10, 20, 30, 23, 13, 26, 17, 29, 12,
        21, 15, 24, 9, 18, 27, 13, 22, 10, 16, 7
    ]
}

// MARK: - Progress track

struct ThinProgressBar: View {
    var fraction: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(Theme.ink2)
                    .frame(width: max(0, min(1, fraction)) * geo.size.width)
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}
