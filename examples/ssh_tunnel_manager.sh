#!/bin/bash

################################################################################
# SSH Tunnel Manager
# Manages multiple SSH tunnels with persistence and monitoring
################################################################################

set -euo pipefail

# Configuration
TUNNEL_DIR="${HOME}/.ssh/tunnels"
PID_DIR="${TUNNEL_DIR}/pids"
SOCK_DIR="${TUNNEL_DIR}/sockets"
CONFIG_DIR="${TUNNEL_DIR}/configs"
LOG_DIR="${TUNNEL_DIR}/logs"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Create necessary directories
mkdir -p "$PID_DIR" "$SOCK_DIR" "$CONFIG_DIR" "$LOG_DIR"

################################################################################
# Helper Functions
################################################################################

log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $*"
}

error() {
    echo -e "${RED}[ERROR]${NC} $*" >&2
}

warn() {
    echo -e "${YELLOW}[WARN]${NC} $*"
}

info() {
    echo -e "${BLUE}[INFO]${NC} $*"
}

get_pid_file() {
    echo "${PID_DIR}/${1}.pid"
}

get_sock_file() {
    echo "${SOCK_DIR}/${1}.sock"
}

get_log_file() {
    echo "${LOG_DIR}/${1}.log"
}

get_config_file() {
    echo "${CONFIG_DIR}/${1}.conf"
}

is_tunnel_running() {
    local name="$1"
    local pid_file
    pid_file=$(get_pid_file "$name")

    if [ -f "$pid_file" ]; then
        local pid
        pid=$(cat "$pid_file")
        if kill -0 "$pid" 2>/dev/null; then
            return 0
        fi
    fi
    return 1
}

cleanup_stale_files() {
    local name="$1"
    rm -f "$(get_pid_file "$name")"
    rm -f "$(get_sock_file "$name")"
}

################################################################################
# Tunnel Operations
################################################################################

start_local_forward() {
    local name="$1"
    local local_port="$2"
    local remote_host="$3"
    local remote_port="$4"
    local ssh_server="$5"
    local ssh_user="$6"
    local ssh_key="${7:-}"

    local pid_file sock_file log_file
    pid_file=$(get_pid_file "$name")
    sock_file=$(get_sock_file "$name")
    log_file=$(get_log_file "$name")

    if is_tunnel_running "$name"; then
        warn "Tunnel '$name' is already running"
        return 1
    fi

    cleanup_stale_files "$name"

    log "Starting local forward tunnel: $name"
    info "  Local: localhost:${local_port}"
    info "  Remote: ${remote_host}:${remote_port}"
    info "  Via: ${ssh_user}@${ssh_server}"

    local ssh_cmd=(
        ssh
        -f -N -M
        -S "$sock_file"
        -o ServerAliveInterval=60
        -o ServerAliveCountMax=3
        -o ExitOnForwardFailure=yes
        -o StrictHostKeyChecking=accept-new
        -L "${local_port}:${remote_host}:${remote_port}"
    )

    if [ -n "$ssh_key" ]; then
        ssh_cmd+=(-i "$ssh_key")
    fi

    ssh_cmd+=("${ssh_user}@${ssh_server}")

    # Execute SSH command and capture PID
    if "${ssh_cmd[@]}" >> "$log_file" 2>&1; then
        sleep 2

        # Get PID from control socket
        if ssh -S "$sock_file" -O check "${ssh_user}@${ssh_server}" 2>&1 | \
           grep -o 'pid=[0-9]*' | cut -d'=' -f2 > "$pid_file"; then

            local pid
            pid=$(cat "$pid_file")
            log "Tunnel '$name' started successfully (PID: $pid)"

            # Save configuration for later restart
            cat > "$(get_config_file "$name")" <<EOF
TYPE=local
LOCAL_PORT=$local_port
REMOTE_HOST=$remote_host
REMOTE_PORT=$remote_port
SSH_SERVER=$ssh_server
SSH_USER=$ssh_user
SSH_KEY=$ssh_key
EOF
            return 0
        else
            error "Failed to get tunnel PID"
            return 1
        fi
    else
        error "Failed to start tunnel. Check log: $log_file"
        return 1
    fi
}

start_remote_forward() {
    local name="$1"
    local remote_port="$2"
    local local_host="$3"
    local local_port="$4"
    local ssh_server="$5"
    local ssh_user="$6"
    local ssh_key="${7:-}"

    local pid_file sock_file log_file
    pid_file=$(get_pid_file "$name")
    sock_file=$(get_sock_file "$name")
    log_file=$(get_log_file "$name")

    if is_tunnel_running "$name"; then
        warn "Tunnel '$name' is already running"
        return 1
    fi

    cleanup_stale_files "$name"

    log "Starting remote forward tunnel: $name"
    info "  Remote: ${ssh_server}:${remote_port}"
    info "  Local: ${local_host}:${local_port}"
    info "  Via: ${ssh_user}@${ssh_server}"

    local ssh_cmd=(
        ssh
        -f -N -M
        -S "$sock_file"
        -o ServerAliveInterval=60
        -o ServerAliveCountMax=3
        -o ExitOnForwardFailure=yes
        -o StrictHostKeyChecking=accept-new
        -R "${remote_port}:${local_host}:${local_port}"
    )

    if [ -n "$ssh_key" ]; then
        ssh_cmd+=(-i "$ssh_key")
    fi

    ssh_cmd+=("${ssh_user}@${ssh_server}")

    if "${ssh_cmd[@]}" >> "$log_file" 2>&1; then
        sleep 2

        if ssh -S "$sock_file" -O check "${ssh_user}@${ssh_server}" 2>&1 | \
           grep -o 'pid=[0-9]*' | cut -d'=' -f2 > "$pid_file"; then

            local pid
            pid=$(cat "$pid_file")
            log "Tunnel '$name' started successfully (PID: $pid)"

            cat > "$(get_config_file "$name")" <<EOF
TYPE=remote
REMOTE_PORT=$remote_port
LOCAL_HOST=$local_host
LOCAL_PORT=$local_port
SSH_SERVER=$ssh_server
SSH_USER=$ssh_user
SSH_KEY=$ssh_key
EOF
            return 0
        else
            error "Failed to get tunnel PID"
            return 1
        fi
    else
        error "Failed to start tunnel. Check log: $log_file"
        return 1
    fi
}

start_dynamic_forward() {
    local name="$1"
    local local_port="$2"
    local ssh_server="$3"
    local ssh_user="$4"
    local ssh_key="${5:-}"

    local pid_file sock_file log_file
    pid_file=$(get_pid_file "$name")
    sock_file=$(get_sock_file "$name")
    log_file=$(get_log_file "$name")

    if is_tunnel_running "$name"; then
        warn "Tunnel '$name' is already running"
        return 1
    fi

    cleanup_stale_files "$name"

    log "Starting SOCKS proxy: $name"
    info "  Local port: ${local_port}"
    info "  Via: ${ssh_user}@${ssh_server}"

    local ssh_cmd=(
        ssh
        -f -N -M
        -S "$sock_file"
        -o ServerAliveInterval=60
        -o ServerAliveCountMax=3
        -o StrictHostKeyChecking=accept-new
        -D "$local_port"
    )

    if [ -n "$ssh_key" ]; then
        ssh_cmd+=(-i "$ssh_key")
    fi

    ssh_cmd+=("${ssh_user}@${ssh_server}")

    if "${ssh_cmd[@]}" >> "$log_file" 2>&1; then
        sleep 2

        if ssh -S "$sock_file" -O check "${ssh_user}@${ssh_server}" 2>&1 | \
           grep -o 'pid=[0-9]*' | cut -d'=' -f2 > "$pid_file"; then

            local pid
            pid=$(cat "$pid_file")
            log "SOCKS proxy '$name' started (PID: $pid)"
            info "Configure apps to use SOCKS5 proxy: localhost:${local_port}"

            cat > "$(get_config_file "$name")" <<EOF
TYPE=dynamic
LOCAL_PORT=$local_port
SSH_SERVER=$ssh_server
SSH_USER=$ssh_user
SSH_KEY=$ssh_key
EOF
            return 0
        else
            error "Failed to get tunnel PID"
            return 1
        fi
    else
        error "Failed to start tunnel. Check log: $log_file"
        return 1
    fi
}

stop_tunnel() {
    local name="$1"
    local pid_file sock_file
    pid_file=$(get_pid_file "$name")
    sock_file=$(get_sock_file "$name")

    if ! is_tunnel_running "$name"; then
        warn "Tunnel '$name' is not running"
        cleanup_stale_files "$name"
        return 1
    fi

    local pid
    pid=$(cat "$pid_file")

    log "Stopping tunnel: $name (PID: $pid)"

    # Try graceful shutdown via control socket
    if [ -S "$sock_file" ]; then
        ssh -S "$sock_file" -O exit "*" 2>/dev/null || true
    fi

    # Force kill if still running
    if kill -0 "$pid" 2>/dev/null; then
        kill "$pid" 2>/dev/null || true
        sleep 1

        if kill -0 "$pid" 2>/dev/null; then
            warn "Force killing tunnel $name"
            kill -9 "$pid" 2>/dev/null || true
        fi
    fi

    cleanup_stale_files "$name"
    log "Tunnel '$name' stopped"
}

restart_tunnel() {
    local name="$1"
    local config_file
    config_file=$(get_config_file "$name")

    if [ ! -f "$config_file" ]; then
        error "No configuration found for tunnel: $name"
        return 1
    fi

    log "Restarting tunnel: $name"

    if is_tunnel_running "$name"; then
        stop_tunnel "$name"
        sleep 2
    fi

    # Source configuration and restart
    # shellcheck source=/dev/null
    source "$config_file"

    case "$TYPE" in
        local)
            start_local_forward "$name" "$LOCAL_PORT" "$REMOTE_HOST" \
                "$REMOTE_PORT" "$SSH_SERVER" "$SSH_USER" "$SSH_KEY"
            ;;
        remote)
            start_remote_forward "$name" "$REMOTE_PORT" "$LOCAL_HOST" \
                "$LOCAL_PORT" "$SSH_SERVER" "$SSH_USER" "$SSH_KEY"
            ;;
        dynamic)
            start_dynamic_forward "$name" "$LOCAL_PORT" \
                "$SSH_SERVER" "$SSH_USER" "$SSH_KEY"
            ;;
        *)
            error "Unknown tunnel type: $TYPE"
            return 1
            ;;
    esac
}

list_tunnels() {
    echo ""
    echo "SSH Tunnels"
    echo "============================================================================"
    printf "%-20s %-10s %-10s %-30s\n" "NAME" "STATUS" "PID" "TYPE"
    echo "----------------------------------------------------------------------------"

    local found=0
    for config_file in "$CONFIG_DIR"/*.conf; do
        if [ -f "$config_file" ]; then
            found=1
            local name
            name=$(basename "$config_file" .conf)

            local status pid type
            if is_tunnel_running "$name"; then
                status="${GREEN}Running${NC}"
                pid=$(cat "$(get_pid_file "$name")")
            else
                status="${RED}Stopped${NC}"
                pid="N/A"
            fi

            # shellcheck source=/dev/null
            source "$config_file"
            type="$TYPE"

            printf "%-20s %-20b %-10s %-30s\n" "$name" "$status" "$pid" "$type"
        fi
    done

    if [ $found -eq 0 ]; then
        echo "No tunnels configured"
    fi

    echo "============================================================================"
    echo ""
}

show_status() {
    local name="$1"
    local config_file
    config_file=$(get_config_file "$name")

    if [ ! -f "$config_file" ]; then
        error "Tunnel '$name' not found"
        return 1
    fi

    # shellcheck source=/dev/null
    source "$config_file"

    echo ""
    echo "Tunnel: $name"
    echo "============================================================================"

    if is_tunnel_running "$name"; then
        echo -e "Status:      ${GREEN}Running${NC}"
        echo "PID:         $(cat "$(get_pid_file "$name")")"
    else
        echo -e "Status:      ${RED}Stopped${NC}"
    fi

    echo "Type:        $TYPE"

    case "$TYPE" in
        local)
            echo "Local Port:  $LOCAL_PORT"
            echo "Remote:      ${REMOTE_HOST}:${REMOTE_PORT}"
            echo "SSH Server:  ${SSH_USER}@${SSH_SERVER}"
            ;;
        remote)
            echo "Remote Port: $REMOTE_PORT"
            echo "Local:       ${LOCAL_HOST}:${LOCAL_PORT}"
            echo "SSH Server:  ${SSH_USER}@${SSH_SERVER}"
            ;;
        dynamic)
            echo "SOCKS Port:  $LOCAL_PORT"
            echo "SSH Server:  ${SSH_USER}@${SSH_SERVER}"
            ;;
    esac

    echo "Log File:    $(get_log_file "$name")"
    echo "============================================================================"
    echo ""
}

monitor_tunnels() {
    log "Starting tunnel monitor (Ctrl+C to stop)"

    while true; do
        for config_file in "$CONFIG_DIR"/*.conf; do
            if [ -f "$config_file" ]; then
                local name
                name=$(basename "$config_file" .conf)

                if ! is_tunnel_running "$name"; then
                    warn "Tunnel '$name' is down, restarting..."
                    restart_tunnel "$name"
                fi
            fi
        done

        sleep 30
    done
}

show_help() {
    cat <<EOF
SSH Tunnel Manager

Usage:
    $0 start-local <name> <local_port> <remote_host> <remote_port> <ssh_server> <ssh_user> [ssh_key]
    $0 start-remote <name> <remote_port> <local_host> <local_port> <ssh_server> <ssh_user> [ssh_key]
    $0 start-dynamic <name> <local_port> <ssh_server> <ssh_user> [ssh_key]
    $0 stop <name>
    $0 restart <name>
    $0 status <name>
    $0 list
    $0 monitor

Commands:
    start-local     Create local port forward tunnel
    start-remote    Create remote port forward tunnel
    start-dynamic   Create SOCKS proxy (dynamic forward)
    stop            Stop a tunnel
    restart         Restart a tunnel
    status          Show tunnel status and details
    list            List all tunnels
    monitor         Monitor and auto-restart dead tunnels

Examples:
    # Forward local port 3307 to remote MySQL server
    $0 start-local mysql 3307 database.internal 3306 jumphost.example.com admin

    # Expose local web server on remote port 8080
    $0 start-remote webapp 8080 localhost 3000 public-server.com admin

    # Create SOCKS proxy on port 1080
    $0 start-dynamic proxy 1080 proxy-server.com admin ~/.ssh/id_rsa

    # Stop a tunnel
    $0 stop mysql

    # Monitor all tunnels and auto-restart if they die
    $0 monitor

EOF
}

################################################################################
# Main
################################################################################

main() {
    if [ $# -eq 0 ]; then
        show_help
        exit 1
    fi

    local command="$1"
    shift

    case "$command" in
        start-local)
            if [ $# -lt 6 ]; then
                error "Insufficient arguments for start-local"
                show_help
                exit 1
            fi
            start_local_forward "$@"
            ;;

        start-remote)
            if [ $# -lt 6 ]; then
                error "Insufficient arguments for start-remote"
                show_help
                exit 1
            fi
            start_remote_forward "$@"
            ;;

        start-dynamic)
            if [ $# -lt 4 ]; then
                error "Insufficient arguments for start-dynamic"
                show_help
                exit 1
            fi
            start_dynamic_forward "$@"
            ;;

        stop)
            if [ $# -lt 1 ]; then
                error "Tunnel name required"
                exit 1
            fi
            stop_tunnel "$1"
            ;;

        restart)
            if [ $# -lt 1 ]; then
                error "Tunnel name required"
                exit 1
            fi
            restart_tunnel "$1"
            ;;

        status)
            if [ $# -lt 1 ]; then
                error "Tunnel name required"
                exit 1
            fi
            show_status "$1"
            ;;

        list)
            list_tunnels
            ;;

        monitor)
            monitor_tunnels
            ;;

        help|--help|-h)
            show_help
            ;;

        *)
            error "Unknown command: $command"
            show_help
            exit 1
            ;;
    esac
}

main "$@"
