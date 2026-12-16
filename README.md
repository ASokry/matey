# matey

A two-player pirate ship battle for one keyboard (or two controllers), made
in Godot 4.8. Sail around the sea, fire your cannons broadside, and be the
last ship afloat.

## Running the game

- **In Godot:** open this folder in Godot 4.8 and press **F5** (Play).
- **In a browser:** the web build is in `web/`. It has to be opened through a
  web server, not straight from the file (for example, open `web/index.html`
  from a local server).

## How to play

Each player sails one ship. Hit the other ship with cannonballs until it
sinks.

### Controls

| | Player 1 | Player 2 | Controller (either player) |
|---|---|---|---|
| Sail forward | W | Up arrow | Left stick up, D-pad up, right trigger |
| Back the sails (slow reverse) | S | Down arrow | Left stick down, D-pad down, left trigger |
| Turn left | A | Left arrow | Left stick left, D-pad left |
| Turn right | D | Right arrow | Left stick right, D-pad right |
| Fire left cannons | Z | , (comma) | Left shoulder (LB / L1) |
| Fire right cannons | X | . (period) | Right shoulder (RB / R1) |

Player 1 (white sails) starts on the left and Player 2 (blue sails) on the
right, matching their sides of the keyboard. The first controller plugged in
is Player 1 and the second is Player 2.
The cannons fire out of the **sides** of the ship, so turn side-on to aim.

### Other keys

| Key | What it does |
|---|---|
| **F** (or F11), or the button in the top-right corner | Full screen on/off |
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
- **Winning:** when a ship sinks, the game says who won and shows a
  **Restart** button (click it, or press Enter or Space) to start a new
  battle.

## Extra hazards and pickups

These all start **switched off**. Turn them on from the debug menu.

- **Wind:** the arrow at the top shows where the wind is blowing. Ships are
  fastest with the wind behind them at an angle and barely move straight
  into it, so zigzag to get upwind. The wind also pushes ships a little
  sideways.
- **Messages in bottles:** bottles with a message in them drop into the
  sea now and then. Sail into one to repair 1 hit (even past full health),
  which can put a fallen sail back up.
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

## The debug menu

Press **1** to open the debug menu in the top-left corner, and **1** again
to close it. Use the mouse on it. While it's open, both players can still
sail. Settings last until you press Restart, except Split screen.

| Setting | What it does |
|---|---|
| **Split screen** | Both players on one display, side by side: Player 1 on the left, Player 2 on the right, each with a camera behind their own ship. Stays on through Restart. |
| **Wind** | Wind on or off. Off: ships sail at full speed in every direction. |
| **Wind speed** | How strong the wind is: 100% is normal, 0% is a flat calm, 200% a gale. |
| **Cannon knockback** | How hard each shot pushes the firing ship sideways (0 = none, normal is 2.5). |
| **Bottles** | Messages in bottles on or off. |
| **Bottle time** | Seconds between bottles (30 at the start). |
| **Max bottles** | The most bottles in the sea at once (3 at the start). |
| **Bottle beacon** | A beam of light over each bottle, so they're easy to spot. |
| **Kraken** | The kraken on or off. Off pauses its countdown and sends a tentacle back under. Flips off by itself when the kraken is beaten. |
| **Kraken slayer** | When on, the ship that deals the kraken its final blow gets red sails. |
| **Whirlpool** | The whirlpool on or off. |
| **Middle radius** | How close to the whirlpool's middle a ship must be to be pulled under and damaged (1.5 at the start). |

## Credits

3D models by Kenney and Quaternius. See [CREDITS.md](CREDITS.md).
