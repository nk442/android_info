#!/usr/bin/env bash
set -euo pipefail

# ──────────────────────────────────────────────────────────────
#  Автоматическая настройка Magisk, модулей, LSPosed, HMAL
#  и приложений для скрытия root от Google.
#  Требует: adb, sqlite3 на хосте, root + Magisk на устройстве.
# ──────────────────────────────────────────────────────────────

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly MODULES_DIR="${SCRIPT_DIR}/modules"
readonly DEVICE_TMP="/data/local/tmp"
readonly LSPD_DB_PATH="/data/adb/lspd/config/modules_config.db"
readonly LOCAL_TMP_DIR="/tmp/magisk_setup_$$"

readonly COLOR_GREEN="\033[0;32m"
readonly COLOR_RED="\033[0;31m"
readonly COLOR_YELLOW="\033[0;33m"
readonly COLOR_CYAN="\033[0;36m"
readonly COLOR_BOLD="\033[1m"
readonly COLOR_RESET="\033[0m"

ERRORS=0
WARNINGS=0
SKIP_REBOOT=false
CHECK_ONLY=false
CHANGES_MADE=0

# ─── Модули Magisk (zip) ──────────────────────────────────────

declare -A MODULE_FILES=(
    ["zygisk_lsposed"]="LSPosed-v1.11.0-7209-zygisk-release.zip"
    ["zygisk_shamiko"]="Shamiko-v1.2.5-414-release.zip"
    ["tricky_store"]="Tricky-Store-v1.4.1-245-72b2e84-release.zip"
    [".TA_utl"]="TrickyAddonModule-v4.3.zip"
)

declare -A MODULE_NAMES=(
    ["zygisk_lsposed"]="LSPosed"
    ["zygisk_shamiko"]="Shamiko"
    ["tricky_store"]="Tricky Store"
    [".TA_utl"]="Tricky Addon"
)

# Порядок установки: LSPosed → Shamiko → Tricky Store → Tricky Addon
# LSPosed первый (HMAL зависит от него), Tricky Addon последний (зависит от Tricky Store)
readonly MODULE_INSTALL_ORDER=("zygisk_lsposed" "zygisk_shamiko" "tricky_store" ".TA_utl")

# ─── APK приложения ───────────────────────────────────────────

declare -A APK_FILES=(
    ["com.google.android.hmal"]="HMAL_4.2.1.117_release.apk"
    ["com.reveny.nativecheck"]="native-root-detector-v7.6.1.apk"
    ["io.github.vvb2060.keyattestation"]="KeyAttestation-v1.8.4.apk"
    ["com.henrikherzig.playintegritychecker"]="spic-v1.4.0.apk"
)

declare -A APK_NAMES=(
    ["com.google.android.hmal"]="Hide My App List (HMAL)"
    ["com.reveny.nativecheck"]="Native Root Detector"
    ["io.github.vvb2060.keyattestation"]="Key Attestation"
    ["com.henrikherzig.playintegritychecker"]="SPIC"
)

# ─── Tricky Store targets (cert generating) ───────────────────

readonly TRICKY_STORE_TARGETS=(
    "com.android.vending"
    "com.google.android.gms"
    "com.google.android.gsf"
    "com.google.android.apps.docs"
    "com.google.android.apps.photos"
    "com.google.android.apps.youtube.music"
    "com.google.android.videos"
    "com.henrikherzig.playintegritychecker"
    "com.reveny.nativecheck"
    "io.github.vvb2060.keyattestation"
)

# ─── Приложения для HMAL-blacklist (скрываем от Google) ────────

readonly HMAL_BLACKLIST_STATIC=(
    "com.topjohnwu.magisk"
    "io.github.vvb2060.magisk"
    "com.google.android.hmal"
    "com.android1500.androidfaker"
    "com.devicespooflab.hooks"
    "com.reveny.nativecheck"
    "io.github.vvb2060.keyattestation"
    "com.henrikherzig.playintegritychecker"
    "com.mantle.verify"
    "com.joeykrim.rootcheck"
    "eu.chainfire.supersu"
    "me.weishu.kernelsu"
    "io.github.a13e300.ksuwebui"
    "com.noshufou.android.su"
)

# ─── Справка ──────────────────────────────────────────────────

usage() {
    cat <<'HELP'
Magisk Setup — автоматическая настройка модулей и приложений.

Использование:
  ./magisk_setup.sh [опции]

Режимы:
  (без флагов)     Полная настройка + перезагрузка
  --check          Только проверка состояния (read-only, ничего не меняет)

Опции:
  --no-reboot      Не перезагружать устройство после настройки
  -h, --help       Показать эту справку

Что делает скрипт:
  1.  Проверяет adb, подключение, root, Magisk, sqlite3
  2.  Включает Zygisk (если выключен)
  3.  Отключает DenyList enforcement
  4.  Устанавливает модули (в порядке зависимостей):
      LSPosed → Shamiko → Tricky Store → Tricky Addon
  5.  Устанавливает приложения: HMAL, Native Detector, Key Attestation, SPIC
  6.  Добавляет все Google-пакеты в DenyList
  7.  Настраивает Tricky Store (target.txt, cert generating mode)
  8.  Проверяет статус HMAL в LSPosed (активация — вручную)
  9.  Формирует HMAL-шаблон invisible apps (root/mod-приложения)
  10. Перезагружает устройство

Ручные шаги после перезагрузки:
  HMAL в LSPosed нельзя надёжно активировать через adb (daemon
  держит DB в памяти). После перезагрузки откройте LSPosed Manager:
    1. Модули → включить HMAL
    2. Scope: добавить system + все Google-приложения
    3. Открыть HMAL → шаблон 'Root & Mods' → назначить applied apps

Что делает --check:
  Выводит полный статус всех компонентов без каких-либо изменений:
  Magisk, Zygisk, DenyList, модули, LSPosed, HMAL, приложения,
  Tricky Store, DenyList-пакеты — всё в одном отчёте.

Требования:
  - adb и sqlite3 в PATH
  - Одно подключённое устройство с USB-отладкой
  - Magisk и root на устройстве
  - Папка modules/ с модулями (zip) и приложениями (apk)

Примеры:
  ./magisk_setup.sh              # полная настройка + перезагрузка
  ./magisk_setup.sh --no-reboot  # настройка без перезагрузки
  ./magisk_setup.sh --check      # только проверка состояния
HELP
    exit 0
}

for arg in "$@"; do
    case "$arg" in
        --check)     CHECK_ONLY=true ;;
        --no-reboot) SKIP_REBOOT=true ;;
        -h|--help)   usage ;;
        *) echo "Неизвестный аргумент: $arg"; usage ;;
    esac
done

# ─── Логирование ──────────────────────────────────────────────

log_step()  { echo -e "\n${COLOR_BOLD}${COLOR_CYAN}▶ $1${COLOR_RESET}"; }
log_ok()    { echo -e "  ${COLOR_GREEN}✔ $1${COLOR_RESET}"; }
log_warn()  { echo -e "  ${COLOR_YELLOW}⚠ $1${COLOR_RESET}"; ((WARNINGS++)) || true; }
log_err()   { echo -e "  ${COLOR_RED}✖ $1${COLOR_RESET}"; ((ERRORS++)) || true; }
log_info()  { echo -e "  ${COLOR_CYAN}ℹ $1${COLOR_RESET}"; }
log_skip()  { echo -e "  ${COLOR_GREEN}– $1 (уже сделано)${COLOR_RESET}"; }

# ─── Обёртки ──────────────────────────────────────────────────

adb_su() { adb shell su -c "$1" 2>&1; }

cleanup_tmp() { rm -rf "$LOCAL_TMP_DIR" 2>/dev/null; adb_su "rm -f /sdcard/lspd_tmp.db*" >/dev/null 2>&1; }
trap cleanup_tmp EXIT

# ─── Общие функции ────────────────────────────────────────────

get_google_packages() {
    adb shell pm list packages 2>/dev/null | tr -d '\r' | sed 's/^package://' \
        | grep -E "^com\.google\.|^com\.android\.(vending|chrome)" | sort
}

# modules/ — после перезагрузки, modules_update/ — сразу после magisk --install-module
is_module_installed() {
    local module_id="$1"
    adb_su "[ -d /data/adb/modules/${module_id} ] && echo YES || echo NO" 2>/dev/null | grep -q "YES" && return 0
    adb_su "[ -d /data/adb/modules_update/${module_id} ] && echo YES || echo NO" 2>/dev/null | grep -q "YES" && return 0
    return 1
}

is_module_enabled() {
    local module_id="$1"
    is_module_installed "$module_id" || return 1
    ! adb_su "[ -f /data/adb/modules/${module_id}/disable ] && echo YES || echo NO" 2>/dev/null | grep -q "YES"
}

is_package_installed() {
    local pkg="$1"
    adb shell pm list packages 2>/dev/null | grep -q "^package:${pkg}$"
}

# Скачать LSPosed DB на хост для чтения/модификации
pull_lspd_db() {
    mkdir -p "$LOCAL_TMP_DIR"
    adb_su "cp ${LSPD_DB_PATH} /sdcard/lspd_tmp.db" >/dev/null 2>&1
    # WAL/SHM могут не существовать (удаляются после push_lspd_db)
    adb_su "cp ${LSPD_DB_PATH}-wal /sdcard/lspd_tmp.db-wal 2>/dev/null" >/dev/null 2>&1 || true
    adb_su "cp ${LSPD_DB_PATH}-shm /sdcard/lspd_tmp.db-shm 2>/dev/null" >/dev/null 2>&1 || true
    adb pull /sdcard/lspd_tmp.db "${LOCAL_TMP_DIR}/lspd.db" >/dev/null 2>&1
    adb pull /sdcard/lspd_tmp.db-wal "${LOCAL_TMP_DIR}/lspd.db-wal" >/dev/null 2>&1 || true
    adb pull /sdcard/lspd_tmp.db-shm "${LOCAL_TMP_DIR}/lspd.db-shm" >/dev/null 2>&1 || true
}

push_lspd_db() {
    # Чекпоинт WAL в основной файл
    sqlite3 "${LOCAL_TMP_DIR}/lspd.db" "PRAGMA wal_checkpoint(TRUNCATE);" >/dev/null 2>&1 || true
    adb push "${LOCAL_TMP_DIR}/lspd.db" /sdcard/lspd_tmp.db >/dev/null 2>&1
    adb_su "cp /sdcard/lspd_tmp.db ${LSPD_DB_PATH}" >/dev/null 2>&1
    # WAL/SHM не нужны после чекпоинта
    adb_su "rm -f ${LSPD_DB_PATH}-wal ${LSPD_DB_PATH}-shm" >/dev/null 2>&1
}

lspd_query() {
    sqlite3 "${LOCAL_TMP_DIR}/lspd.db" "$1" 2>/dev/null
}

# В Magisk 30+ Zygisk всегда включён (нет переключателя), DB может быть пуста
is_zygisk_enabled() {
    local magisk_ver_code
    magisk_ver_code=$(adb_su "magisk -V" 2>/dev/null | tr -cd '0-9' || true)
    # Magisk 30000+ = Zygisk всегда включён
    if [[ "${magisk_ver_code:-0}" -ge 30000 ]]; then
        return 0
    fi
    local db_val
    db_val=$(adb_su "magisk --sqlite \"SELECT value FROM settings WHERE key='zygisk'\"" 2>/dev/null | tr -cd '0-9' || true)
    [[ "${db_val:-0}" -eq 1 ]]
}

# Найти пакет re-packaged Magisk Manager
find_hidden_magisk_pkg() {
    adb_su "magisk --sqlite \"SELECT value FROM strings WHERE key='pkg'\"" 2>/dev/null | tr -d '\r' | grep -v "^$" || true
}

# ─── Предварительные проверки ─────────────────────────────────

preflight_checks() {
    log_step "Предварительные проверки"

    if ! command -v adb &>/dev/null; then
        log_err "adb не найден в PATH"
        exit 1
    fi
    log_ok "adb найден"

    if ! command -v sqlite3 &>/dev/null; then
        log_err "sqlite3 не найден в PATH (нужен для работы с LSPosed DB)"
        exit 1
    fi
    log_ok "sqlite3 найден"

    local device_count
    device_count=$(adb devices 2>/dev/null | grep -cw "device$" || true)
    if [[ "$device_count" -eq 0 ]]; then
        log_err "Нет подключённых устройств"
        exit 1
    elif [[ "$device_count" -gt 1 ]]; then
        log_err "Подключено несколько устройств (${device_count})"
        exit 1
    fi
    log_ok "Устройство подключено"

    local device_model device_android
    device_model=$(adb shell getprop ro.product.model 2>/dev/null | tr -d '\r')
    device_android=$(adb shell getprop ro.build.version.release 2>/dev/null | tr -d '\r')
    log_info "Модель: ${device_model} | Android ${device_android}"

    local root_check
    root_check=$(adb shell su -c "id" 2>/dev/null | tr -d '\r')
    if ! echo "$root_check" | grep -q "uid=0"; then
        log_err "Root-доступ недоступен"
        exit 1
    fi
    log_ok "Root подтверждён"

    local magisk_version
    magisk_version=$(adb_su "magisk -v" 2>/dev/null | tr -d '\r' || true)
    if [[ -z "$magisk_version" ]]; then
        log_err "Magisk не найден"
        exit 1
    fi
    log_ok "Magisk: ${magisk_version}"
}

# ══════════════════════════════════════════════════════════════
#  РЕЖИМ --check
# ══════════════════════════════════════════════════════════════

run_check_mode() {
    echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
    echo -e "${COLOR_BOLD}  Magisk Setup — диагностика состояния${COLOR_RESET}"
    echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"

    preflight_checks

    local check_ok=0 check_fail=0 check_warn=0

    ck_pass() { echo -e "  ${COLOR_GREEN}✔ $1${COLOR_RESET}"; ((check_ok++)) || true; }
    ck_fail() { echo -e "  ${COLOR_RED}✖ $1${COLOR_RESET}"; ((check_fail++)) || true; }
    ck_warn() { echo -e "  ${COLOR_YELLOW}⚠ $1${COLOR_RESET}"; ((check_warn++)) || true; }
    ck_info() { echo -e "  ${COLOR_CYAN}ℹ $1${COLOR_RESET}"; }

    # ─── Magisk Settings ──────────────────────────────────────

    log_step "Magisk Settings"

    if is_zygisk_enabled; then
        ck_pass "Zygisk включён"
    else
        ck_fail "Zygisk выключен"
    fi

    local denylist_val
    denylist_val=$(adb_su "magisk --sqlite \"SELECT value FROM settings WHERE key='denylist'\"" 2>/dev/null | tr -cd '0-9' || true)
    if [[ "${denylist_val:-0}" -eq 0 ]]; then
        ck_pass "DenyList enforcement отключён"
    else
        ck_fail "DenyList enforcement включён (должен быть отключён)"
    fi

    # ─── Модули Magisk ────────────────────────────────────────

    log_step "Модули Magisk"

    check_module_status() {
        local module_id="$1"
        local name="$2"

        if ! is_module_installed "$module_id"; then
            ck_fail "${name} — не установлен"
            return
        fi

        local disabled
        disabled=$(adb_su "[ -f /data/adb/modules/${module_id}/disable ] && echo YES || echo NO" | grep -c "YES" || true)
        local remove
        remove=$(adb_su "[ -f /data/adb/modules/${module_id}/remove ] && echo YES || echo NO" | grep -c "YES" || true)

        if [[ "$remove" -gt 0 ]]; then
            ck_fail "${name} — помечен для удаления"
        elif [[ "$disabled" -gt 0 ]]; then
            ck_warn "${name} — установлен, но ОТКЛЮЧЁН"
        else
            ck_pass "${name} — установлен и активен"
        fi
    }

    for module_id in "${MODULE_INSTALL_ORDER[@]}"; do
        check_module_status "$module_id" "${MODULE_NAMES[$module_id]}"
    done

    # ─── Приложения ───────────────────────────────────────────

    log_step "Приложения"

    for pkg in "${!APK_NAMES[@]}"; do
        local name="${APK_NAMES[$pkg]}"
        if is_package_installed "$pkg"; then
            ck_pass "${name} (${pkg})"
        else
            ck_fail "${name} (${pkg}) — не установлен"
        fi
    done

    # ─── DenyList ─────────────────────────────────────────────

    log_step "DenyList"

    local denylist_pkgs
    denylist_pkgs=$(adb_su "magisk --denylist ls" 2>/dev/null | cut -d'|' -f1 | sort -u || true)
    local denylist_count
    denylist_count=$(echo "$denylist_pkgs" | grep -c "." || true)

    local google_pkgs
    google_pkgs=$(get_google_packages)
    local google_total
    google_total=$(echo "$google_pkgs" | grep -c "." || true)

    local google_in_denylist=0
    local google_missing_denylist=""
    while IFS= read -r pkg; do
        [[ -z "$pkg" ]] && continue
        if echo "$denylist_pkgs" | grep -qx "$pkg"; then
            ((google_in_denylist++)) || true
        else
            google_missing_denylist+="    → ${pkg}"$'\n'
        fi
    done <<< "$google_pkgs"

    if [[ "$google_in_denylist" -eq "$google_total" ]]; then
        ck_pass "Все Google-пакеты в DenyList (${google_in_denylist}/${google_total})"
    else
        ck_fail "Google-пакеты в DenyList: ${google_in_denylist}/${google_total}"
        if [[ -n "$google_missing_denylist" ]]; then
            echo -e "${COLOR_RED}${google_missing_denylist}${COLOR_RESET}"
        fi
    fi

    ck_info "Всего пакетов в DenyList: ${denylist_count}"

    # ─── Tricky Store ─────────────────────────────────────────

    log_step "Tricky Store"

    local target_content
    target_content=$(adb_su "cat /data/adb/tricky_store/target.txt" 2>/dev/null | tr -d '\r' | grep -v '^$' || true)
    local target_count
    target_count=$(echo "$target_content" | grep -c "." || true)
    local cert_gen_count
    cert_gen_count=$(echo "$target_content" | grep -c '!$' || true)
    local expected_count=${#TRICKY_STORE_TARGETS[@]}

    if [[ "$target_count" -ge "$expected_count" ]]; then
        ck_pass "target.txt: ${target_count}/${expected_count} пакетов (cert generating: ${cert_gen_count})"
    elif [[ "$target_count" -gt 0 ]]; then
        ck_warn "target.txt: ${target_count}/${expected_count} пакетов (не хватает)"
    else
        ck_fail "target.txt пуст или отсутствует"
    fi

    # ─── LSPosed + HMAL ───────────────────────────────────────

    log_step "LSPosed + HMAL"

    local lspd_db_exists
    lspd_db_exists=$(adb_su "[ -f ${LSPD_DB_PATH} ] && echo YES || echo NO" | grep -c "YES" || true)

    if [[ "$lspd_db_exists" -eq 0 ]]; then
        ck_fail "LSPosed DB не найдена"
    else
        ck_pass "LSPosed DB найдена"

        pull_lspd_db

        local hmal_in_lspd
        hmal_in_lspd=$(lspd_query "SELECT mid, enabled FROM modules WHERE module_pkg_name='com.google.android.hmal'" || true)

        if [[ -z "$hmal_in_lspd" ]]; then
            ck_fail "HMAL не активирован в LSPosed"
        else
            local hmal_mid hmal_enabled
            hmal_mid=$(echo "$hmal_in_lspd" | cut -d'|' -f1)
            hmal_enabled=$(echo "$hmal_in_lspd" | cut -d'|' -f2)

            if [[ "$hmal_enabled" -eq 1 ]]; then
                ck_pass "HMAL активирован в LSPosed (mid=${hmal_mid})"
            else
                ck_warn "HMAL зарегистрирован в LSPosed, но ОТКЛЮЧЁН"
            fi

            local hmal_scope_apps
            hmal_scope_apps=$(lspd_query "SELECT app_pkg_name FROM scope WHERE mid=${hmal_mid} ORDER BY app_pkg_name" || true)
            local hmal_scope_count
            hmal_scope_count=$(echo "$hmal_scope_apps" | grep -c "." || true)

            if [[ "$hmal_scope_count" -gt 5 ]]; then
                ck_pass "HMAL scope: ${hmal_scope_count} приложений"
            elif [[ "$hmal_scope_count" -gt 0 ]]; then
                ck_warn "HMAL scope: только ${hmal_scope_count} приложений"
            else
                ck_fail "HMAL scope пуст — не настроен"
            fi

            if [[ -n "$hmal_scope_apps" ]]; then
                while IFS= read -r scope_pkg; do
                    [[ -z "$scope_pkg" ]] && continue
                    echo -e "    ${COLOR_CYAN}→ ${scope_pkg}${COLOR_RESET}"
                done <<< "$hmal_scope_apps"
            fi
        fi

        # Показать все модули LSPosed
        ck_info "Модули LSPosed:"
        lspd_query "SELECT module_pkg_name, CASE WHEN enabled=1 THEN 'ON' ELSE 'OFF' END FROM modules" \
            | while IFS='|' read -r mpkg mstate; do
                echo -e "    ${COLOR_CYAN}→ ${mpkg} [${mstate}]${COLOR_RESET}"
            done
    fi

    # ─── HMAL blacklist ───────────────────────────────────────

    log_step "HMAL Blacklist (скрытые приложения)"

    # Динамический blacklist: проверяем, какие root/mod пакеты установлены
    local hidden_magisk_pkg
    hidden_magisk_pkg=$(find_hidden_magisk_pkg)

    local installed_blacklist=()
    for pkg in "${HMAL_BLACKLIST_STATIC[@]}"; do
        if is_package_installed "$pkg"; then
            installed_blacklist+=("$pkg")
        fi
    done
    if [[ -n "$hidden_magisk_pkg" ]] && is_package_installed "$hidden_magisk_pkg"; then
        installed_blacklist+=("$hidden_magisk_pkg")
    fi

    ck_info "Root/mod-приложения на устройстве (должны быть скрыты):"
    for pkg in "${installed_blacklist[@]}"; do
        echo -e "    ${COLOR_CYAN}→ ${pkg}${COLOR_RESET}"
    done

    if [[ ${#installed_blacklist[@]} -eq 0 ]]; then
        ck_info "Root/mod-приложения не найдены"
    fi

    # ─── Итог ─────────────────────────────────────────────────

    echo ""
    echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
    echo -e "${COLOR_BOLD}  Итог диагностики${COLOR_RESET}"
    echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
    echo -e "  ${COLOR_GREEN}Готово:       ${check_ok}${COLOR_RESET}"
    echo -e "  ${COLOR_RED}Не готово:    ${check_fail}${COLOR_RESET}"
    echo -e "  ${COLOR_YELLOW}Внимание:     ${check_warn}${COLOR_RESET}"

    echo ""
    if [[ "$check_fail" -eq 0 && "$check_warn" -eq 0 ]]; then
        echo -e "  ${COLOR_GREEN}${COLOR_BOLD}▶ Всё настроено и готово к работе${COLOR_RESET}"
    elif [[ "$check_fail" -eq 0 ]]; then
        echo -e "  ${COLOR_YELLOW}${COLOR_BOLD}▶ Почти готово — обратите внимание на предупреждения${COLOR_RESET}"
    else
        echo -e "  ${COLOR_RED}${COLOR_BOLD}▶ Требуется настройка (запустите без --check)${COLOR_RESET}"
    fi
    echo ""

    exit 0
}

# ══════════════════════════════════════════════════════════════
#  РОУТИНГ
# ══════════════════════════════════════════════════════════════

if $CHECK_ONLY; then
    run_check_mode
fi

# ══════════════════════════════════════════════════════════════
#  РЕЖИМ НАСТРОЙКИ
# ══════════════════════════════════════════════════════════════

echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
echo -e "${COLOR_BOLD}  Magisk Setup — настройка модулей и приложений${COLOR_RESET}"
echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"

preflight_checks

# Проверяем наличие всех файлов
if [[ ! -d "$MODULES_DIR" ]]; then
    log_err "Папка modules/ не найдена: ${MODULES_DIR}"
    exit 1
fi

missing_files=()
for module_id in "${!MODULE_FILES[@]}"; do
    [[ ! -f "${MODULES_DIR}/${MODULE_FILES[$module_id]}" ]] && missing_files+=("${MODULE_FILES[$module_id]}")
done
for pkg in "${!APK_FILES[@]}"; do
    [[ ! -f "${MODULES_DIR}/${APK_FILES[$pkg]}" ]] && missing_files+=("${APK_FILES[$pkg]}")
done

if [[ ${#missing_files[@]} -gt 0 ]]; then
    log_err "Не найдены файлы в modules/:"
    for f in "${missing_files[@]}"; do
        echo -e "    ${COLOR_RED}→ ${f}${COLOR_RESET}"
    done
    exit 1
fi
log_ok "Все файлы модулей и APK найдены"

# ──────────────────────────────────────────────────────────────
#  ШАГ 1: Настройка Magisk (Zygisk, DenyList)
# ──────────────────────────────────────────────────────────────

log_step "Шаг 1: Настройка Magisk"

if is_zygisk_enabled; then
    log_skip "Zygisk включён"
else
    adb_su "magisk --sqlite \"REPLACE INTO settings (key,value) VALUES ('zygisk',1)\"" >/dev/null 2>&1
    log_ok "Zygisk включён"
    ((CHANGES_MADE++)) || true
fi

denylist_current=$(adb_su "magisk --sqlite \"SELECT value FROM settings WHERE key='denylist'\"" 2>/dev/null | tr -cd '0-9' || true)
if [[ "${denylist_current:-0}" -eq 0 ]]; then
    log_skip "DenyList enforcement отключён"
else
    adb_su "magisk --sqlite \"REPLACE INTO settings (key,value) VALUES ('denylist',0)\"" >/dev/null 2>&1
    log_ok "DenyList enforcement отключён"
    ((CHANGES_MADE++)) || true
fi

# ──────────────────────────────────────────────────────────────
#  ШАГ 2: Установка модулей Magisk
# ──────────────────────────────────────────────────────────────

log_step "Шаг 2: Установка модулей Magisk"

install_module() {
    local module_id="$1"
    local filename="${MODULE_FILES[$module_id]}"
    local name="${MODULE_NAMES[$module_id]}"
    local local_path="${MODULES_DIR}/${filename}"
    local device_path="${DEVICE_TMP}/${filename}"

    if is_module_installed "$module_id"; then
        local disabled
        disabled=$(adb_su "[ -f /data/adb/modules/${module_id}/disable ] && echo YES || echo NO" | grep -c "YES" || true)
        if [[ "$disabled" -gt 0 ]]; then
            adb_su "rm -f /data/adb/modules/${module_id}/disable" >/dev/null 2>&1
            log_ok "${name} — был отключён, включён обратно"
            ((CHANGES_MADE++)) || true
        else
            log_skip "${name} (${module_id})"
        fi
        return
    fi

    log_info "${name} — загрузка на устройство..."
    adb push "$local_path" "$device_path" >/dev/null 2>&1

    log_info "${name} — установка..."
    local result
    result=$(adb_su "magisk --install-module ${device_path}" 2>&1)

    if echo "$result" | grep -qi "success\|done"; then
        log_ok "${name} — установлен"
        ((CHANGES_MADE++)) || true
    else
        log_err "${name} — ошибка: $(echo "$result" | tail -1)"
    fi

    adb_su "rm -f ${device_path}" >/dev/null 2>&1
}

for module_id in "${MODULE_INSTALL_ORDER[@]}"; do
    install_module "$module_id"
done

# ──────────────────────────────────────────────────────────────
#  ШАГ 3: Установка APK приложений
# ──────────────────────────────────────────────────────────────

log_step "Шаг 3: Установка приложений"

for pkg in "${!APK_FILES[@]}"; do
    filename="${APK_FILES[$pkg]}"
    name="${APK_NAMES[$pkg]}"
    local_path="${MODULES_DIR}/${filename}"

    if is_package_installed "$pkg"; then
        log_skip "${name} (${pkg})"
    else
        log_info "${name} — установка..."
        result=$(adb install "$local_path" 2>&1)

        if echo "$result" | grep -qi "success"; then
            log_ok "${name} (${pkg})"
            ((CHANGES_MADE++)) || true
        else
            log_err "${name} — ошибка: $(echo "$result" | tail -1)"
        fi
    fi
done

# ──────────────────────────────────────────────────────────────
#  ШАГ 4: Настройка DenyList
# ──────────────────────────────────────────────────────────────

log_step "Шаг 4: Настройка DenyList (Google-пакеты)"

google_packages=$(get_google_packages)

if [[ -z "$google_packages" ]]; then
    log_warn "Не найдено Google-пакетов на устройстве"
else
    current_denylist=$(adb_su "magisk --denylist ls" 2>/dev/null | cut -d'|' -f1 | sort -u || true)

    added_count=0
    skipped_count=0
    denylist_script=""

    while IFS= read -r pkg; do
        [[ -z "$pkg" ]] && continue
        if echo "$current_denylist" | grep -qx "$pkg"; then
            ((skipped_count++)) || true
        else
            denylist_script+="magisk --denylist add ${pkg}"$'\n'
            ((added_count++)) || true
        fi
    done <<< "$google_packages"

    if [[ -n "$denylist_script" ]]; then
        mkdir -p "$LOCAL_TMP_DIR"
        echo "$denylist_script" > "${LOCAL_TMP_DIR}/denylist_add.sh"
        adb push "${LOCAL_TMP_DIR}/denylist_add.sh" /data/local/tmp/denylist_add.sh >/dev/null 2>&1
        adb_su "sh /data/local/tmp/denylist_add.sh" >/dev/null 2>&1 || true
        adb_su "rm -f /data/local/tmp/denylist_add.sh" >/dev/null 2>&1
        ((CHANGES_MADE++)) || true
    fi

    total_packages=$(echo "$google_packages" | grep -c "." || true)
    log_ok "DenyList: ${total_packages} пакетов (добавлено: ${added_count}, уже было: ${skipped_count})"
fi

# ──────────────────────────────────────────────────────────────
#  ШАГ 5: Настройка Tricky Store
# ──────────────────────────────────────────────────────────────

log_step "Шаг 5: Настройка Tricky Store (cert generating)"

tricky_store_dir="/data/adb/tricky_store"
target_file="${tricky_store_dir}/target.txt"

adb_su "mkdir -p ${tricky_store_dir}" >/dev/null 2>&1

new_targets=""
for pkg in "${TRICKY_STORE_TARGETS[@]}"; do
    new_targets+="${pkg}!"$'\n'
done
new_targets=$(echo "$new_targets" | grep -v '^$' | sort)

current_targets=$(adb_su "cat ${target_file}" 2>/dev/null | tr -d '\r' | grep -v '^$' | sort || true)

if [[ "$current_targets" == "$new_targets" ]]; then
    log_skip "target.txt (${#TRICKY_STORE_TARGETS[@]} пакетов)"
else
    mkdir -p "$LOCAL_TMP_DIR"
    echo "$new_targets" > "${LOCAL_TMP_DIR}/target.txt"
    adb push "${LOCAL_TMP_DIR}/target.txt" /sdcard/target_tmp.txt >/dev/null 2>&1
    adb_su "cp /sdcard/target_tmp.txt ${target_file} && rm -f /sdcard/target_tmp.txt" >/dev/null 2>&1
    log_ok "target.txt обновлён (${#TRICKY_STORE_TARGETS[@]} пакетов, cert generating)"
    ((CHANGES_MADE++)) || true
fi

# ──────────────────────────────────────────────────────────────
#  ШАГ 6: Активация HMAL в LSPosed (ручной шаг)
# ──────────────────────────────────────────────────────────────

log_step "Шаг 6: Активация HMAL в LSPosed (вручную)"

# LSPosed daemon держит DB в памяти — прямая модификация через adb ненадёжна.
# Активацию модулей нужно делать через LSPosed Manager.
lspd_db_exists=$(adb_su "[ -f ${LSPD_DB_PATH} ] && echo YES || echo NO" | grep -c "YES" || true)

if [[ "$lspd_db_exists" -gt 0 ]]; then
    pull_lspd_db
    hmal_in_lspd=$(lspd_query "SELECT mid, enabled FROM modules WHERE module_pkg_name='com.google.android.hmal'" || true)

    if [[ -n "$hmal_in_lspd" ]]; then
        hmal_enabled=$(echo "$hmal_in_lspd" | cut -d'|' -f2)
        if [[ "${hmal_enabled:-0}" -eq 1 ]]; then
            hmal_scope_count=$(lspd_query "SELECT COUNT(*) FROM scope WHERE mid=$(echo "$hmal_in_lspd" | cut -d'|' -f1)" || echo "0")
            log_ok "HMAL активирован в LSPosed (scope: ${hmal_scope_count} приложений)"
        else
            log_warn "HMAL зарегистрирован в LSPosed, но ВЫКЛЮЧЕН — включите в LSPosed Manager"
        fi
    else
        log_warn "HMAL не активирован в LSPosed"
        log_info "Откройте LSPosed Manager → Модули → включите HMAL"
        log_info "Scope: добавьте system + все Google-приложения"
    fi
else
    if is_module_installed "zygisk_lsposed"; then
        log_warn "LSPosed установлен, но DB ещё нет — нужна перезагрузка"
    else
        log_err "LSPosed не установлен"
    fi
    log_info "После перезагрузки: LSPosed Manager → Модули → включите HMAL"
    log_info "Scope: добавьте system + все Google-приложения"
fi

# ──────────────────────────────────────────────────────────────
#  ШАГ 7: Конфигурация HMAL (blacklist-шаблон)
# ──────────────────────────────────────────────────────────────

log_step "Шаг 7: HMAL — шаблон чёрного списка"

if ! is_package_installed "com.google.android.hmal"; then
    log_err "HMAL не установлен — невозможно настроить шаблон"
else
    # Собираем динамический blacklist (только реально установленные)
    hmal_blacklist=()
    for pkg in "${HMAL_BLACKLIST_STATIC[@]}"; do
        if is_package_installed "$pkg"; then
            hmal_blacklist+=("$pkg")
        fi
    done

    # Re-packaged Magisk Manager
    hidden_magisk_pkg=$(find_hidden_magisk_pkg)
    if [[ -n "$hidden_magisk_pkg" ]] && is_package_installed "$hidden_magisk_pkg"; then
        hmal_blacklist+=("$hidden_magisk_pkg")
    fi

    # LSPosed manager (может быть встроен в модуль)
    if is_package_installed "org.lsposed.manager"; then
        hmal_blacklist+=("org.lsposed.manager")
    fi

    log_info "Приложения для скрытия (${#hmal_blacklist[@]}):"
    for pkg in "${hmal_blacklist[@]}"; do
        echo -e "    ${COLOR_CYAN}→ ${pkg}${COLOR_RESET}"
    done

    # Формируем JSON — только шаблон invisible apps, без applied apps (scope)
    # Applied apps (кому скрывать) настраиваются через HMAL UI
    blacklist_json="["
    first=true
    for pkg in "${hmal_blacklist[@]}"; do
        $first && first=false || blacklist_json+=","
        blacklist_json+="\"${pkg}\""
    done
    blacklist_json+="]"

    config_json="{\"configVersion\":90,\"forceMountData\":false,\"templates\":{\"Root & Mods\":{\"isWhitelist\":false,\"appList\":${blacklist_json}}}}"

    # Запускаем HMAL для создания data-директории
    hmal_data_dir="/data/data/com.google.android.hmal"
    hmal_data_exists=$(adb_su "[ -d ${hmal_data_dir}/files ] && echo YES || echo NO" | grep -c "YES" || true)

    if [[ "$hmal_data_exists" -eq 0 ]]; then
        log_info "Запуск HMAL для инициализации..."
        adb shell am start -n "com.google.android.hmal/.ui.activity.MainActivity" >/dev/null 2>&1 || true
        sleep 3
        adb shell am force-stop "com.google.android.hmal" >/dev/null 2>&1 || true
    fi

    # config.json в files/ (реальный путь хранения HMAL 4.x)
    hmal_files_dir="${hmal_data_dir}/files"
    adb_su "mkdir -p ${hmal_files_dir}" >/dev/null 2>&1

    mkdir -p "$LOCAL_TMP_DIR"
    echo "$config_json" > "${LOCAL_TMP_DIR}/hmal_config.json"
    adb push "${LOCAL_TMP_DIR}/hmal_config.json" /sdcard/hmal_config_tmp.json >/dev/null 2>&1
    adb_su "cp /sdcard/hmal_config_tmp.json ${hmal_files_dir}/config.json && rm -f /sdcard/hmal_config_tmp.json" >/dev/null 2>&1

    hmal_uid=$(adb shell dumpsys package com.google.android.hmal 2>/dev/null | grep "userId=" | head -1 | grep -o '[0-9]*' | head -1 || true)
    if [[ -n "$hmal_uid" ]]; then
        adb_su "chown ${hmal_uid}:${hmal_uid} ${hmal_files_dir}/config.json" >/dev/null 2>&1
        adb_su "chmod 660 ${hmal_files_dir}/config.json" >/dev/null 2>&1
    fi

    log_ok "HMAL config.json записан (шаблон 'Root & Mods', ${#hmal_blacklist[@]} скрытых приложений)"
    ((CHANGES_MADE++)) || true
fi

# ──────────────────────────────────────────────────────────────
#  ШАГ 8: Верификация
# ──────────────────────────────────────────────────────────────

log_step "Шаг 8: Верификация"

verify_ok=0
verify_fail=0

verify_check() {
    local description="$1"
    local passed="$2"
    if [[ "$passed" == "true" ]]; then
        log_ok "PASS: ${description}"
        ((verify_ok++)) || true
    else
        log_err "FAIL: ${description}"
        ((verify_fail++)) || true
    fi
}

verify_check "Zygisk включён" "$( is_zygisk_enabled && echo true || echo false )"

denylist_val=$(adb_su "magisk --sqlite \"SELECT value FROM settings WHERE key='denylist'\"" 2>/dev/null | tr -cd '0-9' || true)
verify_check "DenyList enforcement отключён" "$( [[ "${denylist_val:-0}" -eq 0 ]] && echo true || echo false )"

for module_id in "${MODULE_INSTALL_ORDER[@]}"; do
    verify_check "Модуль ${MODULE_NAMES[$module_id]}" "$( is_module_enabled "$module_id" && echo true || echo false )"
done

denylist_count=$(adb_su "magisk --denylist ls" 2>/dev/null | cut -d'|' -f1 | sort -u | wc -l || true)
denylist_count=${denylist_count:-0}
verify_check "DenyList (${denylist_count} пакетов)" "$( [[ "$denylist_count" -gt 5 ]] && echo true || echo false )"

target_count=$(adb_su "cat ${target_file} 2>/dev/null | grep -c ." 2>/dev/null | tr -cd '0-9' || true)
target_count=${target_count:-0}
verify_check "Tricky Store targets (${target_count}/${#TRICKY_STORE_TARGETS[@]})" "$( [[ "$target_count" -ge "${#TRICKY_STORE_TARGETS[@]}" ]] && echo true || echo false )"

for pkg in "${!APK_NAMES[@]}"; do
    verify_check "${APK_NAMES[$pkg]}" "$( is_package_installed "$pkg" && echo true || echo false )"
done

# ─── Итоги ─────────────────────────────────────────────────────

echo ""
echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
echo -e "${COLOR_BOLD}  Результат${COLOR_RESET}"
echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
echo -e "  Верификация:  ${COLOR_GREEN}${verify_ok} passed${COLOR_RESET}  ${COLOR_RED}${verify_fail} failed${COLOR_RESET}"
echo -e "  Изменений:    ${CHANGES_MADE}"
echo -e "  Ошибок:       ${ERRORS}"
echo -e "  Предупр.:     ${WARNINGS}"

if [[ "$verify_fail" -gt 0 ]]; then
    echo ""
    log_warn "Есть проблемы — проверьте вывод выше."
fi

# ─── Перезагрузка ──────────────────────────────────────────────

if [[ "$CHANGES_MADE" -gt 0 ]]; then
    if $SKIP_REBOOT; then
        echo ""
        log_info "Перезагрузка пропущена (--no-reboot)."
        log_info "Для активации: adb reboot"
    else
        echo ""
        log_step "Перезагрузка устройства"
        log_info "Модули и LSPosed активируются после загрузки."
        log_info "Перезагрузка через 3 секунды... (Ctrl+C для отмены)"
        sleep 3
        adb reboot 2>/dev/null
        log_ok "Команда на перезагрузку отправлена"
    fi
else
    echo ""
    log_info "Изменений нет — перезагрузка не требуется."
fi

echo ""
echo -e "${COLOR_BOLD}После перезагрузки:${COLOR_RESET}"
echo "  1. LSPosed Manager → Модули → включить HMAL"
echo "     Scope: system + все Google-приложения"
echo "  2. Открыть HMAL → шаблон 'Root & Mods' → назначить applied apps"
echo "  3. Запустить Key Attestation → проверить attestation"
echo "  4. Запустить SPIC → проверить Play Integrity"
echo "  5. Запустить Native Detector → убедиться что root скрыт"
echo ""
