# BTKissBridge — reference

<!-- Moved from AX25Toolkit's README §19, §23 and §18 (2026-12-02), with the tools. The
     section numbers below are the new ones; the text is as it was there. -->

The full reference of each program. Start with the [README](../README.md); radio set-up:
[RADIOS.md](RADIOS.md); internals: [DESIGN.md](DESIGN.md).

## 1. bt_kiss_bridge — Bluetooth KISS Bridge (BLE + Classic BT)

`bt_kiss_bridge` is a native C++11 Bluetooth KISS bridge supporting both
**BLE** (GATT) and **Classic Bluetooth** (RFCOMM/SPP).  It replaces
`ble_kiss_monitor.py`, offering the same modes with no Python dependency.

| Transport | Library / Framework | Platforms | Use case |
|-----------|-------------------|-----------|----------|
| **BLE** | Native: BlueZ D-Bus (Linux) / CoreBluetooth (macOS) | Linux + macOS | Mobilinkd TNC4, NinoTNC-BT, etc. |
| **Classic BT** | BlueZ RFCOMM / IOBluetooth RFCOMM | Linux + macOS | Kenwood TH-D75, TH-D74, other SPP radios |

> Architecture diagrams and implementation notes: [DESIGN.md — bt_kiss_bridge Architecture](DESIGN.md#10-bt_kiss_bridge--architecture).

### Build

```bash
# 1 — install dev headers (once)
#   macOS : no extra deps (CoreBluetooth + IOBluetooth are system frameworks)
#   Ubuntu: sudo apt-get install libdbus-1-dev libbluetooth-dev
#   Fedora: sudo dnf install dbus-devel bluez-libs-devel

# 2 — build everything
make

# Or build only bt_kiss_bridge explicitly:
make bt_kiss_bridge   # compile the bridge (no external deps needed)

# 3 — (optional) install to /usr/local/bin alongside the other tools
sudo make install
```

> On macOS, `bt_rfcomm_macos.mm` is compiled as Objective-C++ and linked
> automatically.  No extra dependencies — IOBluetooth is part of the OS.

### Four operating modes

| Mode | Flag | Description |
|------|------|-------------|
| `scan` | `--scan [--ble\|--bt]` | Discover nearby devices (BLE by RSSI, BT by inquiry) |
| `inspect` | `--inspect ADDR [--ble\|--bt]` | List services: GATT (BLE) or SDP (BT) |
| `bridge` | `--device ADDR --ble ...` | PTY/TCP ↔ BLE GATT TNC |
| `bridge` | `--device ADDR --bt [--channel N]` | PTY/TCP ↔ Classic BT RFCOMM (SPP) |

### Quick start — BLE (Mobilinkd, NinoTNC-BT, etc.)

```bash
# 1. Find BLE devices
./bt_kiss_bridge --scan --ble --timeout 15

# 2. Identify GATT UUIDs
./bt_kiss_bridge --inspect AA:BB:CC:DD:EE:FF --ble

# 3. Start bridge (PTY or TCP)
./bt_kiss_bridge --ble \
    --device   AA:BB:CC:DD:EE:FF \
    --service  00000001-ba2a-46c9-ae49-01b0961f68bb \
    --write    00000003-ba2a-46c9-ae49-01b0961f68bb \
    --read     00000002-ba2a-46c9-ae49-01b0961f68bb

# 4. Connect with ax25tnc
ax25tnc -c W1AW -r W1BBS-1 /dev/pts/3
```

### Quick start — Classic BT (Kenwood TH-D75, TH-D74, etc.)

```bash
# 1. Find Classic BT devices
./bt_kiss_bridge --scan --bt --timeout 15

# 2. Inspect SDP services (auto-detects RFCOMM channel)
./bt_kiss_bridge --inspect 00:11:22:33:44:55 --bt

# 3. Start bridge (channel auto-detected via SDP, or specify --channel N)
./bt_kiss_bridge --bt --device 00:11:22:33:44:55 --monitor

# 4. Connect with ax25tnc (via PTY)
ax25tnc -c PU5GUS -r PU5GUS-1 /tmp/kiss

# Or via TCP multi-client
./bt_kiss_bridge --bt --device 00:11:22:33:44:55 --server-port 8001
ax25tnc -c PU5GUS -r PU5GUS-1 localhost:8001
```

### Options

| Flag | Default | Description |
|------|---------|-------------|
| `--ble` | — | Use BLE (GATT) transport |
| `--bt` | — | Use Classic Bluetooth (RFCOMM/SPP) transport |
| `--channel N` | auto (SDP) | RFCOMM channel number (Classic BT only); 0 or omitted = auto-detect via SDP |
| `--mtu N` | 517 | Cap BLE write chunk to N bytes (actual MTU negotiated by OS) |
| `--write-with-response` | off | Force write-with-response (BLE only, auto-detected by default) |
| `--timeout S` | 10 | Scan / connect timeout in seconds |
| `--ble-ka S` | 5 | BLE keep-alive interval in seconds (sends KISS null frame when idle); 0 = off |
| `--monitor` | off | Print decoded KISS + AX.25 frames in real-time |
| `--link PATH` | `/tmp/kiss` | Symlink path for the PTY slave device |
| `--server-port P` | — | Start a TCP KISS server on port P; enables multi-client bridging |
| `--server-host H` | `0.0.0.0` | Bind the TCP server to a specific host/IP |

### TCP server mode (`--server-port`)

When `--server-port` is given, `bt_kiss_bridge` listens on a TCP port and
acts as a KISS-over-TCP server.  Any number of TCP clients can connect
simultaneously and share the same TNC:

```bash
# Bridge via BLE + TCP server
./bt_kiss_bridge --ble --device AA:BB:CC:DD:EE:FF \
    --service ... --write ... --read ... --server-port 8001

# Bridge via Classic BT + TCP server
./bt_kiss_bridge --bt --device 00:11:22:33:44:55 --server-port 8001

# Connect from any machine on the network:
ax25tnc -c W1AW -r W1BBS-1 192.168.1.50:8001
```

Traffic flow:
- **Radio → TCP clients + PTY**: every received frame is forwarded to the PTY
  master *and* all connected TCP clients simultaneously.
- **TCP client → Radio**: any write from any TCP client is sent to the TNC.
- **PTY → Radio**: the local PTY path continues to work alongside TCP clients.

### BLE keep-alive (`--ble-ka`)

BLE TNCs often have an application-level inactivity timer.  `--ble-ka S`
(default **5 s**) sends a KISS null frame `{0xC0, 0xC0}` to reset the timer.
Classic BT does not need this — RFCOMM handles link maintenance natively.

### Platform-specific notes

| Feature | Linux | macOS |
|---------|-------|-------|
| BLE transport | Native BlueZ D-Bus (`bt_ble_linux.cpp`) | Native CoreBluetooth (`bt_ble_macos.mm`) |
| Classic BT transport | BlueZ RFCOMM socket (`AF_BLUETOOTH`) | IOBluetooth RFCOMM (`bt_rfcomm_macos.mm`) |
| BT scan | HCI inquiry (`hci_inquiry`) | `IOBluetoothDeviceInquiry` |
| BT inspect (SDP) | BlueZ SDP API (`sdp_connect`) | `performSDPQuery` + `services` |
| SPP channel detection | `sdp_service_search_attr_req` (UUID 0x1101) | `hasServiceFromArray:` + `getRFCOMMChannelID:` |
| I/O model (BT) | RFCOMM socket fd → `select()` | Delegate callback → `pipe()` fd → `select()` + `CFRunLoopRunInMode` pump |
| Build dependency | `libbluetooth-dev` (`-lbluetooth`) | IOBluetooth.framework (built-in) |

### Automatic reconnection

`bt_kiss_bridge` is designed to run as a long-lived background service.  When
the connection drops (TNC power-cycled, out of range, timeout, etc.),
the bridge automatically attempts to reconnect:

- **Up to 10 reconnection attempts** with a 5-second pause between each
- **PTY and TCP server stay alive** across disconnects — clients keep their
  file descriptors open and resume transparently once the link is re-established
- The symlink (e.g. `/tmp/kiss`) remains valid throughout

### Notes

- BLE uses native platform APIs — no external dependencies. Linux uses BlueZ via D-Bus (`libdbus`), macOS uses CoreBluetooth (system framework).
- All transports now provide a real `read_fd()` (pipe fd) for unified `select()` I/O.
- `make install` / `make uninstall` handle both `bt_kiss_bridge` and the `ble_kiss_bridge` backward-compat symlink.
- The TCP server uses a dual-stack IPv6 socket (`IPV6_V6ONLY=0`) with automatic IPv4-only fallback.

### Debugging BLE traffic

These tools help diagnose BLE issues (radio not transmitting,
GATT errors, notify subscription problems, etc.):

#### bt_sniffer — KISS proxy tap (all platforms)

`bt_sniffer` sits transparently between `bt_kiss_bridge` and `ax25tnc`,
forwarding all traffic in both directions while decoding every KISS frame
and AX.25 header in real-time.  The bridge and client operate normally —
the sniffer only observes.

```
Terminal 1 (bridge):   ./bin/bt_kiss_bridge --ble --device "VR-N76" --link /tmp/kiss
Terminal 2 (sniffer):  ./bin/bt_sniffer /tmp/kiss --link /tmp/kiss-tap
Terminal 3 (client):   ./bin/ax25tnc -c N0CALL /tmp/kiss-tap
```

Or with a TCP upstream:

```
Terminal 1:  ./bin/bt_kiss_bridge --ble --device "VR-N76" --server-port 8001
Terminal 2:  ./bin/bt_sniffer localhost:8001 --link /tmp/kiss-tap
Terminal 3:  ./bin/ax25tnc -c N0CALL /tmp/kiss-tap
```

Output example:

```
[14:30:01.234]  <- BRIDGE  23 bytes
    00000000  c0 00 82 a4 64 98 9a 62  40 40 40 40 40 40 e0  |....d..b@@@@@@@|
    └─ [KISS<-#1 port=0]  AX.25: W1AW -> CQ  [UI]

[14:30:02.111]  -> BRIDGE   4 bytes
    00000000  c0 01 28 c0                                     |..(.|
    └─ [KISS->#2 port=0]  ctrl: TXDELAY  val=40 (0x28)
```

#### btmon — HCI-level BLE sniffer (Linux only)

```bash
# Capture to file while running the bridge:
sudo btmon -w /tmp/bt.log &
./bin/bt_kiss_bridge --ble --device 38:D2:00:01:61:35

# Review capture:
sudo btmon -r /tmp/bt.log | less

# Or pipe live to Wireshark:
sudo btmon -w - | wireshark -k -i -
```

---

## 2. bt_sniffer — KISS Proxy Tap

`bt_sniffer` is a transparent proxy that sits between `bt_kiss_bridge` (or any
KISS source) and an AX.25 client.  It forwards all traffic in both directions
unchanged while decoding and printing every KISS frame and AX.25 header in
real-time.  Neither the bridge nor the client needs to be modified — they
connect as normal, with the sniffer invisibly in the middle.

### Build

```bash
make bt_sniffer
# or as part of the full build:
make
```

### When to use it

- Radio not transmitting — verify frames are actually reaching the transport
- Wrong frame content — see exactly what bytes are going to/from the TNC
- Protocol debugging — compare KISS parameter frames sent by a client against
  what the TNC expects
- Unknown frame types — decode proprietary or unexpected frames from a radio

### Architecture

```
[bt_kiss_bridge]  ←→  [bt_sniffer]  ←→  [ax25tnc / bbs / ax25send]
  upstream                 │                     downstream client
  (PTY or TCP)        decode + print
```

`bt_sniffer` creates its own PTY (`--link /tmp/kiss-tap`) that clients connect
to.  It connects to the upstream bridge via PTY path or TCP address.  Traffic
in both directions is decoded and printed, then forwarded unchanged.

### Usage

**Tap a PTY bridge:**

```bash
# Terminal 1 — start the bridge as normal
./bin/bt_kiss_bridge --ble --device "GA-5WB" --link /tmp/kiss

# Terminal 2 — start the sniffer tap
./bin/bt_sniffer /tmp/kiss --link /tmp/kiss-tap

# Terminal 3 — client connects to the tap, not the bridge
./bin/ax25tnc -c W1AW /tmp/kiss-tap
```

**Tap a TCP bridge:**

```bash
# Terminal 1 — bridge in TCP server mode
./bin/bt_kiss_bridge --ble --device "GA-5WB" --server-port 8001

# Terminal 2 — sniffer connects upstream via TCP, exposes a PTY tap
./bin/bt_sniffer localhost:8001 --link /tmp/kiss-tap

# Terminal 3 — client uses the tap PTY
./bin/ax25tnc -c W1AW /tmp/kiss-tap
```

### Output format

```
[14:30:01.234]  <- BRIDGE  23 bytes
    00000000  c0 00 8e 64 aa 8e 96 40  62 40 40 40 40 40 e0  |...d...@b@@@@@.|
    └─ [KISS<-#1 port=0]  AX.25: W1AW -> CQ  [UI]

[14:30:02.111]  -> BRIDGE   4 bytes
    00000000  c0 01 28 c0                                     |..(.|
    └─ [KISS->#2 port=0]  ctrl: TXDELAY  val=40 (0x28)  → 400 ms

[14:30:03.445]  <- BRIDGE  37 bytes
    00000000  c0 00 82 a0 6a a4 40 40  e0 82 a0 6a a4 62 61  |....j.@....j.ba|
    └─ [KISS<-#3 port=0]  AX.25: W1AW-1 -> W1BBS-1  [SABM]
```

Direction markers:
- `<- BRIDGE` — frame received from the bridge/radio (arriving at client)
- `-> BRIDGE` — frame sent by the client (going to the radio)

Each frame shows: timestamp, direction, byte count, hex dump, and a decoded
summary of the KISS command and AX.25 content.

---

## 3. ble_kiss_monitor.py — BLE KISS Scanner & AX.25 Monitor

`ble_kiss_monitor.py` is a pure-Python companion tool for debugging and
monitoring AX.25/KISS traffic through Bluetooth Low Energy TNCs (Mobilinkd,
WB2OSZ NinoTNC-BT, or any BLE-UART bridge paired with a KISS TNC).

### Requirements

```bash
pip install bleak
```

### Three operating modes

| Mode | Flag | Description |
|------|------|-------------|
| `scan` | `--scan` | Discover nearby BLE devices, show name / address / RSSI / advertised services |
| `inspect` | `--inspect ADDR` | Connect and enumerate every GATT service + characteristic with properties and current values |
| `monitor` | `--device ADDR` | Subscribe to notify characteristic and decode every KISS/AX.25 frame in real time |

### Quick start

```bash
# 1. Find devices
python3 ble_kiss_monitor.py --scan --timeout 15

# 2. Identify service/characteristic UUIDs
python3 ble_kiss_monitor.py --inspect AA:BB:CC:DD:EE:FF

# 3. Monitor AX.25 traffic
python3 ble_kiss_monitor.py \
    --device   AA:BB:CC:DD:EE:FF \
    --service  00000001-ba2a-46c9-ae49-01b0961f68bb \
    --write    00000003-ba2a-46c9-ae49-01b0961f68bb \
    --read     00000002-ba2a-46c9-ae49-01b0961f68bb
```

### Scan output

```
────────────────────────────────────────────────────────────────────
  Name   : Mobilinkd TNC4
  Address: AA:BB:CC:DD:EE:FF
  RSSI   : -61 dBm
  Services advertised:
    00000001-ba2a-46c9-ae49-01b0961f68bb
```

### Inspect output

```
════════════════════════════════════════════════════════════════════
Service : 00000001-ba2a-46c9-ae49-01b0961f68bb
          Unknown

  Characteristic: 00000002-ba2a-46c9-ae49-01b0961f68bb
  Handle        : 0x0003
  Properties    : notify | read
  Description   : Unknown

  Characteristic: 00000003-ba2a-46c9-ae49-01b0961f68bb
  Handle        : 0x0005
  Properties    : write | write-without-response
  Description   : Unknown
```

The tool prints a ready-to-use `--device` / `--service` / `--write` / `--read`
command at the end of inspect output.

### Monitor output

Each BLE notification is decoded through the KISS state machine and then
fully decoded as AX.25:

```
────────────────────────────────────────────────────────────────────
[19:55:23.938]  ← BLE RX   18 bytes  raw: c0008e64aa8e964062...3fc0
  KISS  port=0  type=0(DATA)
  AX25  payload (16b): 8e64aa8e964062...3f
  ┌─ G2UGK-3 → G2UGK-1  [SABM(P)]
  │  ctrl=0x3F  type=SABM
  └─

[19:55:25.120]  ← BLE RX   20 bytes  raw: c0008e64...f063c0
  KISS  port=0  type=0(DATA)
  AX25  payload (18b): ...
  ┌─ G2UGK-1 → G2UGK-3  [I(NS=0,NR=0)] PID=NoL3
  │  ctrl=0x00  type=I
  └─ info (8b): "Hello!\r\n"
```

### Frame types decoded

| Class | Examples |
|-------|---------|
| U-frames | SABM, UA, DM, DISC, FRMR, UI (with P/F flag) |
| I-frames | NS, NR, P/F, PID name, info payload as ASCII |
| S-frames | RR, RNR, REJ, SREJ with NR and P/F |
| KISS commands | DATA, TXDELAY, P, SLOTTIME, TXTAIL, FULLDUPLEX, SETHW, RETURN |

### Common TNC BLE UUIDs

| TNC | Service | Write char | Read/Notify char |
|-----|---------|-----------|-----------------|
| Mobilinkd TNC3/TNC4 | `00000001-ba2a-46c9-ae49-01b0961f68bb` | `00000003-…` | `00000002-…` |
| Nordic UART (generic) | `6e400001-b5a3-f393-e0a9-e50e24dcca9e` | `6e400002-…` | `6e400003-…` |

Use `--inspect` to confirm UUIDs for your specific device.
