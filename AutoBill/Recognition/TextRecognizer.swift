import AutoBillCore
import Foundation
import ImageIO
import Vision

enum RecognitionError: LocalizedError {
    case unreadableImage

    var errorDescription: String? { "无法读取这张图片。" }
}

/// 在本机用 Vision 识别文字。图片只在内存里处理，不写入磁盘。
enum TextRecognizer {
    /// 缩放上限，兼顾小字清晰度与后台内存限制。
    private static let maxPixelSize = 2400

    static func recognize(_ data: Data) async throws -> [OCRLine] {
        try await Task.detached(priority: .userInitiated) {
            try autoreleasepool { try recognizeNow(data) }
        }.value
    }

    private static func recognizeNow(_ data: Data) throws -> [OCRLine] {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw RecognitionError.unreadableImage
        }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        // 账单里多是数字、单号和店名，自动纠错反而容易改错。
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image).perform([request])

        return (request.results ?? []).compactMap { observation in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            let box = observation.boundingBox
            // Vision 的原点在左下角，这里换成左上角。
            return OCRLine(text: text, x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
        }
    }
}
