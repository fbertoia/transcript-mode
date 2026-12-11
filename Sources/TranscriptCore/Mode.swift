// Switching between transcript mode and normal listening.
//
// Transcript mode: output = captureOutput (listening device + loopback),
//                  input  = captureInput (microphone + loopback).
// Normal mode:     output = listening device, input = microphone.
//
// The listening device is your headphones when connected, otherwise the Mac's speakers;
// the microphone is the configured one, the headphones' own, or the Mac's.
import CoreAudio
import Foundation

public enum ModeResult {
    case success(String)
    case failure(String)
}

public enum Route {
    public static func listening(_ config: Config) -> AudioObjectID? {
        config.headphones.flatMap { Audio.find($0, .output) } ?? Audio.builtIn(.output)
    }

    public static func microphone(_ config: Config) -> AudioObjectID? {
        config.microphone.flatMap { Audio.find($0, .input) }
            ?? config.headphones.flatMap { Audio.find($0, .input) }
            ?? Audio.builtIn(.input)
    }
}

public enum Mode {
    public static func isOn(_ config: Config = .load()) -> Bool {
        Audio.name(Audio.defaultDevice(.output)) == config.captureOutput
    }

    /// Turns transcript mode on, or re-routes it after headphones come or go.
    public static func enable(_ config: Config = .load()) -> ModeResult {
        let devices: (output: AudioObjectID, input: AudioObjectID)
        do {
            devices = try Setup.ensureDevices(config)
        } catch {
            return .failure("\(error)")
        }
        Audio.setDefault(devices.output, .output)
        Audio.setDefault(devices.input, .input)
        let listening = Route.listening(config).map(Audio.name) ?? "?"
        return .success(L("On (listening on \(listening)): your voice and the Mac's sound are captured",
                          "Activé (écoute : \(listening)) : votre voix et le son du Mac sont captés"))
    }

    public static func disable(_ config: Config = .load()) -> ModeResult {
        let output = Route.listening(config)
        let input = Route.microphone(config)
        if let output { Audio.setDefault(output, .output) }
        if let input { Audio.setDefault(input, .input) }
        return .success(L("Off: output \(output.map(Audio.name) ?? "?"), input \(input.map(Audio.name) ?? "?")",
                          "Désactivé : sortie \(output.map(Audio.name) ?? "?"), entrée \(input.map(Audio.name) ?? "?")"))
    }

    public static func toggle(_ config: Config = .load()) -> ModeResult {
        isOn(config) ? disable(config) : enable(config)
    }
}
