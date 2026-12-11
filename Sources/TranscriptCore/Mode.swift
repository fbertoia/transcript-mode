// Switching between transcript mode and normal listening.
//
// Transcript mode: output = captureOutput (headphones + loopback),
//                  input  = captureInput (microphone + loopback).
// Normal mode:     output = headphones, input = microphone,
//                  falling back to the Mac's own speakers and microphone.
import Foundation

public enum ModeResult {
    case success(String)
    case failure(String)

    public var message: String {
        switch self {
        case .success(let m), .failure(let m): return m
        }
    }
}

public enum Mode {
    public static func isOn(_ config: Config = .load()) -> Bool {
        Audio.name(Audio.defaultDevice(.output)) == config.captureOutput
    }

    public static func enable(_ config: Config = .load()) -> ModeResult {
        guard let headphones = config.headphones else {
            return .failure(L("Not set up yet: run `transcript-mode setup \"<headphones>\"`.",
                              "Pas encore configuré : lancez `transcript-mode setup \"<casque>\"`."))
        }
        guard Audio.find(headphones, .output) != nil else {
            return .failure(L("\(headphones) not connected: connect them first.",
                              "\(headphones) non connectés : connectez-les d'abord."))
        }
        guard let output = Audio.find(config.captureOutput, .output) else {
            return .failure(L("Device not found: \(config.captureOutput)", "Périphérique introuvable : \(config.captureOutput)"))
        }
        guard let input = Audio.find(config.captureInput, .input) else {
            return .failure(L("Device not found: \(config.captureInput)", "Périphérique introuvable : \(config.captureInput)"))
        }
        Audio.setDefault(output, .output)
        Audio.setDefault(input, .input)
        return .success(L("On: your voice and the Mac's sound are captured",
                          "Activé : votre voix et le son du Mac sont captés"))
    }

    public static func disable(_ config: Config = .load()) -> ModeResult {
        let microphone = config.microphone ?? config.headphones
        let output = config.headphones.flatMap { Audio.find($0, .output) } ?? Audio.builtIn(.output)
        let input = microphone.flatMap { Audio.find($0, .input) } ?? Audio.builtIn(.input)
        if let output { Audio.setDefault(output, .output) }
        if let input { Audio.setDefault(input, .input) }
        return .success(L("Off: output \(output.map(Audio.name) ?? "?"), input \(input.map(Audio.name) ?? "?")",
                          "Désactivé : sortie \(output.map(Audio.name) ?? "?"), entrée \(input.map(Audio.name) ?? "?")"))
    }

    public static func toggle(_ config: Config = .load()) -> ModeResult {
        isOn(config) ? disable(config) : enable(config)
    }
}
