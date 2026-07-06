import RealityKit
import UIKit

/// Builds the RealityKit entity that represents one curated memory in the AR
/// scene: textured cards for photos, notes, videos, and the "+N more" card,
/// and a glowing orb for audio. Every entity is named after its item, carries
/// collision + input target components so taps hit it, and billboards loosely
/// toward the camera.
@MainActor
enum ARMemoryCardFactory {
    /// Entities pre-built while the user is still placing/holding the
    /// capsule, so the open-time burst does no mesh, texture, or collision
    /// work. Keyed by entity name; `makeEntity` consumes matching entries.
    private static var entityCache: [String: ModelEntity] = [:]

    /// Pre-builds the entity for every item. Call once the curated items are
    /// known (idle time before the open).
    static func warmEntityCache(for items: [ARPreviewItem]) {
        for item in items where entityCache[item.entityName] == nil {
            entityCache[item.entityName] = buildEntity(for: item)
        }
    }

    static func clearEntityCache() {
        entityCache.removeAll()
    }

    static func makeEntity(for item: ARPreviewItem) -> ModelEntity {
        entityCache.removeValue(forKey: item.entityName) ?? buildEntity(for: item)
    }

    private static func buildEntity(for item: ARPreviewItem) -> ModelEntity {
        let entity: ModelEntity
        switch item.kind {
        case .audio:
            entity = makeAudioOrb()
        case .photo, .note, .video, .more:
            entity = makeCard(for: item)
        }

        entity.name = item.entityName
        entity.generateCollisionShapes(recursive: true)
        entity.components.set(InputTargetComponent())

        var billboard = BillboardComponent()
        billboard.blendFactor = 0.7
        entity.components.set(billboard)

        return entity
    }

    private static func makeCard(for item: ARPreviewItem) -> ModelEntity {
        let size = cardSize(for: item.kind)
        let mesh = MeshResource.generatePlane(width: size.x, height: size.y, cornerRadius: 0.006)

        let card = ModelEntity(mesh: mesh, materials: [frontMaterial(for: item)])

        // A plain back so the card reads as a physical object when the loose
        // billboarding lets its reverse side show.
        let back = ModelEntity(
            mesh: mesh,
            materials: [UnlitMaterial(color: UIColor(red: 0.93, green: 0.89, blue: 0.83, alpha: 1))]
        )
        back.name = "CardBack"
        back.orientation = simd_quatf(angle: .pi, axis: SIMD3<Float>(0, 1, 0))
        back.position = SIMD3<Float>(0, 0, -0.0005)
        card.addChild(back)

        return card
    }

    /// Plane size in meters. Polaroids are portrait and slightly taller;
    /// every other card is a small landscape panel.
    private static func cardSize(for kind: ARPreviewKind) -> SIMD2<Float> {
        switch kind {
        case .photo:
            return SIMD2<Float>(0.13, 0.155)
        case .note, .video, .more, .audio:
            return SIMD2<Float>(0.14, 0.10)
        }
    }

    private static func frontMaterial(for item: ARPreviewItem) -> UnlitMaterial {
        if let thumbnail = item.thumbnail,
            let texture = makeTexture(from: thumbnail, name: item.entityName)
        {
            return UnlitMaterial(texture: texture)
        }
        return UnlitMaterial(color: UIColor(red: 0.96, green: 0.90, blue: 0.78, alpha: 1))
    }

    /// A warm emissive core inside a translucent halo.
    private static func makeAudioOrb() -> ModelEntity {
        let warm = UIColor(red: 1.0, green: 0.78, blue: 0.42, alpha: 1)

        var coreMaterial = PhysicallyBasedMaterial()
        coreMaterial.baseColor = .init(tint: warm)
        coreMaterial.emissiveColor = .init(color: warm)
        coreMaterial.emissiveIntensity = 2.0
        coreMaterial.roughness = 0.4
        let orb = ModelEntity(
            mesh: .generateSphere(radius: 0.03),
            materials: [coreMaterial]
        )

        var haloMaterial = UnlitMaterial(
            color: UIColor(red: 1.0, green: 0.86, blue: 0.60, alpha: 1))
        haloMaterial.blending = .transparent(opacity: .init(floatLiteral: 0.22))
        let halo = ModelEntity(
            mesh: .generateSphere(radius: 0.045),
            materials: [haloMaterial]
        )
        halo.name = "OrbHalo"
        orb.addChild(halo)

        return orb
    }

    // `UnlitMaterial` samples these upright on device and Simulator alike.
    // (The earlier upside-down cards came from a since-removed CustomMaterial
    // surface shader, which samples with an inverted V axis unless the shader
    // flips UVs itself — a gotcha to remember if custom shaders ever return.)
    private static func makeTexture(from image: UIImage, name: String) -> TextureResource? {
        guard let cgImage = image.cgImage else { return nil }
        return try? TextureResource(
            image: cgImage,
            withName: name,
            options: .init(semantic: .color)
        )
    }
}
