# matey

A pirate ship battle made in Godot 4.8: one player against the computer, or
two players on one keyboard. Fire broadsides and be the last ship afloat.

## Running it

- **Godot:** open this folder in Godot 4.8 and press **F5**.
- **Browser:** serve the `web/` folder from a web server and open
  `index.html` (opening the file directly won't work).

## Starting a game

| Key | Mode |
|---|---|
| **1** | Single player: you against a ship the computer sails. The camera follows your ship. |
| **2** | Two players, split screen. Starts by itself after **5 seconds**. |

You can also choose with the arrow keys and Enter, Space or A. Restart keeps the
same mode.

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
| **1** | Debug menu |
| **1 + 2** together | Quit, from anywhere |

## Rules

- **6 hits** sink a ship. The rear sail falls at 3 hits and the front sail
  at 5, each making the ship slower.
- **Ramming** another ship's side at speed does 1 hit to that ship.
- **Recoil:** each shot pushes your ship away from the side that fired.
- The sea is 180 × 180, ringed by walls and dotted with islands and
  rocks. Ships can't sail through the walls or onto the islands or rocks,
  and the walls stop cannonballs.
- The last player ship afloat wins; press **Restart** to play again.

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

## Hazards and pickups

All of these are off at the start except the bottles. Switch them in the
debug menu or with a story.

- **Wind:** half your speed is your own and half comes from the wind. Sailing
  straight into the wind gives about half speed, so zigzag upwind. The arrow
  at the top shows the wind's direction.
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
- **Whirlpool:** drags ships and cannonballs round and in. Its middle does
  1 hit every 2 seconds; at full sail you can break free.
- **Storm:** it builds a stage every 12 seconds, up to its severity (1–4):
  1. Rain.
  2. Swirling winds.
  3. Lightning: now and then it hits a ship for 1 hit.
  4. Waterspouts: one throws your ship across the sea for 1 hit.
- **French ship:** a computer ship that cruises peacefully under French
  colours. After 30 seconds it **hoists the Jolly Roger** and hunts the
  nearest player. It takes 10 hits to sink and doesn't count towards winning.

## Stories

A story scripts a battle: what switches on, when, and what messages appear.
Use one to build the battle up slowly, stage an event such as a storm, set up
a boss fight, or write a tutorial. Stories are text files in **`stories/`**:

- **normal:** builds up over about 4 minutes: wind, bottles, kraken, storm,
  then the French ship.
- **storm:** split screen; after a calm minute, a full storm that passes again.
- **kraken_ambush:** kraken, wind and a whirlpool, repeating forever.

To make your own, add a `.txt` file to `stories/` with one instruction per
line, in plain English:

```
say Calm seas, captains.   # a message on screen
30                         # wait 30 seconds
kraken on
wind speed 150             # set an amount
whirlpool on for 30        # on, and off again 30 seconds later
repeat                     # start again from the top
```

- **Switches:** split screen, wind, bottles, bottle beacon, kraken, kraken
  slayer, whirlpool, storm, french ship.
- **Amounts:** wind speed (%), cannon knockback, bottle time, max bottles,
  middle radius, storm severity.
- **Turning off:** write `off`, `stop` or similar, e.g. `storm off`.

Capitals don't matter and `#` starts a note. Godot's Output panel names
any line the story doesn't understand.

## Debug menu

Press **1** to open or close it, and use the mouse. Your settings are saved:
they stay through Restart and the game starts with them next time, along
with full screen. Split screen is the exception: the start menu sets it.
Changes a story makes aren't saved. To go back to the defaults, delete
`settings.cfg` from the game's data folder (on a Mac,
`~/Library/Application Support/Godot/app_userdata/MateyGodot/`).

| Setting | What it does |
|---|---|
| **Split screen** | Two players side by side (2 player only) |
| **Computer** | The computer's personality (1 player only; remembered between launches) |
| **Story mode / Story** | Play the chosen story from the top |
| **Wind / Wind speed** | Wind on or off; 0–200% strength |
| **Cannon knockback** | Recoil per shot (normal 2.5) |
| **Bottles / Bottle time / Max bottles / Bottle beacon** | Bottles on or off (on at the start); the average gap between them (30 s); the most at once (3); light beams over them |
| **Kraken / Kraken slayer** | Kraken on or off; the ship that beats it gets red sails |
| **Whirlpool / Middle radius** | Whirlpool on or off; how close to its middle hurts (1.5) |
| **Storm / Storm severity** | Storm on or off; how far it builds (1–4) |
| **French ship** | The French ship on or off |

## Credits

3D models by Kenney and Quaternius. See [CREDITS.md](CREDITS.md).
