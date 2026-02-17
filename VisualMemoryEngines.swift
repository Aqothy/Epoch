import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit
import Vision

enum PolaroidEngine {
    private static let context = CIContext()

    static func makePolaroidData(from image: UIImage) -> Data? {
        guard let ciImage = CIImage(image: image) else { return nil }

        let sepia = CIFilter.sepiaTone()
        sepia.inputImage = ciImage
        sepia.intensity = 0.25

        let controls = CIFilter.colorControls()
        controls.inputImage = sepia.outputImage
        controls.brightness = 0.04
        controls.contrast = 1.12
        controls.saturation = 1.1

        guard let outputImage = controls.outputImage,
            let cgImage = context.createCGImage(outputImage, from: outputImage.extent)
        else {
            return nil
        }

        let processed = UIImage(cgImage: cgImage)
        let framed = addPolaroidFrame(to: processed)
        return framed.jpegData(compressionQuality: 0.9)
    }

    private static func addPolaroidFrame(to image: UIImage) -> UIImage {
        let inset: CGFloat = 24
        let bottomInset: CGFloat = 64
        let size = CGSize(
            width: image.size.width + (inset * 2),
            height: image.size.height + inset + bottomInset
        )

        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))

            let origin = CGPoint(x: inset, y: inset)
            let rect = CGRect(origin: origin, size: image.size)
            image.draw(in: rect)
        }
    }
}

enum StickerEngine {
    private static let context = CIContext()

    static func makeStickerData(from cgImage: CGImage) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            let request = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage)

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
                guard let maskedCGImage = context.createCGImage(ciImage, from: ciImage.extent)
                else {
                    return nil
                }

                return UIImage(cgImage: maskedCGImage).pngData()
            } catch {
                return nil
            }
        }.value
    }
}
