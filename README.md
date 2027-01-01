# Tiny Heist

A co-op party game for 1 to 4 players on one screen, with a controller each. Tiny thieves steal loot from a sleeping giant's house and slip out through a mouse hole.

Made with [Godot 4.8](https://godotengine.org/download) in GDScript.

**Play it in the browser: https://clippt.github.io/TinyHeist/**

## What works now

- The home screen: Play, Settings and Quit. The giant breathes and sometimes stirs, and the thieves freeze when it does.
- Settings: volume and full screen, remembered between games, and a controller guide that lights up the buttons you press.
- The lobby: Play opens it. One to four players join, choose a thief, get ready and start together. After the countdown the heist starts.
- Five rooms: the living room, the kitchen, the bathroom, the bedroom and the garden. The giant dresses for each room, and each room has its own loot. Sneak in, grab small and big loot, and bring them to the mouse hole within three minutes. Climb the ropes to the table top for the treasure. Noise wakes the giant, who gets up, searches the room and hunts whoever it sees. Playing alone works too.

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

In the lobby, press A to join, left or right to change your thief, Y (or Tab) to change the room, and A again when you're ready, and Menu to start once everyone is ready. B undoes the last step. Without controllers, two people can share the keyboard: one uses Space with A and D, the other Enter with the arrow keys.

In the browser, a controller only shows up after you click the page and press a button on it. The start page says if it is found.

PlayStation controllers work the same way: Cross is A, Circle is B, Triangle is Y and Options is Menu. The menus show the symbols of the controller you use. **Settings > Controller guide** has a picture of both kinds and how to connect them by Bluetooth.

There are seven thieves: Pip, Bolt, Mochi, Tad, Monty, Juno and Dot. Two players can pick the same one. The clothes take the player's colour: red, blue, yellow or green.

## The heist

| | Controller | Space player | Enter player |
|---|---|---|---|
| Run | Push the left stick fully | W, A, S and D | Arrow keys |
| Sneak, without noise | Push it a little | Left Shift as well | Right Shift as well |
| Grab and carry, open the cage, leave through the hole | Hold A | Hold Space | Hold Enter |
| Push a friend | Tap A beside them | Tap Space | Tap Enter |
| Hold a friend and drag them | Hold A beside them | Hold Space | Hold Enter |
| Climb a rope | A beside it, then up or down on the stick | Space, then W or S | Enter, then Up or Down |
| Pause | Menu | Esc | Esc |

- Small loot (coins, cookies, soap, socks, strawberries) needs one thief, middle-sized loot two (watch, spoon, toothbrush, key, carrot), and the biggest loot four (phone, cheese, rubber duck, jewellery box, watering can). With fewer players the whole team is enough, but slower.
- Running, bumping into furniture, loose boards, puddles, dry twigs, rushing with big loot and dropping it all make noise. Each room has one thing that breaks, such as the vase or the piggy bank, and that nearly fills the bar. The giant sleeps lighter in the kitchen, where every noise counts for a fifth more, and in the bathroom, where it counts for a tenth more. In the garden noise counts for less.
- Two ropes lead to the table top, where a treasure (trophy, cupcake, perfume, ring or golden apple) and two small things lie. Walk over the edge at a rope to climb down with your loot. Anywhere else, pushing over the edge jumps off, which is quick but loud. Nothing hides you up there.
- While the giant opens its eyes, the yellow light shows what is in front of it. It chases whoever still stands there at once. Awake, it also notices everyone close by, in front of it and beside it, also on the way back to its chair.
- Otherwise the giant looks around from its chair, then gets up and searches. It goes to the noise first and then to other places. Furniture only hides you from one side, so keep moving. Sometimes it bends down and looks under the table. The mouse hole is always safe.
- It hunts for up to 20 seconds. A hand shadow shows where it will grab. A friend who runs close by draws it away.
- The giant carries whoever it catches to its birdcage and drops them in. Friends then have 40 seconds to hold the button beside the cage, which opens it for everyone inside. The time stops while someone works on the lock, and two are twice as fast. Too late, and that thief is locked up until the end of the round. Alone, shake the stick left and right to break out.
- Pushing moves a friend a few steps, out of the giant's reach or into it. Someone who is held can shake the stick to break away.
- When everyone is in the mouse hole, hold the button there to leave early.

Every number is in `scripts/heist/heist_rules.gd`. Each room is in `scripts/heist/heist_map.gd`: where the furniture, the loot, the cage and the giant are.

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

With the web export template installed, run `web/build.sh`. It writes a page to `build/web/`, which has to be opened from a web server, not straight from the folder. `web/index.html` is the start page around the game. `web/publish.sh` then puts it on the website. The game comes in two files: `game.pck` opens the home screen, and `extra.pck`, with what the `exclude_filter` of the Web preset leaves out, loads behind it. A new picture or model for the heist belongs in that list. Quit is hidden in the browser.

## Font

Fredoka, under the SIL Open Font License. See `assets/fonts/OFL.txt`.
