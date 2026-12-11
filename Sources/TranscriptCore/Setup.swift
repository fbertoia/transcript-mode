// The two virtual devices that transcript mode switches to, and keeping them
// pointed at whatever you are listening with right now.
import CoreAudio
import Foundation

public enum Setup {
    static let outputUID = "io.github.fbertoia.transcript-mode.output"
    static let inputUID = "io.github.fbertoia.transcript-mode.input"

    public struct SetupError: Error, CustomStringConvertible {
        public let description: String
    }

    /// Saves the preferred headphones and microphone (both optional: without them the
    /// Mac's own speakers and microphone are used) and creates the capture devices.
    @discardableResult
    public static func run(headphones: String?, microphone: String? = nil, config: Config = .load()) throws -> Config {
        if let microphone, Audio.find(microphone, .input) == nil {
            throw SetupError(description: L("Microphone not found: \(microphone)", "Micro introuvable : \(microphone)"))
        }
        var saved = config
        saved.headphones = headphones
        saved.microphone = microphone
        saved.save()

        teardown()
        try ensureDevices(saved)
        return saved
    }

    /// Creates the capture devices if they are missing and routes them to the current
    /// listening device and microphone. Returns the capture output and input.
    @discardableResult
    public static func ensureDevices(_ config: Config) throws -> (output: AudioObjectID, input: AudioObjectID) {
        guard let loopback = Audio.find(config.loopback, .input) else {
            throw SetupError(description: L("\(config.loopback) not found. Install it first: brew install blackhole-2ch",
                                            "\(config.loopback) introuvable. Installez-le d'abord : brew install blackhole-2ch"))
        }
        guard let listening = Route.listening(config), let microphone = Route.microphone(config) else {
            throw SetupError(description: L("No speakers or microphone available.", "Aucun haut-parleur ou micro disponible."))
        }
        let output = try device(config.captureOutput, .output, uid: outputUID, main: Audio.uid(listening), loopback: Audio.uid(loopback), stacked: true)
        let input = try device(config.captureInput, .input, uid: inputUID, main: Audio.uid(microphone), loopback: Audio.uid(loopback), stacked: false)
        return (output, input)
    }

    /// Removes the devices created by `run`.
    public static func teardown() {
        // Destroying one aggregate makes the HAL rebuild its device list, which can
        // briefly hide the other one, so check again until both are gone.
        for _ in 0..<5 {
            let remaining = Audio.devices().filter { [outputUID, inputUID].contains(Audio.uid($0)) }
            if remaining.isEmpty { return }
            remaining.forEach { AudioHardwareDestroyAggregateDevice($0) }
            Thread.sleep(forTimeInterval: 0.3)
        }
    }

    static func device(_ name: String, _ direction: Direction, uid: String, main: String, loopback: String, stacked: Bool) throws -> AudioObjectID {
        if let existing = Audio.find(name, direction) {
            compose(existing, main: main, loopback: loopback)
            return existing
        }
        return try create(name: name, uid: uid, main: main, loopback: loopback, stacked: stacked)
    }

    /// Points an existing aggregate at `main` + `loopback` in place, so apps using it keep their stream.
    static func compose(_ aggregate: AudioObjectID, main: String, loopback: String) {
        let wanted = [main, loopback]
        let current = Audio.strings(aggregate, kAudioAggregateDevicePropertyFullSubDeviceList)
        let currentMain = Audio.string(aggregate, kAudioAggregateDevicePropertyMainSubDevice)
        guard current != wanted || currentMain != main else { return }

        Audio.set(aggregate, kAudioAggregateDevicePropertyFullSubDeviceList, wanted as CFArray)
        Audio.set(aggregate, kAudioAggregateDevicePropertyMainSubDevice, main as CFString)
        // The sub-device objects are rebuilt after the list changes.
        Thread.sleep(forTimeInterval: 0.2)
        for sub in Audio.objects(aggregate, kAudioObjectPropertyOwnedObjects)
        where Audio.value(sub, kAudioObjectPropertyClass, AudioClassID(0)) == kAudioSubDeviceClassID && Audio.uid(sub) == loopback {
            Audio.set(sub, kAudioSubDevicePropertyDriftCompensation, UInt32(1))
        }
    }

    static func create(name: String, uid: String, main: String, loopback: String, stacked: Bool) throws -> AudioObjectID {
        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: name,
            kAudioAggregateDeviceUIDKey: uid,
            kAudioAggregateDeviceIsPrivateKey: 0,
            // A stacked aggregate is what Audio MIDI Setup calls a multi-output device.
            kAudioAggregateDeviceIsStackedKey: stacked ? 1 : 0,
            kAudioAggregateDeviceMainSubDeviceKey: main,
            kAudioAggregateDeviceSubDeviceListKey: [
                [kAudioSubDeviceUIDKey: main],
                [kAudioSubDeviceUIDKey: loopback, kAudioSubDeviceDriftCompensationKey: 1],
            ],
        ]
        var id = AudioObjectID(0)
        let status = AudioHardwareCreateAggregateDevice(description as CFDictionary, &id)
        guard status == noErr else {
            throw SetupError(description: L("Could not create \(name) (error \(status))", "Impossible de créer \(name) (erreur \(status))"))
        }
        return id
    }
}
