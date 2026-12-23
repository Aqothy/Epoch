import ARKit
import AVFoundation
import RealityKit
import SwiftUI
import UIKit

struct CapsuleARExperienceView: View {
    @Environment(\.dismiss) private var dismiss

    let capsule: TimeCapsule
    let isUnlocked: Bool
    let onCapsuleTapped: () -> Void

    private var canvasPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    @State private var hasPlacedCapsule = false
    @State private var statusMessage = "Tap a flat surface to place the capsule."
    @State private var holdProgress: Double = 0
    @State private var selectedItem: ARPreviewItem?
    @State private var mode: ARExperienceMode = .exploration
    @State private var hasOpenedCapsule = false
    @State private var curatedItems: [ARPreviewItem]?
    @State private var stickerImages: [UIImage] = []
    @State private var coverImage: UIImage?
    @State private var cameraAccess: Bool?

    private var openPrompt: String {
        if hasOpenedCapsule {
            return "Walk around them — get closer, look behind you."
        }
        return isUnlocked
            ? "Press and hold it for a couple of seconds. You can also tap another spot to move it."
            : "Press and hold it for a quick peek. Tap another spot to move it."
    }

    private var skipARAction: (() -> Void)? {
        guard isUnlocked, !hasOpenedCapsule else { return nil }
        return skipAR
    }

    var body: some View {
        ZStack {
            if cameraAccess == nil, !canvasPreview {
                Color.black.ignoresSafeArea()
            } else if cameraAccess == false {
                CapsuleARCameraDeniedView()
            } else if ARWorldTrackingConfiguration.isSupported {
                CapsuleARCameraView(
                    capsuleTitle: capsule.displayTitle,
                    coverImage: coverImage,
                    selectedItem: selectedItem,
                    curatedItems: curatedItems,
                    stickerImages: stickerImages,
                    isUnlocked: isUnlocked,
                    isPagesModeActive: mode == .pages,
                    onPlacementStateChanged: { hasPlacedCapsule = $0 },
                    onStatusMessageChanged: { statusMessage = $0 },
                    onHoldProgressChanged: { holdProgress = $0 },
                    onCapsuleOpened: handleCapsuleOpened,
                    onPreviewCompleted: { dismiss() },
                    onItemSelected: { item in
                        withAnimation(.easeInOut(duration: 0.25)) {
                            selectedItem = item
                        }
                    },
                    onPagesRequested: { switchMode(to: .pages) },
                    canvasPreview: canvasPreview
                )
                .ignoresSafeArea()
            } else {
                CapsuleARUnsupportedView()
            }

            CapsuleARHeadsUpOverlay(
                capsuleTitle: capsule.displayTitle,
                statusMessage: statusMessage,
                guidanceMessage: hasPlacedCapsule
                    ? openPrompt : "Move slowly so ARKit can map the room.",
                holdProgress: holdProgress,
                showsInstructions: cameraAccess != false,
                onSkipAR: skipARAction,
                showsPagesButton: hasOpenedCapsule,
                showsExploreHints: hasOpenedCapsule,
                onViewPages: { switchMode(to: .pages) },
                onClose: { dismiss() }
            )

            if let selectedItem {
                ARMemoryDetailOverlay(item: selectedItem) {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        self.selectedItem = nil
                    }
                }
                .transition(.opacity)
            }

            if mode == .pages {
                CapsulePagesOverlay(
                    capsule: capsule,
                    onBackToAR: { switchMode(to: .exploration) },
                    onClose: { dismiss() }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(.black)
        .statusBarHidden()
        .task {
            if cameraAccess == nil {
                cameraAccess = await AVCaptureDevice.requestAccess(for: .video)
            }
            guard curatedItems == nil else { return }
            // Decode once up front; `capsule.coverImage` re-decodes on every
            // access, and body re-runs at ~20 Hz while the hold gesture
            // publishes progress.
            coverImage = capsule.coverImage
            stickerImages = capsule.stickerData.compactMap(UIImage.init(data:))
            curatedItems = await ARMemoryCurator.curate(from: capsule)
        }
    }

    private func switchMode(to newMode: ARExperienceMode) {
        withAnimation(.easeInOut(duration: 0.28)) {
            mode = newMode
        }
    }

    private func handleCapsuleOpened() {
        hasOpenedCapsule = true
        onCapsuleTapped()
    }

    /// Opens the capsule without the hold gesture, for anyone who can't or
    /// doesn't want to use the camera.
    private func skipAR() {
        // Reveal first: the presenting screen closes itself if the cover goes
        // away while the capsule is still unopened.
        onCapsuleTapped()
        dismiss()
    }
}

/// The HUD layered over the AR feed: title/close bar up top, the
/// hold-progress ring, and the status instruction card along the bottom.
private struct CapsuleARHeadsUpOverlay: View {
    let capsuleTitle: String
    let statusMessage: String
    let guidanceMessage: String
    let holdProgress: Double
    let showsInstructions: Bool
    let onSkipAR: (() -> Void)?
    let showsPagesButton: Bool
    let showsExploreHints: Bool
    let onViewPages: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            CapsuleARTopBar(
                capsuleTitle: capsuleTitle,
                showsPagesButton: showsPagesButton,
                onSkipAR: onSkipAR,
                onViewPages: onViewPages,
                onClose: onClose
            )
            Spacer()
            if holdProgress > 0 {
                CapsuleARHoldProgressRing(progress: holdProgress)
                    .padding(.bottom, 20)
                    .transition(.opacity)
            }
            if showsInstructions {
                CapsuleARInstructionCard(
                    statusMessage: statusMessage,
                    guidanceMessage: guidanceMessage,
                    showsPagesButton: showsPagesButton,
                    showsExploreHints: showsExploreHints,
                    onViewPages: onViewPages
                )
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .animation(.easeInOut(duration: 0.2), value: holdProgress > 0)
    }
}

private struct CapsuleARTopBar: View {
    let capsuleTitle: String
    let showsPagesButton: Bool
    let onSkipAR: (() -> Void)?
    let onViewPages: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(capsuleTitle)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(2)

            Spacer(minLength: 12)

            if showsPagesButton {
                Button("View as Pages", systemImage: "rectangle.grid.2x2", action: onViewPages)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderedProminent)
                    .tint(Color.black.opacity(0.45))
            }

            if let onSkipAR {
                Button("Skip AR", action: onSkipAR)
                    .buttonStyle(.borderedProminent)
                    .tint(Color.black.opacity(0.45))
            }

            Button("Close", action: onClose)
                .buttonStyle(.borderedProminent)
                .tint(Color.black.opacity(0.45))
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
    }
}

private struct CapsuleARHoldProgressRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.25), lineWidth: 5)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.05), value: progress)
        }
        .frame(width: 64, height: 64)
    }
}

private struct CapsuleARInstructionCard: View {
    let statusMessage: String
    let guidanceMessage: String
    let showsPagesButton: Bool
    let showsExploreHints: Bool
    let onViewPages: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(statusMessage)
                .font(.system(.body, design: .rounded).weight(.semibold))
                .foregroundStyle(.white)

            Text(guidanceMessage)
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.white.opacity(0.78))

            if showsExploreHints {
                HStack(spacing: 8) {
                    CapsuleARHintChip(systemImage: "hand.tap", text: "Tap to relive")
                    CapsuleARHintChip(systemImage: "hand.draw", text: "Drag to move")
                }
            }

            if showsPagesButton {
                Button("See everything", systemImage: "rectangle.grid.2x2", action: onViewPages)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .tint(Color.white.opacity(0.16))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.black.opacity(0.62))
        .clipShape(.rect(cornerRadius: 24))
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }
}

private struct CapsuleARHintChip: View {
    let systemImage: String
    let text: String

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.system(.caption, design: .rounded).weight(.semibold))
            .foregroundStyle(.white.opacity(0.92))
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.14), in: .capsule)
    }
}

private struct CapsuleARCameraDeniedView: View {
    var body: some View {
        ContentUnavailableView {
            Label("Camera Access Is Off", systemImage: "camera")
        } description: {
            Text("AR needs the camera to place your capsule in the room. Nothing it sees is saved.")
        } actions: {
            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                Link("Open Settings", destination: settingsURL)
                    .buttonStyle(.borderedProminent)
                    .tint(EpochPalette.rose)
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

private struct CapsuleARUnsupportedView: View {
    var body: some View {
        ZStack {
            EpochMeshBackground()
                .ignoresSafeArea()

            Color.black.opacity(0.26)
                .ignoresSafeArea()

            ContentUnavailableView(
                "AR Not Available",
                systemImage: "arkit",
                description: Text("This device cannot run the AR capsule experience.")
            )
            .foregroundStyle(.white)
            .padding(24)
        }
    }
}

private struct CapsuleARCameraView: UIViewRepresentable {
    let capsuleTitle: String
    let coverImage: UIImage?
    let selectedItem: ARPreviewItem?
    let curatedItems: [ARPreviewItem]?
    let stickerImages: [UIImage]
    let isUnlocked: Bool
    let isPagesModeActive: Bool
    let onPlacementStateChanged: (Bool) -> Void
    let onStatusMessageChanged: (String) -> Void
    let onHoldProgressChanged: (Double) -> Void
    let onCapsuleOpened: () -> Void
    let onPreviewCompleted: () -> Void
    let onItemSelected: (ARPreviewItem) -> Void
    let onPagesRequested: () -> Void
    let canvasPreview: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(
            frame: .zero, cameraMode: canvasPreview ? .nonAR : .ar,
            automaticallyConfigureSession: false)
        context.coordinator.attach(to: arView)
        context.coordinator.configureSession()
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.syncItemSelection()
        context.coordinator.syncPagesMode()
        context.coordinator.warmTexturesIfNeeded()
    }

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        coordinator.tearDown()
        uiView.session.pause()
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        private struct PlacedCapsuleEntities {
            let sceneEntity: Entity
            let interactiveRoot: ModelEntity
            let lidPivot: Entity?
        }

        /// The center of the opened capsule's mouth in the anchor's space:
        /// just above the body's top face, where the burst erupts from.
        private static let capsuleMouthPosition = SIMD3<Float>(0, 0.13, 0)

        var parent: CapsuleARCameraView

        private weak var arView: ARView?
        private weak var capsuleEntity: ModelEntity?
        private weak var lidPivotEntity: Entity?
        private var capsuleAnchor: AnchorEntity?
        private var capsuleBaseTransform: Transform?
        private var isOpeningCapsule = false
        private var hasOpenedCapsule = false
        private var hasWarmedTextures = false
        private var openSequenceTask: Task<Void, Never>?
        private var holdFeedbackTask: Task<Void, Never>?
        private var holdingCapsule = false
        private var holdStartTime: Date?
        private let burstChoreographer = ARBurstChoreographer()
        private var pendingFocusItemID: UUID?
        private var wasPagesModeActive = false
        private var pagesHideTask: Task<Void, Never>?
        /// The pre-open hold-to-open recognizer. Disabled once the capsule
        /// opens: recognizing on every touch, it would otherwise win UIKit's
        /// gesture exclusivity and block the drag pan from ever beginning.
        private weak var holdGesture: UILongPressGestureRecognizer?

        /// True while a floating memory is flying to the camera or its detail
        /// overlay is up; every other gesture stays inert until it ends.
        private var isInteractingWithMemory: Bool {
            parent.selectedItem != nil
                || burstChoreographer.focusedItem != nil
                || pendingFocusItemID != nil
        }

        init(parent: CapsuleARCameraView) {
            self.parent = parent
        }

        func attach(to arView: ARView) {
            self.arView = arView
            arView.session.delegate = self

            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            arView.addGestureRecognizer(tapGesture)

            let holdGesture = UILongPressGestureRecognizer(
                target: self, action: #selector(handleLongPress(_:)))
            holdGesture.minimumPressDuration = 0.05
            arView.addGestureRecognizer(holdGesture)
            self.holdGesture = holdGesture

            // Drives hold-free dragging of the floating memories once the
            // capsule is open. Pan only begins on movement, so plain taps
            // never reach it.
            let panGesture = UIPanGestureRecognizer(
                target: self, action: #selector(handlePan(_:)))
            arView.addGestureRecognizer(panGesture)
        }

        func configureSession() {
            guard let arView else { return }

            let configuration = ARWorldTrackingConfiguration()
            configuration.planeDetection = [.horizontal]

            if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
                configuration.sceneReconstruction = .mesh
            }

            arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])

            // `makeUIView` calls this in the middle of the SwiftUI view
            // update; publishing state synchronously from here is undefined
            // behavior ("Modifying state during view update"). Defer the
            // initial status to the next run-loop turn.
            Task {
                self.parent.onStatusMessageChanged("Tap a floor or table to place your capsule.")
                self.parent.onPlacementStateChanged(false)
            }
        }

        /// Stops everything the coordinator animates or plays; called when
        /// the AR cover is dismissed.
        func tearDown() {
            openSequenceTask?.cancel()
            holdFeedbackTask?.cancel()
            pagesHideTask?.cancel()
            burstChoreographer.clear()
            ARMemoryCardFactory.clearEntityCache()
        }

        /// Ends the fly-to-camera focus once SwiftUI clears the selected item
        /// (overlay dismissed). Called from `updateUIView`, so it must no-op
        /// while a focus flight is still in progress.
        func syncItemSelection() {
            guard parent.selectedItem == nil, pendingFocusItemID == nil else { return }
            burstChoreographer.endFocus()
        }

        /// Entering pages mode silences the orbs and — once the slide-up
        /// transition has covered the camera — hides the AR view so its
        /// rendering stops competing with the scrolling 2D layer. The
        /// session itself keeps running, so returning is instant.
        func syncPagesMode() {
            let isActive = parent.isPagesModeActive
            guard isActive != wasPagesModeActive else { return }
            wasPagesModeActive = isActive
            pagesHideTask?.cancel()

            if isActive {
                burstChoreographer.stopOrbAudio()
                pagesHideTask = Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled, self.parent.isPagesModeActive else { return }
                    self.arView?.isHidden = true
                }
            } else {
                arView?.isHidden = false
            }
        }

        /// Pre-builds the burst's entities as soon as curation delivers the
        /// items — long before the user finishes the two-second hold — so
        /// open time is pure animation.
        func warmTexturesIfNeeded() {
            guard !hasWarmedTextures, let items = parent.curatedItems else { return }
            hasWarmedTextures = true
            ARMemoryCardFactory.warmEntityCache(for: items)
        }

        @objc
        private func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let arView else { return }
            guard !isOpeningCapsule, !isInteractingWithMemory, !parent.isPagesModeActive else {
                return
            }

            // A zoomed sticker goes home on the next tap, wherever it lands.
            if burstChoreographer.hasFocusedSticker {
                EpochHaptics.tap()
                burstChoreographer.endStickerFocus()
                return
            }

            let location = recognizer.location(in: arView)
            let tappedEntity = arView.entity(at: location)

            if let tappedEntity, let item = burstChoreographer.previewItem(containing: tappedEntity) {
                handleMemoryTap(item)
                return
            }

            if let tappedEntity,
                burstChoreographer.focusSticker(
                    containing: tappedEntity, cameraTransform: arView.cameraTransform)
            {
                EpochHaptics.tap()
                return
            }

            if let tappedEntity, entityBelongsToCapsule(tappedEntity) {
                if !hasOpenedCapsule {
                    playShakeAnimation()
                    EpochHaptics.tap()
                }
                return
            }

            placeOrMoveCapsule(at: location)
        }

        /// Flies the tapped memory toward the camera, then hands it to SwiftUI
        /// for the detail overlay.
        private func handleMemoryTap(_ item: ARPreviewItem) {
            guard let arView else { return }

            // The "+N more" card switches to pages mode instead of
            // presenting a detail overlay.
            guard item.kind != .more else {
                EpochHaptics.tap()
                parent.onPagesRequested()
                return
            }

            // Orbs toggle their audio in place — no flight, no overlay.
            guard item.kind != .audio else {
                EpochHaptics.tap()
                burstChoreographer.toggleOrbAudio(for: item)
                return
            }

            EpochHaptics.tap()
            pendingFocusItemID = item.id
            Task {
                let focused = await burstChoreographer.focus(
                    on: item,
                    cameraTransform: arView.cameraTransform
                )
                pendingFocusItemID = nil
                if focused {
                    parent.onItemSelected(item)
                }
            }
        }

        @objc
        private func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
            guard let arView else { return }
            guard
                !isOpeningCapsule, !hasOpenedCapsule, !isInteractingWithMemory,
                !parent.isPagesModeActive
            else { return }

            let location = recognizer.location(in: arView)

            switch recognizer.state {
            case .began:
                if let tappedEntity = arView.entity(at: location),
                    entityBelongsToCapsule(tappedEntity)
                {
                    holdingCapsule = true
                    holdStartTime = Date()
                    startHoldFeedback()
                } else {
                    holdingCapsule = false
                }
            case .ended:
                if holdingCapsule {
                    holdingCapsule = false
                    let elapsed = holdStartTime.map { Date().timeIntervalSince($0) } ?? 0
                    holdStartTime = nil
                    holdFeedbackTask?.cancel()
                    holdFeedbackTask = nil
                    parent.onHoldProgressChanged(0)
                    if elapsed < 2.0 {
                        playShakeAnimation()
                    }
                } else {
                    placeOrMoveCapsule(at: location)
                }
            case .cancelled, .failed:
                holdingCapsule = false
                holdStartTime = nil
                holdFeedbackTask?.cancel()
                holdFeedbackTask = nil
                parent.onHoldProgressChanged(0)
            default:
                break
            }
        }

        /// Dragging a floating memory carries it around the scene; releasing
        /// drops it where it is. The pan begins only once the finger moves,
        /// so taps (bring-forward) are untouched.
        @objc
        private func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let arView, hasOpenedCapsule else { return }
            guard
                !isOpeningCapsule, !isInteractingWithMemory, !parent.isPagesModeActive,
                !burstChoreographer.hasFocusedSticker
            else { return }

            let location = recognizer.location(in: arView)

            switch recognizer.state {
            case .began:
                if let tappedEntity = arView.entity(at: location),
                    burstChoreographer.beginDrag(
                        containing: tappedEntity,
                        cameraPosition: arView.cameraTransform.translation)
                {
                    EpochHaptics.tap()
                }
            case .changed:
                if let ray = arView.ray(through: location) {
                    burstChoreographer.updateDrag(
                        rayOrigin: ray.origin, rayDirection: ray.direction)
                }
            case .ended, .cancelled, .failed:
                burstChoreographer.endDrag()
            default:
                break
            }
        }

        private func startHoldFeedback() {
            holdFeedbackTask?.cancel()
            let start = Date()
            var lastHapticTime = Date.distantPast
            holdFeedbackTask = Task {
                while !Task.isCancelled {
                    let elapsed = Date().timeIntervalSince(start)
                    let progress = min(elapsed / 2.0, 1.0)
                    parent.onHoldProgressChanged(progress)

                    if Date().timeIntervalSince(lastHapticTime) >= 0.35 {
                        EpochHaptics.tap()
                        playShakeAnimation()
                        lastHapticTime = Date()
                    }

                    if elapsed >= 2.0 {
                        playOpenSequence()
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(50))
                }
            }
        }

        private func playShakeAnimation() {
            guard let capsuleEntity, let base = capsuleBaseTransform else { return }
            let parentEntity = capsuleEntity.parent

            var shakeA = base
            shakeA.rotation =
                simd_quatf(angle: 0.08, axis: SIMD3<Float>(0, 1, 0)) * base.rotation

            var shakeB = base
            shakeB.rotation =
                simd_quatf(angle: -0.08, axis: SIMD3<Float>(0, 1, 0)) * base.rotation

            capsuleEntity.move(
                to: shakeA, relativeTo: parentEntity, duration: 0.06, timingFunction: .easeInOut)
            Task {
                try? await Task.sleep(for: .milliseconds(60))
                capsuleEntity.move(
                    to: shakeB, relativeTo: parentEntity, duration: 0.06,
                    timingFunction: .easeInOut)
                try? await Task.sleep(for: .milliseconds(60))
                capsuleEntity.move(
                    to: base, relativeTo: parentEntity, duration: 0.06, timingFunction: .easeInOut)
            }
        }

        private func placeOrMoveCapsule(at location: CGPoint) {
            guard let arView else { return }

            // Once the capsule is open its burst is anchored to this spot;
            // re-placing would orphan the floating memories.
            guard !hasOpenedCapsule else {
                parent.onStatusMessageChanged(
                    "The capsule is open — tap a memory, or view as pages.")
                return
            }

            guard
                let raycastResult = arView.raycast(
                    from: location,
                    allowing: .estimatedPlane,
                    alignment: .horizontal
                ).first
            else {
                parent.onStatusMessageChanged(
                    "No surface found yet. Try a better-lit floor or table.")
                return
            }

            guard let placedCapsule = makePlacedCapsuleEntities() else { return }

            capsuleAnchor?.removeFromParent()

            let anchor = AnchorEntity(raycastResult: raycastResult)
            anchor.addChild(placedCapsule.sceneEntity)
            arView.scene.addAnchor(anchor)

            capsuleAnchor = anchor
            capsuleEntity = placedCapsule.interactiveRoot
            capsuleBaseTransform = placedCapsule.interactiveRoot.transform
            lidPivotEntity = placedCapsule.lidPivot
            isOpeningCapsule = false

            parent.onPlacementStateChanged(true)
            parent.onStatusMessageChanged("Hold the capsule to open it.")
        }

        private func makePlacedCapsuleEntities() -> PlacedCapsuleEntities? {
            let baseMaterial = SimpleMaterial(
                color: UIColor(red: 0.82, green: 0.64, blue: 0.46, alpha: 1), isMetallic: false)
            let lidMaterial = SimpleMaterial(
                color: UIColor(red: 0.91, green: 0.76, blue: 0.58, alpha: 1), isMetallic: false)

            let body = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.22, 0.12, 0.18)),
                materials: [baseMaterial]
            )
            body.name = "CapsuleRoot"
            body.position = SIMD3<Float>(0, 0.06, 0)

            let lidPivot = Entity()
            lidPivot.name = "LidPivot"
            lidPivot.position = SIMD3<Float>(0, 0.06, -0.09)

            let lid = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(0.24, 0.024, 0.2)),
                materials: [lidMaterial]
            )
            lid.name = "Lid"
            lid.position = SIMD3<Float>(0, 0.012, 0.10)

            if let coverPanel = makeCoverPanel() {
                lid.addChild(coverPanel)
            }

            lidPivot.addChild(lid)
            body.addChild(lidPivot)
            body.generateCollisionShapes(recursive: true)
            body.components.set(InputTargetComponent())

            return PlacedCapsuleEntities(
                sceneEntity: body,
                interactiveRoot: body,
                lidPivot: lidPivot
            )
        }

        private func makeCoverPanel() -> Entity? {
            guard
                let lidArtwork = makeLidArtworkImage(),
                let texture = makeTextureResource(
                    from: lidArtwork, name: "\(parent.capsuleTitle)-cover")
            else {
                return nil
            }

            let material = UnlitMaterial(texture: texture)
            let panel = ModelEntity(
                mesh: .generatePlane(width: 0.228, depth: 0.188, cornerRadius: 0.01),
                materials: [material]
            )
            panel.name = "CoverPanel"
            panel.position = SIMD3<Float>(0, 0.013, 0)
            return panel
        }

        private func playOpenSequence() {
            guard !isOpeningCapsule else { return }
            guard let capsuleEntity else { return }

            isOpeningCapsule = true
            parent.onHoldProgressChanged(0)
            parent.onStatusMessageChanged("Opening capsule…")
            EpochHaptics.emphasis()

            if let lidPivotEntity {
                var targetTransform = lidPivotEntity.transform
                targetTransform.rotation = simd_quatf(
                    angle: -.pi * 0.92,
                    axis: SIMD3<Float>(1, 0, 0)
                )
                lidPivotEntity.move(
                    to: targetTransform,
                    relativeTo: capsuleEntity,
                    duration: 0.55,
                    timingFunction: .easeInOut
                )
            }

            openSequenceTask?.cancel()
            openSequenceTask = Task {
                try? await Task.sleep(for: .milliseconds(650))
                guard !Task.isCancelled else { return }

                if self.parent.isUnlocked {
                    await self.playMemoryBurst()
                } else {
                    // Locked preview: the lid closes the show — hand control
                    // back so the cover dismisses like it always has.
                    self.parent.onPreviewCompleted()
                }
            }
        }

        /// Bursts the curated memories out of the open capsule, then unlocks
        /// exploration: memory taps, the pages toggle, and the "mark opened"
        /// callback — without ever dismissing the AR cover.
        private func playMemoryBurst() async {
            guard let arView, let anchor = capsuleAnchor else { return }

            guard let items = await waitForCuratedItems() else { return }
            let cameraPosition = anchor.convert(
                position: arView.cameraTransform.translation, from: nil)

            burstChoreographer.playBurst(
                items: items,
                stickerImages: parent.stickerImages,
                in: ARBurstChoreographer.SceneContext(
                    container: anchor,
                    mouthPosition: Self.capsuleMouthPosition,
                    cameraPosition: cameraPosition
                )
            )

            // Give every card time to launch (staggered) and settle before
            // exploration begins.
            try? await Task.sleep(
                for: burstChoreographer.settleDelay(forItemCount: items.count))
            guard !Task.isCancelled else { return }

            hasOpenedCapsule = true
            isOpeningCapsule = false
            holdGesture?.isEnabled = false
            parent.onStatusMessageChanged(
                items.isEmpty
                    ? "This capsule has no memories to float — view it as pages."
                    : "Your memories are floating all around you."
            )
            parent.onCapsuleOpened()
        }

        /// The curation runs async at cover appear; by the time a user has
        /// placed the capsule and held it for two seconds it is almost always
        /// done. If it is still preparing after a short grace period, keep the
        /// capsule open in a loading state instead of falsely completing with
        /// no memories.
        private func waitForCuratedItems() async -> [ARPreviewItem]? {
            let loadingMessageDeadline = ContinuousClock.now + .seconds(4)
            var hasShownLoadingMessage = false

            while parent.curatedItems == nil {
                if !hasShownLoadingMessage, ContinuousClock.now >= loadingMessageDeadline {
                    hasShownLoadingMessage = true
                    parent.onStatusMessageChanged("Preparing your memories…")
                }

                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { return nil }
            }

            return parent.curatedItems
        }

        private func makeLidArtworkImage() -> UIImage? {
            let targetSize = CGSize(width: 1200, height: 960)
            let renderer = UIGraphicsImageRenderer(size: targetSize)
            let sourceImage = normalizedImage(parent.coverImage)

            return renderer.image { context in
                let fullRect = CGRect(origin: .zero, size: targetSize)
                UIColor(red: 0.92, green: 0.78, blue: 0.64, alpha: 1).setFill()
                context.fill(fullRect)

                if let sourceImage {
                    let drawRect = aspectFitRect(
                        for: sourceImage.size,
                        in: fullRect.insetBy(dx: 28, dy: 28)
                    )
                    sourceImage.draw(in: drawRect)
                } else {
                    let gradientColors =
                        [
                            UIColor(red: 0.44, green: 0.24, blue: 0.18, alpha: 1).cgColor,
                            UIColor(red: 0.77, green: 0.57, blue: 0.39, alpha: 1).cgColor,
                        ] as CFArray
                    let colorSpace = CGColorSpaceCreateDeviceRGB()
                    guard
                        let gradient = CGGradient(
                            colorsSpace: colorSpace,
                            colors: gradientColors,
                            locations: [0, 1]
                        )
                    else {
                        return
                    }

                    context.cgContext.drawLinearGradient(
                        gradient,
                        start: CGPoint(x: 0, y: 0),
                        end: CGPoint(x: targetSize.width, y: targetSize.height),
                        options: []
                    )
                }
            }
        }

        private func makeTextureResource(from image: UIImage, name: String) -> TextureResource? {
            guard let cgImage = normalizedImage(image)?.cgImage else { return nil }
            return try? TextureResource(
                image: cgImage,
                withName: name,
                options: .init(semantic: .color)
            )
        }

        private func normalizedImage(_ image: UIImage?) -> UIImage? {
            guard let image else { return nil }
            if image.imageOrientation == .up {
                return image
            }

            let renderer = UIGraphicsImageRenderer(size: image.size)
            return renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: image.size))
            }
        }

        private func aspectFitRect(for imageSize: CGSize, in bounds: CGRect) -> CGRect {
            guard imageSize.width > 0, imageSize.height > 0 else { return bounds }

            let scale = min(bounds.width / imageSize.width, bounds.height / imageSize.height)
            let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
            return CGRect(
                x: bounds.midX - (size.width / 2),
                y: bounds.midY - (size.height / 2),
                width: size.width,
                height: size.height
            )
        }

        private func entityBelongsToCapsule(_ entity: Entity) -> Bool {
            guard let capsuleEntity else { return false }

            var currentEntity: Entity? = entity
            while let entity = currentEntity {
                if entity == capsuleEntity {
                    return true
                }
                currentEntity = entity.parent
            }

            return false
        }

        func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
            guard !isOpeningCapsule else { return }

            let message: String

            switch camera.trackingState {
            case .normal:
                if capsuleAnchor == nil {
                    message = "Tap a floor or table to place your capsule."
                } else {
                    return
                }
            case .limited(.initializing):
                message = "AR is warming up. Point the camera around the room."
            case .limited(.excessiveMotion):
                message = "Move the phone more slowly so tracking can recover."
            case .limited(.insufficientFeatures):
                message = "Aim at a textured surface with better lighting."
            case .limited(.relocalizing):
                message = "AR is trying to find the room again."
            case .notAvailable:
                message = "AR tracking is unavailable right now."
            @unknown default:
                message = "AR tracking changed. Try scanning the room again."
            }

            parent.onStatusMessageChanged(message)
        }
    }
}
