# Vu+ Solo Ethernet Remote Control for iOS

[![Swift](https://img.shields.io/badge/Swift-5.0-F05138?logo=swift&logoColor=white)](https://www.swift.org)
[![iOS](https://img.shields.io/badge/iOS-18.5%2B-000000?logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0071E3?logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Enigma2](https://img.shields.io/badge/API-Enigma2%20%2F%20OpenWebIf-2E8B57)](https://github.com/E2OpenPlugins/e2openplugin-OpenWebif)
[![License](https://img.shields.io/badge/license-All%20Rights%20Reserved-lightgrey)](#license)
[![Build](https://img.shields.io/badge/build-Xcode%2016-147EFB?logo=xcode&logoColor=white)](https://developer.apple.com/xcode/)

**Author:** [Artin Zomorodian](https://github.com/azomorodian) (آرتین زمردیان) · [`azomorodian`](https://github.com/azomorodian)

> A native iOS remote that puts Vu+ Solo and Enigma2 DVB receivers under your thumb — local Ethernet or Wi-Fi, zero cloud, one HTTP request per keypress.

VuRemote is a SwiftUI application that talks directly to the Enigma2 WebInterface on your set-top box. Every button on the virtual remote maps to a Linux input keycode and is issued as an HTTP GET to `/web/remotecontrol`. The phone and the receiver stay on your LAN; nothing is routed through a third-party service.

---

## Features

- **Full virtual remote layout** across three tabs:
  - **Numbers** — keypad `0–9`, volume up/down, mute, and power
  - **Control** — colour keys (red / green / yellow / blue), circular D-pad with OK, Menu, and Exit
  - **Media** — play, pause, rewind, fast-forward, stop, and record
- **Manual IP configuration** via an in-app settings sheet. The address is persisted with `@AppStorage("receiver_ip")` so it survives launches.
- **Haptic confirmation** on every keypress (`UIImpactFeedbackGenerator`, medium impact).
- **Native SwiftUI interface** — `NavigationView` + `TabView`, SF Symbols, and a reusable `MyButton` component. Runs on iPhone and iPad (bundle family `1,2`).
- **LAN-only control** over HTTP using `URLSession` and Swift concurrency (`Task` / `async`).

The `RemoteCommand` enum also defines **channel up** (`492`) and **channel down** (`403`) for Enigma2 compatibility; those cases are ready to bind to UI when needed.

### Planned

- mDNS / SSDP auto-discovery of Enigma2 boxes on the LAN
- Live status from `/web/powerstate` and `/web/getcurrent` (power state, current service)
- Optional HTTP Basic Auth for password-protected OpenWebIf instances

---

## System Architecture & Network Protocol

The app never speaks IR or Bluetooth. It is a thin HTTP client for the Enigma2 WebInterface (or OpenWebIf, which exposes the same `/web/*` contract).

```
┌─────────────────────────┐         HTTP GET (LAN)          ┌──────────────────────────────────┐
│  iOS Device             │  ─────────────────────────────► │  Vu+ Solo / Enigma2 receiver     │
│  VuRemote (SwiftUI)     │   Ethernet or Wi-Fi             │  OpenWebIf / Enigma2 WebIf       │
│                         │                                 │                                  │
│  ContentView            │   /web/remotecontrol?command=N  │  Twisted web  :80                │
│    └─ VuManager.send()  │                                 │    └─ remoteControl(keycode)     │
│         URLSession      │  ◄───────────────────────────── │  XML / JSON result               │
└─────────────────────────┘                                 └──────────────────────────────────┘
```

### Request flow

1. The user taps a control in `TabNumbers`, `TabControl`, or `TabMedia`.
2. The view calls `VuManager.send(_ command: RemoteCommand)`.
3. `VuManager` builds  
   `http://{ipAddress}/web/remotecontrol?command={command.rawValue}`  
   using the IP stored in `@AppStorage("receiver_ip")`.
4. A medium haptic fires immediately so the UI feels instant.
5. `URLSession.shared.data(from:)` runs inside a `Task` so the main thread is never blocked.
6. Enigma2 injects the corresponding Linux input event (the same codes a physical RCU would send).

Default WebIf port is **80**. There is no TLS on a typical Vu+ OpenWebIf install, so the target `Info.plist` sets `NSAppTransportSecurity` → `NSAllowsArbitraryLoads` to permit cleartext HTTP on the local network.

### Endpoint used in this project

| Purpose              | Method | Path                                              | Implemented |
| -------------------- | ------ | ------------------------------------------------- | ----------- |
| Simulate RCU key     | `GET`  | `/web/remotecontrol?command={keycode}`            | Yes — `VuManager.send(_:)` |
| Query / set power    | `GET`  | `/web/powerstate` / `?newstate=`                  | Not yet (power is sent as keycode `116`) |
| Current service      | `GET`  | `/web/getcurrent`                                 | Not yet |

---

## Code Structure & Key Implementation Highlights

```
VuRemote/
├── VuRemoteApp.swift          @main App entry — WindowGroup → ContentView
├── ContentView.swift          RemoteCommand, VuManager, UI tabs, settings sheet
├── Info.plist                 ATS exception for local HTTP
└── Assets.xcassets            Accent colour / app icon
VuRemoteTests/                 Swift Testing host
VuRemoteUITests/               XCTest UI launch tests
VuRemote.xcodeproj             Xcode 16 project (objectVersion 77)
```

All networking and UI currently live in `ContentView.swift`. The important types are:

| Type            | Kind                 | Role |
| --------------- | -------------------- | ---- |
| `RemoteCommand` | `enum` (`Int`)       | Linux / Enigma2 keycodes (power, digits, D-pad, volume, colour, transport) |
| `VuManager`     | `ObservableObject`   | Holds the receiver IP and issues HTTP commands |
| `MyButton`      | `View`               | Rounded remote key (title or SF Symbol) |
| `TabNumbers`    | `View`               | Keypad, volume, mute, power |
| `TabControl`    | `View`               | Colour keys, D-pad, Menu / Exit |
| `TabMedia`      | `View`               | Play / pause / seek / record |
| `ContentView`   | `View`               | `TabView` host + IP settings sheet |
| `VuRemoteApp`   | `App`                | Scene entry point |

### Command map (`RemoteCommand`)

| Case | Code | Case | Code |
| ---- | ---- | ---- | ---- |
| `power` | 116 | `ok` | 352 |
| `one` … `nine`, `zero` | 2–11 | `up` / `down` / `left` / `right` | 103 / 108 / 105 / 106 |
| `exit` | 174 | `menu` | 139 |
| `volUp` / `volDown` / `mute` | 115 / 114 / 113 | `chUp` / `chDown` | 492 / 403 |
| `red` / `green` / `yellow` / `blue` | 398 / 399 / 400 / 401 | `play` / `pause` / `stop` / `rec` | 207 / 119 / 128 / 167 |
| `rew` / `ff` | 168 / 208 | | |

### Sending a command asynchronously

`VuManager` constructs the OpenWebIf URL from the stored IP and the enum’s `rawValue`, then fires an unstructured `Task` so the button handler can return immediately:

```swift
class VuManager: ObservableObject {
    @AppStorage("receiver_ip") var ipAddress: String = "192.168.88.199"

    func send(_ command: RemoteCommand) {
        guard let url = URL(string: "http://\(ipAddress)/web/remotecontrol?command=\(command.rawValue)") else { return }

        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()

        Task {
            do {
                let _ = try await URLSession.shared.data(from: url)
                print("Code Send : \(command)")
            } catch {
                print("Error : \(error.localizedDescription)")
            }
        }
    }
}
```

Example: tapping **Power** becomes:

```http
GET http://192.168.88.199/web/remotecontrol?command=116
```

Digit keys on `TabNumbers` derive the same enum via `RemoteCommand(rawValue: num + 1)` (Enigma2 maps `1` → keycode `2`, `2` → `3`, …, `0` → `11`).

### UI composition

`ContentView` owns a single `@StateObject` manager and presents three tabs plus a trailing gear that opens a `Form` sheet for the receiver IP:

```swift
TabView {
    TabNumbers(api: manager).tabItem { Label("Numbers", systemImage: "squareshape.split.3x3") }
    TabControl(api: manager).tabItem { Label("Control", systemImage: "dpad.fill") }
    TabMedia(api: manager).tabItem { Label("Media", systemImage: "play.rectangle") }
}
.navigationTitle("Vu+ Remote")
```

---

## Getting Started & Setup Guide

### Prerequisites

- **iOS 18.5+** (project `IPHONEOS_DEPLOYMENT_TARGET`)
- **Xcode 16+** (Swift 5.0 toolchain)
- A physical iPhone or iPad on the **same Ethernet/Wi-Fi subnet** as the receiver (the Simulator can send HTTP, but it will only reach the box if your Mac is on that LAN)
- A **Vu+ Solo** (or any Enigma2 box) with **OpenWebIf** or the stock Enigma2 WebInterface enabled on port 80

Enable the web interface on the receiver: **Menu → Setup → Network → Web Interface** (or install OpenWebIf from a plugin feed). Confirm you can open `http://<receiver-ip>/` in Safari on the iPhone before running the app.

### Installation

1. Clone the repository:

   ```bash
   git clone https://github.com/azomorodian/VuRemote.git
   cd VuRemote
   ```

2. Open the Xcode project (this repo uses a `.xcodeproj`; there is no CocoaPods/SPM workspace):

   ```bash
   open VuRemote.xcodeproj
   ```

3. Select the **VuRemote** scheme and an iOS Simulator or a connected device.

4. Build and run (`⌘R`). On a physical device, sign with your Apple Development team.

5. Tap the **gear** in the navigation bar, enter the receiver’s LAN IP (for example `192.168.1.50`), and close the sheet. The value is stored locally under the `receiver_ip` key.

6. Use **Numbers**, **Control**, and **Media** as you would a physical RCU.

### Project identity

| Setting | Value |
| ------- | ----- |
| Product name | VuRemote |
| Bundle identifier | `com.ajirak-bms.VuRemote` |
| Marketing version | 1.0 |
| Swift version | 5.0 |
| Device family | iPhone and iPad |

---

## Security & Best Practices

VuRemote is designed for a **trusted home LAN**. Keep the following in mind:

- **Do not expose OpenWebIf to the public internet.** The WebInterface was built for local administration. If you need remote access, use a VPN into your LAN rather than port-forwarding port 80.
- **This client currently sends unauthenticated HTTP.** If you enable HTTP Basic Auth on OpenWebIf, do **not** hardcode the username or password in source. Store them in a local-only configuration (for example a gitignored `.env`, an Xcode xcconfig that is not committed, or the iOS Keychain) and add an `Authorization` header in `VuManager` — never commit secrets to GitHub.
- The receiver IP is stored in **UserDefaults** via `@AppStorage`. That is appropriate for an address, not for credentials or tokens.
- Cleartext HTTP is allowed through `NSAllowsArbitraryLoads` because typical Vu+ firmware does not serve TLS. Restrict that ATS exception to your LAN if you later add a more specific `NSExceptionDomains` entry.
- Treat any future API tokens the same way you would Wi-Fi credentials: local device storage only, never in the repository.

---

## License

All rights reserved © Artin Zomorodian unless a `LICENSE` file is added to this repository.

---

## References & Acknowledgments

- [OpenWebIf plugin source](https://github.com/E2OpenPlugins/e2openplugin-OpenWebif) — canonical Enigma2 `/web/remotecontrol` and `/web/powerstate` handlers
- [OpenWebIf API documentation](https://github.com/E2OpenPlugins/e2openplugin-OpenWebif/wiki/OpenWebif-API) — endpoint list, including `command`, optional `rcu`, and `type`
- [dream.reichholf.net Enigma2 Web API](https://dream.reichholf.net/e2web/#remotecontrol) — original WebIf remote-control contract
- [Linux input event codes](https://github.com/torvalds/linux/blob/master/include/uapi/linux/input-event-codes.h) — the numeric values mirrored by `RemoteCommand`
- Vu+ / Enigma2 community firmware (OpenPLi, OpenATV, VTI, and related images) for keeping the WebInterface stable across receivers

---

<p align="center">
  <sub>Built with Swift · Speaks Enigma2 · Stays on your Ethernet</sub><br/>
  <sub>Artin Zomorodian · <a href="https://github.com/azomorodian">github.com/azomorodian</a></sub>
</p>
