import CoreGraphics
import CoreImage
import ImageIO
import UIKit
import UniformTypeIdentifiers
import Vision

actor VisualMemoryProcessor {
    static let shared = VisualMemoryProcessor()

    private let context = CIContext()
    private let photoMaxPixelSize = 1_600
    private let stickerMaxPixelSize = 1_024

    func makePhotoData(from imageData: Data) -> Data? {
        guard let sourceImage = downsampledCGImage(from: imageData, maxPixelSize: photoMaxPixelSize)
        else {
            return nil
        }
        return jpegData(from: sourceImage, compressionQuality: 0.76)
    }

    func makePolaroidData(from imageData: Data) -> Data? {
        guard let sourceImage = downsampledCGImage(from: imageData, maxPixelSize: photoMaxPixelSize)
        else {
            return nil
        }
        return jpegData(from: sourceImage, compressionQuality: 0.78)
    }

    func makeStickerData(from imageData: Data) -> Data? {
        guard
            let sourceImage = downsampledCGImage(from: imageData, maxPixelSize: stickerMaxPixelSize)
        else {
            return nil
        }

        let fallbackStickerData = pngData(from: sourceImage)
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: sourceImage)

        do {
            try handler.perform([request])
            guard let observation = request.results?.first else { return fallbackStickerData }
            let instances = observation.allInstances
            guard !instances.isEmpty else { return fallbackStickerData }

            let maskedBuffer = try observation.generateMaskedImage(
                ofInstances: instances,
                from: handler,
                croppedToInstancesExtent: true
            )
            let ciImage = CIImage(cvPixelBuffer: maskedBuffer)
            guard let maskedImage = context.createCGImage(ciImage, from: ciImage.extent) else {
                return fallbackStickerData
            }

            return pngData(from: maskedImage)
        } catch {
            return fallbackStickerData
        }
    }

    private func downsampledCGImage(from data: Data, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(
            source, 0,
            [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            ] as CFDictionary)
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
