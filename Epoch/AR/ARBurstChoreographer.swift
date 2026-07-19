import RealityKit
import UIKit

@MainActor
final class ARBurstChoreographer {
    struct SceneContext {
        /// The entity spawned content is added to
        let container: Entity
        /// The center of the opened capsule's mouth, where everything
        /// launches from
        let mouthPosition: SIMD3<Float>
        /// The camera position at open time
        let cameraPosition: SIMD3<Float>
    }

    /// The entity currently pulled out of the burst for the detail overlay,
    /// with everything needed to send it home again.
    private struct FocusedMemory {
        let item: ARPreviewItem
        let entity: Entity
        let homePosition: SIMD3<Float>
        let idlePhase: Float
    }

    private static let goldenAngle: Float = 137.5 * .pi / 180
    /// Gap between successive card launches
    private static let launchStaggerMilliseconds = 105
    private static let launchStagger: Duration = .milliseconds(launchStaggerMilliseconds)
    private static let focusDistance: Float = 0.4
    private static let focusScale: Float = 1.6
    private static let focusFlightDuration: TimeInterval = 0.3

    private var burstRoot: Entity?
    /// In-flight animation follow-ups, so `clear()` can cancel them. Each
    /// task removes itself when it finishes — see `runAnimationTask`.
    private var animationTasks: [UUID: Task<Void, Never>] = [:]
    private var itemsByEntityName: [String: ARPreviewItem] = [:]
    private var focusedMemory: FocusedMemory?
    /// The orb currently playing (or loading) its memory aloud, if any. The
    /// controller arrives only once the audio file finishes loading.
    private var playingOrbEntityName: String?
    private var playingOrbController: RealityKit.AudioPlaybackController?

    /// The sticker currently zoomed toward the camera, with everything
    /// needed to send it home again.
    private struct FocusedSticker {
        let entity: Entity
        let homeTransform: Transform
        let idleBob: ARIdleBobComponent
    }
    private var focusedSticker: FocusedSticker?

    /// The entity being held and dragged around the scene
    private struct DraggedMemory {
        let entity: Entity
        let distanceFromCamera: Float
        let idlePhase: Float
    }
    private var draggedMemory: DraggedMemory?

    private static let stickerNamePrefix = "BurstSticker-"
    private static let stickerFocusDistance: Float = 0.3
    private static let stickerFocusScale: Float = 2.4

    /// The item currently flown out toward the camera, if any.
    var focusedItem: ARPreviewItem? {
        focusedMemory?.item
    }

    init() {
        Self.registerSceneSupport()
    }

    private static var hasRegisteredSceneSupport = false

    /// Registers the idle-motion component and system with RealityKit once
    /// per process, before any scene spawns burst content.
    private static func registerSceneSupport() {
        guard !hasRegisteredSceneSupport else { return }
        hasRegisteredSceneSupport = true
        ARIdleBobComponent.registerComponent()
        ARIdleBobSystem.registerSystem()
    }

    func playBurst(
        items: [ARPreviewItem],
        stickerImages: [UIImage],
        in context: SceneContext
    ) {
        clear()

        let root = Entity()
        root.name = "MemoryBurstRoot"
        context.container.addChild(root)
        burstRoot = root

        launchStickers(stickerImages, from: context.mouthPosition, in: root)
        launchItems(items, in: root, context: context)
    }

    /// How long after `playBurst` until the last card has launched, flown,
    /// and settled into idle, the earliest moment memory taps should be
    /// enabled (staggered launches + 500 ms flight + 150 ms settle + margin).
    func settleDelay(forItemCount count: Int) -> Duration {
        .milliseconds(Self.launchStaggerMilliseconds * count + 700)
    }

    /// Removes everything the burst spawned, stops orb audio, and cancels
    /// in-flight animation tasks.
    func clear() {
        for task in animationTasks.values {
            task.cancel()
        }
        animationTasks.removeAll()
        stopOrbAudio()
        burstRoot?.removeFromParent()
        burstRoot = nil
        itemsByEntityName.removeAll()
        focusedMemory = nil
        focusedSticker = nil
        draggedMemory = nil
    }

    /// Runs a short animation follow-up on the main actor, tracked so
    /// `clear()` can cancel it and self-removing on completion so long
    /// sessions don't accumulate finished tasks.
    private func runAnimationTask(_ body: @escaping @MainActor () async -> Void) {
        let id = UUID()
        animationTasks[id] = Task { @MainActor [weak self] in
            await body()
            self?.animationTasks.removeValue(forKey: id)
        }
    }

    var hasFocusedSticker: Bool {
        focusedSticker != nil
    }

    /// When the tapped entity is one of the tumbled-out stickers, flies it
    /// up close to the camera and returns `true`; returns `false` for
    /// anything else so the caller can keep resolving the tap. The caller
    /// releases it with `endStickerFocus()` on the next tap.
    func focusSticker(containing entity: Entity, cameraTransform: Transform) -> Bool {
        guard focusedSticker == nil, draggedMemory == nil else { return false }

        var currentEntity: Entity? = entity
        while let candidate = currentEntity {
            if candidate.name.hasPrefix(Self.stickerNamePrefix) {
                // Only once it has settled; the idle-bob component is the
                // marker that its launch flight is done. Still swallow the
                // tap, it did hit a sticker.
                if let idleBob = candidate.components[ARIdleBobComponent.self] {
                    beginStickerFocus(candidate, idleBob: idleBob, cameraTransform: cameraTransform)
                }
                return true
            }
            currentEntity = candidate.parent
        }
        return false
    }

    private func beginStickerFocus(
        _ sticker: Entity, idleBob: ARIdleBobComponent, cameraTransform: Transform
    ) {
        sticker.components.remove(ARIdleBobComponent.self)
        focusedSticker = FocusedSticker(
            entity: sticker,
            homeTransform: sticker.transform,
            idleBob: idleBob
        )

        let cameraForward = cameraTransform.rotation.act(SIMD3<Float>(0, 0, -1))
        var target = Transform()
        target.translation =
            cameraTransform.translation + cameraForward * Self.stickerFocusDistance
        // Face the camera squarely; the tumbled resting rotation reads as
        // clutter up close.
        target.rotation = cameraTransform.rotation
        target.scale = SIMD3<Float>(repeating: Self.stickerFocusScale)
        sticker.move(
            to: target,
            relativeTo: nil,
            duration: Self.focusFlightDuration,
            timingFunction: .easeInOut
        )
    }

    /// Sends the zoomed sticker back to its resting slot. Safe to call when
    /// nothing is focused.
    func endStickerFocus() {
        guard let focused = focusedSticker else { return }
        focusedSticker = nil

        focused.entity.move(
            to: focused.homeTransform,
            relativeTo: focused.entity.parent,
            duration: Self.focusFlightDuration,
            timingFunction: .easeInOut
        )

        runAnimationTask {
            try? await Task.sleep(for: .seconds(Self.focusFlightDuration))
            guard !Task.isCancelled else { return }
            // Re-attaching the captured component (elapsed time included)
            // resumes the idle motion exactly where it left off — no jump.
            focused.entity.components.set(focused.idleBob)
        }
    }

    /// Picks up the burst entity (card, orb, or sticker) under the touch so
    /// the user can carry it around. Returns `false` when nothing draggable
    /// was hit or another interaction is in progress.
    func beginDrag(containing entity: Entity, cameraPosition: SIMD3<Float>) -> Bool {
        guard draggedMemory == nil, focusedMemory == nil, focusedSticker == nil else {
            return false
        }
        guard let dragged = burstEntity(containing: entity),
            let idleBob = dragged.components[ARIdleBobComponent.self]
        else { return false }

        dragged.components.remove(ARIdleBobComponent.self)
        draggedMemory = DraggedMemory(
            entity: dragged,
            distanceFromCamera: simd_distance(dragged.position(relativeTo: nil), cameraPosition),
            idlePhase: idleBob.phase
        )

        // A small lift so the pickup is felt visually.
        var lifted = dragged.transform
        lifted.scale = SIMD3<Float>(repeating: 1.08)
        dragged.move(
            to: lifted, relativeTo: dragged.parent, duration: 0.1, timingFunction: .easeOut)
        return true
    }

    /// Moves the dragged entity along the touch ray, keeping its original
    /// distance from the camera.
    func updateDrag(rayOrigin: SIMD3<Float>, rayDirection: SIMD3<Float>) {
        guard let drag = draggedMemory else { return }
        let position = rayOrigin + simd_normalize(rayDirection) * drag.distanceFromCamera
        drag.entity.setPosition(position, relativeTo: nil)
    }

    /// Drops the dragged entity where it is and lets it idle there.
    func endDrag() {
        guard let drag = draggedMemory else { return }
        draggedMemory = nil

        var settled = drag.entity.transform
        settled.scale = .one
        drag.entity.move(
            to: settled, relativeTo: drag.entity.parent, duration: 0.15,
            timingFunction: .easeInOut)

        runAnimationTask {
            try? await Task.sleep(for: .milliseconds(160))
            guard !Task.isCancelled else { return }
            drag.entity.components.set(
                ARIdleBobComponent(basePosition: settled.translation, phase: drag.idlePhase)
            )
        }
    }

    /// The direct child of the burst root that owns the given (possibly
    /// nested) entity, when it is a memory card, orb, or sticker.
    private func burstEntity(containing entity: Entity) -> Entity? {
        var currentEntity: Entity? = entity
        while let candidate = currentEntity {
            if itemsByEntityName[candidate.name] != nil
                || candidate.name.hasPrefix(Self.stickerNamePrefix)
            {
                return candidate
            }
            currentEntity = candidate.parent
        }
        return nil
    }

    /// Starts the orb's memory if it was quiet, stops it if it was playing.
    /// Only one orb speaks at a time. Returns `true` when the orb is now
    /// playing.
    @discardableResult
    func toggleOrbAudio(for item: ARPreviewItem) -> Bool {
        if playingOrbEntityName == item.entityName {
            stopOrbAudio()
            return false
        }

        stopOrbAudio()

        guard
            let url = item.mediaURL,
            FileManager.default.fileExists(atPath: url.path),
            let root = burstRoot,
            let entity = root.findEntity(named: item.entityName)
        else { return false }

        // Claim the slot immediately so a second tap during loading stops
        // this orb instead of double-playing it.
        playingOrbEntityName = item.entityName

        runAnimationTask { [weak self] in
            guard let self else { return }
            guard
                let resource = try? await AudioFileResource(
                    contentsOf: url,
                    withName: "\(item.entityName)-\(UUID().uuidString)"
                )
            else { return }
            guard !Task.isCancelled, entity.scene != nil else { return }
            // The user may have tapped another orb while this one loaded.
            guard self.playingOrbEntityName == item.entityName else { return }

            let controller = entity.prepareAudio(resource)
            controller.completionHandler = { [weak self] in
                guard let self, self.playingOrbEntityName == item.entityName else { return }
                self.stopOrbAudio()
            }
            controller.play()
            self.playingOrbController = controller
        }
        return true
    }

    /// Silences whichever orb is playing. Safe to call when nothing is
    /// playing.
    func stopOrbAudio() {
        guard playingOrbEntityName != nil else { return }
        playingOrbEntityName = nil
        playingOrbController?.stop()
        playingOrbController = nil
    }

    /// Maps a tapped entity back to its preview item by walking up the parent
    /// chain until a registered burst entity is found.
    func previewItem(containing entity: Entity) -> ARPreviewItem? {
        var currentEntity: Entity? = entity
        while let entity = currentEntity {
            if let item = itemsByEntityName[entity.name] {
                return item
            }
            currentEntity = entity.parent
        }
        return nil
    }

    /// Flies the item's entity to a point in front of the camera, scaled up
    /// for reading, and returns once the flight lands so the caller can
    /// present its detail overlay. Returns `false` when the item can't take
    /// focus: something else already has it, or the entity hasn't settled
    /// into idle yet (idle-bob is the marker that its launch animation is
    /// done and its home slot is known).
    func focus(on item: ARPreviewItem, cameraTransform: Transform) async -> Bool {
        guard focusedMemory == nil, draggedMemory == nil,
            let root = burstRoot,
            let entity = root.findEntity(named: item.entityName),
            let idleBob = entity.components[ARIdleBobComponent.self]
        else { return false }

        entity.components.remove(ARIdleBobComponent.self)
        focusedMemory = FocusedMemory(
            item: item,
            entity: entity,
            homePosition: idleBob.basePosition,
            idlePhase: idleBob.phase
        )

        let cameraForward = cameraTransform.rotation.act(SIMD3<Float>(0, 0, -1))
        var target = Transform()
        target.translation = cameraTransform.translation + cameraForward * Self.focusDistance
        target.rotation = entity.orientation(relativeTo: nil)
        target.scale = SIMD3<Float>(repeating: Self.focusScale)
        entity.move(
            to: target,
            relativeTo: nil,
            duration: Self.focusFlightDuration,
            timingFunction: .easeInOut
        )

        try? await Task.sleep(for: .seconds(Self.focusFlightDuration))
        // The burst may have been cleared while the flight was in progress.
        return focusedMemory?.item.id == item.id
    }

    /// Sends the focused entity back to its idle slot and rejoins it to the
    /// bob system once it lands. Safe to call when nothing is focused.
    func endFocus() {
        guard let focused = focusedMemory else { return }
        focusedMemory = nil

        var home = Transform()
        home.translation = focused.homePosition
        home.scale = .one
        home.rotation = focused.entity.transform.rotation
        focused.entity.move(
            to: home,
            relativeTo: focused.entity.parent,
            duration: Self.focusFlightDuration,
            timingFunction: .easeInOut
        )

        runAnimationTask {
            try? await Task.sleep(for: .seconds(Self.focusFlightDuration))
            guard !Task.isCancelled else { return }
            focused.entity.components.set(
                ARIdleBobComponent(basePosition: focused.homePosition, phase: focused.idlePhase)
            )
        }
    }

    private func launchItems(_ items: [ARPreviewItem], in root: Entity, context: SceneContext) {
        guard !items.isEmpty else { return }

        for item in items {
            itemsByEntityName[item.entityName] = item
        }

        let targets = spiralTargets(count: items.count, context: context)
        let spawnPosition = context.mouthPosition - SIMD3<Float>(0, 0.03, 0)

        runAnimationTask {
            for (index, item) in items.enumerated() {
                guard !Task.isCancelled else { return }

                let entity = ARMemoryCardFactory.makeEntity(for: item)
                self.launch(
                    entity,
                    from: spawnPosition,
                    to: targets[index],
                    phase: Float(index) * 0.9,
                    in: root
                )
                EpochHaptics.tap()

                try? await Task.sleep(for: Self.launchStagger)
            }
        }
    }

    /// Launches one entity from inside the capsule to its spiral slot:
    /// ease-out flight with a slight overshoot, a short settle, then hand-off
    /// to the idle bob system.
    private func launch(
        _ entity: ModelEntity,
        from spawnPosition: SIMD3<Float>,
        to target: SIMD3<Float>,
        phase: Float,
        in root: Entity
    ) {
        entity.position = spawnPosition
        entity.scale = SIMD3<Float>(repeating: 0.01)
        root.addChild(entity)
        fadeIn(entity, duration: 0.3)

        let flightDirection = simd_normalize(target - spawnPosition)
        var overshoot = Transform()
        overshoot.translation = target + flightDirection * 0.04
        overshoot.scale = SIMD3<Float>(repeating: 1.06)

        var settled = Transform()
        settled.translation = target
        settled.scale = .one

        entity.move(to: overshoot, relativeTo: root, duration: 0.5, timingFunction: .easeOut)

        runAnimationTask {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            entity.move(to: settled, relativeTo: root, duration: 0.15, timingFunction: .easeInOut)

            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            entity.components.set(ARIdleBobComponent(basePosition: target, phase: phase))
        }
    }

    /// `move(to:)` only animates transforms, so the fade rides a
    /// `FromToByAction` bound to the opacity target. The component's base
    /// opacity stays 1 so the entity lands fully visible when the action
    /// completes and the property snaps back to its base value.
    private func fadeIn(_ entity: Entity, duration: TimeInterval) {
        entity.components.set(OpacityComponent(opacity: 1))

        let action = FromToByAction<Float>(from: 0, to: 1, timing: .easeOut, isAdditive: false)
        guard
            let animation = try? AnimationResource.makeActionAnimation(
                for: action,
                duration: duration,
                bindTarget: .opacity
            )
        else { return }

        entity.playAnimation(animation)
    }

    /// Golden-angle spiral slots around the capsule, biased toward the
    /// camera: the angles keep their golden-angle spread but are compressed
    /// into a 270° arc centered on the camera's azimuth. Kept close and low
    /// so the cluster reads as one intimate scene.
    private func spiralTargets(count: Int, context: SceneContext) -> [SIMD3<Float>] {
        let toCamera = context.cameraPosition - context.mouthPosition
        let cameraAzimuth = atan2(toCamera.x, toCamera.z)

        return (0..<count).map { index in
            let unwrapped = Float(index) * Self.goldenAngle
            let spread = unwrapped.truncatingRemainder(dividingBy: 2 * .pi) / (2 * .pi)
            let angle = cameraAzimuth + (spread - 0.5) * (1.5 * .pi)
            let radius = 0.26 + 0.14 * fraction(Float(index) * 0.618_033_9887)
            let height = 0.12 + 0.20 * fraction(Float(index) * 0.381_966_0113 + 0.13)

            return context.mouthPosition
                + SIMD3<Float>(radius * sin(angle), height, radius * cos(angle))
        }
    }

    private func fraction(_ value: Float) -> Float {
        value - value.rounded(.down)
    }

    /// A few sticker planes tumble out with the burst as decoration. They
    /// carry no payload, but tapping one zooms it up close (see
    /// `focusSticker(containing:)`).
    private func launchStickers(_ images: [UIImage], from mouth: SIMD3<Float>, in root: Entity) {
        let tumbleAxes: [SIMD3<Float>] = [
            SIMD3<Float>(0.8, 0.4, 0.2),
            SIMD3<Float>(0.2, 0.9, 0.5),
            SIMD3<Float>(0.5, 0.3, 0.9),
        ]

        for (index, image) in images.prefix(3).enumerated() {
            guard let sticker = makeStickerEntity(image: image, index: index) else { continue }
            sticker.position = mouth
            sticker.scale = SIMD3<Float>(repeating: 0.01)
            root.addChild(sticker)
            fadeIn(sticker, duration: 0.25)

            let azimuth = Float.random(in: 0..<(2 * .pi))
            let radius = Float.random(in: 0.14...0.24)
            let target =
                mouth
                + SIMD3<Float>(
                    radius * sin(azimuth),
                    Float.random(in: 0.05...0.16),
                    radius * cos(azimuth)
                )

            var transform = Transform()
            transform.translation = target
            transform.scale = .one
            transform.rotation = simd_quatf(
                angle: Float.random(in: 1.2...2.6) * (Bool.random() ? 1 : -1),
                axis: simd_normalize(tumbleAxes[index % tumbleAxes.count])
            )
            sticker.move(to: transform, relativeTo: root, duration: 0.8, timingFunction: .easeOut)

            runAnimationTask {
                try? await Task.sleep(for: .milliseconds(800))
                guard !Task.isCancelled else { return }
                sticker.components.set(
                    ARIdleBobComponent(basePosition: target, phase: Float(index) * 2.1)
                )
            }
        }
    }

    private func makeStickerEntity(image: UIImage, index: Int) -> ModelEntity? {
        guard let cgImage = downsampledStickerImage(image).cgImage,
            let texture = try? TextureResource(
                image: cgImage,
                withName: "BurstSticker-\(index)",
                options: .init(semantic: .color)
            )
        else { return nil }

        var material = UnlitMaterial(texture: texture)
        material.blending = .transparent(opacity: .init(floatLiteral: 1))

        let sticker = ModelEntity(
            mesh: .generatePlane(width: 0.085, height: 0.085),
            materials: [material]
        )
        sticker.name = "\(Self.stickerNamePrefix)\(index)"
        sticker.generateCollisionShapes(recursive: true)
        sticker.components.set(InputTargetComponent())
        return sticker
    }

    private func downsampledStickerImage(_ image: UIImage) -> UIImage {
        let maxSide: CGFloat = 256
        let longestSide = max(image.size.width, image.size.height)
        guard longestSide > maxSide else { return image }

        let scale = maxSide / longestSide
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1

        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

}
