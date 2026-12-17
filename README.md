# matey

A pirate ship battle made in Godot 4.8: one player against the computer, or
two players on one keyboard. Fire broadsides and be the last ship afloat.

## Running it

- **Godot:** open this folder in Godot 4.8 and press Play (**Cmd+B** on a
  Mac, **F5** on Windows).
- **Browser:** serve the `web/` folder from a web server and open
  `index.html` (opening the file directly won't work).

## Starting a game

| Key | Mode |
|---|---|
| **1** | Single player: you against a ship the computer sails. The camera follows your ship. |
| **2** | Two players, split screen. Starts by itself after **5 seconds**. |

You can also choose with the arrow keys and Enter, Space or A.

## Controls

| | Player 1 | Player 2 | Controller |
|---|---|---|---|
| Sail forward | W | Up | Left stick / D-pad up, right trigger |
| Slow reverse | S | Down | Left stick / D-pad down, left trigger |
| Turn | A / D | Left / Right | Left stick / D-pad |
| Fire left / right | F / G | K / L | LB / RB |

Player 1 has white sails and starts on the left; Player 2 has blue sails and
starts on the right. Cannons fire out of the **sides**, so turn side-on to aim.

| Other keys | |
|---|---|
| **F11** or the top-right button | Full screen (use the button on most Macs) |
| **3** | Debug menu |
| **1 + 2** together | Quit, from anywhere |

## Rules

- **6 hits** sink a ship. The rear sail falls at 3 hits and the front sail
  at 5, each making the ship slower.
- **Ramming** another ship's side at speed does 1 hit to that ship.
- **Recoil:** each shot pushes your ship away from the side that fired.
- The sea is ringed by walls, and its islands, rocks and land depend on the
  [seascape](#seascapes) (the first one is 180 × 180, dotted with islands
  and rocks). Ships can't sail through the walls or onto land, and the walls
  stop cannonballs.
- The last player ship afloat wins. **Press player 1 button to continue**
  then appears at the bottom of the screen: you can keep sailing, and the
  player 1 button (**1** on a keyboard) goes back to the start screen.

## Naval ranks

Each player position (player 1 and player 2) climbs 13 naval ranks, from
Landsman to Admiral of the Fleet. The rank shows only as an icon at the top,
beside your wind sock (player 1 left of it, player 2 right), and the icon pops
when you're promoted. Every battle starts both players at Landsman.

- **Points:** hit a ship 1, hit a kraken tentacle 1, pick up a bottle 2,
  sink a ship 10, win a battle 10.
- **Promotion:** each rank needs twice the points of the one before: 10, 20,
  40, 80 ... 20,480 for Admiral of the Fleet.
- **Instant promotion:** beating a kraken tentacle or sinking the French
  ship moves you straight up one rank. Sinking a ship of the Royal fleet
  counts as an ordinary sink, even the one dressed as the French ship.
- The computer's ship never earns a rank, and nobody goes past the top.

| Tier | Icons | Ranks |
|---|---|---|
| Sailors | bronze chevrons | Landsman, Ordinary Seaman, Able Seaman |
| Officers | silver diamonds and bars | Midshipman, Master's Mate, Lieutenant, Commander, Captain |
| Flag officers | gold stars | Commodore, Rear Admiral, Vice Admiral, Admiral, Admiral of the Fleet |

## The computer's ship

In single player the computer sails Player 2's ship by the same rules as
yours. Set it up in **`ships/computer.txt`**:

```
top speed 4            # your ship's top speed is 4
cannon power 1         # hits per cannonball
color #4080ff          # a name (red, gold, dark green...) or a hex code
personality aggressive # aggressive, friendly or explorer
```

- **aggressive:** hunts you and fires broadsides.
- **friendly:** sails beside you and never fires first.
- **explorer:** roams the sea and picks up bottles.

Hit a friendly ship or an explorer and it fights back for 20 seconds. Any
computer ship turns on whatever damaged it last (a ship or the kraken); the
weather doesn't count. The debug menu's **Computer** list can override the
file's personality, and the game remembers that choice; choose **from file**
to undo it.

## Seascapes

A seascape sets the sea's size and what's in it: islands, rocks and land.
Each is a text file in **`seascapes/`**, and there are five:

| Seascape | What it's like |
|---|---|
| **begin** | Islands and rocks scattered across open sea. The first one. |
| **coast** | A solid coastline along the top, with a headland, a sandy bay and a spit, and rocks over the open water below. |
| **islands** | One big island in the top right and fifteen smaller ones, with channels to slip through and corners to hide behind. |
| **river** | A wide river winding up the screen between two banks of land, with small islands and rocks in the stream. |
| **cove** | A round cove ringed by land, with a river leading up into it from the bottom. The ships start in the cove, and the river is the only way in. |

Pick one with **Seascape** in the debug menu: that starts a new battle there,
and the game remembers it. A story can also choose its own (see
[Stories](#stories)).

### Making a seascape

The easiest way is the [Seascape Maker](#seascape-maker). To write one by
hand, copy a file in `seascapes/` and change it. A new file shows up in the debug
menu's list by itself. The size goes first, then one island, rock or land
per line:

```
sea size 180                   # wall to wall, 40 to 400
island    12  -10     0  1     # kind, x, z, turn, size
rock a   -12   -9   -30  1     # rock a, rock b or rock c
```

- **sea size:** how far across the square sea is. The seabed, water and walls
  all follow it. 180 if left out.
- **x, z:** where it goes. Minus x is left and minus z is up the screen. The
  middle is 0, 0, so a sea 180 across runs from -90 to 90, and the ships
  start near the middle: keep it clear.
- **turn:** degrees clockwise seen from above (0 if left out).
- **size:** 1 is normal (1 if left out). An island only grows wider; its hill
  keeps its height.
- **land:** a stretch of land of any shape, with a beach, grass and hills.
  List the points round its shoreline in order, one `x z` per line, then
  `end`; it closes itself. Take points past the walls (beyond -90 or 90) and
  it runs off the edge of the sea like a coast: the wall leaves a gap there.
  Take them far past (hundreds out) and it fades into the haze.

```
land
  -100  -62
   -62  -46
   ...
  -400 -600
end
```

Godot's Output panel names any line it can't read, and any island or rock
placed outside the sea.

### Seascape Maker

The Seascape Maker builds seascapes on a map of the sea seen from above, and
edits the ones there are. There are three ways to open it:

- **From the game:** in the debug menu, press **Open the Seascape Maker**
  under the Seascape list.
- **From Godot:** open `tools/seascape_maker.tscn` and run it with **Run
  Current Scene**. That's **Cmd+R** on a Mac or **F6** on Windows. (The main
  Play button starts the game instead.)
- **From a terminal**, in the `matey` folder:

```
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tools/seascape_maker.tscn
```

The panel on the left:

- **Seascape:** open a seascape or start a new one, then give it a name (the
  file name) and notes, and set the sea size. The walls on the map follow
  the size.
- **Tools:**
  - **Pick:** click an island, rock or land to pick it, and drag to move it.
    **Q** and **E** turn it, **[** and **]** resize it, and **Delete** removes
    it. On picked land, drag its points, double-click its edge to add a
    point, and right-click a point to remove it.
  - **Island** and **Rock A, B, C:** click the map to place one. Right-click
    or **Esc** goes back to Pick.
  - **Land:** click round the shore, either way round. Click the first point
    or press **Enter** to finish. For a coastline, take points out past the
    walls.
- **Picked:** exact x, z, turn and size for the picked piece, or x and z for
  a picked land point, with Copy and Delete.
- **Checks:** warns about land whose shore crosses itself (drawn in red),
  islands or rocks outside the walls, and anything on the ships' start (the
  two circles in the middle).
- **Save** writes the file to `seascapes/`. It asks before replacing a
  different seascape. **Save and play** also starts a battle in it, with
  story mode off until the game restarts. **Back to the game** starts a
  battle without saving, and asks first if there are changes.

Use the mouse wheel to zoom. Drag empty sea, or right-drag, to look around.
Hold **Shift** while placing or dragging for tenths instead of whole units.
**Cmd+Z** (Ctrl+Z on Windows) undoes.

Islands and rocks are drawn with outlines taken from their 3D models, so what
you see is what the ships hit. Opening a hand-written seascape keeps its
notes at the top. Notes in between the pieces are lost when it's saved.

## Hazards and pickups

All of these are off at the start except the wind and the bottles. Switch
them in the debug menu or with a story. Ships that join a battle (the French
ship and the Royal fleet) sail in from the edge of the sea, by the open water
nearest the players.

- **Wind:** half your speed is your own and half comes from the wind. Sailing
  straight into the wind gives about half speed, so zigzag upwind. Your wind
  sock at the top streams the way the wind blows.
- **Bottles:** sail into one to pick it up.
  - **Red** repairs 1 hit.
  - **Blue** makes you **50% faster** for 30 seconds.
  - **Yellow** blocks **all damage** for 30 seconds.

  While a blue or yellow effect lasts, your ship glows that colour.
- **Kraken:** when the green timer runs out, a tentacle rises near the ships.
  - If a ship touches it, it strikes for 1 hit.
  - It has 10 HP: a cannonball does 1 and a ram does 2.
  - Once hit, it chases its attacker and strikes every 2 seconds until it
    sinks a ship or is beaten.
  - The ship that beats it gets red sails.
- **Whirlpool:** drags ships and bottles round and in. Its middle does
  1 hit every 2 seconds; at full sail you can break free.
- **Storm:** it builds a stage every 12 seconds, up to its severity (1–4):
  1. Rain.
  2. Swirling winds.
  3. Lightning: now and then it hits a ship for 1 hit.
  4. Waterspouts: one throws your ship across the sea for 1 hit.
- **French ship:** a computer ship that sails in from the nearest open edge
  and cruises peacefully under French colours. After 30 seconds it **hoists
  the Jolly Roger** and hunts the nearest player. It takes 10 hits to sink and
  doesn't count towards winning.
- **Royal fleet:** the Royal Battle Fleet of King Louis XIV.
  - **A disguise:** first one ship sails in and stops, passing for the French
    ship: her tricolour flags and sails, and announced as "A French ship
    approaches...".
  - **The fleet:** a minute later 4 to 8 more ships follow by the same edge,
    in white flags and royal blue and gold sails. The fleet is announced once
    one of them comes into view. Then the whole fleet, the first ship too,
    cruises about. Through a narrow way in (the cove's river) they come in
    one after another.
  - **Who it fights:** it leaves everyone alone unless attacked, and then
    **the whole fleet** turns on the attacker for 20 seconds. It always
    attacks a kraken tentacle, and attacks the French ship once she hoists
    the Jolly Roger.
  - It takes the French ship's 10 hits to sink a royal ship. The fleet
    doesn't count towards winning, and switches itself off once every ship
    has sunk.

## Stories

A story scripts a battle: what switches on, when, and what messages appear.
Use one to build the battle up slowly, stage an event such as a storm, set up
a boss fight, or write a tutorial. Stories are text files in **`stories/`**:

- **normal:** builds up over about 4 minutes: wind, bottles, kraken, storm,
  then the French ship.
- **storm:** split screen; after a calm minute, a full storm that passes again.
- **kraken_ambush:** kraken, wind and a whirlpool, repeating forever.

To make your own, use the [Story Maker](#story-maker), or add a `.txt` file
to `stories/` with one instruction per line, in plain English:

```
seascape coast             # set it in a seascape (put this at the top)
say Calm seas, captains.   # a message on screen
30                         # wait 30 seconds
kraken on
french fleet on            # the Royal Battle Fleet sails in
wind speed 150             # set an amount
whirlpool on for 30        # on, and off again 30 seconds later
repeat                     # start again from the top
```

- **Switches:** split screen, wind, bottles, bottle beacon, kraken,
  whirlpool, storm, french ship, royal fleet (or `french fleet`).
- **Amounts:** wind speed (%), cannon knockback, bottle time, max bottles,
  storm severity.
- **Turning off:** write `off`, `stop` or similar, e.g. `storm off`.
- **Seascape:** a story set in a seascape always plays there. Switching it on
  starts a new battle in that sea, and the debug menu's Seascape list is
  greyed out while it plays. Without a `seascape` line a story plays in
  whatever sea the battle has.

Capitals don't matter and `#` starts a note. Godot's Output panel names
any line the story doesn't understand.

### Story Maker

The Story Maker writes stories from lists, so you don't need to remember
the words. There are three ways to open it:

- **From the game:** in the debug menu, press **Open the Story Maker** under
  the Story list.
- **From Godot:** open `tools/story_maker.tscn` and run it with **Run Current
  Scene**. That's **Cmd+R** on a Mac or **F6** on Windows.
- **From a terminal**, in the `matey` folder:

```
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tools/story_maker.tscn
```

- **Story:** open a story or start a new one, then give it a name (the file
  name) and notes. You can pick a seascape and choose whether it repeats.
- **Step:** pick a kind of step (wait, message, switch on or off, on or off
  for a while, set a slider, or any other line) and what it changes. Then
  press **Add step**. Pick a step in the list to change it, or use Up, Down,
  Copy and Delete.
- **The file:** shows exactly what will be saved. **Save** writes it to
  `stories/`, and **Save and play** also starts a battle with the story
  playing. **Back to the game** starts a battle without saving, and asks
  first if there are changes.

The lists come from the game itself, so new switches, sliders and seascapes
show up on their own. Opening a hand-written story keeps its steps and its
notes at the top. Notes in between the steps are lost when it's saved.
Both makers only work from the project: the exported games leave them out
(and the debug menu has no maker buttons there). Re-export to add new
stories and seascapes to the exported games.

## Debug menu

Press **3** to open or close it, and use the mouse; the players keep the
keyboard. Settings changed here are saved: they stay for the next battle and
the game starts with them next time. Split screen is the exception (the start
menu sets it), and so are changes a story makes.

**Reset all** (top right) puts the game back to its starting setup: wind
on, every other switch off (story mode and mute too), the sliders at their
defaults (in brackets below) and Computer on **from file**. It leaves split
screen alone. To also undo full screen and the start menu's choices, delete
`settings.cfg` from the game's data folder (on a Mac,
`~/Library/Application Support/Godot/app_userdata/MateyGodot/`).

| Group | Setting | What it does |
|---|---|---|
| Game | **Computer** | The computer ship's personality; greyed out in a 2 player game |
| | **Story mode / Story** | Play the chosen story from the top |
| | **Open the Story Maker** | Leaves the battle for the [Story Maker](#story-maker) |
| Ships | **Cannon knockback** | Recoil per shot (3.5) |
| | **French ship** | The French ship on or off |
| | **Royal fleet** | The Royal Battle Fleet of King Louis XIV on or off |
| Weather | **Wind / Wind speed** | Wind on or off; 0–200% strength (100%) |
| | **Storm / Storm severity** | Storm on or off; how far it builds, 1–4 (4) |
| Sea | **Seascape** | Which sea to fight in; picking one starts a new battle (Reset all leaves it). Greyed out while a story that sets the sea plays |
| | **Open the Seascape Maker** | Leaves the battle for the [Seascape Maker](#seascape-maker) |
| | **Whirlpool** | Whirlpool on or off |
| | **Kraken** | Kraken on or off |
| Bottles | **Bottles** | Bottles on or off |
| | **Bottle time** | Average gap between bottles (30 s) |
| | **Max bottles** | Most at sea at once (3) |
| | **Bottle beacon** | Light beams over the bottles |
| View & sound | **Mute** | Silences all the game's sound |
| | **Split screen** | Two players side by side; greyed out in a 1 player game |

## Credits

3D models by Kenney and Quaternius. See [CREDITS.md](CREDITS.md).
