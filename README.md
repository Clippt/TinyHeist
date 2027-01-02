# Tiny Heist

A co-op party game for 1 to 4 players, on one screen with a controller each or online from different homes. Tiny thieves steal loot from a sleeping giant's house and slip out through a mouse hole.

Made with [Godot 4.8](https://godotengine.org/download) in GDScript.

**Play it in the browser: https://clippt.github.io/TinyHeist/**

## What works now

- The home screen: Play, Play online, Settings and Quit. The giant breathes and sometimes stirs, and the thieves freeze when it does.
- Settings: volume and full screen, remembered between games, and a controller guide that lights up the buttons you press.
- The lobby: Play opens it. One to four players join, choose a thief, and get ready. Then they choose a map.
- The map screen: five maps, from Easy to Expert, each with three goals. Every goal is worth a star, and the stars and the best score are remembered.
- Online play: make a room, and friends join it with a five-letter code or a link.
- Five rooms: the garden, the living room, the bedroom, the bathroom and the kitchen. The giant dresses for each room, and each room has its own loot. Sneak in, grab small and big loot, and bring them to the mouse hole in time. Climb the ropes to the table top for the treasure. Noise wakes the giant, who gets up, searches the room and hunts whoever it sees. Playing alone works too.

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

In the lobby, press A to join, left or right to change your thief, and A again when you're ready. Once everyone is ready, A or Menu opens the map screen. There, left and right choose a map, A starts the heist and B goes back. In the lobby, B undoes the last step. Without controllers, two people can share the keyboard: one uses Space with A and D, the other Enter with the arrow keys.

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
- Running, bumping into furniture, loose boards, puddles, dry twigs, rushing with big loot and dropping it all make noise. Each room has one thing that breaks, such as the vase or the piggy bank, and that nearly fills the bar. How much a noise counts depends on the map.
- Two ropes lead to the table top, where a treasure (trophy, cupcake, perfume, ring or golden apple) and two small things lie. Walk over the edge at a rope to climb down with your loot. Anywhere else, pushing over the edge jumps off, which is quick but loud. Nothing hides you up there.
- While the giant opens its eyes, the yellow light shows what is in front of it. It chases whoever still stands there at once. Awake, it also notices everyone close by, in front of it and beside it, also on the way back to its chair.
- Otherwise the giant looks around from its chair, then gets up and searches. It goes to the noise first and then to other places. Furniture only hides you from one side, so keep moving. Sometimes it bends down and looks under the table. The mouse hole is always safe.
- It hunts for about 20 seconds, longer on harder maps. A hand shadow shows where it will grab. A friend who runs close by draws it away.
- The giant carries whoever it catches to its birdcage and drops them in. Friends then have 30 to 50 seconds, depending on the map, to hold the button beside the cage, which opens it for everyone inside. The time stops while someone works on the lock, and two are twice as fast. Too late, and that thief is locked up until the end of the round. Alone, shake the stick left and right to break out.
- Pushing moves a friend a few steps, out of the giant's reach or into it. Someone who is held can shake the stick to break away.
- When everyone is in the mouse hole, hold the button there to leave early.

## Play online

1. On the website, one player chooses **Play online > Make a room**. The lobby then shows a code of five letters. Click it, or press C, to copy a link.
2. Friends open the link, or choose **Play online > Join a room** and type the code.
3. Everyone joins with their own controller or keyboard, as always. Several people can also play on one computer, with four players in total.

The computer with the room runs the game, so it has to stay on and connected. Any player can change the map, pause and go on. When someone leaves during a heist, their thief drops everything and disappears. Who comes in during a heist watches it until the next one.

Online play needs the website. In the Windows version, **Play online** opens it. The computers talk directly to each other (WebRTC). To find each other they first post short messages, locked with the code, on two free public servers (`broker.emqx.io` and `broker.hivemq.com`), and ask a Google or Cloudflare server how they can be reached. Some company, school and mobile networks don't allow such direct connections, and there is no server of our own to go around that.

How it works: `scripts/autoload/online.gd` has the room and what guests may ask the host, `scripts/online/room_code.gd` and `room_post.gd` find each other, `online_link.gd` is the connection, and `heist_share.gd` and `heist_follower.gd` show the host's heist to guests. To try it on one computer, run an MQTT server with WebSockets and set `window.meetingServer` to its address before the game starts.

## Maps, difficulty and goals

| Map | Difficulty | Time | Noise | Giant speed | Cage | Goals |
|---|---|---|---|---|---|---|
| Garden | Easy | 3:20 | -20% | -15% | 50 s | Loot worth 600, 6 strawberries, the golden apple |
| Living room | Normal | 3:00 | | | 40 s | Loot worth 750, the phone, don't break the vase |
| Bedroom | Tricky | 3:00 | +10% | +6% | 38 s | Loot worth 850, the ring, never wake the giant |
| Bathroom | Hard | 2:50 | +20% | +12% | 34 s | Loot worth 950, the rubber duck, nobody gets caught |
| Kitchen | Expert | 2:40 | +30% | +19% | 30 s | Loot worth 1000, 2 spoons, finish with 0:20 left |

On harder maps the giant also notices you sooner, and searches and hunts for longer. The first goal is always the loot. Goals about being careful or quick only count when that one is reached too. Stars from different heists add up, and every map is open from the start.

Every number is in `scripts/heist/heist_rules.gd`, and what each difficulty changes is in `scripts/heist/heist_difficulty.gd`. Each room is in `scripts/heist/heist_map.gd`: its difficulty and goals, and where the furniture, the loot, the cage and the giant are.

The room is a finished picture on simple 3D furniture, and the thieves, the giant and the loot are 3D models in front of it. `tools/build_heist_models.gd` makes the files in `assets/heist/models/` from the drawing scripts, which are not in this repository.

## Folders

- `scenes/home/`: the home screen and its scripts
- `scenes/lobby/`: the lobby and its player cards
- `scenes/maps/`: the map screen
- `scenes/heist/`: the heist, what is drawn over it, the pause menu and the result
- `scripts/heist/`: the rules, the room, the thieves, the loot and the giant
- `scenes/ui/`: the message that pops up at the top
- `scripts/online/`: rooms, codes and sharing the heist with friends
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
godot --headless --path . -s tests/test_maps.gd
godot --headless --path . -s tests/test_heist.gd
godot --headless --path . -s tests/test_online.gd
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
