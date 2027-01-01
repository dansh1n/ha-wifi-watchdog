# Wi-Fi Watchdog Documentation

**English** | [Русский](DOCS_RU.md)

## Getting started

### Accessing the HAOS host shell

Connect a monitor and keyboard to your Home Assistant OS device, or use an available host console.

At the Home Assistant CLI prompt, enter:

```bash
login
```

The following commands must be executed in the HAOS host shell, not inside the standard Terminal & SSH application.

### Finding the Wi-Fi interface and connection UUID

```bash
nmcli -f NAME,UUID,TYPE,DEVICE connection show --active
```

Locate the active Wi-Fi connection.

- NAME: NetworkManager connection profile name.
- UUID: Unique connection profile identifier.
- TYPE: Connection type.
- DEVICE: Network interface name.

Copy the UUID and DEVICE values into the application configuration.

### Finding the gateway

```bash
nmcli -f GENERAL.DEVICE,IP4.GATEWAY device show
```

Locate the gateway associated with the selected Wi-Fi interface.

### First startup

1. Configure the interface, connection UUID, and gateway.
2. Keep automatic recovery disabled.
3. Save the configuration and start the application.
4. Wait for the startup grace period to complete.
5. Open the application logs.
6. Verify that the gateway is reachable and NetworkManager reports state 100 (activated).
7. Enable automatic recovery and restart the application.
8. Enable Start on boot and Supervisor Watchdog.

### Safety recommendations

- Keep protected mode enabled.
- Verify connectivity in diagnostic mode before enabling automatic recovery.
- Do not run multiple Wi-Fi Watchdog instances on the same host.
- Restarting NetworkManager may temporarily interrupt other network connections.
- Gateway monitoring does not verify Internet connectivity.
- Automatic network parameter discovery is not available in version 0.2.0.

## Configuration

- interface: Wi-Fi network interface.
- connection_uuid: NetworkManager connection UUID.
- gateway: Gateway IP address.
- check_interval: Connectivity check interval in seconds.
- failure_threshold: Consecutive failures before recovery.
- recovery_cooldown: Delay between recovery cycles.
- recovery_enabled: Enable automatic recovery.
- heartbeat_interval: Heartbeat logging interval.
- startup_timeout: NetworkManager readiness timeout.
- nm_restart_cooldown: Minimum interval between NetworkManager restarts.
- startup_grace_period: Delay before monitoring starts.

## Default settings

- interface: wlan0
- connection_uuid: empty (required)
- gateway: empty (required)
- check_interval: 30 seconds
- failure_threshold: 3
- recovery_cooldown: 120 seconds
- recovery_enabled: false
- heartbeat_interval: 300 seconds
- startup_timeout: 120 seconds
- nm_restart_cooldown: 900 seconds
- startup_grace_period: 60 seconds

Automatic recovery is disabled by default for safety.

## Recovery algorithm

1. Wait for NetworkManager D-Bus readiness.
2. Apply the startup grace period.
3. Monitor gateway connectivity.
4. Start recovery after consecutive failures.
5. LEVEL 1: Activate the connection profile.
6. LEVEL 2: Restart the Wi-Fi radio.
7. LEVEL 3: Restart NetworkManager.

LEVEL 1 is skipped if the Wi-Fi radio is disabled.
Each recovery level verifies gateway connectivity.
LEVEL 3 is subject to a separate restart cooldown.
Recovery stops when connectivity is restored.

## Known limitations

- Gateway monitoring does not verify Internet connectivity.
- Gateway outages may trigger unnecessary recovery.
- NetworkManager restart may affect other network interfaces.
- Restart cooldown is reset when the application restarts.
- Radio restoration on shutdown requires graceful termination.
- Automatic startup after HAOS reboot has been verified.
- Supervisor Watchdog recovery after container termination has been verified.
- Automatic startup and Supervisor Watchdog must be enabled in the application settings.
- The host is never rebooted by the application.
