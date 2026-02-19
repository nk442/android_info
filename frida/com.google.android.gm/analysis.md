# Отчёт: Gmail (com.google.android.gm)

**Условия:** Samsung A51 (SM-A515F), Android 13. Запуск через `frida -U -f com.google.android.gm`. В системе 0 аккаунтов Google (и 0 IMAP/POP3/Exchange для Gmail).

---

## 1. Идентификаторы устройства

**В этом прогоне Gmail не запрашивал:**

- Android ID (SSAID)
- IMEI / Device ID
- Build.getSerial()
- ICCID / IMSI

Идентификация пользователя идёт через **Google-аккаунт** (AccountManager), а не через аппаратные ID. В логе только проверка наличия аккаунтов — все возвращают 0.

---

## 2. Аккаунты

| Вызов | Результат |
|-------|-----------|
| AccountManager.getAccounts() | 0 accounts (несколько раз) |
| getAccountsByType(com.google.android.gm.legacyimap) | 0 accounts |
| getAccountsByType(com.google.android.gm.pop3) | 0 accounts |
| getAccountsByType(com.google.android.gm.exchange) | 0 accounts |

Gmail проверяет наличие Google-аккаунта и типов аккаунтов для IMAP/POP3/Exchange. Без аккаунта дальше логина приложение не идёт, поэтому сильных идентификаторов в этом сценарии не было.

---

## 3. Build и системные свойства

Читаются при старте (общий блок при инициализации):

- **Build:** FINGERPRINT, MODEL, BRAND, DEVICE, PRODUCT, MANUFACTURER, HARDWARE, BOARD, DISPLAY, HOST, BOOTLOADER, TAGS, TYPE, ID, USER, SUPPORTED_ABIS, RADIO, SDK_INT, RELEASE, SECURITY_PATCH, INCREMENTAL, CODENAME.
- **SystemProperties:** `persist.sys.timezone` => Europe/Moscow, `ro.build.type` => user, `ro.board.platform` => universal9611, `ro.boot.verifiedbootstate` => green (несколько раз).

Используются для окружения и проверки целостности загрузки (verified boot), не как уникальный идентификатор устройства.

---

## 4. Display (экран)

- **getRealMetrics():** 1080x2400, density=2.625, dpi=420.
- **getRealSize():** 1080x2400 — многократно (вероятно, при отрисовке UI/адаптивных layout’ов).

Нужно для отображения интерфейса и, при желании, для фингерпринтинга экрана; само по себе не идентифицирует пользователя.

---

## 5. Settings (Secure / Global / System)

**Secure:**

- `default_input_method` => com.samsung.android.honeyboard/.service.HoneyBoardService — текущая клавиатура (Samsung).

**Global:**

- `device_provisioned` => 1
- `device_demo_mode` => null
- `animator_duration_scale` => null
- `render_shadows_in_compositor`, `force_resizable_activities`, `show_angle_in_use_dialog_box`, `navigation_bar_gesture_*`, `stylus_handwriting_enabled`
- `sqlite_compatibility_wal_flags` => пусто

**System:**

- `current_sec_active_themepackage` => null (Samsung темы)

В основном настройки интерфейса и анимаций, не идентификаторы.

---

## 6. Пакеты и HTTP

- **getInstallerPackageName(com.google.android.gm)** => com.android.vending — Gmail установлен из Play Store.
- **http.agent** => Dalvik/2.1.0 (Linux; U; Android 13; SM-A515F Build/TP1A.220624.014) — User-Agent для сетевых запросов (модель и билд в открытом виде).

---

## 7. Чего в логе нет

- Нет Settings.Secure android_id, IMEI, Serial, GAID, GSF, Widevine, списка установленных приложений, KeyStore, Runtime.exec, File.exists.

---

## 8. Вывод

**Gmail в этом прогоне (без аккаунта Google):**

- **Не запрашивает** Android ID, IMEI, серийный номер, GAID — в отличие от GMS и Play Store.
- Опирается на **аккаунты** (Google, IMAP/POP3/Exchange); при 0 аккаунтах только проверяет их наличие и строит UI.
- Собирает **контекст устройства:** Build, таймзона, локаль, verified boot, размер экрана, источник установки, User-Agent — для совместимости и отображения, не для «жёсткой» привязки устройства в этом сценарии.

Если нужен отчёт с **залогиненным аккаунтом** (в т.ч. возможные обращения к токенам/идентификаторам после входа), имеет смысл прислать второй лог после добавления аккаунта и открытия почты.
