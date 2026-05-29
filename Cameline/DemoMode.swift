import AVFoundation

enum DemoMode {
    static var isEnabled: Bool = false

    static let cameras: [CameraInfo] = [
        CameraInfo(
            id: "demo.camera.facetime",
            name: "FaceTime HD Camera",
            modelID: "Apple:FaceTimeHD",
            position: .front
        ),
        CameraInfo(
            id: "demo.camera.webcam",
            name: "Logitech C922 Pro Stream",
            modelID: "046d:085c",
            position: .unspecified
        ),
        CameraInfo(
            id: "demo.camera.game_capture",
            name: "AVerMedia Live Gamer Portable 2 Plus",
            modelID: "07ca:0331",
            position: .unspecified
        ),
    ]

    static let microphones: [MicrophoneInfo] = [
        MicrophoneInfo(
            id: "demo.microphone.builtin",
            name: "MacBook Pro Microphone",
            modelID: "Apple:BuiltInMicrophone",
            deviceType: .microphone
        ),
        MicrophoneInfo(
            id: "demo.microphone.headset",
            name: "SteelSeries Arctis 7 USB",
            modelID: "SteelSeries:Arctis7",
            deviceType: .microphone
        ),
        MicrophoneInfo(
            id: "demo.microphone.game_capture",
            name: "AVerMedia Live Gamer Portable 2 Plus",
            modelID: "07ca:0331",
            deviceType: .microphone
        ),
    ]
}
