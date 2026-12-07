# Config files are in /opt/remnanode by default. An alternate directory
# can be passed as the first argument.
CONFIG_DIR="${1:-/opt/remnanode}"

die() { printf 'Ошибка: %s\n' "$*" >&2; exit 1; }
[[ -f "$COMPOSE_FILE" ]] || die "Не найден $COMPOSE_FILE"
[[ -f "$NGINX_FILE" ]] || die "Не найден $NGINX_FILE"
command -v python3 >/dev/null 2>&1 || die 'Требуется python3.'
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

cp -a -- "$COMPOSE_FILE" "$NGINX_FILE" "$BACKUP_DIR/"
printf 'Резервные копии: %s\n' "$BACKUP_DIR"
ok "Создана резервная копия: $BACKUP_DIR"

    compose = compose[:svc.start()] + svc_text + compose[svc_end:]
    mount_added = True
else:
    mount_added = False

    nginx = nginx[:body_start] + body + nginx[body_end:]
    hsts_added = True
else:
    hsts_added = False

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
print(f"Добавлены настройки для домена {domain}.")
PY

printf 'Готово. Перезапустите nginx для применения: docker compose up -d remnawave-nginx\n'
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
