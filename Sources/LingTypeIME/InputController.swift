import AppKit
import InputMethodKit
import LingTypeCore
import LingTypeEngine

/// 每个输入会话一个实例。
/// 铁律：handle() 是宿主 App 同步等待的热路径，这里只做毫秒级工作；
/// L1 AI 重排走 XPC 异步（M0 spike 接入），永不阻塞按键。
final class InputController: IMKInputController {
    private var buffer = ""
    private var candidates: [Candidate] = []
    private var compositionID = 0
    private var page = 0
    private let pageSize = 9
    private var pagedCandidates: [Candidate] {
        Array(candidates.dropFirst(page * pageSize).prefix(pageSize))
    }
    private var maxPage: Int { max(0, (candidates.count - 1) / pageSize) }
    /// 输入流内 `=` 问 AI 模式（对标微信输入法，零全局快捷键成本）
    private var aiMode = false
    private var aiPrompt = ""

    private var engine: InputEngine? {
        (NSApp.delegate as? AppDelegate)?.engine
    }
    private var panel: CandidatesPanel? {
        (NSApp.delegate as? AppDelegate)?.candidatesPanel
    }

    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask.keyDown.rawValue)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, event.type == .keyDown else { return false }
        // 带 ⌘/⌃ 的快捷键一律放行，否则会吞掉 App 快捷键
        if event.modifierFlags.intersection([.command, .control]).isEmpty == false { return false }
        guard let client = client() else { return false }

        let chars = event.charactersIgnoringModifiers ?? ""

        // AI 问答模式优先处理
        if aiMode { return handleAI(event: event, client: client) }
        // 空组字时按 `=` 进入 AI 模式
        if buffer.isEmpty && chars == "=" {
            aiMode = true
            aiPrompt = ""
            updateAIMarked(client)
            return true
        }
        switch event.keyCode {
        case 51: // delete
            guard !buffer.isEmpty else { return false }
            buffer.removeLast()
            if buffer.isEmpty { clearComposition(client) } else { updateComposition(client) }
            return true
        case 53: // esc
            guard !buffer.isEmpty else { return false }
            clearComposition(client)
            return true
        case 49, 36: // space / return：首选上屏（无候选时上屏原始串）
            guard !buffer.isEmpty else { return false }
            let text = candidates.first?.text ?? buffer
            commit(text, client: client)
            return true
        default:
            break
        }
        // 数字选词（当前页）
        if buffer.isEmpty == false, let digit = Int(chars), (1...9).contains(digit),
           digit <= pagedCandidates.count {
            commit(pagedCandidates[digit - 1].text, client: client)
            return true
        }
        // 翻页：, 下一页 / . 上一页
        if !buffer.isEmpty {
            if event.keyCode == 43 { page = min(page + 1, maxPage); showCandidates(client); return true }
            if event.keyCode == 47 { page = max(0, page - 1); showCandidates(client); return true }
        }
        // 字母进入拼音缓冲
        if chars.count == 1, let c = chars.first, c.isASCII, c.isLetter {
            buffer.append(c)
            updateComposition(client)
            return true
        }
        // 其余按键：有组字先提交原始串再放行
        if !buffer.isEmpty {
            commit(buffer, client: client)
        }
        return false
    }

    override func commitComposition(_ sender: Any!) {
        guard let client = client() else { return }
        if aiMode {
            aiMode = false
            aiPrompt = ""
            clearMarkedText(client)
            return
        }
        if !buffer.isEmpty { commit(buffer, client: client) }
    }

    override func deactivateServer(_ sender: Any!) {
        // 切 App/切输入法必须清组字，否则留下孤儿 marked text
        commitComposition(sender)
        panel?.hide()
    }

    // MARK: - 组字与候选

    private func updateComposition(_ client: IMKTextInput) {
        compositionID += 1
        page = 0
        candidates = engine?.candidates(forPinyin: buffer) ?? []

        let marked = NSAttributedString(string: buffer, attributes: [
            .underlineStyle: NSUnderlineStyle.single.rawValue,
        ])
        client.setMarkedText(marked,
                             selectionRange: NSRange(location: buffer.utf16.count, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: 0))
        showCandidates(client)

        // L1 AI 重排：异步请求宿主，带 compositionID 版本号；
        // 超时/失败由 InferenceClient 回退原序，绝不阻塞按键（ARCHITECTURE §3.1）。
        let id = compositionID
        let texts = candidates.map(\.text)
        InferenceClient.shared.rerank(texts, context: "", compositionID: id) { [weak self] ranked in
            DispatchQueue.main.async {
                guard let self, self.compositionID == id, !self.buffer.isEmpty else { return }
                let byText = Dictionary(uniqueKeysWithValues: self.candidates.map { ($0.text, $0) })
                let reordered = ranked.compactMap { byText[$0] }
                if !reordered.isEmpty {
                    self.candidates = reordered
                    self.showCandidates(client)
                }
            }
        }
    }

    private func showCandidates(_ client: IMKTextInput) {
        guard !candidates.isEmpty, let panel else { return }
        var cursorRect = NSRect.zero
        _ = client.attributes(forCharacterIndex: 0, lineHeightRectangle: &cursorRect)
        panel.show(candidates: pagedCandidates.map(\.text), near: cursorRect)
    }

    private func commit(_ text: String, client: IMKTextInput) {
        if let first = candidates.first, first.text == text {
            engine?.commit(first, pinyin: buffer)
        }
        client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
        reset()
    }

    private func clearComposition(_ client: IMKTextInput) {
        client.setMarkedText("", selectionRange: NSRange(location: 0, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: 0))
        reset()
    }

    private func reset() {
        buffer = ""
        candidates = []
        page = 0
        panel?.hide()
    }

    // MARK: - `=` AI 问答模式

    private func handleAI(event: NSEvent, client: IMKTextInput) -> Bool {
        switch event.keyCode {
        case 53: // esc 取消
            aiMode = false
            aiPrompt = ""
            clearMarkedText(client)
            return true
        case 51: // delete
            if !aiPrompt.isEmpty { aiPrompt.removeLast() }
            updateAIMarked(client)
            return true
        case 36: // return 提交问题
            let prompt = aiPrompt
            aiMode = false
            aiPrompt = ""
            clearMarkedText(client)
            guard !prompt.isEmpty else { return true }
            InferenceClient.shared.askInline(prompt: prompt, context: "") { answer in
                DispatchQueue.main.async {
                    if let answer {
                        client.insertText(answer, replacementRange: NSRange(location: NSNotFound, length: 0))
                    }
                }
            }
            return true
        default:
            if let c = event.characters, !c.isEmpty {
                aiPrompt += c
                updateAIMarked(client)
            }
            return true
        }
    }

    private func updateAIMarked(_ client: IMKTextInput) {
        let text = "✦ " + aiPrompt
        let marked = NSAttributedString(string: text, attributes: [
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .foregroundColor: NSColor.systemPurple,
        ])
        client.setMarkedText(marked,
                             selectionRange: NSRange(location: text.utf16.count, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    private func clearMarkedText(_ client: IMKTextInput) {
        client.setMarkedText("", selectionRange: NSRange(location: 0, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: 0))
    }
}