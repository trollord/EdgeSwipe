import Foundation

struct Touch {
    let id: Int32
    let state: Int32
    let x: Float
    let y: Float

    var isDown: Bool { state == 3 || state == 4 }
}

final class Multitouch {
    typealias FrameHandler = ([Touch]) -> Void

    private typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
    private typealias Callback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
    private typealias Register = @convention(c) (UnsafeMutableRawPointer, Callback) -> Void
    private typealias Unregister = @convention(c) (UnsafeMutableRawPointer, Callback) -> Void
    private typealias Start = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void
    private typealias Stop = @convention(c) (UnsafeMutableRawPointer) -> Void

    private static let fingerStride = 96
    nonisolated(unsafe) private static var handler: FrameHandler?

    private let createList: CreateList
    private let register: Register
    private let unregister: Unregister
    private let start: Start
    private let stop: Stop
    private var devices: CFArray?

    private static let callback: Callback = { _, data, count, _, _ in
        var touches: [Touch] = []
        if let data, count > 0 {
            touches.reserveCapacity(Int(count))
            for i in 0..<Int(count) {
                let base = i * Multitouch.fingerStride
                touches.append(Touch(
                    id: data.load(fromByteOffset: base + 16, as: Int32.self),
                    state: data.load(fromByteOffset: base + 20, as: Int32.self),
                    x: data.load(fromByteOffset: base + 32, as: Float.self),
                    y: data.load(fromByteOffset: base + 36, as: Float.self)
                ))
            }
        }
        DispatchQueue.main.async { Multitouch.handler?(touches) }
        return 0
    }

    init?() {
        guard
            let lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW),
            let createList = dlsym(lib, "MTDeviceCreateList"),
            let register = dlsym(lib, "MTRegisterContactFrameCallback"),
            let unregister = dlsym(lib, "MTUnregisterContactFrameCallback"),
            let start = dlsym(lib, "MTDeviceStart"),
            let stop = dlsym(lib, "MTDeviceStop")
        else { return nil }
        self.createList = unsafeBitCast(createList, to: CreateList.self)
        self.register = unsafeBitCast(register, to: Register.self)
        self.unregister = unsafeBitCast(unregister, to: Unregister.self)
        self.start = unsafeBitCast(start, to: Start.self)
        self.stop = unsafeBitCast(stop, to: Stop.self)
    }

    var deviceCount: Int { devices.map(CFArrayGetCount) ?? 0 }

    func begin(_ handler: @escaping FrameHandler) {
        end()
        Multitouch.handler = handler
        guard let list = createList()?.takeRetainedValue() else { return }
        devices = list
        forEachDevice { device in
            register(device, Multitouch.callback)
            start(device, 0)
        }
    }

    func end() {
        forEachDevice { device in
            unregister(device, Multitouch.callback)
            stop(device)
        }
        devices = nil
    }

    private func forEachDevice(_ body: (UnsafeMutableRawPointer) -> Void) {
        guard let devices else { return }
        for i in 0..<CFArrayGetCount(devices) {
            if let raw = CFArrayGetValueAtIndex(devices, i) {
                body(UnsafeMutableRawPointer(mutating: raw))
            }
        }
    }
}
