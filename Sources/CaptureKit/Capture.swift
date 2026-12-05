import AppKit
import ScreenCaptureKit
@preconcurrency import Vision

/// 截图 + 设备端 OCR。全部走 ScreenCaptureKit（CGWindowListCreateImage 已在 macOS 15 obsoleted）。
public enum Capture {
    /// 区域截图（points，屏幕坐标）。macOS 15.2+ 直接用 rect API；14 用整屏 filter 兜底后裁剪。
    @MainActor
    public static func captureRegion(_ rect: CGRect) async throws -> CGImage {
        if #available(macOS 15.2, *) {
            return try await SCScreenshotManager.captureImage(in: rect)
        }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first else { throw CaptureError.noDisplay }
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.width = display.width * 2
        config.height = display.height * 2
        config.showsCursor = false
        let full = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        let scale = CGFloat(full.width) / CGFloat(display.width)
        let pixelRect = CGRect(x: rect.minX * scale, y: rect.minY * scale,
                               width: rect.width * scale, height: rect.height * scale)
        return full.cropping(to: pixelRect) ?? full
    }

    /// 设备端 OCR（Vision rev3，中英混排）。无网络、无 TCC 权限要求。
    public static func recognizeText(in image: CGImage,
                                     languages: [String] = ["zh-Hans", "en-US"]) async throws -> [String] {
        try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let lines = (request.results as? [VNRecognizedTextObservation] ?? [])
                    .compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: lines)
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = languages
            request.usesLanguageCorrection = true
            if #available(macOS 13.0, *) {
                request.revision = VNRecognizeTextRequestRevision3
                request.automaticallyDetectsLanguage = true
            }
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try VNImageRequestHandler(cgImage: image).perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}

public enum CaptureError: Error { case noDisplay }