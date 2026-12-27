import Foundation
import IOKit.hid

/// Status decoded from the HID reply `01 00 00 00 00 00 00 01 B2 <flags> …`.
public struct ZCinemaHardwareStatus: Equatable, Sendable {
    public let flags: UInt8

    /// Verified on hardware: 0x05 on, 0x04 in standby.
    public var isOn: Bool { flags & 0x01 != 0 }
    /// Verified on hardware: 0x05 on USB, 0x01 on AUX.
    public var isUSBInput: Bool { flags & 0x04 != 0 }
    /// Bit 0x20 toggled together with the SRS command.
    public var srs: Bool { flags & 0x20 != 0 }

    public init(flags: UInt8) {
        self.flags = flags
    }

    init?(report: [UInt8]) {
        guard report.count > 9, report[7] == 0x01, report[8] == 0xB2 else { return nil }
        flags = report[9]
    }
}

/// Keeps a HID connection open on the main run loop and delivers status replies. Use from the main thread.
public final class ZCinemaLink {
    private let controller: ZCinemaController
    /// Called on the main thread with every status reply.
    public var onStatus: ((ZCinemaHardwareStatus) -> Void)?

    public init() throws {
        controller = try ZCinemaController()
        let callback: IOHIDReportCallback = { context, _, _, _, _, report, length in
            guard let context else { return }
            let link = Unmanaged<ZCinemaLink>.fromOpaque(context).takeUnretainedValue()
            let bytes = Array(UnsafeBufferPointer(start: report, count: length))
            if let status = ZCinemaHardwareStatus(report: bytes) { link.onStatus?(status) }
        }
        IOHIDManagerRegisterInputReportCallback(controller.manager, callback, Unmanaged.passUnretained(self).toOpaque())
        IOHIDManagerScheduleWithRunLoop(controller.manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    }

    deinit {
        IOHIDManagerRegisterInputReportCallback(controller.manager, nil, nil)
        IOHIDManagerUnscheduleFromRunLoop(controller.manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    }

    public var isConnected: Bool { !controller.interfaces().isEmpty }

    public func send(_ command: ZCinemaCommand) throws { try controller.send(command) }
}
