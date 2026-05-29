import AppKit
import SwiftUI

@main
struct CamelineApp: App {
    @NSApplicationDelegateAdaptor(CamelineAppDelegate.self) private var appDelegate

    init() {
        if CommandLine.arguments.contains("--demo") {
            DemoMode.isEnabled = true
        }
    }

    var body: some Scene {
        WindowGroup("Cameline", id: "main") {
            CamelineWindowRoot()
                .frame(
                    minWidth: ChromeMetrics.windowMinimumSize.width,
                    minHeight: ChromeMetrics.windowMinimumSize.height
                )
        }
        .windowStyle(.hiddenTitleBar)
    }
}

struct CamelineWindowRoot: View {
    @StateObject private var viewModel = CamelineViewModel()

    var body: some View {
        ContentView()
            .environmentObject(viewModel)
            .focusedObject(viewModel)
    }
}

final class CamelineWindowRegistry {
    static let shared = CamelineWindowRegistry()

    private let map = NSMapTable<NSWindow, CamelineViewModel>(keyOptions: .weakMemory, valueOptions: .weakMemory)

    private init() {}

    func register(window: NSWindow?, viewModel: CamelineViewModel) {
        guard let window else { return }
        map.setObject(viewModel, forKey: window)
    }

    func viewModel(for window: NSWindow?) -> CamelineViewModel? {
        guard let window else { return nil }
        return map.object(forKey: window)
    }
}
