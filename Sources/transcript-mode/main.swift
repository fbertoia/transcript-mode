// transcript-mode: route the Mac's sound into a loopback device so transcription apps hear it.
import Foundation
import TranscriptCore

let usage = """
Usage: transcript-mode [command]

  toggle                      Switch transcript mode on or off (default)
  on | off                    Switch transcript mode on / off
  status                      Show current devices and mode
  devices                     List audio devices
  setup [headphones] [mic]    Create the capture devices; without headphones the Mac's
                              speakers are used, and they are used anyway when the
                              headphones are disconnected
  teardown                    Remove the capture devices
  config [key value]          Show or change settings (\(Config.keys.joined(separator: ", ")))
"""

func finish(_ result: ModeResult) -> Never {
    switch result {
    case .success(let message): print(message); exit(0)
    case .failure(let message): fputs(message + "\n", stderr); exit(1)
    }
}

var arguments = Array(CommandLine.arguments.dropFirst())
let command = arguments.isEmpty ? "toggle" : arguments.removeFirst()

switch command {
case "toggle": finish(Mode.toggle())
case "on": finish(Mode.enable())
case "off": finish(Mode.disable())
case "status":
    let output = Audio.name(Audio.defaultDevice(.output)), input = Audio.name(Audio.defaultDevice(.input))
    print(Mode.isOn()
        ? L("Output: \(output) | Input: \(input) | Transcript mode: on", "Sortie : \(output) | Entrée : \(input) | Mode transcription : activé")
        : L("Output: \(output) | Input: \(input) | Transcript mode: off", "Sortie : \(output) | Entrée : \(input) | Mode transcription : désactivé"))
case "devices":
    for direction in [Direction.output, .input] {
        print(direction == .output ? L("Outputs:", "Sorties :") : L("Inputs:", "Entrées :"))
        for device in Audio.devices(direction) { print("  \(Audio.name(device))") }
    }
case "setup":
    let headphones = arguments.first.flatMap { $0.isEmpty ? nil : $0 }
    if let headphones, Audio.find(headphones, .output) == nil {
        print(L("Note: \(headphones) is not connected right now; the Mac's speakers are used until it is.",
                "Remarque : \(headphones) n'est pas connecté pour l'instant ; les haut-parleurs du Mac sont utilisés en attendant."))
    }
    do {
        let config = try Setup.run(headphones: headphones, microphone: arguments.dropFirst().first)
        print(L("Created \"\(config.captureOutput)\" and \"\(config.captureInput)\".", "« \(config.captureOutput) » et « \(config.captureInput) » créés."))
        print(config.description)
    } catch {
        fputs("\(error)\n", stderr)
        exit(1)
    }
case "teardown":
    Setup.teardown()
    print(L("Capture devices removed.", "Périphériques de capture supprimés."))
case "config":
    if arguments.isEmpty {
        print(Config.load().description)
    } else if arguments.count == 2, Config.set(arguments[0], arguments[1]) {
        print(Config.load().description)
    } else {
        fputs(usage + "\n", stderr)
        exit(2)
    }
default:
    print(usage)
    exit(command == "help" || command == "-h" || command == "--help" ? 0 : 2)
}
