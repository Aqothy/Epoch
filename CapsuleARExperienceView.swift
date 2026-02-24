import ARKit
import RealityKit
import SwiftUI
import UIKit

struct CapsuleARExperienceView: View {
    @Environment(\.dismiss) private var dismiss

    let capsule: TimeCapsule
    let isUnlocked: Bool
    let onCapsuleTapped: () -> Void

    @State private var hasPlacedCapsule = false
    @State private var isCompletingOpen = false
    @State private var statusMessage = "Tap a flat surface to place the capsule."
    @State private var holdProgress: Double = 0

    private var openPrompt: String {
        isUnlocked
            ? "Hold the capsule for 2 seconds to open it."
            : "Hold the capsule for a preview opening."
    }

    var body: some View {
        ZStack {
            if ARWorldTrackingConfiguration.isSupported {
                CapsuleARCameraView(
                    capsuleTitle: capsule.title,
                    coverImage: capsule.coverImage,
                    onPlacementStateChanged: { hasPlacedCapsule = $0 },
                    onStatusMessageChanged: { statusMessage = $0 },
                    onHoldProgressChanged: { holdProgress = $0 },
                    onCapsuleTapped: completeOpenFlow
                )
                .ignoresSafeArea()
            } else {
                CapsuleARUnsupportedView()
            }

            overlayContent
        }
        .background(.black)
        .statusBarHidden()
    }

    private var overlayContent: some View {
        VStack(spacing: 0) {
            topBar
            Spacer()
            if holdProgress > 0 {
                holdProgressRing
                    .padding(.bottom, 20)
                    .transition(.opacity)
            }
            instructionCard
        }
        .ignoresSafeArea(edges: .bottom)
        .animation(.easeInOut(duration: 0.2), value: holdProgress > 0)
    }

    private var holdProgressRing: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.25), lineWidth: 5)
            Circle()
                .trim(from: 0, to: holdProgress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.05), value: holdProgress)
        }
        .frame(width: 64, height: 64)
    }

    private var topBar: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(capsule.title)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)

                Text(isUnlocked ? "AR opening" : "AR preview")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(.white.opacity(0.78))
            }

            Spacer(minLength: 12)

            Button("Close") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.black.opacity(0.45))
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
    }

    private var instructionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(statusMessage)
                .font(.system(.body, design: .rounded).weight(.semibold))
                .foregroundStyle(.white)

            Text(hasPlacedCapsule ? openPrompt : "Move slowly so ARKit can lock onto the room.")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.white.opacity(0.78))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.black.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }

    private func completeOpenFlow() {
        guard !isCompletingOpen else { return }
        isCompletingOpen = true

        dismiss()

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            onCapsuleTapped()
        }
    }
}

private struct CapsuleARUnsupportedView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black, Color(red: 0.18, green: 0.12, blue: 0.1)],
                startPoint: .top,
                endPoint: .bottom
            )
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
    let onPlacementStateChanged: (Bool) -> Void
    let onStatusMessageChanged: (String) -> Void
    let onHoldProgressChanged: (Double) -> Void
    let onCapsuleTapped: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        context.coordinator.attach(to: arView)
        context.coordinator.configureSession()
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        uiView.session.pause()
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        private struct PlacedCapsuleEntities {
            let sceneEntity: Entity
            let interactiveRoot: ModelEntity
            let lidPivot: Entity?
        }

        var parent: CapsuleARCameraView

        private weak var arView: ARView?
        private weak var capsuleEntity: ModelEntity?
        private weak var lidPivotEntity: Entity?
        private var capsuleAnchor: AnchorEntity?
        private var capsuleBaseTransform: Transform?
        private var isOpeningCapsule = false
        private var openSequenceTask: Task<Void, Never>?
        private var holdFeedbackTask: Task<Void, Never>?
        private var holdingCapsule = false
        private var holdStartTime: Date?

        init(parent: CapsuleARCameraView) {
            self.parent = parent
        }

        @MainActor
        func attach(to arView: ARView) {
            self.arView = arView
            arView.session.delegate = self

            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            arView.addGestureRecognizer(tapGesture)

            let holdGesture = UILongPressGestureRecognizer(
                target: self, action: #selector(handleLongPress(_:)))
            holdGesture.minimumPressDuration = 0.05
            arView.addGestureRecognizer(holdGesture)
        }

        @MainActor
        func configureSession() {
            guard let arView else { return }

            let configuration = ARWorldTrackingConfiguration()
            configuration.planeDetection = [.horizontal]

            if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
                configuration.sceneReconstruction = .mesh
            }

            arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
            parent.onStatusMessageChanged("Tap a floor or table to place your capsule.")
            parent.onPlacementStateChanged(false)
        }

        @MainActor
        @objc
        private func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let arView else { return }
            guard !isOpeningCapsule else { return }

            let location = recognizer.location(in: arView)

            if let tappedEntity = arView.entity(at: location), entityBelongsToCapsule(tappedEntity)
            {
                playShakeAnimation()
                EpochHaptics.tap()
                return
            }

            placeOrMoveCapsule(at: location)
        }

        @MainActor
        @objc
        private func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
            guard let arView else { return }
            guard !isOpeningCapsule else { return }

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

        @MainActor
        private func startHoldFeedback() {
            holdFeedbackTask?.cancel()
            let start = Date()
            var lastHapticTime = Date.distantPast
            holdFeedbackTask = Task { @MainActor in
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

        @MainActor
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
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(60))
                capsuleEntity.move(
                    to: shakeB, relativeTo: parentEntity, duration: 0.06,
                    timingFunction: .easeInOut)
                try? await Task.sleep(for: .milliseconds(60))
                capsuleEntity.move(
                    to: base, relativeTo: parentEntity, duration: 0.06, timingFunction: .easeInOut)
            }
        }

        @MainActor
        private func placeOrMoveCapsule(at location: CGPoint) {
            guard let arView else { return }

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
            parent.onStatusMessageChanged("Hold the capsule for 2 seconds to open it.")
        }

        @MainActor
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

        @MainActor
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

        @MainActor
        private func playOpenSequence() {
            guard !isOpeningCapsule else { return }
            guard let capsuleEntity else { return }

            isOpeningCapsule = true
            parent.onStatusMessageChanged("Opening capsule...")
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
            openSequenceTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(650))
                self.parent.onCapsuleTapped()
            }
        }

        @MainActor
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

        @MainActor
        private func makeTextureResource(from image: UIImage, name: String) -> TextureResource? {
            guard let cgImage = normalizedImage(image)?.cgImage else { return nil }
            return try? TextureResource(
                image: cgImage,
                withName: name,
                options: .init(semantic: .color)
            )
        }

        @MainActor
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

        @MainActor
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

        @MainActor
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

            Task { @MainActor in
                self.parent.onStatusMessageChanged(message)
            }
        }
    }
}
