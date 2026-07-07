import SwiftUI
import UIKit

enum EpochPalette {
    static let surface = Color.white
    static let cream = Color(red: 0.984, green: 0.945, blue: 0.851)
    static let peach = Color(red: 0.949, green: 0.788, blue: 0.635)
    static let coral = Color(red: 0.957, green: 0.608, blue: 0.482)
    static let rose = Color(red: 0.925, green: 0.443, blue: 0.549)
    static let ink = Color(red: 0.271, green: 0.216, blue: 0.184)
    static let cocoa = Color(red: 0.553, green: 0.471, blue: 0.412)
    static let gold = Color(red: 0.871, green: 0.62, blue: 0.24)
}

/// Centralised radii so every surface shares the same rounding language.
enum EpochMetrics {
    static let card: CGFloat = 24
    static let tile: CGFloat = 18
    static let control: CGFloat = 16
    static let inset: CGFloat = 22
}

extension Font {
    static func epochDisplay(_ style: Font.TextStyle = .largeTitle) -> Font {
        .system(style, design: .serif).weight(.medium)
    }

    static var epochTitle: Font { .system(.title2, design: .serif).weight(.medium) }
    static var epochSectionTitle: Font { .system(.title3, design: .serif).weight(.medium) }
    static var epochHeadline: Font { .system(.headline) }
    static var epochBody: Font { .system(.body) }
    static var epochCallout: Font { .system(.callout) }
    static var epochSubheadline: Font { .system(.subheadline) }
    static var epochFootnote: Font { .system(.footnote) }
    static var epochCaption: Font { .system(.caption).weight(.medium) }
    static var epochEyebrow: Font { .system(.caption2).weight(.semibold) }
    static var epochWhisper: Font { .system(.callout, design: .serif).italic() }
}

struct EpochEyebrow: View {
    let text: String
    var tint: Color = EpochPalette.cocoa

    init(_ text: String, tint: Color = EpochPalette.cocoa) {
        self.text = text
        self.tint = tint
    }

    var body: some View {
        Text(text.uppercased())
            .font(.epochEyebrow)
            .tracking(2.4)
            .foregroundStyle(tint)
    }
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
        DaybreakAtmosphere()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EpochCoralMeshFill: View {
    var body: some View {
        MeshGradient(
            width: 2,
            height: 2,
            points: [
                [0, 0], [1, 0],
                [0, 1], [1, 1],
            ],
            colors: [
                EpochPalette.peach,
                EpochPalette.coral,
                EpochPalette.coral,
                EpochPalette.rose,
            ]
        )
        .overlay(alignment: .topLeading) {
            RadialGradient(
                colors: [.white.opacity(0.35), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 160
            )
        }
    }
}

struct EpochPaperCanvasFill: View {
    static let cgColors: [CGColor] = [
        UIColor.white.cgColor,
        UIColor(EpochPalette.cream).cgColor,
    ]

    var body: some View {
        LinearGradient(
            colors: [.white, EpochPalette.cream],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct EpochPaperMeshFill: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .white, location: 0),
                .init(color: EpochPalette.cream, location: 0.55),
                .init(color: EpochPalette.peach.opacity(0.25), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct EpochShadeMeshFill: View {
    var body: some View {
        LinearGradient(
            colors: [.clear, Color.black.opacity(0.45)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct EpochCardSurface: View {
    var cornerRadius: CGFloat = EpochMetrics.card

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        shape
            .fill(EpochPalette.surface)
            .overlay {
                shape.strokeBorder(EpochPalette.peach.opacity(0.35), lineWidth: 1)
            }
            .compositingGroup()
            .shadow(color: EpochPalette.cocoa.opacity(0.1), radius: 14, y: 8)
            .shadow(color: .black.opacity(0.03), radius: 2, y: 1)
    }
}

struct EpochCard<Content: View>: View {
    let content: Content
    var padding: CGFloat = EpochMetrics.inset
    var cornerRadius: CGFloat = EpochMetrics.card

    init(
        padding: CGFloat = EpochMetrics.inset,
        cornerRadius: CGFloat = EpochMetrics.card,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(EpochCardSurface(cornerRadius: cornerRadius))
    }
}

struct EpochCapsuleArtwork: View {
    var body: some View {
        Image("Capsule")
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

struct EpochSectionHeader: View {
    var eyebrow: String? = nil
    let title: String
    var detail: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let eyebrow {
                EpochEyebrow(eyebrow)
            }

            Text(title)
                .font(.epochSectionTitle)
                .foregroundStyle(EpochPalette.ink)
                .fixedSize(horizontal: false, vertical: true)

            if let detail {
                Text(detail)
                    .font(.epochCallout)
                    .foregroundStyle(EpochPalette.cocoa)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct EpochPill: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.epochFootnote.weight(.semibold))
            .foregroundStyle(EpochPalette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(.white.opacity(0.82), in: .capsule)
            .overlay {
                Capsule().strokeBorder(EpochPalette.peach.opacity(0.4), lineWidth: 1)
            }
    }
}

struct EpochStatusTag: View {
    enum Kind {
        case sealed, ready, opened, draft

        var label: String {
            switch self {
            case .sealed: "Sealed"
            case .ready: "Ready"
            case .opened: "Opened"
            case .draft: "Draft"
            }
        }

        var systemImage: String {
            switch self {
            case .sealed: "lock.fill"
            case .ready: "sparkles"
            case .opened: "checkmark.seal.fill"
            case .draft: "pencil.line"
            }
        }
    }

    let kind: Kind
    var onLight = true

    private var foreground: Color {
        switch kind {
        case .sealed: EpochPalette.cocoa
        case .ready: EpochPalette.rose
        case .opened: EpochPalette.ink
        case .draft: EpochPalette.cocoa
        }
    }

    var body: some View {
        Label(kind.label, systemImage: kind.systemImage)
            .font(.epochCaption)
            .foregroundStyle(foreground)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(.white.opacity(onLight ? 0.9 : 0.95), in: .capsule)
            .overlay {
                Capsule().strokeBorder(EpochPalette.peach.opacity(0.35), lineWidth: 1)
            }
    }
}

struct EpochPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: EpochMetrics.control + 2, style: .continuous)

        configuration.label
            .font(.epochHeadline)
            .foregroundStyle(isEnabled ? .white : EpochPalette.cocoa)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background {
                if isEnabled {
                    shape.fill(
                        LinearGradient(
                            colors: [EpochPalette.coral, EpochPalette.rose],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                } else {
                    shape.fill(EpochPalette.cream)
                }
            }
            .overlay {
                shape.strokeBorder(.white.opacity(isEnabled ? 0.3 : 0), lineWidth: 1)
            }
            .shadow(color: isEnabled ? EpochPalette.rose.opacity(0.32) : .clear, radius: 14, y: 8)
            .scaleEffect(configuration.isPressed && isEnabled ? 0.97 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

struct EpochSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: EpochMetrics.control, style: .continuous)

        configuration.label
            .font(.epochSubheadline)
            .foregroundStyle(EpochPalette.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .background(.white.opacity(configuration.isPressed ? 1 : 0.8), in: shape)
            .overlay {
                shape.strokeBorder(EpochPalette.peach.opacity(0.5), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.8), value: configuration.isPressed)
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint)
                    .overlay(alignment: .top) {
                        LinearGradient(
                            colors: [.white.opacity(0.5), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.black.opacity(0.05), lineWidth: 1)
                    }
            )
            .rotationEffect(.degrees(-0.6))
            .shadow(color: Color.black.opacity(0.08), radius: 8, y: 4)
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
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .clipped()

            VStack(alignment: .center) {
                if let trimmed = caption?.trimmingCharacters(in: .whitespacesAndNewlines),
                    !trimmed.isEmpty
                {
                    Text(trimmed)
                        .font(.system(isFocused ? .body : .footnote, design: .serif).italic())
                        .foregroundStyle(EpochPalette.ink)
                        .lineLimit(isFocused ? 4 : 2)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .frame(height: isFocused ? 80 : 40, alignment: .top)
        }
        .polaroidChrome(focused: isFocused)
    }
}

extension View {
    func polaroidChrome(focused: Bool = false) -> some View {
        padding(12)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(
                color: .black.opacity(focused ? 0.18 : 0.1),
                radius: focused ? 18 : 9,
                y: focused ? 12 : 6
            )
    }
}

struct MediaProcessingOverlay: View {
    let message: String

    var body: some View {
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                    .tint(EpochPalette.rose)

                Text("Gathering your memories")
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)

                Text(message)
                    .font(.epochFootnote)
                    .foregroundStyle(EpochPalette.cocoa)
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 32)
            .background(EpochCardSurface())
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
            "Not just yet",
            isPresented: Binding(
                get: { capsule.wrappedValue != nil },
                set: { if !$0 { capsule.wrappedValue = nil } }
            ),
            presenting: capsule.wrappedValue
        ) { lockedCapsule in
            Button("Open Anyway", role: .destructive) {
                onForceOpen(lockedCapsule)
            }
            Button("Keep Waiting", role: .cancel) {}
        } message: { lockedCapsule in
            Text(
                "\"\(lockedCapsule.displayTitle)\" is still developing — it comes back \(lockedCapsule.unlockDate.formatted(date: .long, time: .omitted)). The wait is half the magic."
            )
        }
    }
}
