#!/bin/bash

# Network Speed Test
# Based on https://github.com/itdoginfo/russian-iperf3-servers
# Modified for Midas

export LC_ALL=C

# Configuration
IPERF_TIMEOUT=20
IPERF_TEST_DURATION=10
PARALLEL_STREAMS=8
FALLBACK_STREAMS=1
INTER_TEST_DELAY=1

IPERF_PORT_RANGE=(5201 5202 5203 5204 5205 5206 5207 5208 5209)

DEBUG=false
RESULTS=()
SPINNER_PID=""

# Primary servers
declare -A SERVERS=(
    ["Moscow"]="spd-rudp.hostkey.ru"
    ["Saint Petersburg"]="st.spb.ertelecom.ru"
    ["Nizhny Novgorod"]="st.nn.ertelecom.ru"
    ["Chelyabinsk"]="st.chel.ertelecom.ru"
    ["Tyumen"]="st.tmn.ertelecom.ru"
    ["Omsk"]="st.omsk.ertelecom.ru"
)

# Fallback servers
declare -A FALLBACK_SERVERS=(
    ["Moscow"]="st.tver.ertelecom.ru"
    ["Saint Petersburg"]="st.yar.ertelecom.ru"
    ["Nizhny Novgorod"]="speed-nn.vtt.net"
    ["Chelyabinsk"]="st.mgn.ertelecom.ru"
    ["Tyumen"]="st.krsk.ertelecom.ru"
    ["Omsk"]="st.nsk.ertelecom.ru"
)

declare -A FALLBACK_CITIES=(
    ["Moscow"]="Tver"
    ["Saint Petersburg"]="Yaroslavl"
    ["Nizhny Novgorod"]="Nizhny Novgorod"
    ["Chelyabinsk"]="Magnitogorsk"
    ["Tyumen"]="Krasnoyarsk"
    ["Omsk"]="Novosibirsk"
)

CITY_ORDER=(
    "Moscow"
    "Saint Petersburg"
    "Nizhny Novgorod"
    "Chelyabinsk"
    "Tyumen"
    "Omsk"
)

# Dependencies
install_dependencies() {
    local pkgs=()

    for p in iperf3 jq iputils-ping mawk coreutils; do
        if ! dpkg-query -W -f='${Status}' "$p" 2>/dev/null |
            grep -qx "install ok installed"; then
            pkgs+=("$p")
        fi
    done

    if ((${#pkgs[@]} == 0)); then
        return 0
    fi

    if (( EUID != 0 )); then
        echo "❌ Root privileges required to install dependencies"
        return 1
    fi

    echo "📦 Installing: ${pkgs[*]}"

    if [[ " ${pkgs[*]} " == *" iperf3 "* ]]; then
        echo "iperf3 iperf3/start_daemon boolean false" |
            debconf-set-selections
    fi

    if ! DEBIAN_FRONTEND=noninteractive apt-get update -qq >/dev/null 2>&1 ||
       ! DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
            "${pkgs[@]}" >/dev/null 2>&1; then
        echo "❌ Failed to install dependencies"
        return 1
    fi
}

# Debug output
log_debug() {
    if [[ "$DEBUG" == true ]]; then
        printf '\n\033[37m[DEBUG] %s\033[0m\n' "$1" >&2
    fi
}

# Spinner
start_spinner() {
    local message="$1"

    if [[ "$DEBUG" == true || ! -t 1 ]]; then
        echo "$message"
        return
    fi

    (
        local chars=("⠇" "⠏" "⠋" "⠙" "⠹" "⠸" "⠼" "⠴" "⠦" "⠧")
        local i=0

        while true; do
            printf '\r%s %s' "$message" "${chars[$i]}"
            i=$(( (i + 1) % ${#chars[@]} ))
            sleep 0.15
        done
    ) &

    SPINNER_PID=$!
}

stop_spinner() {
    local result="${1:-}"

    if [[ -n "$SPINNER_PID" ]]; then
        kill "$SPINNER_PID" 2>/dev/null || true
        wait "$SPINNER_PID" 2>/dev/null || true
        SPINNER_PID=""
        printf '\r\033[K'
    fi

    if [[ "$DEBUG" == true && -n "$result" ]]; then
        echo "$result"
    fi
}

# Help
show_usage() {
    cat << EOF
Usage: $0 [OPTIONS]

OPTIONS:
    -d, --debug     Enable debug output
    -f, --fast      Fast mode
    -h, --help      Show this help message

EXAMPLES:
    $0              Standard speed test
    $0 -f           Fast speed test
    $0 -d           Debug mode
EOF
}

# Run iperf3 test
test_iperf_server() {
    local host="$1"
    local port="$2"
    local streams="$3"
    local direction="$4"
    local result
    local args=()

    if [[ "$direction" == "download" ]]; then
        args+=(-R)
    fi

    log_debug "Testing $direction on $host:$port ($streams streams)"

    if ! result=$(timeout "$IPERF_TIMEOUT" \
        iperf3 -4 -c "$host" -p "$port" \
        -P "$streams" -t "$IPERF_TEST_DURATION" \
        "${args[@]}" -J 2>/dev/null); then
        return 1
    fi

    if ! jq -e '(.error == null) and
        (.end.sum_received.bits_per_second > 0)' \
        >/dev/null 2>&1 <<< "$result"; then
        return 1
    fi

    jq -r '.end.sum_received.bits_per_second' <<< "$result" |
        awk '{printf "%.1f", $1/1000000}'
}

# Retry with fewer streams
measure_speed() {
    local host="$1"
    local port="$2"
    local direction="$3"
    local speed

    if speed=$(test_iperf_server \
        "$host" "$port" "$PARALLEL_STREAMS" "$direction"); then
        echo "$speed"
        return 0
    fi

    log_debug "Retrying with $FALLBACK_STREAMS stream"

    if speed=$(test_iperf_server \
        "$host" "$port" "$FALLBACK_STREAMS" "$direction"); then
        echo "$speed"
        return 0
    fi

    return 1
}

# Ping
get_ping() {
    local host="$1"
    local result

    result=$(ping -4 -c 5 -W 2 "$host" 2>/dev/null |
        awk -F '/' '/^rtt/ {printf "%.1f ms", $5}')

    echo "${result:-N/A}"
}

# Test a single host, retaining successful directions across ports
# Return 0 for complete, 1 for partial or unavailable.
test_host() {
    local city="$1" host="$2" is_fallback="${3:-false}"
    local port speed download="-" upload="-" ping_result="N/A"
    local display_city="$city"
    local ports=("${IPERF_PORT_RANGE[@]}")

    if [[ "$host" == "${SERVERS[Moscow]}" ]]; then
        ports=(5207 5209 5206 5204 5208 5205 5203 5202 5201)
    fi

    HOST_RESULT=""
    for port in "${ports[@]}"; do
        log_debug "Trying $host:$port"
        if [[ "$download" == "-" ]]; then
            if speed=$(measure_speed "$host" "$port" download); then
                download="$speed Mbps"
            fi
        fi
        if [[ "$upload" == "-" ]]; then
            if speed=$(measure_speed "$host" "$port" upload); then
                upload="$speed Mbps"
            fi
        fi
        if [[ "$download" != "-" && "$upload" != "-" ]]; then
            break
        fi
    done

    if [[ "$download" == "-" && "$upload" == "-" ]]; then
        return 1
    fi

    ping_result=$(get_ping "$host")
    [[ "$is_fallback" == true ]] && display_city="$city (F)"
    HOST_RESULT=$(printf '%-22s %-15s %-15s %-10s' \
        "$display_city" "$download" "$upload" "$ping_result")

    [[ "$download" != "-" && "$upload" != "-" ]]
}

# Test primary and fallback servers without mixing their results
test_server() {
    local city="$1"
    local host="${SERVERS[$city]}"
    local fallback_host="${FALLBACK_SERVERS[$city]}"
    local fallback_city="${FALLBACK_CITIES[$city]}"
    local HOST_RESULT="" primary_result=""

    start_spinner "Testing $city ($host)..."
    if test_host "$city" "$host"; then
        stop_spinner "Testing $city... ✓"
        RESULTS+=("$HOST_RESULT")
        return 0
    fi
    primary_result="$HOST_RESULT"
    stop_spinner "Primary server incomplete"

    start_spinner "Testing $fallback_city ($fallback_host)..."
    if test_host "$fallback_city" "$fallback_host" true; then
        stop_spinner "Testing $fallback_city... ✓"
        RESULTS+=("$HOST_RESULT")
        return 0
    fi
    stop_spinner "Testing $city... incomplete"

    if [[ -n "$primary_result" ]]; then
        RESULTS+=("$primary_result")
    elif [[ -n "$HOST_RESULT" ]]; then
        RESULTS+=("$HOST_RESULT")
    else
        RESULTS+=("$(printf '%-22s %-15s %-15s %-10s' \
            "$city" "-" "-" "N/A")")
    fi
    return 1
}

# Run all tests
run_tests() {
    local city

    for city in "${CITY_ORDER[@]}"; do
        test_server "$city" || true
        sleep "$INTER_TEST_DELAY"
    done
}

# Results
print_results() {
    echo

    printf '🤝 \033[1;32m%s\033[0m\n' \
        "From the community, for the community:"

    printf '\033[0;34m%s\033[0m\n\n' \
        "https://github.com/itdoginfo/russian-iperf3-servers"

    printf '%-22s %-15s %-15s %-10s\n' \
        "Server" "Download" "Upload" "Ping"

    printf '%-22s %-15s %-15s %-10s\n' \
        "------" "--------" "------" "----"

    local result

    for result in "${RESULTS[@]}"; do
        printf '%s\n' "$result"
    done
}

# Cleanup
cleanup() {
    stop_spinner
    exit 130
}

# Main
main() {
    trap cleanup SIGINT SIGTERM

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -d|--debug)
                DEBUG=true
                echo "Debug mode enabled"
                ;;
            -f|--fast)
                IPERF_TEST_DURATION=1
                IPERF_TIMEOUT=5
                echo "Fast mode enabled"
                ;;
            -h|--help)
                show_usage
                exit 0
                ;;
            *)
                echo "Unknown option: $1" >&2
                show_usage
                exit 1
                ;;
        esac

        shift
    done

    install_dependencies || exit 1

    local start_time
    start_time=$(date +%s)

    echo "🚀 Running Speedtest..."
    echo

    run_tests
    print_results

    local end_time
    end_time=$(date +%s)

    printf '\n\033[0;36mExecution time: %d seconds\033[0m\n' \
        "$((end_time - start_time))"
}

main "$@"
