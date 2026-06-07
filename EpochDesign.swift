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
    @MainActor
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @MainActor
    static func emphasis() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.95)
    }

    @MainActor
    static func celebrate() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct EpochMeshBackground: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: Color.white, location: 0),
                .init(color: EpochPalette.cream, location: 0.45),
                .init(color: EpochPalette.peach.opacity(0.25), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EpochCoralMeshFill: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: EpochPalette.peach, location: 0),
                .init(color: EpochPalette.coral.opacity(0.9), location: 0.5),
                .init(color: EpochPalette.rose.opacity(0.8), location: 1),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

enum EpochCoralGradient {
    static let uiColors: [UIColor] = [
        UIColor(red: 253.0 / 255.0, green: 195.0 / 255.0, blue: 161.0 / 255.0, alpha: 1),
        UIColor(red: 251.0 / 255.0, green: 155.0 / 255.0, blue: 143.0 / 255.0, alpha: 0.9),
        UIColor(red: 245.0 / 255.0, green: 119.0 / 255.0, blue: 153.0 / 255.0, alpha: 0.8),
    ]

    static let locations: [CGFloat] = [0, 0.5, 1]
}

struct EpochPaperMeshFill: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: Color.white, location: 0),
                .init(color: EpochPalette.cream, location: 0.5),
                .init(color: EpochPalette.peach.opacity(0.18), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct EpochShadeMeshFill: View {
    var body: some View {
        LinearGradient(
            colors: [.clear, Color.black.opacity(0.3)],
            startPoint: .top,
            endPoint: .bottom
        )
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
                    .fill(Color.white.opacity(0.94))
                    .overlay {
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .strokeBorder(EpochPalette.peach.opacity(0.24), lineWidth: 1)
                    }
            )
            .shadow(color: Color.black.opacity(0.05), radius: 10, y: 4)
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
                .font(.system(size: 22, weight: .bold, design: .rounded))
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
                    .fill(Color.white.opacity(isEnabled ? 0.001 : 0.92))
                    .overlay {
                        Group {
                            if isEnabled {
                                EpochCoralMeshFill()
                            } else {
                                EpochPaperMeshFill()
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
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
            .shadow(color: Color.black.opacity(0.05), radius: 6, y: 3)
    }
}

struct PolaroidFrame: View {
    let image: UIImage
    let caption: String?
    var isFocused: Bool = false

    var body: some View {
        VStack(alignment: .center, spacing: 12) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: isFocused ? 312 : 196, height: isFocused ? 312 : 196)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .clipped()

            VStack(alignment: .center) {
                if let trimmed = caption?.trimmingCharacters(in: .whitespacesAndNewlines),
                    !trimmed.isEmpty
                {
                    Text(trimmed)
                        .font(.system(isFocused ? .body : .footnote, design: .serif))
                        .foregroundStyle(EpochPalette.ink)
                        .lineLimit(isFocused ? 4 : 2)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .frame(height: isFocused ? 80 : 40, alignment: .top)
        }
        .padding(.top, 12)
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(
            color: Color.black.opacity(isFocused ? 0.16 : 0.08), radius: isFocused ? 16 : 8,
            y: isFocused ? 10 : 5
        )
    }
}

struct MediaProcessingOverlay: View {
    let message: String

    var body: some View {
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                ProgressView()
                    .controlSize(.large)
                    .tint(EpochPalette.rose)

                Text("Processing your memories")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                Text(message)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 30)
            .background(Color.white.opacity(0.88))
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .shadow(color: EpochPalette.coral.opacity(0.18), radius: 24, y: 16)
            .padding(28)
        }
        .allowsHitTesting(true)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    func lockedCapsuleAlert(
        capsule: Binding<TimeCapsule?>,
        onForceOpen: @escaping (TimeCapsule) -> Void
    ) -> some View {
        alert(
            "Box not ready",
            isPresented: Binding(
                get: { capsule.wrappedValue != nil },
                set: { if !$0 { capsule.wrappedValue = nil } }
            ),
            presenting: capsule.wrappedValue
        ) { lockedCapsule in
            Button("Open Anyway", role: .destructive) {
                onForceOpen(lockedCapsule)
            }
            Button("Cancel", role: .cancel) {}
        } message: { lockedCapsule in
            Text(
                "\"\(lockedCapsule.displayTitle)\" stays locked until \(lockedCapsule.unlockDate.formatted(date: .complete, time: .omitted)). Open it now?"
            )
        }
    }
}
