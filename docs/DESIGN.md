# bt_kiss_bridge — design

<!-- Moved from AX25Toolkit's DESIGN.md §10-11 (2026-12-02), with the tool. -->

## 1. Architecture

### Object Relationship Diagram

```
  ┌──────────────────────────────────────────────────────────────────────────────┐
  │  bt_kiss_bridge.cpp + bt_ble_native.h + bt_rfcomm_macos.h                   │
  └──────────────────────────────────────────────────────────────────────────────┘

  ┌──────────────────────────────────────────────────────────────────────────────┐
  │  RadioTransport  «interface»                                                 │
  │  ──────────────────────────────────────────────────────────────────────────  │
  │  + connect() → bool                                                          │
  │  + disconnect()                                                              │
  │  + is_connected() → bool                                                     │
  │  + write(data, len)                                                          │
  │  + read_fd() → int           (≥0 = fd for select(), all transports)         │
  │  + set_on_disconnect(cb)                                                     │
  │  + label() → "BLE" | "BT"                                                   │
  └──────────────────────────────────────────────────────────────────────────────┘
          ▲ implements                          ▲ implements
          │                                     │
  ┌───────────────────────────────┐   ┌────────────────────────────────────────┐
  │  BleTransport                 │   │  BtTransport                            │
  │  ─────────────────────────── │   │  ────────────────────────────────────── │
  │  ble_handle_t (native API)    │   │  Linux: BlueZ RFCOMM socket (fd_)       │
  │  Async TX queue + writer thd  │   │  macOS: IOBluetooth RFCOMM + pipe() fd  │
  │  Notify → pipe fd (RX)        │   │  Direct TX (::write / writeSync)        │
  │  BLE keep-alive timer         │   │  SDP auto-detect SPP channel (0x1101)   │
  │  read_fd() = pipe read fd     │   │  read_fd() = socket fd / pipe read fd   │
  └───────────────────────────────┘   └────────────────────────────────────────┘
                                              │
                                      ┌───────┴──────────────┐
                                      │                      │
                              ┌──────────────┐    ┌─────────────────────────┐
                              │ Linux (BlueZ) │    │ macOS (IOBluetooth)     │
                              │ ──────────── │    │ ─────────────────────── │
                              │ AF_BLUETOOTH  │    │ bt_rfcomm_macos.mm      │
                              │ BTPROTO_RFCOMM│    │ C-linkage API (extern)  │
                              │ socket fd     │    │ IOBluetoothRFCOMMChannel│
                              │ SDP via BlueZ │    │ delegate → pipe() fd    │
                              └──────────────┘    │ performSDPQuery         │
                                                  │ bt_macos_pump() for RL  │
                                                  └─────────────────────────┘

  ┌──────────────────────────────────────────────────────────────────────────────┐
  │  Bridge Core  (do_bridge)                                                    │
  │  ──────────────────────────────────────────────────────────────────────────  │
  │  PTY pair (/tmp/kiss symlink) ←──── mutual exclusive ────→ TCP server       │
  │  select() loop: PTY + TCP clients + transport.read_fd()                      │
  │  transport.pump() each iteration (macOS BT: CFRunLoopRunInMode for delegate) │
  │  KISS + AX.25 monitor (--monitor)                                            │
  │  Auto-reconnect (up to 10 retries, 5s pause)                                 │
  └──────────────────────────────────────────────────────────────────────────────┘

  ┌──────────────────────────────────────────────────────────────────────────────┐
  │  Discovery                                                                   │
  │  ──────────────────────────────────────────────────────────────────────────  │
  │  do_ble_scan()  → native BLE scan (BlueZ D-Bus / CoreBluetooth)              │
  │  do_bt_scan()   → HCI inquiry (Linux) / IOBluetoothDeviceInquiry (macOS)    │
  │  do_ble_inspect()→ GATT service + characteristic enumeration                 │
  │  do_bt_inspect() → SDP service browsing + RFCOMM channel extraction          │
  │  do_scan(AUTO)   → scans both BLE + BT on Linux and macOS                   │
  └──────────────────────────────────────────────────────────────────────────────┘
```

### UML Class Diagram

```mermaid
classDiagram
    class RadioTransport {
        <<interface>>
        +connect() bool
        +disconnect()
        +is_connected() bool
        +write(data, len)
        +read_fd() int
        +flush()
        +pump()
        +set_on_receive(cb)
        +set_on_disconnect(cb)
        +label() string
    }

    class BleTransport {
        -ble_handle_t handle_
        -thread writer_thread_
        -mutex tx_mx_
        -queue tx_queue_
        -SteadyClock last_write_
        -int chunk_size_
        +connect() bool
        +write(data, len)
        +read_fd() int  «returns pipe fd»
        +maybe_keepalive()
        +label() string «BLE»
    }

    class BtTransport {
        -string address_
        -int channel_
        -int fd_ «Linux: RFCOMM socket»
        -bt_macos_handle_t handle_ «macOS: opaque»
        -function on_disconnect_
        +connect() bool
        +write(data, len)
        +read_fd() int «returns fd»
        +label() string «BT»
    }

    class BridgeConfig {
        +string address
        +Transport transport «AUTO/BLE/BT»
        +int server_port
        +string server_host
        +string link_path
        +bool monitor
        +int ble_ka_ms
    }

    class BtMacosHandle {
        -IOBluetoothDevice* device
        -IOBluetoothRFCOMMChannel* channel
        -BtRfcommDelegate* delegate
        -int pipe_read
        -int pipe_write
        -atomic~bool~ connected
    }

    class BtRfcommDelegate {
        -BtMacosHandle* handle_
        +rfcommChannelData(ch, data, len)
        +rfcommChannelClosed(ch)
        +rfcommChannelOpenComplete(ch, status)
    }

    RadioTransport <|.. BleTransport : implements
    RadioTransport <|.. BtTransport : implements
    BtTransport "1" --> "0..1" BtMacosHandle : macOS only
    BtMacosHandle "1" --> "1" BtRfcommDelegate : delegate
    BtRfcommDelegate ..> BtMacosHandle : writes to pipe
```

### Data Flow Diagram

```mermaid
flowchart LR
    subgraph Radio
        TNC["TNC / Radio<br/>(BLE or BT SPP)"]
    end

    subgraph bt_kiss_bridge
        subgraph Transport
            BLE["BleTransport<br/>Native BLE (pipe fd)"]
            BT_L["BtTransport (Linux)<br/>RFCOMM socket fd"]
            BT_M["BtTransport (macOS)<br/>IOBluetooth → pipe fd"]
        end
        SEL["select() loop"]
        MON["KISS/AX.25<br/>Monitor"]
    end

    subgraph Clients
        PTY["PTY<br/>/tmp/kiss"]
        TCP["TCP Server<br/>:8001"]
        A1["ax25tnc"]
        A2["bbs"]
        A3["ax25send"]
    end

    TNC <-->|GATT notify/write| BLE
    TNC <-->|RFCOMM| BT_L
    TNC <-->|RFCOMM| BT_M

    BLE --> SEL
    BT_L --> SEL
    BT_M --> SEL

    SEL <--> PTY
    SEL <--> TCP
    SEL -.-> MON

    PTY --- A1
    TCP --- A2
    PTY --- A3
```

---

## 2. BLE transport implementation notes

### CCCD Subscription (Notify)

BLE peripherals only enter data-forwarding mode after the central device subscribes to
notifications — this is done by writing `0x0001` to the Client Characteristic Configuration
Descriptor (CCCD, UUID `0x2902`) on the notify characteristic.

The subscription is confirmed asynchronously via a delegate callback
(`didUpdateNotificationStateForCharacteristic` on macOS CoreBluetooth,
`StartNotify` D-Bus reply on Linux BlueZ). The transport **must wait** for this
confirmation before sending any KISS data — some radios (including the GA-5WB and
Vero VR-N76/VR-N7600) only enter KISS mode after CCCD is acknowledged.

Implementation: `NotifyWaiter` (`bt_ble_macos.mm`) — a `std::mutex` + `std::condition_variable`
that the CB delegate signals when the notification state update fires. The connect
function waits up to 5 s; if it times out it proceeds with a warning (some devices
fire the callback before we start waiting).

### Chunking vs ATT MTU

ATT MTU is the maximum ATT PDU size (default 23 bytes = 20 bytes payload + 3 header).
After MTU negotiation the effective payload is `ATT_MTU − 3`.

- `auto_chunk` = max payload the OS will accept in one write call (CoreBluetooth:
  `maximumWriteValueLengthForType:` already returns payload; BlueZ: ATT MTU − 3).
- `chunk_sz = 0` (no `--mtu`): write entire KISS frame in one call — let the OS/stack
  handle fragmentation internally.
- `chunk_sz = N` (`--mtu N`): split frame into N-byte writes. Use this only if the
  radio firmware has known issues with large writes.

### Write Without Response (WWR)

BLE write types:
- **Write With Response** (0x12): reliable, ACK'd, max payload = ATT_MTU − 3.
- **Write Without Response** (0x52): fire-and-forget, no ACK, max payload = ATT_MTU − 3.

Most KISS TNC BLE implementations use Write Without Response for throughput.
The transport auto-detects the write type from the characteristic properties.

### Direct Write (no buffering)

The write path calls `ble_write()` (which dispatches `writeValue:` on the CoreBluetooth
queue on macOS, or calls `org.bluez.GattCharacteristic1.WriteValue` on Linux) directly
from the calling thread. No separate writer thread or queue is used. This eliminates
latency from the former 50 ms polling loop and ensures KISS frames hit the radio
in the order and at the timing they arrive from the PTY/TCP client.
