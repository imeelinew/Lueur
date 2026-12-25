import AppKit
import SwiftUI

/// Native AppKit single-line text / secure field immune to SwiftUI grouped Form
/// alignment and vertical-centering overrides.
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
        let intrinsic = nsView.intrinsicContentSize
        return CGSize(
            width: proposal.width ?? max(220, intrinsic.width),
            height: max(24, intrinsic.height)
        )
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SettingsNativeTextField

        init(_ parent: SettingsNativeTextField) {
            self.parent = parent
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
    private let accessibilityTitle: String
    private let allowsSecureToggle: Bool
    private let showTooltip: String
    private let hideTooltip: String
    private var isSecure: Bool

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
        super.init(frame: .zero)
        clipsToBounds = false
        setupFields()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private var activeField: NSTextField {
        isSecure ? secureField : plainField
    }

    override var intrinsicContentSize: NSSize {
        let fieldHeight = max(plainField.intrinsicContentSize.height, secureField.intrinsicContentSize.height)
        return NSSize(width: NSView.noIntrinsicMetric, height: max(24, fieldHeight))
    }

    private func configure(_ field: NSTextField) {
        field.isBezeled = true
        field.isBordered = true
        field.bezelStyle = .roundedBezel
        field.drawsBackground = true
        field.focusRingType = .default
        field.controlSize = .regular
        field.alignment = .left
        field.font = .monospacedSystemFont(ofSize: 12.5, weight: .regular)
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
                button.trailingAnchor.constraint(equalTo: trailingAnchor),
                button.centerYAnchor.constraint(equalTo: centerYAnchor),
                button.widthAnchor.constraint(equalToConstant: 22),
                button.heightAnchor.constraint(equalToConstant: 22),
            ])
            trailingAnchorTarget = button.leadingAnchor
            trailingOffset = -6
            updateToggleIcon()
        } else {
            trailingAnchorTarget = trailingAnchor
            trailingOffset = 0
        }

        for field in [plainField, secureField] {
            NSLayoutConstraint.activate([
                field.leadingAnchor.constraint(equalTo: leadingAnchor),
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
}
