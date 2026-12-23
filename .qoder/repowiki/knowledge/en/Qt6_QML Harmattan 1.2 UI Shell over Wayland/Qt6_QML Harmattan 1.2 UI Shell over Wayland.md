---
kind: external_dependency
name: Qt6/QML Harmattan 1.2 UI Shell over Wayland
slug: qt6-qml-wayland
category: external_dependency
category_hints:
    - framework_behavior
scope:
    - '**'
---

The entire MeeGo Harmattan 1.2 user experience (`ui/qml/main.qml`, `ui/qml/components/`, `ui/qml/apps/`) is written in QML on top of Qt6 and runs as a Wayland compositor/shell. It imports `QtQuick`, `QtMultimedia`, and `QtGraphicalEffects`; the Prime Assistant popup (`ui/qml/components/PrimeAssistantPopup.qml`) additionally uses `Video`/`AnimatedImage`/`MediaPlayer` from `QtMultimedia` for cyberface animation. The preview site (`preview/index.html`) is a separate HTML5 simulator, not the real shell.