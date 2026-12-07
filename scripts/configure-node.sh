#!/usr/bin/env bash
set -Eeuo pipefail

CONFIG_DIR="/opt/remnanode"
COMPOSE_FILE="$CONFIG_DIR/docker-compose.yml"
NGINX_FILE="$CONFIG_DIR/nginx.conf"

if [[ -t 1 && "${TERM:-dumb}" != dumb ]]; then
    BOLD=$'\033[1m'
    CYAN=$'\033[36m'
    GREEN=$'\033[32m'
    RED=$'\033[31m'
    RESET=$'\033[0m'
else
    BOLD='' CYAN='' GREEN='' RED='' RESET=''
fi

title() {
    printf '\n%s%s%s%s\n' "$BOLD" "$CYAN" "$*" "$RESET"
}

ok() {
    printf '  %s✓%s %s\n' "$GREEN" "$RESET" "$*"
}

fail() {
    printf '  %s✗%s %s\n' "$RED" "$RESET" "$*" >&2
    exit 1
}

trap 'printf "\nОшибка на строке %s. Установка остановлена.\n" "$LINENO" >&2' ERR

title 'MIDAS / MRM · Node Setup'

[[ $EUID -eq 0 ]] || fail 'Запустите установщик от root.'

for dependency in python3 docker ufw stty; do
    command -v "$dependency" >/dev/null 2>&1 ||
        fail "Не найдена команда: $dependency"
done

[[ -f "$COMPOSE_FILE" ]] || fail "Не найден $COMPOSE_FILE"
[[ -f "$NGINX_FILE" ]] || fail "Не найден $NGINX_FILE"
[[ -f /etc/default/ufw ]] || fail 'Не найден /etc/default/ufw.'
[[ -d /etc/ufw ]] || fail 'Не найден /etc/ufw.'

docker compose version >/dev/null 2>&1 ||
    fail 'Требуется Docker Compose v2.'

# Меню читает ввод из терминала независимо от способа запуска.
exec 3<>/dev/tty || fail 'Для выбора настроек нужен терминал.'
TTY_STATE="$(stty -g <&3)"

restore_terminal() {
    stty "$TTY_STATE" <&3 2>/dev/null || true
    printf '\033[?25h' >&3
}

trap restore_terminal EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

choose_menu() {
    local heading="$1"
    local selected="$2"
    shift 2

    local options=("$@")
    local count=${#options[@]}
    local key sequence i

    printf '\n  %s\n' "$heading" >&3
    printf '  ↑ / ↓ — выбор · Enter — подтвердить\n\n' >&3

    stty -echo -icanon min 1 time 0 <&3
    printf '\033[?25l' >&3

    while true; do
        for ((i=0; i<count; i++)); do
            printf '\r\033[2K' >&3

            if ((i == selected)); then
                printf '  \033[1;36m❯ %s\033[0m\n' "${options[i]}" >&3
            else
                printf '    %s\n' "${options[i]}" >&3
            fi
        done

        key=''
        IFS= read -rsn1 key <&3 || fail 'Ввод прерван.'

        case "$key" in
            $'\033')
                sequence=''
                IFS= read -rsn2 -t 0.2 sequence <&3 || true

                case "$sequence" in
                    '[A'|'OA')
                        selected=$(((selected + count - 1) % count))
                        ;;
                    '[B'|'OB')
                        selected=$(((selected + 1) % count))
                        ;;
                esac
                ;;
            ''|$'\r')
                break
                ;;
        esac

        printf '\033[%sA' "$count" >&3
    done

    restore_terminal
    MENU_SELECTED=$selected
}

choose_menu 'Выберите проект' 0 'MIDAS' 'MRM'

case "$MENU_SELECTED" in
    0)
        PROJECT=MIDAS
        NETBIRD_IP=100.118.48.41
        PANEL_IP=185.126.67.5
        ;;
    1)
        PROJECT=MRM
        NETBIRD_IP=100.111.18.188
        PANEL_IP=94.249.239.126
        ;;
esac

choose_menu 'Будете добавлять Hysteria2?' 1 'Да' 'Нет'

case "$MENU_SELECTED" in
    0)
        HYSTERIA2=yes
        HYSTERIA_LABEL='Hysteria2 включена'
        ;;
    1)
        HYSTERIA2=no
        HYSTERIA_LABEL='без Hysteria2'
        ;;
esac

choose_menu 'Нужен мост?' 1 'Да' 'Нет'

case "$MENU_SELECTED" in
    0)
        BRIDGE=yes
        BRIDGE_LABEL='мост включён'
        ;;
    1)
        BRIDGE=no
        BRIDGE_LABEL='без моста'
        ;;
esac

restore_terminal
trap - EXIT INT TERM
exec 3>&-

title "$PROJECT · $HYSTERIA_LABEL · $BRIDGE_LABEL"

umask 077
mkdir -p "$CONFIG_DIR/.node-config-backups"

BACKUP_DIR="$(mktemp -d \
    "$CONFIG_DIR/.node-config-backups/$(date +%Y%m%d-%H%M%S)-XXXXXX")"

cp -a "$COMPOSE_FILE" "$NGINX_FILE" "$BACKUP_DIR/"
cp -a /etc/default/ufw "$BACKUP_DIR/ufw-default"
cp -a /etc/ufw "$BACKUP_DIR/ufw"

ok 'Резервная копия сохранена'

run_step() {
    local label="$1"
    local log_name="$2"
    shift 2

    printf '  · %s…' "$label"

    if "$@" >"$BACKUP_DIR/$log_name" 2>&1; then
        printf '\r\033[2K'
        ok "$label"
    else
        printf '\r\033[2K'
        fail "$label · лог: $BACKUP_DIR/$log_name"
    fi
}

update_configs() {
    python3 - "$COMPOSE_FILE" "$NGINX_FILE" \
        "$BACKUP_DIR/domain" <<'PY'
from pathlib import Path
import re
import sys

compose_path, nginx_path, domain_path = map(Path, sys.argv[1:])
compose = compose_path.read_text(encoding="utf-8")
nginx = nginx_path.read_text(encoding="utf-8")

# Найти сервис remnanode.
lines = compose.splitlines(keepends=True)
starts = [
    i for i, line in enumerate(lines)
    if re.fullmatch(
        r"  remnanode:[ \t]*(?:#.*)?",
        line.rstrip("\r\n"),
    )
]

if len(starts) != 1:
    raise SystemExit("Ожидался один сервис remnanode.")

start = starts[0]
end = len(lines)

for i in range(start + 1, len(lines)):
    if re.match(r"^[^\s#]", lines[i]) or re.match(r"^  [^\s#]", lines[i]):
        end = i
        break

service = lines[start:end]

required_mounts = (
    "/var/log/remnanode:/var/log/remnanode",
    "/etc/letsencrypt:/etc/letsencrypt:ro",
)

volume_keys = [
    i for i, line in enumerate(service)
    if re.fullmatch(
        r"    volumes:[ \t]*(?:#.*)?",
        line.rstrip("\r\n"),
    )
]

if len(volume_keys) != 1:
    raise SystemExit("У remnanode не найден стандартный блок volumes.")

volume_start = volume_keys[0]
volume_end = len(service)

for i in range(volume_start + 1, len(service)):
    if re.match(r"^    [^\s#]", service[i]):
        volume_end = i
        break

# Добавляем недостающие строки, сохраняя все существующие.
for mount in required_mounts:
    exists = any(
        re.fullmatch(
            r"[ \t]*-[ \t]*[\"']?" + re.escape(mount)
            + r"[\"']?[ \t]*(?:#.*)?",
            line.rstrip("\r\n"),
        )
        for line in service[volume_start + 1:volume_end]
    )

    if not exists:
        if not service[volume_end - 1].endswith("\n"):
            service[volume_end - 1] += "\n"

        service.insert(volume_end, f"      - {mount}\n")
        volume_end += 1

lines[start:end] = service
compose = "".join(lines)


# Скрыть комментарии и строки, сохраняя исходные индексы.
def masked(text):
    result = list(text)
    quote = None
    comment = False
    escaped = False

    for i, char in enumerate(text):
        if comment:
            if char == "\n":
                comment = False
            else:
                result[i] = " "
            continue

        if quote:
            if char != "\n":
                result[i] = " "

            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == quote:
                quote = None

            continue

        if char == "#":
            comment = True
            result[i] = " "
        elif char in "\"'":
            quote = char
            result[i] = " "

    return "".join(result)


def server_blocks(text):
    clean = masked(text)

    for match in re.finditer(r"(?m)^[ \t]*server[ \t]*\{", clean):
        depth = 1
        i = match.end()

        while i < len(clean) and depth:
            if clean[i] == "{":
                depth += 1
            elif clean[i] == "}":
                depth -= 1
            i += 1

        if depth:
            raise SystemExit("В nginx.conf найден незакрытый server-блок.")

        yield match.end(), i - 1, text[match.end():i - 1]


targets = []

for body_start, body_end, body in server_blocks(nginx):
    clean = masked(body)

    if not re.search(
        r"(?m)^[ \t]*listen[ \t]+unix:/dev/shm/nginx\.sock[ \t]+ssl\b",
        clean,
    ):
        continue

    names = re.search(
        r"(?m)^[ \t]*server_name[ \t]+([^;]+);",
        clean,
    )

    if not names:
        continue

    domains = names.group(1).split()

    if domains == ["_"]:
        continue

    if len(domains) != 1 or not re.fullmatch(
        r"[A-Za-z0-9](?:[A-Za-z0-9.-]*[A-Za-z0-9])?",
        domains[0],
    ):
        raise SystemExit("В HTTPS server_name должен быть один домен.")

    targets.append((body_start, body_end, body, domains[0]))

if len(targets) != 1:
    raise SystemExit(
        "Ожидался один HTTPS-блок домена на unix:/dev/shm/nginx.sock."
    )

body_start, body_end, body, domain = targets[0]

hsts = (
    'add_header Strict-Transport-Security '
    '"max-age=31536000; includeSubDomains" always;'
)

clean_body = masked(body)
existing = list(re.finditer(
    r"(?m)^[ \t]*add_header[ \t]+Strict-Transport-Security\b[^;]*;",
    clean_body,
))

if len(existing) > 1:
    raise SystemExit("В HTTPS-блоке несколько директив HSTS.")

# Перенести существующий HSTS рядом с X-Robots-Tag.
if existing:
    match = existing[0]
    tail = match.end()

    if body[tail:tail + 1] == "\n":
        tail += 1

    body = body[:match.start()] + body[tail:]

clean_body = masked(body)

anchor = re.search(
    r"(?m)^([ \t]*)add_header[ \t]+X-Robots-Tag\b[^;]*;",
    clean_body,
)

if not anchor:
    anchor = re.search(
        r"(?m)^([ \t]*)index[ \t]+[^;]+;",
        clean_body,
    )

if anchor:
    indent = anchor.group(1)
    at = anchor.end()
    body = body[:at] + "\n" + indent + hsts + body[at:]
else:
    body = body.rstrip() + "\n    " + hsts + "\n"

nginx = nginx[:body_start] + body + nginx[body_end:]

http_blocks = []

for _, _, body in server_blocks(nginx):
    clean = masked(body)

    if not re.search(
        r"(?m)^[ \t]*listen[ \t]+80(?:[ \t]|;)",
        clean,
    ):
        continue

    names = re.search(
        r"(?m)^[ \t]*server_name[ \t]+([^;]+);",
        clean,
    )

    if names and domain in names.group(1).split():
        http_blocks.append(body)

if http_blocks:
    if len(http_blocks) != 1 or not re.search(
        r"(?m)^[ \t]*return[ \t]+301[ \t]+https://\$host\$request_uri[ \t]*;",
        masked(http_blocks[0]),
    ):
        raise SystemExit(
            "Для домена уже есть HTTP-блок с другими настройками."
        )
else:
    nginx = nginx.rstrip() + (
        "\n\nserver {\n"
        "    listen 80;\n"
        f"    server_name {domain};\n"
        "    return 301 https://$host$request_uri;\n"
        "}\n"
    )

if compose != compose_path.read_text(encoding="utf-8"):
    compose_path.write_text(compose, encoding="utf-8")

if nginx != nginx_path.read_text(encoding="utf-8"):
    nginx_path.write_text(nginx, encoding="utf-8")

domain_path.write_text(domain, encoding="utf-8")
PY
}

restore_configs() {
    cp -a "$BACKUP_DIR/docker-compose.yml" "$COMPOSE_FILE"
    cp -a "$BACKUP_DIR/nginx.conf" "$NGINX_FILE"
}

check_configs() {
    docker compose -f "$COMPOSE_FILE" config --quiet </dev/null ||
        return 1

    local services
    services="$(docker compose -f "$COMPOSE_FILE" config --services </dev/null)" ||
        return 1

    grep -Fxq remnawave-nginx <<< "$services" || return 1
    grep -Fxq remnanode <<< "$services" || return 1

    # Отключаем stdin, чтобы контейнер не читал ввод установщика.
    docker compose -f "$COMPOSE_FILE" run \
        --rm \
        --no-deps \
        -T \
        --interactive=false \
        --entrypoint nginx \
        remnawave-nginx \
        -t -c /etc/nginx/nginx.conf </dev/null
}

restart_containers() {
    docker compose -f "$COMPOSE_FILE" up \
        -d \
        --force-recreate \
        remnawave-nginx remnanode </dev/null
}

configure_ufw() {
    sed -i 's/^IPV6=no/IPV6=yes/' /etc/default/ufw && \
    ufw --force reset && \
    ufw default deny incoming && \
    ufw default allow outgoing && \
    ufw allow 22/tcp comment 'SSH' && \
    ufw allow 80/tcp comment 'HTTP 301 > HTTPS' && \
    {
        if [[ "$HYSTERIA2" == yes ]]; then
            ufw allow 443 comment 'HTTPS + Hysteria2'
        else
            ufw allow 443/tcp comment 'HTTPS'
        fi
    } && \
    ufw allow from "$NETBIRD_IP" to any port 2222 proto tcp comment 'Netbird' && \
    ufw allow from "$PANEL_IP" to any port 2222 proto tcp comment 'Remnawave' && \
    {
        if [[ "$BRIDGE" == yes ]]; then
            ufw allow 9999 comment 'Bridge'
        else
            :
        fi
    } && \
    ufw allow from "$PANEL_IP" to any port 45876 proto tcp comment 'Beszel' && \
    ufw --force enable && \
    ufw status verbose
}

printf '  · Обновление конфигураций…'

if update_configs >"$BACKUP_DIR/config.log" 2>&1; then
    printf '\r\033[2K'
    ok 'Конфигурации обновлены'
else
    restore_configs
    printf '\r\033[2K'
    fail "Ошибка правки · конфиги восстановлены · лог: $BACKUP_DIR/config.log"
fi

DOMAIN="$(cat "$BACKUP_DIR/domain")"
ok "Домен: $DOMAIN"

printf '  · Проверка Compose и nginx…'

if check_configs >"$BACKUP_DIR/check.log" 2>&1; then
    printf '\r\033[2K'
    ok 'Compose и nginx проверены'
else
    restore_configs
    printf '\r\033[2K'
    fail "Ошибка проверки · конфиги восстановлены · лог: $BACKUP_DIR/check.log"
fi

run_step 'Контейнеры перезапущены' 'docker.log' restart_containers

run_step "UFW настроен · $PROJECT · $HYSTERIA_LABEL · $BRIDGE_LABEL" \
    'ufw.log' configure_ufw </dev/null

title 'Готово'
printf '  %s · %s\n' "$PROJECT" "$DOMAIN"
printf '  %s · %s\n' "$HYSTERIA_LABEL" "$BRIDGE_LABEL"
printf '  Резервная копия и логи: %s\n\n' "$BACKUP_DIR"
