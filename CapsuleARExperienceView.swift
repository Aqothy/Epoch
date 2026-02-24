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
    @State private var statusMessage = "Tap a floor or table to place your capsule."

    private var openPrompt: String {
        isUnlocked ? "Tap the capsule to open it." : "Tap the capsule to preview the opening."
    }

    var body: some View {
        ZStack {
            if ARWorldTrackingConfiguration.isSupported {
                CapsuleARCameraView(
                    capsuleTitle: capsule.title,
                    coverImage: capsule.coverImage,
                    onPlacementStateChanged: { hasPlacedCapsule = $0 },
                    onStatusMessageChanged: { statusMessage = $0 },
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
            instructionCard
        }
        .ignoresSafeArea(edges: .bottom)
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
            let seal: Entity?
        }

        var parent: CapsuleARCameraView

        private weak var arView: ARView?
        private weak var capsuleEntity: ModelEntity?
        private weak var lidPivotEntity: Entity?
        private weak var sealEntity: Entity?
        private var capsuleAnchor: AnchorEntity?
        private var isOpeningCapsule = false
        private var openSequenceTask: Task<Void, Never>?

        init(parent: CapsuleARCameraView) {
            self.parent = parent
        }

        @MainActor
        func attach(to arView: ARView) {
            self.arView = arView
            arView.session.delegate = self

            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            arView.addGestureRecognizer(tapGesture)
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
                playOpenSequence()
                return
            }

            placeOrMoveCapsule(at: location)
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
            lidPivotEntity = placedCapsule.lidPivot
            sealEntity = placedCapsule.seal
            isOpeningCapsule = false

            parent.onPlacementStateChanged(true)
            parent.onStatusMessageChanged("Tap the capsule to open it.")
        }

        @MainActor
        private func makePlacedCapsuleEntities() -> PlacedCapsuleEntities? {
            let baseMaterial = SimpleMaterial(
                color: UIColor(red: 0.82, green: 0.64, blue: 0.46, alpha: 1), isMetallic: false)
            let lidMaterial = SimpleMaterial(
                color: UIColor(red: 0.91, green: 0.76, blue: 0.58, alpha: 1), isMetallic: false)
            let sealMaterial = SimpleMaterial(
                color: UIColor(red: 0.86, green: 0.34, blue: 0.32, alpha: 1), isMetallic: true)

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

            let seal = ModelEntity(
                mesh: .generateSphere(radius: 0.015),
                materials: [sealMaterial]
            )
            seal.name = "Seal"
            seal.position = SIMD3<Float>(0, 0.016, 0.092)

            if let coverPanel = makeCoverPanel() {
                lid.addChild(coverPanel)
            }

            lid.addChild(seal)
            lidPivot.addChild(lid)
            body.addChild(lidPivot)
            body.generateCollisionShapes(recursive: true)
            body.components.set(InputTargetComponent())

            return PlacedCapsuleEntities(
                sceneEntity: body,
                interactiveRoot: body,
                lidPivot: lidPivot,
                seal: seal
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

            if let sealEntity, let parentEntity = sealEntity.parent {
                var sealTransform = sealEntity.transform
                sealTransform.scale = SIMD3<Float>(repeating: 0.001)
                sealEntity.move(
                    to: sealTransform,
                    relativeTo: parentEntity,
                    duration: 0.18,
                    timingFunction: .easeIn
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
