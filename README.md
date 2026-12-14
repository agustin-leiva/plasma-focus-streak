<p align="center">
  <img src="assets/logo.png" width="128" alt="Focus Timer & Streaks Logo" />
</p>

<h1 align="center">Focus Timer & Streaks</h1>

<p align="center">
  <strong>Native KDE Plasma 6 panel &amp; floating widget combining Countdown Timer, Pomodoro, Open-Ended Stopwatch, per-mode daily streaks, regression forecasts, session history, and selective JSON backup.</strong>
</p>

<p align="center">
  <em>Requires KDE Plasma 6.0+ (Wayland &amp; X11) · Pure QML/JS · Zero external dependencies · Built-in English &amp; Español</em>
</p>

---

## Screenshots

![Panel, Minimal & Hub Interface](assets/screenshots/01_interface_collage.png)
![Floating & Standalone Window Modes](assets/screenshots/02_floating_window_collage.png)
![Per-Mode Streaks, Regression Forecast & Session History](assets/screenshots/03_streaks_and_history_collage.png)
![Deep Customization, Hub Visibility & Selective Backup](assets/screenshots/04_settings_collage.png)
![Quick Panel Popup & Dual Right-Click Context Menus](assets/screenshots/05_panel_and_menus_collage.png)

---

## Features (English)

- **Three Focus Modes in One Applet:**
  - **Countdown Timer:** Quick-start presets + scroll-wheel duration adjustment.
  - **Pomodoro (`Focus | Break`):** Configurable `25:00 | 05:00`, `30:00 | 05:00`, `50:00 | 10:00`, `90:00 | 20:00` or custom presets with cycle counter & long breaks.
  - **Open-Ended Stopwatch (Deep Focus):** Measure uninterrupted focus stretches with optional pause lock, progress bar tracking your **All-Time Record** (or a **Custom Goal**), and visual highlight when breaking your record.
- **Smart Break Calculation:** Proportional breaks (Flowmodoro `1:N`, e.g. `1:5`), fixed breaks, or off — with a dismissible break banner, desktop notifications, and an indented `Break: --:--` action right under Stopwatch in the context menu.
- **Panel & Floating Window Ergonomics:**
  - Interactive panel clock icon (Start/Pause/Finish), tabular time digits, and bottom progress bar — with optional auto-hide of panel digits/bar while the window is pinned open.
  - **Independent sizes** remembered for **Minimal** vs **Hub** views.
  - **Double-click** anywhere on the window to Pin/Unpin with momentary visual feedback.
  - **Configurable shrink auto-hide & custom bar dimensions:** Shrink Minimal down to time-only, time + thick bar, or progress-bar-only, with adjustable bar length (`%`), thickness (`px`), outer window margins, and time-to-bar spacing.
  - **Dual right-click menus:** Quick preset launcher on the panel bar, and a scrollable independent Wayland popup menu inside the window with all view/session controls.
  - **Optional Application Menu launcher:** One-click checkbox in Settings to register/remove a standalone `plasmawindowed` launcher in `~/.local/share/applications/`.
- **Streaks, Regression Forecast & History:**
  - Independent daily streak rules per focus mode + native QML `Canvas` scatter chart with best-fit **Linear / Smooth Curve** regression projected `+5` to `+14` days ahead.
  - Full **History** tab: filter by mode, sort by date or duration, and manually add, edit, or delete sessions with automatic record/streak recalculation.
  - Configurable visibility for every Hub tab and Streaks/History sub-filter, remembering the last opened tab.
- **Selective JSON Backup:** Export and import Settings, Presets, and/or Progress independently with automatic file detection and duplicate-free history merging.

---

## Instalación / Installation

### From KDE Store (Recommended)
Right-click your Plasma Panel → **Add or Manage Widgets** → **Get New Widgets** → search **Focus Timer & Streaks**.

### From GitHub Releases (`.plasmoid`)
Download `focus-timer-streaks-1.0.0.plasmoid` from the [Releases](https://github.com/agustin-leiva/plasma-focus-streak/releases) page and install with:

```bash
kpackagetool6 -t Plasma/Applet -i focus-timer-streaks-1.0.0.plasmoid
```

Upgrade an existing installation:
```bash
kpackagetool6 -t Plasma/Applet -u focus-timer-streaks-1.0.0.plasmoid
```

Test standalone as a floating window:
```bash
plasmawindowed io.github.agustin-arg.focustimerstreaks
```

---

## Resumen en Español

**Focus Timer & Streaks** es un widget nativo de **KDE Plasma 6** en QML/JS puro (sin dependencias externas) diseñado para estudio y enfoque profundo:

- Combina **Temporizador**, **Pomodoro (`Focus | Break`)** y **Cronómetro libre** con cálculo de descanso proporcional (**Flowmodoro `1:N`**), fijo o desactivado.
- **Barra superior limpia** con icono interactivo, dígitos tabulares, barra de progreso y opción para ocultar tiempo/barra en el panel mientras la ventana está fijada.
- **Vistas Minimalista y Hub** con tamaños persistentes independientes, doble clic para fijar/desfijar, barra de progreso y márgenes personalizables, y menú contextual scrolleable dentro de la ventana.
- **Rachas por modo con gráfico de regresión/proyección futura**, pestaña **Historial** editable (alta manual, edición, borrado y ordenamiento por fecha o duración) y **Backup selectivo en JSON** con autodetección al importar.

---

## License

GPL-3.0-or-later — see [LICENSE](LICENSE).
