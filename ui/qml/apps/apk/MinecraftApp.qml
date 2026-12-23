import QtQuick

// Real QML APK Host for Minecraft - Pocket Edition 1.1.5.0
ApkRunner {
    appName: "Minecraft"
    packageName: "com.mojang.minecraftpe"
    apkPath: "APKs/Minecraft - Pocket Edition 1.1.5.0 (872010500) aka_ 1.1.5 (x86-jb).apk"
    abiInfo: "x86 (32-bit)"
    minApi: "API 14 (Android 4.0)"
    targetApi: "API 25 (Android 7.1)"
    dexCount: "1"
    sizeLabel: "56.7 MB"
    accentHex: "#3d7a33"
    compatibilityNote: "ABI notice: this bundled APK contains 32-bit x86 native libs only. It runs directly on x86_64 Waydroid/QEMU; ARM64 phones (Pixel / Motorola Signature 27) need an arm64-v8a/armeabi-v7a build or x86 translation."
}
