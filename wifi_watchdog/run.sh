#!/bin/bash

set -u

CONFIG="/data/options.json"

INTERFACE=$(jq -r '.interface' "$CONFIG")
UUID=$(jq -r '.connection_uuid' "$CONFIG")
GATEWAY=$(jq -r '.gateway' "$CONFIG")
if [[ -z "$INTERFACE" || "$INTERFACE" == "null" || -z "$UUID" || "$UUID" == "null" || -z "$GATEWAY" || "$GATEWAY" == "null" ]]; then
    echo "ERROR: interface, connection_uuid and gateway must be configured."
    exit 1
fi
INTERVAL=$(jq -r '.check_interval' "$CONFIG")
THRESHOLD=$(jq -r '.failure_threshold' "$CONFIG")
COOLDOWN=$(jq -r '.recovery_cooldown' "$CONFIG")
RECOVERY_ENABLED=$(jq -r '.recovery_enabled // false' "$CONFIG")
HEARTBEAT=$(jq -r '.heartbeat_interval // 300' "$CONFIG")
STARTUP_TIMEOUT=$(jq -r ".startup_timeout // 120" "$CONFIG")
NM_RESTART_COOLDOWN=$(jq -r ".nm_restart_cooldown // 900" "$CONFIG")
STARTUP_GRACE_PERIOD=$(jq -r ".startup_grace_period // 60" "$CONFIG")

export TZ="${TZ:-UTC}"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=/run/dbus/system_bus_socket"

NM="org.freedesktop.NetworkManager"
NM_PATH="/org/freedesktop/NetworkManager"

FAILURES=0
LAST_HEARTBEAT=0
LAST_NM_RESTART=0
RADIO_RESTORE_REQUIRED=false

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S %z')] $*"
}

dbus_call() {
    timeout 20 dbus-send \
        --system \
        --print-reply \
        --reply-timeout=15000 \
        "$@"
}

get_device() {
    dbus_call \
        --dest="$NM" \
        "$NM_PATH" \
        "$NM.GetDeviceByIpIface" \
        string:"$INTERFACE" |
        awk -F '"' '/object path/ {print $2}'
}

get_profile() {
    dbus_call \
        --dest="$NM" \
        "$NM_PATH/Settings" \
        "$NM.Settings.GetConnectionByUuid" \
        string:"$UUID" |
        awk -F '"' '/object path/ {print $2}'
}

get_device_state() {
    local device state

    device=$(get_device)

    if [[ -z "$device" ]]; then
        echo "unknown"
        return
    fi

    state=$(dbus_call \
        --dest="$NM" \
        "$device" \
        org.freedesktop.DBus.Properties.Get \
        string:"$NM.Device" \
        string:State |
        awk '/uint32/ {print $NF}')

    echo "${state:-unknown}"
}

get_device_reason() {
    local device reason
    device=$(get_device)
    if [[ -z "$device" ]]; then
        echo "unknown"
        return
    fi
    reason=$(dbus_call \
        --dest="$NM" \
        "$device" \
        org.freedesktop.DBus.Properties.Get \
        string:"$NM.Device" \
        string:StateReason |
        awk "/uint32/ {n++; if (n == 2) print \$NF}")
    echo "${reason:-unknown}"
}

state_name() {
    case "$1" in
        10) echo "unmanaged" ;;
        20) echo "unavailable" ;;
        30) echo "disconnected" ;;
        40) echo "prepare" ;;
        50) echo "config" ;;
        60) echo "need-auth" ;;
        70) echo "ip-config" ;;
        80) echo "ip-check" ;;
        90) echo "secondaries" ;;
        100) echo "activated" ;;
        110) echo "deactivating" ;;
        120) echo "failed" ;;
        *) echo "unknown" ;;
    esac
}

reason_name() {
    case "$1" in
        0) echo "none" ;;
        1) echo "unknown" ;;
        2) echo "now-managed" ;;
        3) echo "now-unmanaged" ;;
        4) echo "config-failed" ;;
        5) echo "ip-config-unavailable" ;;
        6) echo "ip-config-expired" ;;
        7) echo "no-secrets" ;;
        8) echo "supplicant-disconnect" ;;
        9) echo "supplicant-config-failed" ;;
        10) echo "supplicant-failed" ;;
        11) echo "supplicant-timeout" ;;
        15) echo "dhcp-start-failed" ;;
        16) echo "dhcp-error" ;;
        17) echo "dhcp-failed" ;;
        35) echo "firmware-missing" ;;
        36) echo "removed" ;;
        37) echo "sleeping" ;;
        38) echo "connection-removed" ;;
        39) echo "user-requested" ;;
        40) echo "carrier" ;;
        42) echo "supplicant-available" ;;
        50) echo "dependency-failed" ;;
        53) echo "ssid-not-found" ;;
        *) echo "unknown-reason" ;;
    esac
}

log_device_state() {
    local state reason
    state=$(get_device_state)
    reason=$(get_device_reason)
    log "NetworkManager state: $state ($(state_name "$state"))"
    log "NetworkManager reason: $reason ($(reason_name "$reason"))"
}

check_connection() {
    ping -I "$INTERFACE" -c 2 -W 3 "$GATEWAY" \
        >/dev/null 2>&1
}

activate_connection() {
    local device profile

    device=$(get_device)
    profile=$(get_profile)

    if [[ -z "$device" || -z "$profile" ]]; then
        log "ERROR: Device or connection profile not found"
        return 1
    fi

    log "Activating profile: $UUID"

    dbus_call \
        --dest="$NM" \
        "$NM_PATH" \
        "$NM.ActivateConnection" \
        objpath:"$profile" \
        objpath:"$device" \
        objpath:/ >/dev/null
}

get_radio_state() {
    local state
    state=$(dbus_call \
        --dest="$NM" \
        "$NM_PATH" \
        org.freedesktop.DBus.Properties.Get \
        string:"$NM" \
        string:WirelessEnabled |
        awk "/boolean/ {print \$NF}")
    echo "${state:-unknown}"
}

set_radio() {
    dbus_call \
        --dest="$NM" \
        "$NM_PATH" \
        org.freedesktop.DBus.Properties.Set \
        string:"$NM" \
        string:WirelessEnabled \
        variant:boolean:"$1" >/dev/null
}

restore_radio() {
    local attempt

    for attempt in 1 2 3; do
        if set_radio true; then
            RADIO_RESTORE_REQUIRED=false
            log "Wi-Fi radio enabled"
            return 0
        fi

        log "ERROR: Radio enable attempt $attempt failed"
        sleep 2
    done

    return 1
}

cleanup() {
    if [[ "$RADIO_RESTORE_REQUIRED" == "true" ]]; then
        log "WARNING: Restoring Wi-Fi radio before exit"
        restore_radio || log "ERROR: Unable to restore radio"
    fi

    log "Wi-Fi Watchdog stopped"
}

trap cleanup EXIT
trap 'exit 0' TERM INT

wait_connection() {
    local attempt

    for attempt in 1 2 3 4 5 6; do
        sleep 5

        if check_connection; then
            return 0
        fi
    done

    return 1
}

recover_wifi() {
    log "Recovery started"
    log_device_state

    local radio_state
    radio_state=$(get_radio_state)
    log "Wi-Fi radio state: $radio_state"

    if [[ "$radio_state" == "false" ]]; then
        log "LEVEL 1: Skipped (Wi-Fi radio disabled)"
    else
        log "LEVEL 1: Activating Wi-Fi connection"

        activate_connection || log "ERROR: Activation request failed"

        if wait_connection; then
            log "SUCCESS: Connection restored at level 1"
            log_device_state
            return 0
        fi

        log "LEVEL 1: Failed"
        log_device_state

    fi

    log "LEVEL 2: Restarting Wi-Fi radio"

    RADIO_RESTORE_REQUIRED=true

    if set_radio false; then
        log "Wi-Fi radio disabled"
        sleep 5
    else
        log "ERROR: Failed to disable Wi-Fi radio"
    fi

    restore_radio || log "ERROR: Failed to enable Wi-Fi radio"

    sleep 5

    activate_connection || log "ERROR: Activation request failed"

    if wait_connection; then
        log "SUCCESS: Connection restored at level 2"
        log_device_state
        return 0
    fi

    log "LEVEL 2: Failed"
    log_device_state

    local now elapsed remaining
    now=$(date +%s)
    elapsed=$((now - LAST_NM_RESTART))

    if (( LAST_NM_RESTART > 0 && elapsed < NM_RESTART_COOLDOWN )); then
        remaining=$((NM_RESTART_COOLDOWN - elapsed))
        log "LEVEL 3: Skipped (restart cooldown: ${remaining}s remaining)"
        return 1
    fi

    LAST_NM_RESTART=$now

    log "LEVEL 3: Restarting NetworkManager"

    dbus_call \
        --dest=org.freedesktop.systemd1 \
        /org/freedesktop/systemd1 \
        org.freedesktop.systemd1.Manager.RestartUnit \
        string:NetworkManager.service \
        string:replace >/dev/null ||
        log "ERROR: NetworkManager restart request failed"

    sleep 15

    if [[ "$RADIO_RESTORE_REQUIRED" == "true" ]]; then
        restore_radio || log "ERROR: Radio restoration failed"
    fi

    if wait_connection; then
        log "SUCCESS: Connection restored at level 3"
        log_device_state
        return 0
    fi

    activate_connection || log "ERROR: Activation request failed"

    if wait_connection; then
        log "SUCCESS: Connection restored after restart"
        log_device_state
        return 0
    fi

    log "ERROR: All recovery levels failed"
    log_device_state

    return 1
}

log "Wi-Fi Watchdog v0.2.0 started"
log "Interface: $INTERFACE"
log "Gateway: $GATEWAY"
log "Check interval: ${INTERVAL}s"
log "Failure threshold: $THRESHOLD"
log "Recovery cooldown: ${COOLDOWN}s"
log "Heartbeat interval: ${HEARTBEAT}s"
log "Startup timeout: ${STARTUP_TIMEOUT}s"
log "NetworkManager restart cooldown: ${NM_RESTART_COOLDOWN}s"
log "Startup grace period configured: ${STARTUP_GRACE_PERIOD}s"
log "Timezone: $TZ"
log "Automatic recovery: $RECOVERY_ENABLED"

log "Waiting for NetworkManager D-Bus readiness"
STARTUP_BEGIN=$(date +%s)

while true; do
    if [[ -S /run/dbus/system_bus_socket ]] &&
        dbus_call \
            --dest="$NM" \
            "$NM_PATH" \
            org.freedesktop.DBus.Properties.Get \
            string:"$NM" \
            string:WirelessEnabled >/dev/null 2>&1; then
        log "NetworkManager D-Bus access confirmed"
        break
    fi

    if (( $(date +%s) - STARTUP_BEGIN >= STARTUP_TIMEOUT )); then
        log "ERROR: NetworkManager startup timeout (${STARTUP_TIMEOUT}s)"
        exit 1
    fi

    log "Waiting for NetworkManager..."
    sleep 5
done
log_device_state

if (( STARTUP_GRACE_PERIOD > 0 )); then
    log "Startup grace period: ${STARTUP_GRACE_PERIOD}s"
    sleep "$STARTUP_GRACE_PERIOD"
fi

log "Monitoring started"

while true; do

    if [[ "$RADIO_RESTORE_REQUIRED" == "true" ]]; then
        restore_radio || log "ERROR: Radio restoration pending"
    fi

    if check_connection; then

        if (( FAILURES > 0 )); then
            log "Connection recovered without intervention"
            log_device_state
        fi

        FAILURES=0
        NOW=$(date +%s)

        if (( NOW - LAST_HEARTBEAT >= HEARTBEAT )); then
            log "OK: Gateway $GATEWAY reachable via $INTERFACE"
            log_device_state
            LAST_HEARTBEAT=$NOW
        fi

    else

        FAILURES=$((FAILURES + 1))

        log "WARNING: Gateway unreachable ($FAILURES/$THRESHOLD)"
        log_device_state

        if (( FAILURES >= THRESHOLD )); then

            if [[ "$RECOVERY_ENABLED" == "true" ]]; then
                recover_wifi || true
            else
                log "DIAGNOSTIC: Recovery threshold reached; no action taken"
            fi

            FAILURES=0

            log "Recovery cooldown: ${COOLDOWN}s"
            sleep "$COOLDOWN"

        fi
    fi

    sleep "$INTERVAL"

done
