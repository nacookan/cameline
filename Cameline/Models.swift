import AVFoundation

struct CameraInfo: Identifiable, Equatable {
    let id: String
    let name: String
    let modelID: String
    let position: AVCaptureDevice.Position

    var positionLabel: String {
        switch position {
        case .front:
            return L10n.text("device.position.front")
        case .back:
            return L10n.text("device.position.back")
        case .unspecified:
            return L10n.text("device.position.external")
        @unknown default:
            return L10n.text("device.type.camera")
        }
    }
}

struct MicrophoneInfo: Identifiable, Equatable {
    let id: String
    let name: String
    let modelID: String
    let deviceType: AVCaptureDevice.DeviceType

    var typeLabel: String {
        switch deviceType {
        case .microphone:
            return L10n.text("device.type.microphone")
        default:
            return L10n.text("device.type.input")
        }
    }
}

enum CaptureAccessState: Equatable {
    case unknown
    case authorized
    case notDetermined
    case denied
    case restricted
}

enum CameraQuality: String, CaseIterable, Identifiable {
    case high
    case low

    var id: Self { self }

    var title: String {
        switch self {
        case .high:
            return L10n.text("quality.high")
        case .low:
            return L10n.text("quality.low")
        }
    }

    var sessionPreset: AVCaptureSession.Preset {
        switch self {
        case .high:
            return .high
        case .low:
            return .low
        }
    }
}

extension Notification.Name {
    static let camelineMenuNeedsUpdate = Notification.Name("local.cameline.menuNeedsUpdate")
}
