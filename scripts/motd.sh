#!/bin/bash

set -euo pipefail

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
