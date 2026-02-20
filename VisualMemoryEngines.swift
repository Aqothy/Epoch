import CoreGraphics
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import UIKit
import Vision

actor VisualMemoryProcessor {
    static let shared = VisualMemoryProcessor()

    private let context = CIContext()

    func makePolaroidData(from imageData: Data) -> Data? {
        guard let sourceImage = normalizedCGImage(from: imageData) else { return nil }
        return jpegData(from: sourceImage, compressionQuality: 0.82)
    }

    func makeStickerData(from imageData: Data) -> Data? {
        guard let sourceImage = normalizedCGImage(from: imageData) else { return nil }

        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: sourceImage)

        do {
            try handler.perform([request])
            guard let observation = request.results?.first else { return nil }
            let instances = observation.allInstances
            guard !instances.isEmpty else { return nil }

            let maskedBuffer = try observation.generateMaskedImage(
                ofInstances: instances,
                from: handler,
                croppedToInstancesExtent: true
            )
            let ciImage = CIImage(cvPixelBuffer: maskedBuffer)
            guard let maskedImage = context.createCGImage(ciImage, from: ciImage.extent) else {
                return nil
            }

            return pngData(from: maskedImage)
        } catch {
            return nil
        }
    }

    private func normalizedCGImage(from data: Data) -> CGImage? {
        guard let image = UIImage(data: data) else { return nil }
        if image.imageOrientation == .up, let cgImage = image.cgImage {
            return cgImage
        }

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let normalizedImage = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return normalizedImage.cgImage
    }

    private func jpegData(from image: CGImage, compressionQuality: CGFloat) -> Data? {
        encodedData(
            from: image,
            as: .jpeg,
            properties: [
                kCGImageDestinationLossyCompressionQuality: compressionQuality
            ] as CFDictionary
        )
    }

    private func pngData(from image: CGImage) -> Data? {
        encodedData(from: image, as: .png)
    }

    private func encodedData(from image: CGImage, as type: UTType, properties: CFDictionary? = nil)
        -> Data?
    {
        let data = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(
                data,
                type.identifier as CFString,
                1,
                nil
            )
        else {
            return nil
        }

        CGImageDestinationAddImage(destination, image, properties)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
