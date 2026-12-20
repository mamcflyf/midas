#!/bin/bash

set -euo pipefail

readonly MOTD_VERSION="1.3.5"
readonly SCRIPT_NAME="$(basename "$0")"
readonly CONFIG_FILE="/etc/dist-motd.conf"
readonly MOTD_SCRIPT="/etc/update-motd.d/00-dist-motd"
readonly CMD_MOTD="/usr/local/bin/motd"
readonly CMD_SETTINGS="/usr/local/bin/motd-set"
readonly STATE_DIR="/opt/motd"
readonly INSTALL_MARKER="/opt/motd/midas-motd-v2"
readonly LEGACY_MARKER="/opt/motd/custom_motd_installed"
readonly LEGACY_BACKUP="/opt/motd/complete-backup"
readonly APT_GET="/usr/bin/apt-get"
readonly CHMOD="/bin/chmod"
readonly MKDIR="/bin/mkdir"

build_dir=""
publish_tmp=""
cleanup_staging() {
    [[ -z "$publish_tmp" ]] || rm -f -- "$publish_tmp"
    if [[ -n "$build_dir" ]]; then
        rm -f -- "$build_dir/"{config,hook,motd,motd-set,marker}
        rmdir -- "$build_dir"
    fi
}
trap cleanup_staging EXIT

publish_file() {
    local source="$1" destination="$2" mode="$3"
    publish_tmp=$(mktemp -- "${destination%/*}/.midas-motd.XXXXXXXX")
    install -m "$mode" -- "$source" "$publish_tmp"
    mv -fT -- "$publish_tmp" "$destination"
    publish_tmp=""
}

INSTALLER_LANG="ru"
AUTO_INSTALL=false

select_language() {
    echo ""
    echo "Select language / Выберите язык:"
    echo "  1) Русский (ru)"
    echo "  2) English (en)"
    echo ""
    local choice
    if [[ -t 0 ]]; then
        read -r -p "Выбор / Choice [1-2, default 1]: " choice
    else
        read -r -p "Выбор / Choice [1-2, default 1]: " choice < /dev/tty
    fi
    case "${choice}" in
        2) INSTALLER_LANG="en" ;;
        *) INSTALLER_LANG="ru" ;;
    esac
}

load_language_strings() {
    if [[ "${INSTALLER_LANG}" == "en" ]]; then
        L_INSTALL_CANCELLED="Installation cancelled by user"
        L_ROOT_REQUIRED="Script must be run as superuser"
        L_DEBIAN_ONLY="This script is intended for Debian/Ubuntu systems only"
        L_CMD_NOT_FOUND="Command not found or unavailable"
        L_DEPS_START="Installing dependencies..."
        L_DEPS_UPDATE_FAIL="Failed to update package list, continuing installation"
        L_DEPS_INSTALL_FAIL="Failed to install required packages"
        L_CONFIG_START="Creating MOTD configuration..."
        L_CONFIG_FAIL="Failed to create configuration file"
        L_MOTD_SCRIPT_START="Installing MOTD script..."
        L_MOTD_SCRIPT_FAIL="Failed to create executable MOTD script"
        L_SETTINGS_CMD_START="Creating motd-set configuration menu..."
        L_SETTINGS_CMD_FAIL="Failed to create settings command"
        L_MOTD_CMD_START="Creating MOTD launch command..."
        L_MOTD_CMD_FAIL="Failed to create MOTD launch command"
        L_INSTALL_DONE="MIDAS MOTD files installed."
        L_BANNER_TITLE="Custom MOTD installed!"
        L_BANNER_COMMANDS="Available commands:"
        L_BANNER_MOTD="  motd         - Show MOTD"
        L_BANNER_SET="  motd-set     - Settings and management"
        L_BANNER_REMOVE="To remove: motd-set -> Remove"
    else
        L_INSTALL_CANCELLED="Установка отменена пользователем"
        L_ROOT_REQUIRED="Скрипт должен выполняться с правами суперпользователя"
        L_DEBIAN_ONLY="Скрипт предназначен только для систем Debian/Ubuntu"
        L_CMD_NOT_FOUND="Команда не найдена или недоступна"
        L_DEPS_START="Установка зависимостей..."
        L_DEPS_UPDATE_FAIL="Не удалось обновить список пакетов, продолжаем установку"
        L_DEPS_INSTALL_FAIL="Не удалось установить необходимые пакеты"
        L_CONFIG_START="Создание конфигурации MOTD..."
        L_CONFIG_FAIL="Не удалось создать конфигурационный файл"
        L_MOTD_SCRIPT_START="Установка скрипта MOTD..."
        L_MOTD_SCRIPT_FAIL="Не удалось создать исполняемый MOTD скрипт"
        L_SETTINGS_CMD_START="Создание меню конфигурации motd-set..."
        L_SETTINGS_CMD_FAIL="Не удалось создать команду настройки"
        L_MOTD_CMD_START="Создание команды запуска MOTD..."
        L_MOTD_CMD_FAIL="Не удалось создать команду запуска MOTD"
        L_INSTALL_DONE="Файлы MIDAS MOTD установлены."
        L_BANNER_TITLE="Кастомный MOTD установлен!"
        L_BANNER_COMMANDS="Доступные команды:"
        L_BANNER_MOTD="  motd         - Показать MOTD"
        L_BANNER_SET="  motd-set     - Настройки и управление"
        L_BANNER_REMOVE="Для удаления: motd-set -> Удалить"
    fi
}

select_theme() {
    echo ""
    if [[ "${INSTALLER_LANG}" == "en" ]]; then
        echo "Select color theme / Выберите цветовую тему:"
        echo "  1) Dark  (for dark terminal backgrounds)"
        echo "  2) Light (for light terminal backgrounds)"
        echo "  3) Auto  (may not work on some terminals)"
        echo ""
        echo "  Tip: you can change this later in motd-set -> Color Theme"
        echo ""
        local choice
        if [[ -t 0 ]]; then
            read -r -p "Choice [1-3, default 1]: " choice
        else
            read -r -p "Choice [1-3, default 1]: " choice < /dev/tty
        fi
    else
        echo "Выберите цветовую тему / Select color theme:"
        echo "  1) Тёмная  (для тёмного фона терминала)"
        echo "  2) Светлая (для светлого фона терминала)"
        echo "  3) Авто    (автоопределение может не работать в вашем терминале)"
        echo ""
        echo "  Совет: тему можно сменить в motd-set -> Цветовая тема"
        echo ""
        local choice
        if [[ -t 0 ]]; then
            read -r -p "Выбор [1-3, по умолчанию 1]: " choice
        else
            read -r -p "Выбор [1-3, по умолчанию 1]: " choice < /dev/tty
        fi
    fi
    case "${choice}" in
        2) THEME_CHOICE="light" ;;
        3) THEME_CHOICE="auto"  ;;
        *) THEME_CHOICE="dark"  ;;
    esac
}

log_info() {
    echo "[+] $*" >&2
}

log_warn() {
    echo "[!] Warning: $*" >&2
}

log_error() {
    echo "[!] Error: $*" >&2
}

check_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        log_error "${L_ROOT_REQUIRED}"
        exit 1
    fi
}

check_existing_installation() {
    local file response existing=false managed=false
    if [[ -f "$INSTALL_MARKER" ]] || [[ -f "$LEGACY_MARKER" && -d "$LEGACY_BACKUP" ]]; then
        managed=true
    fi
    for file in "$MOTD_SCRIPT" "$CMD_MOTD" "$CMD_SETTINGS" "$CONFIG_FILE" "$INSTALL_MARKER"; do
        if [[ -L "$file" || ( -e "$file" && ! -f "$file" ) ]]; then
            log_error "Refusing to overwrite an unexpected file: $file"
            exit 1
        fi
    done
    for file in "$MOTD_SCRIPT" "$CMD_MOTD" "$CMD_SETTINGS"; do
        if [[ -f "$file" ]]; then
            if ! "$managed"; then
                log_error "File exists without a MIDAS MOTD marker: $file"
                exit 1
            fi
            existing=true
        fi
    done
    if "$existing"; then
        log_warn "Existing MIDAS MOTD installation"
        if "$AUTO_INSTALL"; then
            response=y
        elif [[ -t 0 ]]; then
            read -r -p "Обновить файлы MIDAS MOTD, сохранив настройки? / Update MIDAS MOTD and keep settings? [y/N]: " response
        else
            read -r -p "Update MIDAS MOTD and keep settings? [y/N]: " response </dev/tty
        fi
        case "${response,,}" in
            y|yes|да|д) ;;
            *) log_info "Cancelled"; exit 0 ;;
        esac
    fi
}

validate_system() {
    if [[ ! -f "/etc/debian_version" ]]; then
        log_error "${L_DEBIAN_ONLY}"
        exit 1
    fi
    
    local required_commands=("${APT_GET}" "${CHMOD}")
    for cmd in "${required_commands[@]}"; do
        if [[ ! -x "${cmd}" ]]; then
            log_error "${L_CMD_NOT_FOUND}: ${cmd}"
            exit 1
        fi
    done
}

install_dependencies() {
    local -a packages=()
    command -v uptime >/dev/null 2>&1 || packages+=(procps)
    command -v lsb_release >/dev/null 2>&1 || packages+=(lsb-release)
    [[ -x /usr/bin/whiptail ]] || packages+=(whiptail)
    command -v curl >/dev/null 2>&1 || packages+=(curl)
    command -v lsblk >/dev/null 2>&1 || packages+=(util-linux)
    (( ${#packages[@]} )) || return 0
    log_info "${L_DEPS_START}"
    "${APT_GET}" update -qq || log_warn "${L_DEPS_UPDATE_FAIL}"
    "${APT_GET}" install -y "${packages[@]}" >/dev/null
}

create_config() {
    log_info "${L_CONFIG_START}"
    
    cat > "$build_dir/config" << EOF
MOTDSET_LANG=${INSTALLER_LANG}
COLOR_THEME=${THEME_CHOICE}
SHOW_LOGO=true
SHOW_HOSTING=true

SERVER_LABEL=""
HOSTING_NAME=""
SHOW_CPU=true
SHOW_MEM=true
SHOW_NET=true
SHOW_DOCKER=true
SHOW_DOCKER_STATUS=true
SHOW_DOCKER_RUNNING_LIST=true
SHOW_FIREWALL=true
SHOW_FIREWALL_RULES=true
SHOW_KERNEL_UPDATES=true
SHOW_UPDATES=true
SHOW_SECURITY=false
SHOW_HEALTH=true
SHOW_CONNECTIVITY=true
SHOW_ATTENTION=true
SERVICES_STATUS_ENABLED=false

# Add the required services here to display the status, for example SERVICES=(crowdsec ufw netbird)
SERVICES=()

EOF
    
    "${CHMOD}" 644 "$build_dir/config"
    
    if [[ ! -f "$build_dir/config" ]]; then
        log_error "${L_CONFIG_FAIL}"
        exit 1
    fi
}

create_motd_script() {
    log_info "${L_MOTD_SCRIPT_START}"
    
    
    printf '#!/bin/bash\nreadonly MOTD_VERSION="%s"\n' "$MOTD_VERSION" > "$build_dir/hook"
    cat >> "$build_dir/hook" << 'MOTD_EOF'

if [[ -f "/etc/dist-motd.conf" ]]; then
    source "/etc/dist-motd.conf"
else
    SHOW_LOGO=true
    SHOW_HOSTING=true

    SERVER_LABEL=""
    HOSTING_NAME=""
    SHOW_CPU=true
    SHOW_MEM=true
    SHOW_NET=true
    SHOW_DOCKER=true
    SHOW_DOCKER_STATUS=true
    SHOW_DOCKER_RUNNING_LIST=true
    SHOW_FIREWALL=true
    SHOW_FIREWALL_RULES=true
    SHOW_UPDATES=true
    SHOW_SECURITY=false
    SERVICES_STATUS_ENABLED=false
fi

# Detect terminal background and set color theme
# Override via config: COLOR_THEME=auto|dark|light
_detect_theme() {
    local theme="${COLOR_THEME:-auto}"
    if [[ "${theme}" == "auto" ]]; then
        # Try COLORFGBG: "fg;bg" — bg < 8 means dark
        if [[ -n "${COLORFGBG:-}" ]]; then
            local bg="${COLORFGBG##*;}"
            if [[ "${bg}" =~ ^[0-9]+$ ]] && [[ "${bg}" -gt 8 ]]; then
                theme="light"
            else
                theme="dark"
            fi
        else
            theme="dark"
        fi
    fi
    echo "${theme}"
}

_THEME=$(_detect_theme)

if [[ "${_THEME}" == "light" ]]; then
    COLOR_TITLE="\e[1;34m"
    COLOR_LABEL="\e[38;2;0;90;170m"
    COLOR_VALUE="\e[38;2;30;35;45m"
    COLOR_BAR_EMPTY="\e[38;2;190;195;205m"
    COLOR_SEPARATOR="\e[38;2;150;158;173m"
    COLOR_MUTED="\e[38;2;95;105;120m"
    COLOR_GREEN="\e[38;2;0;125;65m"
    COLOR_RED="\e[38;2;185;25;40m"
    COLOR_YELLOW="\e[38;2;145;95;0m"
    BOLD="\e[1m"
    RESET="\e[0m"
else
    COLOR_TITLE="\e[1;37m"
    COLOR_LABEL="\e[38;2;51;153;255m"
    COLOR_VALUE="\e[38;2;245;245;245m"
    COLOR_BAR_EMPTY="\e[38;2;52;57;71m"
    COLOR_SEPARATOR="\e[38;2;80;88;107m"
    COLOR_MUTED="\e[38;2;160;168;184m"
    COLOR_GREEN="\e[38;2;80;232;144m"
    COLOR_RED="\e[38;2;255;98;98m"
    COLOR_YELLOW="\e[38;2;255;207;85m"
    BOLD="\e[1m"
    RESET="\e[0m"
fi
readonly COLOR_SEPARATOR COLOR_BAR_EMPTY COLOR_MUTED COLOR_TITLE COLOR_LABEL COLOR_VALUE COLOR_GREEN COLOR_RED COLOR_YELLOW BOLD RESET

readonly TOILET="/usr/bin/toilet"
readonly LAST="/usr/bin/last"
readonly LASTLOG="/usr/bin/lastlog"
readonly WHO="/usr/bin/who"
readonly UPTIME="/usr/bin/uptime"
readonly HOSTNAME="/bin/hostname"
readonly LSB_RELEASE="/usr/bin/lsb-release"
readonly IP="/sbin/ip"
readonly UNAME="/bin/uname"
readonly VMSTAT="/usr/bin/vmstat"
readonly FREE="/usr/bin/free"
readonly DF="/bin/df"
readonly CAT="/bin/cat"
readonly AWK="/usr/bin/awk"
readonly CUT="/usr/bin/cut"
readonly HEAD="/usr/bin/head"
readonly TAIL="/usr/bin/tail"
readonly GREP="/bin/grep"
readonly SED="/bin/sed"
readonly DOCKER="/usr/bin/docker"
readonly WC="/usr/bin/wc"
readonly SYSTEMCTL="/bin/systemctl"

# PAM may redirect stdout; query the controlling terminal first.
terminal_columns() {
    local size cols fd
    for fd in /dev/tty /proc/self/fd/0 /proc/self/fd/1 /proc/self/fd/2; do
        size=$( (stty size < "$fd") 2>/dev/null) || continue
        cols=${size##* }
        if [[ "$cols" =~ ^[1-9][0-9]{0,4}$ ]]; then printf '%s' "$cols"; return; fi
    done
    cols=${COLUMNS:-}
    if [[ "$cols" =~ ^[1-9][0-9]{0,4}$ ]]; then printf '%s' "$cols"; return; fi
    # tput without a TTY can return a static terminfo default, not the client width.
    if [[ -t 0 || -t 1 || -t 2 ]]; then
        cols=$(tput cols 2>/dev/null) || cols=""
        if [[ "$cols" =~ ^[1-9][0-9]{0,4}$ ]]; then printf '%s' "$cols"; return; fi
    fi
    printf '64'
}
readonly TERM_COLS=$(terminal_columns)
readonly CONTENT_COLS=$((TERM_COLS > 1 ? TERM_COLS - 1 : 1))

bar() {
    local used=$1
    local total=$2
    local label_extra="${3:-}"
    local width=$((CONTENT_COLS - 22 - 4 - 20))
    local i
    (( width > 30 )) && width=30
    (( width < 10 )) && width=10
    # Preserve the volume text; on very narrow screens move it intact.
    local volume_next=false
    if (( 22 + width + 5 + ${#label_extra} > CONTENT_COLS )); then
        width=$((CONTENT_COLS - 22 - 5 - ${#label_extra}))
        if (( width < 10 )); then
            volume_next=true
            width=$((CONTENT_COLS - 22 - 5))
            (( width > 30 )) && width=30
            (( width < 1 )) && width=1
        fi
    fi
    
    if [[ ! "${used}" =~ ^[0-9]+$ ]] || [[ ! "${total}" =~ ^[0-9]+$ ]] || [[ "${total}" -eq 0 ]]; then
        printf "%-${width}s N/A" ""
        return
    fi
    
    if (( used > total )); then used=$total; fi
    local percent=$((100 * used / total))
    local filled=$((width * used / total))
    if (( used > 0 && filled == 0 )); then filled=1; fi
    local empty=$((width - filled))
    local color percent_color
    
    if [[ "${percent}" -lt 60 ]]; then 
        color="${COLOR_GREEN}"
    elif [[ "${percent}" -lt 80 ]]; then 
        color="${COLOR_YELLOW}"
    else 
        color="${COLOR_RED}"
    fi
    
    percent_color="$color"
    if (( percent < 60 )); then percent_color="$COLOR_VALUE"; fi
    for ((i=0; i<filled; i++)); do printf "${color}█"; done
    for ((i=0; i<empty; i++)); do printf "${COLOR_BAR_EMPTY}░"; done
    printf "${RESET} ${percent_color}%d%%${RESET}" "${percent}"
    if [[ "$volume_next" == true && -n "$label_extra" ]]; then
        if (( 22 + ${#label_extra} <= CONTENT_COLS )); then
            printf '\n%22s' ''
        else
            printf '\n'
        fi
        label_extra=${label_extra# }
    fi
    printf '%b%s%b' "$COLOR_VALUE" "$label_extra" "$RESET"
}

safe_cmd() {
    local cmd_output
    if cmd_output=$("$@" 2>/dev/null); then
        printf '%s' "${cmd_output}"
    else
        printf 'N/A'
    fi
}

# Invalidate APT-derived caches when local package metadata changes.
apt_cache_current() {
    local file="$1" source
    for source in /var/lib/dpkg/status /var/lib/apt/lists \
        /var/lib/apt/periodic/update-success-stamp /var/cache/apt/pkgcache.bin \
        /var/lib/apt/lists/*_InRelease /var/lib/apt/lists/*_Release \
        /var/lib/apt/lists/*_Packages*; do
        [[ -e "$source" ]] || continue
        if [[ "$source" -nt "$file" ]]; then return 1; fi
    done
    return 0
}

cached_value() {
    local key="$1" ttl="$2" dir=/var/cache/midas-motd-runtime file now stamp value tmp
    shift 2
    if (( EUID != 0 )) || ! (umask 077; mkdir -p "$dir") || [[ -L "$dir" || ! -O "$dir" ]] || ! chmod 700 "$dir"; then
        "$@"; return
    fi
    file="$dir/$key"
    now=$(date +%s)
    if [[ -f "$file" && ! -L "$file" ]]; then
        stamp=$(stat -c %Y "$file" 2>/dev/null)
        if [[ "$stamp" =~ ^[0-9]+$ ]] && (( now >= stamp && now-stamp < ttl )); then
            case "$key" in
                updates|kernel-*)
                    if apt_cache_current "$file"; then cat "$file"; return; fi ;;
                *) cat "$file"; return ;;
            esac
        fi
    fi
    value=$("$@") || return 1
    if tmp=$(mktemp "$dir/.tmp.XXXXXX"); then
        if printf '%s\n' "$value" > "$tmp"; then mv -fT "$tmp" "$file"; fi
        rm -f "$tmp"
    fi
    printf '%s' "$value"
}

format_uptime() {
    local seconds
    seconds=$(cat /proc/uptime 2>/dev/null | awk '{print int($1)}')
    if [[ -z "${seconds}" ]]; then
        echo "N/A"
        return
    fi
    local days=$(( seconds / 86400 ))
    local hours=$(( (seconds % 86400) / 3600 ))
    local mins=$(( (seconds % 3600) / 60 ))
    if [[ ${days} -gt 0 ]]; then
        echo "${days} days ${hours}h ${mins}m"
    elif [[ ${hours} -gt 0 ]]; then
        echo "${hours}h ${mins}m"
    else
        echo "${mins}m"
    fi
}

show_logo() {
    if [[ "${SHOW_LOGO}" = "true" ]]; then
        echo -e "${COLOR_TITLE}Message Of The Day by MIDAS MOTD (v${MOTD_VERSION})${RESET}"
        local width=76 line="" i
        (( CONTENT_COLS < width )) && width=$CONTENT_COLS
        for ((i=0; i<width; i++)); do line+="─"; done
        printf '%b%s%b\n' "${COLOR_SEPARATOR}" "$line" "${RESET}"
    fi
}

show_session_info() {
    echo -e "${COLOR_TITLE}• System${RESET}"

    local real_user
    real_user=$(safe_cmd /usr/bin/logname)
    if [[ "${real_user}" = "N/A" || -z "${real_user}" ]]; then
        real_user=$(safe_cmd "${WHO}" | "${AWK}" 'NR==1{print $1}')
    fi
    printf "${COLOR_LABEL}%-22s${COLOR_YELLOW}%s${RESET}\n" "User:" "${real_user:-Unknown}"

    local last_login="" dt ip date_str current_ip current_port
    local -a accepted=()
    read -r current_ip current_port _ <<< "${SSH_CONNECTION:-}"
    current_ip="${current_ip:-${PAM_RHOST:-}}"
    # PAM may run before SSH_CONNECTION or the current wtmp entry exists.
    # Without a session port, skip the newest matching authentication only
    # when it plausibly belongs to this login (recent and matching peer).
    mapfile -t accepted < <(timeout 2s journalctl -u ssh.service -u sshd.service         --no-pager -r -o short-iso --grep='Accepted (password|publickey|keyboard-interactive)' 2>/dev/null         | awk -v user="$real_user" '{for(i=2;i<=NF-4;i++) if($i=="for" && $(i+1)==user && $(i+2)=="from" && $(i+4)=="port") {print $1, $(i+3), $(i+5); if(++n==2) exit; break}}')
    local index=0 epoch now peer_port
    if (( ${#accepted[@]} )); then
        read -r dt ip peer_port <<< "${accepted[0]}"
        epoch=$(date -d "$dt" +%s 2>/dev/null) || epoch=0
        now=$(date +%s)
        if [[ -n "$current_ip" && "$ip" == "$current_ip" && -n "$current_port" && "$peer_port" == "$current_port" ]]; then
            index=1
        elif [[ -z "$current_port" && ( -z "$current_ip" || "$ip" == "$current_ip" ) ]] && (( now >= epoch && now - epoch <= 30 )); then
            index=1
        fi
        if [[ -n "${accepted[index]:-}" ]]; then
            read -r dt ip _ <<< "${accepted[index]}"
            if date_str=$(date -d "$dt" '+%d %b %H:%M' 2>/dev/null); then
                last_login="$date_str from $ip"
            fi
        fi
    fi
    if [[ -z "$last_login" ]] && command -v last >/dev/null 2>&1; then
        # Exclude active sessions: wtmp may not yet contain the current login.
        last_login=$(LC_ALL=C timeout 2s last -w -i -F "$real_user" 2>/dev/null | awk -v user="$real_user" '$1==user && $2 ~ /^pts\// && $0 !~ /still logged in/ && $3 != "" {print $6, $5, substr($7,1,5), "from", $3; exit}')
    fi
    if [[ -n "$last_login" ]]; then
        printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Last login:" "$last_login"
    else
        printf "${COLOR_LABEL}%-22s${COLOR_YELLOW}%s${RESET}\n" "Last login:" "N/A"
    fi

    local uptime_fmt
    uptime_fmt=$(format_uptime)
    printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Uptime:" "${uptime_fmt}"
}

# Compare concrete kernel packages in the same XanMod ABI/branch.
# Only local APT metadata is used; no network requests on login.
show_kernel_version() {
    local running="$1" suffix package release candidate installed latest_inst latest_available
    printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}" "Kernel:" "${running:-Unknown}"
    if [[ "${SHOW_KERNEL_UPDATES:-true}" != true || ! "$running" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9]+)?-(.*xanmod[0-9]+.*)$ ]]; then
        printf '\n'; return
    fi
    local status
    status=$(cached_value "kernel-$running" 900 kernel_status "$running" "${BASH_REMATCH[2]}") || status=""
    case "$status" in
        Reboot) KERNEL_REBOOT=true; printf " ${COLOR_RED}(Reboot)${RESET}" ;;
        Update) printf " ${COLOR_YELLOW}(Update)${RESET}" ;;
        Latest) printf " ${COLOR_GREEN}(Latest)${RESET}" ;;
    esac
    printf '\n'
}

kernel_status() {
    local running="$1" suffix="$2" package release candidate installed latest_inst latest_available
    latest_inst="$running"
    latest_available="$running"
    if ! command -v apt-cache >/dev/null || ! command -v dpkg-query >/dev/null; then
        return 1
    fi
    local packages meta tracked="" meta_installed=false
    while IFS= read -r meta; do
        [[ "$meta" == linux-xanmod* ]] || continue
        [[ $(dpkg-query -W -f='${db:Status-Status}' "$meta" 2>/dev/null) == installed ]] || continue
        # Match the architecture flavor, including LTS/edge if present.
        if [[ "$meta" == *"${suffix%%-xanmod*}"* ]]; then
            tracked+="$(LC_ALL=C apt-cache depends "$meta" 2>/dev/null | awk '/Depends: linux-image-[0-9]/ {print $2}')"$'\n'
            meta_installed=true
        fi
    done < <(dpkg-query -W -f='${Package}\n' 'linux-xanmod*' 2>/dev/null)
    packages=$(dpkg-query -W -f='${Package}\n' 'linux-image-*' 2>/dev/null || true)
    packages+=$'\n'"$tracked"
    while IFS= read -r package; do
        release=${package#linux-image-}
        [[ "$release" == *"-${suffix%%-xanmod*}-xanmod"* && "$release" =~ ^[0-9]+\.[0-9]+\.[0-9]+ ]] || continue
        installed=$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)
        if [[ "$installed" == installed ]] && dpkg --compare-versions "$release" gt "$latest_inst"; then
            latest_inst="$release"
        fi
        [[ "$tracked" == *"$package"$'\n'* ]] || continue
        candidate=$(LC_ALL=C apt-cache policy "$package" 2>/dev/null | awk '/Candidate:/ {print $2; exit}')
        if [[ -n "$candidate" && "$candidate" != '(none)' ]] && dpkg --compare-versions "$release" gt "$latest_available"; then
            latest_available="$release"
        fi
    done <<< "$packages"
    if dpkg --compare-versions "$latest_inst" gt "$running"; then
        printf Reboot
    elif dpkg --compare-versions "$latest_available" gt "$running"; then
        printf Update
    elif [[ "$meta_installed" == true && -n "${tracked//$'\n'/}" ]]; then
        printf Latest
    fi
}

show_os_info() {
    local os_info="Unknown" distro="" version="" codename="" muted
    local ID="" NAME="" VERSION_ID="" VERSION_CODENAME="" PRETTY_NAME="" VERSION="" UBUNTU_CODENAME=""
    if [[ -r /etc/os-release ]]; then
        . /etc/os-release
        os_info="${PRETTY_NAME:-${NAME:-Unknown}}"
    elif [[ -x "$LSB_RELEASE" ]]; then
        os_info=$(safe_cmd "$LSB_RELEASE" -ds)
    fi
    if [[ "$_THEME" == light ]]; then
        muted='\e[38;5;242m'
    else
        muted='\e[38;5;249m'
    fi
    case "$ID" in
        debian)
            distro=Debian; version="$VERSION_ID"
            codename="${VERSION_CODENAME^}"
            ;;
        ubuntu)
            distro=Ubuntu; version="$VERSION_ID"
            [[ "$PRETTY_NAME" == *LTS* ]] && version+=' LTS'
            codename="${VERSION_CODENAME:-$UBUNTU_CODENAME}"
            if [[ "$VERSION" =~ \(([^()]*)\) ]]; then codename="${BASH_REMATCH[1]}"; fi
            codename="${codename^}"
            ;;
    esac
    printf "${COLOR_LABEL}%-22s${RESET}" 'OS:'
    if [[ -n "$distro" && -n "$version" ]]; then
        printf "${COLOR_VALUE}%s %s" "$distro" "$version"
        [[ -z "$codename" ]] || printf " ${muted}(%s)" "$codename"
        printf "${RESET}\n"
    else
        printf "${COLOR_VALUE}%s${RESET}\n" "${os_info:-Unknown}"
    fi
}

show_system_info() {

    
    if [[ -n "${SERVER_LABEL:-}" ]]; then
        printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Server name:" "$SERVER_LABEL"
    fi
    
    show_os_info

    local kernel_version
    kernel_version=$(safe_cmd "${UNAME}" -r)
    show_kernel_version "$kernel_version"

}

is_tunnel_iface() {
    case "${1,,}" in
        warp|warp-*|cloudflarewarp|wgcf|vps-psiphon|psiphon*|wg[0-9]*|tun[0-9]*|tap[0-9]*|tailscale*|docker*|br-*|veth*|lo) return 0 ;;
        *) return 1 ;;
    esac
}
native_interfaces() {
    local family="$1" iface
    while IFS= read -r iface; do
        [[ -n "$iface" ]] && ! is_tunnel_iface "$iface" && printf '%s\n' "$iface"
    done < <(ip -o "-$family" route show table main default 2>/dev/null | awk '{for(i=1;i<NF;i++) if($i=="dev" && !seen[$(i+1)]++) print $(i+1)}')
    return 0
}
iface_addresses() {
    ip -o "-$1" addr show dev "$2" scope global 2>/dev/null |
        awk '$0 !~ / tentative | dadfailed | deprecated / {split($4,a,"/"); if(!seen[a[1]]++) print a[1]}'
}
find_tunnel_iface() {
    local kind="$1" iface
    while IFS= read -r iface; do
        case "$kind:${iface,,}" in
            psiphon:vps-psiphon|psiphon:psiphon*|warp:warp|warp:warp-*|warp:cloudflarewarp|warp:wgcf)
                printf '%s\n' "$iface"; return 0 ;;
        esac
    done < <(ip -o link show 2>/dev/null | awk -F ': ' '{print $2}' | cut -d@ -f1)
    return 1
}

show_network_details() {
    echo -e "\n${COLOR_TITLE}• Network${RESET}"
    if [[ "${SHOW_HOSTING:-true}" == "true" ]]; then show_hosting_info; fi
    local family address count iface
    for family in 4 6; do
        count=0
        printf "${COLOR_LABEL}%-22s${RESET}" "IPv${family}:"
        while IFS= read -r address; do
            [[ -n "$address" ]] || continue
            if [[ "$family" == 4 ]]; then
                case "$address" in
                    10.*|127.*|192.168.*|169.254.*|0.*) continue ;;
                    172.*) [[ "$address" =~ ^172\.(1[6-9]|2[0-9]|3[01])\. ]] && continue ;;
                    100.*) [[ "$address" =~ ^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\. ]] && continue ;;
                esac
            else
                # Only global-unicast IPv6 addresses, never ULA/link-local.
                [[ "${address,,}" =~ ^[23][0-9a-f]{0,3}: ]] || continue
            fi
            (( count == 0 )) || printf "${COLOR_LABEL} | ${RESET}"
            printf "${COLOR_YELLOW}%s${RESET}" "$address"
            count=$((count+1))
        done < <(while IFS= read -r iface; do iface_addresses "$family" "$iface"; done < <({ native_interfaces 4; native_interfaces 6; } | awk '!seen[$0]++') | awk '!seen[$0]++')
        (( count != 0 )) || printf "${COLOR_YELLOW}N/A${RESET}"
        printf '\n'
    done
    show_network_info
}

midas_label() {
    local ru="$1" en="$2"
    if [[ "${MOTDSET_LANG:-ru}" == "ru" ]]; then printf '%s' "$ru"; else printf '%s' "$en"; fi
}

show_hosting_info() {
    local cache="/var/cache/midas-motd-provider"
    local provider="" asn="" name="Unknown"
    if [[ -s "$cache" ]]; then
        provider=$(cat "$cache")
        if [[ "$provider" =~ ^(AS[0-9]+)[[:space:]]+(.+)$ ]]; then
            asn="${BASH_REMATCH[1]}"
            name="${BASH_REMATCH[2]}"
        elif [[ "$provider" =~ ^(.+)[[:space:]]\|[[:space:]](AS[0-9]+)$ ]]; then
            name="${BASH_REMATCH[1]}"
            asn="${BASH_REMATCH[2]}"
        elif [[ "$provider" =~ ^AS[0-9]+$ ]]; then
            asn="$provider"
        elif [[ -n "$provider" ]]; then
            name="$provider"
        fi
    fi
    name="${HOSTING_NAME:-$name}"
    if [[ -n "$asn" ]] && (( 22 + ${#name} + 3 + ${#asn} <= CONTENT_COLS )); then
        printf '%b%-22s%b%s%b | %b%s%b\n' "$COLOR_LABEL" Hosting: "$COLOR_VALUE" "$name" "$COLOR_LABEL" "$COLOR_VALUE" "$asn" "$RESET"
    else
        printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Hosting:" "$name"
        [[ -z "$asn" ]] || printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "ASN:" "$asn"
    fi
}

# Generic virtual CPU names may hide the host model. CPUID is only a hint.
resolve_virtual_cpu() {
    local raw="$1" vendor="$2" family="$3" model="$4" virt="$5"
    local lower="${raw,,}" arch="" brand=""
    case "$lower" in
        ''|unknown|*'virtual cpu'*|*'virtual processor'*|*'virtual machine'*|*'common kvm'*|*'qemu'*|*'kvm processor'*|vm|vm\ *) ;;
        *) return 1 ;;
    esac
    case "$vendor" in
        AuthenticAMD)
            brand=AMD
            case "$family:$model" in
                23:49|23:113) arch='Zen 2' ;;
                25:1|25:33) arch='Zen 3' ;;
                25:17|25:97) arch='Zen 4' ;;
                26:2|26:68) arch='Zen 5' ;;
            esac ;;
        GenuineIntel) brand=Intel ;;
    esac
    if [[ -n "$arch" ]]; then
        printf '%s %s (Estimated)' "$brand" "$arch"
    else
        printf '%sVirtual CPU' "${brand:+$brand }"
        case "$virt" in
            kvm) printf ' (KVM)' ;;
            qemu) printf ' (QEMU)' ;;
            vmware) printf ' (VMware)' ;;
            microsoft) printf ' (Hyper-V)' ;;
            xen) printf ' (Xen)' ;;
        esac
    fi
}

show_cpu_info() {
    if [[ "${SHOW_CPU}" = "true" ]]; then

        
        local cpu_model="" vendor family model virt resolved
        if [[ -f "/proc/cpuinfo" ]]; then
            cpu_model=$(safe_cmd "${GREP}" -m1 "model name" /proc/cpuinfo | "${CUT}" -d ':' -f2 | "${SED}" 's/^ //')
        fi
        local cpu_cores="" vcpu
        if [[ "$cpu_model" =~ ([0-9]+)-Core ]]; then
            cpu_cores="${BASH_REMATCH[1]}-Core"
        fi
        vendor=$(awk -F ': *' '/^vendor_id[[:space:]]*:/ {print $2; exit}' /proc/cpuinfo 2>/dev/null || true)
        family=$(awk -F ': *' '/^cpu family[[:space:]]*:/ {print $2; exit}' /proc/cpuinfo 2>/dev/null || true)
        model=$(awk -F ': *' '/^model[[:space:]]*:/ {print $2; exit}' /proc/cpuinfo 2>/dev/null || true)
        virt=$(systemd-detect-virt --vm 2>/dev/null || true)
        if resolved=$(resolve_virtual_cpu "$cpu_model" "$vendor" "$family" "$model" "$virt"); then
            cpu_model="$resolved"
            cpu_cores=""
        else
            cpu_model=$(printf '%s\n' "$cpu_model" | sed -E 's/\([Rr]\)|\([Tt][Mm]\)|®|™//g; s/[[:space:]]*@.*$//; s/\b[0-9]+-Core\b//g; s/\b(Processor|CPU)\b//g; s/EPYC-([[:alpha:]]+)(-v[0-9]+)?\b/EPYC \1/g; s/[[:space:]]+/ /g; s/^ | $//g')
        fi
        printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}" "Model:" "${cpu_model:-Unknown}"
        if [[ -n "$cpu_cores" ]]; then
            printf " ${COLOR_MUTED}(%s)${RESET}" "$cpu_cores"
        fi
        vcpu=$(nproc 2>/dev/null || true)
        printf " ${COLOR_LABEL}|${RESET} ${COLOR_VALUE}%s vCPU${RESET}\n" "${vcpu:-N/A}"
        
        local cpu_idle cpu_usage
        cpu_usage=$(LC_ALL=C awk 'NR==1 {for(i=2;i<=9;i++) t+=$i; print t, $5+$6}' /proc/stat 2>/dev/null)
        local total_before idle_before total_after idle_after
        read -r total_before idle_before <<< "$cpu_usage"
        sleep 0.2
        read -r total_after idle_after < <(LC_ALL=C awk 'NR==1 {for(i=2;i<=9;i++) t+=$i; print t, $5+$6}' /proc/stat 2>/dev/null)
        cpu_usage=N/A
        if [[ "$total_before" =~ ^[0-9]+$ && "$total_after" =~ ^[0-9]+$ && "$idle_before" =~ ^[0-9]+$ && "$idle_after" =~ ^[0-9]+$ ]] && (( total_after > total_before && idle_after >= idle_before && idle_after-idle_before <= total_after-total_before )); then
            cpu_usage=$((100 * (total_after-total_before-idle_after+idle_before) / (total_after-total_before)))
        fi

        printf "${COLOR_LABEL}%-22s" "Usage:"
        if [[ "${cpu_usage}" != "N/A" ]]; then
            bar "${cpu_usage}" 100
        else
            printf "N/A"
        fi
        echo
        
        local load_1 load_5 load_15 load_value load_color load_ratio i
        local -a load_values load_intervals=(1m 5m 15m)
        printf "${COLOR_LABEL}%-22s${RESET}" "Load average:"
        if read -r load_1 load_5 load_15 _ < /proc/loadavg 2>/dev/null; then
            load_values=("$load_1" "$load_5" "$load_15")
            for i in 0 1 2; do
                load_value="${load_values[i]}"
                load_color="$COLOR_VALUE"
                if [[ "$vcpu" =~ ^[1-9][0-9]*$ && "$load_value" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
                    load_ratio=$(LC_ALL=C awk -v load_value="$load_value" -v cores="$vcpu" 'BEGIN {if (load_value >= cores) print "red"; else if (load_value >= cores * 0.7) print "yellow"; else print "green"}')
                    case "$load_ratio" in
                        red) load_color="$COLOR_RED" ;;
                        yellow) load_color="$COLOR_YELLOW" ;;
                        green) load_color="$COLOR_VALUE" ;;
                    esac
                fi
                if (( i > 0 )); then printf "${COLOR_VALUE} / ${RESET}"; fi
                printf "${load_color}%s${RESET} ${COLOR_MUTED}(%s)${RESET}" "$load_value" "${load_intervals[i]}"
            done
        else
            printf "${COLOR_YELLOW}N/A${RESET}"
        fi
        printf '\n'
    fi
}

show_memory_info() {
    if [[ "${SHOW_MEM}" = "true" ]]; then

        
        if [[ -x "${FREE}" ]]; then
            local mem_total mem_used swap_total swap_used memory_data
            memory_data=$(safe_cmd "${FREE}" -m)
            read -r mem_total mem_used < <(awk '/^Mem:/ {print $2,$3}' <<< "$memory_data")
            read -r swap_total swap_used < <(awk '/^Swap:/ {print $2,$3}' <<< "$memory_data")
            
            printf "${COLOR_LABEL}%-22s" "RAM:"
            if [[ "${mem_total}" =~ ^[0-9]+$ ]] && [[ "${mem_used}" =~ ^[0-9]+$ ]]; then
                local mem_label
                if [[ "${mem_total}" -ge 1024 ]]; then
                    mem_label=$(awk "BEGIN {printf \" (%d MB / %d MB)\", ${mem_used}, ${mem_total}}")
                else
                    mem_label=" (${mem_used} MB / ${mem_total} MB)"
                fi
                bar "${mem_used}" "${mem_total}" "${mem_label}"
            else
                printf "N/A"
            fi
            echo
            printf '%b%-22s' "$COLOR_LABEL" 'Swap:'
            if [[ "$swap_total" =~ ^[0-9]+$ && "$swap_used" =~ ^[0-9]+$ ]]; then
                if (( swap_total == 0 )); then
                    printf '%bDisabled%b' "$COLOR_YELLOW" "$RESET"
                else
                    bar "$swap_used" "$swap_total" " ($swap_used MB / $swap_total MB)"
                fi
            else
                printf '%bN/A%b' "$COLOR_MUTED" "$RESET"
            fi
            echo
        fi
        
        if [[ -x "${DF}" ]]; then
            local disk_used disk_total disk_used_gb disk_total_gb
            disk_used=$(safe_cmd "${DF}" -m / | "${AWK}" 'NR==2{print $3}')
            disk_total=$(safe_cmd "${DF}" -m / | "${AWK}" 'NR==2{print $2}')
            
            printf "${COLOR_LABEL}%-22s" "Disk:"
            if [[ "${disk_used}" =~ ^[0-9]+$ ]] && [[ "${disk_total}" =~ ^[0-9]+$ ]]; then
                local disk_label
                disk_label=$(awk "BEGIN {printf \" (%.1f GB / %.1f GB)\", ${disk_used}/1024, ${disk_total}/1024}")
                bar "${disk_used}" "${disk_total}" "${disk_label}"
            else
                printf "N/A"
            fi
            echo
        fi
    fi
}

show_network_info() {
    if [[ "${SHOW_NET}" = "true" ]] && [[ -x "${IP}" ]]; then
        
        local net_iface
        net_iface=$(native_interfaces 4 | head -n1)
        [[ -n "$net_iface" ]] || net_iface=$(native_interfaces 6 | head -n1)
        
        if [[ -n "${net_iface}" ]] && [[ -f "/sys/class/net/${net_iface}/statistics/rx_bytes" ]]; then
            local rx_bytes tx_bytes
            rx_bytes=$(safe_cmd "${CAT}" "/sys/class/net/${net_iface}/statistics/rx_bytes")
            tx_bytes=$(safe_cmd "${CAT}" "/sys/class/net/${net_iface}/statistics/tx_bytes")
            
            human_readable() {
                local bytes=$1
                local units=('B' 'KB' 'MB' 'GB' 'TB') 
                local unit=0
                
                if [[ ! "${bytes}" =~ ^[0-9]+$ ]]; then
                    echo "N/A"
                    return
                fi
                
                while (( bytes > 1024 && unit < 4 )); do 
                    bytes=$((bytes / 1024))
                    ((unit++))
                done
                echo "${bytes} ${units[$unit]}"
            }
            
            local rx_hr tx_hr
            rx_hr=$(human_readable "${rx_bytes}")
            tx_hr=$(human_readable "${tx_bytes}")
            
            printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Interface:" "${net_iface}"
            if (( 22 + ${#rx_hr} + ${#tx_hr} + 7 <= CONTENT_COLS )); then
                printf '%b%-22s%b↓ %s / ↑ %s%b\n' "$COLOR_LABEL" Traffic: "$COLOR_VALUE" "$rx_hr" "$tx_hr" "$RESET"
            else
                printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Received:" "$rx_hr"
                printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Transmitted:" "$tx_hr"
            fi
        else
            printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Network:" "Interface not found"
        fi
    fi
}

show_firewall_info() {
    if [[ "${SHOW_FIREWALL}" = "true" ]]; then

        
        local ufw_bin="/usr/sbin/ufw"
        if [[ -x "${ufw_bin}" ]]; then
            local status rules_output
            if ! rules_output=$(LC_ALL=C timeout 3s "${ufw_bin}" status 2>/dev/null); then
                printf '\n%b%-22s%b● N/A%b\n' "$COLOR_TITLE" "• Firewall" "$COLOR_YELLOW" "$RESET"; return
            fi
            status=$(awk 'NR==1 {print $2}' <<< "$rules_output")
            
            if [[ "${status}" = "active" ]]; then
                printf '\n%b%-22s%b● %s%b\n' "$COLOR_TITLE" "• Firewall" "$COLOR_GREEN" "$status" "$RESET"
                
                if [[ "${SHOW_FIREWALL_RULES}" = "true" ]]; then
                    local port action source comment family i duplicate
                    local -a ports=() actions=() sources=() comments=() families=()
                    while IFS=$'\x1f' read -r port action source comment family; do
                        [[ -n "$port" ]] || continue
                        duplicate=false
                        for i in "${!ports[@]}"; do
                            if [[ "${ports[i]}" == "$port" && "${actions[i]}" == "$action" && "${sources[i]}" == "$source" && "${comments[i]}" == "$comment" && "${families[i]}" != "$family" && "${families[i]}" != both ]]; then
                                families[i]=both; duplicate=true; break
                            fi
                        done
                        [[ "$duplicate" == true ]] && continue
                        ports+=("$port"); actions+=("$action"); sources+=("$source"); comments+=("$comment"); families+=("$family")
                    done < <(printf '%s\n' "$rules_output" | "$AWK" '
                        function trim(s) { sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s }
                        {
                            line=$0; note=""; pos=index(line," # ")
                            if(pos) {note=trim(substr(line,pos+3)); line=substr(line,1,pos-1)}
                            if (!match(line, /[[:space:]]+(ALLOW|DENY|REJECT|LIMIT)([[:space:]]+(IN|OUT|FWD))?[[:space:]]+/)) next
                            dst=trim(substr(line,1,RSTART-1)); act=trim(substr(line,RSTART,RLENGTH)); src=trim(substr(line,RSTART+RLENGTH)); fam="4"
                            if(dst ~ /\(v6\)/ || src ~ /\(v6\)/ || src ~ /:/ || dst ~ /:/) fam="6"
                            sub(/[[:space:]]*\(v6\)/,"",dst); sub(/[[:space:]]*\(v6\)/,"",src)
                            gsub(/[[:space:]]+/," ",act); sub(/ IN$/,"",act)
                            gsub(/[[:cntrl:]]/,"",note)
                            printf "%s%c%s%c%s%c%s%c%s\n",dst,31,act,31,src,31,note,31,fam
                        }')
                    local port_width=4 comment_width=20 suffix display_action color access stacked=false
                    if (( ${#ports[@]} == 0 )); then
                        printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Rules:" "None"
                    else
                        for i in "${!ports[@]}"; do
                            (( ${#ports[i]} > port_width )) && port_width=${#ports[i]}
                            (( ${#comments[i]} > comment_width )) && comment_width=${#comments[i]}
                        done
                        if (( comment_width + port_width + 4 + 15 > CONTENT_COLS )); then
                            comment_width=7
                            for i in "${!comments[@]}"; do
                                (( ${#comments[i]} > comment_width )) && comment_width=${#comments[i]}
                            done
                        fi
                        if (( comment_width + port_width + 4 + 15 > CONTENT_COLS )); then stacked=true; fi
                        if [[ "$stacked" == false ]]; then
                            printf "${COLOR_LABEL}%-*s  %-*s  %s${RESET}\n" "$comment_width" Service "$port_width" Port Access
                        fi
                        for i in "${!ports[@]}"; do
                            port=${ports[i]}; comment=${comments[i]}; source=${sources[i]}; action=${actions[i]}
                            access=$source; [[ "$source" == Anywhere ]] && access=Any
                            suffix=""
                            if [[ ${families[i]} != both && "$source" != *:* && ! "$source" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+(/[0-9]+)?$ ]]; then
                                suffix=" (IPv${families[i]})"
                            fi
                            color=$COLOR_VALUE; display_action=""
                            case "$action" in
                                ALLOW) ;;
                                DENY*|REJECT*) color=$COLOR_RED; display_action=" $action" ;;
                                *) color=$COLOR_YELLOW; display_action=" $action" ;;
                            esac
                            if [[ "$stacked" == true ]] || (( comment_width + port_width + 4 + ${#access} + ${#suffix} + ${#display_action} > CONTENT_COLS )); then
                                printf '%b%s%b\n' "$COLOR_MUTED" "${comment:-Service}" "$RESET"
                                printf '%b  %s%b\n' "$COLOR_VALUE" "$port" "$RESET"
                                printf '%b  %s%b%b%s%b%b%s%b\n' "$COLOR_VALUE" "$access" "$RESET" "$COLOR_MUTED" "$suffix" "$RESET" "$color" "$display_action" "$RESET"
                            else
                            printf "${COLOR_MUTED}%-*s${RESET}  ${COLOR_VALUE}%-*s${RESET}  ${COLOR_VALUE}%s${RESET}${COLOR_MUTED}%s${RESET}${color}%s${RESET}\n" "$comment_width" "$comment" "$port_width" "$port" "$access" "$suffix" "$display_action"
                            fi
                        done
                    fi
                fi
            else
                printf '\n%b%-22s%b● %s%b\n' "$COLOR_TITLE" "• Firewall" "$COLOR_RED" "${status:-inactive}" "$RESET"
            fi
        else
            printf '\n%b%-22s%b%s%b\n' "$COLOR_TITLE" "• Firewall" "$COLOR_VALUE" "not installed" "$RESET"
        fi
    fi
}

show_docker_info() {
    if [[ "${SHOW_DOCKER}" == "true" ]] && [[ -x "${DOCKER}" ]]; then
        if [[ "${SHOW_DOCKER_STATUS}" != "true" ]] && [[ "${SHOW_DOCKER_RUNNING_LIST}" != "true" ]]; then
            printf '\n%b• Docker%b\n' "$COLOR_TITLE" "$RESET"
            return
        fi

        local runningnamesoutput docker_output name state
        local runningcount=0 totalcount=0
        if ! docker_output=$(timeout 3s "${DOCKER}" ps -a --format '{{.Names}} {{.State}}' 2>/dev/null); then
            printf '\n%b%-22s%bN/A%b\n' "$COLOR_TITLE" "• Docker" "$COLOR_YELLOW" "$RESET"; return
        fi
        runningnamesoutput=""
        while read -r name state; do
            [[ -n "$name" ]] || continue
            ((totalcount+=1))
            [[ "$state" == running ]] || ALERTS+=("Docker: $name ($state)")
            if [[ "$state" == running || "$state" == paused ]]; then
                ((runningcount+=1))
                runningnamesoutput+="${runningnamesoutput:+$'\n'}$name $state"
            fi
        done <<< "$docker_output"

        if [[ "${SHOW_DOCKER_STATUS}" == "true" ]]; then
            printf '\n%b%-22s%b%s / %s%b\n' "$COLOR_TITLE" "• Docker" "$COLOR_VALUE" "$runningcount" "$totalcount" "$RESET"
        else
            printf '\n%b• Docker%b\n' "$COLOR_TITLE" "$RESET"
        fi

        if [[ "${SHOW_DOCKER_RUNNING_LIST}" == "true" ]] && [[ "${runningcount}" -gt 0 ]] && [[ "${runningnamesoutput}" != "N/A" ]]; then
            local width col=0 item_width dot_color
            width=$CONTENT_COLS
            (( width > 76 )) && width=76
            while read -r name state; do
                [[ -n "$name" ]] || continue
                item_width=$(( ${#name} + 2 ))
                if (( col > 0 && col + 2 + item_width > width )); then
                    printf '\n'
                    col=0
                fi
                if (( col > 0 )); then printf '  '; col=$((col + 2)); fi
                dot_color="$COLOR_GREEN"
                [[ "$state" == paused ]] && dot_color="$COLOR_YELLOW"
                printf "${dot_color}●${RESET} ${COLOR_VALUE}%s${RESET}" "$name"
                col=$((col + item_width))
            done <<< "$runningnamesoutput"
            printf '\n'
        fi

    elif [[ "${SHOW_DOCKER}" == "true" ]]; then
        echo -e "\n${COLOR_TITLE}• Docker${RESET}"
        printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Docker:" "not installed"
    fi
}

collect_updates() {
    local output count security=0 check
    output=$(LC_ALL=C timeout 8s apt list --upgradable 2>/dev/null) || return 1
    count=$(awk '/\[upgradable from:/ {n++} END {print n+0}' <<< "$output")
    if [[ -x /usr/lib/update-notifier/apt-check ]]; then
        check=$(timeout 5s /usr/lib/update-notifier/apt-check 2>&1) || check=""
        [[ "$check" =~ ^[0-9]+\;([0-9]+)$ ]] && security="${BASH_REMATCH[1]}"
    fi
    printf '%s %s' "$count" "$security"
}

system_status_line() {
    printf '%b●%b %b%s%b\n' "$1" "$RESET" "$COLOR_VALUE" "$2" "$RESET"
}

show_updates_info() {
    [[ "$SHOW_UPDATES" == true ]] || return 0
    local result updates_count security_count
    if ! command -v apt >/dev/null 2>&1; then
        system_status_line "$COLOR_YELLOW" 'apt not available'
    elif ! result=$(cached_value updates 900 collect_updates); then
        system_status_line "$COLOR_YELLOW" 'Update status unavailable'
    else
        read -r updates_count security_count <<< "$result"
        if [[ ! "$updates_count" =~ ^[0-9]+$ ]]; then
            system_status_line "$COLOR_YELLOW" 'Update status unavailable'
        elif (( updates_count > 0 )); then
            system_status_line "$COLOR_YELLOW" "$updates_count package updates available"
            if [[ "$security_count" =~ ^[0-9]+$ ]] && (( security_count > 0 )); then
                system_status_line "$COLOR_RED" "$security_count security updates available"
            fi
        else
            system_status_line "$COLOR_GREEN" 'System is up to date'
        fi
    fi
}

show_security_info() {
    if [[ "${SHOW_SECURITY}" != "true" ]]; then
        return
    fi

    echo -e "\n${COLOR_TITLE}• Security${RESET}"

    local failed_count failed_last
    failed_count=$(journalctl -u ssh.service -u sshd.service --since "7 days ago" 2>/dev/null \
        | grep -c "Failed password\|Invalid user\|authentication failure" 2>/dev/null || echo "0")
    if [[ ! "${failed_count}" =~ ^[0-9]+$ ]]; then
        failed_count=0
    fi

    if [[ "${failed_count}" -gt 0 ]]; then
        failed_last=$(journalctl -u ssh.service -u sshd.service --since "7 days ago" -o short-iso 2>/dev/null \
            | grep "Failed password\|Invalid user\|authentication failure" \
            | tail -1 \
            | awk '{print $1}' \
            | xargs -I{} date -d "{}" "+%d %b %H:%M" 2>/dev/null || echo "")

        printf "${COLOR_LABEL}%-22s${COLOR_RED}%s${RESET}" "Failed logins (7d):" "${failed_count} attempts"
        if [[ -n "${failed_last}" ]]; then
            printf "${COLOR_VALUE} (last: %s)${RESET}" "${failed_last}"
        fi
        echo
    else
        printf "${COLOR_LABEL}%-22s${COLOR_GREEN}%s${RESET}\n" "Failed logins:" "none since boot"
    fi

    local real_user
    real_user=$(logname 2>/dev/null || echo "")
    if [[ -n "${real_user}" ]]; then
        local home_dir key_count
        home_dir=$(getent passwd "${real_user}" | cut -d: -f6 2>/dev/null || echo "")
        if [[ -f "${home_dir}/.ssh/authorized_keys" ]]; then
            key_count=$(grep -c "^ssh-\|^ecdsa-\|^sk-" "${home_dir}/.ssh/authorized_keys" 2>/dev/null || true); key_count=${key_count:-0}
            printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "Authorized keys:" "${key_count} key(s)"
        fi
    fi
}

show_services_info() {
  source /etc/dist-motd.conf || true

  if [[ "${SERVICES_STATUS_ENABLED,,}" != "true" ]]; then
    return
  fi

  echo -e "\n${COLOR_TITLE}• Services Status${RESET}"

  if [[ ${#SERVICES[@]} -eq 0 ]]; then
    printf "${COLOR_YELLOW}Настройте список сервисов через motd-set.${RESET}\n"
    return
  fi

  for service in "${SERVICES[@]}"; do
    if command -v systemctl >/dev/null 2>&1; then
      local service_state
      service_state=$(timeout 2s systemctl is-active "$service" 2>/dev/null)
      if [[ -z "$service_state" ]]; then
        printf "${COLOR_LABEL}%-22s${COLOR_YELLOW}%s${RESET}\n" "$service:" "N/A"
      elif [[ "$service_state" == active ]]; then
        printf "${COLOR_LABEL}%-22s${COLOR_GREEN}%s${RESET}\n" "$service:" "active"
      elif timeout 2s systemctl is-enabled --quiet "$service"; then
        printf "${COLOR_LABEL}%-22s${COLOR_YELLOW}%s${RESET}\n" "$service:" "inactive"
      else
        printf "${COLOR_LABEL}%-22s${COLOR_RED}%s${RESET}\n" "$service:" "disabled/not installed"
      fi
    else
      printf "${COLOR_LABEL}%-22s${COLOR_VALUE}%s${RESET}\n" "$service:" "systemctl not available"
    fi
  done
}

HEALTH_STEAL=N/A HEALTH_WAIT=N/A HEALTH_DISK=N/A HEALTH_FAILED=N/A HEALTH_OOM=N/A
ALERTS=()
FAILED_UNITS=()
OOM_EVENTS=()
collect_health_sample() {
    local a b da db dev
    a=$(awk 'NR==1 {for(i=2;i<=9;i++) t+=$i; print t,$6,$9}' /proc/stat)
    dev=$(findmnt -n -o MAJ:MIN / 2>/dev/null)
    da=$(awk -v d="$dev" '$1":"$2==d {print $4+$8,$7+$11}' /proc/diskstats)
    sleep 0.2
    b=$(awk 'NR==1 {for(i=2;i<=9;i++) t+=$i; print t,$6,$9}' /proc/stat)
    db=$(awk -v d="$dev" '$1":"$2==d {print $4+$8,$7+$11}' /proc/diskstats)
    read -r HEALTH_STEAL HEALTH_WAIT < <(LC_ALL=C awk -v a="$a" -v b="$b" 'BEGIN {split(a,x);split(b,y); d=y[1]-x[1]; if(d>0 && y[2]>=x[2] && y[3]>=x[3]) printf "%.1f %.1f\n",100*(y[3]-x[3])/d,100*(y[2]-x[2])/d; else print "N/A N/A"}')
    HEALTH_DISK=$(LC_ALL=C awk -v a="$da" -v b="$db" 'BEGIN {split(a,x);split(b,y); if(a!="" && b!="" && y[1]>x[1] && y[2]>=x[2]) printf "%.1f",(y[2]-x[2])/(y[1]-x[1]); else print "N/A"}')
}
health_counts() {
    local out units="" events=""
    if out=$(timeout 2s systemctl --failed --type=service --no-legend --plain --no-pager --full 2>/dev/null); then
        units=$(awk '$1 ~ /\.service$/ {print $1}' <<< "$out")
        HEALTH_FAILED=$(awk 'NF {n++} END {print n+0}' <<< "$units")
    fi
    if (( EUID == 0 )) && out=$(LC_ALL=C timeout 2s journalctl -k -b -q --no-pager -o short 2>/dev/null); then
        events=$(LC_ALL=C awk '
            /Out of memory: Killed process|Memory cgroup out of memory: Killed process/ {
                name=$0; sub(/^.*Killed process [0-9]+ \(/,"",name); sub(/\) total-vm:.*$/,"",name)
                gsub(/[[:cntrl:]]/,"?",name)
                rss=0; found=0
                for(i=1;i<=NF;i++) if($i ~ /^(anon|file|shmem)-rss:[0-9]+kB$/) {v=$i; sub(/^.*:/,"",v); sub(/kB$/,"",v); rss+=v; found++}
                if(found==3) {if(rss>=1048576) mem=sprintf("%.2f GiB",rss/1048576); else mem=sprintf("%.0f MiB",rss/1024)} else mem="RSS N/A"
                printf "O\t%s\t%s | %s %02d %s\n",name,mem,$1,$2,substr($3,1,5)
            }' <<< "$out")
        HEALTH_OOM=$(awk 'NF {n++} END {print n+0}' <<< "$events")
    fi
    printf '%s %s\n' "$HEALTH_FAILED" "$HEALTH_OOM"
    if [[ -n "$units" ]]; then while IFS= read -r unit; do printf 'F\t%s\n' "$unit"; done <<< "$units"; fi
    [[ -z "$events" ]] || printf '%s\n' "$events"
    return 0
}
health_row() {
    local label="$1" val="$2" suffix="$3" threshold="$4" color="$COLOR_GREEN"
    if [[ "$val" == N/A ]]; then color="$COLOR_MUTED"; suffix=""; elif LC_ALL=C awk -v v="$val" -v t="$threshold" 'BEGIN {exit !(v>=t)}'; then color="$COLOR_YELLOW"; fi
    printf '%b%-22s%b%s%s%b\n' "$COLOR_LABEL" "$label" "$color" "$val" "$suffix" "$RESET"
}
show_health() {
    [[ ${SHOW_HEALTH:-true} == true || ${SHOW_ATTENTION:-true} == true ]] || return 0
    collect_health_sample
    local -a health_data=()
    mapfile -t health_data < <(cached_value health-counts-v3 60 health_counts)
    read -r HEALTH_FAILED HEALTH_OOM <<< "${health_data[0]:-N/A N/A}"
    local entry
    FAILED_UNITS=() OOM_EVENTS=()
    for entry in "${health_data[@]:1}"; do
        case "$entry" in
            F$'\t'*) FAILED_UNITS+=("${entry#*$'\t'}") ;;
            O$'\t'*) OOM_EVENTS+=("${entry#*$'\t'}") ;;
        esac
    done
    [[ ${SHOW_HEALTH:-true} == true ]] || return 0

    local steal_color="$COLOR_GREEN" wait_color="$COLOR_GREEN" steal="$HEALTH_STEAL" wait="$HEALTH_WAIT"
    if [[ "$steal" == N/A ]]; then steal_color="$COLOR_MUTED"; else LC_ALL=C awk -v v="$steal" 'BEGIN {exit !(v>=10)}' && steal_color="$COLOR_YELLOW"; steal+='%'; fi
    if [[ "$wait" == N/A ]]; then wait_color="$COLOR_MUTED"; else LC_ALL=C awk -v v="$wait" 'BEGIN {exit !(v>=10)}' && wait_color="$COLOR_YELLOW"; wait+='%'; fi
    printf '%b%-22s%b%s%b / %b%s%b\n' "$COLOR_LABEL" 'Steal / I/O wait:' "$steal_color" "$steal" "$COLOR_VALUE" "$wait_color" "$wait" "$RESET"
    [[ "$HEALTH_DISK" == N/A ]] || health_row 'Disk latency:' "$HEALTH_DISK" ' ms' 20
}
probe_native_family() {
    local family="$1" iface="$2" url
    [[ -n "$iface" ]] || return 1
    if [[ "$family" == 4 ]]; then url=https://1.1.1.1/cdn-cgi/trace
    else url='https://[2606:4700:4700::1111]/cdn-cgi/trace'; fi
    timeout 3s curl -q --noproxy '*' "-$family" --interface "$iface" -fsS --connect-timeout 2 --max-time 3 "$url" >/dev/null 2>&1
}
probe_connectivity() {
    local iface4="$1" iface6="$2" v4 v6 dns p1 p2 p3
    probe_native_family 4 "$iface4" & p1=$!
    probe_native_family 6 "$iface6" & p2=$!
    (timeout 3s getent ahosts example.com >/dev/null 2>&1) & p3=$!
    wait "$p1" && v4=ok || v4=unknown
    wait "$p2" && v6=ok || v6=unknown
    wait "$p3" && dns=ok || dns=unknown
    printf '%s %s %s\n' "$v4" "$v6" "$dns"
}
status_dot() {
    local color="$COLOR_YELLOW"
    case "$2" in ok) color="$COLOR_GREEN";; down) color="$COLOR_RED";; esac
    printf '%b●%b %b%s%b' "$color" "$RESET" "$COLOR_VALUE" "$1" "$RESET"
}
probe_exit_ip() {
    local family="$1" source="$2" proxy="${3:-}" ipaddr
    local -a args=()
    if [[ -n "$proxy" ]]; then args=(--noproxy '' --proxy "socks5h://$proxy")
    elif [[ -n "$source" ]]; then args=(--noproxy '*' --interface "$source")
    else printf 'N/A'; return 0; fi
    ipaddr=$(timeout 5s curl -q "-$family" -fsS --connect-timeout 3 --max-time 5 "${args[@]}" https://api64.ipify.org 2>/dev/null) || ipaddr=""
    if [[ "$family" == 4 && "$ipaddr" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] ||
       [[ "$family" == 6 && "$ipaddr" =~ ^[0-9a-fA-F:]+$ && "$ipaddr" == *:* ]]; then
        printf '%s' "$ipaddr"
    else printf 'N/A'; fi
}
legacy_psiphon_proxy() {
    local proxy
    proxy=$(ss -H -lntp 2>/dev/null | awk '/"psiphon"/ && $4 ~ /:1080$/ {print $4; exit}')
    [[ "$proxy" != 0.0.0.0:1080 ]] || proxy=127.0.0.1:1080
    if [[ -z "$proxy" && -x "$DOCKER" ]] &&
       [[ $(timeout 2s "$DOCKER" inspect -f '{{.State.Running}}' vps-psiphon 2>/dev/null) == true ]]; then
        proxy=172.17.0.1:1080
    fi
    printf '%s' "$proxy"
}
show_connectivity() {
    [[ ${SHOW_CONNECTIVITY:-true} == true ]] || return 0
    local iface4 iface6 v4 v6 dns key warp psi proxy="" name iface source4 source6 value state
    local -a names=() sources4=() sources6=() proxies=() pids=() exits4=() exits6=()
    iface4=$(native_interfaces 4 | head -n1)
    iface6=$(native_interfaces 6 | head -n1)
    key=$(printf '%s|%s' "$iface4" "$iface6" | cksum | awk '{print $1}')
    read -r v4 v6 dns <<< "$(cached_value "connectivity-v2-$key" 300 probe_connectivity "$iface4" "$iface6")"
    [[ -n "$iface4" ]] || v4=down
    [[ -n "$iface6" ]] || v6=down
    printf '%b%-22s%b' "$COLOR_LABEL" 'Internet:' "$RESET"
    status_dot IPv4 "${v4:-unknown}"; printf '  '; status_dot IPv6 "${v6:-unknown}"; printf '  '; status_dot DNS "${dns:-unknown}"; printf '\n'
    warp=$(find_tunnel_iface warp) || warp=""
    psi=$(find_tunnel_iface psiphon) || psi=""
    [[ -n "$psi" ]] || proxy=$(legacy_psiphon_proxy)
    for name in WARP Psiphon; do
        iface="$warp"; [[ "$name" != Psiphon ]] || iface="$psi"
        source4=""; source6=""
        if [[ -n "$iface" ]]; then
            source4=$(iface_addresses 4 "$iface" | head -n1)
            source6=$(iface_addresses 6 "$iface" | head -n1)
            if [[ "$name" == WARP ]]; then
                [[ -z "$source4" ]] || source4="$iface"
                [[ -z "$source6" ]] || source6="$iface"
            fi
        elif [[ "$name" != Psiphon || -z "$proxy" ]]; then continue; fi
        names+=("$name"); sources4+=("$source4"); sources6+=("$source6")
        if [[ "$name" == Psiphon && -z "$iface" ]]; then proxies+=("$proxy"); else proxies+=(""); fi
    done
    (( ${#names[@]} )) || return 0
    local tmp i family src
    tmp=$(mktemp -d) || return 0
    # Probe all tunnel families in parallel. Cache briefly, keyed by source/proxy.
    for i in "${!names[@]}"; do
        for family in 4 6; do
            if [[ "$family" == 4 ]]; then src="${sources4[i]}"; else src="${sources6[i]}"; fi
            local use_proxy="${proxies[i]}"
            [[ "$family" == 4 ]] || use_proxy=""
            key=$(printf '%s|%s|%s|%s' "${names[i]}" "$family" "$src" "$use_proxy" | cksum | awk '{print $1}')
            (cached_value "tunnel-exit-v1-$key" 60 probe_exit_ip "$family" "$src" "$use_proxy" > "$tmp/$i-$family") & pids+=("$!")
        done
    done
    for i in "${pids[@]}"; do wait "$i" || :; done
    printf '%b%-22s%b' "$COLOR_LABEL" 'Tunnels:' "$RESET"
    for i in "${!names[@]}"; do
        exits4[i]=$(cat "$tmp/$i-4" 2>/dev/null); exits6[i]=$(cat "$tmp/$i-6" 2>/dev/null)
        state=down
        [[ "${exits4[i]:-N/A}" == N/A && "${exits6[i]:-N/A}" == N/A ]] || state=ok
        ((i==0)) || printf '  '
        status_dot "${names[i]}" "$state"
    done
    printf '\n'
    for i in "${!names[@]}"; do
        printf '%b%-22s%b%s%b\n' "$COLOR_LABEL" "${names[i]} IPv4:" "$COLOR_VALUE" "${exits4[i]:-N/A}" "$RESET"
        # SOCKS5 legacy mode has no independently verified IPv6 column.
        [[ -z "${proxies[i]}" ]] || continue
        printf '%b%-22s%b%s%b\n' "$COLOR_LABEL" "${names[i]} IPv6:" "$COLOR_VALUE" "${exits6[i]:-N/A}" "$RESET"
    done
    rm -rf -- "$tmp"
}

show_attention() {
    [[ ${SHOW_ATTENTION:-true} == true ]] || return 0
    local disk msg color unit event name detail
    [[ -e /run/reboot-required || ${KERNEL_REBOOT:-false} == true ]] && ALERTS+=("Kernel/system reboot required")
    disk=$(df -P / 2>/dev/null | awk 'NR==2 {gsub(/%/,"",$5);print $5}')
    [[ "$disk" =~ ^[0-9]+$ ]] && (( disk >= 80 )) && { if (( disk >= 95 )); then ALERTS+=("Critical disk usage ($disk%)"); else ALERTS+=("High disk usage ($disk%)"); fi; }
    if [[ "$HEALTH_STEAL" != N/A ]] && LC_ALL=C awk -v v="$HEALTH_STEAL" 'BEGIN {exit !(v>=10)}'; then ALERTS+=("High CPU steal ($HEALTH_STEAL%)"); fi
    [[ "$HEALTH_FAILED" =~ ^[0-9]+$ ]] && (( HEALTH_FAILED > 0 )) && ALERTS+=("Failed services ($HEALTH_FAILED)")
    [[ "$HEALTH_OOM" =~ ^[0-9]+$ ]] && (( HEALTH_OOM > 0 )) && ALERTS+=("OOM kills this boot ($HEALTH_OOM)")
    (( ${#ALERTS[@]} )) || return 0
    for msg in "${ALERTS[@]}"; do
        color="$COLOR_YELLOW"
        case "$msg" in
            'Critical disk usage'*|'Failed services'*|'OOM kills'*|Docker:*) color="$COLOR_RED" ;;
        esac
        system_status_line "$color" "$msg"
        if [[ "$msg" == 'Failed services'* ]]; then
            for unit in "${FAILED_UNITS[@]}"; do
                printf '%b  ├─ %b%s%b\n' "$COLOR_MUTED" "$COLOR_VALUE" "$unit" "$RESET"
            done
            printf '%b  └─ Check: systemctl --failed%b\n' "$COLOR_MUTED" "$RESET"
        elif [[ "$msg" == 'OOM kills'* ]]; then
            for event in "${OOM_EVENTS[@]}"; do
                name=${event%%$'\t'*}; detail=${event#*$'\t'}
                printf '%b  ├─ %b%s %b(%s)%b\n' "$COLOR_MUTED" "$COLOR_VALUE" "$name" "$COLOR_MUTED" "$detail" "$RESET"
            done
            printf "%b  └─ Check: journalctl -k -b | grep 'Killed process'%b\n" "$COLOR_MUTED" "$RESET"
        fi
    done
}

show_system_status() {
    local output
    output=$(show_updates_info; show_attention)
    [[ -n "$output" ]] || return 0
    printf '\n%b• System Status%b\n%s\n' "$COLOR_TITLE" "$RESET" "$output"
}

main() {
    show_logo
    show_session_info
    show_system_info
    show_network_details
    show_connectivity
    if [[ ${SHOW_CPU} == true || ${SHOW_MEM} == true || ${SHOW_HEALTH:-true} == true ]]; then
        printf '\n%b• Resources%b\n' "$COLOR_TITLE" "$RESET"
    fi
    show_cpu_info
    show_memory_info
    show_health
    show_firewall_info
    show_docker_info
    show_security_info
    show_services_info
    show_system_status
    echo
}

if main; then
    exit 0
else
    echo -e "${COLOR_RED}Ошибка при выполнении MOTD скрипта${RESET}" >&2
    exit 1
fi
MOTD_EOF

    "${CHMOD}" 755 "$build_dir/hook"
    
    if [[ ! -x "$build_dir/hook" ]]; then
        log_error "${L_MOTD_SCRIPT_FAIL}"
        exit 1
    fi
}

create_settings_command() {
    log_info "${L_SETTINGS_CMD_START}"
    
    cat > "$build_dir/motd-set" << SETTINGS_EOF
#!/bin/bash
readonly MOTD_VERSION="${MOTD_VERSION}"

readonly CONFIG="/etc/dist-motd.conf"
readonly WHIPTAIL="/usr/bin/whiptail"
readonly INSTALL_MARKER="/opt/motd/midas-motd-v2"

load_motdset_lang() {
    local lang="\${1:-ru}"
    if [[ "\${lang}" == "en" ]]; then
        MS_TITLE="MIDAS MOTD v\${MOTD_VERSION}"
        MS_MENU_PROMPT="Choose action:"
        MS_MENU_CONFIGURE="Configure MOTD display"
        MS_MENU_SERVICES="Configure Services Status"
        MS_MENU_UNINSTALL="Remove MIDAS MOTD"
        MS_MENU_STATUS="Show installation status"
        MS_MENU_EXIT="Exit"
        MS_DISPLAY_TITLE="MOTD Display Settings"
        MS_DISPLAY_PROMPT="Select what to display in MOTD:"
        MS_DISPLAY_LOGO="MOTD header"
        MS_DISPLAY_CPU="CPU load"
        MS_DISPLAY_MEM="Memory and disk"
        MS_DISPLAY_NET="Network traffic"
        MS_DISPLAY_FW="UFW status"
        MS_DISPLAY_FW_RULES="UFW rules"
        MS_DISPLAY_DOCKER="Docker containers (master switch)"
        MS_DISPLAY_DOCKER_STATUS="Running containers count"
        MS_DISPLAY_DOCKER_LIST="Running containers list"
        MS_DISPLAY_SECURITY="Security (failed logins, SSH keys)"
        MS_DISPLAY_KERNEL="Kernel update notifications"
        MS_DISPLAY_UPDATES="Available package updates"
        MS_SAVED="Settings updated!\n\nCheck result with command: motd"
        MS_SERVICES_TITLE="Services Status Settings"
        MS_SERVICES_PROMPT="Choose action:"
        MS_SERVICES_TOGGLE="Enable/Disable display"
        MS_SERVICES_EDIT="Edit services list"
        MS_SERVICES_BACK="Back"
        MS_SERVICES_UPDATED="Services display option updated! Reconnect to apply changes."
        MS_UNINSTALL_TITLE="Confirm removal"
        MS_UNINSTALL_WARN="Remove the MIDAS MOTD commands and login hook? Settings and old backups are kept."
        MS_UNINSTALL_SUCCESS="MIDAS MOTD removed. Settings and old backups were kept."
        MS_UNINSTALL_ERROR="An error occurred during removal!"
        MS_STATUS_TITLE="Installation status"
        MS_STATUS_INSTALLED="Custom MOTD installed"
        MS_STATUS_CONFIG="Configuration file"
        MS_STATUS_SCRIPT_ACTIVE="MOTD script active"
        MS_STATUS_SCRIPT_INACTIVE="MOTD script inactive"
        MS_STATUS_INSTALLED_DATE="Installed"
        MS_STATUS_NOT_INSTALLED="Custom MOTD not installed"
        MS_ERROR_NO_CONFIG="Configuration file not found"
        MS_ERROR_ROOT="Root privileges required.\n\nRun with sudo."
        MS_ERROR_NO_WHIPTAIL="whiptail is not installed"
        MS_LANG_TITLE="Language / Язык"
        MS_LANG_PROMPT="Select interface language:"
        MS_LANG_RU="Russian / Русский"
        MS_LANG_EN="English / Английский"
        MS_LANG_SAVED="Language changed. Restart motd-set to apply."
        MS_THEME_TITLE="Color Theme"
        MS_THEME_PROMPT="Select color theme for MOTD:"
        MS_THEME_AUTO="Auto (detect from terminal)"
        MS_THEME_DARK="Dark (for dark backgrounds)"
        MS_THEME_LIGHT="Light (for light backgrounds)"
        MS_THEME_SAVED="Theme saved. Run 'motd' to check result."
        MS_MENU_THEME="Color Theme"
        MS_MENU_IDENTITY="Server & hosting"
        MS_IDENTITY_TITLE="Server & hosting"
        MS_HOSTNAME="Change Linux hostname"
        MS_SERVER_LABEL="Server display name"
        MS_HOSTING_NAME="Hosting display name"
        MS_HOSTING_REFRESH="Refresh hosting lookup"
        MS_IDENTITY_WARNING="This changes the real hostname. Services using the old name may require reconfiguration. Continue?"

    else
        MS_TITLE="MIDAS MOTD v\${MOTD_VERSION}"
        MS_MENU_PROMPT="Выберите действие:"
        MS_MENU_CONFIGURE="Настроить отображение MOTD"
        MS_MENU_SERVICES="Настроить Services Status"
        MS_MENU_UNINSTALL="Удалить MIDAS MOTD"
        MS_MENU_STATUS="Показать статус установки"
        MS_MENU_EXIT="Выход"
        MS_DISPLAY_TITLE="MOTD Display Settings"
        MS_DISPLAY_PROMPT="Выберите, что отображать в MOTD:"
        MS_DISPLAY_LOGO="Заголовок MOTD"
        MS_DISPLAY_CPU="Загрузка процессора"
        MS_DISPLAY_MEM="Память и диск"
        MS_DISPLAY_NET="Сетевой трафик"
        MS_DISPLAY_FW="Статус UFW"
        MS_DISPLAY_FW_RULES="Правила UFW"
        MS_DISPLAY_DOCKER="Контейнеры Docker (общий выключатель)"
        MS_DISPLAY_DOCKER_STATUS="Количество запущенных контейнеров"
        MS_DISPLAY_DOCKER_LIST="Список запущенных контейнеров"
        MS_DISPLAY_SECURITY="Безопасность (неудачные логины, SSH ключи)"
        MS_DISPLAY_KERNEL="Уведомления об обновлении ядра"
        MS_DISPLAY_UPDATES="Доступные обновления пакетов"
        MS_SAVED="Настройки обновлены!\n\nПроверьте результат командой: motd"
        MS_SERVICES_TITLE="Настройка Services Status"
        MS_SERVICES_PROMPT="Выберите действие:"
        MS_SERVICES_TOGGLE="Включить/Отключить отображение"
        MS_SERVICES_EDIT="Настроить список сервисов"
        MS_SERVICES_BACK="Назад"
        MS_SERVICES_UPDATED="Опция отображения статуса сервисов обновлена! Чтобы изменения вступили в силу, переподключитесь."
        MS_UNINSTALL_TITLE="Подтверждение удаления"
        MS_UNINSTALL_WARN="Удалить команды и сценарий входа MIDAS MOTD? Настройки и старые копии сохранятся."
        MS_UNINSTALL_SUCCESS="MIDAS MOTD удалён. Настройки и старые копии сохранены."
        MS_UNINSTALL_ERROR="Произошла ошибка при удалении!"
        MS_STATUS_TITLE="Статус установки"
        MS_STATUS_INSTALLED="Установлен кастомный MOTD"
        MS_STATUS_CONFIG="Конфигурационный файл"
        MS_STATUS_SCRIPT_ACTIVE="MOTD скрипт активен"
        MS_STATUS_SCRIPT_INACTIVE="MOTD скрипт неактивен"
        MS_STATUS_INSTALLED_DATE="Установлен"
        MS_STATUS_NOT_INSTALLED="Кастомный MOTD не установлен"
        MS_ERROR_NO_CONFIG="Конфигурационный файл не найден"
        MS_ERROR_ROOT="Требуются права суперпользователя.\n\nЗапустите с sudo."
        MS_ERROR_NO_WHIPTAIL="whiptail не установлен"
        MS_LANG_TITLE="Language / Язык"
        MS_LANG_PROMPT="Выберите язык интерфейса:"
        MS_LANG_RU="Russian / Русский"
        MS_LANG_EN="English / Английский"
        MS_LANG_SAVED="Язык изменён. Перезапустите motd-set для применения."
        MS_THEME_TITLE="Цветовая тема"
        MS_THEME_PROMPT="Выберите цветовую тему для MOTD:"
        MS_THEME_AUTO="Авто (определять по терминалу)"
        MS_THEME_DARK="Тёмная (для тёмного фона)"
        MS_THEME_LIGHT="Светлая (для светлого фона)"
        MS_THEME_SAVED="Тема сохранена. Запустите 'motd' для проверки."
        MS_MENU_THEME="Цветовая тема"
        MS_MENU_IDENTITY="Сервер и хостер"
        MS_IDENTITY_TITLE="Сервер и хостер"
        MS_HOSTNAME="Изменить hostname Linux"
        MS_SERVER_LABEL="Отображаемое имя сервера"
        MS_HOSTING_NAME="Название хостера"
        MS_HOSTING_REFRESH="Обновить определение хостера"
        MS_IDENTITY_WARNING="Будет изменено настоящее имя Linux. Сервисы, использующие старое имя, могут потребовать настройки. Продолжить?"

    fi
}

_MOTDSET_LANG="\$(grep '^MOTDSET_LANG=' "\${CONFIG}" 2>/dev/null | cut -d= -f2 | tr -d '\"' || echo 'ru')"
[[ -z "\${_MOTDSET_LANG}" ]] && _MOTDSET_LANG="ru"
load_motdset_lang "\${_MOTDSET_LANG}"

reload_midas_ssh() {
    if systemctl is-active --quiet ssh.service; then
        systemctl reload ssh.service
    elif systemctl is-active --quiet sshd.service; then
        systemctl reload sshd.service
    else
        return 0
    fi
}

restore_login_defaults() {
    local backup=/opt/motd/login-defaults
    local dropin=/etc/ssh/sshd_config.d/00-midas-motd.conf
    [[ -d "\$backup" ]] || return 0
    if [[ -f "\$backup/ssh-owned" ]]; then
        if [[ -e "\$dropin" ]]; then
            cmp -s "\$dropin" "\$backup/ssh-owned" || { echo "SSH drop-in was modified; refusing to remove it" >&2; return 1; }
            rm -f -- "\$dropin" || return 1
        fi
        if ! /usr/sbin/sshd -t || ! reload_midas_ssh; then
            cp -a -- "\$backup/ssh-owned" "\$dropin"
            return 1
        fi
    fi
    if [[ -f "\$backup/motd" && -f /etc/motd && ! -s /etc/motd && ! -L /etc/motd ]]; then
        cp -a -- "\$backup/motd" /etc/motd || return 1
    fi
    if [[ -f "\$backup/uname-mode" && -f /etc/update-motd.d/10-uname && ! -L /etc/update-motd.d/10-uname ]]; then
        chmod "\$(cat "\$backup/uname-mode")" /etc/update-motd.d/10-uname || return 1
    fi
    local legacy=/etc/profile.d/99-intezio-motd.sh
    if [[ -e "\$backup/99-intezio-motd.sh" || -L "\$backup/99-intezio-motd.sh" ]]; then
        if [[ -e "\$legacy" || -L "\$legacy" ]]; then
            echo "Intezio script already exists; backup retained" >&2
            return 1
        fi
        mv -T -- "\$backup/99-intezio-motd.sh" "\$legacy" || return 1
    fi
    rm -rf -- "\$backup"
}

uninstall_custom_motd() {
    [[ -f "\${INSTALL_MARKER}" ]] || return 1
    restore_login_defaults || return 1
    # Keep settings and any backup from the old installer.
    /bin/rm -f -- /etc/update-motd.d/00-dist-motd /usr/local/bin/motd /usr/local/bin/motd-set || return 1
    /bin/rm -f -- "\${INSTALL_MARKER}"
}

check_setting() {
    local setting="\$1"
    if [[ "\$setting" =~ ^(SHOW_KERNEL_UPDATES|SHOW_HEALTH|SHOW_CONNECTIVITY|SHOW_ATTENTION)$ ]] && ! grep -q "^\${setting}=" "\$CONFIG"; then
        echo ON; return
    fi
    if /bin/grep -q "\${setting}=true" "\${CONFIG}" 2>/dev/null; then
        echo "ON"
    else
        echo "OFF"
    fi
}

change_theme() {
    local current_theme="\$(grep '^COLOR_THEME=' "\${CONFIG}" 2>/dev/null | cut -d= -f2 | tr -d '"' || echo 'auto')"
    [[ -z "\${current_theme}" ]] && current_theme="auto"

    local new_theme
    new_theme=\$("\${WHIPTAIL}" --title "\${MS_THEME_TITLE}" --menu "\${MS_THEME_PROMPT}" 11 55 3 \
        "auto"  "\${MS_THEME_AUTO}" \
        "dark"  "\${MS_THEME_DARK}" \
        "light" "\${MS_THEME_LIGHT}" \
        3>&1 1>&2 2>&3) || return

    if /bin/grep -q '^COLOR_THEME=' "\${CONFIG}"; then
        /bin/sed -i "s|^COLOR_THEME=.*|COLOR_THEME=\${new_theme}|" "\${CONFIG}"
    else
        echo "COLOR_THEME=\${new_theme}" >> "\${CONFIG}"
    fi

    "\${WHIPTAIL}" --title "\${MS_THEME_TITLE}" --msgbox "\${MS_THEME_SAVED}" 8 50
}

change_language() {
    local current_lang="\$(grep '^MOTDSET_LANG=' "\${CONFIG}" 2>/dev/null | cut -d= -f2 | tr -d '\"' || echo 'ru')"
    [[ -z "\${current_lang}" ]] && current_lang="ru"

    local new_lang
    new_lang=\$("\${WHIPTAIL}" --title "\${MS_LANG_TITLE}" --menu "\${MS_LANG_PROMPT}" 10 50 2 \
        "ru" "\${MS_LANG_RU}" \
        "en" "\${MS_LANG_EN}" \
        3>&1 1>&2 2>&3) || return

    if /bin/grep -q '^MOTDSET_LANG=' "\${CONFIG}"; then
        /bin/sed -i "s|^MOTDSET_LANG=.*|MOTDSET_LANG=\${new_lang}|" "\${CONFIG}"
    else
        echo "MOTDSET_LANG=\${new_lang}" >> "\${CONFIG}"
    fi

    load_motdset_lang "\${new_lang}"
    "\${WHIPTAIL}" --title "\${MS_LANG_TITLE}" --msgbox "\${MS_LANG_SAVED}" 8 50
}


midas_set_config() {
    local key="\$1" value="\$2" encoded
    encoded=\$(printf '%q' "\$value")
    if grep -q "^\${key}=" "\$CONFIG"; then
        sed -i "s|^\${key}=.*|\${key}=\${encoded}|" "\$CONFIG"
    else
        printf '%s=%s\n' "\$key" "\$encoded" >> "\$CONFIG"
    fi
}

midas_rename_hostname() {
    local old new old_static tmp cfg
    old=\$(hostname)
    new=\$(whiptail --title "\${MS_HOSTNAME}" --inputbox \
        "Current: \$old\nNew hostname (a-z, 0-9, hyphen):" 11 68 "\$old" 3>&1 1>&2 2>&3) || return
    [[ "\$new" == "\$old" ]] && return
    if [[ ! "\$new" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]]; then
        whiptail --msgbox "Invalid hostname" 8 55; return
    fi
    whiptail --yesno "\${MS_IDENTITY_WARNING}\n\$old → \$new" 12 72 || return
    mkdir -p /var/backups/midas-motd
    local backup="/var/backups/midas-motd/hostname-\$(date +%Y%m%d-%H%M%S)"
    mkdir -p "\$backup"
    cp -a /etc/hostname "\$backup/" 2>/dev/null || true
    cp -a /etc/hosts "\$backup/" 2>/dev/null || true
    if [[ -e /etc/cloud/cloud.cfg.d/99-zz-midas-hostname.cfg ]]; then
        cp -a /etc/cloud/cloud.cfg.d/99-zz-midas-hostname.cfg "\$backup/cloud.cfg" || true
    fi
    if ! hostnamectl set-hostname "\$new"; then
        whiptail --msgbox "hostnamectl failed" 8 55; return
    fi
    if [[ -f /etc/hosts ]]; then
        tmp=\$(mktemp)
        # Replace exact old hostname tokens, retaining all IPs and aliases.
        awk -v old="\$old" -v new="\$new" '{
          if (\$1 !~ /^#/) for(i=2;i<=NF;i++) if(\$i==old) \$i=new
          print
        }' /etc/hosts > "\$tmp"
        cat "\$tmp" > /etc/hosts
        rm -f "\$tmp"
    fi
    if [[ -d /etc/cloud/cloud.cfg.d ]]; then
        printf 'preserve_hostname: true\n' > /etc/cloud/cloud.cfg.d/99-zz-midas-hostname.cfg
    fi
    if [[ "\$(hostname)" != "\$new" ]]; then
        hostnamectl set-hostname "\$old" || true
        [[ ! -f "\$backup/hosts" ]] || cp -a "\$backup/hosts" /etc/hosts
        [[ ! -f "\$backup/hostname" ]] || cp -a "\$backup/hostname" /etc/hostname
        whiptail --msgbox "Hostname verification failed; rollback attempted" 9 65
        return
    fi
    whiptail --msgbox "Hostname: \$new\nReopen your SSH session to update the shell prompt." 9 68
}

configure_identity() {
    local choice val
    while true; do
        choice=\$(whiptail --title "\${MS_IDENTITY_TITLE}" --menu \
            "\${MS_MENU_PROMPT}" 18 75 8 \
            "1" "\${MS_HOSTNAME}" \
            "2" "\${MS_SERVER_LABEL}" \
            "3" "\${MS_HOSTING_NAME}" \
            "4" "\${MS_HOSTING_REFRESH}" \
            "0" "\${MS_MENU_EXIT}" 3>&1 1>&2 2>&3) || break
        case "\$choice" in
            1) midas_rename_hostname ;;
            2) val=\$(whiptail --inputbox "\${MS_SERVER_LABEL} (empty = hostname)" 10 70 \
                "" 3>&1 1>&2 2>&3) || continue
               midas_set_config SERVER_LABEL "\$val" ;;
            3) val=\$(whiptail --inputbox "\${MS_HOSTING_NAME} (empty = automatic)" 10 70 \
                "" 3>&1 1>&2 2>&3) || continue
               midas_set_config HOSTING_NAME "\$val" ;;
            4) if command -v curl >/dev/null 2>&1; then
                   val=\$(curl -4 -fsS --connect-timeout 2 --max-time 4 https://ipinfo.io/org 2>/dev/null | head -c 120 || true)
                   [[ -z "\$val" ]] || printf '%s\n' "\$val" > /var/cache/midas-motd-provider
               fi
               whiptail --msgbox "\${val:-Unknown}" 9 65 ;;
            0) break ;;
        esac
    done
}

show_main_menu() {
    while true; do
        CHOICE=\$("\${WHIPTAIL}" --title "\${MS_TITLE}" --menu \
        "\${MS_MENU_PROMPT}" 19 70 8 \
        "1" "\${MS_MENU_CONFIGURE}" \
        "2" "\${MS_MENU_SERVICES}" \
        "3" "\${MS_MENU_UNINSTALL}" \
        "4" "\${MS_MENU_STATUS}" \
        "5" "\${MS_MENU_THEME}" \
        "6" "Language / Язык" \
        "7" "\${MS_MENU_IDENTITY}" \
        "8" "\${MS_MENU_EXIT}" \
        3>&1 1>&2 2>&3)
        
        case \$CHOICE in
            1) configure_motd_display ;;
            2) manage_services_status_menu ;;
            3) confirm_uninstall ;;
            4) show_installation_status ;;
            5) change_theme ;;
            6) change_language ;;
            7) configure_identity ;;
            8) exit 0 ;;
            *) exit 0 ;;
        esac
    done
}

configure_motd_display() {
    if [[ ! -f "\${CONFIG}" ]]; then
        "\${WHIPTAIL}" --title "Error" --msgbox "\${MS_ERROR_NO_CONFIG}: \${CONFIG}" 8 60
        return
    fi
    
    CHOICES=\$("\${WHIPTAIL}" --title "\${MS_DISPLAY_TITLE}" --checklist \
    "\${MS_DISPLAY_PROMPT}" 24 80 16 \
    "SHOW_LOGO"               "\${MS_DISPLAY_LOGO}"          "\$(check_setting 'SHOW_LOGO')" \
    "SHOW_HOSTING"            "Хостер / Hosting"           "\$(check_setting 'SHOW_HOSTING')" \
    "SHOW_CPU"                "\${MS_DISPLAY_CPU}"           "\$(check_setting 'SHOW_CPU')" \
    "SHOW_MEM"                "\${MS_DISPLAY_MEM}"           "\$(check_setting 'SHOW_MEM')" \
    "SHOW_NET"                "\${MS_DISPLAY_NET}"           "\$(check_setting 'SHOW_NET')" \
    "SHOW_FIREWALL"           "\${MS_DISPLAY_FW}"            "\$(check_setting 'SHOW_FIREWALL')" \
    "SHOW_FIREWALL_RULES"     "\${MS_DISPLAY_FW_RULES}"      "\$(check_setting 'SHOW_FIREWALL_RULES')" \
    "SHOW_DOCKER"             "\${MS_DISPLAY_DOCKER}"        "\$(check_setting 'SHOW_DOCKER')" \
    "SHOW_DOCKER_STATUS"      "\${MS_DISPLAY_DOCKER_STATUS}" "\$(check_setting 'SHOW_DOCKER_STATUS')" \
    "SHOW_DOCKER_RUNNING_LIST" "\${MS_DISPLAY_DOCKER_LIST}"  "\$(check_setting 'SHOW_DOCKER_RUNNING_LIST')" \
    "SHOW_SECURITY"           "\${MS_DISPLAY_SECURITY}"      "\$(check_setting 'SHOW_SECURITY')" \
    "SHOW_KERNEL_UPDATES"     "\${MS_DISPLAY_KERNEL}"        "\$(check_setting 'SHOW_KERNEL_UPDATES')" \
    "SHOW_HEALTH" "Состояние / Health" "\$(check_setting 'SHOW_HEALTH')" \
    "SHOW_CONNECTIVITY" "Связь / Connectivity" "\$(check_setting 'SHOW_CONNECTIVITY')" \
    "SHOW_ATTENTION" "Предупреждения / Alerts" "\$(check_setting 'SHOW_ATTENTION')" \
    "SHOW_UPDATES"            "\${MS_DISPLAY_UPDATES}"       "\$(check_setting 'SHOW_UPDATES')" \
    3>&1 1>&2 2>&3)
    
    if [[ \$? -eq 0 ]]; then
        local VARIABLES=(
            "SHOW_LOGO" "SHOW_HOSTING" "SHOW_CPU" "SHOW_MEM" "SHOW_NET"
            "SHOW_FIREWALL" "SHOW_FIREWALL_RULES"
            "SHOW_DOCKER" "SHOW_DOCKER_STATUS" "SHOW_DOCKER_RUNNING_LIST"
            "SHOW_SECURITY" "SHOW_UPDATES" "SHOW_KERNEL_UPDATES" "SHOW_HEALTH" "SHOW_CONNECTIVITY" "SHOW_ATTENTION"
        )
        
        for var in "\${VARIABLES[@]}"; do
            if ! grep -q "^\${var}=" "\${CONFIG}"; then
                printf '%s=false\\n' "\$var" >> "\${CONFIG}"
            fi
            if printf '%s\\n' "\${CHOICES}" | tr ' ' '\\n' | tr -d '"' | /bin/grep -Fxq "\${var}"; then
                /bin/sed -i "s/^\${var}=.*/\${var}=true/" "\${CONFIG}"
            else
                /bin/sed -i "s/^\${var}=.*/\${var}=false/" "\${CONFIG}"
            fi
        done

        if ! /bin/grep -q "^SHOW_SECURITY=" "\${CONFIG}"; then
            if echo "\${CHOICES}" | /bin/grep -q "SHOW_SECURITY"; then
                echo "SHOW_SECURITY=true" >> "\${CONFIG}"
            else
                echo "SHOW_SECURITY=false" >> "\${CONFIG}"
            fi
        fi
        
        "\${WHIPTAIL}" --title "OK" --msgbox "\${MS_SAVED}" 10 50
    fi
}

manage_services_status_menu() {
  while true; do
    CHOICE=\$(whiptail --title "\${MS_SERVICES_TITLE}" --menu "\${MS_SERVICES_PROMPT}" 12 55 3 \
      "1" "\${MS_SERVICES_TOGGLE}" \
      "2" "\${MS_SERVICES_EDIT}" \
      "0" "\${MS_SERVICES_BACK}" 3>&1 1>&2 2>&3)

    exitstatus=\$?
    if [ \$exitstatus != 0 ]; then
      break
    fi

    case "\$CHOICE" in
      "1") toggle_services_status ;;
      "2") edit_services_list ;;
      "0") break ;;
    esac
  done
}

toggle_services_status() {
  source "\$CONFIG" || true

  if [[ "\$SERVICES_STATUS_ENABLED" == "true" ]]; then
    sed -i 's/^SERVICES_STATUS_ENABLED=true/SERVICES_STATUS_ENABLED=false/' "\$CONFIG"
  else
    if ! grep -q '^SERVICES_STATUS_ENABLED=' "\$CONFIG"; then
      echo 'SERVICES_STATUS_ENABLED=true' >> "\$CONFIG"
    else
      sed -i 's/^SERVICES_STATUS_ENABLED=.*/SERVICES_STATUS_ENABLED=true/' "\$CONFIG"
    fi
  fi

  whiptail --msgbox "\${MS_SERVICES_UPDATED}" 8 70
}

edit_services_list() {
  local config_file="/etc/dist-motd.conf"

  if [ ! -f "\$config_file" ]; then
    echo 'SERVICES=()' > "\$config_file"
  fi

  nano "\$config_file"
}

confirm_uninstall() {
    "\${WHIPTAIL}" --title "\${MS_UNINSTALL_TITLE}" --yesno "\${MS_UNINSTALL_WARN}" 12 70 || return 0
    if uninstall_custom_motd; then
        "\${WHIPTAIL}" --title "OK" --msgbox "\${MS_UNINSTALL_SUCCESS}" 10 54
        exit 0
    fi
    "\${WHIPTAIL}" --title "Error" --msgbox "\${MS_UNINSTALL_ERROR}" 10 54
}

show_installation_status() {
    local status_info=""
    
    if [[ -f "\${INSTALL_MARKER}" ]]; then
        status_info+="✓ \${MS_STATUS_INSTALLED}\n"
        
        if [[ -f "\${CONFIG}" ]]; then
            status_info+="✓ \${MS_STATUS_CONFIG}: \${CONFIG}\n"
        else
            status_info+="✗ \${MS_STATUS_CONFIG} not found\n"
        fi
        
        if [[ -x "/etc/update-motd.d/00-dist-motd" ]]; then
            status_info+="✓ \${MS_STATUS_SCRIPT_ACTIVE}\n"
        else
            status_info+="✗ \${MS_STATUS_SCRIPT_INACTIVE}\n"
        fi
        
        if [[ -f "\${INSTALL_MARKER}" ]]; then
            local install_date
            install_date=\$(cat "\${INSTALL_MARKER}")
            status_info+="📅 \${MS_STATUS_INSTALLED_DATE}: \${install_date}\n"
        fi
        
    else
        status_info+="✗ \${MS_STATUS_NOT_INSTALLED}\n"
    fi
    
    "\${WHIPTAIL}" --title "\${MS_STATUS_TITLE}" --msgbox "\${status_info}" 15 70
}

if [[ "\${EUID}" -ne 0 ]]; then
    "\${WHIPTAIL}" --title "Error" --msgbox "\${MS_ERROR_ROOT}" 8 50
    exit 1
fi

if [[ ! -x "\${WHIPTAIL}" ]]; then
    echo "\${MS_ERROR_NO_WHIPTAIL}" >&2
    exit 1
fi

show_main_menu
SETTINGS_EOF

    "${CHMOD}" 755 "$build_dir/motd-set"
    
    if [[ ! -x "$build_dir/motd-set" ]]; then
        log_error "${L_SETTINGS_CMD_FAIL}"
        exit 1
    fi
}

create_motd_command() {
    log_info "${L_MOTD_CMD_START}"
    
    cat > "$build_dir/motd" << 'CMD_EOF'
#!/bin/bash

readonly MOTD_SCRIPT="/etc/update-motd.d/00-dist-motd"

if [[ -x "${MOTD_SCRIPT}" ]]; then
    "${MOTD_SCRIPT}"
else
    echo "MOTD скрипт не найден или недоступен" >&2
    exit 1
fi
CMD_EOF

    "${CHMOD}" 755 "$build_dir/motd"
    
    if [[ ! -x "$build_dir/motd" ]]; then
        log_error "${L_MOTD_CMD_FAIL}"
        exit 1
    fi
}

reload_midas_ssh() {
    if systemctl is-active --quiet ssh.service; then
        systemctl reload ssh.service
    elif systemctl is-active --quiet sshd.service; then
        systemctl reload sshd.service
    else
        return 0
    fi
}

configure_login_defaults() {
    local backup=/opt/motd/login-defaults
    local dropin=/etc/ssh/sshd_config.d/00-midas-motd.conf
    install -d -m 0700 -- "$backup"
    local legacy=/etc/profile.d/99-intezio-motd.sh
    if [[ -e "$legacy" || -L "$legacy" ]]; then
        if [[ -e "$backup/99-intezio-motd.sh" || -L "$backup/99-intezio-motd.sh" ]]; then
            log_warn "Intezio backup already exists; leaving current script unchanged: $legacy"
        elif mv -T -- "$legacy" "$backup/99-intezio-motd.sh"; then
            log_info "Legacy Intezio MOTD disabled and backed up"
        else
            log_warn "Could not disable legacy Intezio MOTD: $legacy"
        fi
    fi
    if [[ -f /etc/motd && ! -L /etc/motd ]]; then
        [[ -f "$backup/motd" ]] || cp -a -- /etc/motd "$backup/motd"
        truncate -s 0 /etc/motd
    fi
    if [[ -f /etc/update-motd.d/10-uname && ! -L /etc/update-motd.d/10-uname ]]; then
        [[ -f "$backup/uname-mode" ]] || stat -c '%a' /etc/update-motd.d/10-uname > "$backup/uname-mode"
        chmod a-x /etc/update-motd.d/10-uname
    fi
    [[ -x /usr/sbin/sshd ]] || return 0
    if ! /usr/sbin/sshd -t; then
        log_warn "SSH configuration invalid; leaving SSH unchanged"
        return 0
    fi
    if /usr/sbin/sshd -T | grep -Fx 'printlastlog no' >/dev/null; then
        return 0
    fi
    if [[ -e "$dropin" || -L "$dropin" ]]; then
        log_warn "Existing SSH drop-in; leaving SSH unchanged: $dropin"
        return 0
    fi
    mkdir -p -- /etc/ssh/sshd_config.d
    printf 'PrintLastLog no\n' > "$backup/ssh-owned"
    install -m 0644 -- "$backup/ssh-owned" "$dropin"
    if ! /usr/sbin/sshd -t || ! /usr/sbin/sshd -T | grep -Fx 'printlastlog no' >/dev/null || ! reload_midas_ssh; then
        rm -f -- "$dropin" "$backup/ssh-owned"
        reload_midas_ssh || true
        log_warn "Could not disable SSH Last login; SSH change rolled back"
    fi
}

main() {
    case "${1:-}" in
        --auto) AUTO_INSTALL=true ;;
        "") ;;
        *) printf 'Usage: %s [--auto]\n' "$SCRIPT_NAME" >&2; exit 2 ;;
    esac
    if (( $# > 1 )); then exit 2; fi
    check_root
    validate_system
    if "$AUTO_INSTALL"; then
        INSTALLER_LANG=ru
        THEME_CHOICE=auto
    else
        select_language
    fi
    load_language_strings
    if ! "$AUTO_INSTALL"; then select_theme; fi
    check_existing_installation

    install_dependencies
    build_dir=$(mktemp -d)
    if [[ ! -f "$CONFIG_FILE" ]]; then create_config; fi
    create_motd_script
    create_settings_command
    create_motd_command

    bash -n "$build_dir/hook"
    bash -n "$build_dir/motd-set"
    bash -n "$build_dir/motd"
    if [[ -f "$build_dir/config" ]]; then bash -n "$build_dir/config"; fi

    "${MKDIR}" -p -- /etc/update-motd.d /usr/local/bin "$STATE_DIR"
    # Record ownership before publishing, so a partially interrupted first
    # installation can be retried without treating its files as unmanaged.
    if [[ ! -f "$INSTALL_MARKER" ]]; then
        date > "$build_dir/marker"
        publish_file "$build_dir/marker" "$INSTALL_MARKER" 0644
    fi
    if [[ -f "$build_dir/config" ]]; then
        publish_file "$build_dir/config" "$CONFIG_FILE" 0644
    fi
    # Replace the legacy menu before either of the executables it manages.
    publish_file "$build_dir/motd-set" "$CMD_SETTINGS" 0755
    publish_file "$build_dir/hook" "$MOTD_SCRIPT" 0755
    publish_file "$build_dir/motd" "$CMD_MOTD" 0755

    configure_login_defaults

    log_info "${L_INSTALL_DONE} (v${MOTD_VERSION})"
    printf '%s\n' "${L_BANNER_MOTD}" "${L_BANNER_SET}" "${L_BANNER_REMOVE}"
    # Refresh the terminal only after a successful installation/update.
    if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != dumb ]]; then
        clear 2>/dev/null || printf '\033[2J\033[H'
        "$CMD_MOTD" || log_warn "MIDAS MOTD preview failed; installation completed"
    fi
}

main "$@"
