# Wi-Fi Watchdog

**English** | [Русский](README_RU.md)

Automatic Wi-Fi recovery for Home Assistant OS.

## Features

- Gateway connectivity monitoring.
- Three-level Wi-Fi recovery.
- NetworkManager diagnostics via D-Bus.
- Configurable recovery thresholds and cooldowns.
- Diagnostic mode and heartbeat logging.
- Protected mode compatibility.

## Recovery levels

1. Activate the Wi-Fi connection profile.
2. Restart the Wi-Fi radio.
3. Restart NetworkManager.

No host reboot is performed.
