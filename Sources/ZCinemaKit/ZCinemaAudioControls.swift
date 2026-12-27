import CZCinemaUSB
import Foundation

/// The speakers' own volume, bass and treble: standard USB Audio Class 1.0 controls on Feature Unit 5.
/// Unlike the HID step commands, these are absolute values that can also be read back.
public enum ZCinemaAudioControls {
    public enum Control: String, CaseIterable, Sendable {
        case volume, bass, treble

        var selector: UInt16 {
            switch self {
            case .volume: return 0x02
            case .bass:   return 0x03
            case .treble: return 0x05
            }
        }

        var byteCount: Int { self == .volume ? 2 : 1 }

        /// Raw units per dB according to the USB Audio 1.0 specification.
        public var unitsPerDecibel: Double { self == .volume ? 256 : 4 }
    }

    public struct Reading: Sendable {
        public let current: Int
        public let minimum: Int
        public let maximum: Int
        public let resolution: Int
    }

    private static let featureUnit: UInt16 = 5
    private static let audioControlInterface: UInt16 = 0

    public static func read(_ control: Control) throws -> Reading {
        Reading(
            current: try get(control, request: 0x81),
            minimum: try get(control, request: 0x82),
            maximum: try get(control, request: 0x83),
            resolution: try get(control, request: 0x84)
        )
    }

    /// Current value in whole dB.
    public static func decibels(_ control: Control) throws -> Int {
        Int((Double(try get(control, request: 0x81)) / control.unitsPerDecibel).rounded())
    }

    public static func write(_ control: Control, raw: Int) throws {
        var data = (0..<control.byteCount).map { UInt8(truncatingIfNeeded: raw >> (8 * $0)) }
        _ = try transfer(control.selector, requestType: 0x21, request: 0x01, data: &data)
    }

    private static let muteSelector: UInt16 = 0x01

    public static func isMuted() throws -> Bool {
        var data: [UInt8] = [0]
        let count = try transfer(muteSelector, requestType: 0xA1, request: 0x81, data: &data)
        guard count == 1 else { throw ZCinemaError.invalidResponse }
        return data[0] != 0
    }

    public static func setMuted(_ muted: Bool) throws {
        var data: [UInt8] = [muted ? 1 : 0]
        _ = try transfer(muteSelector, requestType: 0x21, request: 0x01, data: &data)
    }

    private static func get(_ control: Control, request: UInt8) throws -> Int {
        var data = [UInt8](repeating: 0, count: control.byteCount)
        let count = try transfer(control.selector, requestType: 0xA1, request: request, data: &data)
        guard count == control.byteCount else { throw ZCinemaError.invalidResponse }
        if control.byteCount == 1 { return Int(Int8(bitPattern: data[0])) }
        return Int(Int16(bitPattern: UInt16(data[0]) | UInt16(data[1]) << 8))
    }

    private static func transfer(_ selector: UInt16, requestType: UInt8, request: UInt8, data: inout [UInt8]) throws -> Int {
        let id = ZCinemaProtocol.knownDevices[0]
        let length = UInt16(data.count)
        var transferred: UInt32 = 0
        let result = zc_usb_control(
            UInt16(id.vendorID), UInt16(id.productID),
            requestType, request,
            selector << 8, featureUnit << 8 | audioControlInterface,
            &data, length, &transferred
        )
        guard result == 0 else { throw ZCinemaError.usbRequestFailed(result) }
        return Int(transferred)
    }
}
