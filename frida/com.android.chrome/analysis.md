# Отчёт: Chrome (com.android.chrome)

**Условия:** Samsung A51 (SM-A515F), Android 13. Запуск через `frida -U -f com.android.chrome`. Короткий прогон (старт приложения).

---

## 1. Идентификаторы устройства

**В этом прогоне Chrome не запрашивал:**

- Android ID (SSAID)
- IMEI / Device ID
- Build.getSerial()
- GAID, GSF
- Аккаунты (AccountManager)
- WiFi (SSID, IP, MAC)
- Root/File.exists, Runtime.exec
- KeyStore, Widevine/DRM
- Список установленных приложений

Идентификация в браузере в основном через Google-аккаунт (синхронизация), cookies и WebView/сетевой слой; многие проверки могут идти в нативном коде (Chromium) или при первом открытии страницы.

---

## 2. Что Chrome запрашивает

| Категория | Что | Значение |
|-----------|-----|----------|
| **Локаль / время** | Locale.getDefault() | en_US |
| | persist.sys.timezone, TimeZone.getDefault() | Europe/Moscow |
| **Гео (SIM)** | getSimCountryIso() | пусто (три вызова) |
| **Build / системные свойства** | ro.build.type | user |
| **Экран** | getRealMetrics() | 1080x2400, density=2.625, dpi=420 |
| | getRealSize() | 1080x2400 (многократно) |
| **Settings Global** | render_shadows_in_compositor, force_resizable_activities | null, 0 |
| | device_demo_mode, show_angle_in_use_dialog_box | null |
| | navigation_bar_gesture_while_hidden, navigation_bar_gesture_hint | 0, 1 |
| **Settings Secure** | selected_search_engine | null (поисковая система по умолчанию) |
| **Пакеты** | getInstallerPackageName(com.android.chrome) | com.android.vending |
| **HTTP** | http.agent | Dalvik/2.1.0 (Linux; U; Android 13; SM-A515F Build/TP1A.220624.014) |

---

## 3. Назначение запросов

- **Build / Display** — окружение и размер экрана при инициализации UI и, при необходимости, для фингерпринтинга.
- **Locale / TimeZone** — язык и часовой пояс для интерфейса и запросов к серверам.
- **getSimCountryIso()** — грубая страна по SIM (контент/локализация); в логе пусто.
- **selected_search_engine** — какая поисковая система выбрана по умолчанию (Chrome-специфичная настройка).
- **getInstallerPackageName** — источник установки (Play Store).
- **http.agent** — User-Agent для HTTP; в нём модель и билд устройства.

---

## 4. Чего в логе нет

- Нет Android ID, IMEI, Serial, аккаунтов, WiFi, root detection, списка приложений, GSF, GAID, KeyStore. Либо не вызывались в этом коротком прогоне, либо выполняются в нативном коде/при загрузке страниц.

---

## 5. Вывод

**Chrome в этом прогоне:**

1. **Не запрашивает** аппаратные/системные идентификаторы (Android ID, IMEI, Serial) — в отличие от GMS и Play Store.
2. **Собирает контекст:** локаль, таймзона, страна по SIM (пусто), Build, экран, настройки UI, поисковая система по умолчанию, источник установки, User-Agent.
3. **Много вызовов Display** (getRealSize/getRealMetrics) — типично для браузера при расчёте layout и вкладок.

Для более полной картины (в т.ч. возможные обращения к идентификаторам при синхронизации или в WebView) имеет смысл прислать лог после входа в Google-аккаунт в Chrome и открытия нескольких сайтов.
