import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import UniformTypeIdentifiers
import Vision

actor VisualMemoryProcessor {
    static let shared = VisualMemoryProcessor()

    private let context = CIContext()

    func makePolaroidData(from imageData: Data) -> Data? {
        guard let sourceImage = cgImage(from: imageData) else { return nil }

        let ciImage = CIImage(cgImage: sourceImage)
        let sepia = CIFilter.sepiaTone()
        sepia.inputImage = ciImage
        sepia.intensity = 0.25

        let controls = CIFilter.colorControls()
        controls.inputImage = sepia.outputImage
        controls.brightness = 0.04
        controls.contrast = 1.12
        controls.saturation = 1.1

        guard let outputImage = controls.outputImage,
            let filteredImage = context.createCGImage(outputImage, from: outputImage.extent),
            let framedImage = addPolaroidFrame(to: filteredImage)
        else {
            return nil
        }

        return jpegData(from: framedImage, compressionQuality: 0.9)
    }

    func makeStickerData(from imageData: Data) -> Data? {
        guard let sourceImage = cgImage(from: imageData) else { return nil }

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

    private func cgImage(from data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    private func addPolaroidFrame(to image: CGImage) -> CGImage? {
        let inset = 24
        let bottomInset = 64
        let width = image.width + (inset * 2)
        let height = image.height + inset + bottomInset

        guard
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else {
            return nil
        }

        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height)))
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        context.draw(
            image,
            in: CGRect(
                x: CGFloat(inset),
                y: CGFloat(inset),
                width: CGFloat(image.width),
                height: CGFloat(image.height)
            )
        )

        return context.makeImage()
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
