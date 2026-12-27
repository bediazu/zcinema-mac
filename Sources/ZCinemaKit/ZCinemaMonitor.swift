import Foundation
import IOKit.hid

/// Diagnostic tool: sends commands and prints everything the speakers answer.
/// Used to decode the status reply (0x4A) and the remote-control reports.
public final class ZCinemaMonitor {
    private let controller: ZCinemaController
    private let start = Date()

    public init(controller: ZCinemaController) {
        self.controller = controller
    }

    /// Asks for the status, sends each command followed by another status request,
    /// then keeps listening for `listenSeconds` (press buttons on the speaker or the remote).
    public func run(commands: [ZCinemaCommand], listenSeconds: TimeInterval) {
        let callback: IOHIDReportCallback = { context, _, _, _, reportID, report, length in
            guard let context else { return }
            let monitor = Unmanaged<ZCinemaMonitor>.fromOpaque(context).takeUnretainedValue()
            let bytes = Array(UnsafeBufferPointer(start: report, count: length))
            monitor.log("IN    id=\(reportID) len=\(length)  \(ZCinemaMonitor.hex(bytes))")
        }
        let context = Unmanaged.passUnretained(self).toOpaque()
        let manager = controller.manager
        IOHIDManagerRegisterInputReportCallback(manager, callback, context)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)

        step(.status)
        for command in commands {
            step(command)
            step(.status)
        }
        log("LISTEN \(Int(listenSeconds)) s: press buttons on the speaker or the remote")
        wait(listenSeconds)
        log("END")

        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
    }

    private func step(_ command: ZCinemaCommand) {
        do {
            try controller.send(command)
            log("OUT   \(command.cliName)")
        } catch {
            log("OUT   \(command.cliName) FAILED: \(error)")
        }
        wait(0.4)
        if command == .status { pollInputReport() }
    }

    /// The original app reads replies with HidD_GetInputReport, so also ask for the report directly.
    private func pollInputReport() {
        for interface in controller.interfaces() where interface.maxInputReportSize > 0 {
            var buffer = [UInt8](repeating: 0, count: interface.maxInputReportSize)
            buffer[0] = ZCinemaProtocol.reportID
            var length = CFIndex(buffer.count)
            let result = IOHIDDeviceGetReport(
                interface.device,
                kIOHIDReportTypeInput,
                CFIndex(ZCinemaProtocol.reportID),
                &buffer,
                &length
            )
            if result == kIOReturnSuccess {
                log("GET   len=\(length)  \(Self.hex(Array(buffer.prefix(length))))")
            } else {
                log(String(format: "GET   failed (0x%08X)", UInt32(bitPattern: result)))
            }
        }
    }

    private func wait(_ seconds: TimeInterval) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            CFRunLoopRunInMode(CFRunLoopMode.defaultMode, 0.05, false)
        }
    }

    private func log(_ message: String) {
        print(String(format: "%7.2f  ", Date().timeIntervalSince(start)) + message)
        fflush(stdout)
    }

    /// Hex dump without the trailing zero padding.
    private static func hex(_ bytes: [UInt8]) -> String {
        let used = (bytes.lastIndex { $0 != 0 } ?? 0) + 1
        return bytes.prefix(used).map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}
