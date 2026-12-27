# Logitech Z Cinema: USB protocol

Obtained by static analysis of the official Windows software (`zcinema1013v.exe`, v1.0.13, 2010) and tested on real hardware with a Mac mini M4 in December 2026.

## USB device

| Field | Value |
|---|---|
| Vendor / product ID | `046D:0A0F` |
| Legacy ID in the driver INF (untested) | `098D:1EE3` |
| Audio | Standard USB Audio Class 1.0: 2 channels, 24-bit, 48 kHz. Works on macOS without drivers |
| Control | One HID interface: usage page `0x000C`, usage `0x0001`, 64-byte input and output reports |

The Windows driver only adds an SRS TruSurround HD filter on top of Windows' generic USB audio driver.

The speakers have two control paths: **HID reports** for power, input and SRS, and **USB Audio controls** for volume, bass, treble and mute.

## HID commands

Output report, padded with `0x00` to 64 bytes:

```
01 01 <command> 00 …
```

Every command is answered with an input report:

```
01 00 00 00 00 00 00 01 <command> <result>
```

`0xAA` was seen for commands that the speakers execute, and `0xA0` for commands that they receive but that change nothing.

| Name in the Windows app | Code | Result | Notes |
|---|---|---|---|
| Power | `0x01` | works | Toggle. Also works in standby |
| USBAUX | `0x0F` | works | Toggles the input, USB / AUX |
| SRSToggle | `0x55` | `AA` | Changes the SRS flag. Audible effect not confirmed |
| SurroundUp / SurroundDown | `0x4B` / `0x4C` | `AA` | No visible change in the status; tested with SRS off |
| CenterLevelUp / CenterLevelDown | `0x4D` / `0x4E` | `AA` | Same |
| HWStatus | `0x4A` | `AA` | Followed by the status report below |
| VolumeUp / VolumeDown | `0xC0` / `0xC1` | `A0` | Use the USB Audio controls |
| Mute | `0xCA` | `A0` | Use the USB Audio controls |
| BassUp / BassDown | `0xCC` / `0xCD` | `A0` | Use the USB Audio controls |
| TrebleUp / TrebleDown | `0xCE` / `0xCF` | `A0` | Use the USB Audio controls |
| Display | `0x11` | `A0` | According to the manual, an overlay on the PC screen |
| MMReportToggle | `0x4F` | untested | May enable remote-control key reports |
| LevelMode | `0x2D` | untested | |
| PresetA–D | `0x2E`–`0x31` | untested | According to the manual, they recall playlists and radio stations, not sound settings |

The app's table also has media keys, probably what the remote sends: Play `C6`, Pause `CB`, Stop `C7`, Next `C4`, Previous `C5`, Forward `C2`, Rewind `C3`, Record `D2`, Shuffle `D4`, Repeat `D5`, FullScreen `D6`, Music `D8`, Video `D9`, Photos `DA`.

### Status report

```
01 00 00 00 00 00 00 01 B2 <flags> 00 <volume> <bass>
```

| Flag | Meaning | Seen |
|---|---|---|
| `0x01` | Power on | `05` → `04` in standby |
| `0x04` | USB input (off = AUX) | `05` → `01` on AUX |
| `0x20` | SRS on | `05` → `25` |

The last two bytes match the volume and the bass in signed dB (`ED F6` = -19 and -10).

## Volume, bass, treble and mute

These are USB Audio Class 1.0 controls on Feature Unit 5, with absolute values that can be read back:

```
GET_CUR/MIN/MAX/RES  bmRequestType 0xA1, bRequest 0x81/0x82/0x83/0x84
SET_CUR              bmRequestType 0x21, bRequest 0x01
wValue = selector << 8, wIndex = 0x0500
```

| Control | Selector | Min | Max | Step | Raw units |
|---|---|---|---|---|---|
| Mute | 1 | | | | 1 byte, 0 or 1 |
| Volume | 2 | -55 dB | 0 dB | 1 dB | 1/256 dB, 2 bytes |
| Bass | 3 | -22 dB | +2 dB | 1 dB | 1/4 dB, 1 byte |
| Treble | 5 | -12 dB | +12 dB | 1 dB | 1/4 dB, 1 byte |

macOS changes the speakers' volume with its own volume slider.

## Open questions

- Does SRS have an audible effect without the Windows driver? The filter may have run on the PC.
- What do surround and center change with SRS on?
- How do the remote's buttons arrive? Only `01 00 00 00 00 00 00 02 B1 01` was captured, from an unknown button on a non-original remote.
