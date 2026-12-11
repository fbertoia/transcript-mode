// Thin wrappers around the Core Audio HAL: devices, names, defaults, processes.
import CoreAudio
import Foundation

public enum Direction {
    case output, input

    var scope: AudioObjectPropertyScope {
        self == .output ? kAudioObjectPropertyScopeOutput : kAudioObjectPropertyScopeInput
    }

    var defaultSelector: AudioObjectPropertySelector {
        self == .output ? kAudioHardwarePropertyDefaultOutputDevice : kAudioHardwarePropertyDefaultInputDevice
    }
}

public enum Audio {
    public static let system = AudioObjectID(kAudioObjectSystemObject)

    public static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    public static func objects(_ owner: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [AudioObjectID] {
        var a = address(selector, scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(owner, &a, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(owner, &a, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }

    public static func value<T: FixedWidthInteger>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ initial: T) -> T {
        var a = address(selector)
        var v = initial
        var size = UInt32(MemoryLayout<T>.size)
        AudioObjectGetPropertyData(id, &a, 0, nil, &size, &v)
        return v
    }

    public static func string(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String {
        var a = address(selector)
        var value: Unmanaged<CFString>? = nil
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value) == noErr, let v = value else { return "" }
        return v.takeRetainedValue() as String
    }

    public static func name(_ id: AudioObjectID) -> String { string(id, kAudioObjectPropertyName) }
    public static func uid(_ id: AudioObjectID) -> String { string(id, kAudioDevicePropertyDeviceUID) }

    public static func channels(_ id: AudioObjectID, _ direction: Direction) -> Int {
        var a = address(kAudioDevicePropertyStreamConfiguration, direction.scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &a, 0, nil, &size) == noErr, size > 0 else { return 0 }
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: 16)
        defer { buffer.deallocate() }
        guard AudioObjectGetPropertyData(id, &a, 0, nil, &size, buffer) == noErr else { return 0 }
        return UnsafeMutableAudioBufferListPointer(buffer.assumingMemoryBound(to: AudioBufferList.self)).reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    public static func devices() -> [AudioObjectID] { objects(system, kAudioHardwarePropertyDevices) }

    public static func devices(_ direction: Direction) -> [AudioObjectID] {
        devices().filter { channels($0, direction) > 0 }
    }

    public static func find(_ deviceName: String, _ direction: Direction) -> AudioObjectID? {
        devices(direction).first { name($0) == deviceName }
    }

    /// The Mac's own speakers or microphone, whatever the system language.
    public static func builtIn(_ direction: Direction) -> AudioObjectID? {
        devices(direction).first { value($0, kAudioDevicePropertyTransportType, UInt32(0)) == kAudioDeviceTransportTypeBuiltIn }
    }

    public static func defaultDevice(_ direction: Direction) -> AudioObjectID {
        value(system, direction.defaultSelector, AudioObjectID(0))
    }

    @discardableResult
    public static func setDefault(_ device: AudioObjectID, _ direction: Direction) -> Bool {
        var a = address(direction.defaultSelector)
        var id = device
        return AudioObjectSetPropertyData(system, &a, 0, nil, UInt32(MemoryLayout<AudioObjectID>.size), &id) == noErr
    }

    public static func strings(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [String] {
        var a = address(selector)
        var value: Unmanaged<CFArray>? = nil
        var size = UInt32(MemoryLayout<Unmanaged<CFArray>?>.size)
        guard AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value) == noErr, let v = value else { return [] }
        return (v.takeRetainedValue() as? [String]) ?? []
    }

    @discardableResult
    public static func set(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ object: CFTypeRef) -> Bool {
        var a = address(selector)
        var v = Unmanaged.passUnretained(object)
        return AudioObjectSetPropertyData(id, &a, 0, nil, UInt32(MemoryLayout<Unmanaged<CFTypeRef>>.size), &v) == noErr
    }

    @discardableResult
    public static func set(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ number: UInt32) -> Bool {
        var a = address(selector)
        var v = number
        return AudioObjectSetPropertyData(id, &a, 0, nil, UInt32(MemoryLayout<UInt32>.size), &v) == noErr
    }

    /// Calls `handler` on the main queue whenever devices or defaults change.
    public static func observe(_ handler: @escaping () -> Void) {
        for selector in [kAudioHardwarePropertyDefaultOutputDevice, kAudioHardwarePropertyDefaultInputDevice, kAudioHardwarePropertyDevices] {
            var a = address(selector)
            AudioObjectAddPropertyListenerBlock(system, &a, DispatchQueue.main) { _, _ in handler() }
        }
    }
}

/// An app currently playing or recording audio, and the devices it uses.
public struct AudioClient {
    public let pid: pid_t
    public let bundleID: String
    public let outputs: [String]?
    public let inputs: [String]?

    public static func running() -> [AudioClient] {
        Audio.objects(Audio.system, kAudioHardwarePropertyProcessObjectList).compactMap { process in
            let runningInput: UInt32 = Audio.value(process, kAudioProcessPropertyIsRunningInput, 0)
            let runningOutput: UInt32 = Audio.value(process, kAudioProcessPropertyIsRunningOutput, 0)
            guard runningInput != 0 || runningOutput != 0 else { return nil }
            func devices(_ direction: Direction) -> [String] {
                Audio.objects(process, kAudioProcessPropertyDevices, direction.scope).map(Audio.name)
            }
            return AudioClient(
                pid: Audio.value(process, kAudioProcessPropertyPID, 0),
                bundleID: Audio.string(process, kAudioProcessPropertyBundleID),
                outputs: runningOutput != 0 ? devices(.output) : nil,
                inputs: runningInput != 0 ? devices(.input) : nil
            )
        }
    }
}
