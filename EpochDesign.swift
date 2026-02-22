import SwiftUI
import UIKit

enum EpochPalette {
    static let cream = Color(red: 1, green: 247.0 / 255.0, blue: 205.0 / 255.0)
    static let peach = Color(red: 253.0 / 255.0, green: 195.0 / 255.0, blue: 161.0 / 255.0)
    static let coral = Color(red: 251.0 / 255.0, green: 155.0 / 255.0, blue: 143.0 / 255.0)
    static let rose = Color(red: 245.0 / 255.0, green: 119.0 / 255.0, blue: 153.0 / 255.0)
    static let ink = Color(red: 0.33, green: 0.24, blue: 0.25)
    static let cocoa = Color(red: 0.49, green: 0.35, blue: 0.29)
}

enum EpochHaptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func emphasis() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.95)
    }

    static func celebrate() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct EpochMeshBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [EpochPalette.cream, Color.white, EpochPalette.peach.opacity(0.72)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(EpochPalette.rose.opacity(0.26))
                .frame(width: 320, height: 320)
                .blur(radius: 36)
                .offset(x: 110, y: -220)

            Circle()
                .fill(EpochPalette.coral.opacity(0.24))
                .frame(width: 260, height: 260)
                .blur(radius: 32)
                .offset(x: -150, y: -40)

            Circle()
                .fill(EpochPalette.peach.opacity(0.34))
                .frame(width: 280, height: 280)
                .blur(radius: 34)
                .offset(x: 0, y: 280)
        }
    }
}

struct EpochCard<Content: View>: View {
    let content: Content
    var padding: CGFloat = 20

    init(padding: CGFloat = 20, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Color.white.opacity(0.72))
                    .overlay {
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.55), lineWidth: 1)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.12), Color.clear,
                                        EpochPalette.peach.opacity(0.08),
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
            )
            .shadow(color: EpochPalette.coral.opacity(0.14), radius: 24, y: 16)
    }
}

struct EpochSectionHeader: View {
    let eyebrow: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(eyebrow.uppercased())
                .font(.caption.weight(.bold))
                .tracking(1.8)
                .foregroundStyle(EpochPalette.rose)

            Text(title)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(EpochPalette.ink)

            Text(detail)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(EpochPalette.cocoa)
        }
    }
}

struct EpochPill: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.system(.footnote, design: .rounded).weight(.semibold))
            .foregroundStyle(EpochPalette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Color.white.opacity(0.78))
            .clipShape(Capsule())
    }
}

struct EpochPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(isEnabled ? .white : EpochPalette.cocoa.opacity(0.88))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isEnabled
                                ? [EpochPalette.rose, EpochPalette.coral]
                                : [Color.white.opacity(0.92), EpochPalette.peach.opacity(0.6)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(
                                Color.white.opacity(isEnabled ? 0.12 : 0.55), lineWidth: 1)
                    }
            )
            .shadow(color: isEnabled ? EpochPalette.rose.opacity(0.28) : .clear, radius: 16, y: 12)
            .scaleEffect(configuration.isPressed && isEnabled ? 0.98 : 1)
            .animation(
                .spring(response: 0.22, dampingFraction: 0.76), value: configuration.isPressed)
    }
}

struct EpochSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .foregroundStyle(EpochPalette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.white.opacity(configuration.isPressed ? 0.95 : 0.72))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(
                .spring(response: 0.22, dampingFraction: 0.78), value: configuration.isPressed)
    }
}

struct StickyNoteCard<Content: View>: View {
    let tint: Color
    let content: Content

    init(tint: Color = EpochPalette.cream, @ViewBuilder content: () -> Content) {
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        content
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint)
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.black.opacity(0.04), lineWidth: 1)
                    }
            )
            .rotationEffect(.degrees(-0.6))
            .shadow(color: Color.black.opacity(0.08), radius: 14, y: 10)
    }
}

struct PolaroidFrame: View {
    let image: UIImage
    let caption: String?
    var isFocused: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(height: isFocused ? 260 : 180)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text(
                (caption?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                    ? caption : "A tiny memory worth keeping") ?? "A tiny memory worth keeping"
            )
            .font(.system(isFocused ? .body : .footnote, design: .serif))
            .foregroundStyle(EpochPalette.ink)
            .lineLimit(isFocused ? 4 : 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 6)
        }
        .padding(.top, 12)
        .padding(.horizontal, 12)
        .padding(.bottom, 18)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(
            color: Color.black.opacity(isFocused ? 0.24 : 0.12), radius: isFocused ? 28 : 16,
            y: isFocused ? 18 : 12
        )
        .rotationEffect(.degrees(isFocused ? 0 : -2.2))
    }
}

struct LightBurstView: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { index in
                RoundedRectangle(cornerRadius: 999, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.95), EpochPalette.peach.opacity(0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 6, height: animate ? 180 : 40)
                    .rotationEffect(.degrees(Double(index) * 18))
                    .scaleEffect(animate ? 1 : 0.35, anchor: .bottom)
                    .opacity(animate ? 0.85 : 0)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.1)) {
                animate = true
            }
        }
    }
}

struct FloatingConfettiView: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            ForEach(0..<14, id: \.self) { index in
                Circle()
                    .fill(
                        index.isMultiple(of: 2)
                            ? EpochPalette.rose.opacity(0.8) : EpochPalette.peach.opacity(0.9)
                    )
                    .frame(
                        width: index.isMultiple(of: 3) ? 10 : 6,
                        height: index.isMultiple(of: 3) ? 10 : 6
                    )
                    .offset(
                        x: animate ? xOffset(for: index) : 0, y: animate ? yOffset(for: index) : 0
                    )
                    .opacity(animate ? 0 : 0.95)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.3)) {
                animate = true
            }
        }
    }

    private func xOffset(for index: Int) -> CGFloat {
        let values: [CGFloat] = [-120, -86, -46, -18, 24, 48, 76, 112, -104, -62, 16, 56, 98, -12]
        return values[index]
    }

    private func yOffset(for index: Int) -> CGFloat {
        let values: [CGFloat] = [
            -84, -122, -134, -152, -144, -110, -128, -86, 18, 26, 32, 24, 18, 40,
        ]
        return values[index]
    }
}

struct CardboardBoxSurface: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 30, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 214.0 / 255.0, green: 169.0 / 255.0, blue: 122.0 / 255.0),
                        Color(red: 200.0 / 255.0, green: 143.0 / 255.0, blue: 99.0 / 255.0),
                        Color(red: 226.0 / 255.0, green: 187.0 / 255.0, blue: 138.0 / 255.0),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(
                        Color(
                            red: 154.0 / 255.0, green: 106.0 / 255.0, blue: 66.0 / 255.0,
                            opacity: 0.24), lineWidth: 1.2)
            }
            .overlay {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 1)
                    Spacer()
                    Rectangle()
                        .fill(Color.black.opacity(0.08))
                        .frame(height: 1)
                }
                .padding(.vertical, 18)
            }
            .overlay {
                Canvas { context, size in
                    for index in 0..<44 {
                        let x = CGFloat(index % 11) * (size.width / 10.5)
                        let y = CGFloat(index / 11) * (size.height / 3.7)
                        let rect = CGRect(x: x, y: y, width: 1.2, height: 1.2)
                        context.fill(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.04)))
                    }
                }
            }
    }
}
