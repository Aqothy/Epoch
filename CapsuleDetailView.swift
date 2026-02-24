import ARKit
import AVKit
import SpriteKit
import SwiftData
import SwiftUI
import UIKit

struct CapsuleDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.modelContext) private var modelContext
    @Namespace private var polaroidNamespace

    let capsule: TimeCapsule

    @State private var audioPlayback = AudioPlaybackController()
    @State private var isRevealed: Bool
    @State private var isOpeningSequence = false
    @State private var isPresentingARExperience = false
    @State private var selectedPolaroid: CapsulePolaroidMemory?

    private let stickerImages: [UIImage]
    private let coverImage: UIImage?
    private let polaroidMemories: [CapsulePolaroidMemory]
    private let videoMemories: [CapsuleVideoMemory]

    init(capsule: TimeCapsule) {
        self.capsule = capsule
        _isRevealed = State(initialValue: capsule.isOpened)
        stickerImages = capsule.stickerData.compactMap(UIImage.init(data:))
        coverImage = capsule.coverImageData.flatMap(UIImage.init(data:))
        polaroidMemories = capsule.polaroidMemories
        videoMemories = capsule.videoMemories
    }

    private var isDateUnlocked: Bool {
        capsule.unlockDate <= Date()
    }

    private var isARSupported: Bool {
        ARWorldTrackingConfiguration.isSupported
    }

    var body: some View {
        ZStack {
            EpochMeshBackground()
                .ignoresSafeArea()

            Group {
                if isRevealed {
                    revealBody
                } else {
                    sealedBody
                }
            }

            if isOpeningSequence {
                CapsuleOpeningSequenceView()
                    .transition(.opacity)
                    .zIndex(2)
            }

            if let selectedPolaroid {
                PolaroidFocusOverlay(
                    memory: selectedPolaroid,
                    namespace: polaroidNamespace
                ) {
                    EpochHaptics.tap()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                        self.selectedPolaroid = nil
                    }
                }
                .zIndex(3)
            }
        }
        .navigationTitle(capsule.title)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $isPresentingARExperience) {
            CapsuleARExperienceView(
                capsule: capsule,
                isUnlocked: isDateUnlocked,
                onCapsuleTapped: handleCapsuleTapFromAR
            )
        }
        .onDisappear {
            audioPlayback.stopPlayback()
        }
    }

    private var sealedBody: some View {
        ScrollView {
            VStack {
                CapsuleSuspenseHero(
                    capsule: capsule,
                    coverImage: coverImage,
                    isDateUnlocked: isDateUnlocked
                ) {
                    beginPrimaryOpenExperience()
                }
                .frame(maxWidth: 680)
                .padding(.horizontal, 16)
                .padding(.vertical, 28)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var revealBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CapsuleRevealHero(capsule: capsule, coverImage: coverImage)

                if !capsule.audioPaths.isEmpty {
                    EpochCard {
                        VStack(alignment: .leading, spacing: 14) {
                            EpochSectionHeader(
                                eyebrow: "Voice",
                                title: "Hear the version of you that buried this",
                                detail:
                                    "Playback stays intentional. Nothing auto-plays over the reveal."
                            )

                            ForEach(Array(capsule.audioPaths.enumerated()), id: \.element) {
                                index, url in
                                VoiceMemoRow(
                                    index: index,
                                    url: url,
                                    isPlaying: audioPlayback.activeURL == url
                                        && audioPlayback.isPlaying,
                                    isPaused: audioPlayback.activeURL == url
                                        && audioPlayback.isPaused,
                                    onTogglePlayback: {
                                        EpochHaptics.tap()
                                        audioPlayback.togglePlayback(for: url)
                                    },
                                    onRestartPlayback: {
                                        EpochHaptics.tap()
                                        audioPlayback.restartPlayback(for: url)
                                    }
                                )
                            }
                        }
                    }
                }

                if !capsule.textNotes.isEmpty {
                    EpochCard {
                        VStack(alignment: .leading, spacing: 16) {
                            EpochSectionHeader(
                                eyebrow: "Notes",
                                title: "Little paper feelings",
                                detail: "Square paper notes feel more tactile than a plain list."
                            )

                            ForEach(Array(capsule.textNotes.enumerated()), id: \.offset) {
                                index, note in
                                StickyNoteCard(
                                    tint: index.isMultiple(of: 2)
                                        ? EpochPalette.cream : EpochPalette.peach.opacity(0.8)
                                ) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("Note \(index + 1)")
                                            .font(.system(.headline, design: .serif))
                                            .foregroundStyle(EpochPalette.ink)

                                        Text(note)
                                            .font(.system(.body, design: .serif))
                                            .foregroundStyle(EpochPalette.ink.opacity(0.88))
                                    }
                                }
                            }
                        }
                    }
                }

                if let eventTitle = capsule.eventTitle ?? capsule.eventSummary {
                    CapsuleEventStoryCard(
                        title: eventTitle,
                        summary: capsule.eventSummary,
                        unlockDate: capsule.unlockDate
                    )
                }

                if !videoMemories.isEmpty {
                    EpochCard {
                        VStack(alignment: .leading, spacing: 16) {
                            EpochSectionHeader(
                                eyebrow: "Videos",
                                title: "Motion memories stay separate from the polaroids",
                                detail: "Play them when you want. They do not auto-start."
                            )

                            LazyVStack(spacing: 18) {
                                ForEach(videoMemories) { memory in
                                    CapsuleVideoMemoryCard(memory: memory)
                                }
                            }
                        }
                    }
                }

                if !polaroidMemories.isEmpty {
                    EpochCard {
                        VStack(alignment: .leading, spacing: 16) {
                            EpochSectionHeader(
                                eyebrow: "Polaroids",
                                title: "Tap a photo and let it float forward",
                                detail: "Each photo gets its own focus moment."
                            )

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(alignment: .top, spacing: 18) {
                                    ForEach(polaroidMemories) { memory in
                                        Button {
                                            EpochHaptics.emphasis()
                                            withAnimation(
                                                .spring(response: 0.44, dampingFraction: 0.84)
                                            ) {
                                                selectedPolaroid = memory
                                            }
                                        } label: {
                                            PolaroidFrame(
                                                image: memory.image, caption: memory.caption
                                            )
                                            .frame(width: 220)
                                            .matchedGeometryEffect(
                                                id: memory.id, in: polaroidNamespace
                                            )
                                            .opacity(selectedPolaroid?.id == memory.id ? 0 : 1)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 14)
                                .padding(.horizontal, 8)
                            }
                        }
                    }
                }

                if !stickerImages.isEmpty {
                    EpochCard {
                        VStack(alignment: .leading, spacing: 16) {
                            EpochSectionHeader(
                                eyebrow: "Stickers",
                                title: "The little decorations you packed in",
                                detail:
                                    "Stickers live in their own section instead of mixing into the polaroids."
                            )

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    ForEach(Array(stickerImages.enumerated()), id: \.offset) {
                                        index, image in
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 96, height: 96)
                                            .padding(10)
                                            .background(Color.white.opacity(0.84))
                                            .clipShape(
                                                RoundedRectangle(
                                                    cornerRadius: 22, style: .continuous)
                                            )
                                            .rotationEffect(
                                                index.isMultiple(of: 2) ? .degrees(-6) : .degrees(6)
                                            )
                                            .shadow(
                                                color: Color.black.opacity(0.08), radius: 12, y: 8)
                                    }
                                }
                                .padding(.vertical, 8)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 980)
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)
        }
    }

    private func beginOpeningSequence(previewOnly: Bool = false) {
        guard previewOnly || isDateUnlocked else { return }
        guard !isOpeningSequence, !isRevealed else { return }

        EpochHaptics.emphasis()

        if accessibilityReduceMotion {
            if !previewOnly {
                revealCapsule()
            }
            return
        }

        withAnimation(.easeInOut(duration: 0.2)) {
            isOpeningSequence = true
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1450))
            isOpeningSequence = false
            if !previewOnly {
                revealCapsule()
            }
        }
    }

    private func beginPrimaryOpenExperience() {
        guard !isOpeningSequence, !isRevealed else { return }

        if isARSupported {
            isPresentingARExperience = true
        } else {
            beginOpeningSequence(previewOnly: !isDateUnlocked)
        }
    }

    private func handleCapsuleTapFromAR() {
        isPresentingARExperience = false

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            beginOpeningSequence(previewOnly: !isDateUnlocked)
        }
    }

    private func revealCapsule() {
        capsule.isOpened = true
        try? modelContext.save()
        withAnimation(.spring(response: 0.68, dampingFraction: 0.84)) {
            isRevealed = true
        }
        EpochHaptics.celebrate()
    }

}

private struct CapsuleVideoMemoryCard: View {
    let memory: CapsuleVideoMemory

    @State private var player: AVPlayer
    @State private var durationLabel = ""

    init(memory: CapsuleVideoMemory) {
        self.memory = memory
        _player = State(initialValue: AVPlayer(url: memory.url))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VideoPlayer(player: player)
                .aspectRatio(16 / 10, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if !durationLabel.isEmpty {
                        Text(durationLabel)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.68))
                            .clipShape(Capsule())
                            .padding(14)
                    }
                }

            Text(memory.url.lastPathComponent)
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(EpochPalette.ink)
                .lineLimit(2)
        }
        .onDisappear {
            player.pause()
        }
        .task(id: memory.url) {
            let duration = await VideoMemorySupport.loadDuration(for: memory.url)
            durationLabel = VideoMemorySupport.formattedDuration(duration)
        }
    }
}

private struct CapsuleSuspenseHero: View {
    let capsule: TimeCapsule
    let coverImage: UIImage?
    let isDateUnlocked: Bool
    let onOpen: () -> Void

    @State private var pulse = false
    @State private var float = false

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                SuspenseParticlesView()

                Group {
                    if let coverImage {
                        Image(uiImage: coverImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 320, height: 240)
                            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    } else {
                        CardboardBoxSurface()
                            .frame(width: 320, height: 240)
                            .overlay {
                                VStack(spacing: 14) {
                                    Image(systemName: "shippingbox.fill")
                                        .font(.system(size: 56, weight: .bold))
                                        .foregroundStyle(Color.white.opacity(0.92))
                                    Text("SEALED")
                                        .font(.system(.headline, design: .rounded).weight(.black))
                                        .tracking(4)
                                        .foregroundStyle(Color.white.opacity(0.84))
                                }
                            }
                    }
                }
                .shadow(
                    color: EpochPalette.rose.opacity(pulse ? 0.24 : 0.08), radius: pulse ? 38 : 18,
                    y: 18
                )
                .scaleEffect(pulse ? 1.015 : 0.985)
                .offset(y: float ? -6 : 4)
            }
            .frame(height: 360)

            VStack(spacing: 12) {
                EpochPill(
                    title: isDateUnlocked
                        ? "Ready to open"
                        : "Locked until \(capsule.unlockDate.formatted(date: .abbreviated, time: .omitted))",
                    systemImage: isDateUnlocked ? "sparkles" : "lock.fill"
                )

                Text(capsule.title)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)
                    .multilineTextAlignment(.center)

                if !capsule.capsuleDescription.isEmpty {
                    Text(capsule.capsuleDescription)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(EpochPalette.cocoa)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 520)
                }
            }

            Button(isDateUnlocked ? "Open Capsule" : "Preview Opening") {
                onOpen()
            }
            .buttonStyle(EpochPrimaryButtonStyle())
            .frame(maxWidth: 340)

            if let locationSummary = capsule.locationSummary {
                Text(locationSummary)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .background(Color.white.opacity(0.38))
        .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                pulse = true
            }
            withAnimation(.easeInOut(duration: 2.1).repeatForever(autoreverses: true)) {
                float = true
            }
        }
    }
}

private struct CapsuleRevealHero: View {
    let capsule: TimeCapsule
    let coverImage: UIImage?

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 18) {
                Group {
                    if let coverImage {
                        Image(uiImage: coverImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        CardboardBoxSurface()
                            .overlay {
                                VStack(spacing: 12) {
                                    Image(systemName: "shippingbox.fill")
                                        .font(.system(size: 44, weight: .bold))
                                        .foregroundStyle(Color.white.opacity(0.92))
                                    Text("OPENED")
                                        .font(.system(.headline, design: .rounded).weight(.black))
                                        .tracking(4)
                                        .foregroundStyle(Color.white.opacity(0.84))
                                }
                            }
                    }
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(4 / 3, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

                EpochPill(title: "Opened", systemImage: "sparkles")

                Text(capsule.title)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                if !capsule.capsuleDescription.isEmpty {
                    Text(capsule.capsuleDescription)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(EpochPalette.cocoa)
                }

                CapsuleMetaGrid(capsule: capsule)
            }
        }
    }
}

private struct CapsuleOpeningSequenceView: View {
    @State private var glow = false
    @State private var lidOpen = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    CapsuleOpeningParticlesView()
                    LightBurstView()

                    CardboardBoxSurface()
                        .frame(width: 250, height: 180)
                        .shadow(
                            color: EpochPalette.rose.opacity(glow ? 0.34 : 0.16), radius: 36, y: 18)

                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color(red: 233.0 / 255.0, green: 195.0 / 255.0, blue: 155.0 / 255.0))
                        .frame(width: 250, height: 54)
                        .rotation3DEffect(
                            .degrees(lidOpen ? -108 : 0), axis: (x: 1, y: 0, z: 0), anchor: .top
                        )
                        .offset(y: -54)
                }
                .frame(height: 240)

                Text("Unsealing capsule...")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                Text("Just enough suspense before the reveal.")
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa)
            }
            .padding(30)
            .background(Color.white.opacity(0.86))
            .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
            .padding(28)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                glow = true
            }
            withAnimation(.spring(response: 0.86, dampingFraction: 0.78)) {
                lidOpen = true
            }
        }
    }
}

private struct SuspenseParticlesView: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            ForEach(0..<18, id: \.self) { index in
                Circle()
                    .fill(
                        index.isMultiple(of: 2)
                            ? Color.white.opacity(0.72) : EpochPalette.peach.opacity(0.88)
                    )
                    .frame(
                        width: index.isMultiple(of: 3) ? 8 : 5,
                        height: index.isMultiple(of: 3) ? 8 : 5
                    )
                    .offset(
                        x: xOffset(for: index),
                        y: animate ? yOffset(for: index) : yOffset(for: index) + 24
                    )
                    .blur(radius: index.isMultiple(of: 4) ? 0.5 : 0)
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }

    private func xOffset(for index: Int) -> CGFloat {
        let values: [CGFloat] = [
            -150, -124, -92, -68, -36, -8, 18, 46, 72, 108, 136, -116, -84, -28, 24, 84, 122, 148,
        ]
        return values[index]
    }

    private func yOffset(for index: Int) -> CGFloat {
        let values: [CGFloat] = [
            -96, -132, -148, -110, -168, -124, -156, -112, -146, -120, -90, 16, 34, 42, 28, 36, 20,
            12,
        ]
        return values[index]
    }
}

private struct CapsuleEventStoryCard: View {
    let title: String
    let summary: String?
    let unlockDate: Date

    var body: some View {
        EpochCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [EpochPalette.rose, EpochPalette.coral],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 88)
                        .overlay {
                            VStack(spacing: 6) {
                                Image(systemName: "sparkles.tv.fill")
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(.white)
                                Text(unlockDate.formatted(.dateTime.month(.abbreviated).day()))
                                    .font(.system(.caption, design: .rounded).weight(.bold))
                                    .foregroundStyle(.white.opacity(0.92))
                            }
                        }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Moment captured")
                            .font(.caption.weight(.bold))
                            .tracking(1.8)
                            .foregroundStyle(EpochPalette.rose)

                        Text(title)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(EpochPalette.ink)

                        if let summary, summary != title {
                            Text(summary)
                                .font(.system(.body, design: .rounded))
                                .foregroundStyle(EpochPalette.cocoa)
                        }
                    }

                    Spacer()
                }
                .padding(18)
                .background(EpochPalette.cream.opacity(0.82))
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }
        }
    }
}

private struct PolaroidFocusOverlay: View {
    let memory: CapsulePolaroidMemory
    let namespace: Namespace.ID
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(spacing: 18) {
                PolaroidFrame(image: memory.image, caption: memory.caption, isFocused: true)
                    .frame(maxWidth: 360)
                    .matchedGeometryEffect(id: memory.id, in: namespace)
                    .shadow(color: Color.black.opacity(0.28), radius: 34, y: 20)
            }
            .padding(24)
            .transition(.opacity.combined(with: .scale(scale: 0.94)))
        }
    }
}

private struct CapsuleOpeningParticlesView: View {
    var body: some View {
        GeometryReader { proxy in
            SpriteView(
                scene: CapsuleOpeningParticleScene(size: proxy.size),
                options: [.allowsTransparency]
            )
        }
        .allowsHitTesting(false)
    }
}

private final class CapsuleOpeningParticleScene: SKScene {
    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        guard children.isEmpty else { return }
        backgroundColor = .clear
        addChild(makeGlowEmitter())
        addChild(makeSparkEmitter())
        addChild(makeDustEmitter())
    }

    private func makeGlowEmitter() -> SKEmitterNode {
        let emitter = SKEmitterNode()
        emitter.particleTexture = SKTexture(
            image: circleImage(color: UIColor.white.withAlphaComponent(0.9), diameter: 18))
        emitter.particleBirthRate = 26
        emitter.numParticlesToEmit = 120
        emitter.particleLifetime = 1.6
        emitter.particleLifetimeRange = 0.5
        emitter.particleScale = 0.35
        emitter.particleScaleRange = 0.22
        emitter.particleAlpha = 0.85
        emitter.particleAlphaSpeed = -0.55
        emitter.emissionAngleRange = .pi * 2
        emitter.particleSpeed = 120
        emitter.particleSpeedRange = 90
        emitter.particlePosition = CGPoint(x: size.width / 2, y: size.height / 2 + 10)
        emitter.particleColorBlendFactor = 1
        return emitter
    }

    private func makeSparkEmitter() -> SKEmitterNode {
        let emitter = SKEmitterNode()
        emitter.particleTexture = SKTexture(image: sparkleImage())
        emitter.particleBirthRate = 18
        emitter.numParticlesToEmit = 80
        emitter.particleLifetime = 1.3
        emitter.particleLifetimeRange = 0.4
        emitter.particleScale = 0.42
        emitter.particleScaleRange = 0.18
        emitter.particleAlpha = 1
        emitter.particleAlphaSpeed = -0.75
        emitter.emissionAngleRange = .pi * 2
        emitter.particleSpeed = 190
        emitter.particleSpeedRange = 110
        emitter.particlePosition = CGPoint(x: size.width / 2, y: size.height / 2 + 4)
        emitter.particleRotationRange = .pi * 2
        emitter.particleColorBlendFactor = 1
        return emitter
    }

    private func makeDustEmitter() -> SKEmitterNode {
        let emitter = SKEmitterNode()
        emitter.particleTexture = SKTexture(
            image: circleImage(
                color: UIColor(red: 1, green: 0.86, blue: 0.74, alpha: 0.9), diameter: 10))
        emitter.particleBirthRate = 34
        emitter.numParticlesToEmit = 160
        emitter.particleLifetime = 1.9
        emitter.particleLifetimeRange = 0.7
        emitter.particleScale = 0.28
        emitter.particleScaleRange = 0.16
        emitter.particleAlpha = 0.72
        emitter.particleAlphaSpeed = -0.45
        emitter.emissionAngleRange = .pi * 2
        emitter.particleSpeed = 80
        emitter.particleSpeedRange = 60
        emitter.particlePosition = CGPoint(x: size.width / 2, y: size.height / 2)
        emitter.particleColorBlendFactor = 1
        return emitter
    }

    private func circleImage(color: UIColor, diameter: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: diameter, height: diameter))
        return renderer.image { context in
            color.setFill()
            context.cgContext.fillEllipse(
                in: CGRect(origin: .zero, size: CGSize(width: diameter, height: diameter)))
        }
    }

    private func sparkleImage() -> UIImage {
        let size = CGSize(width: 26, height: 26)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let cg = context.cgContext
            cg.translateBy(x: size.width / 2, y: size.height / 2)

            let path = UIBezierPath()
            path.move(to: CGPoint(x: 0, y: -11))
            path.addLine(to: CGPoint(x: 3.6, y: -3.6))
            path.addLine(to: CGPoint(x: 11, y: 0))
            path.addLine(to: CGPoint(x: 3.6, y: 3.6))
            path.addLine(to: CGPoint(x: 0, y: 11))
            path.addLine(to: CGPoint(x: -3.6, y: 3.6))
            path.addLine(to: CGPoint(x: -11, y: 0))
            path.addLine(to: CGPoint(x: -3.6, y: -3.6))
            path.close()

            UIColor.white.setFill()
            path.fill()
        }
    }
}

private struct CapsuleMetaGrid: View {
    let capsule: TimeCapsule

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CapsuleMetaRow(
                label: "Created",
                value: capsule.creationDate.formatted(date: .abbreviated, time: .shortened)
            )
            CapsuleMetaRow(
                label: "Opens",
                value: capsule.unlockDate.formatted(date: .complete, time: .omitted)
            )

            if let locationSummary = capsule.locationSummary {
                CapsuleMetaRow(label: "Buried", value: locationSummary)
            }
        }
    }
}

private struct CapsuleMetaRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(label)
                .font(.system(.footnote, design: .rounded).weight(.bold))
                .foregroundStyle(EpochPalette.cocoa)
                .frame(width: 58, alignment: .leading)

            Text(value)
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(EpochPalette.ink)
        }
    }
}

private struct VoiceMemoRow: View {
    let index: Int
    let url: URL
    let isPlaying: Bool
    let isPaused: Bool
    let onTogglePlayback: () -> Void
    let onRestartPlayback: () -> Void

    private var isAvailable: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    private var title: String {
        "Voice Memo \(index + 1)"
    }

    private var subtitle: String {
        if !isAvailable {
            return "File unavailable on this device"
        }
        if isPlaying {
            return "Playing"
        }
        if isPaused {
            return "Paused"
        }
        return "Tap play to listen"
    }

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onTogglePlayback) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(isAvailable ? EpochPalette.rose : Color.gray)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!isAvailable)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(EpochPalette.ink)

                Text(subtitle)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa)

                Text(url.deletingPathExtension().lastPathComponent)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(EpochPalette.cocoa.opacity(0.9))
                    .lineLimit(1)
            }

            Spacer()

            Button("Restart", action: onRestartPlayback)
                .buttonStyle(EpochSecondaryButtonStyle())
                .disabled(!isAvailable)
        }
        .padding(16)
        .background(EpochPalette.cream.opacity(0.76))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
