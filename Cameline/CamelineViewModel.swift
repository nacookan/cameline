import AVFoundation
import Combine
import Foundation

final class CamelineViewModel: NSObject, ObservableObject, AVCaptureAudioDataOutputSampleBufferDelegate {
    static let offCameraID = "local.cameline.camera.off"
    static let offMicrophoneID = "local.cameline.microphone.off"
    static let defaultMicrophoneID = "local.cameline.microphone.default"

    private enum DefaultsKey {
        static let selectedCameraID = "local.cameline.defaults.selectedCameraID"
        static let selectedMicrophoneID = "local.cameline.defaults.selectedMicrophoneID"
        static let isMirrored = "local.cameline.defaults.isMirrored"
        static let cameraQuality = "local.cameline.defaults.cameraQuality"
        static let isLevelMeterEnabled = "local.cameline.defaults.isLevelMeterEnabled"
    }

    @Published private(set) var cameras: [CameraInfo] = [] {
        didSet { notifyMenuNeedsUpdate() }
    }
    @Published private(set) var microphones: [MicrophoneInfo] = [] {
        didSet { notifyMenuNeedsUpdate() }
    }
    @Published private(set) var cameraAccessState: CaptureAccessState = .unknown
    @Published private(set) var microphoneAccessState: CaptureAccessState = .unknown
    @Published private(set) var errorMessage: String?
    @Published private(set) var captureMessage: String?
    @Published private(set) var isCapturingPhoto = false
    let audioLevelsStream = CurrentValueSubject<[Float], Never>([])
    @Published var isSidebarVisible = true {
        didSet { notifyMenuNeedsUpdate() }
    }
    @Published var selectedCameraID = CamelineViewModel.offCameraID {
        didSet {
            guard selectedCameraID != oldValue else { return }
            persistSelectedCameraID(selectedCameraID)
            notifyMenuNeedsUpdate()
            configureVideoSession(for: selectedCameraID)
        }
    }
    @Published var selectedMicrophoneID = CamelineViewModel.offMicrophoneID {
        didSet {
            guard selectedMicrophoneID != oldValue else { return }
            persistSelectedMicrophoneID(selectedMicrophoneID)
            notifyMenuNeedsUpdate()
            configureAudioSession(for: selectedMicrophoneID)
        }
    }
    @Published var isMirrored = false {
        didSet {
            guard isMirrored != oldValue else { return }
            persistIsMirrored(isMirrored)
            notifyMenuNeedsUpdate()
        }
    }
    @Published var quality: CameraQuality = .high {
        didSet {
            guard quality != oldValue else { return }
            persistQuality(quality)
            notifyMenuNeedsUpdate()
            updateVideoSessionQuality()
        }
    }
    @Published var isLevelMeterEnabled = true {
        didSet {
            guard isLevelMeterEnabled != oldValue else { return }
            persistIsLevelMeterEnabled(isLevelMeterEnabled)
            if !isLevelMeterEnabled {
                if isDemo { stopDemoAudioTimer() }
                setAudioLevels([])
            } else if !isMicrophoneOff {
                if isDemo {
                    startDemoAudioTimer()
                } else {
                    setAudioLevels([0])
                }
            }
            notifyMenuNeedsUpdate()
        }
    }

    let isDemo: Bool

    let session = AVCaptureSession()

    private let videoSessionQueue = DispatchQueue(label: "local.cameline.video-session")
    private let audioSession = AVCaptureSession()
    private let audioSessionQueue = DispatchQueue(label: "local.cameline.audio-session")
    private let audioSampleQueue = DispatchQueue(label: "local.cameline.audio-sample")
    private let photoOutput = AVCapturePhotoOutput()
    private let audioPreviewOutput = AVCaptureAudioPreviewOutput()
    private let audioDataOutput = AVCaptureAudioDataOutput()
    private let photoDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    private let meterFloorDecibel: Float = -50
    private let meterGamma: Float = 0.7
    private let audioMeterSmoothingKeep: Float = 0.72
    private let audioMeterSmoothingAdd: Float = 0.28
    private let audioMeterChangeEpsilon: Float = 0.004
    private let audioMeterZeroSnapThreshold: Float = 0.012
    private let audioMeterPublishMinimumInterval: TimeInterval = 1.0 / 60.0
    private let audioMeterUpdateStride = 1
    private var currentVideoInput: AVCaptureDeviceInput?
    private var currentAudioInput: AVCaptureDeviceInput?
    private var demoAudioTimer: Timer?
    private var demoAudioPhase: Float = 0
    private var audioMeterUpdateCounter = 0
    private var lastAudioMeterPublishUptime: TimeInterval = 0
    private var notificationObservers: [NSObjectProtocol] = []
    private var inFlightPhotoProcessors: [PhotoCaptureProcessor] = []

    var isCameraOff: Bool {
        selectedCameraID.isEmpty || selectedCameraID == Self.offCameraID
    }

    var isMicrophoneOff: Bool {
        selectedMicrophoneID.isEmpty || selectedMicrophoneID == Self.offMicrophoneID
    }

    var isDefaultMicrophoneSelected: Bool {
        selectedMicrophoneID == Self.defaultMicrophoneID
    }

    var defaultMicrophoneDevice: AVCaptureDevice? {
        AVCaptureDevice.default(for: .audio)
    }

    var defaultMicrophoneName: String {
        if isDemo { return DemoMode.microphones[0].name }
        return defaultMicrophoneDevice?.localizedName ?? L10n.text("status.disconnected")
    }

    var selectedCamera: CameraInfo? {
        cameras.first { $0.id == selectedCameraID }
    }

    var selectedMicrophone: MicrophoneInfo? {
        microphones.first { $0.id == selectedMicrophoneID }
    }

    var selectedCameraTitle: String {
        if isCameraOff {
            return L10n.text("common.off")
        }

        return selectedCamera?.name ?? L10n.text("status.unselected")
    }

    var selectedMicrophoneTitle: String {
        if isMicrophoneOff {
            return L10n.text("common.off")
        }

        if isDefaultMicrophoneSelected {
            return L10n.format("source.default_microphone_format", defaultMicrophoneName)
        }

        return selectedMicrophone?.name ?? L10n.text("status.unselected")
    }

    var selectedSourceTitle: String {
        L10n.format("window.source_title_format", selectedCameraTitle, selectedMicrophoneTitle)
    }

    var shouldShowPreview: Bool {
        if isDemo { return !isCameraOff && selectedCamera != nil }
        return cameraAccessState == .authorized && !isCameraOff && selectedCamera != nil
    }

    var shouldShowLevelMeter: Bool {
        if isDemo { return isLevelMeterEnabled && !isMicrophoneOff }
        return isLevelMeterEnabled && !isMicrophoneOff && microphoneAccessState == .authorized
    }

    var canCapturePhoto: Bool {
        if isDemo { return false }
        return shouldShowPreview && !isCapturingPhoto
    }

    override init() {
        isDemo = DemoMode.isEnabled
        super.init()
        if isDemo {
            setupDemo()
        } else {
            restorePersistedPreferences()
            restorePersistedDeviceSelections()
            observeDeviceChanges()
            updateVideoAccessState()
            updateMicrophoneAccessState()
            requestCameraAccessIfNeeded()
            requestMicrophoneAccessIfNeeded()
            refreshCameras()
            refreshMicrophones()
        }
    }

    deinit {
        demoAudioTimer?.invalidate()
        notificationObservers.forEach(NotificationCenter.default.removeObserver)

        videoSessionQueue.async { [session] in
            if session.isRunning {
                session.stopRunning()
            }
        }

        audioSessionQueue.async { [audioSession, audioDataOutput] in
            audioDataOutput.setSampleBufferDelegate(nil, queue: nil)
            if audioSession.isRunning {
                audioSession.stopRunning()
            }
        }
    }

    func refreshCameras() {
        guard !isDemo else { return }
        let discoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: [
                .external,
                .builtInWideAngleCamera,
                .continuityCamera,
                .deskViewCamera
            ],
            mediaType: .video,
            position: .unspecified
        )

        let nextCameras = discoverySession.devices
            .map {
                CameraInfo(
                    id: $0.uniqueID,
                    name: $0.localizedName,
                    modelID: $0.modelID,
                    position: $0.position
                )
            }
            .sorted { lhs, rhs in
                lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }

        DispatchQueue.main.async {
            self.cameras = nextCameras
            self.errorMessage = nil

            if self.selectedCameraID == Self.offCameraID {
                self.stopVideoSession()
                return
            }

            if !self.selectedCameraID.isEmpty,
               nextCameras.contains(where: { $0.id == self.selectedCameraID }) {
                self.configureVideoSession(for: self.selectedCameraID)
                return
            }

            self.selectedCameraID = Self.offCameraID
            self.stopVideoSession()
        }
    }

    func refreshMicrophones() {
        guard !isDemo else { return }
        let discoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone],
            mediaType: .audio,
            position: .unspecified
        )

        var discoveredDevices = discoverySession.devices
        if discoveredDevices.isEmpty, let defaultAudio = AVCaptureDevice.default(for: .audio) {
            discoveredDevices = [defaultAudio]
        }

        var uniqueDevices: [String: AVCaptureDevice] = [:]
        for device in discoveredDevices {
            uniqueDevices[device.uniqueID] = device
        }

        let nextMicrophones = uniqueDevices.values
            .map {
                MicrophoneInfo(
                    id: $0.uniqueID,
                    name: $0.localizedName,
                    modelID: $0.modelID,
                    deviceType: $0.deviceType
                )
            }
            .sorted { lhs, rhs in
                lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }

        DispatchQueue.main.async {
            self.microphones = nextMicrophones

            if self.selectedMicrophoneID == Self.offMicrophoneID {
                self.stopAudioSession()
                return
            }

            if self.selectedMicrophoneID == Self.defaultMicrophoneID {
                self.configureAudioSession(for: Self.defaultMicrophoneID)
                return
            }

            if !self.selectedMicrophoneID.isEmpty,
               nextMicrophones.contains(where: { $0.id == self.selectedMicrophoneID }) {
                self.configureAudioSession(for: self.selectedMicrophoneID)
                return
            }

            self.selectedMicrophoneID = Self.offMicrophoneID
            self.stopAudioSession()
        }
    }

    func capturePhoto() {
        guard cameraAccessState == .authorized else {
            publishError(L10n.text("error.camera_access_not_allowed"))
            return
        }

        guard canCapturePhoto, let camera = selectedCamera else { return }

        let fileURL: URL
        do {
            fileURL = try makePhotoFileURL(cameraName: camera.name)
        } catch {
            publishError(error.localizedDescription)
            return
        }

        isCapturingPhoto = true
        captureMessage = nil
        let mirrored = isMirrored

        videoSessionQueue.async { [weak self] in
            guard let self else { return }

            guard self.currentVideoInput != nil,
                  self.session.outputs.contains(where: { $0 === self.photoOutput }) else {
                self.finishCapture(.failure(CapturePhotoError.outputUnavailable))
                return
            }

            if !self.session.isRunning {
                self.session.startRunning()
            }

            self.applyPhotoMirroring(mirrored)

            let settings: AVCapturePhotoSettings
            if self.photoOutput.availablePhotoCodecTypes.contains(.jpeg) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            } else {
                settings = AVCapturePhotoSettings()
            }

            let processor = PhotoCaptureProcessor(fileURL: fileURL) { [weak self] processor, result in
                guard let self else { return }
                self.videoSessionQueue.async {
                    self.inFlightPhotoProcessors.removeAll { $0 === processor }
                }
                self.finishCapture(result)
            }
            self.inFlightPhotoProcessors.append(processor)
            self.photoOutput.capturePhoto(with: settings, delegate: processor)
        }
    }

    func selectOffCamera() {
        errorMessage = nil
        captureMessage = nil

        if selectedCameraID == Self.offCameraID {
            stopVideoSession()
        } else {
            selectedCameraID = Self.offCameraID
        }
    }

    func selectCamera(id: String) {
        guard id != Self.offCameraID else {
            selectOffCamera()
            return
        }

        selectedCameraID = id
    }

    func selectOffMicrophone() {
        if selectedMicrophoneID == Self.offMicrophoneID {
            stopAudioSession()
        } else {
            selectedMicrophoneID = Self.offMicrophoneID
        }
    }

    func selectMicrophone(id: String) {
        guard id != Self.offMicrophoneID else {
            selectOffMicrophone()
            return
        }

        guard id != Self.defaultMicrophoneID else {
            selectDefaultMicrophone()
            return
        }

        selectedMicrophoneID = id
    }

    func selectDefaultMicrophone() {
        selectedMicrophoneID = Self.defaultMicrophoneID
    }

    func toggleMirroring() {
        isMirrored.toggle()
    }

    func setQuality(_ nextQuality: CameraQuality) {
        quality = nextQuality
    }

    func toggleSidebarVisibility() {
        isSidebarVisible.toggle()
    }

    func toggleLevelMeterVisibility() {
        isLevelMeterEnabled.toggle()
    }

    func requestCameraAccessIfNeeded() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAccessState = .authorized
        case .notDetermined:
            cameraAccessState = .notDetermined
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.cameraAccessState = granted ? .authorized : .denied
                    self?.refreshCameras()
                }
            }
        case .denied:
            cameraAccessState = .denied
            stopVideoSession()
        case .restricted:
            cameraAccessState = .restricted
            stopVideoSession()
        @unknown default:
            cameraAccessState = .unknown
            stopVideoSession()
        }
    }

    func requestMicrophoneAccessIfNeeded() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            microphoneAccessState = .authorized
        case .notDetermined:
            microphoneAccessState = .notDetermined
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.microphoneAccessState = granted ? .authorized : .denied
                    self?.refreshMicrophones()
                }
            }
        case .denied:
            microphoneAccessState = .denied
            stopAudioSession()
        case .restricted:
            microphoneAccessState = .restricted
            stopAudioSession()
        @unknown default:
            microphoneAccessState = .unknown
            stopAudioSession()
        }
    }

    private func updateVideoAccessState() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAccessState = .authorized
        case .notDetermined:
            cameraAccessState = .notDetermined
        case .denied:
            cameraAccessState = .denied
        case .restricted:
            cameraAccessState = .restricted
        @unknown default:
            cameraAccessState = .unknown
        }
    }

    private func updateMicrophoneAccessState() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            microphoneAccessState = .authorized
        case .notDetermined:
            microphoneAccessState = .notDetermined
        case .denied:
            microphoneAccessState = .denied
        case .restricted:
            microphoneAccessState = .restricted
        @unknown default:
            microphoneAccessState = .unknown
        }
    }

    private func observeDeviceChanges() {
        let center = NotificationCenter.default
        notificationObservers = [
            center.addObserver(
                forName: .AVCaptureDeviceWasConnected,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.refreshCameras()
                self?.refreshMicrophones()
            },
            center.addObserver(
                forName: .AVCaptureDeviceWasDisconnected,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.refreshCameras()
                self?.refreshMicrophones()
            }
        ]
    }

    private func configureVideoSession(for cameraID: String) {
        guard !isDemo else { return }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            stopVideoSession()
            return
        }

        guard !cameraID.isEmpty, cameraID != Self.offCameraID else {
            stopVideoSession()
            return
        }

        let preset = quality.sessionPreset

        videoSessionQueue.async { [weak self] in
            guard let self else { return }

            self.session.beginConfiguration()
            self.applySessionPreset(preset)

            if let currentInput = self.currentVideoInput {
                self.session.removeInput(currentInput)
                self.currentVideoInput = nil
            }

            guard let device = AVCaptureDevice(uniqueID: cameraID) else {
                self.session.commitConfiguration()
                self.publishError(L10n.text("error.camera_not_found"))
                self.stopVideoSession()
                return
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                if self.session.canAddInput(input) {
                    self.session.addInput(input)
                    self.currentVideoInput = input
                } else {
                    self.publishError(L10n.text("error.camera_not_addable"))
                }
            } catch {
                self.publishError(error.localizedDescription)
            }

            if !self.session.outputs.contains(where: { $0 === self.photoOutput }) {
                if self.session.canAddOutput(self.photoOutput) {
                    self.session.addOutput(self.photoOutput)
                } else {
                    self.publishError(L10n.text("error.capture_output_not_addable"))
                }
            }

            self.session.commitConfiguration()

            if self.currentVideoInput != nil {
                self.publishError(nil)
                if !self.session.isRunning {
                    self.session.startRunning()
                }
            } else if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private func configureAudioSession(for microphoneID: String) {
        if isDemo {
            if microphoneID == Self.offMicrophoneID || microphoneID.isEmpty {
                stopDemoAudioTimer()
                setAudioLevels([])
            } else if isLevelMeterEnabled {
                startDemoAudioTimer()
            }
            return
        }
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            stopAudioSession()
            return
        }

        guard !microphoneID.isEmpty, microphoneID != Self.offMicrophoneID else {
            stopAudioSession()
            return
        }

        audioSessionQueue.async { [weak self] in
            guard let self else { return }

            self.audioSession.beginConfiguration()

            if let currentInput = self.currentAudioInput {
                self.audioSession.removeInput(currentInput)
                self.currentAudioInput = nil
            }

            let device: AVCaptureDevice?
            if microphoneID == Self.defaultMicrophoneID {
                device = AVCaptureDevice.default(for: .audio)
            } else {
                device = AVCaptureDevice(uniqueID: microphoneID)
            }

            guard let device else {
                self.audioSession.commitConfiguration()
                self.stopAudioSession()
                return
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                if self.audioSession.canAddInput(input) {
                    self.audioSession.addInput(input)
                    self.currentAudioInput = input
                }
            } catch {
                self.publishError(error.localizedDescription)
            }

            if !self.audioSession.outputs.contains(where: { $0 === self.audioPreviewOutput }) {
                if self.audioSession.canAddOutput(self.audioPreviewOutput) {
                    self.audioPreviewOutput.outputDeviceUniqueID = nil
                    self.audioPreviewOutput.volume = 1.0
                    self.audioSession.addOutput(self.audioPreviewOutput)
                }
            }

            if !self.audioSession.outputs.contains(where: { $0 === self.audioDataOutput }) {
                if self.audioSession.canAddOutput(self.audioDataOutput) {
                    self.audioDataOutput.setSampleBufferDelegate(self, queue: self.audioSampleQueue)
                    self.audioSession.addOutput(self.audioDataOutput)
                }
            } else {
                self.audioDataOutput.setSampleBufferDelegate(self, queue: self.audioSampleQueue)
            }

            self.audioSession.commitConfiguration()

            if self.currentAudioInput != nil {
                if self.isLevelMeterEnabled {
                    DispatchQueue.main.async {
                        self.setAudioLevels([0])
                    }
                }
                if !self.audioSession.isRunning {
                    self.audioSession.startRunning()
                }
            } else if self.audioSession.isRunning {
                self.audioSession.stopRunning()
            }
        }
    }

    private func updateVideoSessionQuality() {
        let preset = quality.sessionPreset
        videoSessionQueue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            self.applySessionPreset(preset)
            self.session.commitConfiguration()
        }
    }

    private func applySessionPreset(_ preset: AVCaptureSession.Preset) {
        if session.canSetSessionPreset(preset) {
            session.sessionPreset = preset
        } else if session.canSetSessionPreset(.high) {
            session.sessionPreset = .high
        }
    }

    private func applyPhotoMirroring(_ mirrored: Bool) {
        guard let connection = photoOutput.connection(with: .video),
              connection.isVideoMirroringSupported else {
            return
        }

        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = mirrored
    }

    private func stopVideoSession() {
        videoSessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }

            if let currentInput = self.currentVideoInput {
                self.session.beginConfiguration()
                self.session.removeInput(currentInput)
                self.currentVideoInput = nil
                self.session.commitConfiguration()
            }
        }
    }

    private func stopAudioSession() {
        audioSessionQueue.async { [weak self] in
            guard let self else { return }
            if self.audioSession.isRunning {
                self.audioSession.stopRunning()
            }

            if let currentInput = self.currentAudioInput {
                self.audioSession.beginConfiguration()
                self.audioSession.removeInput(currentInput)
                self.currentAudioInput = nil
                self.audioSession.commitConfiguration()
            }

            self.audioDataOutput.setSampleBufferDelegate(nil, queue: nil)
            self.audioMeterUpdateCounter = 0
            self.lastAudioMeterPublishUptime = 0
            DispatchQueue.main.async {
                self.setAudioLevels([])
            }
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard output === audioDataOutput else { return }
        guard microphoneAccessState == .authorized else { return }
        guard isLevelMeterEnabled else { return }
        guard !isMicrophoneOff else { return }
        audioMeterUpdateCounter += 1
        if audioMeterUpdateCounter < audioMeterUpdateStride {
            return
        }
        audioMeterUpdateCounter = 0

        let channels = connection.audioChannels
        let nowUptime = ProcessInfo.processInfo.systemUptime
        if nowUptime - lastAudioMeterPublishUptime < audioMeterPublishMinimumInterval {
            return
        }
        lastAudioMeterPublishUptime = nowUptime

        var primaryLevel: Float = 0
        var secondaryLevel: Float = 0
        var channelCount = 1

        if let firstChannel = channels.first {
            primaryLevel = normalizedPowerLevel(from: firstChannel.averagePowerLevel)
            channelCount = 1
        }
        if channels.count > 1 {
            secondaryLevel = normalizedPowerLevel(from: channels[1].averagePowerLevel)
            channelCount = 2
        }

        DispatchQueue.main.async { [weak self] in
            self?.updateSmoothedAudioLevels(
                primary: primaryLevel,
                secondary: secondaryLevel,
                channelCount: channelCount
            )
        }
    }

    private func normalizedPowerLevel(from decibel: Float) -> Float {
        let clampedDecibel = min(max(decibel, meterFloorDecibel), 0)
        let normalized = (clampedDecibel - meterFloorDecibel) / abs(meterFloorDecibel)
        return pow(normalized, meterGamma)
    }

    private func updateSmoothedAudioLevels(primary: Float, secondary: Float, channelCount: Int) {
        let normalizedPrimary = min(max(primary, 0), 1)
        let normalizedSecondary = min(max(secondary, 0), 1)
        let normalizedCount = min(max(channelCount, 1), 2)
        let currentLevels = audioLevelsStream.value

        if currentLevels.count != normalizedCount {
            setAudioLevels(normalizedCount == 1
                ? [normalizedPrimary]
                : [normalizedPrimary, normalizedSecondary])
            return
        }

        var nextLevels = currentLevels
        nextLevels[0] = (currentLevels[0] * audioMeterSmoothingKeep) + (normalizedPrimary * audioMeterSmoothingAdd)
        if normalizedCount == 2 {
            nextLevels[1] = (currentLevels[1] * audioMeterSmoothingKeep) + (normalizedSecondary * audioMeterSmoothingAdd)
        }
        nextLevels = nextLevels.map { snapToZeroIfNeeded($0) }

        if hasMeaningfulAudioLevelChange(from: currentLevels, to: nextLevels) {
            setAudioLevels(nextLevels)
        }
    }

    private func hasMeaningfulAudioLevelChange(from current: [Float], to next: [Float]) -> Bool {
        guard current.count == next.count else { return true }

        for index in current.indices {
            if current[index] > 0, next[index] == 0 {
                return true
            }
            if abs(current[index] - next[index]) >= audioMeterChangeEpsilon {
                return true
            }
        }

        return false
    }

    private func snapToZeroIfNeeded(_ value: Float) -> Float {
        if value < audioMeterZeroSnapThreshold {
            return 0
        }
        return value
    }

    private func setAudioLevels(_ levels: [Float]) {
        let current = audioLevelsStream.value
        guard hasMeaningfulAudioLevelChange(from: current, to: levels) else {
            return
        }
        audioLevelsStream.send(levels)
    }

    private func restorePersistedDeviceSelections() {
        let persistedCameraID = UserDefaults.standard.string(forKey: DefaultsKey.selectedCameraID)
        selectedCameraID = normalizePersistedCameraID(persistedCameraID)

        let persistedMicrophoneID = UserDefaults.standard.string(forKey: DefaultsKey.selectedMicrophoneID)
        selectedMicrophoneID = normalizePersistedMicrophoneID(persistedMicrophoneID)
    }

    private func restorePersistedPreferences() {
        if UserDefaults.standard.object(forKey: DefaultsKey.isMirrored) != nil {
            isMirrored = UserDefaults.standard.bool(forKey: DefaultsKey.isMirrored)
        }

        if let persistedQualityRaw = UserDefaults.standard.string(forKey: DefaultsKey.cameraQuality),
           let persistedQuality = CameraQuality(rawValue: persistedQualityRaw) {
            quality = persistedQuality
        }

        if UserDefaults.standard.object(forKey: DefaultsKey.isLevelMeterEnabled) != nil {
            isLevelMeterEnabled = UserDefaults.standard.bool(forKey: DefaultsKey.isLevelMeterEnabled)
        }
    }

    private func persistSelectedCameraID(_ id: String) {
        guard !isDemo else { return }
        let persisted = normalizePersistedCameraID(id)
        UserDefaults.standard.set(persisted, forKey: DefaultsKey.selectedCameraID)
    }

    private func persistSelectedMicrophoneID(_ id: String) {
        guard !isDemo else { return }
        let persisted = normalizePersistedMicrophoneID(id)
        UserDefaults.standard.set(persisted, forKey: DefaultsKey.selectedMicrophoneID)
    }

    private func persistIsMirrored(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: DefaultsKey.isMirrored)
    }

    private func persistQuality(_ value: CameraQuality) {
        UserDefaults.standard.set(value.rawValue, forKey: DefaultsKey.cameraQuality)
    }

    private func persistIsLevelMeterEnabled(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: DefaultsKey.isLevelMeterEnabled)
    }

    private func normalizePersistedCameraID(_ rawID: String?) -> String {
        guard let rawID, !rawID.isEmpty else {
            return Self.offCameraID
        }
        return rawID
    }

    private func normalizePersistedMicrophoneID(_ rawID: String?) -> String {
        guard let rawID, !rawID.isEmpty else {
            return Self.offMicrophoneID
        }

        if rawID == Self.defaultMicrophoneID {
            return Self.defaultMicrophoneID
        }
        if rawID == Self.offMicrophoneID {
            return Self.offMicrophoneID
        }
        return rawID
    }

    private func setupDemo() {
        cameraAccessState = .authorized
        microphoneAccessState = .authorized
        cameras = DemoMode.cameras
        microphones = DemoMode.microphones
        selectedCameraID = DemoMode.cameras[0].id
        selectedMicrophoneID = DemoMode.microphones[0].id
    }

    private func startDemoAudioTimer() {
        demoAudioTimer?.invalidate()
        demoAudioTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.demoAudioPhase += 0.12
            let primary = 0.75 + sin(self.demoAudioPhase) * 0.05
            let secondary = 0.72 + cos(self.demoAudioPhase * 0.73) * 0.04
            self.audioLevelsStream.send([primary, secondary])
        }
    }

    private func stopDemoAudioTimer() {
        demoAudioTimer?.invalidate()
        demoAudioTimer = nil
    }

    private func publishError(_ message: String?) {
        DispatchQueue.main.async {
            self.errorMessage = message
        }
    }

    private func makePhotoFileURL(cameraName: String) throws -> URL {
        guard let desktopURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first else {
            throw CapturePhotoError.desktopUnavailable
        }

        let timestamp = photoDateFormatter.string(from: Date())
        let safeCameraName = sanitizedFileComponent(cameraName)
        let baseName = "cameline_\(timestamp)_\(safeCameraName)"
        var fileURL = desktopURL.appendingPathComponent("\(baseName).jpg")
        var suffix = 2

        while FileManager.default.fileExists(atPath: fileURL.path) {
            fileURL = desktopURL.appendingPathComponent("\(baseName)_\(suffix).jpg")
            suffix += 1
        }

        return fileURL
    }

    private func sanitizedFileComponent(_ value: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let cleaned = value
            .components(separatedBy: invalidCharacters)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return cleaned.isEmpty ? "camera" : cleaned
    }

    private func finishCapture(_ result: Result<URL, Error>) {
        DispatchQueue.main.async {
            self.isCapturingPhoto = false
            self.notifyMenuNeedsUpdate()

            switch result {
            case .success(let url):
                self.errorMessage = nil
                self.captureMessage = L10n.format("capture.saved_format", url.lastPathComponent)
                let message = self.captureMessage
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    if self.captureMessage == message {
                        self.captureMessage = nil
                    }
                }
            case .failure(let error):
                self.captureMessage = nil
                self.errorMessage = error.localizedDescription
            }
        }
    }

    private func notifyMenuNeedsUpdate() {
        NotificationCenter.default.post(name: .camelineMenuNeedsUpdate, object: self)
    }
}
