# Agent Instructions

## Stack
- KDE Plasma 6 Applet (`KPackageStructure: Plasma/Applet`, `X-Plasma-API-Minimum-Version: 6.0`).
- Pure QML/JS (`contents/ui/`, `contents/config/`); no Python backend.

## Commands
| Task | Command |
|------|---------|
| Lint QML | `qmllint <file.qml>` |
| Format QML | `qmlformat -i <file.qml>` |
| Install local | `kpackagetool6 -t Plasma/Applet -i .` |
| Upgrade local | `kpackagetool6 -t Plasma/Applet -u .` |
| Run standalone | `plasmawindowed <plugin-id>` |

## Key Conventions
- Root QML item must be `PlasmoidItem`; set `compactRepresentation` and `fullRepresentation` on it, not on `Plasmoid`.
- Use unversioned Plasma 6 QML imports (`org.kde.plasma.plasmoid`, `org.kde.plasma.components`, `org.kde.kirigami`).
- Avoid Plasma 5 APIs (`PlasmaCore.Theme`, `PlasmaCore.Units`, `PlasmaCore.IconItem`, `plasmapkg2`).
- Use `Kirigami.Units` and `Kirigami.Theme` for sizing and colors.
- Never hardcode user paths; use `plasmoid.configuration` or `Qt.labs.platform` / `StandardPaths`.
- Package archives (`*.plasmoid`) must have `metadata.json` and `contents/` at the zip root.
