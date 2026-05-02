import SwiftUI

struct CamelineTitleBar: View {
    @EnvironmentObject private var viewModel: CamelineViewModel
    @State private var isFullscreen = false

    private var leadingPadding: CGFloat {
        isFullscreen ? 12 : ChromeMetrics.sidebarToggleLeadingPadding
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let leftReservedWidth = leadingPadding + ChromeMetrics.iconButtonWidth + 12
            let rightReservedWidth = 16 + ChromeMetrics.iconButtonWidth
            let titleClearance = min(width / 2 - leftReservedWidth, width / 2 - rightReservedWidth)
            let titleWidth = min(560, max(0, titleClearance * 2 - 16))

            ZStack {
                if titleWidth > 64 {
                    Text(viewModel.selectedSourceTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(width: titleWidth)
                        .help(viewModel.selectedSourceTitle)
                        .allowsHitTesting(false)
                }

                HStack(spacing: 12) {
                    ChromeIconButton(
                        systemImage: "sidebar.leading",
                        help: viewModel.isSidebarVisible ? L10n.text("menu.view.hide_device_list") : L10n.text("menu.view.show_device_list"),
                        isActive: viewModel.isSidebarVisible
                    ) {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            viewModel.toggleSidebarVisibility()
                        }
                    }

                    Spacer(minLength: 0)

                    ChromeIconButton(
                        systemImage: viewModel.isCapturingPhoto ? "camera.fill" : "camera",
                        help: L10n.text("help.save_jpeg_to_desktop"),
                        isDisabled: !viewModel.canCapturePhoto
                    ) {
                        viewModel.capturePhoto()
                    }
                }
                .padding(.leading, leadingPadding)
                .padding(.trailing, 12)
                .animation(.easeInOut(duration: 0.22), value: isFullscreen)
            }
            .frame(width: width, height: ChromeMetrics.titleBarHeight, alignment: .center)
        }
        .frame(height: ChromeMetrics.titleBarHeight)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Divider()
        }
        .background(FullscreenStateReader(isFullscreen: $isFullscreen))
    }
}

struct ChromeIconButton: View {
    let systemImage: String
    let help: String
    var isActive = false
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: ChromeMetrics.iconButtonWidth, height: ChromeMetrics.iconButtonHeight)
                .foregroundStyle(foregroundStyle)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(backgroundStyle)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(borderStyle, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .focusable(false)
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.45 : 1)
        .help(help)
    }

    private var foregroundStyle: Color {
        if isDisabled {
            return Color(nsColor: .disabledControlTextColor)
        }

        return .primary
    }

    private var backgroundStyle: Color {
        if isActive {
            return CamelineColors.activeSelection
        }

        return Color(nsColor: .controlBackgroundColor).opacity(0.72)
    }

    private var borderStyle: Color {
        Color(nsColor: .separatorColor).opacity(0.65)
    }
}
