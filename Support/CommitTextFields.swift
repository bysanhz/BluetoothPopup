import SwiftUI
import AppKit

/// 只在确认或失去焦点时写回。编辑中的空字符串不改变滑块，Esc 放弃草稿。
private struct NumberEditor: NSViewRepresentable {
    let formatted: String
    let placeholder: String
    let commit: (String) -> String

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var editor: NumberEditor
        init(_ editor: NumberEditor) { self.editor = editor }

        func controlTextDidEndEditing(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            field.stringValue = editor.commit(field.stringValue)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
            textView.string = editor.formatted
            control.abortEditing()
            control.stringValue = editor.formatted
            control.window?.makeFirstResponder(nil)
            return true
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.delegate = context.coordinator
        field.alignment = .right
        field.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        field.bezelStyle = .roundedBezel
        field.cell?.usesSingleLineMode = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.editor = self
        field.placeholderString = placeholder
        if field.currentEditor() == nil { field.stringValue = formatted }
    }
}

struct CommitDoubleTextField: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let fractionDigits: Int
    let width: CGFloat

    private func formatted(_ v: Double) -> String { String(format: "%.*f", fractionDigits, v) }
    var body: some View {
        NumberEditor(formatted: formatted(value), placeholder: "") { input in
            let normalized = input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
            guard let raw = Double(normalized), raw.isFinite else { return formatted(value) }
            let result = min(range.upperBound, max(range.lowerBound, raw))
            value = result
            return formatted(result)
        }.frame(width: width, height: 23)
    }
}

struct CommitIntTextField: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    let width: CGFloat
    let placeholder: String

    var body: some View {
        NumberEditor(formatted: String(value), placeholder: placeholder) { input in
            guard let raw = Int(input.trimmingCharacters(in: .whitespacesAndNewlines)) else { return String(value) }
            let result = min(range.upperBound, max(range.lowerBound, raw))
            value = result
            return String(result)
        }.frame(width: width, height: 23)
    }
}
