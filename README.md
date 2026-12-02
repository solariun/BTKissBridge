# BTKissBridge

Use a Bluetooth KISS TNC — a handheld radio with a TNC inside, over **Bluetooth Low
Energy** (BLE) or **Classic Bluetooth** (RFCOMM / SPP) — as if it were a serial KISS TNC
on a cable. `bt_kiss_bridge` connects to the radio and gives every AX.25 program a
normal KISS port: a **virtual serial port** (a PTY, `/tmp/kiss` by default) or a
**KISS-over-TCP server**. It can also scan, inspect a radio's Bluetooth services, send
test frames, and show every AX.25 frame going through.

Linux (BlueZ) and macOS (CoreBluetooth, IOBluetooth). C++11, no third-party libraries
beyond the system Bluetooth stacks. MIT licence.

```
   radio with a KISS TNC                  this computer
  ┌───────────────────┐  BLE (GATT) or  ┌────────────────┐  PTY /tmp/kiss  ┌──────────────────────┐
  │ VR-N76, GA-5WB,   │ ◄─────────────► │ bt_kiss_bridge │ ◄─────────────► │ ax25tnc, kissattach, │
  │ TH-D75, TH-D74 …  │  Classic (SPP)  │  (+ --monitor)  │  or TCP :8001   │ Direwolf clients,    │
  └───────────────────┘                 └────────────────┘                 │ APRS apps, BBS …     │
                                                                           └──────────────────────┘
```

It began as part of [AX25Toolkit](https://github.com/solariun/AX25Toolkit), which still
builds and installs it (as the submodule `external/BTKissBridge`); it is a tool of its
own and works with any KISS program.

---

## Contents

1. [What is in the box](#what-is-in-the-box)
2. [Build and install](#build-and-install)
3. [Quick start](#quick-start)
4. [Modes](#modes)
5. [Every option](#every-option)
6. [Connecting programs](#connecting-programs)
7. [The frame monitor](#the-frame-monitor)
8. [bt_sniffer — watch a running bridge](#bt_sniffer--watch-a-running-bridge)
9. [ble_kiss_monitor.py — the Python alternative](#ble_kiss_monitorpy--the-python-alternative)
10. [Linux: pairing, permissions, running as a service](#linux-pairing-permissions-running-as-a-service)
11. [Radios](#radios)
12. [Troubleshooting](#troubleshooting)
13. [How it works](#how-it-works)
14. [Licence](#licence)

In depth: [docs/REFERENCE.md](docs/REFERENCE.md) (each program's full reference),
[docs/RADIOS.md](docs/RADIOS.md) (radios), [docs/DESIGN.md](docs/DESIGN.md) (internals).

---

## What is in the box

| Program | What |
|---|---|
| `bt_kiss_bridge` | the bridge: BLE or Classic Bluetooth KISS TNC ↔ PTY or TCP; scan, inspect, test, sniff; rich AX.25 monitor |
| `ble_kiss_bridge` | the same program under its old name (a link) |
| `bt_sniffer` | a transparent tap between the bridge and a client: shows every KISS frame and AX.25 header both ways |
| `etc/ble_kiss_monitor.py` | a Python (bleak) scanner / monitor / PTY bridge for BLE, handy for quick checks on a machine without a compiler |

| Path | What |
|---|---|
| `src/bt_kiss_bridge.cpp` | the bridge: modes, PTY and TCP sides, KISS framing, monitor |
| `src/bt_sniffer.cpp` | the tap |
| `lib/bt_ble_native.h` | the BLE interface the bridge uses on both systems |
| `lib/bt_ble_linux.cpp` | BLE on Linux: BlueZ over D-Bus (GATT, notifications, bonding checks) |
| `lib/bt_ble_macos.mm` | BLE on macOS: CoreBluetooth |
| `lib/bt_rfcomm_macos.h/.mm` | Classic Bluetooth RFCOMM on macOS: IOBluetooth (on Linux: BlueZ sockets, in the bridge) |
| `lib/ax25dump.hpp` | AX.25 control-field decoding and hex dumps for the monitor (same format as AX25Toolkit's tools) |
| `docs/REFERENCE.md` | the full reference of each program: every mode and option in depth, TCP server mode, keep-alives, platform notes, automatic reconnection, debugging BLE traffic, output formats |
| `docs/RADIOS.md` | radio set-up guides and verification procedures |
| `docs/DESIGN.md` | architecture, data flow, BLE implementation notes |
| `spec.md` | this repository's specification: decisions, requirements, evidence, open problems |

## Build and install

```bash
git clone https://github.com/solariun/BTKissBridge.git
```

```bash
cd BTKissBridge && make deps
```

```bash
make
```

```bash
sudo make install
```

* **macOS**: Xcode Command Line Tools only (CoreBluetooth and IOBluetooth come with the
  system). The first run asks for Bluetooth permission for the terminal.
* **Linux**: a C++11 compiler, `pkg-config`, the D-Bus and BlueZ development packages —
  `make deps` installs them with apt, dnf or pacman (Debian/Ubuntu:
  `libdbus-1-dev libbluetooth-dev`). BlueZ 5 must be running (`bluetoothd`).
* `make install` puts `bt_kiss_bridge`, `bt_sniffer` and the `ble_kiss_bridge` link in
  `$(PREFIX)/bin` (`/usr/local/bin`; `make install PREFIX=/usr`) and the Python monitor
  in `~/.btkissbridge/`. `make uninstall`, `make clean`, `make help`.

## Quick start

```bash
bt_kiss_bridge --scan --ble
```

```bash
bt_kiss_bridge --ble --inspect "VR-N76"
```

```bash
bt_kiss_bridge --ble --device "VR-N76" --monitor
```

The bridge prints the PTY it made and links it to `/tmp/kiss`. In another terminal, any
KISS program uses that port, for example AX25Toolkit's terminal:

```bash
ax25tnc -c N0CALL -r N0CALL-1 /tmp/kiss
```

A Classic Bluetooth radio (Kenwood TH-D75 / TH-D74), paired first, the RFCOMM channel
found by SDP:

```bash
bt_kiss_bridge --bt --device 10:CA:BF:XX:XX:XX --monitor
```

Radios that need their own settings first (KISS mode, interface, bandwidth …):
[docs/RADIOS.md](docs/RADIOS.md).

## Modes

| Mode | Command | What it does |
|---|---|---|
| Scan | `--scan [--ble\|--bt] [--timeout s]` | lists named devices nearby; `--scan-all` also the unnamed ones |
| Inspect | `--inspect <ADDR>` | BLE: every GATT service and characteristic with its properties; Classic: SDP records and RFCOMM channels |
| Test | `--test <ADDR> [--call CALL]` | connects, sends a KISS UI test frame every 2 s from `CALL` (default NOC4LL), shows what comes back — the quickest end-to-end check |
| Sniff | `--sniff <ADDR> [--tx hex] [--tx-interval s]` | connects and shows every raw byte received with its KISS / AX.25 decoding; can send bytes (e.g. `--tx 'c0 c0'`, a KISS null) |
| Bridge | `--device <ADDR>` | the bridge itself: PTY (default) or TCP (`--server-port`) |

`<ADDR>` is a Bluetooth address (`AA:BB:CC:DD:EE:FF`) or, for BLE, a device name as
advertised (`"VR-N76"`); on macOS CoreBluetooth gives each device a UUID instead of its
address, and names are the easy way.

**PTY or TCP** (one or the other): by default a pseudo-terminal is made and
`/tmp/kiss` links to it (`--link path`, or `--link ''` for no link) — any program that
opens a serial port can use it. With `--server-port N` there is no PTY: a KISS-over-TCP
server listens on N (`--server-host` to bind one address; default all) and any number
of clients may connect at once.

## Every option

| Option | Modes | Meaning |
|---|---|---|
| `--ble` | all | use Bluetooth Low Energy (GATT) |
| `--bt` | all | use Classic Bluetooth (RFCOMM / SPP); bridge mode needs one of the two, unless `--service` (BLE) or `--channel` (Classic) says which |
| `--timeout <s>` | scan | how long to scan |
| `--device <ADDR>` | bridge | the radio to bridge |
| `--service <UUID>` | BLE | the GATT service of the TNC; without `--service/--write/--read` the bridge picks the service that has both a write and a notify characteristic (UUIDs of known radios: [docs/RADIOS.md](docs/RADIOS.md)) |
| `--write <UUID>` | BLE | the characteristic written to (to the radio) |
| `--read <UUID>` | BLE | the characteristic notified from (from the radio) |
| `--mtu <bytes>` | BLE | largest chunk written (default 517; the ATT MTU agreed with the radio caps it) |
| `--write-with-response` | BLE | write with response instead of without (slower; for TNCs that need it) |
| `--ble-ka <s>` | BLE | keep-alive: a KISS null every s seconds when idle, so the TNC does not drop the link (default 5; 0 off) |
| `--show-keepalive` | BLE | show the keep-alives in the monitor (hidden by default) |
| `--channel <N>` | Classic | the RFCOMM channel (0, the default: found by SDP) |
| `--link <path>` | PTY | the symlink to the PTY (default `/tmp/kiss`; `''`: none) |
| `--server-port <port>` | TCP | serve KISS over TCP on this port instead of a PTY |
| `--server-host <host>` | TCP | the address to listen on (default all) |
| `--monitor` | bridge | show every frame: direction, AX.25 addresses and type, control field, hex dump |
| `--tnc-init` | bridge | wake TNCs that start in command mode: KISS ON / RESTART / INTERFACE KISS / RESET, a 2 s wait, then TXDELAY, PERSISTENCE, SLOTTIME (KPC-3, TNC2 and clones) |
| `--call <CALL>` | test | the source callsign of the test frames |
| `--tx <hex>`, `--tx-interval <s>` | sniff | bytes to send once (or every s seconds) after connecting |

## Connecting programs

| Program | With the PTY (`/tmp/kiss`) | With TCP (`--server-port 8001`) |
|---|---|---|
| AX25Toolkit `ax25tnc` | `ax25tnc -c N0CALL -r N0CALL-1 /tmp/kiss` | `ax25tnc -c N0CALL -r N0CALL-1 localhost:8001` |
| AX25Toolkit `bbs` | `kiss = /tmp/kiss` in bbs.ini | `localhost:8001` |
| Linux kernel AX.25 | `kissattach /tmp/kiss radio` (an `/etc/ax25/axports` line `radio N0CALL-1 1200 255 2 BLE TNC`) | — (kissattach needs a serial port) |
| APRS programs (Xastir, YAAC, APRSIS32 …) | a "serial KISS TNC" on `/tmp/kiss` | a "KISS TCP" TNC on `localhost:8001` |
| [SpeedX](https://github.com/solariun/SpeedX) tools | the radio's KISS port beside SpeedX's own KISS TNC: both look the same to AX.25 programs | the same |

The TNC does the radio's modem (usually 1200 baud AFSK); the bridge only carries KISS
frames, and KISS parameter commands (TXDELAY, P, SLOTTIME …) from programs pass through
to the radio.

## The frame monitor

With `--monitor`, every frame is shown as it passes:

```
[14:02:31.512]  <- BLE  W1AW -> W1BBS-1  [SABM]
           ctrl=0x2f  U/SABM  P/F=1  (15 bytes)
           00000000  c0 00 ae 84 64 84 a6 a6 62 ae 82 6e 9e 40 61 3f  |....d...b..n.@a?|
```

| Tag | Path |
|---|---|
| `<- BLE` / `<- BT` | from the radio to the PTY / TCP clients (received on air) |
| `-> PTY` | from the PTY's program to the radio (to transmit) |
| `-> TCP` | from a TCP client to the radio |

The first line is the normal-brightness summary (time, direction, addresses, frame
type); the control-field detail and the hex dump are dimmed. KISS command frames
(TXDELAY, P, SLOTTIME …) show as a dimmed hex dump; a frame arriving in BLE pieces is
marked "(buffering)" until the KISS frame is whole. The format is the one AX25Toolkit's
`ax25kiss` and `ax25tnc` print (`lib/ax25dump.hpp`).

## bt_sniffer — watch a running bridge

`bt_sniffer` does not touch Bluetooth: it sits between the bridge's PTY (or TCP port)
and a client, passes everything both ways unchanged, and decodes every KISS frame and
AX.25 header in real time — for seeing exactly what a program and the radio say to each
other.

```bash
bt_kiss_bridge --ble --device "VR-N76" --link /tmp/kiss
```

```bash
bt_sniffer /tmp/kiss --link /tmp/kiss-tap
```

```bash
ax25tnc -c N0CALL /tmp/kiss-tap
```

The upstream may be TCP (`bt_sniffer localhost:8001 --link /tmp/kiss-tap`); the
downstream is always a PTY (default `/tmp/kiss-tap`).

## ble_kiss_monitor.py — the Python alternative

A single-file scanner, GATT inspector and PTY bridge for BLE TNCs, on any system with
Python 3 and `pip install bleak`:

```bash
python3 etc/ble_kiss_monitor.py --scan --timeout 15
```

```bash
python3 etc/ble_kiss_monitor.py --inspect AA:BB:CC:DD:EE:FF
```

```bash
python3 etc/ble_kiss_monitor.py --device AA:BB:CC:DD:EE:FF --service 00000001-ba2a-46c9-ae49-01b0961f68bb --write 00000003-ba2a-46c9-ae49-01b0961f68bb --read 00000002-ba2a-46c9-ae49-01b0961f68bb
```

It prints the PTY it made. `bt_kiss_bridge` is the one to run day to day (Classic
Bluetooth, TCP, keep-alives, bonding checks).

## Linux: pairing, permissions, running as a service

**BLE radios need an LE bond to transmit**: without encryption the radio receives
nothing written to it — the link is up and frames arrive, but nothing goes out. The
bridge warns when the bond is missing (`paired=no bonded=no`). Pair over LE (a
`pair` after an ordinary `scan on` makes a Classic link key, which does not encrypt BLE):

```bash
sudo bluetoothctl
```

```text
[bluetooth]# remove <MAC>
[bluetooth]# scan le
[bluetooth]# pair <MAC>
[bluetooth]# trust <MAC>
[bluetooth]# scan off
[bluetooth]# exit
```

**Classic radios** (TH-D75 / TH-D74): pair once (radio in pairing mode, Menu 934), then
the bridge finds the RFCOMM channel by SDP.

**Permissions**: BlueZ allows D-Bus GATT access to users in the `bluetooth` group (or
root); RFCOMM sockets may need root or `CAP_NET_RAW`. Running under `sudo` always works
for a first test:

```bash
sudo bt_kiss_bridge --ble --test "VR-N76"
```

**As a systemd service** (the unit AX25Toolkit's BBS installer writes, as an example):

```ini
[Unit]
Description=BLE-to-KISS bridge
After=bluetooth.target
Requires=bluetooth.target

[Service]
Type=simple
ExecStart=/usr/local/bin/bt_kiss_bridge --ble --device AA:BB:CC:DD:EE:FF --link /tmp/kiss --mtu 517 --ble-ka 5 --monitor
ExecStopPost=/bin/rm -f /tmp/kiss
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
```

Programs that use `/tmp/kiss` (kissattach, a BBS) should start after it (`After=` and
`BindsTo=` on the bridge's unit).

## Radios

Set-up guides, the settings that matter and why, BLE service UUIDs, and step-by-step
verification for: **Vero VR-N76 / VR-N7600** (BLE), **Retevis / Radioddity GA-5WB**
(BLE), **Kenwood TH-D75A / TH-D74A** (Classic Bluetooth) — and `--tnc-init` for TNCs
that start in command mode: [docs/RADIOS.md](docs/RADIOS.md).

The short version for BLE handhelds: KISS TNC **on**, digital voice mode **off**, upload
message **on**, bandwidth **wide** (25 kHz), scan **off**, talkaround **off**,
pre/de-emphasis **off**. For the TH-D75 / TH-D74: KISS interface (Menu 983) set to
**Bluetooth**, or reception stays silent.

## Troubleshooting

| What you see | Usually |
|---|---|
| Connected, frames received, nothing transmitted | Linux: no LE bond (pair with `scan le`, above); the radio's KISS TNC off or its digital mode on; the wrong `--write` characteristic |
| Nothing received at all | the TNC off; TH-D75/D74: Menu 983 not set to Bluetooth; the wrong `--read` characteristic (`--inspect` to check: it must have *notify*) |
| The link drops after a while idle | raise or enable `--ble-ka` |
| Frames cut or garbled on BLE | lower `--mtu` (some TNCs take 20-byte writes only); try `--write-with-response` |
| A TNC that answers in text, not KISS | `--tnc-init` |
| Classic: no channel found | pair first; put the radio in pairing mode for the first SDP query; or give `--channel` |
| macOS: nothing found by the scan | allow Bluetooth for the terminal (System Settings → Privacy & Security → Bluetooth) |
| What exactly did the program send? | `--monitor`, or `bt_sniffer` between the bridge and the program |

## How it works

The bridge reads the PTY (or TCP clients) and the radio in one poll loop. KISS frames
from programs are written to the radio as they are — in chunks no longer than the BLE
ATT MTU allows, without response unless asked — and bytes from the radio are passed to
every client as they arrive (the monitor reassembles KISS frames only to show them).
BLE notifications are enabled through the CCCD; on Linux the bridge checks the LE bond
and warns before the first silent transmit. It is made to run unattended: when the radio
goes away (power, range, timeout) it reconnects — up to 10 tries, 5 s apart — while the
PTY (and `/tmp/kiss`) or the TCP server stays up, so programs keep their connection. Architecture, class and data-flow diagrams,
and the BLE implementation notes (notifications, chunking against the ATT MTU, write
without response, direct writes): [docs/DESIGN.md](docs/DESIGN.md).

## Licence

[MIT](LICENSE) — Copyright (c) 2026 Gustavo Campos.
