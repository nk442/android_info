#!/usr/bin/env bash
set -euo pipefail

# ──────────────────────────────────────────────────────────────
#  Скрипт полной очистки Android-устройства перед регистрацией
#  нового Google-аккаунта. Требует: adb, root на устройстве.
# ──────────────────────────────────────────────────────────────

readonly COLOR_GREEN="\033[0;32m"
readonly COLOR_RED="\033[0;31m"
readonly COLOR_YELLOW="\033[0;33m"
readonly COLOR_CYAN="\033[0;36m"
readonly COLOR_BOLD="\033[1m"
readonly COLOR_RESET="\033[0m"

ERRORS=0
WARNINGS=0
SKIP_REBOOT=false
DRY_RUN=false
CHECK_ONLY=false

usage() {
    cat <<'HELP'
Android Device Cleanup — подготовка устройства к регистрации нового Google-аккаунта.

Использование:
  ./device_cleanup.sh [опции]

Режимы:
  (без флагов)     Полная очистка устройства + перезагрузка
  --check          Только диагностика состояния (read-only, ничего не меняет)

Опции:
  --no-reboot      Не перезагружать устройство после очистки
  --dry-run        Показать команды без выполнения (для проверки)
  -h, --help       Показать эту справку

Что делает очистка:
  1. Удаляет Google-аккаунты (accounts_ce.db, Account Manager)
  2. Очищает Google-сервисы (GMS, GSF, Play Store, Ads, Carrier Services)
  3. Очищает целевые приложения (Gmail, YouTube, Chrome, WebView)
  4. Удаляет Firebase / FCM токены
  5. Сбрасывает Android ID (SSAID) — удаляет settings_ssaid.xml
  6. Останавливает Google-процессы
  7. Верифицирует результат
  8. Перезагружает устройство (если не указан --no-reboot)

Что делает --check:
  Проверяет текущее состояние устройства без каких-либо изменений:
  - Наличие залогиненных Google-аккаунтов
  - Состояние SSAID (сброшен / нет)
  - Объём данных Google-сервисов и целевых приложений (db, cache, prefs)
  - Наличие FCM/Push баз данных
  - Итоговый вердикт: ГОТОВО / НЕ ГОТОВО к регистрации

Требования:
  - adb в PATH
  - Одно подключённое Android-устройство с USB-отладкой
  - Root-доступ (su) на устройстве

Примеры:
  ./device_cleanup.sh              # очистка + перезагрузка
  ./device_cleanup.sh --no-reboot  # очистка без перезагрузки
  ./device_cleanup.sh --check      # только проверка состояния
  ./device_cleanup.sh --dry-run    # сухой прогон (ничего не выполняется)
HELP
    exit 0
}

for arg in "$@"; do
    case "$arg" in
        --check)     CHECK_ONLY=true ;;
        --no-reboot) SKIP_REBOOT=true ;;
        --dry-run)   DRY_RUN=true ;;
        -h|--help)   usage ;;
        *) echo "Неизвестный аргумент: $arg"; usage ;;
    esac
done

# ─── Логирование ──────────────────────────────────────────────

log_step() {
    echo -e "\n${COLOR_BOLD}${COLOR_CYAN}▶ $1${COLOR_RESET}"
}

log_ok() {
    echo -e "  ${COLOR_GREEN}✔ $1${COLOR_RESET}"
}

log_warn() {
    echo -e "  ${COLOR_YELLOW}⚠ $1${COLOR_RESET}"
    ((WARNINGS++)) || true
}

log_err() {
    echo -e "  ${COLOR_RED}✖ $1${COLOR_RESET}"
    ((ERRORS++)) || true
}

log_info() {
    echo -e "  ${COLOR_CYAN}ℹ $1${COLOR_RESET}"
}

# ─── Обёртка над adb shell su ─────────────────────────────────

adb_su() {
    if $DRY_RUN; then
        echo "  [dry-run] adb shell su -c \"$1\""
        return 0
    fi
    adb shell su -c "$1" 2>&1
}

adb_cmd() {
    if $DRY_RUN; then
        echo "  [dry-run] adb $*"
        return 0
    fi
    adb "$@" 2>&1
}

# ─── Очистка пакета (pm clear) ────────────────────────────────

clear_package() {
    local package="$1"
    local label="$2"

    local installed
    installed=$(adb shell pm list packages 2>/dev/null | grep -c "^package:${package}$" || true)

    if [[ "$installed" -eq 0 ]]; then
        log_warn "${label} (${package}) — не установлен, пропуск"
        return
    fi

    local result
    result=$(adb_su "pm clear ${package}")

    if echo "$result" | grep -qi "success"; then
        log_ok "${label} (${package})"
    else
        log_err "${label} (${package}) — ${result}"
    fi
}

# ─── Force-stop пакета ────────────────────────────────────────

force_stop_package() {
    local package="$1"
    local label="$2"
    adb_su "am force-stop ${package}" >/dev/null 2>&1
    log_ok "Остановлен: ${label} (${package})"
}

# ─── Удаление файла на устройстве ─────────────────────────────

remove_file() {
    local filepath="$1"
    local label="$2"

    local exists
    exists=$(adb_su "[ -f '${filepath}' ] && echo YES || echo NO")

    if echo "$exists" | grep -q "YES"; then
        adb_su "rm -f '${filepath}'" >/dev/null 2>&1
        log_ok "${label} — удалён"
    else
        log_info "${label} — уже отсутствует"
    fi
}

# ─── Удаление директории/файлов по маске ──────────────────────

remove_path() {
    local filepath="$1"
    local label="$2"
    adb_su "rm -rf ${filepath}" >/dev/null 2>&1
    log_ok "${label} — очищено"
}

# ─── Предварительные проверки (общие для всех режимов) ─────────

preflight_checks() {
    log_step "Предварительные проверки"

    if ! command -v adb &>/dev/null; then
        log_err "adb не найден в PATH. Установите Android Platform Tools."
        exit 1
    fi
    log_ok "adb найден: $(command -v adb)"

    device_count=$(adb devices 2>/dev/null | grep -cw "device$" || true)

    if [[ "$device_count" -eq 0 ]]; then
        log_err "Нет подключённых устройств. Подключите устройство и включите USB-отладку."
        exit 1
    elif [[ "$device_count" -gt 1 ]]; then
        log_err "Подключено несколько устройств (${device_count}). Оставьте одно."
        exit 1
    fi
    log_ok "Устройство подключено (1 шт.)"

    device_model=$(adb shell getprop ro.product.model 2>/dev/null | tr -d '\r')
    device_android=$(adb shell getprop ro.build.version.release 2>/dev/null | tr -d '\r')
    device_serial=$(adb get-serialno 2>/dev/null | tr -d '\r')
    log_info "Модель: ${device_model} | Android ${device_android} | S/N: ${device_serial}"

    root_check=$(adb shell su -c "id" 2>/dev/null | tr -d '\r')
    if echo "$root_check" | grep -q "uid=0"; then
        log_ok "Root-доступ подтверждён"
    else
        log_err "Root-доступ недоступен (su не работает). Скрипту нужен root."
        exit 1
    fi
}

# ─── Режим --check: только диагностика ─────────────────────────

run_check_mode() {
    echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
    echo -e "${COLOR_BOLD}  Android Device Check — диагностика состояния${COLOR_RESET}"
    echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"

    preflight_checks

    local check_ok=0
    local check_fail=0
    local check_warn=0

    check_pass() {
        echo -e "  ${COLOR_GREEN}✔ $1${COLOR_RESET}"
        ((check_ok++)) || true
    }

    check_fail_fn() {
        echo -e "  ${COLOR_RED}✖ $1${COLOR_RESET}"
        ((check_fail++)) || true
    }

    check_warn_fn() {
        echo -e "  ${COLOR_YELLOW}⚠ $1${COLOR_RESET}"
        ((check_warn++)) || true
    }

    # ─── Google-аккаунты ───────────────────────────────────────

    log_step "Google-аккаунты"

    local google_accounts
    google_accounts=$(adb shell dumpsys account 2>/dev/null | grep -i "Account {" | grep -i "google" || true)
    local google_count
    google_count=$(echo "$google_accounts" | grep -c "Account {" 2>/dev/null || true)

    if [[ "$google_count" -eq 0 || -z "$google_accounts" ]]; then
        check_pass "Нет привязанных Google-аккаунтов"
    else
        check_fail_fn "Найдено Google-аккаунтов: ${google_count}"
        echo "$google_accounts" | while IFS= read -r line; do
            echo -e "    ${COLOR_RED}→ ${line}${COLOR_RESET}"
        done
    fi

    local acc_db_exists
    acc_db_exists=$(adb_su "[ -f /data/system_ce/0/accounts_ce.db ] && echo YES || echo NO" | grep -c "YES" || true)
    if [[ "$acc_db_exists" -eq 0 ]]; then
        check_pass "accounts_ce.db отсутствует"
    else
        check_fail_fn "accounts_ce.db присутствует — аккаунты не удалены"
    fi

    # ─── SSAID ─────────────────────────────────────────────────

    log_step "Android ID (SSAID)"

    local ssaid_value
    ssaid_value=$(adb_su "settings get secure android_id" 2>/dev/null | tr -d '\r' || echo "")
    echo -e "  ${COLOR_CYAN}ℹ Текущий Android ID: ${ssaid_value:-н/д}${COLOR_RESET}"

    local ssaid_file_exists
    ssaid_file_exists=$(adb_su "[ -f /data/system/users/0/settings_ssaid.xml ] && echo YES || echo NO" | grep -c "YES" || true)
    if [[ "$ssaid_file_exists" -eq 0 ]]; then
        check_pass "settings_ssaid.xml отсутствует (ожидает перезагрузку для нового ID)"
    else
        check_warn_fn "settings_ssaid.xml присутствует (ID не сброшен)"
    fi

    # ─── Данные Google-сервисов ────────────────────────────────

    log_step "Данные Google-сервисов"

    check_package_data() {
        local package="$1"
        local label="$2"

        local installed
        installed=$(adb shell pm list packages 2>/dev/null | grep -c "^package:${package}$" || true)
        if [[ "$installed" -eq 0 ]]; then
            echo -e "  ${COLOR_CYAN}ℹ ${label} (${package}) — не установлен${COLOR_RESET}"
            return
        fi

        local cache_size
        cache_size=$(adb_su "du -s /data/data/${package}/cache/ 2>/dev/null" | awk '{print $1}' || echo "0")
        cache_size=$(echo "${cache_size}" | tr -cd '0-9')
        cache_size=${cache_size:-0}

        local db_size
        db_size=$(adb_su "du -s /data/data/${package}/databases/ 2>/dev/null" | awk '{print $1}' || echo "0")
        db_size=$(echo "${db_size}" | tr -cd '0-9')
        db_size=${db_size:-0}

        local sp_size
        sp_size=$(adb_su "du -s /data/data/${package}/shared_prefs/ 2>/dev/null" | awk '{print $1}' || echo "0")
        sp_size=$(echo "${sp_size}" | tr -cd '0-9')
        sp_size=${sp_size:-0}

        local total=$((cache_size + db_size + sp_size))

        if [[ "$total" -le 10 ]]; then
            check_pass "${label} — чисто (db:${db_size} cache:${cache_size} prefs:${sp_size} KB)"
        else
            check_fail_fn "${label} — есть данные (db:${db_size} cache:${cache_size} prefs:${sp_size} KB)"
        fi
    }

    check_package_data "com.google.android.gms"            "Google Play Services"
    check_package_data "com.google.android.gsf"            "Google Services Framework"
    check_package_data "com.android.vending"               "Google Play Store"
    check_package_data "com.google.android.gsf.login"      "Account Manager Login"
    check_package_data "com.google.android.adservices.api"  "Google Ads Services"
    check_package_data "com.google.android.ims"            "Google Carrier Services"

    # ─── Целевые приложения ────────────────────────────────────

    log_step "Целевые приложения"

    check_package_data "com.google.android.gm"       "Gmail"
    check_package_data "com.google.android.youtube"  "YouTube"
    check_package_data "com.android.chrome"          "Chrome"
    check_package_data "com.google.android.webview"  "Android WebView"
    check_package_data "com.chrome.beta"             "Chrome Beta"
    check_package_data "com.chrome.dev"              "Chrome Dev"

    # ─── Firebase / FCM ───────────────────────────────────────

    log_step "Firebase / FCM"

    local fcm_count
    fcm_count=$(adb_su "ls /data/data/com.google.android.gms/databases/fcm* 2>/dev/null | wc -l" | tr -cd '0-9' || echo "0")
    fcm_count=${fcm_count:-0}

    local push_count
    push_count=$(adb_su "ls /data/data/com.google.android.gms/databases/push* 2>/dev/null | wc -l" | tr -cd '0-9' || echo "0")
    push_count=${push_count:-0}

    if [[ "$fcm_count" -eq 0 ]]; then
        check_pass "FCM базы данных отсутствуют"
    else
        check_fail_fn "FCM базы данных присутствуют (файлов: ${fcm_count})"
    fi

    if [[ "$push_count" -eq 0 ]]; then
        check_pass "Push базы данных отсутствуют"
    else
        check_fail_fn "Push базы данных присутствуют (файлов: ${push_count})"
    fi

    # ─── GMS процессы ──────────────────────────────────────────

    log_step "Процессы"

    local gms_running
    gms_running=$(adb shell ps 2>/dev/null | grep -c "com.google.android.gms" || true)
    if [[ "$gms_running" -eq 0 ]]; then
        check_pass "GMS процессы не запущены"
    else
        check_warn_fn "GMS процессы запущены (${gms_running} шт.) — нормально, если устройство не перезагружалось"
    fi

    # ─── Итог ──────────────────────────────────────────────────

    echo ""
    echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
    echo -e "${COLOR_BOLD}  Итог диагностики${COLOR_RESET}"
    echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
    echo -e "  ${COLOR_GREEN}Чисто:        ${check_ok}${COLOR_RESET}"
    echo -e "  ${COLOR_RED}Не очищено:   ${check_fail}${COLOR_RESET}"
    echo -e "  ${COLOR_YELLOW}Внимание:     ${check_warn}${COLOR_RESET}"

    echo ""
    if [[ "$check_fail" -eq 0 && "$check_warn" -eq 0 ]]; then
        echo -e "  ${COLOR_GREEN}${COLOR_BOLD}▶ Устройство ГОТОВО к регистрации нового Google-аккаунта${COLOR_RESET}"
    elif [[ "$check_fail" -eq 0 ]]; then
        echo -e "  ${COLOR_YELLOW}${COLOR_BOLD}▶ Устройство ПОЧТИ готово — обратите внимание на предупреждения${COLOR_RESET}"
    else
        echo -e "  ${COLOR_RED}${COLOR_BOLD}▶ Устройство НЕ ГОТОВО — требуется очистка (запустите без --check)${COLOR_RESET}"
    fi
    echo ""

    exit 0
}

# ══════════════════════════════════════════════════════════════
#  РОУТИНГ РЕЖИМОВ
# ══════════════════════════════════════════════════════════════

if $CHECK_ONLY; then
    run_check_mode
fi

# ══════════════════════════════════════════════════════════════
#  РЕЖИМ ОЧИСТКИ
# ══════════════════════════════════════════════════════════════

echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
echo -e "${COLOR_BOLD}  Android Device Cleanup — подготовка к новому GA${COLOR_RESET}"
echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"

if $DRY_RUN; then
    echo -e "${COLOR_YELLOW}  Режим dry-run: команды НЕ выполняются${COLOR_RESET}"
fi

preflight_checks

# ─── Шаг 1: Выход из Google-аккаунтов ─────────────────────────

log_step "Шаг 1: Выход из Google-аккаунтов"

accounts=$(adb shell dumpsys account 2>/dev/null | grep -i "Account {" | grep -i "google" || true)
if [[ -n "$accounts" ]]; then
    log_info "Найдены Google-аккаунты:"
    echo "$accounts" | while IFS= read -r line; do
        log_info "  → $line"
    done
fi

remove_file "/data/system_ce/0/accounts_ce.db" "accounts_ce.db"
remove_file "/data/system_ce/0/accounts_ce.db-journal" "accounts_ce.db-journal"
remove_file "/data/system_ce/0/accounts_ce.db-wal" "accounts_ce.db-wal"
remove_file "/data/system_ce/0/accounts_ce.db-shm" "accounts_ce.db-shm"

clear_package "com.google.android.gsf.login" "Account Manager Login"

# ─── Шаг 2: Очистка данных Google-сервисов ─────────────────────

log_step "Шаг 2: Очистка Google-сервисов"

clear_package "com.google.android.gms"          "Google Play Services"
clear_package "com.google.android.gsf"          "Google Services Framework"
clear_package "com.android.vending"             "Google Play Store"
clear_package "com.google.android.adservices.api" "Google Ads Services"
clear_package "com.google.android.ims"          "Google Carrier Services"

# ─── Шаг 3: Очистка целевых приложений ────────────────────────

log_step "Шаг 3: Очистка целевых приложений (Gmail, YouTube, Chrome)"

clear_package "com.google.android.gm"       "Gmail"
clear_package "com.google.android.youtube"  "YouTube"
clear_package "com.android.chrome"          "Chrome"
clear_package "com.google.android.webview"  "Android WebView"
clear_package "com.chrome.beta"             "Chrome Beta"
clear_package "com.chrome.dev"              "Chrome Dev"

# ─── Шаг 4: Очистка Firebase / FCM ────────────────────────────

log_step "Шаг 4: Очистка Firebase / FCM токенов"

remove_path "/data/data/com.google.android.gms/databases/fcm*"  "FCM базы данных"
remove_path "/data/data/com.google.android.gms/databases/push*" "Push базы данных"

# ─── Шаг 5: Сброс Android ID (SSAID) ──────────────────────────

log_step "Шаг 5: Сброс Android ID (SSAID)"

old_ssaid=$(adb_su "settings get secure android_id" 2>/dev/null | tr -d '\r' || echo "не удалось получить")
log_info "Текущий Android ID: ${old_ssaid}"

remove_file "/data/system/users/0/settings_ssaid.xml" "settings_ssaid.xml"

# ─── Шаг 6: Force-stop критичных процессов ─────────────────────

log_step "Шаг 6: Остановка Google-процессов"

force_stop_package "com.google.android.gms"     "Google Play Services"
force_stop_package "com.google.android.gsf"     "Google Services Framework"
force_stop_package "com.android.vending"        "Play Store"
force_stop_package "com.google.android.gm"      "Gmail"
force_stop_package "com.google.android.youtube" "YouTube"
force_stop_package "com.android.chrome"         "Chrome"

# ─── Шаг 7: Верификация очистки ────────────────────────────────

log_step "Шаг 7: Верификация очистки"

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

# Проверка: реальные залогиненные аккаунты (Account {}), а не AuthenticatorDescription
remaining_accounts=$(adb shell dumpsys account 2>/dev/null | grep -i "Account {" | grep -ic "com.google" || true)
verify_check "Google-аккаунты удалены (осталось: ${remaining_accounts})" \
    "$( [[ "$remaining_accounts" -eq 0 ]] && echo true || echo false )"

# Проверка: accounts_ce.db удалена
acc_db_exists=$(adb_su "[ -f /data/system_ce/0/accounts_ce.db ] && echo YES || echo NO" | grep -c "YES" || true)
verify_check "accounts_ce.db отсутствует" \
    "$( [[ "$acc_db_exists" -eq 0 ]] && echo true || echo false )"

# Проверка: settings_ssaid.xml удалена (до перезагрузки должна отсутствовать)
ssaid_exists=$(adb_su "[ -f /data/system/users/0/settings_ssaid.xml ] && echo YES || echo NO" | grep -c "YES" || true)
verify_check "settings_ssaid.xml отсутствует" \
    "$( [[ "$ssaid_exists" -eq 0 ]] && echo true || echo false )"

# Проверка: FCM базы удалены (конкретные файлы, не пересоздаются автоматически)
fcm_count=$(adb_su "ls /data/data/com.google.android.gms/databases/fcm* 2>/dev/null | wc -l" | tr -cd '0-9' || echo "0")
fcm_count=${fcm_count:-0}
verify_check "FCM базы данных удалены (файлов: ${fcm_count})" \
    "$( [[ "$fcm_count" -eq 0 ]] && echo true || echo false )"

# Информационно: GMS databases и процессы (GMS авторестартится, это не ошибка)
gms_data_size=$(adb_su "du -s /data/data/com.google.android.gms/databases/ 2>/dev/null" | awk '{print $1}' || echo "0")
gms_data_size=$(echo "${gms_data_size:-0}" | tr -cd '0-9')
gms_data_size=${gms_data_size:-0}
log_info "GMS databases: ${gms_data_size} KB (пересоздаются при авторестарте — это нормально)"

gms_running=$(adb shell ps 2>/dev/null | grep -c "com.google.android.gms" || true)
log_info "GMS процессы: ${gms_running} шт. (авторестарт системой — это нормально)"

# ─── Итоги ─────────────────────────────────────────────────────

echo ""
echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
echo -e "${COLOR_BOLD}  Результат${COLOR_RESET}"
echo -e "${COLOR_BOLD}══════════════════════════════════════════════════${COLOR_RESET}"
echo -e "  Верификация:  ${COLOR_GREEN}${verify_ok} passed${COLOR_RESET}  ${COLOR_RED}${verify_fail} failed${COLOR_RESET}"
echo -e "  Ошибки:       ${ERRORS}"
echo -e "  Предупр.:     ${WARNINGS}"

if [[ "$verify_fail" -gt 0 || "$ERRORS" -gt 0 ]]; then
    echo ""
    log_warn "Есть проблемы — проверьте вывод выше перед продолжением."
fi

# ─── Перезагрузка ──────────────────────────────────────────────

if $SKIP_REBOOT; then
    echo ""
    log_info "Перезагрузка пропущена (--no-reboot)."
    log_info "Для генерации нового SSAID необходимо перезагрузить устройство вручную: adb reboot"
else
    echo ""
    log_step "Перезагрузка устройства"
    log_info "SSAID будет сгенерирован заново после загрузки."
    log_info "Перезагрузка через 3 секунды... (Ctrl+C для отмены)"
    sleep 3
    adb_cmd reboot
    log_ok "Команда на перезагрузку отправлена"
fi

echo ""
echo -e "${COLOR_BOLD}Следующие шаги:${COLOR_RESET}"
echo "  1. Дождаться полной загрузки устройства"
echo "  2. Настроить подмену идентификаторов (Android Faker / новый профиль)"
echo "  3. Подключиться к другой сети (другой Wi-Fi / VPN)"
echo "  4. Проверить подмену через Mantle Verify"
echo "  5. Зарегистрировать новый Google-аккаунт"
echo ""
