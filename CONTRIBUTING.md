# 参与贡献

LingType 是 GPL-3.0 开源项目，欢迎任何形式的贡献——尤其是 **per-app 兼容性反馈**（终端 / Electron / JetBrains 系 App 的行为差异是本项目最耗人力的长尾）。

## 开发

```bash
swift build && swift test   # 代码与单测
xcodegen generate           # 生成 Xcode 工程（构建 .app bundle 用）
```

- 环境：macOS 14+（开发用最新 Xcode），Apple Silicon。
- 提交前确保 `swift test` 全绿。
- 新功能请先开 issue 讨论，避免大改动方向不一致。

## 许可证

提交代码即视为同意以 **GPL-3.0** 授权。请勿引入不兼容许可证的代码或数据（依赖兼容清单见 docs/architecture/ARCHITECTURE.md §6）。

## 提 Issue

- 兼容性问题请用「App Compatibility」模板，附上 App 名称、版本、macOS 版本和复现步骤。