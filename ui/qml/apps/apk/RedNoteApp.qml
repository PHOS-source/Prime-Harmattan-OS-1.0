import QtQuick

// Real QML APK Host for RedNote (Xiaohongshu)
ApkRunner {
    appName: "RedNote"
    packageName: "com.xingin.xhs"
    apkPath: "APKs/Rednote/base.apk"
    abiInfo: "split-apk (native libs in split_config)"
    minApi: "API 23 (Android 6.0)"
    targetApi: "API 35 (Android 15)"
    dexCount: "22"
    sizeLabel: "145.2 MB"
    accentHex: "#ff2442"
    compatibilityNote: "Split APK notice: APKs/Rednote/base.apk has 22 DEX files and no embedded lib/<abi>/ folder. Supply matching ABI split APKs with adb install-multiple or prime-pkg-installer for full native playback."
}
