// Settings shared by the command-line tool and the menu bar app.
import Foundation

public struct Config {
    static let domain = "io.github.fbertoia.transcript-mode"
    static let defaults = UserDefaults(suiteName: domain)!

    public static let keys = ["headphones", "microphone", "captureOutput", "captureInput", "loopback"]

    /// Headphones you listen with, e.g. "AirPods Pro".
    public var headphones: String?
    /// Microphone used when transcription is off and for the capture input; defaults to the headphones' microphone.
    public var microphone: String?
    /// Multi-output device: headphones + loopback.
    public var captureOutput: String
    /// Aggregate input device: microphone + loopback.
    public var captureInput: String
    /// Virtual loopback driver.
    public var loopback: String

    public static func load() -> Config {
        Config(
            headphones: defaults.string(forKey: "headphones"),
            microphone: defaults.string(forKey: "microphone"),
            captureOutput: defaults.string(forKey: "captureOutput") ?? "Transcript Output",
            captureInput: defaults.string(forKey: "captureInput") ?? "Transcript Input",
            loopback: defaults.string(forKey: "loopback") ?? "BlackHole 2ch"
        )
    }

    public func save() {
        let d = Config.defaults
        d.set(headphones, forKey: "headphones")
        d.set(microphone, forKey: "microphone")
        d.set(captureOutput, forKey: "captureOutput")
        d.set(captureInput, forKey: "captureInput")
        d.set(loopback, forKey: "loopback")
    }

    public static func set(_ key: String, _ value: String?) -> Bool {
        guard keys.contains(key) else { return false }
        defaults.set(value, forKey: key)
        return true
    }

    public var description: String {
        """
        headphones    = \(headphones ?? "-")
        microphone    = \(microphone ?? "-")
        captureOutput = \(captureOutput)
        captureInput  = \(captureInput)
        loopback      = \(loopback)
        """
    }
}
