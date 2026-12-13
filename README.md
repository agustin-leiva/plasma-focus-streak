# Focus Timer & Streaks

Native **KDE Plasma 6** panel & desktop widget combining a **Countdown Timer**, **Pomodoro (`Focus | Break`)**, and an **Open-Ended Stopwatch** with **per-mode streak tracking** and **regression/curve study forecasts**.

## Features
- **Panel representation (`org.kde.plasma.timer` style):** Interactive clock/state icon (click to Start/Pause or Finish in continuous Stopwatch) + tabular digits + sleek bottom progress bar (tracks countdown or distance to beating your Stopwatch record / goal).
- **Quick right-click presets:** Launch any configured Timer preset, Pomodoro preset (`30:00 | 05:00 (Focus | Break)`), or Open-Ended Stopwatch directly from the panel context menu.
- **Minimal & Hub popup views:** Big responsive digits with optional animated clock ring (Fokus-inspired, toggleable), Pin button, size presets + drag-resize grip, and a corner Home button opening the full 4-tab Hub (**Timer**, **Pomodoro**, **Stopwatch**, **Streaks**).
- **Smart Break Calculation:** Proportional breaks (Flowmodoro `1:N`, e.g. `1:5`), fixed breaks, or no breaks, with dismissible prompt and desktop notifications + lazy-loaded audio.
- **Per-Mode Streaks & Forecast Chart:** Distinct daily streak rules per focus mode and a native QML `Canvas` scatter chart with best-fit linear/smooth-curve regression projected onto upcoming days.
- **Bilingual out of the box:** English & Español (`Auto / EN / ES`).

## Build & Install

Package into a KDE Store-ready `.plasmoid` archive (`metadata.json` and `contents/` at zip root):

```bash
python3 -c '
import os, zipfile
os.makedirs("dist", exist_ok=True)
with zipfile.ZipFile("dist/focus-timer-streaks-1.0.0.plasmoid", "w", zipfile.ZIP_DEFLATED) as zf:
    zf.write("metadata.json", "metadata.json")
    zf.write("LICENSE", "LICENSE")
    zf.write("README.md", "README.md")
    for root, _, files in os.walk("contents"):
        for f in sorted(files):
            p = os.path.join(root, f)
            zf.write(p, p)
'
kpackagetool6 -t Plasma/Applet -i dist/focus-timer-streaks-1.0.0.plasmoid
```

Upgrade after edits:
```bash
kpackagetool6 -t Plasma/Applet -u .
```

Test standalone:
```bash
plasmawindowed io.github.agustin-arg.focustimerstreaks
```

## License
GPL-3.0-or-later
