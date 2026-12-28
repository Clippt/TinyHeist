# Tiny Heist

A co-op party game for 2 to 4 players on one screen, with a controller each. Tiny thieves steal loot from a sleeping giant's house and slip out through a mouse hole.

Made with [Godot 4.8](https://godotengine.org/download) in GDScript.

## What works now

- The home screen: Play, Settings and Quit. The giant breathes and sometimes stirs, and the thieves freeze when it does.
- Settings: volume and full screen, remembered between games.
- Play shows a short note for now. The join screen comes next.

## Open it

1. Install Godot 4.8 (the standard version).
2. In Godot, choose **Import** and pick `project.godot` in this folder.
3. Press **F5** to play.

## Controls

| | Controller | Keyboard | Mouse |
|---|---|---|---|
| Move | D-pad or left stick | Arrow keys | Point |
| Select | A | Space or Enter | Click |
| Back | B | Esc | Click Back |
| Full screen | | F11 | |

Any connected controller can use the menus.

## Folders

- `scenes/home/`: the home screen and its scripts
- `scripts/ui/`: buttons and rows shared by every menu
- `scripts/autoload/`: settings and the "what did players use last" helper
- `assets/`: pictures, sounds, the font and the menu theme
- `tests/`: automatic checks

## Run the checks

```
godot --headless --path . --import
godot --headless --path . -s tests/test_home.gd
```

## Make a Windows version

Install the export templates (**Editor > Manage Export Templates**), then:

```
mkdir -p build/windows
godot --headless --path . --export-release Windows build/windows/TinyHeist.exe
```

## Font

Fredoka, under the SIL Open Font License. See `assets/fonts/OFL.txt`.
