# matey

A pirate ship battle for one keyboard (or two controllers), made in Godot
4.8, for one player against the computer or two players against each other.
Sail around the sea, fire your cannons broadside, and be the last ship
afloat.

## Running the game

- **In Godot:** open this folder in Godot 4.8 and press **F5** (Play).
- **In a browser:** the web build is in `web/`. It has to be opened through a
  web server, not straight from the file (for example, open `web/index.html`
  from a local server).

## How to play

### The start menu

The game opens on the title screen and waits there for you to choose:

- **single player** (press **1**): you sail Player 1's ship against the
  computer's French ship (see [The French ship](#extra-hazards-and-pickups)).
  It's peaceful at first, then hoists the Jolly Roger and comes for you.
  Sink it to win.
- **2 Players** (press **2**), the normal game: Player 1 against Player 2,
  in split screen. Each player sails one ship; hit the other ship with
  cannonballs until it sinks.

The key counts when you let go of it. You can also pick a button with the
arrow keys or joystick and press Enter, Space or A. If nobody chooses within
**5 seconds**, the normal 2 player game starts by itself; pressing any other
key starts the countdown over. Restart keeps the same mode.

### Controls

| | Player 1 | Player 2 | Controller (either player) |
|---|---|---|---|
| Sail forward | W | Up arrow | Left stick up, D-pad up, right trigger |
| Back the sails (slow reverse) | S | Down arrow | Left stick down, D-pad down, left trigger |
| Turn left | A | Left arrow | Left stick left, D-pad left |
| Turn right | D | Right arrow | Left stick right, D-pad right |
| Fire left cannons | F | K | Left shoulder (LB / L1) |
| Fire right cannons | G | L | Right shoulder (RB / R1) |

Player 1 (white sails) starts on the left and Player 2 (blue sails) on the
right, matching their sides of the keyboard. The first controller plugged in
is Player 1 and the second is Player 2.
The cannons fire out of the **sides** of the ship, so turn side-on to aim.

### Other keys

| Key | What it does |
|---|---|
| **F11**, or the button in the top-right corner | Full screen on/off (F11 doesn't work on most Macs: use the button) |
| **1** | Open or close the debug menu (see below) |
| **1 and 2 held together** | Quit the game (works anywhere, including the start menu) |

### Rules

- **Damage:** a ship sinks after **6 hits**. On the 3rd hit its rear sail
  comes down, and on the 5th the front sail goes. Each lost sail makes the
  ship slower, but it can always turn.
- **Ramming:** sailing into the other ship's **side** at speed does 1 hit to
  the ship that's struck. Bow-to-bow or bow-to-stern bumps do no damage.
- **Recoil:** every shot pushes your ship sideways, away from the side that
  fired.
- **Land:** ships can't sail onto the island or the rocks.
- **Winning:** when a player's ship sinks (or, in a 1 player game, the
  French ship), the game says who won and shows a **Restart** button (click it, or press Enter or Space) to start a new
  battle.

## Extra hazards and pickups

These all start **switched off**, except the bottles, which are on from the start. Turn them on and off from the debug menu.

- **Wind:** the arrow at the top shows where the wind is blowing. Half of a
  ship's speed is its own; the other half comes from the wind. Straight into
  the wind you make about half speed; with the wind on your side or behind
  you at an angle, full speed. So zigzagging is quicker than heading
  straight upwind. The wind also pushes ships a little sideways.
- **Messages in bottles:** bottles drop into the sea now and then, each with
  a beam of light in its colour. Sail into one to pick it up:
  - **Red:** repairs 1 hit (even past full health), which can put a fallen
    sail back up.
  - **Blue:** your ship sails **50% faster** for 30 seconds.
  - **Yellow:** your ship takes **no damage** from anything for 30 seconds.

  While a blue or yellow bottle's effect lasts, your ship glows softly in
  that colour, and the glow blinks for the last 3 seconds before it wears
  off. Picking up the same colour again starts its 30 seconds over, and you
  can have both at once.
- **The kraken:** a green timer at the top counts down (1 minute at first,
  then 2 minutes between visits). At zero, a tentacle rises near the ships.
  - If nobody touches it, it feels around for a while, then sinks back
    down. If it touches a ship, it strikes once (1 hit) and leaves.
  - It has 10 HP: a cannonball does 1 damage and ramming it does 2. Once
    it's hit, it chases the last ship that hit it and strikes every 2
    seconds until it sinks a ship or is beaten.
  - Beating it switches the kraken off.
- **Whirlpool:** a swirling whirlpool drifts around the sea, dragging ships,
  cannonballs and bottles round and in. In its very middle a ship is pulled
  under the surface and takes 1 hit every 2 seconds. At full sail you can
  break free.
- **Storm:** builds up in stages, one every 12 seconds, as far as the
  storm's **severity** (1 to 4):
  1. **Clouds and rain:** the sky darkens, clouds roll in and it rains.
  2. **Swirling winds:** the wind gets stronger and gustier and keeps
     turning round (the wind arrow shows it). The sea gets rough.
  3. **Lightning and thunder:** bolts strike every few seconds. Most hit the
     sea, but now and then one hits a ship for **1 hit**.
  4. **Waterspout:** now and then a waterspout forms and drifts around the
     sea. Sail into it and your ship is lifted up, spun round and thrown
     across the sea, taking **1 hit** when it lands. You can't steer or
     fire while you're in the air. Stay clear!
- **The French ship:** a third ship, sailed by the computer, appears away
  from the players flying French colours: blue, white and red flags, and
  sails striped like the French flag. At
  first it ignores everyone and cruises around the sea. After 30 seconds it
  **hoists the Jolly Roger**: black flags, dark sails, and a banner across
  the screen. Then it hunts the nearest player, firing broadsides, until
  that ship sinks (then it goes after the other one) or it's sunk itself.
  It takes **10 hits** to sink and follows the same rules as your ships
  (wind, ramming, land). It doesn't count towards winning: the battle is
  still won by the last player afloat.

## Story mode

A story is a script for a battle. Instead of everything being on (or off)
from the first second, a story decides **what happens and when**: it can
start the battle calm, bring in the wind a minute later, warn the players
with a message, send the kraken, build a storm, and finally send the French
pirates. The same sea and the same ships give a different battle each
time, depending on the story.

### What a story can be

A story is just a list of things that happen, so it can be almost anything
the game can do:

- **A slow build-up:** start simple and add one hazard at a time, so the
  battle gets harder the longer it lasts.
- **A themed event:** a whole battle around one thing, such as a storm that
  gathers, rages and passes, or a sea full of bottles and a kraken.
- **A boss fight:** a quiet start, a warning, then the French ship hoists the
  Jolly Roger.
- **A tutorial:** messages that explain each thing as it appears ("Sail into
  a bottle to pick it up!"), with time to try it before the next one.
- **A short burst:** a hazard that comes and goes, such as a whirlpool for
  30 seconds or the kraken for a minute.
- **Endless play:** `repeat` at the end starts the story again from the top,
  so the cycle never stops.

### The stories that come with the game

Stories are text files in the **`stories/`** folder, and each file's name is
the story's name.

- **normal** (`stories/normal.txt`): builds up over about four minutes: wind,
  then bottles, the kraken, a storm, waterspouts and finally the French ship.
- **storm** (`stories/storm.txt`): switches split screen on, then after a calm
  minute a storm builds all the way to waterspouts, rages for 40 seconds and
  dies away a stage at a time. Over in about three minutes.

A story plays from the top when it starts, and again from the top after
Restart. Whatever it has switched on stays on until it switches it off.

### Writing a story

Open a story in any text editor, or make a new `.txt` file in `stories/`
to add a story of your own. Write it in plain English, one thing per line,
from top to bottom. Capitals and full stops don't matter, and anything
after a `#` is a note that's skipped.

Here's a short one:

```
# A kraken ambush
say Calm seas, captains.
30
say Something stirs below... watch the green timer!
kraken on
90
say The wind picks up!
wind on
wind speed 150
30
whirlpool on for 30
30
repeat
```

| Line | What it does |
|---|---|
| `20` | A number on its own: wait 20 seconds |
| `wait 20 seconds` | The same |
| `storm on` (or just `storm`) | Switch something on |
| `turn off the storm` | Switch it off |
| `kraken on for 30` | On, then off again 30 seconds later (the story carries on meanwhile) |
| `storm severity 3` | Set an amount |
| `say Beware the kraken!` | Show a message at the top of the screen |
| `repeat` | Start the story again from the top |

**A number always means seconds**, except when setting an amount.

- **Things to switch:** split screen, wind, bottles, bottle beacon, kraken,
  kraken slayer, whirlpool, storm, french ship (or "pirates").
- **Amounts to set:** wind speed (a percentage, 100 = normal), cannon
  knockback, bottle time (seconds), max bottles, middle radius (how close to
  the whirlpool's middle hurts), storm severity (1 to 4).
- **Words for on:** on, start, begin, enable, add, show, appears, comes.
  **For off:** off, stop, end, disable, remove, hide, calms, clears.

Nothing happens between waits, so put a number after each step to give the
players time before the next one. A line the story doesn't understand is
skipped, and Godot's Output panel says which line.

## The debug menu

Press **1** to open the debug menu in the top-left corner, and **1** again
to close it. Use the mouse on it. While it's open, both players can still
sail. Settings last until you press Restart, except Split screen.

| Setting | What it does |
|---|---|
| **Split screen** | Both players on one display, side by side: Player 1 on the left, Player 2 on the right, each with a camera behind their own ship. Stays on through Restart. Not available in a 1 player game. |
| **Story mode** | Plays the story picked below from the top (see [Story mode](#story-mode)); off stops it where it is. Stays on through Restart. |
| **Story** | Which story Story mode plays: every file in `stories/`, by name ("normal" at the start). |
| **Wind** | Wind on or off. Off: ships sail at full speed in every direction. |
| **Wind speed** | How strong the wind is: 100% is normal, 0% is a flat calm (ships make half speed), 200% a gale (up to one and a half times normal speed). |
| **Cannon knockback** | How hard each shot pushes the firing ship sideways (0 = none, normal is 2.5). |
| **Bottles** | Messages in bottles on or off; on at the start. Each is red (heal), blue (speed) or yellow (shield) at random, and they turn up at random times. |
| **Bottle time** | Average seconds between bottles; each gap is random, from half to one and a half times this (30 at the start). |
| **Max bottles** | The most bottles in the sea at once (3 at the start). |
| **Bottle beacon** | A beam of light over each bottle in its colour, so they're easy to spot. |
| **Kraken** | The kraken on or off. Off pauses its countdown and sends a tentacle back under. Flips off by itself when the kraken is beaten. |
| **Kraken slayer** | When on, the ship that deals the kraken its final blow gets red sails. |
| **Whirlpool** | The whirlpool on or off. |
| **Middle radius** | How close to the whirlpool's middle a ship must be to be pulled under and damaged (1.5 at the start). |
| **Storm** | The storm on or off. On, it builds up a stage every 12 seconds; off, it clears. |
| **Storm severity** | How far the storm builds: 1 clouds and rain, 2 swirling winds, 3 lightning, 4 waterspouts (4 at the start). Lowering it calms the storm straight away. |
| **French ship** | The computer's French ship on or off. On brings in a new one; off removes it. Flips off by itself once it sinks. |

## Credits

3D models by Kenney and Quaternius. See [CREDITS.md](CREDITS.md).
