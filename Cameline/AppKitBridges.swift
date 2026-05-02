import AppKit
import SwiftUI

struct WindowChromeConfigurator: NSViewRepresentable {
    let viewModel: CamelineViewModel

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configure(window: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configure(window: nsView.window)
        }
    }

    private func configure(window: NSWindow?) {
        guard let window else { return }

        window.title = viewModel.selectedSourceTitle
        window.miniwindowTitle = viewModel.selectedSourceTitle
        NSApp.changeWindowsItem(window, title: viewModel.selectedSourceTitle, filename: false)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true
        window.minSize = ChromeMetrics.windowMinimumSize
        window.toolbar = nil
        window.toolbarStyle = .unified
        showStandardWindowButtons(in: window)
        CamelineWindowRegistry.shared.register(window: window, viewModel: viewModel)
        (NSApp.delegate as? CamelineAppDelegate)?.updateMenuForActiveWindow()
    }

    private func showStandardWindowButtons(in window: NSWindow) {
        [
            window.standardWindowButton(.closeButton),
            window.standardWindowButton(.miniaturizeButton),
            window.standardWindowButton(.zoomButton)
        ].forEach {
            $0?.isHidden = false
        }
    }
}

struct FullscreenStateReader: NSViewRepresentable {
    @Binding var isFullscreen: Bool

    func makeNSView(context: Context) -> FullscreenReaderView {
        FullscreenReaderView(isFullscreen: $isFullscreen)
    }

    func updateNSView(_ nsView: FullscreenReaderView, context: Context) {}

    final class FullscreenReaderView: NSView {
        @Binding var isFullscreen: Bool
        private var observers: [NSObjectProtocol] = []

        init(isFullscreen: Binding<Bool>) {
            self._isFullscreen = isFullscreen
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach { NotificationCenter.default.removeObserver($0) }
            observers = []

            guard let window else { return }
            isFullscreen = window.styleMask.contains(.fullScreen)

            observers = [
                NotificationCenter.default.addObserver(
                    forName: NSWindow.didEnterFullScreenNotification,
                    object: window,
                    queue: .main
                ) { [weak self] _ in self?.isFullscreen = true },
                NotificationCenter.default.addObserver(
                    forName: NSWindow.didExitFullScreenNotification,
                    object: window,
                    queue: .main
                ) { [weak self] _ in self?.isFullscreen = false }
            ]
        }
    }
}

struct ResizableDivider: NSViewRepresentable {
    @Binding var width: CGFloat
    let minWidth: CGFloat
    let maxWidth: CGFloat

    func makeCoordinator() -> Coordinator {
        Coordinator(binding: $width, minWidth: minWidth, maxWidth: maxWidth)
    }

    func makeNSView(context: Context) -> DividerView {
        DividerView(coordinator: context.coordinator)
    }

    func updateNSView(_ nsView: DividerView, context: Context) {}

    final class Coordinator {
        var binding: Binding<CGFloat>
        let minWidth: CGFloat
        let maxWidth: CGFloat
        var widthAtDragStart: CGFloat = 0
        var xAtDragStart: CGFloat = 0

        init(binding: Binding<CGFloat>, minWidth: CGFloat, maxWidth: CGFloat) {
            self.binding = binding
            self.minWidth = minWidth
            self.maxWidth = maxWidth
        }
    }

    final class DividerView: NSView {
        let coordinator: Coordinator

        init(coordinator: Coordinator) {
            self.coordinator = coordinator
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError() }

        override var mouseDownCanMoveWindow: Bool { false }

        override func draw(_ dirtyRect: NSRect) {
            NSColor.separatorColor.setFill()
            NSRect(x: (bounds.width - 1) / 2, y: 0, width: 1, height: bounds.height).fill()
        }

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            needsDisplay = true
        }

        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .resizeLeftRight)
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.invalidateCursorRects(for: self)
        }

        override func mouseDown(with event: NSEvent) {
            coordinator.widthAtDragStart = coordinator.binding.wrappedValue
            coordinator.xAtDragStart = event.locationInWindow.x
        }

        override func mouseDragged(with event: NSEvent) {
            let delta = event.locationInWindow.x - coordinator.xAtDragStart
            coordinator.binding.wrappedValue = max(
                coordinator.minWidth,
                min(coordinator.maxWidth, coordinator.widthAtDragStart + delta)
            )
        }
    }
}

struct InitialSidebarFocusSetter: NSViewRepresentable {
    final class Coordinator {
        var didFocus = false
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        focusSidebarList(from: view, context: context)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        focusSidebarList(from: nsView, context: context)
    }

    private func focusSidebarList(from view: NSView, context: Context) {
        guard !context.coordinator.didFocus else { return }
        context.coordinator.didFocus = true

        DispatchQueue.main.async {
            guard let contentView = view.window?.contentView,
                  let tableView = findTableView(in: contentView) else {
                context.coordinator.didFocus = false
                return
            }

            view.window?.makeFirstResponder(tableView)
        }
    }

    private func findTableView(in view: NSView) -> NSTableView? {
        if let tableView = view as? NSTableView {
            return tableView
        }

        for subview in view.subviews {
            if let tableView = findTableView(in: subview) {
                return tableView
            }
        }

        return nil
    }
}
