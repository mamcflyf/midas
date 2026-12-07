#!/usr/bin/env bash
set -Eeuo pipefail

CONFIG_DIR="${1:-/opt/remnanode}"
COMPOSE_FILE="${CONFIG_DIR%/}/docker-compose.yml"
NGINX_FILE="${CONFIG_DIR%/}/nginx.conf"

readonly RESET='\033[0m' BOLD='\033[1m' DIM='\033[2m' GREEN='\033[32m' CYAN='\033[36m' YELLOW='\033[33m' RED='\033[31m'
if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != dumb ]]; then
    title() { printf "\n%b%s%b\n" "$BOLD$CYAN" "$*" "$RESET"; }
    ok()    { printf "%b  ✓%b %s\n" "$GREEN" "$RESET" "$*"; }
    note()  { printf "%b  ·%b %s\n" "$DIM" "$RESET" "$*"; }
    warn()  { printf "%b  !%b %s\n" "$YELLOW" "$RESET" "$*"; }
    fail()  { printf "%b  ✗ %s%b\n" "$RED" "$*" "$RESET" >&2; exit 1; }
else
    title() { printf "\n%s\n" "$*"; }
    ok()    { printf "  [OK] %s\n" "$*"; }
    note()  { printf "  - %s\n" "$*"; }
    warn()  { printf "  ! %s\n" "$*"; }
    fail()  { printf "  [ОШИБКА] %s\n" "$*" >&2; exit 1; }
fi

title 'Remnawave · настройка ноды'
note "Каталог конфигурации: $CONFIG_DIR"
[[ -d "$CONFIG_DIR" ]] || fail "Каталог не найден: $CONFIG_DIR"
[[ -f "$COMPOSE_FILE" ]] || fail "Не найден $COMPOSE_FILE"
[[ -f "$NGINX_FILE" ]] || fail "Не найден $NGINX_FILE"
command -v python3 >/dev/null 2>&1 || fail 'Не найден Python 3.'

CONFIG_DIR="$(cd -- "$CONFIG_DIR" && pwd -P)"
COMPOSE_FILE="$CONFIG_DIR/docker-compose.yml"
NGINX_FILE="$CONFIG_DIR/nginx.conf"
BACKUP_DIR="$CONFIG_DIR/.node-config-backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p -- "$BACKUP_DIR"
cp -a -- "$COMPOSE_FILE" "$NGINX_FILE" "$BACKUP_DIR/"
ok "Создана резервная копия: $BACKUP_DIR"

python3 - "$COMPOSE_FILE" "$NGINX_FILE" <<'PY'
from pathlib import Path
import re
import sys

compose_path, nginx_path = map(Path, sys.argv[1:])
compose = compose_path.read_text(encoding="utf-8")
nginx = nginx_path.read_text(encoding="utf-8")
newline = "\r\n" if "\r\n" in nginx else "\n"

# Find the remnanode service, bounded by the next top-level service key.
svc = re.search(r"(?m)^  remnanode:\s*(?:#.*)?$", compose)
if not svc:
    raise SystemExit("В docker-compose.yml не найден сервис remnanode.")
next_svc = re.search(r"(?m)^  [A-Za-z0-9_.-]+:\s*(?:#.*)?$", compose[svc.end():])
svc_end = svc.end() + next_svc.start() if next_svc else len(compose)
svc_text = compose[svc.start():svc_end]
mount = "      - /etc/letsencrypt:/etc/letsencrypt:ro"
if "/etc/letsencrypt:/etc/letsencrypt:ro" not in svc_text:
    volumes = re.search(r"(?m)^    volumes:\s*(?:#.*)?$", svc_text)
    if not volumes:
        raise SystemExit("У сервиса remnanode не найден блок volumes.")
    next_key = re.search(r"(?m)^    [A-Za-z0-9_.-]+:\s*(?:#.*)?$", svc_text[volumes.end():])
    insert_at = volumes.end() + next_key.start() if next_key else len(svc_text)
    before = svc_text[:insert_at].rstrip("\r\n")
    after = svc_text[insert_at:].lstrip("\r\n")
    svc_text = before + newline + mount + newline + after
    compose = compose[:svc.start()] + svc_text + compose[svc_end:]
    mount_added = True
else:
    mount_added = False

# Locate the HTTPS virtual host using the shared nginx socket.
server_matches = list(re.finditer(r"(?m)^server\s*\{", nginx))
targets = []
for m in server_matches:
    depth, i = 1, m.end()
    while i < len(nginx) and depth:
        if nginx[i] == "{": depth += 1
        elif nginx[i] == "}": depth -= 1
        i += 1
    if depth:
        raise SystemExit("В nginx.conf найден незакрытый server-блок.")
    body = nginx[m.end():i-1]
    if re.search(r"(?m)^\s*listen\s+unix:/dev/shm/nginx\.sock\s+ssl\b", body):
        names = re.search(r"(?m)^\s*server_name\s+([^;]+);", body)
        if names:
            domains = [d for d in names.group(1).split() if d != "_" and not d.startswith("~")]
            if domains:
                targets.append((m.end(), i-1, body, domains))
if len(targets) != 1:
    raise SystemExit(f"Ожидался один HTTPS-блок на unix:/dev/shm/nginx.sock, найдено {len(targets)}.")
body_start, body_end, body, domains = targets[0]
if len(domains) != 1:
    raise SystemExit("В server_name целевого HTTPS-блока должен быть один домен.")
domain = domains[0]

hsts = 'add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;'
if not re.search(r"(?m)^\s*add_header\s+Strict-Transport-Security\b", body):
    name_line = re.search(r"(?m)^(\s*)server_name\s+[^;]+;", body)
    indent = name_line.group(1) if name_line else "    "
    at = name_line.end() if name_line else 0
    body = body[:at] + newline + indent + hsts + body[at:]
    nginx = nginx[:body_start] + body + nginx[body_end:]
    hsts_added = True
else:
    hsts_added = False

# Add one HTTP redirect for the detected domain, unless it already exists.
redirect_exists = False
for m in re.finditer(r"(?m)^server\s*\{", nginx):
    depth, i = 1, m.end()
    while i < len(nginx) and depth:
        if nginx[i] == "{": depth += 1
        elif nginx[i] == "}": depth -= 1
        i += 1
    block = nginx[m.end():i-1]
    names = re.search(r"(?m)^\s*server_name\s+([^;]+);", block)
    if re.search(r"(?m)^\s*listen\s+80(?:\s|;)", block) and names and domain in names.group(1).split():
        redirect_exists = True
        break
if not redirect_exists:
    redirect = (f"server {{{newline}"
                f"    listen 80;{newline}"
                f"    server_name {domain};{newline}"
                f"    return 301 https://$host$request_uri;{newline}"
                f"}}{newline}")
    nginx = nginx.rstrip() + newline*2 + redirect
    redirect_added = True
else:
    redirect_added = False

print(f"Домен из nginx.conf: {domain}")
print("Будут добавлены:")
print("  {} bind mount сертификатов".format("[+]" if mount_added else "[=] уже есть"))
print("  {} заголовок HSTS".format("[+]" if hsts_added else "[=] уже есть"))
print("  {} HTTP → HTTPS перенаправление".format("[+]" if redirect_added else "[=] уже есть"))

compose_path.write_text(compose, encoding="utf-8")
nginx_path.write_text(nginx, encoding="utf-8")
PY

title 'Проверка конфигурации'
if command -v docker >/dev/null 2>&1; then
    if docker compose -f "$COMPOSE_FILE" config --quiet; then
        ok 'docker compose config'
    else
        warn 'docker compose config завершился ошибкой. Восстановите файлы из резервной копии, если потребуется.'
        fail "Конфиги сохранены; резервная копия: $BACKUP_DIR"
    fi
else
    warn 'Docker не найден, проверку docker compose config пропускаю.'
fi

if command -v docker >/dev/null 2>&1 && docker compose -f "$COMPOSE_FILE" config --services 2>/dev/null | grep -Fxq remnawave-nginx; then
    if docker compose -f "$COMPOSE_FILE" run --rm --no-deps --entrypoint nginx remnawave-nginx -t -c /etc/nginx/nginx.conf; then
        ok 'nginx -t'
    else
        warn 'nginx -t обнаружил ошибку. Проверьте конфиг до перезапуска контейнера.'
        fail "Конфиги сохранены; резервная копия: $BACKUP_DIR"
    fi
else
    warn 'Не нашёл сервис remnawave-nginx — проверка nginx пропущена.'
fi

title 'Перезапуск сервисов'
command -v docker >/dev/null 2>&1 || fail 'Docker не найден, сервисы не перезапущены.'
if docker compose -f "$COMPOSE_FILE" config --services 2>/dev/null | grep -Fxq remnawave-nginx; then
    if docker compose -f "$COMPOSE_FILE" up -d --force-recreate remnawave-nginx remnanode; then
        ok 'Контейнеры remnawave-nginx и remnanode пересозданы.'
    else
        fail "Не удалось перезапустить контейнеры. Проверьте docker compose ps и логи. Резервная копия: $BACKUP_DIR"
    fi
else
    fail 'Сервис remnawave-nginx не найден — контейнеры не перезапущены.'
fi

title 'Готово'
ok 'Конфиги проверены, контейнеры перезапущены, резервная копия сохранена.'
