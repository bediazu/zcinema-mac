import Foundation

/// Wire protocol of the Logitech Z Cinema speaker system.
///
/// Derived by static analysis of the official Windows software "Z Cinema.exe" v1.0.13.
/// See docs/PROTOCOL.md for details.
public enum ZCinemaProtocol {
    /// USB IDs. The first one is the retail Z Cinema; the second appears in the driver INF as a legacy ID.
    public static let knownDevices: [(vendorID: Int, productID: Int)] = [
        (0x046D, 0x0A0F),
        (0x098D, 0x1EE3),
    ]

    /// HID report ID used for every command.
    public static let reportID: UInt8 = 0x01

    /// Builds an HID output report: `01 01 <command> 00 00 …`
    /// - Parameter length: the interface's maximum output report size (including the report ID byte).
    public static func outputReport(for command: ZCinemaCommand, length: Int) -> [UInt8] {
        var report = [UInt8](repeating: 0, count: max(length, 3))
        report[0] = reportID
        report[1] = 0x01
        report[2] = command.code
        return report
    }
}

/// Commands found in the original software's internal message → HID command table.
public enum ZCinemaCommand: String, CaseIterable, Sendable {
    case power
    case volumeUp
    case volumeDown
    case mute
    case bassUp
    case bassDown
    case trebleUp
    case trebleDown
    case display
    case input
    case srs
    case surroundUp
    case surroundDown
    case centerUp
    case centerDown
    case status
    case mediaKeys

    /// Byte sent in position 2 of the output report.
    public var code: UInt8 {
        switch self {
        case .power:        return 0x01
        case .volumeUp:     return 0xC0
        case .volumeDown:   return 0xC1
        case .mute:         return 0xCA
        case .bassUp:       return 0xCC
        case .bassDown:     return 0xCD
        case .trebleUp:     return 0xCE
        case .trebleDown:   return 0xCF
        case .display:      return 0x11
        case .input:        return 0x0F
        case .srs:          return 0x55
        case .surroundUp:   return 0x4B
        case .surroundDown: return 0x4C
        case .centerUp:     return 0x4D
        case .centerDown:   return 0x4E
        case .status:       return 0x4A
        case .mediaKeys:    return 0x4F
        }
    }

    /// Short name used by the command-line tool.
    public var cliName: String {
        switch self {
        case .power:        return "power"
        case .volumeUp:     return "vol+"
        case .volumeDown:   return "vol-"
        case .mute:         return "mute"
        case .bassUp:       return "bass+"
        case .bassDown:     return "bass-"
        case .trebleUp:     return "treble+"
        case .trebleDown:   return "treble-"
        case .display:      return "display"
        case .input:        return "input"
        case .srs:          return "srs"
        case .surroundUp:   return "surround+"
        case .surroundDown: return "surround-"
        case .centerUp:     return "center+"
        case .centerDown:   return "center-"
        case .status:       return "status"
        case .mediaKeys:    return "keys"
        }
    }

    public var summary: String {
        switch self {
        case .power:        return "Power on/off (toggle)"
        case .volumeUp:     return "Volume up one step"
        case .volumeDown:   return "Volume down one step"
        case .mute:         return "Mute (toggle)"
        case .bassUp:       return "Bass up one step"
        case .bassDown:     return "Bass down one step"
        case .trebleUp:     return "Treble up one step"
        case .trebleDown:   return "Treble down one step"
        case .display:      return "On-screen display of the Windows app"
        case .input:        return "Switch input USB / AUX"
        case .srs:          return "SRS TruSurround HD (toggle)"
        case .surroundUp:   return "Surround level up"
        case .surroundDown: return "Surround level down"
        case .centerUp:     return "Center level up"
        case .centerDown:   return "Center level down"
        case .status:       return "Show power, input and SRS state"
        case .mediaKeys:    return "MMReportToggle: maybe enables remote-control key reports (untested)"
        }
    }

    /// The speakers answer `0xAA` to these. The others are answered with `0xA0` and change nothing
    /// (or were not tested); use `ZCinemaAudioControls` for volume, bass, treble and mute.
    public var isExecuted: Bool {
        switch self {
        case .power, .input, .srs, .surroundUp, .surroundDown, .centerUp, .centerDown, .status: return true
        default: return false
        }
    }

    public init?(cliName: String) {
        guard let match = Self.allCases.first(where: { $0.cliName == cliName.lowercased() }) else { return nil }
        self = match
    }
}
