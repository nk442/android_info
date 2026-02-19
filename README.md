# База знаний: подмена идентификаторов Android-устройства

**Инструкция по настройке модулей:** [4pda — настройка модулей](https://4pda.to/forum/index.php?showtopic=826244&view=findpost&p=137941710)

---

## Оглавление

1. [Карта идентификаторов устройства](#1-карта-идентификаторов-устройства)
2. [Установленные модули](#2-установленные-модули)
3. [Архитектура: как модули работают вместе](#3-архитектура-как-модули-работают-вместе)
4. [Пошаговый гайд: «Стать новым устройством»](#4-пошаговый-гайд-стать-новым-устройством)
5. [Сниффинг / Frida (отдельный гайд)](#5-frida)
6. [Очистка и сброс (отдельный гайд)](#6-очистка-и-сброс)
7. [Таблица: что хукать и почему](#7-таблица-что-хукать-и-почему)

---

## 1. Карта идентификаторов устройства

Google использует комбинацию идентификаторов для привязки устройства к аккаунту. Ни один из них по отдельности не является «главным» — важна именно комбинация.

### Аппаратные (hardware-level)

| Идентификатор | API / Источник | Описание | Сбрасывается? |
|---|---|---|---|
| **IMEI** | `TelephonyManager.getImei()` | Уникальный ID радиомодуля, 15 цифр | Нет (прошит в baseband) |
| **MEID** | `TelephonyManager.getMeid()` | Аналог IMEI для CDMA | Нет |
| **Serial Number** | `Build.getSerial()`, `ro.serialno` | Серийный номер устройства | Нет (прошит в bootloader) |
| **Wi-Fi MAC** | `WifiInfo.getMacAddress()`, `NetworkInterface.getHardwareAddress()` | MAC-адрес Wi-Fi | Нет (но Android 10+ рандомизирует для сетей) |
| **Bluetooth MAC** | `BluetoothAdapter.getAddress()` | MAC-адрес Bluetooth | Нет |
| **Widevine Device ID** | `MediaDrm.getPropertyByteArray("deviceUniqueId")` | Уникальный ID DRM-модуля | Нет (привязан к TEE/TrustZone) |

### Программные (software-level)

| Идентификатор | API / Источник | Описание | Сбрасывается? |
|---|---|---|---|
| **Android ID (SSAID)** | `Settings.Secure.getString(resolver, "android_id")` | 64-bit hex, уникален per-app + per-user | При сбросе до заводских |
| **GSF ID** | `content://com.google.android.gsf.gservices` | Google Services Framework ID — привязка к устройству в Google | При очистке данных GSF |
| **Google Advertising ID (GAID)** | `AdvertisingIdClient.getId()` | Рекламный ID, доступен всем приложениям | Пользователь может сбросить в настройках |
| **Build Fingerprint** | `Build.FINGERPRINT` | Описывает конкретную сборку прошивки | Только перепрошивкой |

### Аккаунтные / сессионные

| Идентификатор | Источник | Описание |
|---|---|---|
| **Google Account** | `AccountManager.getAccounts()` | Электронная почта, привязанная к устройству |
| **GCM/FCM Token** | Firebase Cloud Messaging | Токен push-уведомлений, привязан к app + device |
| **DroidGuard Token** | `com.google.android.gms` (SafetyNet/Play Integrity) | Результат аттестации — «слепок» устройства |

### Сетевые

| Идентификатор | Источник | Описание |
|---|---|---|
| **IP-адрес** | TCP-соединение | Внешний IP, виден серверу |
| **IMSI** | `TelephonyManager.getSubscriberId()` | ID SIM-карты в сети оператора |
| **ICCID** | `TelephonyManager.getSimSerialNumber()` | Серийный номер SIM |

### Что именно отправляется при Google checkin?

При первом запуске (и периодически) `com.google.android.gms` выполняет **device checkin** — отправляет на серверы Google:

- IMEI (одного или обоих слотов)
- Serial Number
- Build Fingerprint, Model, Brand, Device, Product
- Android ID (SSAID)
- MAC-адреса (Wi-Fi, BT)
- Информацию о SIM (IMSI, MCC/MNC, оператор)
- Widevine Device ID
- Размер/разрешение экрана, плотность
- Список установленных пакетов (только Google)
- Locale, timezone

Результат checkin — присвоение **GSF ID** и **Android Device ID** на стороне Google.

---

## 2. Установленные модули

### 2.1 Magisk

- **Тип:** Root-менеджер
- **Роль:** Предоставляет root-доступ через `su`, запускает Zygisk (модифицированный Zygote)
- **Zygisk:** Встроен в Magisk, позволяет модулям (Shamiko, LSPosed) внедряться в процессы приложений на уровне Zygote
- **Настройки:**
  - Zygisk: **Включён**
  - DenyList: **Настроен** (используется Shamiko для скрытия)
- **Опасности:**
  - Обновление Magisk может сломать загрузку — всегда делай backup boot.img
  - Неправильная настройка DenyList = обнаружение root

### 2.2 LSPosed

- **Тип:** Xposed-фреймворк (работает через Zygisk)
- **Роль:** Позволяет Xposed-модулям (Android Faker, HMAL) хукать методы Java-классов в процессах приложений
- **Scope (область действия):** Каждый модуль в LSPosed нужно явно активировать и назначить ему приложения-цели
- **Управление:** Через LSPosed Manager (доступен через уведомление или Parasitic Manager)
- **Опасности:**
  - Некорректный модуль может вызвать bootloop
  - LSPosed оставляет следы в `/data/adb/lspd/` — Shamiko их скрывает

### 2.3 Shamiko (v1.2.5-414)

- **Тип:** Magisk-модуль
- **Роль:** Скрывает root, Zygisk и LSPosed от приложений, добавленных в Magisk DenyList
- **Принцип работы:**
  1. Приложение из DenyList запускается → Shamiko перехватывает на уровне Zygote
  2. Размонтирует Magisk overlays
  3. Скрывает процессы `su`, `magiskd`
  4. Патчит SELinux-контекст
  5. Скрывает артефакты LSPosed
- **Важно:** Shamiko работает **только** с приложениями из DenyList. Если приложения нет в DenyList — оно видит root
- **Настройка DenyList для Google:**
  ```
  com.google.android.gms          (Google Play Services)
  com.google.android.gsf          (Google Services Framework)
  com.android.vending              (Play Store)
  com.google.android.gm            (Gmail)
  ```
- **Опасности:**
  - Shamiko не обновляется — автор забросил проект. Альтернативы: Zygisk-Assistant
  - Если Shamiko не скрыл root — Google Play Integrity проваливается → возможный бан

### 2.4 Android Faker (AF v2.0.0-beta-9-3)

- **Тип:** LSPosed-модуль с GUI
- **Роль:** Подменяет идентификаторы устройства на уровне Java API. Приложение-цель вызывает `getImei()` → получает фейковый IMEI вместо реального
- **Что можно подменить:**
  - IMEI (слот 1 и 2)
  - Serial Number
  - Android ID (SSAID)
  - Build.* (MODEL, BRAND, DEVICE, PRODUCT, MANUFACTURER, FINGERPRINT, HARDWARE, BOARD)
  - Wi-Fi MAC
  - Bluetooth MAC
  - IMSI, ICCID
  - Номер телефона
  - Advertising ID (GAID)
  - Widevine Device ID (зависит от версии AF)
- **Настройка scope в LSPosed:**
  - Добавить в scope: `System Framework` + все целевые приложения (GMS, GSF, Play Store, Gmail и т.д.)
  - `System Framework` обязателен — без него часть идентификаторов (SSAID, Build.*) не подменится
- **Хранение настроек:** Зашифрованное MMKV-хранилище. **Нельзя менять через adb** — только через GUI приложения
- **Опасности:**
  - Если подменить Build.FINGERPRINT на несуществующий — Play Integrity сломается
  - Если забыть добавить System Framework в scope — подмена будет частичной
  - Если IMEI невалидный (не проходит Luhn check) — может палиться
  - AF не подменяет native-level вызовы (прямые syscall к `/proc/`, `ioctl` и т.д.)

### 2.5 Mantle Verify (v2.2.2)

- **Тип:** Диагностическое приложение
- **Роль:** Показывает все идентификаторы, которые видит приложение. Используется для проверки — работает ли подмена
- **Использование:**
  1. Добавить `com.mantle.verify` в scope Android Faker в LSPosed
  2. Открыть Mantle Verify → увидеть подменённые значения
  3. Если видны реальные значения — подмена не работает, проверить scope
- **Что показывает:**
  - IMEI, Serial, Android ID, Build.*, MAC, GAID, GSF ID, DRM ID
  - Статус Play Integrity (BASIC / DEVICE / STRONG)
- **Опасности:** Нет (чисто диагностика). Но если в scope AF — показывает фейковые данные, а не реальные. Чтобы увидеть реальные — убрать из scope

### 2.6 HMAL — Hide My Applist (v4.2.1.117)

- **Тип:** LSPosed-модуль
- **Роль:** Скрывает установленные приложения от других приложений. Google может проверять наличие Magisk Manager, LSPosed Manager и прочих root-инструментов через `PackageManager`
- **Что скрывает:**
  - `pm list packages` — фильтрует список
  - `PackageManager.getInstalledPackages()` — хуки на уровне Java
  - `PackageManager.getPackageInfo()` — бросает NameNotFoundException для скрытых пакетов
  - Чтение `/data/app/`, `/proc/` — перехват file-based detection
- **Что скрывать от Google-приложений:**
  ```
  io.github.lsposed.manager       (LSPosed Manager)
  com.topjohnwu.magisk             (Magisk Manager — если установлен как отдельное приложение)
  me.bmax.appisolation             (AppIsolation)
  com.android.faker                (Android Faker)
  ```
  Плюс любые другие root/xposed приложения
- **Scope в LSPosed:** Добавить `System Framework` + все приложения, от которых нужно скрыть список
- **Опасности:**
  - HMAL скрывает только на Java-уровне. Native-проверки (прямое чтение `/proc/mounts`) — не перехватывает
  - Конфликты с другими модулями, если оба хукают `PackageManager`

### 2.7 Frida Server (v17.7.2, arm64)

- **Тип:** Dynamic instrumentation toolkit
- **Роль:** Сниффинг API-вызовов идентификаторов в реальном времени (что запрашивает приложение и какие значения получает). Расположение на устройстве: `/data/local/tmp/frida-server`, скрипт: `modules/sniff_ids.js`
- **Опасности:** Обнаруживается GMS; не запускать при обычном использовании. После отладки — останавливать frida-server.
- **Подробно:** установка, команды, траблшутинг — в **[frida_guide.md](frida_guide.md)**.

### 2.8 Tricky Store

- **Тип:** Magisk-модуль (поддерживается также KernelSU, APatch)
- **Роль:** Обход проверок Google Play Integrity (и прежнего SafetyNet) на уровне **key attestation**. Подменяет цепочку сертификатов, которую Android отдаёт при аппаратной аттестации ключей, чтобы rooted-устройство выглядело как «чистое» для GMS и банковских приложений.
- **Принцип работы:** Хукает взаимодействие с Key Attestation (см. ниже): подменяет или генерирует цепочку сертификатов так, что Play Integrity возвращает PASS (BASIC/DEVICE). Работает в памяти, без постоянного изменения системных разделов.

#### Keybox и TEE

**Keybox** — криптографические учётные данные для device attestation. Содержит приватный ключ (EC) и цепочку сертификатов (X.509), которые доказывают Google, что устройство «настоящее». На штатных устройствах keybox прошивается производителем в защищённое хранилище (TEE) и недоступен пользователю. Для Tricky Store используется файл `keybox.xml` с утекшими keybox от реальных устройств.

**TEE (Trusted Execution Environment)** — защищённая часть процессора (ARM TrustZone), которая хранит криптографические ключи и генерирует цепочки сертификатов для attestation. На rooted-устройствах TEE может отказываться выдавать цепочки или выдавать «плохие» (с пометкой о разблокированном bootloader).

#### Режимы работы

**Leaf Hack (по умолчанию):**
- Требует рабочего TEE (TEE должен выдать цепочку, даже «плохую»)
- Tricky Store перехватывает существующую цепочку от TEE и **переподписывает** leaf-сертификат ключом из `keybox.xml`
- Результат: Google получает валидную цепочку с «чистым» содержимым (bootloader заблокирован)
- Используется когда TEE работает, но устройство rooted

**Cert Generating (Generate mode):**
- Используется когда TEE не работает (teeBroken) или отказывается выдавать цепочку
- Tricky Store **генерирует цепочку с нуля**, подписывая её ключом из `keybox.xml`
- Результат: полная цепочка сертификатов, созданная Tricky Store, но с валидной подписью
- Принудительно включается через `!` после имени пакета в `target.txt`; принудительно отключается через `?`

**Важно:** В обоих режимах keybox **не генерируется** — он берётся из `keybox.xml`. Генерируется только цепочка сертификатов (certificate chain), которая подписывается ключом из keybox.

#### Без keybox.xml

Если `keybox.xml` отсутствует, Tricky Store использует встроенный **AOSP keybox** (публичные тестовые ключи). Это позволяет пройти BASIC и иногда DEVICE integrity, но STRONG обычно не проходит (требуются реальные аппаратные ключи).

#### Конфигурация

- **`/data/adb/tricky_store/target.txt`** — список пакетов (по одному на строку), для которых применяется обход. Суффиксы: `!` (force Generate), `?` (force Leaf Hack)
- **`/data/adb/tricky_store/keybox.xml`** — опционально, содержит приватный ключ и цепочку сертификатов в PEM-формате
- **`/data/adb/tricky_store/devconfig.toml`** — опционально, настройки патч-уровня безопасности и версии Android

#### Требования

- Android 10+, Magisk с Zygisk (или KernelSU/APatch)
- Часто используется вместе с **Shamiko** (скрытие root) и **Tricky Addon** (актуальный список целей и конфигурация)

#### Опасности

- С версии 1.1.0 модуль закрыт исходный код
- Обновления Google могут ломать обход — нужны обновления Tricky Store/Tricky Addon
- Конфликты возможны с другими модулями, трогающими attestation (например, старые Play Integrity Fix)
- Утекшие keybox могут быть отозваны Google при массовом использовании (revoked) → Play Integrity перестаёт проходить
- Один keybox на многих устройствах с разными IMEI/Serial выглядит подозрительно для Google → возможна блокировка создания аккаунтов

### 2.9 Tricky Addon

- **Тип:** Magisk-модуль, дополнение к Tricky Store
- **Роль:** Обновляет и расширяет **целевой список** приложений и параметры, с которыми работает Tricky Store; не заменяет Tricky Store, а дополняет его.
- **Зачем:** Google и банки меняют версии GMS и условия проверок — Tricky Addon подтягивает актуальные списки пакетов/сигнатур и настройки, чтобы обход оставался рабочим без ручного редактирования конфигов.
- **Дополнительно:** Улучшает поддержку устройств с нерабочим TEE (Trusted Execution Environment): помогает генерировать валидные цепочки сертификатов, имитирующие «нормальную» аппаратную аттестацию.
- **Установка:** Через Magisk Manager → Модули → Установить из файла. После установки — перезагрузка. Tricky Store должен быть установлен первым.
- **Опасности:** Зависимость от Tricky Store; при несовместимости версий возможны сбои Play Integrity или загрузки.

### 2.10 Key Attestation (контекст)

- **Что это:** В Android **Key Attestation** (аттестация ключей) — механизм, при котором ключи в AndroidKeyStore могут быть сертифицированы цепочкой, подписанной аппаратным доверенным окружением (TEE/StrongBox). Приложение или сервер (в т.ч. Google Play Services) запрашивает эту цепочку и по ней судит: устройство «штатное», без рут/перепрошивки или нет.
- **Связь с Play Integrity:** Play Integrity (и старый SafetyNet) опирается в том числе на результат key attestation. Если цепочка указывает на модифицированное окружение или не проходит проверку — DEVICE integrity не проходит, банки и часть сервисов блокируют доступ.
- **Зачем это в гайде:** Tricky Store и Tricky Addon работают именно на этом уровне — подменяют или генерируют цепочки сертификатов для key attestation, чтобы GMS получал «чистый» ответ. Понимание контекста помогает не путать их с чисто «root-hide» модулями (вроде Shamiko): те скрывают следы root, а Tricky Store решает задачу **аттестации** на стороне ключей/сертификатов.

### 2.11 Native Detector

- **Тип:** Инструмент диагностики (приложение / LSPosed-модуль в разных вариантах). Известны репозитории: LSPosed/NativeDetector (архивирован), Dr-TSNG/NativeDetector.
- **Роль:** Показывает, **что видит** нативное (native) окружение с точки зрения внедрений в Zygote: детектирует инжект через Riru, Zygisk, наличие LSPosed, Hide My Applist (HMA) и т.п. Нужен чтобы проверить, насколько хорошо root и Xposed скрыты от нативных проверок.
- **Зачем использовать:** Если приложение (банк, игра, Google) падает по «root detected» или «tampering», Native Detector помогает понять, по какому вектору идёт обнаружение: Zygote-инжект, список пакетов, файловая система и т.д. По результатам можно корректировать DenyList (Shamiko), HMAL, отключение модулей для конкретного приложения.
- **Ограничения:** Детектирует именно нативные следы (библиотеки в процессах, маппинги, хуки на уровне native). Полностью «обнулить» срабатывания Native Detector на сильно модифицированной системе часто невозможно — LSPosed и HMAL сами по себе оставляют следы, которые часть проверок видит. В сообществах нередко советуют воспринимать его как диагностику, а не как обязательную «зелёную галочку» для всех приложений.
- **Опасности:** Нет; это инструмент проверки. Не ставить в DenyList/scope приложений, которые должны не видеть root — иначе логика проверки может исказиться.

---

## 3. Архитектура: как модули работают вместе

```
┌─────────────────────────────────────────────────────┐
│                  Zygote (init)                       │
│                                                     │
│  ┌──────────┐    ┌──────────┐    ┌───────────────┐  │
│  │  Zygisk  │───►│ LSPosed  │───►│ Android Faker │  │
│  │ (Magisk) │    │Framework │    │ (хуки Java)   │  │
│  └──────────┘    └──────────┘    └───────────────┘  │
│       │                │                            │
│       │                │         ┌───────────────┐  │
│       │                └────────►│    HMAL       │  │
│       │                          │(скрытие apps) │  │
│       │                          └───────────────┘  │
│       │                                             │
│  ┌──────────┐                                       │
│  │ Shamiko  │ ← скрывает root/Zygisk от DenyList    │
│  └──────────┘                                       │
└─────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────┐
│              Magisk (системный уровень)              │
│                                                     │
│  ┌───────────────────────────────────────────────┐  │
│  │      Tricky Store + Tricky Addon              │  │
│  │  (обход Play Integrity через key attestation) │  │
│  └───────────────────────────────────────────────┘  │
│                                                     │
│  Перехватывает запросы к Key Attestation API,       │
│  подменяет/генерирует цепочки сертификатов         │
└─────────────────────────────────────────────────────┘

Порядок загрузки при старте приложения:
1. Zygote форкает процесс
2. Magisk загружает Tricky Store → готов к перехвату attestation
3. Zygisk внедряется
4. Shamiko проверяет DenyList → если приложение в списке, скрывает root
5. LSPosed загружает модули (AF, HMAL) → хукают Java-методы
6. Приложение стартует:
   - Вызывает getImei() → получает фейк от AF
   - Запрашивает Play Integrity → получает подменённую цепочку от Tricky Store
```

### Разделение ответственности

| Задача | Модуль |
|---|---|
| Root-доступ + Zygisk | Magisk |
| Хуки Java-методов в приложениях | LSPosed → Android Faker / HMAL |
| Подмена идентификаторов | Android Faker |
| Скрытие root от приложений | Shamiko (через DenyList) |
| Обход Play Integrity (key attestation) | Tricky Store + Tricky Addon |
| Скрытие приложений (Magisk, LSPosed и др.) | HMAL |
| Диагностика: «что видит приложение?» | Mantle Verify |
| Диагностика: нативные следы (Zygisk, LSPosed, HMA) | Native Detector |
| Отладка: «какие API вызываются?» | Frida + sniff_ids.js |

---

## 4. Пошаговый гайд: «Стать новым устройством»

### Предварительные условия

- [x] Magisk установлен, Zygisk включён
- [x] LSPosed установлен и работает
- [x] Shamiko установлен (флэшнут через Magisk)
- [x] Tricky Store установлен (флэшнут через Magisk)
- [x] Tricky Addon установлен (флэшнут через Magisk, опционально, но рекомендуется)
- [x] Android Faker, HMAL установлены как приложения
- [x] AF и HMAL активированы в LSPosed Manager

### Шаг 0. Подготовка — генерация новых идентификаторов

Перед началом нужно подготовить набор **консистентных** идентификаторов. Нельзя менять только IMEI — все идентификаторы должны быть логически совместимы.

**Правила генерации:**

1. **IMEI** — 15 цифр, должен проходить Luhn-проверку. Можно использовать генератор: TAC (первые 8 цифр) от существующего устройства + случайные 6 + контрольная
2. **Serial Number** — буквенно-цифровой, формат зависит от производителя (Samsung: 11 символов, например `R58M42XXXXX`)
3. **Android ID** — 16 hex-символов (случайных)
4. **Wi-Fi MAC** — 6 пар hex, первый байт чётный (unicast), например `02:xx:xx:xx:xx:xx`
5. **Bluetooth MAC** — аналогично Wi-Fi, но другой
6. **Build Fingerprint** — **НЕ МЕНЯТЬ** если не знаешь что делаешь. Должен соответствовать реальной прошивке, иначе Play Integrity проваливается

> **Совет:** используй идентификаторы от того же модели устройства (SM-A515F), но с другими серийниками. Так Build.MODEL / Build.DEVICE остаются валидными.

### Шаг 1. Выйти из Google-аккаунта

Настройки → Аккаунты → Google → Удалить аккаунт. Команды adb и удаление `accounts_ce.db` — в [device_cleanup_reset.md](device_cleanup_reset.md#1-выход-из-google-аккаунта).

**Почему:** если аккаунт залогинен — Google привяжет новые идентификаторы к старому аккаунту.

### Шаг 2. Очистить все данные Google-сервисов

Полный список команд (GMS, GSF, Play Store, Gmail, WebView, FCM и т.д.) — в [device_cleanup_reset.md](device_cleanup_reset.md#2-очистка-данных-google-сервисов).

### Шаг 3. Сбросить Android ID (SSAID)

Удалить `settings_ssaid.xml`, затем **перезагрузка** (система пересоздаст файл). Команды — в [device_cleanup_reset.md](device_cleanup_reset.md#3-сброс-android-id-ssaid).

### Шаг 4. Настроить Tricky Store

1. **Проверить установку:** Magisk → Модули → Tricky Store должен быть активен
2. **Получить keybox (опционально):** В Tricky Store можно запросить валидный keybox через меню: **keybox > valid**. Это даст доступ к утекшим keybox от реальных устройств. Поместить полученный keybox в `/data/adb/tricky_store/keybox.xml` (PEM-формат). Без keybox используется встроенный AOSP keybox (обычно проходит BASIC/DEVICE, но не STRONG)
3. **Настройка target.txt (опционально):** Отредактировать `/data/adb/tricky_store/target.txt` — добавить пакеты, для которых нужен обход (по одному на строку). Суффиксы: `!` (force Generate mode), `?` (force Leaf Hack)
   - **Рекомендация:** Для лучшей совместимости использовать **Cert Generating mode** (`!` после имени пакета), особенно на устройствах с нестабильным TEE или при проблемах с Leaf Hack
4. **Tricky Addon:** Если установлен, он автоматически обновляет списки целей — дополнительная настройка не требуется

**Важно:** Tricky Store работает на уровне Magisk и не требует настройки scope в LSPosed — он перехватывает запросы к Key Attestation API системно.

### Шаг 5. Настроить подмену в Android Faker

1. Открыть приложение **Android Faker**
2. Выбрать профиль (или создать новый)
3. Заполнить поля:

| Поле | Что вписать |
|---|---|
| IMEI 1 | Новый валидный IMEI (Luhn!) |
| IMEI 2 | Новый валидный IMEI (другой) |
| Serial Number | Новый серийник (формат Samsung) |
| Android ID | 16 hex-символов |
| Wi-Fi MAC | Новый MAC (02:XX:XX:XX:XX:XX) |
| BT MAC | Новый MAC (отличный от Wi-Fi) |
| GAID | Оставить пустым (сгенерируется новый) |
| Build.MODEL | `SM-A515F` (оставить реальный) |
| Build.FINGERPRINT | **Не менять** |
| Build.BRAND | `samsung` (оставить реальный) |
| Build.DEVICE | `a51` (оставить реальный) |

4. Сохранить профиль
5. Включить профиль для целевых приложений

### Шаг 6. Проверить scope в LSPosed

Открыть LSPosed Manager → Модули → Android Faker → Scope:

```
✅ System Framework          (обязательно! — подменяет Build.*, SSAID)
✅ com.google.android.gms    (Google Play Services)
✅ com.google.android.gsf    (Google Services Framework)
✅ com.android.vending        (Play Store)
✅ com.google.android.gm      (Gmail)
✅ com.mantle.verify           (для проверки)
```

Открыть LSPosed Manager → Модули → HMAL → Scope:

```
✅ System Framework
✅ com.google.android.gms
✅ com.google.android.gsf
✅ com.android.vending
✅ com.google.android.gm
```

### Шаг 7. Настроить Shamiko (DenyList)

Magisk → Настройки → Настроить DenyList:

```
✅ com.google.android.gms          (выбрать ВСЕ процессы)
✅ com.google.android.gsf
✅ com.android.vending
✅ com.google.android.gm
```

> **Внимание:** для `com.google.android.gms` нужно развернуть и выбрать **все** подпроцессы (их много: `.persistent`, `.unstable`, `.ui` и т.д.)

### Шаг 8. Настроить HMAL

В приложении HMAL → Blacklist → Для Google-приложений скрыть:

```
io.github.lsposed.manager
com.topjohnwu.magisk
com.android.faker (Android Faker)
me.bmax.appisolation
org.lsposed.manager
```

### Шаг 9. Перезагрузить устройство

```bash
adb reboot
```

**Почему:** перезагрузка необходима для:
- Применения нового SSAID
- Активации новых настроек AF
- Активации Tricky Store (Magisk-модуль загружается при старте)
- Перезапуска LSPosed-хуков
- Очистки кэша DroidGuard

### Шаг 10. Проверить подмену

**Метод 1 — Mantle Verify:**

1. Открыть Mantle Verify
2. Проверить что все идентификаторы = значения из Android Faker
3. Особое внимание на: IMEI, Serial, Android ID, Build Fingerprint


**Метод 2 — Key Attestation:**

1. Использовать приложение для проверки Key Attestation (например, **Key Attestation Demo** или встроенные инструменты в Tricky Store)
2. Проверить что цепочка сертификатов валидна и подписана keybox из Tricky Store
3. Убедиться что attestation проходит без ошибок

**Метод 3 — Native Detector:**

1. Установить и запустить **Native Detector** (см. раздел 2.11)
2. Проверить что детектируются только ожидаемые следы (Zygisk, LSPosed, HMA) — это нормально
3. Убедиться что нет критичных обнаружений, которые могут привести к блокировке приложений
4. Если Native Detector показывает проблемы — скорректировать DenyList (Shamiko) или настройки HMAL

**Метод 4 — Frida (для глубокой проверки):** команды запуска сервера, сниффинг GMS и Mantle Verify — в **[frida_guide.md](frida_guide.md)**. После проверки обязательно остановить frida-server.

### Шаг 11. Войти в Google-аккаунт

1. Открыть Play Store (или Gmail)
2. Войти в аккаунт
3. Google выполнит новый **device checkin** с подменёнными идентификаторами
4. Устройство будет зарегистрировано как «новое»

---

## 5. Frida

Установка frida-server, запуск/остановка, сниффинг приложений (GMS, Gmail, Play Store, Mantle Verify), таблица перехватываемых API и траблшутинг — в отдельном файле:

**[frida_guide.md](frida_guide.md)** — полный гайд по Frida для сниффинга идентификаторов.

---

## 6. Очистка и сброс

Все команды очистки данных Google, сброса SSAID, минимальная и полная очистка, проверка остатков — в отдельном файле:

**[device_cleanup_reset.md](device_cleanup_reset.md)** — выход из аккаунта, очистка GMS/GSF/Play Store, сброс Android ID, шпаргалка команд.

---

## 7. Таблица: что хукать и почему

### Уровни перехвата

| Уровень | Инструмент | Что перехватывает | Надёжность |
|---|---|---|---|
| **Java API** | Android Faker (LSPosed) | Все вызовы через Java SDK (`getImei()`, `Build.SERIAL` и т.д.) | Высокая для обычных приложений |
| **System Properties** | Android Faker | `SystemProperties.get("ro.serialno")` и аналогичные | Высокая |
| **ContentResolver** | Android Faker | Запросы к `Settings.Secure`, GSF | Высокая |
| **Native (JNI)** | *Не перехватывается AF* | Прямые вызовы через `dlopen`/`dlsym`, чтение `/proc/`, `ioctl` | AF не может |

### Полная таблица хуков

| Идентификатор | Java-метод | Зачем хукать | Кто использует |
|---|---|---|---|
| IMEI | `TelephonyManager.getImei()` | Главный аппаратный ID, отправляется при checkin | GMS, GSF |
| IMEI (legacy) | `TelephonyManager.getDeviceId()` | Deprecated, но до сих пор вызывается | Старые версии GMS |
| MEID | `TelephonyManager.getMeid()` | CDMA-аналог IMEI | GMS |
| Serial | `Build.getSerial()`, `Build.SERIAL` | Серийный номер — часть device fingerprint | GMS, SafetyNet |
| Serial (native) | `SystemProperties.get("ro.serialno")` | Прямое чтение system property | GMS, DroidGuard |
| Android ID | `Settings.Secure.getString(_, "android_id")` | Уникальный per-app ID | GMS, все Google-приложения |
| Build.FINGERPRINT | `Build.FINGERPRINT` (поле) | Идентификатор прошивки, Play Integrity | GMS, SafetyNet |
| Build.MODEL | `Build.MODEL` (поле) | Модель устройства | GMS, аналитика |
| Wi-Fi MAC | `WifiInfo.getMacAddress()` | MAC сети — часть device fingerprint | GMS |
| Wi-Fi MAC (native) | `NetworkInterface.getHardwareAddress()` | Альтернативный способ получить MAC | GMS, DroidGuard |
| BT MAC | `BluetoothAdapter.getAddress()` | Bluetooth MAC — дополнительный ID | GMS |
| GAID | `AdvertisingIdClient.Info.getId()` | Рекламный ID — кросс-приложенческий трекинг | Google Ads, аналитика |
| Widevine DRM ID | `MediaDrm.getPropertyByteArray("deviceUniqueId")` | Уникальный ID DRM-чипа — **сложно подменить** | GMS, Netflix, DRM-контент |
| GSF ID | `ContentResolver.query("gservices")` | ID устройства в Google — генерируется после checkin | GSF, GMS |
| IMSI | `TelephonyManager.getSubscriberId()` | ID абонента в сети оператора | GMS |
| ICCID | `TelephonyManager.getSimSerialNumber()` | Серийный номер SIM | GMS |
| Accounts | `AccountManager.getAccounts()` | Список аккаунтов на устройстве | GMS, все Google-приложения |

### Что НЕ перехватывается Android Faker

| Вектор | Описание | Риск |
|---|---|---|
| **DroidGuard / Play Integrity** | Native-код в `com.google.android.gms`, читает идентификаторы через JNI / `/proc/` / `ioctl` | Высокий — DroidGuard может обнаружить расхождение |
| **Прямое чтение `/proc/`** | Приложение может читать `/proc/cpuinfo`, `/proc/net/arp`, `/proc/self/maps` | Средний |
| **SELinux-контекст** | Root оставляет следы в SELinux audit log | Скрывается Shamiko |
| **Hardware attestation** | Аппаратная аттестация ключей (TEE) — не подменяется | Высокий, но проверяется только при STRONG integrity |

---