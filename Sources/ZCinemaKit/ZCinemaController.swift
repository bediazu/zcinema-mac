import Foundation
import IOKit.hid

/// One HID interface exposed by the Z Cinema.
public struct ZCinemaHIDInterface {
    public let device: IOHIDDevice
    public let vendorID: Int
    public let productID: Int
    public let usagePage: Int
    public let usage: Int
    public let maxOutputReportSize: Int
    public let maxInputReportSize: Int
}

public enum ZCinemaError: Error, CustomStringConvertible {
    case managerOpenFailed(IOReturn)
    case deviceNotFound
    case noOutputInterface
    case sendFailed(IOReturn)
    case usbRequestFailed(Int32)
    case invalidResponse

    public var description: String {
        switch self {
        case .managerOpenFailed(let r):
            return String(format: "IOHIDManagerOpen failed (0x%08X). The app may need Input Monitoring permission.", r)
        case .deviceNotFound:
            return "Z Cinema not found on USB (046D:0A0F). Is it plugged in?"
        case .noOutputInterface:
            return "Z Cinema found, but no HID interface accepts output reports."
        case .sendFailed(let r):
            return String(format: "Sending the HID output report failed (0x%08X).", r)
        case .usbRequestFailed(let r):
            return String(format: "The USB audio control request failed (0x%08X).", UInt32(bitPattern: r))
        case .invalidResponse:
            return "The speakers sent an unexpected answer."
        }
    }
}

/// Talks to the Z Cinema's HID control interface through IOKit.
public final class ZCinemaController {
    let manager: IOHIDManager

    /// Result of opening the HID manager. Listing interfaces works even if this failed;
    /// sending needs access, which macOS may gate behind Input Monitoring.
    public let openResult: IOReturn

    public init() throws {
        manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching = ZCinemaProtocol.knownDevices.map {
            [kIOHIDVendorIDKey: $0.vendorID, kIOHIDProductIDKey: $0.productID] as [String: Any]
        }
        IOHIDManagerSetDeviceMatchingMultiple(manager, matching as CFArray)
        openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    deinit {
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    /// All HID interfaces of the connected Z Cinema (empty if it is not connected).
    public func interfaces() -> [ZCinemaHIDInterface] {
        guard let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> else { return [] }
        return devices.map { device in
            ZCinemaHIDInterface(
                device: device,
                vendorID: Self.intProperty(device, kIOHIDVendorIDKey),
                productID: Self.intProperty(device, kIOHIDProductIDKey),
                usagePage: Self.intProperty(device, kIOHIDPrimaryUsagePageKey),
                usage: Self.intProperty(device, kIOHIDPrimaryUsageKey),
                maxOutputReportSize: Self.intProperty(device, kIOHIDMaxOutputReportSizeKey),
                maxInputReportSize: Self.intProperty(device, kIOHIDMaxInputReportSizeKey)
            )
        }
    }

    /// Sends a command to every interface that accepts output reports.
    /// - Returns: number of interfaces the command was delivered to.
    @discardableResult
    public func send(_ command: ZCinemaCommand) throws -> Int {
        let all = interfaces()
        guard !all.isEmpty else { throw ZCinemaError.deviceNotFound }
        let targets = all.filter { $0.maxOutputReportSize >= 3 }
        guard !targets.isEmpty else { throw ZCinemaError.noOutputInterface }

        var delivered = 0
        var lastError: IOReturn = kIOReturnSuccess
        for target in targets {
            // The manager can fail as a whole because of one protected interface, so open each one.
            if openResult != kIOReturnSuccess {
                let opened = IOHIDDeviceOpen(target.device, IOOptionBits(kIOHIDOptionsTypeNone))
                guard opened == kIOReturnSuccess else {
                    lastError = opened
                    continue
                }
            }
            let report = ZCinemaProtocol.outputReport(for: command, length: target.maxOutputReportSize)
            let result = IOHIDDeviceSetReport(
                target.device,
                kIOHIDReportTypeOutput,
                CFIndex(ZCinemaProtocol.reportID),
                report,
                report.count
            )
            if result == kIOReturnSuccess {
                delivered += 1
            } else {
                lastError = result
            }
        }
        if delivered == 0, lastError == kIOReturnNotPermitted { throw ZCinemaError.managerOpenFailed(lastError) }
        if delivered == 0 { throw ZCinemaError.sendFailed(lastError) }
        return delivered
    }

    private static func intProperty(_ device: IOHIDDevice, _ key: String) -> Int {
        (IOHIDDeviceGetProperty(device, key as CFString) as? NSNumber)?.intValue ?? 0
    }
}
