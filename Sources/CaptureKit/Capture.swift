import AppKit
import ScreenCaptureKit
@preconcurrency import Vision

/// 截图 + 设备端 OCR。全部走 ScreenCaptureKit（CGWindowListCreateImage 已在 macOS 15 obsoleted）。
public enum Capture {
    /// 全屏原生分辨率捕获（排除本 App 自身窗口），返回图像与该显示器 frame（points, 全局左上原点）。
    /// 区域截图由调用方按选区裁剪——比坐标语义模糊的 captureImage(in:) 更确定。
    public static func captureScreen(containing point: CGPoint) async throws -> (image: CGImage, frame: CGRect) {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.frame.contains(point) })
            ?? content.displays.first else { throw CaptureError.noDisplay }

        let ownBundleID = Bundle.main.bundleIdentifier
        let ownApps = content.applications.filter { $0.bundleIdentifier == ownBundleID }
        let filter = SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])

        let screenNumberKey = NSDeviceDescriptionKey("NSScreenNumber")
        let screen = NSScreen.screens.first {
            ($0.deviceDescription[screenNumberKey] as? CGDirectDisplayID) == display.displayID
        }
        let scale = screen?.backingScaleFactor ?? 2

        let config = SCStreamConfiguration()
        config.width = Int(display.frame.width * scale)
        config.height = Int(display.frame.height * scale)
        config.showsCursor = false
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        return (image, display.frame)
    }

    /// 从全屏图中按选区（全局左上原点 points）裁剪出像素精确的区域截图。
    public static func crop(_ full: CGImage, frame: CGRect, to rect: CGRect) -> CGImage? {
        guard frame.width > 0, frame.height > 0 else { return nil }
        let sx = CGFloat(full.width) / frame.width
        let sy = CGFloat(full.height) / frame.height
        let pixelRect = CGRect(x: (rect.minX - frame.minX) * sx,
                               y: (rect.minY - frame.minY) * sy,
                               width: rect.width * sx,
                               height: rect.height * sy).integral
        return full.cropping(to: pixelRect)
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