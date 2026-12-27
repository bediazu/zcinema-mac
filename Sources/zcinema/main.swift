import Foundation
import ZCinemaKit

func printUsage() {
    print("""
    zcinema — control a Logitech Z Cinema from macOS over USB

    Usage: zcinema <command>

      list                    Show the Z Cinema's USB HID interfaces
      tone                    Show the speakers' volume, bass and treble
      set <bass|treble> <dB>  Set an exact value, e.g. set bass -3
      neutral                 Set bass and treble to 0 dB
      mute <on|off>           Mute or unmute the speakers
      monitor [command...]    Send HID commands and print the raw replies

    HID commands:
    """)
    for command in ZCinemaCommand.allCases where command.isExecuted { printCommand(command) }
    print("\nHID codes that the speakers don't execute or that are untested (only useful with monitor):")
    for command in ZCinemaCommand.allCases where !command.isExecuted { printCommand(command) }
}

func printCommand(_ command: ZCinemaCommand) {
    let name = command.cliName.padding(toLength: 12, withPad: " ", startingAt: 0)
    print(String(format: "  %@ 0x%02X  %@", name, command.code, command.summary))
}

func fail(_ message: String) -> Never {
    print("Error: \(message)")
    exit(2)
}

func printTone() throws {
    for control in ZCinemaAudioControls.Control.allCases {
        let r = try ZCinemaAudioControls.read(control)
        let units = control.unitsPerDecibel
        print(String(format: "%@: %.0f dB  (min %.0f, max %.0f)", control.rawValue,
                     Double(r.current) / units, Double(r.minimum) / units, Double(r.maximum) / units))
    }
}

func setTone(_ control: ZCinemaAudioControls.Control, decibels: Int) throws {
    let units = Int(control.unitsPerDecibel)
    let range = try ZCinemaAudioControls.read(control)
    let low = range.minimum / units, high = range.maximum / units
    guard low <= decibels, decibels <= high else {
        fail("\(control.rawValue) goes from \(low) to \(high) dB.")
    }
    try ZCinemaAudioControls.write(control, raw: decibels * units)
}

func listInterfaces() throws {
    let controller = try ZCinemaController()
    let interfaces = controller.interfaces()
    if interfaces.isEmpty { throw ZCinemaError.deviceNotFound }
    for i in interfaces {
        print(String(format: "%04X:%04X  UsagePage 0x%04X  Usage 0x%04X  OutputReport %d bytes  InputReport %d bytes",
                     i.vendorID, i.productID, i.usagePage, i.usage, i.maxOutputReportSize, i.maxInputReportSize))
    }
    print(String(format: "HID access: %@ (0x%08X)", controller.openResult == 0 ? "OK" : "BLOCKED",
                 UInt32(bitPattern: controller.openResult)))
}

func printStatus() throws {
    let link = try ZCinemaLink()
    var received: ZCinemaHardwareStatus?
    link.onStatus = { received = $0 }
    try link.send(.status)
    let deadline = Date().addingTimeInterval(2)
    while received == nil, Date() < deadline {
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.1))
    }
    guard let status = received else { throw ZCinemaError.invalidResponse }
    print("power: \(status.isOn ? "on" : "standby")")
    print("input: \(status.isUSBInput ? "USB" : "AUX")")
    print("SRS:   \(status.srs ? "on" : "off")")
}

func monitor(_ names: [String]) throws {
    let commands = names.map { name -> ZCinemaCommand in
        guard let command = ZCinemaCommand(cliName: name) else { fail("Unknown command '\(name)'.") }
        return command
    }
    let controller = try ZCinemaController()
    if controller.interfaces().isEmpty { throw ZCinemaError.deviceNotFound }
    ZCinemaMonitor(controller: controller).run(
        commands: commands,
        listenSeconds: commands.isEmpty || commands.contains(.mediaKeys) ? 30 : 2
    )
}

let arguments = Array(CommandLine.arguments.dropFirst())

do {
    switch arguments.first {
    case "list" where arguments.count == 1:
        try listInterfaces()
    case "tone" where arguments.count == 1:
        try printTone()
    case "neutral" where arguments.count == 1:
        try setTone(.bass, decibels: 0)
        try setTone(.treble, decibels: 0)
        try printTone()
    case "set":
        guard arguments.count == 3,
              let control = ZCinemaAudioControls.Control(rawValue: arguments[1]), control != .volume,
              let decibels = Int(arguments[2]) else { fail("Usage: zcinema set <bass|treble> <dB>") }
        try setTone(control, decibels: decibels)
        try printTone()
    case "mute":
        guard arguments.count == 2, ["on", "off"].contains(arguments[1]) else { fail("Usage: zcinema mute <on|off>") }
        try ZCinemaAudioControls.setMuted(arguments[1] == "on")
    case "status" where arguments.count == 1:
        try printStatus()
    case "monitor":
        try monitor(Array(arguments.dropFirst()))
    default:
        guard arguments.count == 1, let command = ZCinemaCommand(cliName: arguments[0]) else {
            printUsage()
            exit(1)
        }
        guard command.isExecuted else {
            fail("the speakers don't execute '\(command.cliName)' over HID. Use the Mac's volume, 'set' or 'mute' instead.")
        }
        try ZCinemaController().send(command)
        print(String(format: "Sent '%@' (0x%02X).", command.cliName, command.code))
    }
} catch {
    fail("\(error)")
}
