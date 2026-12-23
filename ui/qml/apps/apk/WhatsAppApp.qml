import QtQuick

// Real QML APK Host for WhatsApp
ApkRunner {
    appName: "WhatsApp"
    packageName: "com.whatsapp"
    apkPath: "APKs/base.apk"
    abiInfo: "split-apk (native libs in split_config)"
    minApi: "API 21 (Android 5.0)"
    targetApi: "API 35 (Android 15)"
    dexCount: "13"
    sizeLabel: "135.1 MB"
    accentHex: "#25d366"
    compatibilityNote: "Split APK notice: APKs/base.apk has 13 DEX files and no embedded lib/<abi>/ folder. Install alongside its matching split_config.arm64_v8a.apk / split_config.en.apk via adb install-multiple or prime-pkg-installer."
}
