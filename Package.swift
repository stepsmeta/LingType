// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LingType",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LingTypeCore", targets: ["LingTypeCore"]),
        .library(name: "LingTypeEngine", targets: ["LingTypeEngine"]),
        .library(name: "LingTypeAI", targets: ["LingTypeAI"]),
        .library(name: "ClipboardKit", targets: ["ClipboardKit"]),
        .library(name: "CaptureKit", targets: ["CaptureKit"]),
        .library(name: "VoiceKit", targets: ["VoiceKit"]),
        .executable(name: "LingTypeIME", targets: ["LingTypeIME"]),
        .executable(name: "LingTypeHost", targets: ["LingTypeHost"]),
        .executable(name: "LingTypeBench", targets: ["LingTypeBench"]),
        .executable(name: "HotkeyTest", targets: ["HotkeyTest"]),
        .executable(name: "LingTypeDictationHelper", targets: ["LingTypeDictationHelper"]),
    ],
    dependencies: [
        // 端侧推理（M0 spike）：Qwen3.5 原生 Swift 实现 + HuggingFace 下载/分词
        .package(url: "https://github.com/ml-explore/mlx-swift-lm", .upToNextMinor(from: "3.33.0")),
        .package(url: "https://github.com/huggingface/swift-huggingface", from: "1.0.0"),
        .package(url: "https://github.com/huggingface/swift-transformers", from: "1.3.0"),
    ],
    targets: [
        .target(name: "LingTypeCore"),
        .target(name: "LingTypeEngine", dependencies: ["LingTypeCore"],
                resources: [.copy("Dictionary")]),
        .target(name: "LingTypeAI", dependencies: [
            "LingTypeCore",
            .product(name: "MLXLLM", package: "mlx-swift-lm"),
            .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
            .product(name: "MLXHuggingFace", package: "mlx-swift-lm"),
            .product(name: "HuggingFace", package: "swift-huggingface"),
            .product(name: "Tokenizers", package: "swift-transformers"),
        ]),
        .target(name: "ClipboardKit", dependencies: ["LingTypeCore"]),
        .target(name: "CaptureKit", dependencies: ["LingTypeCore"]),
        .target(name: "VoiceKit", dependencies: ["LingTypeCore"]),
        .executableTarget(name: "LingTypeIME", dependencies: ["LingTypeCore", "LingTypeEngine"]),
        .executableTarget(name: "LingTypeHost", dependencies: [
            "LingTypeCore", "LingTypeAI", "ClipboardKit", "CaptureKit", "VoiceKit",
        ]),
        .executableTarget(name: "LingTypeBench", dependencies: [
            .product(name: "MLXLLM", package: "mlx-swift-lm"),
            .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
            .product(name: "MLXHuggingFace", package: "mlx-swift-lm"),
            .product(name: "HuggingFace", package: "swift-huggingface"),
            .product(name: "Tokenizers", package: "swift-transformers"),
        ]),
        .executableTarget(name: "HotkeyTest", dependencies: ["LingTypeCore"]),
        // 听写隔离进程：Speech 框架若内部陷阱只死本子进程，宿主不受影响
        .executableTarget(name: "LingTypeDictationHelper", dependencies: ["VoiceKit"]),
        .testTarget(name: "LingTypeTests", dependencies: ["LingTypeCore", "LingTypeAI", "VoiceKit", "CaptureKit", "LingTypeEngine", "ClipboardKit"]),
    ],
    swiftLanguageModes: [.v5]
)