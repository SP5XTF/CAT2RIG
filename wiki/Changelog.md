# Changelog

All CAT2RIG versions. Downloads: [Releases](https://github.com/SP5XTF/CAT2RIG/releases).

## 1.10.2
- **Save log…** (main window and Help menu): one text file with settings, the CAT2RIG log and the end of the
  Hamlib log, for testers to send. The log is now also kept in `~/Library/Logs/CAT2RIG/cat2rig.log`
  (about 3 MB plus one older file), so entries survive a freeze or a restart
- **Fix: `R None`** (repeater simplex) was answered with `RPRT -1` and never reached the radio
- Removed unused code, a stale translation and stray files; corrected outdated README and wiki pages
- 7 new tests (125 total)

## 1.10.1
- **Repeater shift and offset** (requested for QSO Studio): `R +` / `R -` / `R None`, `r`
  (Icom `0F 12` / `0F 11` / `0F 10`), `O <Hz>`, `o` (Icom `0D`, 3 bytes BCD in 100 Hz units)
- **Tone-squelch tone**: `\set_ctcss_sql`, `\get_ctcss_sql` (Icom `1B 01`)
- The same through the Hamlib driver (`rig_set_rptr_shift`, `rig_set_rptr_offs`, `rig_set_ctcss_sql`)
- Test confirming the CTCSS frame format (127.3 Hz = `1B 00 00 12 73`); `RPRT -9` means the radio
  rejected the command – the IC-706MKIIG doesn't set tone frequencies over CAT
- 3 new tests (118 total)

## 1.9.0
- **Split, CTCSS and satellite commands** (requested for QSO Studio): `S`/`s` split on/off,
  `I`/`i` TX frequency, `X`/`x` TX mode, `C`/`c` CTCSS tone, `U`/`u TONE`, `TSQL`, `SATMODE`,
  `V Main` / `V Sub`, with their long forms (`\set_split_vfo`, `\set_split_freq`, …)
- Icom/Xiegu (CI-V): split `0F`, TX VFO via `07 B0` exchange in one transaction (receive frequency
  and display are not disturbed), tone `1B 00`, TONE/TSQL/SATMODE `16 42/43/5A`, Main/Sub `07 D0/D1`
- Hamlib driver: the same through `rig_set_split_vfo/freq/mode`, `rig_set_ctcss_tone`, `rig_set_func`,
  `rig_set_vfo`
- Other built-in drivers answer `RPRT -11` (split off still answers `RPRT 0`); `V VFOA`/`V VFOB`
  stay no-ops so WSJT-X can't switch the radio's VFO
- `\dump_state` advertises the TONE, TSQL and SATMODE functions
- 8 new tests (115 total)

## 1.8.3
- `l STRENGTH` while transmitting returns S0 (-54) instead of “unsupported” – no misleading log entry during PTT

## 1.8.2
- Port list marks the ports of a multi-port USB interface as **port A / port B**
  (e.g. “Dual RS232” – one port for CI-V, the other for PTT)
- `l STRENGTH` / `l RFPOWER_METER` answer “radio not responding” (RPRT -5) instead of
  “unsupported” when the radio is silent
- 1 new test (107 total)

## 1.8.1
- **Log no longer flooded** by repeated unsupported queries from WSJT-X / Hamlib 4.7
  (`u TUNER`, `l RFPOWER` every 4 s): each unsupported query is logged once per server run,
  also across reconnects; set commands and errors are still logged every time
- `\get_func` / `\set_func` recognised as `u` / `U`
- 1 new test (106 total)

## 1.8.0
- **Power on the same meter in TX also for older Icoms** (IC-706MKIIG, IC-718, IC-746PRO,
  IC-756PROIII, IC-7000, IC-7200, IC-7410, IC-7600, IC-9100, Xiegu): while transmitting the meter
  reading (CI-V 15 02) is shown as **relative power** “≈ %” – these radios have no power-read command
- **Peak hold** marker on the PO bar (held 2 s)
- Power reading is reset at each PTT, so a stale value from the previous transmission is never shown
- **Apple Silicon only** – the app and the bundled Hamlib are built for arm64 (smaller download, faster build); Intel Macs are no longer supported
- **Larger, more legible app icon** – the transceiver and waves now fill the icon tile; bigger display digits
- **macOS 26+ icon format** (Icon Composer `Resources/AppIcon.icon`, compiled to `Assets.car` by `build_app.sh`) – the icon fills the whole Dock tile instead of sitting small in a white frame; the classic `.icns` stays for macOS 13–15

## 1.7.1
- **Fix: Stop froze the app** when the radio didn't answer. Serial writes could block forever
  when the device didn't take data; the port now works non-blocking with time limits, closing
  discards pending output, and Stop closes the radio in the background
- **Port renamed after a reboot**: CAT2RIG remembers the interface by its USB identity
  (vendor/product ID, serial number, interface) and finds it under the new `/dev/cu.*` name –
  auto-start no longer opens a different device that took the old name
- Port list shows the USB device name and serial number
- 9 new tests, incl. a pseudo-terminal that never reads (105 total)

## 1.7.0
- **S-meter and power meter** in the main window: S1…S9+60 while receiving, output power (%) while
  transmitting – Icom/Xiegu (CI-V 15 02 / 15 11), newer Yaesu (SM0 / RM5), FT-817/857/897
  (status 0xE7 / 0xF7) and Hamlib (STRENGTH / RFPOWER_METER); calibration tables from Hamlib
- rigctl: `l STRENGTH` and `l RFPOWER_METER` (advertised in `\dump_state`), so loggers can show them
- 8 new tests (96 total)

## 1.6.0
- **Hamlib included** (4.7.2, LGPL 2.1) – new **Driver: Hamlib** option gives access to every radio
  supported by Hamlib (300+ models) without installing anything; models picked from a menu
  grouped by manufacturer
- Hamlib *Dummy* model works as a radio simulator (no port needed) – test WSJT-X without a radio
- Hamlib messages go to `~/Library/Logs/CAT2RIG/hamlib.log`; *Show CAT frames* turns on Hamlib tracing
- `scripts/build_hamlib.sh` builds a universal (arm64 + x86_64) libhamlib from the official release
  (checksum-verified); `build_app.sh` and GitHub Actions bundle it into the app
- Built-in drivers stay the default; CAT2RIG still works if the library is missing
- License notice: `THIRD_PARTY_NOTICES.md`, help window, `Contents/Resources/Hamlib`
- 7 new tests against the real Hamlib library, incl. cross-check of the catalogue's Hamlib numbers (88 total)

## 1.5.0
- **41 radio models** (catalogue checked against the Hamlib 4.7.1 list). New:
  Icom IC-7200, IC-7410, IC-7600, IC-9100, IC-746PRO, IC-756PROIII; Xiegu X108G;
  Yaesu FTDX5000, FTDX3000, FTDX1200, FT-2000; Elecraft K2; QRP Labs QDX/QCX/QMX; (tr)uSDX
- Every model carries its **Hamlib model number** (groundwork for an optional Hamlib driver)
- **✓ verified** marker in the model list for radios tested on real hardware
- `scripts/radio_table.py` generates the supported-radios tables (README, wiki) from the code
- New wiki page *Supported Radios* with CI-V addresses, baud rates, CAT PTT, DATA and Hamlib numbers
- 2 new tests (81 total)

## 1.4.0
- **Support for many radios**: Icom (IC-7000, IC-7100, IC-7300, IC-705, IC-9700, IC-7610, IC-718,
  other CI-V), Xiegu (G90, X6100, X5105), Yaesu text CAT (FT-991/991A, FT-891, FT-710, FTDX10,
  FTDX101, FT-950, FT-450D), Yaesu binary CAT (FT-817/818, FT-857, FT-897), Kenwood (TS-590,
  TS-480, TS-2000) and Elecraft (K3, KX2/KX3, K4)
- Model picker with default baud rate, stop bits, RTS/CTS, CI-V address and PTT
- **CAT PTT** (CI-V 1C 00, Yaesu TX1/TX0, Kenwood TX/RX, FT-817 08/88)
- **DATA mode** for Icom radios with 1A 06 (USB-D) and Yaesu DATA-USB; reported to clients as PKTUSB
- Stop bits and RTS/CTS hardware flow control options
- `\dump_state` covers 4 m and 23 cm and advertises CW-R, RTTY-R and PKT modes
- Common driver interface (`RigBackend`), drivers `IcomRig`, `TextCatRig`, `YaesuBinaryRig`
- 20 new tests with Kenwood, Yaesu and FT-817 simulators (79 total)
- Rewritten in-app help (PL/EN): radio settings, main window, extended troubleshooting
- Warning when RTS/CTS and RTS PTT are set on the same port
- Project wiki (EN/PL) in `wiki/`, release notes in `docs/releases/`
- Help menu: Wiki, check for new versions, report a problem, project page (github.com/SP5XTF/CAT2RIG); clickable links in help and About

## 1.3.2
- **Faster response to client commands.** macOS App Nap no longer slows CAT2RIG down when its
  window is in the background (activity assertion + `NSAppSleepDisabled`).
- Client commands (WSJT-X) take priority over background polling of the radio
- TCP_NODELAY on rigctl connections, shorter timeout for the VFO-mode command
- Commands taking ≥ 300 ms are logged ("Slow radio response")
- 1 new test (58 total)
- DMG installer (`build_dmg.sh`), attached to GitHub releases

## 1.3.1
- **Fix: crash while the radio is scanning (SCAN).** Collisions on the CI-V bus produced
  frames without the end byte; two frames were glued together and decoding the frequency
  overflowed. The frame parser now resynchronises on every preamble, rejects invalid BCD
  data and wrong lengths, and limits the receive buffer.
- 4 new tests, including a 300-frame scan flood with collisions (57 total)

## 1.3
- Renamed from Civ2Rig to **CAT2RIG** (settings are migrated automatically)
- **SCAN indicator**: detects rapid frequency changes from the radio (radio scanning or fast knob),
  logs start and end of scanning; client-requested changes are ignored
- 3 new tests (53 total)

## 1.2
- Launch at macOS login (Settings, ⌘,)
- App icon, built-in help (⌘?), English translation, language picker
- Auto-start of the radio connection, waits for the USB interface
- Version shown in the main window

## 1.1
- Switches the radio from memory mode (V/M) to VFO before setting the frequency
- `\get_lock_mode` / `\set_lock_mode` (Hamlib 4.7)
- PTT port opened non-exclusively (WSJT-X may open it too)
- Set commands and unsupported commands always shown in the log
- Control test (set frequency, PTT) without a client
- Accepts VFO arguments (`F VFOA …`), reports `has_set_vfo=1`
- Fixed priority inversion and Sendable warnings
- Core library split out, 50 XCTest tests

## 1.0
- First SwiftUI version: CI-V ↔ rigctld bridge for the Icom IC-706MKIIG
