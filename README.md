# CHiQ L32G5NW TV Remote (Android & iOS)

A cross-platform **Flutter** remote control app for **Android** and **iOS** built specifically for the **CHiQ L32G5NW** 32" Android TV — implementing the full **Android TV Remote Protocol v2** over Wi-Fi in pure Dart (mDNS discovery, mutual TLS pairing with 6-character PIN verification, and binary Protobuf remote control).

---

## Screenshots

| Remote Control | Touchpad & TV Keyboard | Wi-Fi Discovery & Pairing | TV Profile & Diagnostics |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/01_remote_control.png" width="210" alt="CHiQ L32G5NW Remote Control" /> | <img src="docs/screenshots/02_touchpad_keyboard.png" width="210" alt="Touchpad and Android TV Keyboard" /> | <img src="docs/screenshots/03_device_discovery.png" width="210" alt="Wi-Fi mDNS Device Discovery" /> | <img src="docs/screenshots/04_tv_profile.png" width="210" alt="CHiQ L32G5NW Hardware Profile" /> |

---

## Target TV Specifications

This app was modeled directly after the **CHiQ L32G5NW** television and its physical remote layout:

| Specification | Details |
| :--- | :--- |
| **Brand / Manufacturer** | CHiQ (`Changhong Europe Electric s.r.o.`) |
| **Model** | `L32G5NW` (32" HD LED Smart TV, 55W, Dolby Audio) |
| **Operating System** | Android TV (Google Play, Netflix, YouTube, Prime Video) |
| **Network Control Protocol** | Android TV Remote Protocol v2 (mTLS + Protobuf over Wi-Fi) |
| **Discovery Service** | mDNS / Bonjour `_androidtvremote2._tcp.local` |
| **Network Ports** | TCP `6467` (PIN Pairing) · TCP `6466` (Remote Session) |

> **Compatibility Note:** While the button layout matches the **CHiQ L32G5NW** physical remote, the underlying Android TV Remote Protocol v2 works with other CHiQ Android TVs and most Android TV / Google TV devices on the same local Wi-Fi network.

---

## Key Features

- **Authentic CHiQ L32G5NW Physical Remote Layout**
  - Power, Mute, live volume & connection LED indicator, and a collapsible `0–9` Number Pad (`INFO`, `TV Guide`).
  - `Settings`, `EXIT`, circular D-Pad with a brushed metallic `OK` center button, `Back`, and `Home`.
  - One-tap streaming app launchers (**Netflix**, **YouTube**, **Prime Video**, **Google Play**) via `RemoteAppLinkLaunchRequest`.
  - Sculpted hold-to-repeat **Volume (`+`/`−`)** and **Channel (`P ^`/`v`)** rockers, plus **All Apps** and **Source / Input** keys.
  - Full media & utility cluster (`Teletext`, `USB`, `I/II` Audio Track, `SUBT`, Play/Pause/Stop/Record, Rewind/Previous/Next/Fast Forward) and **Red / Green / Yellow / Blue** color keys.
- **Swipe Touchpad & Android TV Keyboard (IME)**
  - Navigate menus smoothly with swipe gestures (tap for `OK`, double-tap for `Back`).
  - Send text directly into focused TV search bars or login inputs using `RemoteImeBatchEdit` instead of hunting with arrow keys.
- **Automatic Wi-Fi Discovery & Persistent One-Time Pairing**
  - Automatically scans the local network via mDNS (`_androidtvremote2._tcp.local`) and supports manual IP entry as a fallback.
  - Generates a self-signed **RSA-2048 X.509 v3** client certificate & PKCS#8 private key in a background Dart isolate and persists them locally so you only enter the TV's 6-character PIN once.
- **Live Telemetry & Haptic Feedback**
  - Displays real-time power status, volume level, mute state, and foreground app reported by the TV (e.g., Netflix, YouTube, Disney+, Prime Video, Android TV Home).
  - Configurable tactile haptic feedback on key presses.
- **Built-in Demo TV Simulator**
  - Test every button, live volume/app telemetry, and the 6-character hex PIN pairing flow directly in the app even when away from your TV.

---

## How the Protocol Works Under the Hood

Android TV Remote Protocol v2 uses **mutual TLS (mTLS)** and **varint-length-delimited Protocol Buffers** across two TCP ports:

```text
Phone (Flutter App)                                CHiQ L32G5NW (Android TV)
       │                                                       │
       ├── 1. mDNS Query (_androidtvremote2._tcp.local) ──────►│
       │◄─    Responds with TV Name, IP & Port 6466 ───────────┤
       │                                                       │
       ├── 2. mTLS Pairing Handshake (TCP Port 6467) ─────────►│
       │      PairingRequest → PairingOption → Configuration   │
       │◄─    TV displays 6-char Hex PIN on screen ────────────┤
       │      SHA256(clientMod + clientExp + serverMod         │
       │             + serverExp + pinNonceBytes)              │
       ├──    PairingSecret (32-byte digest) ─────────────────►│
       │◄─    PairingSecretAck (STATUS_OK = 200) ──────────────┤
       │                                                       │
       ├── 3. Persistent mTLS Remote Session (TCP Port 6466) ─►│
       │      RemoteConfigure ↔ RemoteSetActive                │
       │◄─    RemoteStart / Volume / Active App / Ping ────────┤
       ├──    RemoteKeyInject / AppLinkLaunch / ImeBatchEdit ─►│
```

1. **Zero external native SSL bridges:** Built entirely with Dart's `dart:io` `SecureSocket` (`SecurityContext` + `peerCertificate.der`), `pointycastle` (RSA-2048 + SHA256withRSA ASN.1 DER X.509 encoding), and `crypto` (SHA-256).
2. **Zero external `protoc` codegen required:** Lightweight, strictly typed Protobuf wire encoder/decoder (`lib/data/protocol/proto_wire.dart`) with fragmented TCP stream reassembly (`VarintFrameDecoder`).

---

## Architecture

Structured using a clean layered **MVVM + Repository** architecture:

```text
lib/
├── main.dart                                  # App entry point & DI wiring
├── domain/
│   └── models/
│       ├── tv_device.dart                     # TvDevice & ChiqTvProfile metadata
│       ├── tv_remote_key.dart                 # Android KeyEvent keycodes & streaming deep-links
│       └── tv_connection_state.dart           # Immutable connection & live TV telemetry state
├── data/
│   ├── protocol/
│   │   ├── proto_wire.dart                    # Protobuf binary wire codec & varint framer
│   │   ├── pairing_messages.dart              # Port 6467 PairingMessage builder & parser
│   │   ├── remote_messages.dart               # Port 6466 RemoteMessage builder & parser
│   │   └── cert_manager.dart                  # RSA-2048 X.509 cert generator & SHA-256 PIN verifier
│   ├── services/
│   │   ├── tv_client_interface.dart           # Abstract TvRemoteClient contract
│   │   ├── android_tv_client.dart             # Real mTLS Android TV Remote v2 client
│   │   ├── demo_tv_client.dart                # Built-in simulated CHiQ L32G5NW TV
│   │   ├── mdns_discovery_service.dart        # Local Wi-Fi mDNS scanner
│   │   └── tv_storage_service.dart            # SharedPreferences persistence for certs & saved TVs
│   └── repositories/
│       └── tv_remote_repository.dart          # Single source of truth for TV sessions
└── ui/
    ├── core/theme/chiq_theme.dart             # Matte-obsidian CHiQ remote color palette & ThemeData
    └── features/
        ├── discovery/views/
        │   ├── device_sheet.dart              # mDNS scan, saved TVs, manual IP & Demo mode sheet
        │   └── pairing_dialog.dart            # 6-character hex PIN pairing modal
        └── remote/
            ├── view_models/remote_view_model.dart
            ├── views/
            │   ├── remote_home_view.dart      # Connection bar, pairing coordinator & tab navigation
            │   ├── chiq_remote_body.dart      # Faithful CHiQ L32G5NW remote layout
            │   ├── touchpad_keyboard_view.dart# Gesture trackpad + IME TV keyboard
            │   └── tv_profile_view.dart       # Hardware specs, diagnostics & pairing guide
            └── widgets/
                ├── remote_button.dart         # Tactile key with hold-to-repeat support
                ├── dpad_widget.dart           # Circular D-Pad ring with metallic silver OK button
                └── rocker_widget.dart         # Sculpted Volume (+/-) & Channel (P) rockers
```

---

## Getting Started

### Prerequisites
- **Flutter SDK** `3.24+` (built and verified with Flutter `3.44.2` / Dart `3.12.2`)
- **Android:** Android SDK / Android Studio (or `adb`)
- **iOS:** Xcode + CocoaPods on macOS
- Phone and **CHiQ L32G5NW** connected to the **same Wi-Fi network**

### Install Dependencies
```bash
flutter pub get
```

### Run on Android
```bash
# Run directly on a connected Android phone
flutter run

# Or build a standalone release APK
flutter build apk --release
```

### Run on iPhone (iOS)
```bash
# Run directly on a connected iPhone (ensure signing team is selected in ios/Runner.xcworkspace)
flutter run
```
On first launch, tap **Allow** when iOS requests **Local Network** access (`NSLocalNetworkUsageDescription` and `NSBonjourServices` for `_androidtvremote2._tcp` are preconfigured in `ios/Runner/Info.plist`).

---

## Pairing with Your CHiQ L32G5NW

1. Ensure both your phone and TV are connected to the same Wi-Fi network.
2. Open the app and tap the **CHiQ L32G5NW** status pill at the top.
3. Tap **Scan Wi-Fi** (or enter your TV's IP manually from TV **Settings → Network & Internet**).
4. Tap **Pair** and enter the **6-character hexadecimal code** displayed on your TV screen.
5. Your phone's mTLS certificate is stored locally, so future launches reconnect automatically without re-pairing.

---

## Running Tests & Static Analysis

The test suite includes unit tests for Protobuf wire framing, RSA X.509 certificate generation, SHA-256 pairing PIN verification, repository persistence, widget/UI flows, and a **live mTLS loopback integration test** simulating both Port `6467` (pairing) and Port `6466` (remote control):

```bash
flutter analyze
flutter test
```
