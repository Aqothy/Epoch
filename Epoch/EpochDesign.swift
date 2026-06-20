import SwiftUI
import UIKit

// MARK: - Palette

enum EpochPalette {
    static let cream = Color(red: 1, green: 247.0 / 255.0, blue: 205.0 / 255.0)
    static let peach = Color(red: 253.0 / 255.0, green: 195.0 / 255.0, blue: 161.0 / 255.0)
    static let coral = Color(red: 251.0 / 255.0, green: 155.0 / 255.0, blue: 143.0 / 255.0)
    static let rose = Color(red: 245.0 / 255.0, green: 119.0 / 255.0, blue: 153.0 / 255.0)
    static let ink = Color(red: 0.33, green: 0.24, blue: 0.25)
    static let cocoa = Color(red: 0.49, green: 0.35, blue: 0.29)
}

// MARK: - Metrics

/// Centralised radii so every surface shares the same rounding language.
enum EpochMetrics {
    static let card: CGFloat = 28
    static let tile: CGFloat = 22
    static let control: CGFloat = 18
    static let inset: CGFloat = 20
}

// MARK: - Typography

/// A two-voice type system: an editorial serif for marquee moments (titles,
/// heroes, section headings) paired with SF Rounded for body and controls.
/// Everything is built on text styles so Dynamic Type still scales it.
extension Font {
    static func epochDisplay(_ style: Font.TextStyle = .largeTitle) -> Font {
        .system(style, design: .serif).weight(.bold)
    }

    static var epochTitle: Font { .system(.title, design: .serif).weight(.bold) }
    static var epochSectionTitle: Font { .system(.title3, design: .serif).weight(.bold) }
    static var epochHeadline: Font { .system(.headline, design: .rounded) }
    static var epochBody: Font { .system(.body, design: .rounded) }
    static var epochCallout: Font { .system(.callout, design: .rounded) }
    static var epochSubheadline: Font { .system(.subheadline, design: .rounded) }
    static var epochFootnote: Font { .system(.footnote, design: .rounded) }
    static var epochCaption: Font { .system(.caption, design: .rounded).weight(.semibold) }
    static var epochEyebrow: Font { .system(.caption, design: .rounded).weight(.bold) }
}

/// Small all-caps kicker that sits above section titles.
struct EpochEyebrow: View {
    let text: String
    var tint: Color = EpochPalette.rose

    init(_ text: String, tint: Color = EpochPalette.rose) {
        self.text = text
        self.tint = tint
    }

    var body: some View {
        Text(text.uppercased())
            .font(.epochEyebrow)
            .tracking(2)
            .foregroundStyle(tint)
    }
}

// MARK: - Haptics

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

// MARK: - Backgrounds & fills

/// Atmospheric sunset light. A soft mesh gives the whole app depth instead of a
/// flat wash, while staying pale enough that white cards read cleanly on top.
struct EpochMeshBackground: View {
    var body: some View {
        ZStack {
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.5, 0.5], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ],
                colors: [
                    .white, EpochPalette.cream.opacity(0.7), EpochPalette.peach.opacity(0.5),
                    EpochPalette.cream.opacity(0.55), .white, EpochPalette.peach.opacity(0.3),
                    EpochPalette.peach.opacity(0.28), EpochPalette.coral.opacity(0.20),
                    EpochPalette.rose.opacity(0.26),
                ]
            )

            // A diffuse warm bloom anchored bottom-trailing for a sunlit corner.
            RadialGradient(
                colors: [EpochPalette.rose.opacity(0.14), .clear],
                center: .init(x: 0.92, y: 1.05),
                startRadius: 0,
                endRadius: 540
            )
        }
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
            // Soft sheen so coral surfaces feel lit from above.
            RadialGradient(
                colors: [.white.opacity(0.35), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 160
            )
        }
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
            colors: [.clear, Color.black.opacity(0.45)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

// MARK: - Surfaces

/// The shared paper-card surface: a faint top-lit gradient, a hairline warm
/// border, and a layered soft shadow so cards feel tactile and lift off the page.
struct EpochCardSurface: View {
    var cornerRadius: CGFloat = EpochMetrics.card

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        shape
            .fill(
                LinearGradient(
                    colors: [.white, EpochPalette.cream.opacity(0.45)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay {
                shape.strokeBorder(EpochPalette.peach.opacity(0.22), lineWidth: 1)
            }
            .compositingGroup()
            .shadow(color: EpochPalette.cocoa.opacity(0.08), radius: 14, y: 8)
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

// MARK: - Building blocks

/// The hand-drawn keepsake-capsule illustration, used in place of a generic capsule
/// glyph across heroes, empty states, and cover placeholders.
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

/// A status chip with palette-matched tones for each capsule state.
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

// MARK: - Button styles

struct EpochPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: EpochMetrics.control + 4, style: .continuous)

        configuration.label
            .font(.epochHeadline.weight(.bold))
            .foregroundStyle(isEnabled ? .white : EpochPalette.cocoa.opacity(0.85))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background {
                ZStack {
                    if isEnabled {
                        EpochCoralMeshFill()
                    } else {
                        EpochPaperMeshFill()
                    }
                    // Top gloss for a soft tactile button.
                    LinearGradient(
                        colors: [.white.opacity(isEnabled ? 0.28 : 0), .clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                }
                .clipShape(shape)
            }
            .overlay {
                shape.strokeBorder(.white.opacity(isEnabled ? 0.22 : 0.55), lineWidth: 1)
            }
            .shadow(color: isEnabled ? EpochPalette.rose.opacity(0.34) : .clear, radius: 18, y: 12)
            .scaleEffect(configuration.isPressed && isEnabled ? 0.97 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.76), value: configuration.isPressed)
    }
}

struct EpochSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: EpochMetrics.control, style: .continuous)

        configuration.label
            .font(.epochSubheadline.weight(.semibold))
            .foregroundStyle(EpochPalette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.white.opacity(configuration.isPressed ? 0.95 : 0.74), in: shape)
            .overlay {
                shape.strokeBorder(EpochPalette.peach.opacity(0.45), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: configuration.isPressed)
    }
}

// MARK: - Keepsake elements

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
                    .overlay(alignment: .top) {
                        // A faint "tape" highlight along the top edge.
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
            color: Color.black.opacity(isFocused ? 0.18 : 0.10), radius: isFocused ? 18 : 9,
            y: isFocused ? 12 : 6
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
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)

                Text(message)
                    .font(.epochBody)
                    .foregroundStyle(EpochPalette.cocoa)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 30)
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
            "Capsule not ready",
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
