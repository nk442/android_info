# Отчёт: Google Play Services (com.google.android.gms)

**Условия:** Samsung A51 (SM-A515F), Android 13, GMS после `pm clear` (без аккаунта Google в системе).  
**Назначение приложения:** системный сервис Google — авторизация, push, безопасность, идентификация устройства для всех сервисов Google.

---

## 1. Идентификаторы устройства (высокий риск трекинга)

| Что запрашивается | Значение в логе | Зачем может использоваться |
|-------------------|-----------------|---------------------------|
| **Android ID (SSAID)** | `c6acfa97b4b907b7` | Уникальный ID устройства для GMS/Play; привязка лицензий, аналитика. |
| **IMEI** | slot0: `355203212969431`, slot1: `357112782969432` | Идентификация устройства по сети; на Android 10+ доступ ограничен, но GMS как системное приложение его получает. |
| **Build.getSerial()** | `R58NB0CH28D` | Серийный номер устройства; идентификация в сервисах Google. |
| **Build.SERIAL** | `unknown` | В логе только как «unknown» — реальный серийный идёт через getSerial(). |

**Итог:** GMS собирает Android ID, оба IMEI (dual SIM) и серийный номер. Этого достаточно для устойчивой привязки устройства к аккаунту и серверам Google.

---

## 2. Build / системная информация

- **Модель, бренд, устройство:** SM-A515F, samsung, a51  
- **Производитель, железо, плата:** samsung, exynos9611  
- **Fingerprint:** `samsung/a51nsser/a51:13/TP1A.220624.014/A515FXXU8HWI1:user/release-keys`  
- **Bootloader, RADIO:** A515FXXU8HWI1  
- **SDK/RELEASE:** 33, 13  
- **Security patch:** 2023-08-01  
- **TAGS / TYPE:** release-keys, user (не test-keys — штатная прошивка)  
- **SUPPORTED_ABIS:** arm64-v8a, armeabi-v7a, armeabi  
- **SystemProperties:** `ro.build.type` => user, `ro.board.platform` => universal9611, `ro.product.device` => a51, `gsm.version.baseband` => A515FXXU8HWI1, `ro.kernel.qemu` => 0 (проверка эмулятора).

Используется для: определение модели/прошивки, проверка «реальное устройство / эмулятор», совместимость сервисов.

---

## 3. Телефония и SIM

- **ICCID:** getSimSerialNumber() => null (SIM без доступа или не вставлена)  
- **IMSI:** getSubscriberId() / getSubscriberId(slot=-1) => null  
- **Сетевой оператор:** getNetworkOperator() => пусто  
- **SIM operator:** getSimOperator() => пусто  
- **gsm.operator.numeric:** 25020, (оператор в системных свойствах — видимо, МТС/Россия)  
- **gsm.sim.operator.numeric:** пусто  
- **PHONE_TYPE:** GSM  

При пустых ICCID/IMSI GMS всё равно знает IMEI и серийный номер; при появлении SIM сможет привязать и её данные.

---

## 4. Аккаунты

- **getAccountsByType(com.google):** многократно => 0 accounts  
- **getAccountsByType(com.google.work):** => 0 accounts  
- **AccountManager.getAccounts():** => 0 accounts  

После `pm clear` аккаунтов нет; GMS постоянно проверяет наличие Google-аккаунта для авторизации и синхронизации.

---

## 5. Settings.Secure / Global

**Secure:**

- `android_id` => `c6acfa97b4b907b7` — основной идентификатор для GMS.
- `backup_manager_constants` => интервал бэкапа (служебное).

**Global (основное по смыслу):**

- **device_provisioned** => 1 — устройство настроено (первый запуск пройден).
- **boot_count** => 25 — счётчик перезагрузок (стабильность/статистика).
- **google_play_store_system_component_update** / **google_ota_automatic_download** / **ota_disable_automatic_update** — многократно (обновления компонентов и OTA).
- **development_settings_enabled** => 1 — включены настройки разработчика.
- **adb_enabled** => 1 — включён ADB (важно для детекции «разработки/отладки»).
- **package_verifier_user_consent** => 1, **package_verifier_enable** => null — проверка установленных приложений.
- **device_demo_mode** => null — не демо-режим.
- **multi_cb** => 2 — мульти-SIM или счётчик (dual SIM).

GMS явно интересуется состоянием разработчика/ADB и политикой обновлений.

---

## 6. Окружение и пакеты

- **Locale:** en_US  
- **TimeZone:** Europe/Moscow  
- **Display:** getRealMetrics() 1080x2400, density=2.625, dpi=420 (разрешение и плотность для UI/аналитики).  
- **getInstallerPackageName(com.google.android.gms)** => com.android.vending — установлен через Play Store.  
- **getInstalledPackages(0)** => 424 пакета.  
- **getInstalledApplications(0)** => 424 приложения.  

По списку установленных приложений можно строить профиль устройства и интересов.

---

## 7. Сеть и HTTP

- **http.agent** => `Dalvik/2.1.0 (Linux; U; Android 13; SM-A515F Build/TP1A.220624.014)` — User-Agent для HTTP-запросов (модель и билд в открытом виде).  
- **file.encoding** => UTF-8  
- **os.arch** => aarch64  
- **java.vm.version / java.vm.name** => 2.1.0, Dalvik  

---

## 8. Безопасность и криптография

- **KeyStore.getInstance(AndroidKeyStore)** — многократно. Используется для хранения ключей и токенов (в т.ч. привязка к устройству и Play Integrity).

---

## 9. Чего в логе нет

- Нет обращений к GAID (рекламный ID) — в этом сценарии (после clear, без аккаунта) GMS их не запрашивал.
- Нет GSF/ContentResolver query в логе — возможно, идут в нативном коде или до момента снятия лога.
- Нет Bluetooth/WiFi MAC, DRM ID, Runtime.exec, File.exists (root) — в этом прогоне не вызывались.

---

## 10. Краткий вывод

**Google Play Services в этом запуске:**

1. **Идентифицирует устройство по:** Android ID, двум IMEI, серийному номеру (Build.getSerial), Build fingerprint и модели.
2. **Проверяет окружение:** тип сборки (user/release-keys), включён ли ADB и настройки разработчика, ro.kernel.qemu (эмулятор), boot_count, device_provisioned.
3. **Учитывает контекст:** локаль, часовой пояс, разрешение экрана, список установленных приложений (424), источник установки самого GMS (vending).
4. **Использует AndroidKeyStore** для ключей/токенов.

После добавления аккаунта Google тот же процесс может дополнительно опрашивать GSF ID, GAID и другие идентификаторы; при необходимости их можно зафиксировать отдельным прогоном с аккаунтом и приложением «в боевом» режиме.
