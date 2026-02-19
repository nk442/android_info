Java.perform(function() {
    console.log("=== ПОЛНЫЙ МОНИТОРИНГ ИДЕНТИФИКАТОРОВ ===\n");

    // ==================== TELEPHONY ====================

    var tm = Java.use("android.telephony.TelephonyManager");

    try {
        tm.getImei.overload().implementation = function() {
            var result = this.getImei();
            console.log("[IMEI] getImei() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getImei.overload("int").implementation = function(slot) {
            var result = this.getImei(slot);
            console.log("[IMEI] getImei(slot=" + slot + ") => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getDeviceId.overload().implementation = function() {
            var result = this.getDeviceId();
            console.log("[DEVICE_ID] getDeviceId() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getDeviceId.overload("int").implementation = function(slot) {
            var result = this.getDeviceId(slot);
            console.log("[DEVICE_ID] getDeviceId(slot=" + slot + ") => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getMeid.overload().implementation = function() {
            var result = this.getMeid();
            console.log("[MEID] getMeid() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getMeid.overload("int").implementation = function(slot) {
            var result = this.getMeid(slot);
            console.log("[MEID] getMeid(slot=" + slot + ") => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getSubscriberId.overload().implementation = function() {
            var result = this.getSubscriberId();
            console.log("[IMSI] getSubscriberId() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getSubscriberId.overload("int").implementation = function(slot) {
            var result = this.getSubscriberId(slot);
            console.log("[IMSI] getSubscriberId(slot=" + slot + ") => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getLine1Number.overload().implementation = function() {
            var result = this.getLine1Number();
            console.log("[PHONE] getLine1Number() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getSimSerialNumber.overload().implementation = function() {
            var result = this.getSimSerialNumber();
            console.log("[ICCID] getSimSerialNumber() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getSimOperator.overload().implementation = function() {
            var result = this.getSimOperator();
            console.log("[SIM_OPERATOR] getSimOperator() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getSimOperatorName.overload().implementation = function() {
            var result = this.getSimOperatorName();
            console.log("[SIM_OPERATOR_NAME] getSimOperatorName() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getNetworkOperator.overload().implementation = function() {
            var result = this.getNetworkOperator();
            console.log("[NETWORK_OPERATOR] getNetworkOperator() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getNetworkOperatorName.overload().implementation = function() {
            var result = this.getNetworkOperatorName();
            console.log("[NETWORK_OPERATOR_NAME] getNetworkOperatorName() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getSimCountryIso.overload().implementation = function() {
            var result = this.getSimCountryIso();
            console.log("[SIM_COUNTRY] getSimCountryIso() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getNetworkCountryIso.overload().implementation = function() {
            var result = this.getNetworkCountryIso();
            console.log("[NETWORK_COUNTRY] getNetworkCountryIso() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        tm.getPhoneType.overload().implementation = function() {
            var result = this.getPhoneType();
            var types = {0: "NONE", 1: "GSM", 2: "CDMA", 3: "SIP"};
            console.log("[PHONE_TYPE] getPhoneType() => " + (types[result] || result));
            return result;
        };
    } catch(e) {}

    // ==================== SERIAL ====================

    try {
        var build = Java.use("android.os.Build");
        console.log("[SERIAL] Build.SERIAL = " + build.SERIAL.value);
        console.log("[BUILD] FINGERPRINT = " + build.FINGERPRINT.value);
        console.log("[BUILD] MODEL = " + build.MODEL.value);
        console.log("[BUILD] BRAND = " + build.BRAND.value);
        console.log("[BUILD] DEVICE = " + build.DEVICE.value);
        console.log("[BUILD] PRODUCT = " + build.PRODUCT.value);
        console.log("[BUILD] MANUFACTURER = " + build.MANUFACTURER.value);
        console.log("[BUILD] HARDWARE = " + build.HARDWARE.value);
        console.log("[BUILD] BOARD = " + build.BOARD.value);
        console.log("[BUILD] DISPLAY = " + build.DISPLAY.value);
        console.log("[BUILD] HOST = " + build.HOST.value);
        console.log("[BUILD] BOOTLOADER = " + build.BOOTLOADER.value);
        console.log("[BUILD] TAGS = " + build.TAGS.value);
        console.log("[BUILD] TYPE = " + build.TYPE.value);
        console.log("[BUILD] ID = " + build.ID.value);
        console.log("[BUILD] USER = " + build.USER.value);
        try {
            var abis = build.SUPPORTED_ABIS.value;
            var abiList = [];
            for (var k = 0; k < abis.length; k++) abiList.push(String(abis[k]));
            console.log("[BUILD] SUPPORTED_ABIS = " + abiList.join(", "));
        } catch(e2) {}
        try { console.log("[BUILD] RADIO = " + build.getRadioVersion()); } catch(e2) {}

        var version = Java.use("android.os.Build$VERSION");
        console.log("[BUILD] SDK_INT = " + version.SDK_INT.value);
        console.log("[BUILD] RELEASE = " + version.RELEASE.value);
        console.log("[BUILD] SECURITY_PATCH = " + version.SECURITY_PATCH.value);
        console.log("[BUILD] INCREMENTAL = " + version.INCREMENTAL.value);
        console.log("[BUILD] CODENAME = " + version.CODENAME.value);

        build.getSerial.implementation = function() {
            var result = this.getSerial();
            console.log("[SERIAL] Build.getSerial() => " + result);
            return result;
        };
    } catch(e) { console.log("Build error: " + e); }

    // ==================== SETTINGS (SECURE / GLOBAL / SYSTEM) ====================

    try {
        var secure = Java.use("android.provider.Settings$Secure");
        secure.getString.overload(
            "android.content.ContentResolver", "java.lang.String"
        ).implementation = function(resolver, name) {
            var result = this.getString(resolver, name);
            console.log("[SETTINGS_SECURE] getString(" + name + ") => " + result);
            return result;
        };
    } catch(e) {}

    try {
        var settingsGlobal = Java.use("android.provider.Settings$Global");
        settingsGlobal.getString.overload(
            "android.content.ContentResolver", "java.lang.String"
        ).implementation = function(resolver, name) {
            var result = this.getString(resolver, name);
            console.log("[SETTINGS_GLOBAL] getString(" + name + ") => " + result);
            return result;
        };
    } catch(e) {}

    try {
        var settingsSystem = Java.use("android.provider.Settings$System");
        settingsSystem.getString.overload(
            "android.content.ContentResolver", "java.lang.String"
        ).implementation = function(resolver, name) {
            var result = this.getString(resolver, name);
            console.log("[SETTINGS_SYSTEM] getString(" + name + ") => " + result);
            return result;
        };
    } catch(e) {}

    // ==================== GSF ID ====================

    try {
        var contentResolver = Java.use("android.content.ContentResolver");
        var uri = Java.use("android.net.Uri");

        contentResolver.query.overload(
            "android.net.Uri",
            "[Ljava.lang.String;",
            "java.lang.String",
            "[Ljava.lang.String;",
            "java.lang.String"
        ).implementation = function(u, projection, selection, selectionArgs, sortOrder) {
            var uriStr = u.toString();
            if (uriStr.indexOf("gservices") !== -1 || uriStr.indexOf("gsf") !== -1) {
                console.log("[GSF] ContentResolver.query() uri=" + uriStr);
                if (selectionArgs !== null) {
                    for (var i = 0; i < selectionArgs.length; i++) {
                        console.log("[GSF]   selectionArg[" + i + "] = " + selectionArgs[i]);
                    }
                }
            }
            return this.query(u, projection, selection, selectionArgs, sortOrder);
        };
    } catch(e) {}

    // ==================== WIFI / NETWORK ====================

    try {
        var wifiInfo = Java.use("android.net.wifi.WifiInfo");

        wifiInfo.getMacAddress.implementation = function() {
            var result = this.getMacAddress();
            console.log("[WIFI] getMacAddress() => " + result);
            return result;
        };

        wifiInfo.getSSID.implementation = function() {
            var result = this.getSSID();
            console.log("[WIFI] getSSID() => " + result);
            return result;
        };

        wifiInfo.getBSSID.implementation = function() {
            var result = this.getBSSID();
            console.log("[WIFI] getBSSID() => " + result);
            return result;
        };

        wifiInfo.getIpAddress.implementation = function() {
            var result = this.getIpAddress();
            var ip = (result & 0xFF) + "." + ((result >> 8) & 0xFF) + "." +
                     ((result >> 16) & 0xFF) + "." + ((result >> 24) & 0xFF);
            console.log("[WIFI] getIpAddress() => " + ip);
            return result;
        };

        wifiInfo.getFrequency.implementation = function() {
            var result = this.getFrequency();
            console.log("[WIFI] getFrequency() => " + result + " MHz");
            return result;
        };
    } catch(e) {}

    try {
        var networkInterface = Java.use("java.net.NetworkInterface");
        networkInterface.getHardwareAddress.implementation = function() {
            var result = this.getHardwareAddress();
            if (result !== null) {
                var mac = [];
                for (var i = 0; i < result.length; i++) {
                    mac.push(("0" + (result[i] & 0xFF).toString(16)).slice(-2));
                }
                console.log("[MAC] NetworkInterface.getHardwareAddress() [" +
                    this.getName() + "] => " + mac.join(":"));
            }
            return result;
        };
    } catch(e) {}

    // ==================== BLUETOOTH MAC ====================

    try {
        var btAdapter = Java.use("android.bluetooth.BluetoothAdapter");
        btAdapter.getAddress.implementation = function() {
            var result = this.getAddress();
            console.log("[BT_MAC] BluetoothAdapter.getAddress() => " + result);
            return result;
        };
    } catch(e) {}

    // ==================== ADVERTISING ID (GAID) ====================

    try {
        var adIdInfo = Java.use(
            "com.google.android.gms.ads.identifier.AdvertisingIdClient$Info"
        );
        adIdInfo.getId.implementation = function() {
            var result = this.getId();
            console.log("[GAID] AdvertisingIdClient.getId() => " + result);
            return result;
        };
    } catch(e) {}

    // ==================== MEDIADRM / WIDEVINE ====================

    try {
        var mediaDrm = Java.use("android.media.MediaDrm");
        mediaDrm.getPropertyByteArray.implementation = function(name) {
            var result = this.getPropertyByteArray(name);
            if (name === "deviceUniqueId") {
                var hex = [];
                for (var i = 0; i < result.length; i++) {
                    hex.push(("0" + (result[i] & 0xFF).toString(16)).slice(-2));
                }
                console.log("[DRM_ID] MediaDrm.getPropertyByteArray(deviceUniqueId) => " +
                    hex.join(""));
            }
            return result;
        };

        mediaDrm.getPropertyString.implementation = function(name) {
            var result = this.getPropertyString(name);
            console.log("[DRM] MediaDrm.getPropertyString(" + name + ") => " + result);
            return result;
        };
    } catch(e) {}

    // ==================== ACCOUNTS ====================

    try {
        var accountManager = Java.use("android.accounts.AccountManager");
        accountManager.getAccounts.implementation = function() {
            var result = this.getAccounts();
            console.log("[ACCOUNTS] AccountManager.getAccounts() => " + result.length + " accounts");
            for (var i = 0; i < result.length; i++) {
                console.log("[ACCOUNTS]   [" + i + "] " + result[i].type.value + ": " + result[i].name.value);
            }
            return result;
        };

        accountManager.getAccountsByType.implementation = function(type) {
            var result = this.getAccountsByType(type);
            console.log("[ACCOUNTS] getAccountsByType(" + type + ") => " + result.length + " accounts");
            for (var i = 0; i < result.length; i++) {
                console.log("[ACCOUNTS]   [" + i + "] " + result[i].name.value);
            }
            return result;
        };
    } catch(e) {}

    // ==================== SYSTEM PROPERTIES ====================

    try {
        var systemProperties = Java.use("android.os.SystemProperties");
        systemProperties.get.overload("java.lang.String").implementation = function(key) {
            var result = this.get(key);
            var interestingKeys = [
                "ro.serialno", "ro.boot.serialno",
                "ro.product.model", "ro.product.brand",
                "ro.product.name", "ro.product.device",
                "ro.product.manufacturer", "ro.hardware",
                "ro.build.fingerprint", "ro.build.display.id",
                "ro.build.id", "ro.build.type", "ro.build.tags",
                "ro.build.version.release", "ro.build.version.sdk",
                "ro.build.version.security_patch",
                "ro.build.version.incremental", "ro.build.description",
                "gsm.operator.alpha", "gsm.operator.numeric",
                "gsm.sim.operator.alpha", "gsm.sim.operator.numeric",
                "persist.sys.timezone",
                "ro.boot.hardware", "ro.board.platform",
                "net.hostname",
                "ro.debuggable", "ro.secure", "ro.adb.secure",
                "ro.boot.vbmeta.device_state", "ro.boot.verifiedbootstate",
                "ro.boot.flash.locked", "ro.boot.warranty_bit",
                "sys.oem_unlock_allowed",
                "ro.kernel.qemu", "ro.hardware.chipname",
                "ro.product.first_api_level",
                "persist.sys.usb.config",
                "ro.crypto.state",
                "gsm.nitz.time", "gsm.version.baseband"
            ];
            if (interestingKeys.indexOf(key) !== -1) {
                console.log("[SYSPROP] SystemProperties.get(" + key + ") => " + result);
            }
            return result;
        };

        systemProperties.get.overload("java.lang.String", "java.lang.String").implementation = function(key, def) {
            var result = this.get(key, def);
            var interestingKeys = [
                "ro.serialno", "ro.boot.serialno",
                "ro.product.model", "ro.product.brand",
                "ro.product.name", "ro.product.device",
                "ro.product.manufacturer", "ro.hardware",
                "ro.build.fingerprint", "ro.build.display.id",
                "ro.build.id", "ro.build.type", "ro.build.tags",
                "ro.build.version.release", "ro.build.version.sdk",
                "ro.build.version.security_patch",
                "ro.build.version.incremental", "ro.build.description",
                "gsm.operator.alpha", "gsm.operator.numeric",
                "gsm.sim.operator.alpha", "gsm.sim.operator.numeric",
                "persist.sys.timezone",
                "ro.boot.hardware", "ro.board.platform",
                "net.hostname",
                "ro.debuggable", "ro.secure", "ro.adb.secure",
                "ro.boot.vbmeta.device_state", "ro.boot.verifiedbootstate",
                "ro.boot.flash.locked", "ro.boot.warranty_bit",
                "sys.oem_unlock_allowed",
                "ro.kernel.qemu", "ro.hardware.chipname",
                "ro.product.first_api_level",
                "persist.sys.usb.config",
                "ro.crypto.state",
                "gsm.nitz.time", "gsm.version.baseband"
            ];
            if (interestingKeys.indexOf(key) !== -1) {
                console.log("[SYSPROP] SystemProperties.get(" + key + ", " + def + ") => " + result);
            }
            return result;
        };
    } catch(e) {}

    // ==================== KEYSTORE ====================

    try {
        var keyStore = Java.use("java.security.KeyStore");
        keyStore.getInstance.overload("java.lang.String").implementation = function(type) {
            var result = this.getInstance(type);
            if (type === "AndroidKeyStore") {
                console.log("[KEYSTORE] KeyStore.getInstance(AndroidKeyStore)");
            }
            return result;
        };
    } catch(e) {}

    // ==================== FINGERPRINT ====================

    try {
        var fingerprintManager = Java.use("android.hardware.fingerprint.FingerprintManager");
        fingerprintManager.getEnrolledFingerprints.implementation = function() {
            var result = this.getEnrolledFingerprints();
            console.log("[FINGERPRINT] getEnrolledFingerprints() => " + result.size() + " enrolled");
            return result;
        };
    } catch(e) {}

    // ==================== SUBSCRIPTION MANAGER (DUAL SIM) ====================

    try {
        var subManager = Java.use("android.telephony.SubscriptionManager");
        subManager.getActiveSubscriptionInfoList.implementation = function() {
            var result = this.getActiveSubscriptionInfoList();
            if (result !== null) {
                var subInfo = Java.use("android.telephony.SubscriptionInfo");
                console.log("[SUBSCRIPTION] getActiveSubscriptionInfoList() => " + result.size() + " SIMs");
                for (var s = 0; s < result.size(); s++) {
                    var info = Java.cast(result.get(s), subInfo);
                    try {
                        console.log("[SUBSCRIPTION]   [" + s + "] iccId=" + info.getIccId() +
                            " displayName=" + info.getDisplayName() +
                            " carrierName=" + info.getCarrierName() +
                            " number=" + info.getNumber() +
                            " countryIso=" + info.getCountryIso());
                    } catch(e2) {
                        console.log("[SUBSCRIPTION]   [" + s + "] " + info.toString());
                    }
                }
            }
            return result;
        };
    } catch(e) {}

    // ==================== DISPLAY METRICS ====================

    try {
        var display = Java.use("android.view.Display");
        var displayMetrics = Java.use("android.util.DisplayMetrics");

        display.getMetrics.overload("android.util.DisplayMetrics").implementation = function(outMetrics) {
            this.getMetrics(outMetrics);
            try {
                var dm = Java.cast(outMetrics, displayMetrics);
                console.log("[DISPLAY] getMetrics() " + dm.widthPixels.value + "x" +
                    dm.heightPixels.value + " density=" + dm.density.value +
                    " dpi=" + dm.densityDpi.value +
                    " xdpi=" + dm.xdpi.value + " ydpi=" + dm.ydpi.value);
            } catch(e2) { console.log("[DISPLAY] getMetrics() called"); }
        };

        display.getRealMetrics.overload("android.util.DisplayMetrics").implementation = function(outMetrics) {
            this.getRealMetrics(outMetrics);
            try {
                var dm = Java.cast(outMetrics, displayMetrics);
                console.log("[DISPLAY] getRealMetrics() " + dm.widthPixels.value + "x" +
                    dm.heightPixels.value + " density=" + dm.density.value +
                    " dpi=" + dm.densityDpi.value);
            } catch(e2) { console.log("[DISPLAY] getRealMetrics() called"); }
        };

        display.getRealSize.overload("android.graphics.Point").implementation = function(outSize) {
            this.getRealSize(outSize);
            try {
                var point = Java.cast(outSize, Java.use("android.graphics.Point"));
                console.log("[DISPLAY] getRealSize() " + point.x.value + "x" + point.y.value);
            } catch(e2) { console.log("[DISPLAY] getRealSize() called"); }
        };
    } catch(e) {}

    // ==================== LOCALE / TIMEZONE ====================

    try {
        var lastLocaleStr = null;
        var locale = Java.use("java.util.Locale");
        locale.getDefault.overload().implementation = function() {
            var result = this.getDefault();
            var str = result.toString();
            if (str !== lastLocaleStr) {
                console.log("[LOCALE] Locale.getDefault() => " + str);
                lastLocaleStr = str;
            }
            return result;
        };
    } catch(e) {}

    try {
        var lastTzStr = null;
        var timeZone = Java.use("java.util.TimeZone");
        timeZone.getDefault.implementation = function() {
            var result = this.getDefault();
            var tz = result.getID();
            if (tz !== lastTzStr) {
                console.log("[TIMEZONE] TimeZone.getDefault() => " + tz);
                lastTzStr = tz;
            }
            return result;
        };
    } catch(e) {}

    // ==================== WEBVIEW USERAGENT ====================

    try {
        var webSettings = Java.use("android.webkit.WebSettings");
        webSettings.getUserAgentString.implementation = function() {
            var result = this.getUserAgentString();
            console.log("[USERAGENT] getUserAgentString() => " + result);
            return result;
        };
    } catch(e) {}

    // ==================== PACKAGE MANAGER ====================

    try {
        var appPm = Java.use("android.app.ApplicationPackageManager");

        appPm.getInstalledPackages.overload("int").implementation = function(flags) {
            var result = this.getInstalledPackages(flags);
            console.log("[PACKAGES] getInstalledPackages(flags=" + flags + ") => " + result.size() + " packages");
            return result;
        };

        appPm.getInstalledApplications.overload("int").implementation = function(flags) {
            var result = this.getInstalledApplications(flags);
            console.log("[PACKAGES] getInstalledApplications(flags=" + flags + ") => " + result.size() + " apps");
            return result;
        };

        appPm.getInstallerPackageName.overload("java.lang.String").implementation = function(pkg) {
            var result = this.getInstallerPackageName(pkg);
            console.log("[PACKAGES] getInstallerPackageName(" + pkg + ") => " + result);
            return result;
        };
    } catch(e) {}

    // ==================== JAVA SYSTEM PROPERTIES ====================

    try {
        var javaSystem = Java.use("java.lang.System");
        javaSystem.getProperty.overload("java.lang.String").implementation = function(key) {
            var result = this.getProperty(key);
            var keys = [
                "http.agent", "os.arch", "os.name", "os.version",
                "java.vm.version", "java.vm.name",
                "file.encoding", "user.name", "user.home", "user.dir"
            ];
            if (keys.indexOf(key) !== -1) {
                console.log("[JAVA_PROP] System.getProperty(" + key + ") => " + result);
            }
            return result;
        };
    } catch(e) {}

    // ==================== RUNTIME.EXEC / PROCESSBUILDER ====================

    try {
        var runtime = Java.use("java.lang.Runtime");

        runtime.exec.overload("java.lang.String").implementation = function(cmd) {
            console.log("[EXEC] Runtime.exec(\"" + cmd + "\")");
            return this.exec(cmd);
        };

        runtime.exec.overload("[Ljava.lang.String;").implementation = function(cmdArray) {
            var parts = [];
            for (var c = 0; c < cmdArray.length; c++) parts.push(cmdArray[c]);
            console.log("[EXEC] Runtime.exec([" + parts.join(", ") + "])");
            return this.exec(cmdArray);
        };

        runtime.exec.overload("java.lang.String", "[Ljava.lang.String;", "java.io.File").implementation = function(cmd, env, dir) {
            console.log("[EXEC] Runtime.exec(\"" + cmd + "\", dir=" + dir + ")");
            return this.exec(cmd, env, dir);
        };

        runtime.exec.overload("[Ljava.lang.String;", "[Ljava.lang.String;", "java.io.File").implementation = function(cmdArray, env, dir) {
            var parts = [];
            for (var c = 0; c < cmdArray.length; c++) parts.push(cmdArray[c]);
            console.log("[EXEC] Runtime.exec([" + parts.join(", ") + "], dir=" + dir + ")");
            return this.exec(cmdArray, env, dir);
        };
    } catch(e) {}

    try {
        var processBuilder = Java.use("java.lang.ProcessBuilder");
        processBuilder.start.implementation = function() {
            var cmdList = this.command();
            var parts = [];
            for (var c = 0; c < cmdList.size(); c++) parts.push(cmdList.get(c));
            console.log("[PROCESS] ProcessBuilder.start([" + parts.join(", ") + "])");
            return this.start();
        };
    } catch(e) {}

    // ==================== FILE.EXISTS (ROOT / FRAMEWORK DETECTION) ====================

    try {
        var javaFile = Java.use("java.io.File");
        javaFile.exists.implementation = function() {
            var path = this.getAbsolutePath();
            var result = this.exists();
            var lowerPath = path.toLowerCase();
            var markers = [
                "supersu", "magisk", "busybox", "xposed", "frida",
                "substrate", "riru", "lsposed", "edxposed", "zygisk",
                "daemonsu", "com.topjohnwu", "noshufou", "chainfire",
                "rootcloak", "rootbeer", "hidesu", "shamiko"
            ];
            var matched = false;
            for (var m = 0; m < markers.length; m++) {
                if (lowerPath.indexOf(markers[m]) !== -1) {
                    matched = true;
                    break;
                }
            }
            if (!matched && (
                lowerPath.endsWith("/su") ||
                lowerPath.indexOf("/sbin/su") !== -1 ||
                lowerPath.indexOf("/system/bin/su") !== -1 ||
                lowerPath.indexOf("/system/xbin/su") !== -1 ||
                lowerPath.indexOf("/system/app/superuser") !== -1 ||
                lowerPath.indexOf("/data/local/su") !== -1 ||
                lowerPath.indexOf("/data/local/bin/su") !== -1 ||
                lowerPath.indexOf("/data/local/xbin/su") !== -1)) {
                matched = true;
            }
            if (matched) {
                console.log("[ROOT_DETECT] File.exists(" + path + ") => " + result);
            }
            return result;
        };
    } catch(e) {}

    // ==================== DEBUG / ANTI-TAMPER DETECTION ====================

    try {
        var debug = Java.use("android.os.Debug");
        debug.isDebuggerConnected.implementation = function() {
            var result = this.isDebuggerConnected();
            console.log("[DEBUG_DETECT] Debug.isDebuggerConnected() => " + result);
            return result;
        };
    } catch(e) {}

    try {
        var debug2 = Java.use("android.os.Debug");
        debug2.waitingForDebugger.implementation = function() {
            var result = this.waitingForDebugger();
            console.log("[DEBUG_DETECT] Debug.waitingForDebugger() => " + result);
            return result;
        };
    } catch(e) {}

    console.log("\n=== Все хуки установлены, ждём вызовов... ===\n");
});
