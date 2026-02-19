# Очистка и сброс устройства

> Подробные команды и порядок действий для сброса идентификаторов и данных Google.  
> Контекст и модули описаны в [android_knowledge_base.md](android_knowledge_base.md).

---

## Оглавление

1. [Выход из Google-аккаунта](#1-выход-из-google-аккаунта)
2. [Очистка данных Google-сервисов](#2-очистка-данных-google-сервисов)
3. [Сброс Android ID (SSAID)](#3-сброс-android-id-ssaid)
4. [Минимальная очистка](#4-минимальная-очистка-перед-сменой-идентификаторов)
5. [Полная очистка](#5-полная-очистка-максимальный-сброс)
6. [Проверка остатков](#6-проверка-остатков)
7. [Порядок действий при обнаружении бана](#7-порядок-действий-при-обнаружении-бана)
8. [Шпаргалка команд](#8-шпаргалка-команд)

---

## 1. Выход из Google-аккаунта

**Через настройки устройства:**

```
Настройки → Аккаунты → Google → Удалить аккаунт
```

**Через adb:**

```bash
# Посмотреть привязанные аккаунты
adb shell dumpsys account | grep -i "Account {"

# Удалить данные Account Manager
adb shell su -c "rm /data/system_ce/0/accounts_ce.db"
adb shell su -c "rm /data/system_ce/0/accounts_ce.db-journal"
```

**Зачем:** если аккаунт залогинен — Google привяжет новые идентификаторы к старому аккаунту. Связь «старое устройство ↔ аккаунт» сохранится.

---

## 2. Очистка данных Google-сервисов

Полный набор команд для очистки всех Google-компонентов перед сменой идентификаторов:

```bash
# Google Play Services — хранит device checkin, GSF ID, DroidGuard
adb shell su -c "pm clear com.google.android.gms"

# Google Services Framework — хранит GSF ID
adb shell su -c "pm clear com.google.android.gsf"

# Google Play Store — кэш, сессии, токены
adb shell su -c "pm clear com.android.vending"

# Account Manager login cache
adb shell su -c "pm clear com.google.android.gsf.login"

# Gmail (или целевое приложение)
adb shell su -c "pm clear com.google.android.gm"

# Google Ads — Advertising ID
adb shell su -c "pm clear com.google.android.adservices.api"

# WebView + Chrome — cookies, localStorage, fingerprint
adb shell su -c "pm clear com.google.android.webview"
adb shell su -c "pm clear com.android.chrome"

# Firebase / FCM токены
adb shell su -c "rm -rf /data/data/com.google.android.gms/databases/fcm*"
adb shell su -c "rm -rf /data/data/com.google.android.gms/databases/push*"

# Google Carrier Services
adb shell su -c "pm clear com.google.android.ims"
```

Дополнительно — остановить GMS перед повторным входом:

```bash
adb shell su -c "am force-stop com.google.android.gms"
```

Chrome Beta/Dev (если установлены):

```bash
adb shell su -c "pm clear com.chrome.beta"
adb shell su -c "pm clear com.chrome.dev"
```

---

## 3. Сброс Android ID (SSAID)

```bash
# Удалить файл SSAID — после перезагрузки система сгенерирует новый
adb shell su -c "rm /data/system/users/0/settings_ssaid.xml"
```

**Важно:** после удаления SSAID нужна **перезагрузка** — система пересоздаст файл с новыми значениями.

---

## 4. Минимальная очистка (перед сменой идентификаторов)

Когда нужно только «обнулить» привязку к Google без полной чистки браузеров и т.д.:

```bash
# Google Play Services (главное — device checkin)
adb shell su -c "pm clear com.google.android.gms"

# Google Services Framework (GSF ID)
adb shell su -c "pm clear com.google.android.gsf"

# Play Store
adb shell su -c "pm clear com.android.vending"

# Account Manager
adb shell su -c "rm /data/system_ce/0/accounts_ce.db"
adb shell su -c "rm /data/system_ce/0/accounts_ce.db-journal"
adb shell su -c "pm clear com.google.android.gsf.login"

# SSAID
adb shell su -c "rm /data/system/users/0/settings_ssaid.xml"
```

После этого — перезагрузка и настройка подмены (см. основной гайд).

---

## 5. Полная очистка (максимальный сброс)

Всё из минимальной очистки плюс:

```bash
# Gmail
adb shell su -c "pm clear com.google.android.gm"

# Advertising ID
adb shell su -c "pm clear com.google.android.adservices.api"

# Force stop GMS
adb shell su -c "am force-stop com.google.android.gms"

# WebView / Chrome — cookies, fingerprint
adb shell su -c "pm clear com.google.android.webview"
adb shell su -c "pm clear com.android.chrome"
adb shell su -c "pm clear com.chrome.beta"
adb shell su -c "pm clear com.chrome.dev"

# Firebase / FCM
adb shell su -c "rm -rf /data/data/com.google.android.gms/databases/fcm*"
adb shell su -c "rm -rf /data/data/com.google.android.gms/databases/push*"

# Google Carrier Services
adb shell su -c "pm clear com.google.android.ims"

# Перезагрузка
adb reboot
```

---

## 6. Проверка остатков

Убедиться, что критичные файлы удалены или пересозданы:

```bash
# Файлы в системной директории пользователя
adb shell su -c "ls -la /data/system/users/0/"

# Проверить что accounts_ce.db удалена
adb shell su -c "ls -la /data/system_ce/0/"

# Проверить что settings_ssaid.xml удалена (должна отсутствовать до перезагрузки)
adb shell su -c "cat /data/system/users/0/settings_ssaid.xml"
```

После перезагрузки `settings_ssaid.xml` появится снова с новыми значениями.

---

## 7. Порядок действий при обнаружении бана

Если Google забанил устройство (аккаунт не создаётся, просят верификацию и т.д.):

### Полный цикл сброса

1. Выйти из **всех** Google-аккаунтов
2. Отключить Wi-Fi и мобильные данные
3. Выполнить **полную очистку** (раздел 5 выше)
4. Изменить **все** идентификаторы в Android Faker (новый профиль)
5. Удалить `settings_ssaid.xml` (раздел 3)
6. Перезагрузить устройство
7. Подключиться к **другой** сети (другой Wi-Fi или мобильные данные)
8. По возможности — VPN с IP другого региона
9. Проверить подмену через Mantle Verify
10. Войти в новый аккаунт

### Дополнительные меры

- **Сменить SIM-карту** — IMSI/ICCID тоже учитываются
- **Сменить IP** — Google привязывает IP к устройству при checkin
- **Подождать** — после бана блокировка может действовать 24–72 часа
- **Widevine DRM ID** — подменить сложнее всего. Если бан привязан к DRM ID, по сути возможны только смена устройства или перепрошивка с другим TrustZone blob (сложно и рискованно)

---

## 8. Шпаргалка команд

```bash
# ─── Очистка Google ───
adb shell su -c "pm clear com.google.android.gms"
adb shell su -c "pm clear com.google.android.gsf"
adb shell su -c "pm clear com.android.vending"
adb shell su -c "pm clear com.google.android.gsf.login"
adb shell su -c "rm /data/system/users/0/settings_ssaid.xml"
adb shell su -c "rm /data/system_ce/0/accounts_ce.db"

# ─── Очистка целевого приложения ───
adb shell su -c "am force-stop <package>"
adb shell su -c "pm clear <package>"

# ─── Перезагрузка ───
adb reboot

# ─── Проверка ───
adb shell su -c "cat /data/system/users/0/settings_ssaid.xml"
adb shell su -c "ls -la /data/system/users/0/"
adb shell dumpsys account | grep -i "Account {"
```
