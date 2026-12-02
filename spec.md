# BTKissBridge — specification (spec-driven development)

What this repository is, what was decided, what is shown and what is open. Updated with
every change.

### Changelog

| Date | Change |
|---|---|
| 2026-12-02 | **Its own repository** (Gustavo: "there is a tool to connect kiss serial from a BLE and bluetooth at AX25ToolKit, please move it to repo and link it, also full document it, it is important to be set as a tool on its own"). Moved from AX25Toolkit (as of its commit 943d1cc): `bt_kiss_bridge`, `bt_sniffer`, the BLE / RFCOMM layers (`lib/bt_*`), `lib/ax25dump.hpp` (a copy: AX25Toolkit's own tools keep theirs), `etc/ble_kiss_monitor.py`, the radio guides (now docs/RADIOS.md), the reference chapters §18, §19, §23 of its README (now docs/REFERENCE.md) and design chapters (now docs/DESIGN.md). New: a standalone Makefile (all, install, uninstall, clean, deps, help), the full README, this spec, a CI build for Linux and macOS, the MIT licence. AX25Toolkit builds and installs it from the submodule `external/BTKissBridge`. |

## 0. Decisions

| # | Decision |
|---|---|
| D1 | **A tool of its own**, usable with any KISS program; AX25Toolkit uses it as a submodule and keeps its make targets (`bt_kiss_bridge`, `bt_sniffer`, `ble_kiss_bridge`). |
| D2 | **C++11, native stacks only**: BlueZ over D-Bus and BlueZ RFCOMM sockets on Linux, CoreBluetooth and IOBluetooth on macOS; no third-party libraries. MIT. |
| D3 | **Transparent**: KISS frames pass both ways unchanged (KISS commands from programs reach the radio); the bridge reassembles frames only to show them. |
| D4 | **PTY or TCP, not both**: a pseudo-terminal (linked at `/tmp/kiss`) for serial-port programs, or a KISS-over-TCP server for any number of clients. |
| D5 | **Program names kept** (`bt_kiss_bridge`, `bt_sniffer`, the `ble_kiss_bridge` link), so scripts and service units written for AX25Toolkit keep working. |

## 1. Requirements

| # | Requirement | Status |
|---|---|---|
| R1 | BLE KISS TNCs (GATT write + notify) on Linux and macOS | as moved from AX25Toolkit; used with VR-N76, VR-N7600, GA-5WB (docs/RADIOS.md) |
| R2 | Classic Bluetooth KISS TNCs (RFCOMM / SPP, channel by SDP) | Linux (BlueZ sockets) and macOS (IOBluetooth); used with TH-D75A / TH-D74A |
| R3 | Scan, inspect, test, sniff modes; a rich AX.25 monitor | done |
| R4 | A tap to watch a running bridge | `bt_sniffer` |
| R5 | Builds on its own; installs; fully documented | done (E1, README, docs/) |

## 2. Evidence

| # | What | Result |
|---|---|---|
| E1 | `make` on macOS (Apple clang, C++11, -Wall -Wextra -Wpedantic) | builds with no warnings; `bt_kiss_bridge` and `bt_sniffer` print their usage |
| E2 | CI (`.github/workflows/ci.yml`) | builds on Ubuntu (with libdbus-1-dev, libbluetooth-dev) and macOS |
| E3 | Radio use | from AX25Toolkit's history: the radios in docs/RADIOS.md, with the verification procedures there |

## 3. Open problems

| # | Problem | Next step |
|---|---|---|
| P1 | No automated tests (Bluetooth hardware needed). | A loopback test of the PTY / TCP side and the KISS reassembly with a fake transport. |
| P2 | Not yet re-tried on a radio since the move (the code is unchanged). | Run the verification in docs/RADIOS.md with one BLE and one Classic radio. |
