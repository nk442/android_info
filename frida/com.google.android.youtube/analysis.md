# Отчёт: YouTube (com.google.android.youtube)

**Условия:** Samsung A51 (SM-A515F), Android 13. Запуск через `frida -U -f com.google.android.youtube`.

---

## 1. Идентификаторы устройства

**В этом прогоне YouTube не запрашивал:**

- Android ID (SSAID)
- IMEI / Device ID
- Build.getSerial()
- GAID, GSF, KeyStore

Идентификация идёт через Google-аккаунт и/или сетевой/рекламный контекст; аппаратные ID приложением напрямую не читались.

---

## 2. Сеть и гео/локация

| Что запрашивается | Значение | Назначение |
|-------------------|----------|-------------|
| **getNetworkCountryIso()** | `ru` | Страна по сети (для контента, лицензий, рекомендаций). |
| **getSimCountryIso()** | пусто | Страна по SIM (нет SIM или нет доступа). |
| **WifiInfo.getIpAddress()** | `192.168.0.14` | Локальный IP (сеть, качество, диагностика). |
| **WifiInfo.getSSID()** | `<unknown ssid>` | Имя сети (на Android 8+ часто скрыто; может использоваться для контекста/аналитики). |

YouTube активно дергает WiFi (IP и SSID) — десятки вызовов. Нужно для определения типа сети (WiFi/mobile), качества и, при желании, грубого гео/профиля.

---

## 3. Root / ADB detection

- **File.exists(/system/app/Superuser.apk)** => `false`  
  YouTube явно проверяет наличие Superuser.apk (классический признак root). В логе — одна проверка; на других прошивках могут быть и другие пути (Magisk, su и т.д.).

- **Settings.Global adb_enabled** => `1`  
  Читает, включён ли ADB — может учитываться при оценке «разработчик/отладка».

---

## 4. Build и системные свойства

- **Build:** полный набор при старте (FINGERPRINT, MODEL, BRAND, DEVICE, HARDWARE, BOARD, DISPLAY, BOOTLOADER, TAGS, TYPE, ID, USER, SUPPORTED_ABIS, RADIO, SDK_INT, RELEASE, SECURITY_PATCH, INCREMENTAL, CODENAME).
- **SystemProperties:** `ro.build.type` => user, `persist.sys.timezone` => Europe/Moscow, `ro.board.platform` => universal9611.

Используется для окружения и совместимости, не как единственный идентификатор устройства.

---

## 5. Display (экран)

- **getMetrics():** 1080x2186, density=2.625, dpi=420, xdpi/ydpi ~409/406 (учёт панели навигации).
- **getRealMetrics():** 1080x2400, density=2.625, dpi=420.
- **getRealSize():** 1080x2400 — очень много вызовов (адаптивный UI, возможно качество/кодек).

Экран участвует в фингерпринтинге и выборе качества видео.

---

## 6. Settings (Global / System)

**Global:**  
`sqlite_compatibility_wal_flags`, `render_shadows_in_compositor`, `force_resizable_activities`, `adb_enabled`, `show_angle_in_use_dialog_box`, `navigation_bar_gesture_*`, `animator_duration_scale`.

**System:**  
`current_sec_active_themepackage` => null (Samsung темы).

В основном UI/поведение системы, не идентификаторы.

---

## 7. Пакеты и HTTP

- **getInstallerPackageName(com.google.android.youtube)** => com.android.vending — установлен из Play Store.
- **http.agent** => `Dalvik/2.1.0 (Linux; U; Android 13; SM-A515F Build/TP1A.220624.014)` — модель и билд в User-Agent.
- **java.vm.version** => 2.1.0, **os.arch** => aarch64, **file.encoding** => UTF-8.

---

## 8. Чего в логе нет

- Нет Android ID, IMEI, Serial, аккаунтов (AccountManager), списка установленных приложений, GSF query, Widevine/DRM ID, Runtime.exec, других File.exists (кроме Superuser.apk).

---

## 9. Вывод

**YouTube в этом прогоне:**

1. **Не запрашивает** Android ID, IMEI, серийный номер — в отличие от GMS и Play Store.
2. **Собирает сетевой/гео контекст:** страна по сети (`ru`), локальный IP и SSID WiFi (часто) — для контента, качества и аналитики.
3. **Проверяет окружение:** root (Superuser.apk), ADB (adb_enabled), Build, таймзона, локаль, экран, источник установки.
4. **Много обращений к Display и WiFi** — типично для видеоприложения (адаптация UI и сетевые решения).

Если нужен отчёт с залогиненным аккаунтом (в т.ч. возможные GAID/токены после входа), можно прислать второй лог после входа в аккаунт и просмотра.
