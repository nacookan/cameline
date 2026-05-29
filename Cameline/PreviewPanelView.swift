import AppKit
import Combine
import SwiftUI

struct PreviewPanel: View {
    @EnvironmentObject private var viewModel: CamelineViewModel
    @State private var previewVideoRect: CGRect = .zero

    var body: some View {
        ZStack {
            Color.black

            if viewModel.isDemo {
                if viewModel.shouldShowPreview {
                    GeometryReader { geo in
                        Image("DemoPreview")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .scaleEffect(x: viewModel.isMirrored ? -1 : 1, y: 1)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .background(
                                Color.clear.task(id: geo.size) {
                                    previewVideoRect = demoFitRect(in: geo.size)
                                }
                            )
                    }
                }
            } else {
                CameraPreviewView(
                    session: viewModel.session,
                    isMirrored: viewModel.isMirrored,
                    trackingKey: "\(viewModel.selectedCameraID)|\(viewModel.quality.rawValue)"
                ) { nextRect in
                    let normalizedRect = nextRect.standardized
                    guard normalizedRect.width.isFinite,
                          normalizedRect.height.isFinite else {
                        return
                    }
                    previewVideoRect = normalizedRect
                }
                .opacity(viewModel.shouldShowPreview ? 1 : 0)
            }
        }
        .overlay(alignment: .center) {
            statusOverlay
        }
        .overlay(alignment: .topLeading) {
            if viewModel.shouldShowLevelMeter {
                AudioLevelMeterOverlay(
                    levelsStream: viewModel.audioLevelsStream,
                    videoRect: previewVideoRect
                )
            }
        }
        .overlay(alignment: .top) {
            if let captureMessage = viewModel.captureMessage {
                CaptureToast(message: captureMessage)
                    .padding(.top, 16)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.18), value: viewModel.captureMessage)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func demoFitRect(in containerSize: CGSize) -> CGRect {
        guard let image = NSImage(named: "DemoPreview") else {
            return CGRect(origin: .zero, size: containerSize)
        }
        let w = image.size.width
        let h = image.size.height
        guard w > 0, h > 0 else { return CGRect(origin: .zero, size: containerSize) }
        let scale = min(containerSize.width / w, containerSize.height / h)
        let fitWidth = w * scale
        let fitHeight = h * scale
        return CGRect(
            x: (containerSize.width - fitWidth) / 2,
            y: (containerSize.height - fitHeight) / 2,
            width: fitWidth,
            height: fitHeight
        )
    }

    @ViewBuilder
    private var statusOverlay: some View {
        if viewModel.isCameraOff {
            EmptyView()
        } else if let errorMessage = viewModel.errorMessage {
            StatusOverlay(systemImage: "exclamationmark.triangle", title: errorMessage)
        } else {
            switch viewModel.cameraAccessState {
            case .authorized:
                if viewModel.selectedCamera == nil {
                    StatusOverlay(systemImage: "video", title: L10n.text("status.select_camera"))
                }
            case .notDetermined:
                StatusOverlay(systemImage: "lock", title: L10n.text("status.camera_access_checking"))
            case .denied:
                StatusOverlay(systemImage: "lock.slash", title: L10n.text("status.camera_access_denied"))
            case .restricted:
                StatusOverlay(systemImage: "lock", title: L10n.text("status.camera_access_restricted"))
            case .unknown:
                StatusOverlay(systemImage: "questionmark.circle", title: L10n.text("status.camera_state_unknown"))
            }
        }
    }
}

private struct AudioLevelMeterOverlay: View {
    let levelsStream: CurrentValueSubject<[Float], Never>
    let videoRect: CGRect
    @State private var levels: [Float] = []

    private var displayedLevels: [Float] {
        if levels.isEmpty {
            return [0]
        }
        return Array(levels.prefix(2))
    }

    var body: some View {
        GeometryReader { proxy in
            let targetRect = resolvedVideoRect(in: proxy.size)
            let width = max(targetRect.width * 0.5, 0)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(displayedLevels.enumerated()), id: \.offset) { _, level in
                    AudioLevelBar(level: level)
                        .frame(width: width, height: 11)
                }
            }
            .offset(
                x: targetRect.minX + 12,
                y: targetRect.minY + 12
            )
        }
        .onReceive(levelsStream) { nextLevels in
            levels = nextLevels
        }
        .allowsHitTesting(false)
    }

    private func resolvedVideoRect(in size: CGSize) -> CGRect {
        let safeRect = CGRect(origin: .zero, size: size)
        guard videoRect.width > 1, videoRect.height > 1 else {
            return safeRect
        }

        let intersected = safeRect.intersection(videoRect)
        if intersected.isNull || intersected.width <= 1 || intersected.height <= 1 {
            return safeRect
        }

        return intersected
    }
}

private struct AudioLevelBar: View {
    let level: Float
    private let warningThreshold: CGFloat = 0.72
    private let outerCornerRadius: CGFloat = 3
    private let innerCornerRadius: CGFloat = 2

    var body: some View {
        GeometryReader { proxy in
            let clampedLevel = min(max(CGFloat(level), 0), 1)
            let width = proxy.size.width
            let height = proxy.size.height
            let innerWidth = max(width - 2, 0)
            let innerHeight = max(height - 2, 0)
            let fillWidth = innerWidth * clampedLevel
            let redStart = innerWidth * warningThreshold
            let redWidth = max(0, fillWidth - redStart)

            ZStack {
                RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous)
                    .fill(Color.black.opacity(0.28))

                ZStack(alignment: .leading) {
                    if fillWidth > 0 {
                        Rectangle()
                            .fill(Color.yellow)
                            .frame(width: fillWidth)
                    }

                    if redWidth > 0 {
                        Rectangle()
                            .fill(Color.red)
                            .frame(width: redWidth)
                            .offset(x: redStart)
                    }
                }
                .frame(width: innerWidth, height: innerHeight, alignment: .leading)
                .clipShape(RoundedRectangle(cornerRadius: innerCornerRadius, style: .continuous))
            }
            .padding(1)
            .overlay {
                RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous)
                    .strokeBorder(Color.black, lineWidth: 1)
            }
            .overlay {
                RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.85), lineWidth: 1)
                    .padding(-1)
            }
        }
    }
}

struct CaptureToast: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
            .truncationMode(.middle)
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: 460)
            .background {
                Capsule(style: .continuous)
                    .fill(Color.black.opacity(0.72))
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.26), radius: 12, y: 5)
            .padding(.horizontal, 16)
    }
}

struct StatusOverlay: View {
    let systemImage: String
    let title: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 38, weight: .semibold))
                .foregroundStyle(.white.opacity(0.76))

            Text(title)
                .font(.headline)
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.center)
        }
        .padding(28)
    }
}
