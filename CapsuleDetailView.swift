import ARKit
import AVKit
import SwiftData
import SwiftUI
import UIKit

enum CapsuleDetailLaunchAction: Hashable {
    case none
    case openImmediately
    case forceOpenImmediately
}

struct CapsuleDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let capsule: TimeCapsule
    let launchAction: CapsuleDetailLaunchAction

    @State private var audioPlayback = AudioPlaybackController()
    @State private var isRevealed: Bool
    @State private var isPresentingARExperience = false
    @State private var bypassesUnlockRequirement = false
    @State private var shouldDismissAfterCancelledOpen = false

    private let stickerImages: [UIImage]
    private let coverImage: UIImage?
    private let polaroidMemories: [CapsulePolaroidMemory]
    private let videoMemories: [CapsuleVideoMemory]

    init(capsule: TimeCapsule, launchAction: CapsuleDetailLaunchAction = .none) {
        self.capsule = capsule
        self.launchAction = launchAction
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

            if isRevealed {
                revealBody
            } else {
                ProgressView("Opening capsule...")
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(EpochPalette.ink)
            }
        }
        .navigationTitle(capsule.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $isPresentingARExperience) {
            CapsuleARExperienceView(
                capsule: capsule,
                isUnlocked: bypassesUnlockRequirement || isDateUnlocked,
                onCapsuleTapped: handleCapsuleTapFromAR
            )
        }
        .onDisappear {
            audioPlayback.stopPlayback()
        }
        .onAppear {
            switch launchAction {
            case .none:
                if !isRevealed {
                    dismiss()
                }
            case .openImmediately:
                beginPrimaryOpenExperience()
            case .forceOpenImmediately:
                beginPrimaryOpenExperience(force: true)
            }
        }
        .onChange(of: isPresentingARExperience) { oldValue, newValue in
            guard oldValue, !newValue, shouldDismissAfterCancelledOpen else { return }

            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))

                guard shouldDismissAfterCancelledOpen, !isRevealed, !isPresentingARExperience else {
                    return
                }

                dismiss()
            }
        }
    }

    private var revealBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CapsuleRevealHero(
                    capsule: capsule,
                    coverImage: coverImage,
                    onReplayInAR: beginReplayExperience
                )
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 360), spacing: 20, alignment: .top)],
                    alignment: .center, spacing: 20
                ) {
                    if !capsule.resolvedAudioURLs.isEmpty {
                        EpochCard {
                            VStack(alignment: .leading, spacing: 14) {
                                EpochSectionHeader(
                                    eyebrow: "Voice Memos",
                                    title: "Messages from the past",
                                    detail:
                                        "Hit play to hear exactly how it sounded back then."
                                )

                                ForEach(capsule.resolvedAudioURLs.indices, id: \.self) { index in
                                    let url = capsule.resolvedAudioURLs[index]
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
                                    eyebrow: "Jotted Thoughts",
                                    title: "Notes you left behind",
                                    detail:
                                        "Everything you wanted your future self to remember."
                                )

                                ForEach(capsule.textNotes.indices, id: \.self) { index in
                                    let note = capsule.textNotes[index]
                                    StickyNoteCard(
                                        tint: index.isMultiple(of: 2)
                                            ? EpochPalette.cream : EpochPalette.peach.opacity(0.8)
                                    ) {
                                        VStack(alignment: .leading, spacing: 8) {
                                            Text(note)
                                                .font(
                                                    .system(
                                                        size: 18, weight: .medium, design: .serif)
                                                )
                                                .foregroundStyle(EpochPalette.ink.opacity(0.88))
                                                .frame(
                                                    maxWidth: .infinity, minHeight: 120,
                                                    alignment: .topLeading)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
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
                                    title: "Moments in motion",
                                    detail: "Watch the moment again."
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
                                    eyebrow: "Photos",
                                    title: "Frozen in time",
                                    detail: "Flip through the memories you saved."
                                )

                                ScrollView(.horizontal) {
                                    HStack(alignment: .top, spacing: 18) {
                                        ForEach(polaroidMemories) { memory in
                                            PolaroidFrame(
                                                image: memory.image,
                                                caption: memory.caption
                                            )
                                            .frame(width: 220)
                                        }
                                    }
                                    .padding(.vertical, 14)
                                    .padding(.horizontal, 16)
                                }
                                .scrollIndicators(.hidden)
                            }
                        }
                    }

                    if !stickerImages.isEmpty {
                        EpochCard {
                            VStack(alignment: .leading, spacing: 16) {
                                EpochSectionHeader(
                                    eyebrow: "Stickers & Scraps",
                                    title: "Extra details",
                                    detail:
                                        "The stickers and scraps you added to this memory."
                                )

                                ScrollView(.horizontal) {
                                    HStack(spacing: 14) {
                                        ForEach(stickerImages.indices, id: \.self) { index in
                                            let image = stickerImages[index]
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
                                                    index.isMultiple(of: 2)
                                                        ? .degrees(-6) : .degrees(6)
                                                )
                                                .shadow(
                                                    color: Color.black.opacity(0.08), radius: 12,
                                                    y: 8)
                                        }
                                    }
                                    .padding(.vertical, 8)
                                }
                                .scrollIndicators(.hidden)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 1200)
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)
        }
    }

    private func beginPrimaryOpenExperience(force: Bool = false) {
        guard !isRevealed, force || isDateUnlocked else { return }

        bypassesUnlockRequirement = force
        shouldDismissAfterCancelledOpen = launchAction != .none

        if isARSupported {
            isPresentingARExperience = true
        } else {
            revealCapsule()
        }
    }

    private func beginReplayExperience() {
        audioPlayback.stopPlayback()
        bypassesUnlockRequirement = true
        shouldDismissAfterCancelledOpen = false
        isPresentingARExperience = true
        EpochHaptics.tap()
    }

    private func handleCapsuleTapFromAR() {
        isPresentingARExperience = false

        guard bypassesUnlockRequirement || isDateUnlocked else { return }

        revealCapsule()
    }

    private func revealCapsule() {
        capsule.isOpened = true
        try? modelContext.save()
        shouldDismissAfterCancelledOpen = false
        bypassesUnlockRequirement = false
        withAnimation(.spring(response: 0.68, dampingFraction: 0.84)) {
            isRevealed = true
        }
        EpochHaptics.celebrate()
    }

}

private struct CapsuleVideoMemoryCard: View {
    let memory: CapsuleVideoMemory

    @State private var durationLabel = ""

    var body: some View {
        EpochVideoPlayer(
            url: memory.url, durationLabel: durationLabel.isEmpty ? nil : durationLabel
        )
        .task(id: memory.url) {
            let duration = await VideoMemorySupport.loadDuration(for: memory.url)
            durationLabel = VideoMemorySupport.formattedDuration(duration)
        }
    }
}

private struct CapsuleRevealHero: View {
    let capsule: TimeCapsule
    let coverImage: UIImage?
    let onReplayInAR: () -> Void

    @ViewBuilder
    private var coverArt: some View {
        if let coverImage {
            Image(uiImage: coverImage)
                .resizable()
                .scaledToFill()
        } else {
            EpochCoralMeshFill()
                .overlay {
                    EpochCapsuleArtwork()
                        .frame(width: 184, height: 184)
                        .shadow(color: .black.opacity(0.14), radius: 14, y: 8)
                }
        }
    }

    var body: some View {
        EpochCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                coverArt
                    .frame(maxWidth: .infinity)
                    .aspectRatio(VisionBoardDraft.coverAspectRatio, contentMode: .fit)
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: EpochMetrics.card, bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0, topTrailingRadius: EpochMetrics.card,
                            style: .continuous
                        )
                    )
                    .overlay(alignment: .topLeading) {
                        EpochStatusTag(kind: .opened, onLight: false)
                            .padding(16)
                    }

                VStack(alignment: .leading, spacing: 16) {
                    Text(capsule.displayTitle)
                        .font(.epochTitle)
                        .foregroundStyle(EpochPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    if !capsule.capsuleDescription.isEmpty {
                        Text(capsule.capsuleDescription)
                            .font(.epochBody)
                            .foregroundStyle(EpochPalette.cocoa)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Rectangle()
                        .fill(EpochPalette.peach.opacity(0.3))
                        .frame(height: 1)

                    CapsuleMetaGrid(capsule: capsule)

                    Button("Replay in AR", systemImage: "arkit", action: onReplayInAR)
                        .buttonStyle(EpochPrimaryButtonStyle())
                }
                .padding(22)
            }
        }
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
                        .fill(Color.clear)
                        .overlay {
                            EpochCoralMeshFill()
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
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
                        Text("Attached event")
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

private struct CapsuleMetaGrid: View {
    let capsule: TimeCapsule

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CapsuleMetaRow(
                icon: "calendar",
                label: "Created",
                value: capsule.creationDate.formatted(date: .abbreviated, time: .shortened)
            )
            CapsuleMetaRow(
                icon: "lock.open.fill",
                label: "Unlocked",
                value: capsule.unlockDate.formatted(date: .complete, time: .omitted)
            )

            if let locationSummary = capsule.locationSummary {
                CapsuleMetaRow(
                    icon: "mappin.and.ellipse",
                    label: "Buried",
                    value: locationSummary
                )
            }
        }
    }
}

private struct CapsuleMetaRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.epochFootnote.weight(.bold))
                .foregroundStyle(EpochPalette.rose)
                .frame(width: 22, alignment: .center)

            Text(label)
                .font(.epochFootnote.weight(.semibold))
                .foregroundStyle(EpochPalette.cocoa)
                .frame(width: 74, alignment: .leading)

            Text(value)
                .font(.epochFootnote)
                .foregroundStyle(EpochPalette.ink)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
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

#Preview("Capsule Detail") {
    let opened =
        EpochPreviewData.sampleCapsules().first { $0.isOpened }
        ?? EpochPreviewData.sampleCapsules()[0]
    return NavigationStack {
        CapsuleDetailView(capsule: opened, launchAction: .none)
    }
    .preferredColorScheme(.light)
}
