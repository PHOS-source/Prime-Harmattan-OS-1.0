import QtQuick

// Real QML APK Host for Subway Surfers City (SYBO Games)
ApkRunner {
    appName: "Subway Surfers City"
    packageName: "com.sybogames.subway.surfers.game"
    apkPath: "APKs/Subway_Surfers_City_2.8.1.xapk"
    abiInfo: "arm64-v8a + split config"
    minApi: "API 29 (Android 10)"
    targetApi: "API 36 (Android 16)"
    dexCount: "multiple"
    sizeLabel: "251.6 MB"
    accentHex: "#ff8a00"
    compatibilityNote: "Real XAPK package: base APK plus config.arm64_v8a split. prime-pkg-installer installs it with Waydroid/ART. On Windows there is no Waydroid kernel; use a Linux/Android device to run it."
}
