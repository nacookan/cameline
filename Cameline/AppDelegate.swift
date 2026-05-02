import AppKit
import SwiftUI

final class CamelineAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation, NSWindowDelegate {
    private var windowControllers: [NSWindowController] = []
    private var viewSidebarItem: NSMenuItem?
    private var offCameraItem: NSMenuItem?
    private var cameraSlotItems: [NSMenuItem] = []
    private var extraCameraItems: [NSMenuItem] = []
    private var cameraMenu: NSMenu?
    private var offMicrophoneItem: NSMenuItem?
    private var defaultMicrophoneItem: NSMenuItem?
    private var microphoneSlotItems: [NSMenuItem] = []
    private var extraMicrophoneItems: [NSMenuItem] = []
    private var microphoneMenu: NSMenu?
    private var mirrorItem: NSMenuItem?
    private var captureItem: NSMenuItem?
    private var highQualityItem: NSMenuItem?
    private var lowQualityItem: NSMenuItem?
    private var levelMeterItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMenuNeedsUpdate(_:)),
            name: .camelineMenuNeedsUpdate,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWindowDidEnterFullScreen(_:)),
            name: NSWindow.didEnterFullScreenNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWindowDidExitFullScreen(_:)),
            name: NSWindow.didExitFullScreenNotification,
            object: nil
        )
        configureApplicationIcon()
        installMainMenu()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            self?.syncWindowTitles()
            self?.updateMenuState()
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        updateMenuState()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        updateMenuItemState(menuItem)

        switch menuItem.action {
        case #selector(selectCameraSlot(_:)):
            guard let index = menuItem.representedObject as? Int else { return false }
            return activeViewModel?.cameras.indices.contains(index) == true
        case #selector(selectMicrophoneSlot(_:)):
            guard let index = menuItem.representedObject as? Int else { return false }
            return activeViewModel?.microphones.indices.contains(index) == true
        case #selector(selectOffCamera(_:)),
             #selector(selectOffMicrophone(_:)),
             #selector(selectDefaultMicrophone(_:)),
             #selector(selectCameraByID(_:)),
             #selector(selectMicrophoneByID(_:)),
             #selector(refreshCameras(_:)),
             #selector(refreshMicrophones(_:)),
             #selector(toggleMirror(_:)),
             #selector(setHighQuality(_:)),
             #selector(setLowQuality(_:)),
             #selector(toggleLevelMeter(_:)),
             #selector(toggleSidebar(_:)):
            return activeViewModel != nil
        case #selector(capturePhoto(_:)):
            return activeViewModel?.canCapturePhoto == true
        default:
            return true
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        windowControllers.removeAll { $0.window === window }
    }

    func updateMenuForActiveWindow() {
        updateMenuState()
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        appItem.submenu = makeApplicationMenu()
        mainMenu.addItem(appItem)

        let fileItem = NSMenuItem(title: L10n.text("menu.file"), action: nil, keyEquivalent: "")
        fileItem.submenu = makeFileMenu()
        mainMenu.addItem(fileItem)

        let viewItem = NSMenuItem(title: L10n.text("menu.view"), action: nil, keyEquivalent: "")
        viewItem.submenu = makeViewMenu()
        mainMenu.addItem(viewItem)

        let cameraItem = NSMenuItem(title: L10n.text("menu.camera"), action: nil, keyEquivalent: "")
        cameraItem.submenu = makeCameraMenu()
        mainMenu.addItem(cameraItem)

        let microphoneItem = NSMenuItem(title: L10n.text("menu.microphone"), action: nil, keyEquivalent: "")
        microphoneItem.submenu = makeMicrophoneMenu()
        mainMenu.addItem(microphoneItem)

        let windowItem = NSMenuItem(title: L10n.text("menu.window"), action: nil, keyEquivalent: "")
        let windowMenu = makeWindowMenu()
        windowItem.submenu = windowMenu
        mainMenu.addItem(windowItem)

        let helpItem = NSMenuItem(title: L10n.text("menu.help"), action: nil, keyEquivalent: "")
        let helpMenu = makeHelpMenu()
        helpItem.submenu = helpMenu
        mainMenu.addItem(helpItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
        NSApp.helpMenu = helpMenu
        updateMenuState()
    }

    private func makeApplicationMenu() -> NSMenu {
        let menu = NSMenu(title: "Cameline")
        menu.delegate = self
        menu.addItem(menuItem(L10n.text("menu.app.about"), action: #selector(showAbout(_:))))
        menu.addItem(.separator())
        menu.addItem(menuItem(L10n.text("menu.app.quit"), action: #selector(quit(_:)), key: "q"))
        return menu
    }

    private func makeFileMenu() -> NSMenu {
        let menu = NSMenu(title: L10n.text("menu.file"))
        menu.delegate = self
        menu.addItem(menuItem(L10n.text("menu.file.new_window"), action: #selector(newWindow(_:)), key: "n"))
        menu.addItem(menuItem(L10n.text("menu.file.close_window"), action: #selector(closeWindow(_:)), key: "w"))
        return menu
    }

    private func makeViewMenu() -> NSMenu {
        let menu = NSMenu(title: L10n.text("menu.view"))
        menu.delegate = self
        viewSidebarItem = menuItem(L10n.text("menu.view.hide_device_list"), action: #selector(toggleSidebar(_:)), key: "b", modifiers: [.command, .option])
        menu.addItem(viewSidebarItem!)
        return menu
    }

    private func makeCameraMenu() -> NSMenu {
        let menu = NSMenu(title: L10n.text("menu.camera"))
        menu.delegate = self
        cameraMenu = menu

        offCameraItem = menuItem(L10n.text("common.off"), action: #selector(selectOffCamera(_:)), key: "0")
        menu.addItem(offCameraItem!)
        menu.addItem(.separator())

        cameraSlotItems = (0..<9).map { index in
            let item = menuItem(L10n.format("menu.camera.slot", index + 1), action: #selector(selectCameraSlot(_:)), key: "\(index + 1)")
            item.representedObject = index
            menu.addItem(item)
            return item
        }

        menu.addItem(.separator())
        menu.addItem(menuItem(L10n.text("menu.camera.refresh_list"), action: #selector(refreshCameras(_:)), key: "r"))
        mirrorItem = menuItem(L10n.text("common.mirror"), action: #selector(toggleMirror(_:)), key: "m")
        menu.addItem(mirrorItem!)
        captureItem = menuItem(L10n.text("common.capture"), action: #selector(capturePhoto(_:)), key: " ")
        menu.addItem(captureItem!)
        menu.addItem(.separator())

        highQualityItem = menuItem(CameraQuality.high.title, action: #selector(setHighQuality(_:)), key: "h")
        lowQualityItem = menuItem(CameraQuality.low.title, action: #selector(setLowQuality(_:)), key: "l")
        menu.addItem(highQualityItem!)
        menu.addItem(lowQualityItem!)

        return menu
    }

    private func makeMicrophoneMenu() -> NSMenu {
        let menu = NSMenu(title: L10n.text("menu.microphone"))
        menu.delegate = self
        microphoneMenu = menu

        offMicrophoneItem = menuItem(L10n.text("common.off"), action: #selector(selectOffMicrophone(_:)), key: "0", modifiers: [.command, .shift])
        menu.addItem(offMicrophoneItem!)
        defaultMicrophoneItem = menuItem(
            L10n.text("microphone.default_input"),
            action: #selector(selectDefaultMicrophone(_:)),
            key: "d",
            modifiers: [.command, .shift]
        )
        menu.addItem(defaultMicrophoneItem!)
        menu.addItem(.separator())

        microphoneSlotItems = (0..<9).map { index in
            let item = menuItem(
                L10n.format("menu.microphone.slot", index + 1),
                action: #selector(selectMicrophoneSlot(_:)),
                key: "\(index + 1)",
                modifiers: [.command, .shift]
            )
            item.representedObject = index
            menu.addItem(item)
            return item
        }

        menu.addItem(.separator())
        menu.addItem(menuItem(L10n.text("menu.microphone.refresh_list"), action: #selector(refreshMicrophones(_:)), key: "r", modifiers: [.command, .shift]))
        levelMeterItem = menuItem(L10n.text("common.level_meter"), action: #selector(toggleLevelMeter(_:)), key: "v", modifiers: [.command, .shift])
        menu.addItem(levelMeterItem!)

        return menu
    }

    private func makeWindowMenu() -> NSMenu {
        let menu = NSMenu(title: L10n.text("menu.window"))
        menu.delegate = self
        menu.addItem(responderMenuItem(L10n.text("menu.window.minimize"), action: #selector(NSWindow.performMiniaturize(_:)), key: "m"))
        menu.addItem(responderMenuItem(L10n.text("menu.window.zoom"), action: #selector(NSWindow.performZoom(_:))))
        menu.addItem(.separator())
        menu.addItem(responderMenuItem(L10n.text("menu.window.bring_all_to_front"), action: #selector(NSApplication.arrangeInFront(_:))))
        return menu
    }

    private func makeHelpMenu() -> NSMenu {
        let menu = NSMenu(title: L10n.text("menu.help"))
        menu.delegate = self
        menu.addItem(menuItem(L10n.text("menu.help.open_help"), action: #selector(openHelpViewer(_:)), key: "?"))
        return menu
    }

    private func menuItem(
        _ title: String,
        action: Selector,
        key: String = "",
        modifiers: NSEvent.ModifierFlags = [.command]
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        item.keyEquivalentModifierMask = key.isEmpty ? [] : modifiers
        return item
    }

    private func responderMenuItem(
        _ title: String,
        action: Selector,
        key: String = "",
        modifiers: NSEvent.ModifierFlags = [.command]
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = nil
        item.keyEquivalentModifierMask = key.isEmpty ? [] : modifiers
        return item
    }

    private func updateMenuState() {
        syncWindowTitles()

        guard let viewModel = activeViewModel else {
            extraCameraItems.forEach { cameraMenu?.removeItem($0) }
            extraCameraItems.removeAll()
            extraMicrophoneItems.forEach { microphoneMenu?.removeItem($0) }
            extraMicrophoneItems.removeAll()
            viewSidebarItem?.title = L10n.text("menu.view.show_device_list")
            offCameraItem?.state = .off
            cameraSlotItems.forEach {
                $0.isHidden = true
                $0.state = .off
            }
            offMicrophoneItem?.state = .off
            defaultMicrophoneItem?.state = .off
            defaultMicrophoneItem?.title = L10n.text("microphone.default_input")
            microphoneSlotItems.forEach {
                $0.isHidden = true
                $0.state = .off
            }
            mirrorItem?.state = .off
            captureItem?.isEnabled = false
            highQualityItem?.state = .off
            lowQualityItem?.state = .off
            levelMeterItem?.state = .off
            return
        }

        viewSidebarItem?.title = viewModel.isSidebarVisible ? L10n.text("menu.view.hide_device_list") : L10n.text("menu.view.show_device_list")
        offCameraItem?.state = viewModel.isCameraOff ? .on : .off
        offMicrophoneItem?.state = viewModel.isMicrophoneOff ? .on : .off
        defaultMicrophoneItem?.state = viewModel.isDefaultMicrophoneSelected ? .on : .off
        defaultMicrophoneItem?.title = L10n.format("microphone.default_input_with_name", viewModel.defaultMicrophoneName)
        mirrorItem?.state = viewModel.isMirrored ? .on : .off
        captureItem?.isEnabled = viewModel.canCapturePhoto
        highQualityItem?.state = viewModel.quality == .high ? .on : .off
        lowQualityItem?.state = viewModel.quality == .low ? .on : .off
        levelMeterItem?.state = viewModel.isLevelMeterEnabled ? .on : .off

        for (index, item) in cameraSlotItems.enumerated() {
            guard viewModel.cameras.indices.contains(index) else {
                item.title = L10n.format("menu.camera.slot", index + 1)
                item.isHidden = true
                item.isEnabled = false
                item.state = .off
                continue
            }

            let camera = viewModel.cameras[index]
            item.title = camera.name
            item.isHidden = false
            item.isEnabled = true
            item.state = viewModel.selectedCameraID == camera.id ? .on : .off
        }

        for (index, item) in microphoneSlotItems.enumerated() {
            guard viewModel.microphones.indices.contains(index) else {
                item.title = L10n.format("menu.microphone.slot", index + 1)
                item.isHidden = true
                item.isEnabled = false
                item.state = .off
                continue
            }

            let microphone = viewModel.microphones[index]
            item.title = microphone.name
            item.isHidden = false
            item.isEnabled = true
            item.state = viewModel.selectedMicrophoneID == microphone.id ? .on : .off
        }

        rebuildExtraCameraItems(for: viewModel)
        rebuildExtraMicrophoneItems(for: viewModel)
    }

    private func updateMenuItemState(_ menuItem: NSMenuItem) {
        guard let viewModel = activeViewModel else { return }

        switch menuItem.action {
        case #selector(toggleSidebar(_:)):
            menuItem.title = viewModel.isSidebarVisible ? L10n.text("menu.view.hide_device_list") : L10n.text("menu.view.show_device_list")
        case #selector(selectOffCamera(_:)):
            menuItem.state = viewModel.isCameraOff ? .on : .off
        case #selector(selectOffMicrophone(_:)):
            menuItem.state = viewModel.isMicrophoneOff ? .on : .off
        case #selector(selectDefaultMicrophone(_:)):
            menuItem.title = L10n.format("microphone.default_input_with_name", viewModel.defaultMicrophoneName)
            menuItem.state = viewModel.isDefaultMicrophoneSelected ? .on : .off
        case #selector(selectCameraSlot(_:)):
            if let index = menuItem.representedObject as? Int,
               viewModel.cameras.indices.contains(index) {
                let camera = viewModel.cameras[index]
                menuItem.title = camera.name
                menuItem.state = viewModel.selectedCameraID == camera.id ? .on : .off
            }
        case #selector(selectMicrophoneSlot(_:)):
            if let index = menuItem.representedObject as? Int,
               viewModel.microphones.indices.contains(index) {
                let microphone = viewModel.microphones[index]
                menuItem.title = microphone.name
                menuItem.state = viewModel.selectedMicrophoneID == microphone.id ? .on : .off
            }
        case #selector(selectCameraByID(_:)):
            if let cameraID = menuItem.representedObject as? String {
                menuItem.state = viewModel.selectedCameraID == cameraID ? .on : .off
            }
        case #selector(selectMicrophoneByID(_:)):
            if let microphoneID = menuItem.representedObject as? String {
                menuItem.state = viewModel.selectedMicrophoneID == microphoneID ? .on : .off
            }
        case #selector(toggleMirror(_:)):
            menuItem.state = viewModel.isMirrored ? .on : .off
        case #selector(setHighQuality(_:)):
            menuItem.state = viewModel.quality == .high ? .on : .off
        case #selector(setLowQuality(_:)):
            menuItem.state = viewModel.quality == .low ? .on : .off
        case #selector(toggleLevelMeter(_:)):
            menuItem.state = viewModel.isLevelMeterEnabled ? .on : .off
        default:
            break
        }
    }

    private func rebuildExtraCameraItems(for viewModel: CamelineViewModel) {
        guard let cameraMenu else { return }

        extraCameraItems.forEach { cameraMenu.removeItem($0) }
        extraCameraItems.removeAll()

        let extraCameras = viewModel.cameras.dropFirst(9)
        guard !extraCameras.isEmpty,
              let insertionIndex = cameraMenu.items.firstIndex(where: { $0.action == #selector(refreshCameras(_:)) }) else {
            return
        }

        for (offset, camera) in extraCameras.enumerated() {
            let item = menuItem(camera.name, action: #selector(selectCameraByID(_:)), modifiers: [])
            item.representedObject = camera.id
            item.state = viewModel.selectedCameraID == camera.id ? .on : .off
            cameraMenu.insertItem(item, at: insertionIndex + offset)
            extraCameraItems.append(item)
        }
    }

    private func rebuildExtraMicrophoneItems(for viewModel: CamelineViewModel) {
        guard let microphoneMenu else { return }

        extraMicrophoneItems.forEach { microphoneMenu.removeItem($0) }
        extraMicrophoneItems.removeAll()

        let extraMicrophones = viewModel.microphones.dropFirst(9)
        guard !extraMicrophones.isEmpty,
              let insertionIndex = microphoneMenu.items.firstIndex(where: { $0.action == #selector(refreshMicrophones(_:)) }) else {
            return
        }

        for (offset, microphone) in extraMicrophones.enumerated() {
            let item = menuItem(microphone.name, action: #selector(selectMicrophoneByID(_:)), modifiers: [])
            item.representedObject = microphone.id
            item.state = viewModel.selectedMicrophoneID == microphone.id ? .on : .off
            microphoneMenu.insertItem(item, at: insertionIndex + offset)
            extraMicrophoneItems.append(item)
        }
    }

    private var activeViewModel: CamelineViewModel? {
        CamelineWindowRegistry.shared.viewModel(for: NSApp.keyWindow)
            ?? CamelineWindowRegistry.shared.viewModel(for: NSApp.mainWindow)
    }

    @objc private func showAbout(_ sender: Any?) {
        var options: [NSApplication.AboutPanelOptionKey: Any] = [:]
        if let icon = currentApplicationIcon() {
            options[.applicationIcon] = icon
        }
        options[.applicationName] = "Cameline"
        NSApp.orderFrontStandardAboutPanel(options: options)
    }

    private func configureApplicationIcon() {
        guard let icon = currentApplicationIcon() else { return }
        NSApp.applicationIconImage = icon
    }

    private func currentApplicationIcon() -> NSImage? {
        if let iconPath = Bundle.main.path(forResource: "AppIcon", ofType: "icns"),
           let icon = NSImage(contentsOfFile: iconPath),
           icon.isValid {
            return icon
        }

        if let catalogIcon = NSImage(named: NSImage.Name("AppIcon")),
           catalogIcon.isValid {
            return catalogIcon
        }

        if let appIcon = NSApp.applicationIconImage,
           appIcon.isValid {
            return appIcon
        }

        return nil
    }

    @objc private func quit(_ sender: Any?) {
        NSApp.terminate(nil)
    }

    @objc private func newWindow(_ sender: Any?) {
        let rootView = CamelineWindowRoot()
            .frame(
                minWidth: ChromeMetrics.windowMinimumSize.width,
                minHeight: ChromeMetrics.windowMinimumSize.height
            )
        let hostingController = NSHostingController(rootView: rootView)
        let window = NSWindow(contentViewController: hostingController)
        let controller = NSWindowController(window: window)

        window.title = L10n.format(
            "window.initial_title_format",
            L10n.text("common.off"),
            L10n.text("common.off")
        )
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.styleMask.insert(.fullSizeContentView)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.minSize = ChromeMetrics.windowMinimumSize
        window.toolbar = nil
        window.setContentSize(NSSize(width: 980, height: 620))
        window.center()
        window.delegate = self

        windowControllers.append(controller)
        controller.showWindow(nil)
        window.makeKeyAndOrderFront(nil)
        NSApp.changeWindowsItem(window, title: window.title, filename: false)
    }

    @objc private func closeWindow(_ sender: Any?) {
        NSApp.keyWindow?.performClose(nil)
    }

    @objc private func toggleSidebar(_ sender: Any?) {
        activeViewModel?.toggleSidebarVisibility()
        updateMenuState()
    }

    @objc private func selectOffCamera(_ sender: Any?) {
        activeViewModel?.selectOffCamera()
        updateMenuState()
    }

    @objc private func selectOffMicrophone(_ sender: Any?) {
        activeViewModel?.selectOffMicrophone()
        updateMenuState()
    }

    @objc private func selectDefaultMicrophone(_ sender: Any?) {
        activeViewModel?.selectDefaultMicrophone()
        updateMenuState()
    }

    @objc private func selectCameraSlot(_ sender: NSMenuItem) {
        guard let index = sender.representedObject as? Int,
              let viewModel = activeViewModel,
              viewModel.cameras.indices.contains(index) else {
            return
        }

        viewModel.selectCamera(id: viewModel.cameras[index].id)
        updateMenuState()
    }

    @objc private func selectCameraByID(_ sender: NSMenuItem) {
        guard let cameraID = sender.representedObject as? String else { return }
        activeViewModel?.selectCamera(id: cameraID)
        updateMenuState()
    }

    @objc private func selectMicrophoneSlot(_ sender: NSMenuItem) {
        guard let index = sender.representedObject as? Int,
              let viewModel = activeViewModel,
              viewModel.microphones.indices.contains(index) else {
            return
        }

        viewModel.selectMicrophone(id: viewModel.microphones[index].id)
        updateMenuState()
    }

    @objc private func selectMicrophoneByID(_ sender: NSMenuItem) {
        guard let microphoneID = sender.representedObject as? String else { return }
        activeViewModel?.selectMicrophone(id: microphoneID)
        updateMenuState()
    }

    @objc private func refreshCameras(_ sender: Any?) {
        activeViewModel?.refreshCameras()
        updateMenuState()
    }

    @objc private func refreshMicrophones(_ sender: Any?) {
        activeViewModel?.refreshMicrophones()
        updateMenuState()
    }

    @objc private func toggleMirror(_ sender: Any?) {
        activeViewModel?.toggleMirroring()
        updateMenuState()
    }

    @objc private func capturePhoto(_ sender: Any?) {
        activeViewModel?.capturePhoto()
        updateMenuState()
    }

    @objc private func setHighQuality(_ sender: Any?) {
        activeViewModel?.setQuality(.high)
        updateMenuState()
    }

    @objc private func setLowQuality(_ sender: Any?) {
        activeViewModel?.setQuality(.low)
        updateMenuState()
    }

    @objc private func toggleLevelMeter(_ sender: Any?) {
        activeViewModel?.toggleLevelMeterVisibility()
        updateMenuState()
    }

    @objc private func openHelpViewer(_ sender: Any?) {
        guard let helpURL = bundledHelpURL() else {
            NSSound.beep()
            return
        }
        openHelpInBrowser(helpURL)
    }

    @objc private func handleMenuNeedsUpdate(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            self?.updateMenuState()
        }
    }

    @objc private func handleWindowDidEnterFullScreen(_ notification: Notification) {
        installMainMenu()
    }

    @objc private func handleWindowDidExitFullScreen(_ notification: Notification) {
        installMainMenu()
    }

    private func syncWindowTitles() {
        for window in NSApp.windows where !window.isExcludedFromWindowsMenu {
            guard let viewModel = CamelineWindowRegistry.shared.viewModel(for: window) else { continue }
            let title = viewModel.selectedSourceTitle

            if window.title != title {
                window.title = title
            }
            if window.miniwindowTitle != title {
                window.miniwindowTitle = title
            }

            NSApp.changeWindowsItem(window, title: title, filename: false)
        }
    }

    private func bundledHelpURL() -> URL? {
        let preferredLanguages = Locale.preferredLanguages
        var candidateLanguageCodes: [String] = []

        for identifier in preferredLanguages {
            if let languageCode = Locale(identifier: identifier).language.languageCode?.identifier {
                candidateLanguageCodes.append(languageCode)
            } else if let short = identifier.split(separator: "-").first {
                candidateLanguageCodes.append(String(short))
            }
        }

        candidateLanguageCodes.append(contentsOf: ["en", "ja"])

        for code in candidateLanguageCodes {
            if let htmlURL = Bundle.main.url(
                forResource: "index",
                withExtension: "html",
                subdirectory: "LocalizedHelp/\(code).lproj/Help"
            ) {
                return htmlURL
            }
        }

        return Bundle.main.url(forResource: "README", withExtension: "md")
    }

    private func openHelpInBrowser(_ helpURL: URL) {
        let workspace = NSWorkspace.shared
        let browserBundleIDs = [
            "com.apple.Safari",
            "com.google.Chrome",
            "com.brave.Browser",
            "company.thebrowser.Browser",
            "org.mozilla.firefox",
            "com.microsoft.edgemac"
        ]

        for bundleID in browserBundleIDs {
            guard let browserURL = workspace.urlForApplication(withBundleIdentifier: bundleID) else { continue }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            workspace.open([helpURL], withApplicationAt: browserURL, configuration: configuration, completionHandler: nil)
            return
        }

        workspace.open(helpURL)
    }
}
