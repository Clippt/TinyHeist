# Tiny Heist

A co-op party game for 1 to 4 players on one screen, with a controller each. Tiny thieves steal loot from a sleeping giant's house and slip out through a mouse hole.

Made with [Godot 4.8](https://godotengine.org/download) in GDScript.

**Play it in the browser: https://clippt.github.io/TinyHeist/**

## What works now

- The home screen: Play, Settings and Quit. The giant breathes and sometimes stirs, and the thieves freeze when it does.
- Settings: volume and full screen, remembered between games, and a controller guide that lights up the buttons you press.
- The lobby: Play opens it. One to four players join, choose a thief, get ready and start together. After the countdown the heist starts.
- The first heist, in the living room. Sneak in, grab coins, watches and the phone, and bring them to the mouse hole within three minutes. Climb the ropes to the table top for the ring. Noise wakes the giant, who gets up, searches the room and hunts whoever it sees. Playing alone works too.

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

In the browser, a controller only shows up after you click the page and press a button on it. The start page says if it is found.

PlayStation controllers work the same way: Cross is A, Circle is B and Options is Menu. The menus show the symbols of the controller you use. **Settings > Controller guide** has a picture of both kinds and how to connect them by Bluetooth.

There are seven thieves: Pip, Bolt, Mochi, Tad, Monty, Juno and Dot. Two players can pick the same one. The clothes take the player's colour: red, blue, yellow or green.

## The heist

| | Controller | Space player | Enter player |
|---|---|---|---|
| Run | Push the left stick fully | W, A, S and D | Arrow keys |
| Sneak, without noise | Push it a little | Left Shift as well | Right Shift as well |
| Grab and carry, free a friend, leave through the hole | Hold A | Hold Space | Hold Enter |
| Climb a rope | A beside it, then up or down on the stick | Space, then W or S | Enter, then Up or Down |
| Pause | Menu | Esc | Esc |

- A coin needs one thief, a watch two and the phone four. With fewer players the whole team is enough, but slower.
- Running, bumping into furniture, loose boards, rushing with big loot and dropping it all make noise. The vase nearly fills the bar.
- Two ropes lead to the table top, where a ring and two coins lie. Walk over the edge at a rope to climb down with your loot. Anywhere else, pushing over the edge jumps off, which is quick but loud. Nothing hides you up there.
- Awake, the giant looks around from its chair, then gets up and searches. It goes to the noise first and then to other places. The ball, the blocks and the books only hide you from one side, so keep moving. Sometimes it bends down and looks under the table. The mouse hole is always safe.
- It hunts for up to 20 seconds. A hand shadow shows where it will grab. A friend who runs close by draws it away.
- Caught thieves sit under a glass until a friend holds the button beside it. Alone, shake the stick left and right.
- When everyone is in the mouse hole, hold the button there to leave early.

Every number is in `scripts/heist/heist_rules.gd`.

The room is a finished picture on simple 3D furniture, and the thieves, the giant and the loot are 3D models in front of it. `tools/build_heist_models.gd` makes the files in `assets/heist/models/` from the drawing scripts, which are not in this repository.

## Folders

- `scenes/home/`: the home screen and its scripts
- `scenes/lobby/`: the lobby and its player cards
- `scenes/heist/`: the heist, what is drawn over it, the pause menu and the result
- `scripts/heist/`: the rules, the room, the thieves, the loot and the giant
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
godot --headless --path . -s tests/test_heist.gd
```

## Make a Windows version

Install the export templates (**Editor > Manage Export Templates**), then:

```
mkdir -p build/windows
godot --headless --path . --export-release Windows build/windows/TinyHeist.exe
```

## Make a browser version

With the web export template installed, run `web/build.sh`. It writes a page to `build/web/`, which has to be opened from a web server, not straight from the folder. `web/index.html` is the start page around the game. `web/publish.sh` then puts it on the website. Quit is hidden in the browser.

## Font

Fredoka, under the SIL Open Font License. See `assets/fonts/OFL.txt`.
