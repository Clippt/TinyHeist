# Tiny Heist

A co-op party game for 1 to 4 players on one screen, with a controller each. Tiny thieves steal loot from a sleeping giant's house and slip out through a mouse hole.

Made with [Godot 4.8](https://godotengine.org/download) in GDScript.

## What works now

- The home screen: Play, Settings and Quit. The giant breathes and sometimes stirs, and the thieves freeze when it does.
- Settings: volume and full screen, remembered between games, and a controller guide that lights up the buttons you press.
- The lobby: Play opens it. One to four players join, choose a thief, get ready and start together. After the countdown it shows a short note, because the first heist isn't built yet.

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

In the lobby, press A to join, left or right to change your thief, and A again when you're ready, and Menu to start once everyone is ready. B undoes the last step. Without controllers, two people can share the keyboard: one uses Space with A and D, the other Enter with the arrow keys.

PlayStation controllers work the same way: Cross is A, Circle is B and Options is Menu. The menus show the symbols of the controller you use. **Settings > Controller guide** has a picture of both kinds and how to connect them by Bluetooth.

Two players can pick the same thief. The clothes take the player's colour: red, blue, yellow or green.

## Folders

- `scenes/home/`: the home screen and its scripts
- `scenes/lobby/`: the lobby and its player cards
- `scenes/ui/`: the message that pops up at the top
- `scripts/ui/`: buttons and rows shared by every menu
- `scripts/autoload/`: settings, who is playing, screen changes and the "what did players use last" helper
- `assets/`: pictures, sounds, the font and the menu theme
- `web/`: the browser version's page and build script
- `tests/`: automatic checks

## Run the checks

```
godot --headless --path . --import
godot --headless --path . -s tests/test_home.gd
godot --headless --path . -s tests/test_lobby.gd
```

## Make a Windows version

Install the export templates (**Editor > Manage Export Templates**), then:

```
mkdir -p build/windows
godot --headless --path . --export-release Windows build/windows/TinyHeist.exe
```

## Make a browser version

With the web export template installed, run `web/build.sh`. It writes a page to `build/web/`, which has to be opened from a web server, not straight from the folder. `web/index.html` is the start page around the game. Quit is hidden in the browser.

## Font

Fredoka, under the SIL Open Font License. See `assets/fonts/OFL.txt`.
