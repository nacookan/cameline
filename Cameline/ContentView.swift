import SwiftUI

enum ChromeMetrics {
    static let titleBarHeight: CGFloat = 36
    static let windowMinimumSize = NSSize(width: 380, height: 320)
    static let iconButtonWidth: CGFloat = 28
    static let iconButtonHeight: CGFloat = 24
    static let sidebarToggleLeadingPadding: CGFloat = 78
}

enum CamelineColors {
    static let activeSelection = Color(nsColor: .selectedControlColor).opacity(0.72)
}

struct ContentView: View {
    @EnvironmentObject private var viewModel: CamelineViewModel
    @State private var sidebarWidth: CGFloat = 300

    var body: some View {
        VStack(spacing: 0) {
            CamelineTitleBar()

            HStack(spacing: 0) {
                if viewModel.isSidebarVisible {
                    DeviceSidebar()
                        .frame(width: sidebarWidth)
                        .transition(.move(edge: .leading))

                    ResizableDivider(width: $sidebarWidth, minWidth: 240, maxWidth: 460)
                        .frame(width: 8)
                        .frame(maxHeight: .infinity)
                        .transition(.move(edge: .leading))
                }

                PreviewPanel()
                    .frame(minWidth: 120, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: viewModel.isSidebarVisible)
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea(.container, edges: [.top, .leading, .trailing])
        .background(WindowChromeConfigurator(viewModel: viewModel))
    }
}
