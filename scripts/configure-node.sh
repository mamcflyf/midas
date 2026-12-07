#!/usr/bin/env bash
set -Eeuo pipefail

CONFIG_DIR="${1:-/opt/remnanode}"
COMPOSE_FILE="${CONFIG_DIR%/}/docker-compose.yml"
NGINX_FILE="${CONFIG_DIR%/}/nginx.conf"

if [[ -t 1 && "${TERM:-dumb}" != dumb ]]; then
    BOLD=$'\033[1m'
    CYAN=$'\033[36m'
    GREEN=$'\033[32m'
    YELLOW=$'\033[33m'
    RED=$'\033[31m'
    RESET=$'\033[0m'
else
    BOLD='' CYAN='' GREEN='' YELLOW='' RED='' RESET=''
fi

title() {
    printf '\n%s%s%s%s\n' "$BOLD" "$CYAN" "$*" "$RESET"
}

ok() {
    printf '  %s✓%s %s\n' "$GREEN" "$RESET" "$*"
}

note() {
    printf '  · %s\n' "$*"
}

warn() {
    printf '  %s!%s %s\n' "$YELLOW" "$RESET" "$*"
}

fail() {
    printf '  %s✗%s %s\n' "$RED" "$RESET" "$*" >&2
    exit 1
}

title '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
title '       MIDAS / MRM · Node Setup'
title '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

[[ $EUID -eq 0 ]] || fail 'Запустите установщик от root.'

for dependency in python3 docker ufw; do
    command -v "$dependency" >/dev/null 2>&1 ||
        fail "Не найдена команда: $dependency"
done

docker compose version >/dev/null 2>&1 ||
    fail 'Требуется Docker Compose v2.'

[[ -d "$CONFIG_DIR" ]] || fail "Каталог не найден: $CONFIG_DIR"
[[ -f "$COMPOSE_FILE" ]] || fail "Не найден $COMPOSE_FILE"
[[ -f "$NGINX_FILE" ]] || fail "Не найден $NGINX_FILE"
[[ -f /etc/default/ufw ]] || fail 'Не найден /etc/default/ufw.'
[[ -d /etc/ufw ]] || fail 'Не найден /etc/ufw.'

CONFIG_DIR="$(cd -- "$CONFIG_DIR" && pwd -P)"
COMPOSE_FILE="$CONFIG_DIR/docker-compose.yml"
NGINX_FILE="$CONFIG_DIR/nginx.conf"

note "Конфигурация: $CONFIG_DIR"

# Вопросы читаются из терминала, даже при запуске через curl | bash.
exec 3<>/dev/tty || fail 'Для выбора настроек нужен терминал.'

title '1. Выбор проекта'

while true; do
    printf '\n  1) MIDAS\n  2) MRM\n\n  Ваш выбор [1/2]: ' >&3
    IFS= read -r PROJECT_CHOICE <&3 || fail 'Ввод прерван.'

    case "${PROJECT_CHOICE^^}" in
        1|MIDAS)
            PROJECT=MIDAS
            NETBIRD_IP=100.118.48.41
            PANEL_IP=185.126.67.5
            break
            ;;
        2|MRM)
            PROJECT=MRM
            NETBIRD_IP=100.111.18.188
            PANEL_IP=94.249.239.126
            break
            ;;
        *)
            warn 'Введите 1 или 2.'
            ;;
    esac
done

title '2. Hysteria2'

while true; do
    printf '\n  Будете добавлять Hysteria2? [да/нет]: ' >&3
    IFS= read -r HYSTERIA_CHOICE <&3 || fail 'Ввод прерван.'

    case "${HYSTERIA_CHOICE,,}" in
        да|д|yes|y|1)
            HYSTERIA2=yes
            break
            ;;
        нет|н|no|n|0)
            HYSTERIA2=no
            break
            ;;
        *)
            warn 'Введите да или нет.'
            ;;
    esac
done

exec 3>&-

ok "Проект: $PROJECT"

if [[ "$HYSTERIA2" == yes ]]; then
    ok 'Hysteria2: да — TCP/UDP 443'
else
    ok 'Hysteria2: нет — TCP 443'
fi

note "Netbird: $NETBIRD_IP"
note "Remnawave / Beszel: $PANEL_IP"
note 'Bridge: TCP/UDP 9999'
warn 'Текущие правила UFW будут заменены выбранным набором.'

title '3. Резервное копирование'

umask 077
mkdir -p -- "$CONFIG_DIR/.node-config-backups"
BACKUP_DIR="$(mktemp -d \
    "$CONFIG_DIR/.node-config-backups/$(date +%Y%m%d-%H%M%S)-XXXXXX")"

cp -a -- "$COMPOSE_FILE" "$NGINX_FILE" "$BACKUP_DIR/"
cp -a -- /etc/default/ufw "$BACKUP_DIR/ufw-default"
cp -a -- /etc/ufw "$BACKUP_DIR/ufw"

ok "Копия сохранена: $BACKUP_DIR"

title '4. Обновление конфигурации'

python3 - "$COMPOSE_FILE" "$NGINX_FILE" <<'PY'
from pathlib import Path
import re
import sys

compose_path, nginx_path = map(Path, sys.argv[1:])
compose = compose_path.read_text(encoding="utf-8")
nginx = nginx_path.read_text(encoding="utf-8")

# Обработка стандартного Compose с отступом два пробела у сервисов.
lines = compose.splitlines(keepends=True)
service_starts = [
    i for i, line in enumerate(lines)
    if re.match(r"^  remnanode:[ \t]*(?:#.*)?$", line.rstrip("\r\n"))
]

if len(service_starts) != 1:
    raise SystemExit("Ожидался один сервис remnanode в docker-compose.yml.")

start = service_starts[0]
end = len(lines)

for i in range(start + 1, len(lines)):
    if re.match(r"^[^\s#]", lines[i]) or re.match(r"^  [^\s#]", lines[i]):
        end = i
        break

service_lines = lines[start:end]
service_text = "".join(service_lines)
mount_value = "/etc/letsencrypt:/etc/letsencrypt:ro"
mount_added = False

if not re.search(
    r"""(?m)^[ \t]*-[ \t]*["']?"""
    + re.escape(mount_value)
    + r"""["']?[ \t]*(?:#.*)?$""",
    service_text,
):
    volume_keys = [
        i for i, line in enumerate(service_lines)
        if re.match(r"^    volumes:[ \t]*(?:#.*)?$", line.rstrip("\r\n"))
    ]

    if len(volume_keys) != 1:
        raise SystemExit("У remnanode не найден стандартный блок volumes.")

    volume_start = volume_keys[0]
    insert_at = volume_start + 1

    while insert_at < len(service_lines):
        line = service_lines[insert_at]
        if line.strip() and not line.lstrip().startswith("#"):
            if re.match(r"^    [^\s#]", line):
                break
        insert_at += 1

    if insert_at and not service_lines[insert_at - 1].endswith("\n"):
        service_lines[insert_at - 1] += "\n"

    service_lines.insert(insert_at, f"      - {mount_value}\n")
    lines[start:end] = service_lines
    compose = "".join(lines)
    mount_added = True


# Скрываем комментарии и строки, сохраняя индексы и переводы строк.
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
    clean_body = masked(body)

    if not re.search(
        r"(?m)^[ \t]*listen[ \t]+unix:/dev/shm/nginx\.sock[ \t]+ssl\b",
        clean_body,
    ):
        continue

    names = re.search(
        r"(?m)^[ \t]*server_name[ \t]+([^;]+);",
        clean_body,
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
        raise SystemExit("Ожидался один обычный домен в HTTPS server_name.")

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

hsts_pattern = re.compile(
    r"(?m)^[ \t]*add_header[ \t]+Strict-Transport-Security\b[^;]*;"
)

existing_hsts = list(hsts_pattern.finditer(body))

if len(existing_hsts) > 1:
    raise SystemExit("В HTTPS-блоке несколько HSTS-заголовков.")

hsts_changed = False

if existing_hsts:
    match = existing_hsts[0]
    indent = re.match(r"[ \t]*", match.group()).group()
    replacement = indent + hsts
    if match.group() != replacement:
        body = body[:match.start()] + replacement + body[match.end():]
        hsts_changed = True
else:
    name_line = re.search(
        r"(?m)^([ \t]*)server_name[ \t]+[^;]+;",
        body,
    )
    indent = name_line.group(1)
    at = name_line.end()
    body = body[:at] + "\n" + indent + hsts + body[at:]
    hsts_changed = True

nginx = nginx[:body_start] + body + nginx[body_end:]

http_blocks = []

for _, _, body in server_blocks(nginx):
    clean_body = masked(body)

    if not re.search(
        r"(?m)^[ \t]*listen[ \t]+80(?:[ \t]|;)",
        clean_body,
    ):
        continue

    names = re.search(
        r"(?m)^[ \t]*server_name[ \t]+([^;]+);",
        clean_body,
    )

    if names and domain in names.group(1).split():
        http_blocks.append(body)

redirect_added = False

if http_blocks:
    if len(http_blocks) != 1 or not re.search(
        r"(?m)^[ \t]*return[ \t]+301[ \t]+https://\$host\$request_uri[ \t]*;",
        masked(http_blocks[0]),
    ):
        raise SystemExit(
            "Для домена уже есть HTTP-блок с другими настройками. "
            "Автоматическая замена остановлена."
        )
else:
    nginx = nginx.rstrip() + (
        "\n\nserver {\n"
        "    listen 80;\n"
        f"    server_name {domain};\n"
        "    return 301 https://$host$request_uri;\n"
        "}\n"
    )
    redirect_added = True

# Все изменения вычислены до записи.
if compose != compose_path.read_text(encoding="utf-8"):
    compose_path.write_text(compose, encoding="utf-8")

if nginx != nginx_path.read_text(encoding="utf-8"):
    nginx_path.write_text(nginx, encoding="utf-8")

print(f"  Домен: {domain}")
print("  ✓ Mount сертификатов: " + ("добавлен" if mount_added else "уже есть"))
print("  ✓ HSTS: " + ("обновлён" if hsts_changed else "уже настроен"))
print("  ✓ HTTP → HTTPS: " + ("добавлен" if redirect_added else "уже настроен"))
PY

title '5. Проверка конфигурации'

restore_configs() {
    cp -a -- "$BACKUP_DIR/docker-compose.yml" "$COMPOSE_FILE"
    cp -a -- "$BACKUP_DIR/nginx.conf" "$NGINX_FILE"
}

if ! docker compose -f "$COMPOSE_FILE" config --quiet; then
    restore_configs
    fail 'Ошибка Compose. Исходные конфиги восстановлены.'
fi

ok 'Docker Compose: конфигурация корректна.'

SERVICES="$(docker compose -f "$COMPOSE_FILE" config --services)"

grep -Fxq remnawave-nginx <<< "$SERVICES" ||
    fail 'В Compose не найден сервис remnawave-nginx.'

grep -Fxq remnanode <<< "$SERVICES" ||
    fail 'В Compose не найден сервис remnanode.'

if ! docker compose -f "$COMPOSE_FILE" run \
    --rm \
    --no-deps \
    --entrypoint nginx \
    remnawave-nginx \
    -t -c /etc/nginx/nginx.conf
then
    restore_configs
    fail 'Ошибка nginx. Исходные конфиги восстановлены.'
fi

ok 'nginx: конфигурация корректна.'

title '6. Перезапуск контейнеров'

if ! docker compose -f "$COMPOSE_FILE" up \
    -d \
    --force-recreate \
    remnawave-nginx remnanode
then
    fail "Ошибка перезапуска. Резервная копия: $BACKUP_DIR"
fi

ok 'Контейнеры remnawave-nginx и remnanode пересозданы.'

title "7. Настройка UFW · $PROJECT"

sed -i 's/^IPV6=no/IPV6=yes/' /etc/default/ufw

ufw --force reset
ufw default deny incoming
ufw default allow outgoing

ufw allow 22/tcp comment 'SSH'
ufw allow 80/tcp comment 'HTTP 301 > HTTPS'

if [[ "$HYSTERIA2" == yes ]]; then
    ufw allow 443 comment 'HTTPS + Hysteria2'
else
    ufw allow 443/tcp comment 'HTTPS'
fi

ufw allow from "$NETBIRD_IP" to any port 2222 \
    proto tcp comment 'Netbird'

ufw allow from "$PANEL_IP" to any port 2222 \
    proto tcp comment 'Remnawave'

ufw allow 9999 comment 'Bridge'

ufw allow from "$PANEL_IP" to any port 45876 \
    proto tcp comment 'Beszel'

ufw --force enable
ufw status verbose

title '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
ok "Настройка $PROJECT завершена."
ok 'Конфиги обновлены, контейнеры перезапущены.'
ok 'Правила UFW применены.'
note "Резервная копия: $BACKUP_DIR"
title '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
