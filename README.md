<img src="WiFi%20Scripts%20Icon.png" alt="WiFi Scripts" width="128">

# Disable Wi-Fi
![platform][platform-Jamf-shield] ![language][language-zshell-shield]

**macOS** scripts for use in **Jamf** that turn off Wi-Fi, disable the Wi-Fi network service, and remove Wi-Fi from Control Center.

---

## Overview

| Script | Turns Off Wi-Fi Power | Disables "Wi-Fi" Network Service | Control Center Shows "Not Configured" | Removes Wi-Fi from Control Center | Requires Logged-In User |
|--------|-----------------------|----------------------------------|---------------------------------------|-----------------------------------|-------------------------|
| [Disable Wi-Fi](Disable%20Wi-Fi.zsh) | ✅ | ✅ | ✅ | ❌ | ❌ |
| [Remove Wi-Fi from Control Center](Remove%20Wi-Fi%20from%20Control%20Center.zsh) | ❌ | ❌ | ❌ | ✅ | ✅ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

**Disable Wi-Fi**
- Detects the Wi-Fi hardware device (ex: `en0`)
- Turns off Wi-Fi power on that device
- Disables the network service named **Wi-Fi** so Control Center shows "Not Configured"

**Remove Wi-Fi from Control Center**
- Finds the logged-in user's Control Center layout plist
- Removes the Wi-Fi module from the Control Center grid
- Restarts Control Center to apply the change

---

## Where It Looks

**Control Center layout (Remove Wi-Fi from Control Center):**
```
~/Library/Preferences/ByHost/com.apple.controlcenter.bentoboxes.<UUID>.plist
```

**System-level binaries:**
- `/usr/sbin/networksetup`
- `/usr/bin/plutil`
- `/usr/bin/jq`

**Log file:**
```
~/Library/Logs/ORG/Disable Wi-Fi <date>.log
~/Library/Logs/ORG/Remove Wi-Fi from Control Center <date>.log
```
Logs go to `/Library/Logs/ORG` when no user is logged in.

---

## How It Works

### Disable Wi-Fi

1. **Find the Wi-Fi hardware port**
   - `networksetup -listallhardwareports`
   - `awk` grabs the device name on the line after "Wi-Fi"
   - Exits 0 if no Wi-Fi device is found

2. **Turn off Wi-Fi power**
   - `networksetup -setairportpower <device> off`

3. **Disable the Wi-Fi network service**
   - Checks `networksetup -listallnetworkservices` for a service named exactly **Wi-Fi**
   - Skips if it's already disabled (listed as `*Wi-Fi`) or not present
   - `networksetup -setnetworkserviceenabled "Wi-Fi" off`

### Remove Wi-Fi from Control Center

1. **Check for a logged-in user**
   - Exits 0 if no one is logged in

2. **Find the layout plist**
   - Looks in `~/Library/Preferences/ByHost` for `com.apple.controlcenter.bentoboxes.*.plist`

3. **Find the Wi-Fi module IDs**
   - `plutil` pulls the `boxes` data out of the plist and decodes it to JSON
   - Decodes `displayablesData`, then the `modules` plist inside it
   - `jq` collects the ID of every module with `moduleId` of `WiFi`
   - Exits 0 if there's no Wi-Fi module

4. **Remove Wi-Fi from the grid**
   - `jq` drops any grid element matching a Wi-Fi ID
   - `plutil -replace` writes the updated `boxes` back and ownership is returned to the user
   - Exits 0 without changes if Wi-Fi wasn't on the grid

5. **Restart Control Center**
   - `killall ControlCenter`, only when something was removed

---

## Usage

Intended to be deployed as Jamf policies:

- Must be run as root (satisfied when run via Jamf)
- Can be scoped together or separately; run both for Wi-Fi to be fully off and out of Control Center
- Remove Wi-Fi from Control Center requires a logged-in user and macOS 15 or later (`/usr/bin/jq`)

---

## Notes for Developers

- Both scripts live in the same directory of this repo
- Service name must be exactly **Wi-Fi** for the service-disable step to run
- Disabling the service is what makes Control Center show "Not Configured" instead of "Off"
- Disable Wi-Fi exits 0 even if no Wi-Fi device is found
- The Control Center layout is nested: plist → `boxes` JSON → base64 `displayablesData` plist → `modules` plist
- Remove Wi-Fi from Control Center edits the plist directly, so test after macOS updates in case Apple changes the layout format

<!-- LINKS AND IMAGES -->
[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green