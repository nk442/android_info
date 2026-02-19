## Отчёт: Google Play Store (`com.android.vending`)

**Контекст прогона:** запуск через `frida -U -f com.android.vending`, устройство Samsung A51 (SM-A515F), Android 13. В аккаунтах Google в момент прогона — `0 accounts` (по логу).

### 1. Какие идентификаторы Play Store запрашивает

- **Android ID (SSAID)** через `Settings.Secure.getString("android_id")`:
  - `c6acfa97b4b907b7`
  - Это один из базовых идентификаторов для привязки к устройству в экосистеме Google/Play.

- **IMEI** через `TelephonyManager.getImei()`:
  - `getImei()` => `355203212969431`
  - `getImei(slot=2147483647)` => `355203212969431` (нестандартный слот; по сути всё равно берётся IMEI)
  - Для Play Store это может использоваться как «сильный» идентификатор устройства (антифрод/привязка/риски).

- **Serial** через `Build.getSerial()`:
  - `R58NB0CH28D`
  - Ещё один «сильный» аппаратный идентификатор.

### 2. Сбор профиля устройства (Build / SystemProperties / экран / локаль)

- **Build fingerprint + модель/железо**: SM-A515F, Exynos 9611, release-keys, user build.
- **Verified Boot**: `ro.boot.verifiedbootstate` => `green` (проверка целостности загрузки).
- **Часовой пояс**:
  - `persist.sys.timezone` => Europe/Moscow
  - `TimeZone.getDefault()` => Europe/Moscow
- **Локаль**: `Locale.getDefault()` => `en_US`
- **Экран (фингерпринт по дисплею)**:
  - `getRealMetrics()` => 1080x2400, density=2.625, dpi=420
  - `getRealSize()` => 1080x2400 (многократно)

### 3. Что Play Store проверяет в системных настройках (policy / безопасность / UI)

Из заметного в `Settings.Global`:

- **Согласие/политики Verify Apps**:
  - `package_verifier_user_consent` => 1 (многократно)
  - `verifier_verify_adb_installs` => null
  - `verifier_engprod` => null
  - Это выглядит как чтение состояния Play Protect / проверки установок, в т.ч. связанных с ADB.

- **Разрешение установок «не из маркета»**:
  - `install_non_market_apps` => 1 (читает явно)

- **Загрузка APK (сканирование/телеметрия установки)**:
  - `upload_apk_enable` => 1

- **Обновления системных компонентов**:
  - `google_play_store_system_component_update` => null

Также есть чисто UI/UX параметры:
- `navigation_bar_gesture_hint`, `navigation_bar_gesture_while_hidden`
- `force_resizable_activities`
- `render_shadows_in_compositor`
- `show_angle_in_use_dialog_box`
- `animator_duration_scale`
- `sqlite_compatibility_wal_flags`

Эти значения сами по себе не уникальны, но участвуют в профилировании окружения и выборе поведения интерфейса.

### 4. Инвентаризация установленных приложений (очень важный сигнал)

Play Store активно вызывает `PackageManager`:

- `getInstalledPackages(flags=...)`:
  - flags=1075838976 => 436 packages
  - flags=67109056 => 426 packages (дважды)
  - flags=134218304 => 424 packages
  - flags=4 / 0 => 424 packages

- `getInstalledApplications(flags=0)`:
  - => 424 apps

**Смысл:** Play Store строит полную картину установленных пакетов/приложений (для совместимости, антифрода, рекомендаций, лицензий, проверок “dangerous apps”, подписей и т.д.).

### 5) Источник установки самого Play Store

- `getInstallerPackageName(com.android.vending) => com.android.vending`

Это нетипично (обычно installer — другой пакет). У системных/обновляемых компонентов на некоторых прошивках так бывает: приложение «само себе» числится установщиком после обновлений/миграций.

### 6) Криптография и ключи

- `KeyStore.getInstance("AndroidKeyStore")` вызывается многократно.
  - Это ожидаемо: Play Store хранит токены/ключи, привязанные к устройству.

### 7) HTTP/Runtime окружение

- `System.getProperty("http.agent")`:
  - `Dalvik/2.1.0 (Linux; U; Android 13; SM-A515F Build/TP1A.220624.014)`
- `System.getProperty("os.arch")` => `aarch64`

### 8) Чего в этом логе не видно

- Нет явных запросов **GAID** (Advertising ID) и Widevine/DRM ID — в данном коротком прогоне они не попались.
- Нет `Runtime.exec`/`File.exists` (root/frida detection) — в этом запуске не дергались.

### 9) Короткий вывод

**Play Store (`com.android.vending`) в этом прогоне точно запрашивает:**

- **Сильные идентификаторы устройства:** SSAID (`android_id`), IMEI, серийный номер (`Build.getSerial()`).
- **Профиль окружения:** verified boot state, локаль/таймзона, параметры экрана.
- **Массово перечисляет установленные приложения/пакеты** (несколько разных флагов).
- **Читает политики безопасности/установки APK:** `package_verifier_*`, `install_non_market_apps`, `upload_apk_enable`.

Если хочешь максимально «полный» профиль именно для Play Store, сделай второй прогон **после добавления Google-аккаунта** и зайди в Play Store до главного экрана — обычно тогда появляются дополнительные обращения к аккаунтам/токенам/проверкам.
