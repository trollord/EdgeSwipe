import AppKit
import AudioToolbox
import CoreAudio

enum SystemVolume {
    private static func address(_ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioDevicePropertyScopeOutput) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static var outputDevice: AudioDeviceID? {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = address(kAudioHardwarePropertyDefaultOutputDevice, scope: kAudioObjectPropertyScopeGlobal)
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id)
        return status == noErr && id != 0 ? id : nil
    }

    static var value: Float? {
        guard let device = outputDevice else { return nil }
        var volume = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        var addr = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        guard AudioObjectHasProperty(device, &addr),
              AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &volume) == noErr
        else { return nil }
        return volume
    }

    static var isMuted: Bool {
        guard let device = outputDevice else { return false }
        var muted = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        var addr = address(kAudioDevicePropertyMute)
        guard AudioObjectHasProperty(device, &addr) else { return false }
        AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &muted)
        return muted != 0
    }

    @discardableResult
    static func set(_ newValue: Float) -> Float? {
        guard let device = outputDevice else { return nil }
        var volume = Float32(min(max(newValue, 0), 1))
        var addr = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        var settable: DarwinBoolean = false
        guard AudioObjectHasProperty(device, &addr),
              AudioObjectIsPropertySettable(device, &addr, &settable) == noErr, settable.boolValue,
              AudioObjectSetPropertyData(device, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &volume) == noErr
        else { return nil }
        setMuted(volume == 0)
        return volume
    }

    private static func setMuted(_ muted: Bool) {
        guard let device = outputDevice, isMuted != muted else { return }
        var flag = UInt32(muted ? 1 : 0)
        var addr = address(kAudioDevicePropertyMute)
        guard AudioObjectHasProperty(device, &addr) else { return }
        AudioObjectSetPropertyData(device, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &flag)
    }
}

enum DisplayBrightness {
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let functions: (get: Get, set: Set)? = {
        guard let lib = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW),
              let get = dlsym(lib, "DisplayServicesGetBrightness"),
              let set = dlsym(lib, "DisplayServicesSetBrightness")
        else { return nil }
        return (unsafeBitCast(get, to: Get.self), unsafeBitCast(set, to: Set.self))
    }()

    private static var builtInDisplay: CGDirectDisplayID? {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetOnlineDisplayList(count, &ids, &count)
        return ids.first(where: { CGDisplayIsBuiltin($0) != 0 })
    }

    static var value: Float? {
        guard let functions, let display = builtInDisplay else { return nil }
        var level: Float = 0
        return functions.get(display, &level) == 0 ? level : nil
    }

    @discardableResult
    static func set(_ newValue: Float) -> Float? {
        guard let functions, let display = builtInDisplay else { return nil }
        let level = min(max(newValue, 0), 1)
        return functions.set(display, level) == 0 ? level : nil
    }
}

enum KeyboardBrightness {
    private typealias Get = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias Set = @convention(c) (AnyObject, Selector, Float, Int32, Bool, UInt64) -> Bool

    private static let getSelector = NSSelectorFromString("brightnessForKeyboard:")
    private static let setSelector = NSSelectorFromString("setBrightness:fadeSpeed:commit:forKeyboard:")

    private static let client: NSObject? = {
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)
        guard let type = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        let client = type.init()
        guard client.responds(to: getSelector), client.responds(to: setSelector) else { return nil }
        return client
    }()

    private static var keyboardID: UInt64? {
        guard let client,
              let ids = client.perform(NSSelectorFromString("copyKeyboardBacklightIDs"))?.takeRetainedValue() as? [NSNumber]
        else { return nil }
        return ids.first?.uint64Value
    }

    static var value: Float? {
        guard let client, let id = keyboardID else { return nil }
        let get = unsafeBitCast(client.method(for: getSelector), to: Get.self)
        return get(client, getSelector, id)
    }

    static func takeManualControl() {
        typealias IsAuto = @convention(c) (AnyObject, Selector, UInt64) -> Bool
        typealias SetAuto = @convention(c) (AnyObject, Selector, Bool, UInt64) -> Bool
        let isAutoSelector = NSSelectorFromString("isAutoBrightnessEnabledForKeyboard:")
        let setAutoSelector = NSSelectorFromString("enableAutoBrightness:forKeyboard:")
        guard let client, let id = keyboardID,
              client.responds(to: isAutoSelector), client.responds(to: setAutoSelector)
        else { return }
        let isAuto = unsafeBitCast(client.method(for: isAutoSelector), to: IsAuto.self)
        guard isAuto(client, isAutoSelector, id) else { return }
        let setAuto = unsafeBitCast(client.method(for: setAutoSelector), to: SetAuto.self)
        _ = setAuto(client, setAutoSelector, false, id)
    }

    @discardableResult
    static func set(_ newValue: Float, commit: Bool) -> Float? {
        guard let client, let id = keyboardID else { return nil }
        let level = min(max(newValue, 0), 1)
        let set = unsafeBitCast(client.method(for: setSelector), to: Set.self)
        return set(client, setSelector, level, 0, commit, id) ? level : nil
    }
}

enum KeyPoster {
    static let leftArrow: CGKeyCode = 0x7B
    static let rightArrow: CGKeyCode = 0x7C
    static let marker: Int64 = 0x45_44_47_45

    static func tap(_ key: CGKeyCode) {
        let source = CGEventSource(stateID: .hidSystemState)
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: isDown) else { continue }
            event.flags = [.maskNumericPad, .maskSecondaryFn]
            event.setIntegerValueField(.eventSourceUserData, value: marker)
            event.post(tap: .cghidEventTap)
        }
    }
}
