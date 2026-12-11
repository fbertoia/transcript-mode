// Menu bar app: left click toggles, right click opens the menu, fn + F8 toggles from anywhere.
// Opening the app again (Spotlight, Launchpad, Finder) shows the menu.
import AppKit
import AVFoundation
import Carbon.HIToolbox
import CoreAudio
import TranscriptCore

func showAlert(_ message: String) {
    let alert = NSAlert()
    alert.messageText = L("Transcript Mode", "Mode Transcription")
    alert.informativeText = message
    NSApp.activate(ignoringOtherApps: true)
    alert.runModal()
}

// One line per app using audio, flagging those whose sound bypasses the loopback.
func audioAppLines(_ config: Config) -> [String] {
    var lines: [String] = []
    for client in AudioClient.running() where client.pid != getpid() {
        let appName = (NSRunningApplication(processIdentifier: client.pid)?.localizedName ?? client.bundleID)
            .replacingOccurrences(of: " Helper", with: "")
        var parts: [String] = []
        if let outputs = client.outputs {
            parts.append(outputs.contains(config.loopback)
                ? L("🔊 sound captured", "🔊 son capté")
                : L("⚠️ sound not captured (→ \(outputs.joined(separator: ", ")))", "⚠️ son non capté (→ \(outputs.joined(separator: ", ")))"))
        }
        if let inputs = client.inputs {
            parts.append(inputs.contains(config.loopback)
                ? L("🎙 listening to the capture", "🎙 écoute la capture")
                : L("🎙 mic: \(inputs.joined(separator: ", "))", "🎙 micro : \(inputs.joined(separator: ", "))"))
        }
        let line = "\(appName) — \(parts.joined(separator: " · "))"
        if !lines.contains(line) { lines.append(line) }
    }
    return lines
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()
    var hotKey: EventHotKeyRef?
    // Mode the user asked for, used to re-route and auto-restore.
    var wanted = Mode.isOn()
    var hardware: Set<String> = []
    var pendingReroute: DispatchWorkItem?

    var keepMode: Bool {
        get { UserDefaults.standard.bool(forKey: "keepMode") }
        set { UserDefaults.standard.set(newValue, forKey: "keepMode") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        hardware = connectedHardware()
        Audio.observe { [weak self] in self?.audioChanged() }
        registerHotKey()
        refreshIcon()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMenu()
        return false
    }

    // MARK: Icon and auto-restore

    func refreshIcon() {
        let on = Mode.isOn()
        let image: NSImage?
        if on {
            image = NSImage(systemSymbolName: "waveform.circle.fill", accessibilityDescription: L("Transcript mode on", "Mode transcription activé"))?
                .withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [.white, .systemRed]))
            image?.isTemplate = false
        } else {
            image = NSImage(systemSymbolName: "waveform.circle", accessibilityDescription: L("Transcript mode off", "Mode transcription désactivé"))
            image?.isTemplate = true
        }
        item.button?.image = image
        item.button?.toolTip = on ? L("Transcript mode on (fn F8)", "Mode transcription activé (fn F8)")
                                  : L("Transcript mode off (fn F8)", "Mode transcription désactivé (fn F8)")
    }

    // Real devices only: re-routing our own aggregates must not count as a change.
    func connectedHardware() -> Set<String> {
        Set(Audio.devices().filter { Audio.value($0, kAudioDevicePropertyTransportType, UInt32(0)) != kAudioDeviceTransportTypeAggregate }.map(Audio.uid))
    }

    func audioChanged() {
        refreshIcon()
        let now = connectedHardware()
        if now != hardware {
            hardware = now
            // Headphones came or went: follow them (or the Mac's speakers) while the mode is wanted.
            // Waits for macOS to finish its own Bluetooth switching first.
            pendingReroute?.cancel()
            let reroute = DispatchWorkItem { [weak self] in
                guard let self, self.wanted else { return }
                _ = Mode.enable()
                self.refreshIcon()
            }
            pendingReroute = reroute
            DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: reroute)
            return
        }
        guard keepMode, wanted, !Mode.isOn() else { return }
        // Let macOS finish switching (Bluetooth reconnection) before restoring.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, self.keepMode, self.wanted, !Mode.isOn() else { return }
            _ = Mode.enable()
        }
    }

    // MARK: fn + F8 hotkey

    func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            let delegate = Unmanaged<AppDelegate>.fromOpaque(userData!).takeUnretainedValue()
            delegate.hotKeyPressed()
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        RegisterEventHotKey(UInt32(kVK_F8), 0, EventHotKeyID(signature: OSType(0x544D4F44), id: 1), GetApplicationEventTarget(), 0, &hotKey)
    }

    // Silent toggle: the icon shows the mode, a beep signals a failure.
    func hotKeyPressed() {
        if case .failure = Mode.toggle() { NSSound.beep() }
        wanted = Mode.isOn()
        refreshIcon()
    }

    // MARK: Menu

    @objc func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp { showMenu() } else { toggleMode() }
    }

    func showMenu() {
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let config = Config.load()
        let on = Mode.isOn(config)
        menu.removeAllItems()

        menu.addItem(NSMenuItem(title: on ? L("🔴 Transcript mode on", "🔴 Mode transcription activé")
                                          : L("⚪️ Transcript mode off", "⚪️ Mode transcription désactivé"), action: nil, keyEquivalent: ""))
        let listening = Route.listening(config).map(Audio.name) ?? "?"
        let microphone = Route.microphone(config).map(Audio.name) ?? "?"
        menu.addItem(NSMenuItem(title: L("Listening: \(listening) · Mic: \(microphone)", "Écoute : \(listening) · Micro : \(microphone)"), action: nil, keyEquivalent: ""))
        let toggleItem = NSMenuItem(title: on ? L("Turn Off", "Désactiver") : L("Turn On", "Activer"),
                                    action: #selector(toggleMode), keyEquivalent: String(Character(UnicodeScalar(NSF8FunctionKey)!)))
        toggleItem.keyEquivalentModifierMask = [.function]
        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(.separator())

        menu.addItem(deviceMenu(L("Output", "Sortie"), .output, #selector(selectOutput(_:))))
        menu.addItem(deviceMenu(L("Input", "Entrée"), .input, #selector(selectInput(_:))))
        menu.addItem(.separator())

        menu.addItem(NSMenuItem(title: L("Audio apps", "Applications audio"), action: nil, keyEquivalent: ""))
        let apps = audioAppLines(config)
        for line in apps.isEmpty ? [L("No app is using audio", "Aucune application n'utilise l'audio")] : apps {
            let appItem = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            appItem.indentationLevel = 1
            menu.addItem(appItem)
        }
        menu.addItem(.separator())

        menu.addItem(action(L("Test Capture…", "Tester la capture…"), #selector(testCapture)))
        let keep = action(L("Restore Mode Automatically", "Rétablir automatiquement le mode"), #selector(toggleKeep))
        keep.state = keepMode ? .on : .off
        keep.toolTip = L("Turns transcript mode back on if macOS changes the output (headphones reconnecting…)",
                         "Réactive le mode transcription si macOS change la sortie (reconnexion du casque…)")
        menu.addItem(keep)
        menu.addItem(setupMenu())
        menu.addItem(.separator())

        menu.addItem(action(L("Sound Settings…", "Réglages Son…"), #selector(openSoundSettings)))
        menu.addItem(action(L("Audio MIDI Setup…", "Configuration audio et MIDI…"), #selector(openAudioMIDISetup)))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: L("Quit", "Quitter"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    func action(_ title: String, _ selector: Selector) -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        menuItem.target = self
        return menuItem
    }

    func deviceMenu(_ title: String, _ direction: Direction, _ selector: Selector) -> NSMenuItem {
        let current = Audio.name(Audio.defaultDevice(direction))
        let parent = NSMenuItem(title: L("\(title): \(current)", "\(title) : \(current)"), action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        let config = Config.load()
        // The capture input also has outputs (the loopback's): hide it among outputs, and vice versa.
        let hidden = direction == .output ? config.captureInput : config.captureOutput
        for device in Audio.devices(direction) where Audio.name(device) != hidden {
            let deviceItem = action(Audio.name(device), selector)
            deviceItem.representedObject = device
            deviceItem.state = Audio.name(device) == current ? .on : .off
            submenu.addItem(deviceItem)
        }
        parent.submenu = submenu
        return parent
    }

    func setupMenu() -> NSMenuItem {
        let parent = NSMenuItem(title: L("Preferred Headphones", "Casque préféré"), action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        let config = Config.load()
        let none = action(L("None (Mac speakers)", "Aucun (haut-parleurs du Mac)"), #selector(setUp(_:)))
        none.state = config.headphones == nil ? .on : .off
        submenu.addItem(none)
        submenu.addItem(.separator())
        var names = Audio.devices(.output).map(Audio.name).filter { ![config.captureOutput, config.captureInput, config.loopback].contains($0) }
        if let saved = config.headphones, !names.contains(saved) { names.append(saved) }
        for deviceName in names where Audio.builtIn(.output).map(Audio.name) != deviceName {
            let connected = Audio.find(deviceName, .output) != nil
            let deviceItem = action(connected ? deviceName : L("\(deviceName) (not connected)", "\(deviceName) (non connecté)"), #selector(setUp(_:)))
            deviceItem.representedObject = deviceName
            deviceItem.state = deviceName == config.headphones ? .on : .off
            submenu.addItem(deviceItem)
        }
        parent.submenu = submenu
        return parent
    }

    // MARK: Actions

    @objc func toggleMode() {
        if case .failure(let message) = Mode.toggle() { showAlert(message) }
        wanted = Mode.isOn()
        refreshIcon()
    }

    @objc func selectOutput(_ sender: NSMenuItem) { select(sender, .output) }
    @objc func selectInput(_ sender: NSMenuItem) { select(sender, .input) }

    func select(_ sender: NSMenuItem, _ direction: Direction) {
        guard let device = sender.representedObject as? AudioObjectID else { return }
        Audio.setDefault(device, direction)
        wanted = Mode.isOn()
        refreshIcon()
    }

    @objc func setUp(_ sender: NSMenuItem) {
        let headphones = sender.representedObject as? String
        let wasOn = Mode.isOn()
        do {
            try Setup.run(headphones: headphones)
            if wasOn { _ = Mode.enable() }
        } catch {
            showAlert("\(error)")
        }
        refreshIcon()
    }

    @objc func toggleKeep() {
        keepMode.toggle()
        wanted = Mode.isOn()
    }

    @objc func openSoundSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension")!)
    }

    @objc func openAudioMIDISetup() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Audio MIDI Setup.app"))
    }

    // Plays a sound on the current output and measures what reaches the loopback.
    @objc func testCapture() {
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            DispatchQueue.main.async {
                guard granted else {
                    showAlert(L("Microphone access is denied. Allow Transcript Mode in System Settings > Privacy & Security > Microphone.",
                                "L'accès au micro est refusé. Autorisez « Mode Transcription » dans Réglages Système > Confidentialité et sécurité > Micro."))
                    return
                }
                self.runCaptureTest()
            }
        }
    }

    func runCaptureTest() {
        let config = Config.load()
        guard let device = Audio.find(config.loopback, .input) else {
            showAlert(L("\(config.loopback) not found: is the driver installed?", "\(config.loopback) introuvable : le driver est-il installé ?"))
            return
        }
        let ioQueue = DispatchQueue(label: "capture-test")
        var peak: Float = 0
        var procID: AudioDeviceIOProcID?
        AudioDeviceCreateIOProcIDWithBlock(&procID, device, ioQueue) { _, inputData, _, _, _ in
            for buffer in UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inputData)) {
                guard let data = buffer.mData else { continue }
                let samples = data.assumingMemoryBound(to: Float.self)
                for i in 0..<Int(buffer.mDataByteSize) / MemoryLayout<Float>.size {
                    peak = max(peak, abs(samples[i]))
                }
            }
        }
        guard let procID, AudioDeviceStart(device, procID) == noErr else {
            showAlert(L("Could not listen to \(config.loopback).", "Impossible d'écouter \(config.loopback)."))
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { NSSound(named: "Glass")?.play() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            AudioDeviceStop(device, procID)
            AudioDeviceDestroyIOProcID(device, procID)
            let measured = ioQueue.sync { peak }
            let output = Audio.name(Audio.defaultDevice(.output))
            if measured > 0.001 {
                let level = Int(20 * log10(measured))
                showAlert(L("✅ The Mac's sound reaches \(config.loopback) (peak \(level) dB).",
                            "✅ Le son du Mac arrive bien dans \(config.loopback) (pic \(level) dB)."))
            } else {
                showAlert(L("❌ No sound reached \(config.loopback).\n\nCurrent output: \(output)\n\nMake sure the output is « \(config.captureOutput) ».",
                            "❌ Aucun son reçu par \(config.loopback).\n\nSortie actuelle : \(output)\n\nVérifiez que la sortie est « \(config.captureOutput) »."))
            }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
