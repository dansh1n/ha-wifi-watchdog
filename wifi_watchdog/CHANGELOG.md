# Changelog

**English** | [Русский](CHANGELOG_RU.md)

## 0.2.0 - 2026-12-30

### Added
- Wi-Fi radio state detection.
- LEVEL 1 bypass when Wi-Fi radio is disabled.
- Extended NetworkManager StateReason diagnostics.
- NetworkManager restart cooldown.
- D-Bus readiness checks.
- Configurable startup timeout and grace period.
- Application documentation.
- Custom application icon and logo.
- English and Russian documentation and configuration translations.
- Instructions for accessing the HAOS host shell.
- Wi-Fi interface, connection UUID and gateway discovery guide.
- Safe initial configuration and startup instructions.
- Extended safety recommendations.

### Tested
- NetworkManager D-Bus readiness.
- Recovery after Wi-Fi disconnection.
- Recovery after Wi-Fi radio shutdown.
- Restart cooldown logic in isolation.
- Automatic startup after HAOS reboot.
- Automatic recovery by Supervisor Watchdog.
- Monitoring resumed after container termination.
- Configuration persistence after restart.

### Known limitations
- Standalone LEVEL 1 recovery verified in 0.1.2.
- Automatic LEVEL 3 recovery verified in 0.1.3.
- Restart cooldown resets after application restart.
- Gateway outages may trigger unnecessary recovery.
- Root cause of spontaneous Wi-Fi failures remains unknown.
- GitHub installation and translation rendering in HAOS are not yet verified.

## 0.1.3

### Testing
- Forced escalation through recovery levels.
- Successful automatic NetworkManager restart.
- Verified gateway connectivity after recovery.
- Removed temporary test modifications.

## 0.1.2

### Added
- Gateway connectivity monitoring.
- Three-level Wi-Fi recovery mechanism.
- Diagnostic mode.
- Configurable recovery cooldown.
- Periodic heartbeat logging.
- NetworkManager device state logging.
- Local timezone support.
- Radio restoration on graceful shutdown.

### Tested
- Diagnostic mode.
- Automatic LEVEL 1 recovery.
- Automatic LEVEL 2 recovery.
- NetworkManager restart via D-Bus.
- Manual startup after unexpected power loss.

## 0.1.1

### Added
- Initial Wi-Fi Watchdog implementation.
- HAOS system D-Bus access.
- NetworkManager integration.
- Dynamic device and profile discovery.
- Gateway connectivity checks.
- Protected mode compatibility.
