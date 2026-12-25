import AppKit
import SwiftUI

/// Modern macOS Tahoe-styled AppKit text / secure input field matching `ShortcutRecorderControl`'s
/// continuous rounded container, subtle surface fill, crisp hover state, and accent focus border.
struct SettingsNativeTextField: NSViewRepresentable {
    @Binding var text: String
    var accessibilityTitle: String = Copy.empty
    var allowsSecureToggle: Bool = false
    var showTooltip: String = Copy.empty
    var hideTooltip: String = Copy.empty

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NativeTextFieldContainerView {
        let container = NativeTextFieldContainerView(
            accessibilityTitle: accessibilityTitle,
            allowsSecureToggle: allowsSecureToggle,
            showTooltip: showTooltip,
            hideTooltip: hideTooltip
        )
        container.setDelegate(context.coordinator)
        container.setText(text)
        return container
    }

    func updateNSView(_ nsView: NativeTextFieldContainerView, context: Context) {
        context.coordinator.parent = self
        nsView.setText(text)
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        nsView: NativeTextFieldContainerView,
        context: Context
    ) -> CGSize? {
        CGSize(width: proposal.width ?? 300, height: 28)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SettingsNativeTextField

        init(_ parent: SettingsNativeTextField) {
            self.parent = parent
        }

        func controlTextDidBeginEditing(_ obj: Notification) {
            guard let field = obj.object as? NSTextField,
                  let container = field.superview as? NativeTextFieldContainerView
            else { return }
            container.setFocused(true)
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            guard let field = obj.object as? NSTextField,
                  let container = field.superview as? NativeTextFieldContainerView
            else { return }
            container.setFocused(false)
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            let value = field.stringValue
            if parent.text != value {
                parent.text = value
            }
        }
    }
}

private final class NonFocusingButton: NSButton {
    override var acceptsFirstResponder: Bool { false }
}

@MainActor
final class NativeTextFieldContainerView: NSView {
    private let plainField = NSTextField()
    private let secureField = NSSecureTextField()
    private var toggleButton: NonFocusingButton?
    private var trackingArea: NSTrackingArea?

    private let accessibilityTitle: String
    private let allowsSecureToggle: Bool
    private let showTooltip: String
    private let hideTooltip: String
    private var isSecure: Bool
    private var isHovered = false
    private var isFocused = false

    init(
        accessibilityTitle: String,
        allowsSecureToggle: Bool,
        showTooltip: String,
        hideTooltip: String
    ) {
        self.accessibilityTitle = accessibilityTitle
        self.allowsSecureToggle = allowsSecureToggle
        self.showTooltip = showTooltip
        self.hideTooltip = hideTooltip
        self.isSecure = allowsSecureToggle
        super.init(frame: NSRect(x: 0, y: 0, width: 300, height: 28))
        wantsLayer = true
        setupFields()
        updateContainerStyle()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private var activeField: NSTextField {
        isSecure ? secureField : plainField
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: 28)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        updateContainerStyle()
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        updateContainerStyle()
    }

    override func mouseDown(with event: NSEvent) {
        // Clicking anywhere inside the rounded container focuses the active field cleanly
        let local = convert(event.locationInWindow, from: nil)
        if let button = toggleButton, button.frame.insetBy(dx: -4, dy: -4).contains(local) {
            toggleSecureMode()
            return
        }
        window?.makeFirstResponder(activeField)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateContainerStyle()
    }

    func setFocused(_ focused: Bool) {
        guard isFocused != focused else { return }
        isFocused = focused
        updateContainerStyle()
    }

    private func configure(_ field: NSTextField) {
        field.isBezeled = false
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.alignment = .left
        field.font = .monospacedSystemFont(ofSize: 12.5, weight: .regular)
        field.textColor = .labelColor
        field.placeholderString = nil
        field.usesSingleLineMode = true
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        if !accessibilityTitle.isEmpty {
            field.setAccessibilityLabel(accessibilityTitle)
        }
        field.translatesAutoresizingMaskIntoConstraints = false
    }

    private func setupFields() {
        configure(plainField)
        configure(secureField)

        addSubview(plainField)
        addSubview(secureField)

        let trailingAnchorTarget: NSLayoutXAxisAnchor
        let trailingOffset: CGFloat

        if allowsSecureToggle {
            let button = NonFocusingButton(frame: .zero)
            button.isBordered = false
            button.bezelStyle = .inline
            button.refusesFirstResponder = true
            button.contentTintColor = .secondaryLabelColor
            button.target = self
            button.action = #selector(toggleSecureMode)
            button.translatesAutoresizingMaskIntoConstraints = false
            addSubview(button)
            self.toggleButton = button

            NSLayoutConstraint.activate([
                button.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
                button.centerYAnchor.constraint(equalTo: centerYAnchor),
                button.widthAnchor.constraint(equalToConstant: 20),
                button.heightAnchor.constraint(equalToConstant: 20),
            ])
            trailingAnchorTarget = button.leadingAnchor
            trailingOffset = -4
            updateToggleIcon()
        } else {
            trailingAnchorTarget = trailingAnchor
            trailingOffset = -10
        }

        for field in [plainField, secureField] {
            NSLayoutConstraint.activate([
                field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
                field.trailingAnchor.constraint(equalTo: trailingAnchorTarget, constant: trailingOffset),
                field.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
        }

        plainField.isHidden = isSecure
        secureField.isHidden = !isSecure
    }

    func setDelegate(_ delegate: NSTextFieldDelegate) {
        plainField.delegate = delegate
        secureField.delegate = delegate
    }

    func setText(_ newValue: String) {
        let current = activeField
        if let editor = current.currentEditor() as? NSTextView, editor.hasMarkedText() {
            return
        }
        if plainField.stringValue != newValue {
            plainField.stringValue = newValue
        }
        if secureField.stringValue != newValue {
            secureField.stringValue = newValue
        }
    }

    @objc private func toggleSecureMode() {
        let oldField = activeField
        let wasFocused = oldField.currentEditor() != nil
        let savedRange = oldField.currentEditor()?.selectedRange
        let currentValue = oldField.stringValue

        isSecure.toggle()
        let newField = activeField
        newField.stringValue = currentValue

        oldField.isHidden = true
        newField.isHidden = false
        updateToggleIcon()

        if wasFocused, let window {
            window.makeFirstResponder(newField)
            if let savedRange {
                newField.currentEditor()?.selectedRange = savedRange
            }
            setFocused(true)
        }
    }

    private func updateToggleIcon() {
        guard let button = toggleButton else { return }
        let symbol = isSecure ? "eye" : "eye.slash"
        let tooltip = isSecure ? showTooltip : hideTooltip
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: tooltip)?
            .withSymbolConfiguration(.init(pointSize: 11.5, weight: .medium))
        button.toolTip = tooltip
        button.setAccessibilityLabel(tooltip)
    }

    private func updateContainerStyle() {
        guard let layer else { return }
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.cornerRadius = 8
        layer.cornerCurve = .continuous

        if isFocused {
            layer.backgroundColor = (isDark ? NSColor.white : NSColor.white)
                .withAlphaComponent(isDark ? 0.11 : 0.96).cgColor
            layer.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.85).cgColor
            layer.borderWidth = 1.5
        } else {
            let fillColor: NSColor
            if isDark {
                fillColor = NSColor.white.withAlphaComponent(isHovered ? 0.11 : 0.075)
            } else {
                fillColor = NSColor.black.withAlphaComponent(isHovered ? 0.055 : 0.038)
            }
            layer.backgroundColor = fillColor.cgColor
            layer.borderColor = (isDark ? NSColor.white : NSColor.black)
                .withAlphaComponent(isDark ? (isHovered ? 0.16 : 0.11) : (isHovered ? 0.13 : 0.085))
                .cgColor
            layer.borderWidth = 0.5
        }
        CATransaction.commit()
    }
}
