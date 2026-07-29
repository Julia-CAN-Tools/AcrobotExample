#!/usr/bin/env bash
#
# Run AcrobotPlantHIL, SysIdHIL, and both Bonito dashboards as a vcan loop.

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ACROBOT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
PLANT_DIR="$ACROBOT_DIR/AcrobotPlantHIL.jl"
SYSID_DIR="$ACROBOT_DIR/SysIdHIL.jl"
PLANT_UI_DIR="$PLANT_DIR/bonitoapp"
SYSID_UI_DIR="$SYSID_DIR/bonitoapp"
JULIA_BIN="${JULIA_BIN:-julia}"
PORTS=(8050 8060 9100 9101 9200 9201)

PLANT_PID=""
SYSID_PID=""
PLANT_UI_PID=""
SYSID_UI_PID=""
SHUTTING_DOWN=0

usage() {
    printf '%s\n' \
        'Usage: run-acrobot-hil.sh [--check]' \
        '' \
        'Run the acrobot plant, SysId excitation process, and both dashboards:' \
        '  vcan0  SysId torque -> plant' \
        '  vcan2  plant state -> SysId' \
        '  http://127.0.0.1:8050  plant dashboard' \
        '  http://127.0.0.1:8060  SysId dashboard' \
        '' \
        'Options:' \
        '  --check     Validate interfaces and free ports without launching.' \
        '  -h, --help  Show this help.'
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

require_command() {
    command -v "$1" >/dev/null 2>&1 ||
        die "required command not found: $1"
}

verify_vcan() {
    local interface="$1"
    local details first_line flags
    details="$(ip -details link show dev "$interface" 2>/dev/null)" ||
        die "$interface does not exist."
    grep -Eq '^[[:space:]]+vcan([[:space:]]|$)' <<<"$details" ||
        die "$interface is not a kernel vcan device; refusing to transmit."
    first_line="${details%%$'\n'*}"
    flags="${first_line#*<}"
    flags="${flags%%>*}"
    case ",$flags," in
        *,UP,*) ;;
        *) die "$interface exists but is not UP." ;;
    esac
}

port_is_listening() {
    [[ -n "$(ss -H -ltn "sport = :$1")" ]]
}

is_running() {
    [[ -n "$1" ]] && kill -0 "$1" 2>/dev/null
}

wait_for_service() {
    local name="$1" pid="$2" attempts="$3"
    shift 3
    local attempt port ready
    for ((attempt = 0; attempt < attempts; attempt++)); do
        is_running "$pid" || die "$name exited before becoming ready."
        ready=1
        for port in "$@"; do
            port_is_listening "$port" || ready=0
        done
        ((ready)) && return 0
        sleep 0.1
    done
    die "$name did not become ready within $((attempts / 10)) seconds."
}

wait_for_exit() {
    local pid="$1" attempts="${2:-100}" attempt
    for ((attempt = 0; attempt < attempts; attempt++)); do
        is_running "$pid" || return 0
        sleep 0.1
    done
    return 1
}

stop_runtime() {
    local name="$1" pid="$2"
    is_running "$pid" || return 0
    kill -INT "$pid" 2>/dev/null || true
    if ! wait_for_exit "$pid" 100; then
        printf '%s did not stop after SIGINT; sending SIGTERM.\n' "$name" >&2
        kill -TERM "$pid" 2>/dev/null || true
    fi
    if is_running "$pid" && ! wait_for_exit "$pid" 20; then
        printf '%s did not stop after SIGTERM; sending SIGKILL.\n' "$name" >&2
        kill -KILL "$pid" 2>/dev/null || true
    fi
    wait "$pid" 2>/dev/null || true
}

stop_ui() {
    local pid="$1"
    is_running "$pid" || return 0
    kill -KILL "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
}

port_listener_pids() {
    local port="$1" line remainder
    while IFS= read -r line; do
        remainder="$line"
        while [[ "$remainder" =~ pid=([0-9]+) ]]; do
            printf '%s\n' "${BASH_REMATCH[1]}"
            remainder="${remainder#*pid=${BASH_REMATCH[1]}}"
        done
    done < <(ss -H -ltnp "sport = :$port")
}

managed_process_kind() {
    local pid="$1" command_line process_cwd info
    [[ -r "/proc/$pid/cmdline" ]] || return 1
    command_line="$(tr '\0' ' ' <"/proc/$pid/cmdline")"
    process_cwd="$(readlink -f "/proc/$pid/cwd" 2>/dev/null || true)"
    info="$command_line $process_cwd"
    if [[ "$info" == *"$PLANT_UI_DIR"* ]]; then
        printf 'plant-ui\n'
    elif [[ "$info" == *"$SYSID_UI_DIR"* ]]; then
        printf 'sysid-ui\n'
    elif [[ "$info" == *"$PLANT_DIR"* ]]; then
        printf 'plant\n'
    elif [[ "$info" == *"$SYSID_DIR"* ]]; then
        printf 'sysid\n'
    else
        return 1
    fi
}

launcher_ancestor() {
    local current="$1" parent command_line depth
    for ((depth = 0; depth < 8; depth++)); do
        [[ -r "/proc/$current/status" ]] || return 1
        parent="$(awk '/^PPid:/ { print $2 }' "/proc/$current/status")"
        [[ -n "$parent" && "$parent" -gt 1 ]] || return 1
        [[ -r "/proc/$parent/cmdline" ]] || return 1
        command_line="$(tr '\0' ' ' <"/proc/$parent/cmdline")"
        if [[ "$command_line" == *"run-acrobot-hil.sh"* ]]; then
            printf '%s\n' "$parent"
            return 0
        fi
        current="$parent"
    done
    return 1
}

all_ports_free() {
    local port
    for port in "$@"; do
        port_is_listening "$port" && return 1
    done
    return 0
}

release_managed_ports() {
    local port pid kind launcher attempt found
    declare -A owners=() owner_ports=() owner_kinds=() owner_launchers=() launchers=()
    for port in "${PORTS[@]}"; do
        found=0
        while IFS= read -r pid; do
            [[ -n "$pid" ]] || continue
            found=1
            owners["$pid"]=1
            owner_ports["$pid"]="${owner_ports[$pid]-} $port"
        done < <(port_listener_pids "$port" | sort -u)
        if port_is_listening "$port" && ((found == 0)); then
            die "port $port is in use but its owner is unavailable; refusing cleanup."
        fi
    done
    ((${#owners[@]} > 0)) || return 0

    for pid in "${!owners[@]}"; do
        kind="$(managed_process_kind "$pid")" ||
            die "port(s)${owner_ports[$pid]} belong to unrelated PID $pid; refusing cleanup."
        owner_kinds["$pid"]="$kind"
        if launcher="$(launcher_ancestor "$pid")"; then
            owner_launchers["$pid"]="$launcher"
            launchers["$launcher"]=1
        fi
    done

    printf 'Stopping previous acrobot processes using required ports:\n'
    for pid in "${!owners[@]}"; do
        printf '  PID %s (%s), port(s)%s\n' \
            "$pid" "${owner_kinds[$pid]}" "${owner_ports[$pid]}"
    done
    for launcher in "${!launchers[@]}"; do
        kill -INT "$launcher" 2>/dev/null || true
    done
    for kind in sysid plant-ui sysid-ui plant; do
        for pid in "${!owners[@]}"; do
            [[ "${owner_kinds[$pid]}" == "$kind" ]] || continue
            [[ -z "${owner_launchers[$pid]-}" ]] || continue
            if [[ "$kind" == *-ui ]]; then
                stop_ui "$pid"
            else
                stop_runtime "previous acrobot $kind" "$pid"
            fi
        done
    done
    for ((attempt = 0; attempt < 200; attempt++)); do
        all_ports_free "${PORTS[@]}" && return 0
        sleep 0.1
    done
    die "previous acrobot processes did not release all ports within 20 seconds."
}

cleanup() {
    local status=$?
    ((SHUTTING_DOWN == 0)) || return
    SHUTTING_DOWN=1
    trap - EXIT INT TERM
    printf '\nStopping the acrobot HIL loop...\n'
    stop_ui "$SYSID_UI_PID"
    stop_ui "$PLANT_UI_PID"
    stop_runtime "SysIdHIL" "$SYSID_PID"
    stop_runtime "AcrobotPlantHIL" "$PLANT_PID"
    printf 'Acrobot HIL loop stopped.\n'
    exit "$status"
}

check_only=0
case "${1:-}" in
    "") ;;
    --check) check_only=1 ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac
[[ $# -le 1 ]] || { usage >&2; exit 2; }

require_command ip
require_command ss
require_command setsid
require_command "$JULIA_BIN"

for path in \
    "$PLANT_DIR/examples/run.jl" \
    "$SYSID_DIR/examples/run.jl" \
    "$PLANT_UI_DIR/app.jl" \
    "$SYSID_UI_DIR/app.jl"; do
    [[ -f "$path" ]] || die "entrypoint not found: $path"
done

verify_vcan vcan0
verify_vcan vcan2
printf 'Verified vcan0 and vcan2 as UP kernel vcan devices.\n'

if ((check_only)); then
    for port in "${PORTS[@]}"; do
        port_is_listening "$port" &&
            die "TCP port $port is already in use."
    done
    printf 'All UI and monitor ports are available; no process was launched.\n'
    exit 0
fi

release_managed_ports
all_ports_free "${PORTS[@]}" || die "a required port is still in use."
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

printf 'Starting AcrobotPlantHIL...\n'
setsid "$JULIA_BIN" --startup-file=no --threads=auto \
    --project="$PLANT_DIR" \
    -e 'Base.exit_on_sigint(false); include(ARGS[1])' \
    "$PLANT_DIR/examples/run.jl" &
PLANT_PID=$!

printf 'Starting SysIdHIL...\n'
setsid "$JULIA_BIN" --startup-file=no --threads=auto \
    --project="$SYSID_DIR" \
    -e 'Base.exit_on_sigint(false); include(ARGS[1])' \
    "$SYSID_DIR/examples/run.jl" &
SYSID_PID=$!

printf 'Waiting for runtime monitors...\n'
wait_for_service "AcrobotPlantHIL" "$PLANT_PID" 900 9100 9101
wait_for_service "SysIdHIL" "$SYSID_PID" 900 9200 9201

printf 'Starting plant dashboard...\n'
setsid "$JULIA_BIN" --startup-file=no \
    --project="$PLANT_UI_DIR" \
    -e 'Base.exit_on_sigint(false); include(ARGS[1])' \
    "$PLANT_UI_DIR/app.jl" &
PLANT_UI_PID=$!

printf 'Starting SysId dashboard...\n'
setsid "$JULIA_BIN" --startup-file=no \
    --project="$SYSID_UI_DIR" \
    -e 'Base.exit_on_sigint(false); include(ARGS[1])' \
    "$SYSID_UI_DIR/app.jl" &
SYSID_UI_PID=$!

wait_for_service "plant dashboard" "$PLANT_UI_PID" 1200 8050
wait_for_service "SysId dashboard" "$SYSID_UI_PID" 1200 8060

printf '\nAcrobot HIL closed loop is running.\n'
printf '  Plant UI: http://127.0.0.1:8050\n'
printf '  SysId UI: http://127.0.0.1:8060\n'
printf 'Press Ctrl+C to stop everything.\n\n'

status=0
wait -n "$PLANT_PID" "$SYSID_PID" "$PLANT_UI_PID" "$SYSID_UI_PID" || status=$?
exit "$status"
