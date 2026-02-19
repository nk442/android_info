# Frida: сниффинг идентификаторов

> Установка, запуск и использование Frida для мониторинга API-вызовов идентификаторов на Android.  
> Контекст модулей и подмена ID — в [android_knowledge_base.md](android_knowledge_base.md).

---

## Оглавление

1. [Назначение и ограничения](#1-назначение-и-ограничения)
2. [Установка и подготовка](#2-установка-и-подготовка)
3. [Запуск и остановка](#3-запуск-и-остановка)
4. [Сниффинг приложений](#4-сниффинг-приложений)
5. [Что перехватывает sniff_ids.js](#5-что-перехватывает-sniff_idsjs)
6. [Траблшутинг](#6-траблшутинг)
7. [Шпаргалка команд](#7-шпаргалка-команд)

---

## 1. Назначение и ограничения

**Для чего:** перехват и логирование вызовов API идентификаторов (IMEI, Serial, Android ID, MAC, GAID и т.д.) в реальном времени. Нужно чтобы понять, **какие** методы вызывает приложение и **какие** значения получает (до и после подмены через Android Faker).

**Ограничения и риски:**

- Frida **обнаруживается** Google Play Services (инжект `frida-agent.so`, виден в `/proc/self/maps`). **Не запускать frida-server при обычном использовании** — только для отладки.
- После проверки подмены через Frida **обязательно** остановить frida-server, иначе Shamiko и Play Integrity могут работать некорректно.
- Версия **frida-tools** на ПК и **frida-server** на устройстве должны совпадать (здесь: 17.7.2).

---

## 2. Установка и подготовка

### На ПК

```bash
pip install frida-tools
# или в venv проекта:
# source venv/bin/activate && pip install frida-tools
```

### На устройстве

- **Путь:** `/data/local/tmp/frida-server`
- **Бинарник:** `frida-server-17.7.2-android-arm64` (в папке `modules/`)

Первичная установка (если ещё не делал):

```bash
# Скачать (если нет локально)
wget https://github.com/frida/frida/releases/download/17.7.2/frida-server-17.7.2-android-arm64.xz
xz -d frida-server-17.7.2-android-arm64.xz

# Загрузить на устройство
adb push frida-server-17.7.2-android-arm64 /data/local/tmp/frida-server
adb shell "su -c 'chmod +x /data/local/tmp/frida-server'"
```

### Скрипт мониторинга

- **Файл:** `modules/sniff_ids.js`
- Хукает все основные Java-API идентификаторов и пишет вызовы в консоль Frida.

---

## 3. Запуск и остановка

### Запуск frida-server

```bash
adb shell "su -c '/data/local/tmp/frida-server &'"
```

### Проверка

```bash
frida-ps -U
```

Должен вывести список процессов на устройстве. Если ошибка — см. [Траблшутинг](#6-траблшутинг).

### Остановка

```bash
adb shell "su -c 'killall frida-server'"
```

Перед входом в Google-аккаунт или проверкой Play Integrity frida-server нужно останавливать.

---

## 4. Сниффинг приложений

Все команды предполагают, что ты в корне проекта `android/` и frida-server уже запущен.

### Запуск приложения с инжектом (spawn)

Скрипт подхватывает процесс с момента старта:

```bash
# Gmail
frida -U -f com.google.android.gm -l ./modules/sniff_ids.js

# Mantle Verify — проверить какие ID видит приложение
frida -U -f com.mantle.verify -l ./modules/sniff_ids.js

# Play Store
frida -U -f com.android.vending -l ./modules/sniff_ids.js
```

### Подключение к уже запущенному процессу (attach)

Удобно для Google Play Services (много подпроцессов, долго живёт):

```bash
# Очистить GMS, подождать перезапуска, подключиться
adb shell su -c "pm clear com.google.android.gms" && sleep 3 && frida -U com.google.android.gms -l ./modules/sniff_ids.js
```

### Универсальный шаблон

```bash
frida -U -f <package> -l ./modules/sniff_ids.js   # spawn
frida -U <package> -l ./modules/sniff_ids.js      # attach к запущенному
```

Вывод идёт в терминал: каждый перехваченный вызов с тегом `[IMEI]`, `[SERIAL]`, `[ANDROID_ID]` и т.д.

---

## 5. Что перехватывает sniff_ids.js

Скрипт `modules/sniff_ids.js` хукает следующие API:

| Категория | Методы |
|---|---|
| **Telephony** | `getImei()`, `getDeviceId()`, `getMeid()`, `getSubscriberId()`, `getLine1Number()`, `getSimSerialNumber()`, `getSimOperator()`, `getNetworkOperator()` |
| **Serial / Build** | `Build.SERIAL`, `Build.getSerial()`, `Build.FINGERPRINT`, `Build.MODEL`, `Build.BRAND`, `Build.DEVICE` и остальные поля Build / Build.VERSION |
| **Android ID** | `Settings.Secure.getString(resolver, "android_id")` |
| **GSF ID** | `ContentResolver.query()` с URI, содержащим `gservices` или `gsf` |
| **Wi-Fi MAC** | `WifiInfo.getMacAddress()`, `NetworkInterface.getHardwareAddress()` |
| **Bluetooth** | `BluetoothAdapter.getAddress()` |
| **GAID** | `AdvertisingIdClient.Info.getId()` |
| **DRM / Widevine** | `MediaDrm.getPropertyByteArray("deviceUniqueId")`, `MediaDrm.getPropertyString()` |
| **Accounts** | `AccountManager.getAccounts()`, `getAccountsByType()` |
| **System Properties** | `SystemProperties.get()` для `ro.serialno`, `ro.product.*`, `ro.build.*` и др. |
| **KeyStore** | `KeyStore.getInstance("AndroidKeyStore")` |
| **Fingerprint** | `FingerprintManager.getEnrolledFingerprints()` |

Использование: запускаешь целевое приложение под Frida, выполняешь в нём действия (открытие экранов, логин и т.д.) и смотришь в логе, какие методы вызываются и с какими результатами.

---

## 6. Траблшутинг

### Frida не подключается / frida-ps -U не видит устройство

1. **frida-server не запущен**  
   ```bash
   adb shell "su -c '/data/local/tmp/frida-server &'"
   ```

2. **Разные версии frida-tools и frida-server**  
   На ПК: `pip show frida` / `frida --version`. На устройстве — бинарник 17.7.2. Версии должны совпадать.

3. **SELinux блокирует**  
   Временно для отладки:  
   ```bash
   adb shell "su -c 'setenforce 0'"
   ```
   Не оставляй enforcing=0 надолго.

4. **USB-отладка выключена**  
   Настройки → Для разработчиков → Отладка по USB.

5. **Несколько устройств**  
   Указать устройство: `frida -D <device_id> -U -f ...` или отключить лишние по `adb devices`.

### Приложение сразу закрывается при spawn

- Убедиться что пакет правильный: `adb shell pm list packages | grep google`
- Попробовать attach вместо spawn: сначала запустить приложение вручную, потом `frida -U <package> -l ./modules/sniff_ids.js`

### Нет вывода по идентификаторам

- Приложение может не вызывать эти API на текущем экране. Походить по разделам, попытаться войти в аккаунт, открыть настройки.
- Для GMS лучше смотреть процесс сразу после `pm clear` и входа в аккаунт — в этот момент идёт checkin и много вызовов.

---

## 7. Шпаргалка команд

```bash
# ─── Сервер ───
adb shell "su -c '/data/local/tmp/frida-server &'"   # запуск
adb shell "su -c 'killall frida-server'"              # остановка

# ─── Проверка ───
frida-ps -U

# ─── Сниффинг (spawn) ───
frida -U -f <package> -l ./modules/sniff_ids.js

# ─── Сниффинг (attach) ───
frida -U <package> -l ./modules/sniff_ids.js

# ─── Пример: GMS после clear ───
adb shell su -c "pm clear com.google.android.gms" && sleep 3 && frida -U com.google.android.gms -l ./modules/sniff_ids.js
```

Команды очистки данных и сброса — в [device_cleanup_reset.md](device_cleanup_reset.md).
