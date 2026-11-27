import AppKit
import SwiftUI

/// Subtle tactile scale on press (from Tiro).
struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Primary ink pill button: monochrome, high contrast, no icons required.
struct InkButton: View {
    let title: String
    var disabled = false
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Ink.sans(12, weight: .medium))
                .foregroundStyle(Ink.buttonText)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(Ink.primary.opacity(disabled ? 0.35 : (hovering ? 0.82 : 1))))
                .contentShape(Capsule())
        }
        .buttonStyle(Press())
        .disabled(disabled)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.14), value: hovering)
    }
}

/// Quiet pale pill button (from Tiro).
struct QuietButton: View {
    let title: String
    var active = false
    var disabled = false
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Ink.sans(12, weight: .medium))
                .foregroundStyle(disabled ? Ink.faint : Ink.primary)
                .padding(.horizontal, 11)
                .padding(.vertical, 4.5)
                .background(
                    Capsule().fill(
                        active ? Ink.fillStrong : (hovering && !disabled ? Ink.fillStrong : Ink.fill)
                    )
                )
                .contentShape(Capsule())
        }
        .buttonStyle(Press())
        .disabled(disabled)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.14), value: hovering)
    }
}

/// Minimal text-only hover button for top bar actions (e.g. "←", "→", "Mark read").
struct GhostTextButton: View {
    let label: String
    var help: String = ""
    var disabled = false
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(Ink.sans(12.5, weight: .medium))
                .foregroundStyle(disabled ? Ink.faint.opacity(0.5) : (hovering ? Ink.primary : Ink.secondary))
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(hovering && !disabled ? Ink.fill : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(Press())
        .disabled(disabled)
        .help(help)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

/// Small keyboard shortcut chip (from Tiro).
struct KeyChip: View {
    let label: String
    init(_ label: String) { self.label = label }

    var body: some View {
        Text(label)
            .font(Ink.mono(10.5, weight: .medium))
            .foregroundStyle(Ink.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 4.5, style: .continuous).fill(Ink.fill))
            .fixedSize()
    }
}

/// Draggable titlebar region for borderless paper-to-the-edges windows (from Tiro).
struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ view: NSView, context: Context) {}

    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2, window?.styleMask.contains(.titled) == true {
                window?.performZoom(nil)
            } else {
                window?.performDrag(with: event)
            }
        }
    }
}
