# ZCinemaMac

Control the **Logitech Z Cinema** (2008) speakers from macOS, without Windows.

Logitech only released Windows software for these speakers, and that software is what turns them on and sets bass and treble. This project documents their USB protocol and includes a Swift library and a command-line tool that use it.

## What works

Tested on a Z Cinema (`046D:0A0F`) with a Mac mini M4:

- Power on and off, including from standby
- USB / AUX input
- Bass, treble and mute, with exact values in dB
- Reading power, input, SRS and tone levels
- Audio and volume, which macOS handles without drivers

SRS, surround and center are accepted by the speakers, but their audible effect is not confirmed.

## Usage

Requires macOS 13 or later and Xcode or its Command Line Tools.

```sh
swift build -c release
.build/release/zcinema list          # is it detected?
.build/release/zcinema power         # on / off
.build/release/zcinema status        # power, input and SRS
.build/release/zcinema input         # USB / AUX
.build/release/zcinema tone          # volume, bass and treble
.build/release/zcinema set bass -3   # exact value in dB
.build/release/zcinema neutral       # bass and treble at 0 dB
.build/release/zcinema mute on
```

Run `zcinema` alone to see every command. If macOS asks for **Input Monitoring** permission for Terminal, allow it.

`tools/test_commands.sh` tries the commands one by one and saves what you heard. Results from other units are welcome.

## Library

```swift
import ZCinemaKit

try ZCinemaController().send(.power)
try ZCinemaAudioControls.write(.bass, raw: -3 * 4)   // 1/4 dB units
```

## How the protocol was found

By studying how the original Windows app talks to the speakers, reading their USB descriptors and testing on real hardware, only to make them work with macOS. See [docs/PROTOCOL.md](docs/PROTOCOL.md).

This repository does not include any Logitech files or code.

## Disclaimer

Independent project, not affiliated with or endorsed by Logitech. Logitech and Z Cinema are trademarks of their respective owners. Use at your own risk.

## License

[MIT](LICENSE): free to use, change and share, also commercially. The one condition is to keep the copyright and license notice in copies and in projects that reuse this code. If it helped you, a link to this repository is appreciated, so more people with these speakers can find it.

---

### Español

Herramienta para controlar los parlantes Logitech Z Cinema desde macOS por USB, sin el software original de Windows: encender, cambiar la entrada, silenciar y ajustar bajo y agudos. Incluye la documentación del protocolo, probado con el equipo real. Es de uso libre (licencia MIT): puedes usarlo, modificarlo y compartirlo, conservando el aviso de autoría.
