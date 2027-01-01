# Wi-Fi Watchdog

**English** | [Русский](README_RU.md)

![Wi-Fi Watchdog](wifi_watchdog/logo.png)

Automatic Wi-Fi recovery for Home Assistant OS.

## Features

- Gateway connectivity monitoring.
- Three-level Wi-Fi recovery.
- NetworkManager diagnostics via D-Bus.
- Configurable recovery thresholds and cooldowns.
- Diagnostic mode.
- Supervisor Watchdog compatibility.
- Protected mode compatibility.
- No host reboot required.

## Installation

1. Open the Home Assistant application store.
2. Open the repository management menu.
3. Add the following repository:

   https://github.com/dansh1n/ha-wifi-watchdog

4. Install Wi-Fi Watchdog.
5. Configure the required network parameters.
6. Start the application.

## Requirements

- Home Assistant OS.
- aarch64 architecture.
- NetworkManager-managed Wi-Fi connection.

## Configuration

Before starting Wi-Fi Watchdog, identify your Wi-Fi interface, NetworkManager connection UUID, and gateway IP address.

### Find your connection UUID

Open the local Home Assistant OS console and enter `login` at the HA CLI prompt to access the host shell.

Run:

```bash
nmcli -f NAME,UUID,TYPE,DEVICE connection show --active
```

Find your active Wi-Fi connection and copy its UUID and device name.

### Find your gateway

Run:

```bash
nmcli -f GENERAL.DEVICE,IP4.GATEWAY device show
```

Find the gateway IP address associated with your Wi-Fi interface.

### Initial setup

1. Open the Wi-Fi Watchdog Configuration tab.
2. Enter the Wi-Fi interface name.
3. Enter the connection UUID.
4. Enter the gateway IP address.
5. Keep automatic recovery disabled.
6. Save the configuration and start the application.
7. Check the logs and verify gateway connectivity.
8. Enable automatic recovery and restart the application.
9. Enable Start on boot and Supervisor Watchdog.

**Note:** The `nmcli` command requires access to the HAOS host shell. It may not be available in the standard Terminal & SSH application.

Do not run multiple Wi-Fi Watchdog instances on the same host.

For detailed configuration instructions, see [Documentation](wifi_watchdog/DOCS.md).

## Changelog

See [Changelog](wifi_watchdog/CHANGELOG.md).

## License

MIT
