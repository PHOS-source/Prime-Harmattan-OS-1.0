#!/usr/bin/env python3
"""Render the Prime Harmattan OS QML shell offscreen and save a PNG preview.

Usage: python scripts/grab-qml-preview.py <out.png> [--drawer]
"""
import os
import sys
from pathlib import Path

# On Windows the offscreen platform has no system fonts (text shows as boxes),
# so use the normal Windows platform there. Elsewhere use offscreen.
if sys.platform.startswith("win"):
    os.environ.setdefault("QT_QPA_PLATFORM", "windows")
else:
    os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QTimer, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow

# Importing the Python module registers the QtMultimedia QML types
# (MediaPlayer, AudioOutput, Camera, Video) for the QML engine.
try:
    import PySide6.QtMultimedia  # noqa: F401
except Exception as exc:
    print("grab-qml-preview: QtMultimedia not available:", exc, file=sys.stderr)


def main():
    if len(sys.argv) < 2:
        print("Usage: grab-qml-preview.py <out.png> [--drawer]")
        return 2
    out = Path(sys.argv[1]).resolve()
    want_drawer = "--drawer" in sys.argv[2:]
    root_dir = Path(__file__).resolve().parent.parent
    qml_file = root_dir / "ui" / "qml" / "main.qml"

    app = QGuiApplication(sys.argv)
    engine = QQmlApplicationEngine()
    engine.warnings.connect(lambda ws: [print("QML warning:", w.toString(), file=sys.stderr) for w in ws])
    engine.load(QUrl.fromLocalFile(str(qml_file)))
    if not engine.rootObjects():
        print("grab-qml-preview: QML failed to load", file=sys.stderr)
        return 1
    root = engine.rootObjects()[0]

    def after_boot():
        root.setProperty("locked", False)
        if want_drawer:
            root.setProperty("drawerOpen", True)
        QTimer.singleShot(700, grab)

    def grab():
        win = root if isinstance(root, QQuickWindow) else None
        if win is None:
            for obj in app.topLevelWindows():
                if isinstance(obj, QQuickWindow):
                    win = obj
                    break
        if win is None:
            print("grab-qml-preview: no window", file=sys.stderr)
            app.exit(1)
            return
        img = win.grabWindow()
        ok = img.save(str(out), "PNG")
        print(("saved " + str(out)) if ok else "grab-qml-preview: save failed")
        app.exit(0 if ok else 1)

    # Boot animation takes about 3.2 s. Wait, then unlock and grab.
    QTimer.singleShot(4200, after_boot)
    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())
