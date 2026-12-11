// Creates the two virtual devices that transcript mode switches to.
import CoreAudio
import Foundation

public enum Setup {
    static let outputUID = "io.github.fbertoia.transcript-mode.output"
    static let inputUID = "io.github.fbertoia.transcript-mode.input"

    public struct SetupError: Error, CustomStringConvertible {
        public let description: String
    }

    /// Builds the multi-output (headphones + loopback) and the aggregate input
    /// (microphone + loopback), replacing ones made by a previous setup, and saves the config.
    public static func run(headphones: String, microphone: String? = nil, config: Config = .load()) throws -> Config {
        guard let headphonesOut = Audio.find(headphones, .output) else {
            throw SetupError(description: L("Output device not found: \(headphones)", "Sortie introuvable : \(headphones)"))
        }
        guard let loopback = Audio.find(config.loopback, .input) else {
            throw SetupError(description: L("\(config.loopback) not found. Install it first: brew install blackhole-2ch",
                                            "\(config.loopback) introuvable. Installez-le d'abord : brew install blackhole-2ch"))
        }
        // An explicitly requested microphone must exist; otherwise use the headphones' own, or the Mac's.
        let mic = microphone.map { Audio.find($0, .input) } ?? (Audio.find(headphones, .input) ?? Audio.builtIn(.input))
        guard let mic else {
            throw SetupError(description: L("Microphone not found: \(microphone ?? headphones)", "Micro introuvable : \(microphone ?? headphones)"))
        }

        teardown()
        try create(name: config.captureOutput, uid: outputUID, main: Audio.uid(headphonesOut), loopback: Audio.uid(loopback), stacked: true)
        try create(name: config.captureInput, uid: inputUID, main: Audio.uid(mic), loopback: Audio.uid(loopback), stacked: false)

        var saved = config
        saved.headphones = headphones
        saved.microphone = Audio.name(mic) == headphones ? nil : Audio.name(mic)
        saved.save()
        return saved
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

    static func create(name: String, uid: String, main: String, loopback: String, stacked: Bool) throws {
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
    }
}
