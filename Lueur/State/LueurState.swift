import AppKit
import AVFoundation
import Observation
import SwiftUI

@Observable
@MainActor
final class LueurState {
    enum Phase: Equatable {
        case hidden
        case dock
        case capturing
        case expanded(LueurMode)
    }

    var phase: Phase = .hidden
    var hoveredMode: LueurMode? = nil
    var keyboardFocusedMode: LueurMode? = nil
    var isPinned: Bool = false

    // Mode inputs (pre-populated with tasteful prototype previews; typing replaces immediately)
    var wordQuery: String = LueurCopy.Preview.defaultWordQuery
    var foreignInput: String = LueurCopy.Preview.defaultForeignInput
    var nativeInput: String = LueurCopy.Preview.defaultNativeInput
    var selectedTone: ExpressionTone = .natural
    var targetNativeLang: String = LueurCopy.Language.simplifiedChineseShort
    var targetForeignLang: String = LueurCopy.Language.englishShort

    // Image capture prototype state
    var capturedImage: NSImage? = nil
    var capturePixelSize: CGSize = CGSize(width: 420, height: 196)
    var showImageDetail: Bool = false

    // Feedback & preferences
    var copiedLabel: String? = nil
    var isHapticEnabled: Bool = true
    var autoPrefillSelection: Bool = true
    var hotKeyCombo: HotKeyCombo {
        didSet {
            saveHotKey(hotKeyCombo)
            onHotKeyChanged?(hotKeyCombo)
        }
    }

    var onHotKeyChanged: ((HotKeyCombo) -> Void)?
    var onRequestCapture: (() -> Void)?
    var onRequestDismiss: (() -> Void)?
    var onTogglePin: ((Bool) -> Void)?

    private let speechSynthesizer = AVSpeechSynthesizer()
    private var copiedClearTask: Task<Void, Never>?

    private static let hotKeyDefaultsKey = "Lueur.HotKeyCombo"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.hotKeyDefaultsKey),
           let saved = try? JSONDecoder().decode(HotKeyCombo.self, from: data) {
            self.hotKeyCombo = saved
        } else {
            self.hotKeyCombo = .defaultOptionSpace
        }
    }

    var focusedDockMode: LueurMode? {
        hoveredMode ?? keyboardFocusedMode
    }

    var activeMode: LueurMode? {
        if case .expanded(let mode) = phase {
            return mode
        }
        return nil
    }

    func performHaptic(_ pattern: NSHapticFeedbackManager.FeedbackPattern = .alignment) {
        guard isHapticEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }

    func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        performHaptic(.generic)

        copiedClearTask?.cancel()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            copiedLabel = text
        }
        copiedClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.3))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.22)) {
                self?.copiedLabel = nil
            }
        }
    }

    func speak(_ text: String, language: String = "en-US") {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = 0.48
        speechSynthesizer.speak(utterance)
        performHaptic(.alignment)
    }

    func moveDockFocus(delta: Int) {
        let modes = LueurMode.allCases
        let current = focusedDockMode ?? (delta > 0 ? modes.last! : modes.first!)
        guard let idx = modes.firstIndex(of: current) else { return }
        let nextIdx = (idx + delta + modes.count) % modes.count
        hoveredMode = nil
        withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) {
            keyboardFocusedMode = modes[nextIdx]
        }
        performHaptic(.alignment)
    }

    func selectMode(_ mode: LueurMode) {
        performHaptic(.generic)
        if mode == .image {
            onRequestCapture?()
        } else {
            withAnimation(.spring(response: 0.44, dampingFraction: 0.80)) {
                hoveredMode = nil
                keyboardFocusedMode = nil
                phase = .expanded(mode)
            }
        }
    }

    func returnToDock() {
        performHaptic(.alignment)
        isPinned = false
        onTogglePin?(false)
        withAnimation(.spring(response: 0.40, dampingFraction: 0.80)) {
            phase = .dock
        }
    }

    private func saveHotKey(_ combo: HotKeyCombo) {
        if let data = try? JSONEncoder().encode(combo) {
            UserDefaults.standard.set(data, forKey: Self.hotKeyDefaultsKey)
        }
    }
}
