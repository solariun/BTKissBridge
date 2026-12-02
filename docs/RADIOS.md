<!-- Moved from AX25Toolkit's README (2026-12-02), with the tool. -->
# Compatible radios — set-up and verification

Before connecting `bt_kiss_bridge`, the radio must be configured correctly.
The most common reason for a working BLE connection that produces no RF
transmission is incorrect radio settings.

> **Required radio settings for BLE KISS TNC operation:**
> 1. **KISS TNC mode** — ON
> 2. **Digital Mode** — OFF
> 3. **Upload Message** — ON
> 4. **Bandwidth** — Wide (25 kHz)
> 5. **Scan** — OFF
> 6. **Talkaround** — OFF
> 7. **Pre/De-emphasis** — OFF

## Why each setting matters

| Setting | What it does | Effect if wrong |
|---------|-------------|-----------------|
| **KISS TNC** | Tells the radio to interpret data received via BLE as KISS-framed AX.25 and route it to the RF modem | Radio ignores BLE data entirely |
| **Digital Mode** | Uses the audio DSP for digital voice codecs (DMR, C4FM, etc.) | Conflicts with KISS TNC — the same DSP hardware cannot do both; TNC frames are silently discarded |
| **Upload Message** | Enables uploading/forwarding of received packet data | Radio may not forward decoded packets |
| **Bandwidth** | Sets channel bandwidth; Wide (25 kHz) is required for 1200-baud AFSK packet | Narrow (12.5 kHz) clips the AFSK tones (1200/2200 Hz), causing decode errors |
| **Scan** | Scans through channels looking for activity | Radio may be on wrong frequency when a KISS frame arrives for TX |
| **Talkaround** | Bypasses repeater offset, transmits on RX frequency | May cause TX on wrong frequency if a repeater offset is configured |
| **Pre/De-emphasis** | Audio filters designed for FM voice | Distorts AFSK data tones, causing decode errors on RX and TX |

## Vero VR-N76 and VR-N7600

The VR-N76 and VR-N7600 are BLE-capable dual-band handhelds with an integrated
KISS TNC accessible over a BLE UART service.

**Per-channel configuration** (settings are stored per memory channel):

1. Open the channel you want to use for packet radio.
2. Set **KISS TNC** → **ON** (sometimes labelled "TNC Mode" or "Packet Mode").
3. Set **Digital Mode** → **OFF** (mutually exclusive with KISS TNC).
4. Set **Upload Message** → **ON**.
5. Set **Bandwidth** → **Wide** (25 kHz).
6. Set **Scan** → **OFF**.
7. Set **Talkaround** → **OFF**.
8. Set **Pre/De-emphasis** → **OFF**.
9. Save the channel configuration.

**BLE service UUIDs (both models):**

```
Service  : 00000001-ba2a-46c9-ae49-01b0961f68bb
Notify   : 00000002-ba2a-46c9-ae49-01b0961f68bb  (read + notify)
Write    : 00000003-ba2a-46c9-ae49-01b0961f68bb  (write + write-without-response)
```

**Bridge command (macOS — search by name):**
```bash
bt_kiss_bridge --ble --device "VR-N76" --monitor
# or for VR-N7600:
bt_kiss_bridge --ble --device "VR-N7600" --monitor
```

**Bridge command (Linux — use MAC address from --scan):**
```bash
bt_kiss_bridge --ble --device 38:D2:XX:XX:XX:XX --monitor
```

**Linux BLE pairing (required for TX):**

BLE TX requires an encrypted LE bond. Without it, the radio receives
write commands but silently discards the data — no PTT, no RF.
`bt_kiss_bridge` will warn if the bond is missing (`paired=no bonded=no`).

```bash
bluetoothctl remove 38:D2:XX:XX:XX:XX    # clear stale pairing
bluetoothctl scan le                       # LE-specific scan
# wait for device to appear
bluetoothctl pair 38:D2:XX:XX:XX:XX       # creates LE bond (LTK)
bluetoothctl scan off
bluetoothctl trust 38:D2:XX:XX:XX:XX
```

> **Important:** use `scan le` (not `scan on`) to ensure the pairing
> creates an LE Long Term Key (LTK). Classic BT pairing (`scan on`)
> creates a BR/EDR link key which does NOT encrypt the BLE connection.

## Retevis / Radioddity GA-5WB

The GA-5WB is a BLE-equipped handheld with an embedded KISS TNC. It shares
the same BLE UART service UUIDs as the VR-N76/VR-N7600.

**Per-channel configuration** (same settings as VR-N76/VR-N7600):

1. Set **KISS TNC** → **ON**.
2. Set **Digital Mode** → **OFF**.
3. Set **Upload Message** → **ON**.
4. Set **Bandwidth** → **Wide** (25 kHz).
5. Set **Scan** → **OFF**.
6. Set **Talkaround** → **OFF**.
7. Set **Pre/De-emphasis** → **OFF**.

**BLE service UUIDs:** same as VR-N76 above.

**Bridge command:**
```bash
bt_kiss_bridge --ble --device "GA-5WB" --monitor
```

## Kenwood TH-D75A / TH-D74A (Classic Bluetooth)

The TH-D75 and TH-D74 are dual-band handhelds with a built-in KISS TNC
accessible over **Classic Bluetooth (RFCOMM/SPP)** — not BLE. Both models
share the same menu structure and Bluetooth setup procedure.

**Step 1 — Enable Bluetooth and pair:**

1. Turn Bluetooth ON on the radio.
2. **Menu 934** → **Bluetooth** → **Pairing Mode** — activate pairing.
   The radio becomes discoverable for ~60 seconds.
3. On your computer, pair with the radio (System Settings → Bluetooth on macOS,
   `bluetoothctl` on Linux). Accept the pairing code on both sides.
4. After pairing, the Bluetooth icon on the radio turns blue.

> **Important:** the radio must be in **Pairing Mode** for `--scan` and
> `--inspect` to find it. Once paired, normal connections work without
> re-entering pairing mode.

**Step 2 — Set KISS interface to Bluetooth:**

| Menu | Setting | Value | Notes |
|------|---------|-------|-------|
| **983** | Interface → KISS | **Bluetooth** | Routes KISS TNC data over BT instead of USB. Without this, TX works but **RX is silent** — the TNC sends decoded frames to USB only. |

This is the most critical setting. If KISS is set to USB (the default),
the bridge can send data to the radio (TX) but never receives anything
back (RX) because the TNC output goes to the USB port.

**Step 3 — Activate KISS mode on the channel:**

Press **[F]** then **[LIST]** (APRS key, keypad 5) to cycle through modes:

| Display | Mode | Description |
|---------|------|-------------|
| *(blank)* | Off | TNC inactive |
| APRS12 | APRS 1200 baud | Standalone APRS — radio handles everything internally |
| APRS96 | APRS 9600 baud | Same, 9600 baud |
| **KISS12** | **KISS 1200 baud** | **Use this for standard packet/APRS (1200 baud AFSK)** |
| KISS96 | KISS 9600 baud | 9600 baud G3RUH FSK |

Select **KISS12** for 1200 baud (standard APRS on 144.390 MHz / 144.800 MHz)
or **KISS96** for 9600 baud.

> **Note:** GPS NMEA output is disabled while KISS mode is active.
> You cannot get GPS data and KISS data over the same BT connection.

**Step 4 — Tune to the desired frequency:**

Set the VFO or memory channel to the frequency you want to use
(e.g., 144.390 MHz for APRS in North America, 144.800 MHz in Europe,
or your local packet frequency).

**RFCOMM SPP service:**

The radio advertises two RFCOMM services via SDP:
- **Channel 1** — Headset Audio Gateway (do not use for data)
- **Channel 2** — Serial Port (SPP UUID `0x1101`) — **this is the data channel**

The bridge auto-detects channel 2 via SDP when you omit `--channel`.

**Scan, inspect, and connect:**

```bash
# Scan — radio MUST be in Pairing Mode for discovery
bt_kiss_bridge --bt --scan

# Inspect SDP services (radio must be in Pairing Mode the first time)
bt_kiss_bridge --bt --inspect 10:CA:BF:XX:XX:XX

# Connect — auto-detects RFCOMM channel via SDP
bt_kiss_bridge --bt --device 10:CA:BF:XX:XX:XX --monitor

# Or specify channel explicitly (skips SDP)
bt_kiss_bridge --bt --device 10:CA:BF:XX:XX:XX --channel 2 --monitor
```

**Example session (TH-D75 with ax25send):**

```bash
# Terminal 1: start bridge
bt_kiss_bridge --bt --device 10:CA:BF:XX:XX:XX --monitor

# Terminal 2: send APRS position
ax25send -c PU1ABC /tmp/kiss --pos -23.55,-46.63 "TH-D75 Mobile"

# Terminal 2: send UI frame
ax25send -c PU1ABC /tmp/kiss --ui CQ "Hello from TH-D75"
```

Expected monitor output:

```
Connected.  RFCOMM channel=2
...
[22:56:41.130]  -> BT  PU1ABC -> APRS  [UI]   !2327.00S/04637.80W>TH-D75 Mobile
[22:56:41.500]  <- BT  G2UGK -> PU1ABC  [SABM(P/F)]   ← received from air
```

## Verification procedure (BLE radios)

After configuring a BLE radio, verify end-to-end operation:

```bash
# 1. Scan to confirm the radio is advertising
bt_kiss_bridge --scan --ble --timeout 15

# 2. Inspect GATT services (confirm the three UUIDs above are present)
bt_kiss_bridge --inspect "GA-5WB"      # macOS (by name)
bt_kiss_bridge --inspect 38:D2:XX:XX:XX:XX --ble   # Linux (by MAC)

# 3. Start the bridge with monitor enabled
bt_kiss_bridge --ble --device "GA-5WB" --monitor

# 4. In a second terminal, connect with ax25tnc
ax25tnc -c YOURCALL /tmp/kiss
```

Expected monitor output when a frame is transmitted:

```
[20:18:26.069]  Connected. MTU=155 chunk=auto wwr=yes response=no
...
[20:18:26.661]  -> BLE  G2UGK-10 -> G2UGK  [SABM]
```

## Verification procedure (Classic BT radios)

```bash
# 1. Put radio in Pairing Mode (Menu 934), then scan
bt_kiss_bridge --bt --scan

# 2. Inspect SDP services
bt_kiss_bridge --bt --inspect XX:XX:XX:XX:XX:XX

# 3. Start bridge with monitor
bt_kiss_bridge --bt --device XX:XX:XX:XX:XX:XX --monitor

# 4. Confirm KISS12 is displayed on the radio, Menu 983 = Bluetooth

# 5. In a second terminal, send a test frame
ax25send -c YOURCALL /tmp/kiss --ui CQ "Test"
```

Expected: `-> BT` in the monitor confirms TX, `<- BT` confirms RX from air.

If `-> BLE` frames appear but the radio does not key PTT, recheck
**Lock Channel Data** and ensure **Digital Mode** is OFF.

## --tnc-init flag

Some radios (especially after a power cycle) need to be explicitly put
into KISS mode via text commands before they will accept KISS frames.
Use `--tnc-init` to send the standard TNC initialization sequence:

```bash
bt_kiss_bridge --ble --device "GA-5WB" --tnc-init --monitor
```

This sends: `KISS ON\r` → `RESTART\r` → `INTERFACE KISS\r` → `RESET\r`,
waits 2 seconds, then sends KISS parameter frames (TXDELAY, PERSISTENCE,
SLOTTIME) one at a time. The sequence is compatible with KPC-3, TNC2,
and clone firmwares.
