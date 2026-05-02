import AVFoundation
import QuartzCore
import SwiftUI

struct CameraPreviewView: NSViewRepresentable {
    let session: AVCaptureSession
    let isMirrored: Bool
    let trackingKey: String
    var onVideoRectChanged: (CGRect) -> Void = { _ in }

    func makeNSView(context: Context) -> CameraPreviewNSView {
        let view = CameraPreviewNSView()
        view.onVideoRectChanged = onVideoRectChanged
        view.currentTrackingKey = trackingKey
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspect
        view.setMirroring(isMirrored)
        return view
    }

    func updateNSView(_ nsView: CameraPreviewNSView, context: Context) {
        nsView.onVideoRectChanged = onVideoRectChanged

        if nsView.currentTrackingKey != trackingKey {
            nsView.currentTrackingKey = trackingKey
            nsView.requestHighFrequencyTracking(duration: 0.9)
        }

        if nsView.previewLayer.session !== session {
            nsView.previewLayer.session = session
            nsView.requestHighFrequencyTracking(duration: 1.1)
        }

        nsView.setMirroring(isMirrored)
        nsView.publishVideoRect()
    }
}

final class CameraPreviewNSView: NSView {
    var onVideoRectChanged: ((CGRect) -> Void)?
    var currentTrackingKey: String = ""
    private var desiredMirroring = false

    private var lastPublishedVideoRect: CGRect = .zero
    private var refreshTimer: Timer?
    private var highFrequencyTrackingDeadline: CFTimeInterval = 0

    var previewLayer: AVCaptureVideoPreviewLayer {
        guard let previewLayer = layer as? AVCaptureVideoPreviewLayer else {
            fatalError("CameraPreviewNSView must use AVCaptureVideoPreviewLayer.")
        }
        return previewLayer
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        previewLayer.backgroundColor = NSColor.black.cgColor
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
        previewLayer.backgroundColor = NSColor.black.cgColor
    }

    override func makeBackingLayer() -> CALayer {
        AVCaptureVideoPreviewLayer()
    }

    override func layout() {
        super.layout()
        applyMirroringIfPossible()
        requestHighFrequencyTracking(duration: 0.55)
        publishVideoRect()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()

        if window != nil {
            applyMirroringIfPossible()
            requestHighFrequencyTracking(duration: 1.0)
            publishVideoRect()
        } else {
            stopRefreshTimer()
        }
    }

    deinit {
        stopRefreshTimer()
    }

    func publishVideoRect() {
        let rect = previewLayer
            .layerRectConverted(fromMetadataOutputRect: CGRect(x: 0, y: 0, width: 1, height: 1))
            .standardized

        guard rect.width.isFinite,
              rect.height.isFinite else {
            return
        }

        let epsilon: CGFloat = 0.05
        let changed = abs(rect.origin.x - lastPublishedVideoRect.origin.x) > epsilon
            || abs(rect.origin.y - lastPublishedVideoRect.origin.y) > epsilon
            || abs(rect.size.width - lastPublishedVideoRect.size.width) > epsilon
            || abs(rect.size.height - lastPublishedVideoRect.size.height) > epsilon
        guard changed else { return }

        lastPublishedVideoRect = rect
        onVideoRectChanged?(rect)
        requestHighFrequencyTracking(duration: 0.35)
    }

    func requestHighFrequencyTracking(duration: CFTimeInterval) {
        let nextDeadline = CACurrentMediaTime() + duration
        if nextDeadline > highFrequencyTrackingDeadline {
            highFrequencyTrackingDeadline = nextDeadline
        }
        startRefreshTimerIfNeeded()
    }

    func setMirroring(_ mirrored: Bool) {
        desiredMirroring = mirrored
        applyMirroringIfPossible()
    }

    private func applyMirroringIfPossible() {
        guard let connection = previewLayer.connection,
              connection.isVideoMirroringSupported else {
            return
        }

        connection.automaticallyAdjustsVideoMirroring = false
        if connection.isVideoMirrored != desiredMirroring {
            connection.isVideoMirrored = desiredMirroring
        }
    }

    private func startRefreshTimerIfNeeded() {
        guard refreshTimer == nil else { return }

        let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.publishVideoRect()
            if CACurrentMediaTime() >= self.highFrequencyTrackingDeadline {
                self.stopRefreshTimer()
            }
        }
        timer.tolerance = 0.001
        refreshTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        highFrequencyTrackingDeadline = 0
    }
}
