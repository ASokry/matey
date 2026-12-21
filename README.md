# matey

A pirate ship battle made in Godot 4.8: one player against the computer, or
two players on one keyboard. Fire broadsides and be the last ship afloat.
The battle keeps going with nobody, one or two playing, and players can
join, or come back after sinking, at any time.

## Running it

- **Godot:** open this folder in Godot 4.8 and press Play (**Cmd+B** on a
  Mac, **F5** on Windows).
- **Browser:** serve the `web/` folder from a web server and open
  `index.html` (opening the file directly won't work).

## Starting a game

| Key | Mode |
|---|---|
| **1** | Single player: you against a ship the computer sails. The camera follows your ship. |
| **2** | Two players, split screen. |

The game opens on the start menu, which shows the high scores and waits for
a choice. You can also choose with the arrow keys and Enter, Space or A.

The battle never ends, and players come and go during it. Press your player
button (**1** or **2**) to sail a ship in from the edge of the sea whenever
you don't have one: if you haven't joined yet, or after your ship sinks. A
bar at the bottom of the screen says who can join. With two people playing
the screen splits. If the computer is sailing Player 2's ship, pressing 2
sends it off to the edge of the sea as Player 2 sails in.

Once a player's ship has sunk, both players can quit. The sunk player
presses a fire button (**F** or **G** for Player 1, **K** or **L** for
Player 2). A player still sailing holds both fire buttons for a second, and
their ship slips under. A player who quits leaves the battle, and their
button brings a new player in later. Once nobody's left playing, the game
goes back to the start menu. Quitting with a ship afloat still offers the
high-rank table first.

Respawning can be switched off (a story can do it with `respawn off`). Then
a sunk player is out for the rest of the battle, and once every player is
out the screen says **Game over** and goes back to the start menu.

## Controls

| | Player 1 | Player 2 | Controller |
|---|---|---|---|
| Sail forward | W | Up | Left stick / D-pad up, right trigger |
| Slow reverse | S | Down | Left stick / D-pad down, left trigger |
| Turn | A / D | Left / Right | Left stick / D-pad |
| Fire left / right | F / G | K / L | LB / RB |

Player 1 has white sails and starts on the left; Player 2 has blue sails and
starts on the right (a seascape can start them elsewhere). Cannons fire out of the **sides**, so turn side-on to aim.

| Other keys | |
|---|---|
| **F11** or the top-right button | Full screen (use the button on most Macs) |
| **1 + 2** together | Quit, from anywhere |

## Rules

- **6 hits** sink a ship. The rear sail falls at 3 hits and the front sail
  at 5, each making the ship slower.
- **Ramming** another ship's side at speed does 1 hit to that ship.
- **Seeing damage:** a row of pips above every ship shows its hit points:
  green, then yellow at half, red for the last two, dark once lost, and gold
  for spare health from red bottles. A hurt ship also smokes, rides lower and
  lists, and small flames break out for its last two hits.
- **Recoil:** each shot pushes your ship away from the side that fired.
- The sea is ringed by walls, and its islands, rocks and land depend on the
  [seascape](#seascapes) (the first one is 180 × 180, dotted with islands
  and rocks). Ships can't sail through the walls or onto land, and the walls
  stop cannonballs.
- When a sinking leaves just one player ship afloat, that ship wins and earns
  the points for a win. Sunk players press their button to sail again.

## Naval ranks

Each player position (player 1 and player 2) climbs 13 naval ranks, from
Landsman to Admiral of the Fleet. The rank shows only as an icon at the top,
beside your wind sock (player 1 left of it, player 2 right), and the icon pops
when you're promoted. Both players start at Landsman and keep their rank
until the game is quit, through restarts, rejoining and new stories or
seascapes.

- **Points:** hit a ship 1, hit a kraken tentacle 1, pick up a bottle 2,
  sink a ship 10, win a battle 10.
- **Promotion:** the points needed double at first (10, 20, 40, 80), then
  go up 100 a rank from Lieutenant (100) to Admiral of the Fleet (800).
- **Instant promotion:** beating the kraken or sinking the French ship
  moves you straight up one rank, and so can finishing a story that ends
  with a `rank up` line (see [Stories](#stories)). When several tentacles are up at once,
  only the ship that beats the last of them is promoted, and only if none
  got away; beating any of the others counts as a sinking. Sinking a ship of the Royal fleet
  counts as an ordinary sink, even the one dressed as the French ship, and so
  does sinking a ship of the pirate fleet.
- The computer's ship never earns a rank, and nobody goes past the top.

| Tier | Icons | Ranks |
|---|---|---|
| Sailors | bronze chevrons | Landsman, Ordinary Seaman, Able Seaman |
| Officers | silver diamonds and bars | Midshipman, Master's Mate, Lieutenant, Commander, Captain |
| Flag officers | gold stars | Commodore, Rear Admiral, Vice Admiral, Admiral, Admiral of the Fleet |

## High scores

The table goes by rank, highest first. Between equal ranks, the one with the
better score goes higher: your score is the rank points you earned with one
ship, from when it sails in until it sinks. If your rank (and a score above
0) makes the top 10, a panel opens in your half of the
screen when your ship goes down, so you can enter three initials:

| | Player 1 | Player 2 |
|---|---|---|
| Change letter (hold to run through them) | W / S | Up / Down |
| Move between letters | A / D | Left / Right |
| Next letter, or done on the last one | F or G | K or L |

After 30 seconds the initials are saved as they stand. You sail again (or
the game ends) once your initials are in. The table shows your initials,
your ship and your rank. It
shows on the start menu, and for a few seconds after you enter your
initials. It's kept between launches.

The table starts out full of famous captains to beat: Nelson (NEL), de Ruyter
(MDR), John Paul Jones (JPJ), Drake (DRK), Zheng He (ZHE), Ching Shih (CHS),
Grace O'Malley (GOM), Cook (COK), Blackbeard (BBD) and Bligh (BLI).

## Ship settings

Each kind of ship has a file in **`ships/`** that sets how many hits it takes
to sink and its top speed. Leave a setting out to keep the normal value.

| File | Ships | Hit points | Top speed |
|---|---|---:|---:|
| `player.txt` | Player 1 and Player 2 | 6 | 4 |
| `computer.txt` | the computer's ship | 6 | 4 |
| `french.txt` | the French ship | 10 | 4 |
| `royal.txt` | every Royal fleet ship | 10 | 4 |
| `pirate.txt` | every pirate fleet ship | 6 | 4 |

```
hit points 6   # hits to sink; the sails come down at the same share
top speed 4    # units a second
```

## The computer's ship

In single player the computer sails Player 2's ship by the same rules as
yours. Set it up in **`ships/computer.txt`**:

```
hit points 6           # hits to sink
top speed 4            # your ship's top speed is 4
cannon power 1         # hits per cannonball
color #4080ff          # a name (red, gold, dark green...) or a hex code
personality aggressive # aggressive, friendly or explorer
```

- **aggressive:** hunts you and fires broadsides.
- **friendly:** sails beside you and never fires first.
- **explorer:** roams the sea. While bottles are on, about once a minute it
  has a 30% chance of going after the nearest bottle until it gets it.

Hit a friendly ship or an explorer and it fights back for 20 seconds. Any
computer ship turns on whatever damaged it last (a ship or the kraken); the
weather doesn't count.

## Seascapes

A seascape sets the sea's size and what's in it: islands, rocks and land.
Each is a text file in **`seascapes/`**, and there are five:

| Seascape | What it's like |
|---|---|
| **begin** | Islands and rocks scattered across open sea. The first one. |
| **coast** | A solid coastline along the top, with a headland, a sandy bay and a spit, and rocks over the open water below. |
| **islands** | One big island in the top right and fifteen smaller ones, with channels to slip through and corners to hide behind. |
| **river** | A wide river winding up the screen between two banks of land, with small islands and rocks in the stream. |
| **cove** | A round cove ringed by land, with a river leading up into it from the bottom. The ships start in the cove. The river and a narrow channel out to the coast are the only ways in. |

A story can choose which one it plays in (see [Stories](#stories)).

### Sailing between seascapes

The seascapes are linked by **passages**: gaps in the sea wall. Sail
through one and the old sea fades into the next seascape while your ship
sails straight on, without a pause: it comes in through the passage that
leads back, at the same speed and heading, with the camera, wake and smoke
where they were. A computer ship sailing with you comes along. Your ship
keeps its damage, bottle effects and red sails, and your rank carries on.

| From | Passages |
|---|---|
| **begin** | north to islands, east to coast, south to river |
| **islands** | south to begin, north to coast |
| **coast** | west to begin, south to islands, east to cove |
| **river** | north to begin, south to cove |
| **cove** | south to river, west to coast |

The French ship, the fleet, the kraken and the bottles start fresh in the
new seascape, and a story starts again: from that sea's part if it has one
(see [Stories](#stories)), else from its first line.

With two players, each sails their own way. A player who sails through a
passage goes on alone, and their half of the split screen shows their new
sea while the other player carries on where they were. Each sea has its own
French ship, fleet, kraken, bottles, weather and story. Sail into the
seascape the other player is in and you meet again, in the same sea. A
player whose ship sinks sails again in the sea they were in, even if the
other player sails off meanwhile.

### Making a seascape

The easiest way is the [Seascape Maker](#seascape-maker). To write one by
hand, copy a file in `seascapes/` and change it. The size goes first, then
one island, rock or land per line:

```
sea size 180                   # wall to wall, 40 to 400
start 1   -4    0     0        # Player 1's ship: x, z, turn (start 2 for Player 2)
passage north islands  0  12   # wall, seascape it leads to, at, width
island    12  -10     0  1     # kind, x, z, turn, size
rock a   -12   -9   -30  1     # rock a, rock b or rock c
```

- **sea size:** how far across the square sea is. The seabed, water and walls
  all follow it. 180 if left out.
- **x, z:** where it goes. Minus x is left and minus z is up the screen. The
  middle is 0, 0, so a sea 180 across runs from -90 to 90.
- **start 1, start 2:** where each player's ship starts, and which way it
  faces (turn 0 faces up the screen, 90 faces right). Left out, Player 1
  starts at -4, 0 and Player 2 at 0, 0, facing up. Keep the water round
  them clear.
- **passage:** a gap in the north, south, east or west wall that leads to
  another seascape. **at** is how far along the wall its middle is (minus is
  left or up; 0 if left out) and **width** is how wide the gap is (12 if left
  out, at least 6). Give the other seascape a passage back, so ships arrive
  through it; without one they come in through the opposite wall. Keep land
  out of the gap.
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
edits the ones there are. There are two ways to open it:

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
  - **Ship 1 start** and **Ship 2 start:** click the map to put that
	player's ship there; clicking again moves it. Pick it to drag it, turn it
	with **Q** and **E**, or Delete it to put the ship back at its usual spot
	(drawn faintly).
  - **Passage:** click near a wall to open a passage there; it snaps to the
	nearest wall. Pick which seascape it **leads to** and how wide it is in
	the panel. Pick it to drag it along or round the walls, and **[** and
	**]** change its width.
- **Picked:** exact x, z, turn and size for the picked piece (no size for a
  ship start), or x and z for a picked land point, with Copy and Delete.
- **Checks:** warns about land whose shore crosses itself (drawn in red),
  islands or rocks outside the walls, a ship start outside the walls, a
  passage to a seascape that doesn't exist (or to itself), land in a
  passage's gap, and anything on a ship's start (the circles round the ships).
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

The game starts with the wind on, bottles dropping every 5 seconds or so (up
to 10 at once, with beacons), and the **normal** story playing. Everything
else is off until a story switches it on. Ships that join a battle (the French
ship and the Royal fleet) sail in from the edge of the sea, by the open water
nearest the players.

- **Wind:** half your speed is your own and half comes from the wind. Sailing
  straight into the wind gives about half speed, so zigzag upwind. Your wind
  sock at the top streams the way the wind blows.
- **Bottles:** sail into one to pick it up. Any ship can, including the
  computer's, the French ship and the Royal fleet. Out of every 7, about 4
  are red, 2 blue and 1 yellow.
  - **Red** repairs 1 hit, with no limit: extra repairs are spare health.
  - **Blue** **doubles** your top speed for 30 seconds. Each one more
	doubles it again (x4, x8...) and restarts the 30 seconds.
  - **Yellow** blocks **every hit** at first, then fewer and fewer as its
	30 seconds run out.

  While a blue or yellow effect lasts, your ship glows that colour.
- **Kraken:** when the green timer runs out, a tentacle rises near the ships.
  - If a ship touches it, it strikes for 1 hit.
  - It has 10 HP: a cannonball does 1 and a ram does 2.
  - Once hit, it chases its attacker and strikes every 2 seconds until it
	sinks a ship or is beaten.
  - The ship that beats it gets red sails.
  - A story can summon several tentacles at once (`summon tentacles 3`);
	the timer then adds up their HP.
- **Whirlpool:** drags ships and bottles round and in. Its middle does
  1 hit every 2 seconds; at full sail you can break free.
- **Storm:** it builds a stage every 12 seconds, up to its severity (1–4):
  1. Rain.
  2. Swirling winds.
  3. Lightning: now and then it hits a ship for 1 hit.
  4. Waterspouts: one throws your ship across the sea for 1 hit.
- **French ship:** a computer ship that sails in from the nearest open edge
  and cruises peacefully under French colours. After 30 seconds it **hoists
  the Jolly Roger** and turns pirate: from then on it sides with the pirate
  fleet and hunts the nearest ship that isn't a pirate. It takes 10 hits to
  sink and doesn't count towards winning.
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
	attacks a kraken tentacle, and attacks pirates on sight: the pirate
	fleet, and the French ship once she hoists the Jolly Roger.
  - It takes the French ship's 10 hits to sink a royal ship. The fleet
	doesn't count towards winning, and switches itself off once every ship
	has sunk.
- **High scorers:** a captain from the [high ranks table](#high-scores),
  picked at random, sails in from the nearest open edge in a ship like
  yours, in their own sail colours, with their rank and name above it and
  announced as it arrives ("Vice Admiral Francis Drake sails in with an
  escort!"). The famous captains go by their names; a player's own entry
  sails under its initials.
  - **Admirals' escort:** a rear admiral or higher brings an escort of 3
	more ships in the same colours, following along the same edge.
  - **Who it fights:** they hunt the players, and never each other.
  - Each ship takes 6 hits to sink, like the computer's ship. They don't
	count towards winning, and the event ends once every one of them has
	sunk. The normal story brings one in after the storm.
  - If no edge has room (as in the cove), they appear out at sea, away from
	every ship.
- **Pirate fleet:** ships under the Jolly Roger, black flags and dark sails,
  that appear at once out at sea, away from the players, and hunt them from
  the start: 2 for each player in that sea, and at least 3.
  - **Who it fights:** pirates (the pirate fleet, and the French ship once
	she turns pirate) are all on one side. They never fight each other and
	hold fire while another pirate is in the way. They hunt the nearest ship
	that isn't a pirate: a player, the Royal fleet or the high scorers (not
	the French ship while she's still peaceful). When one is attacked, every
	pirate in that sea comes to its aid and turns on the attacker. The
	Royal fleet attacks them on sight.
  - Each takes 6 hits to sink, like a player's ship. They don't count towards
	winning, and the event ends once every one of them has sunk. The
	**pirate_cove** story brings them in.

## Stories

A story scripts a battle: what switches on, when, and what messages appear.
Use one to build the battle up slowly, stage an event such as a storm, set up
a boss fight, or write a tutorial. Stories are text files in **`stories/`**:

- **normal:** builds up over about 4 minutes: wind, bottles, kraken, storm,
  then the French ship.
- **storm:** split screen; after a calm minute, a full storm that passes again.
- **kraken_ambush:** kraken, wind and a whirlpool, repeating forever.
- **voyage_to_the_cove:** sail south from begin, down the river past a storm
  and a tentacle, to the cove, where two friendly admirals sail in with
  their escorts.
- **pirate_cove:** from the islands north to the coast, then east along the
  coastline to the cove, where a pirate fleet lies in wait. Sink them all and
  both players are promoted. Then head home the way you came, west out of the
  cove and along the coast, where the kraken has followed you, and south to
  the islands.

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
pirate fleet on            # pirates appear and hunt the players
wait until pirate fleet sunk   # hold the story until they're all sunk
rank up player 1           # Player 1 goes up a rank for finishing
repeat                     # start again from the top
```

- **Switches:** split screen, wind, bottles, bottle beacon, kraken,
  whirlpool, storm, french ship, royal fleet (or `french fleet`), pirate
  fleet (`pirates` alone is the French ship), high scorers (or `famous captains`), friendly captains, player respawn
  (or `respawn`).
- **Friendly captains:** `friendly captains on` makes high scorers sail
  alongside the players instead of hunting them.
- **Summoning:** `summon tentacles 3`, or `summon admirals 2` to bring in
  admirals from the high ranks table, each with an escort of 3.
- **Ranking up:** `rank up player 1`, `rank up player 2` or
  `rank up both players` moves that player up one rank, as beating the
  kraken does. Put it at the end of a story to reward finishing it. Each
  player gets it once per story until the game is quit, even if the story
  plays again, and only from the story in their own sea. It only counts for
  a player who is playing, not the computer's ship.
- **Amounts:** wind speed (%), cannon knockback, bottle time, max bottles,
  storm severity.
- **Turning off:** write `off`, `no`, `stop` or similar, e.g. `storm off`
  or `no storm`. `sunk`, `beaten`, `defeated`, `gone` and `over` mean off too.
- **Waiting for something:** `wait until pirate fleet sunk` holds the story
  until that switch is that way: here, until the last pirate has sunk and
  the pirate fleet has switched itself off. It works for any switch, e.g.
  `wait until kraken beaten` or `until storm over`.
- **For a while:** only a number after `for` is a time: `whirlpool on for 30`
  switches it off again 30 seconds later.
- **Seascape:** a story set in a seascape always plays there. Switching it on
  starts a new battle in that sea. Without a `seascape` line a story plays in
  whatever sea the battle has.
- **Parts:** a story that sails between seascapes can give each sea its own
  part, starting with `in river` (or `at cove`). Arriving in that sea plays
  its part; a part ends at the next `in` line, and `repeat` goes back to the
  start of the part it's in.
- **Coming back:** `in coast from cove` is a part played only by ships sailing
  into the coast from the cove, so the way back can differ from the way out.
  It beats a plain `in coast` part, which plays for ships coming from
  anywhere else.

Capitals don't matter and `#` starts a note. Godot's Output panel names
any line the story doesn't understand.

### Story Maker

The Story Maker writes stories from lists, so you don't need to remember
the words. There are two ways to open it:

- **From Godot:** open `tools/story_maker.tscn` and run it with **Run Current
  Scene**. That's **Cmd+R** on a Mac or **F6** on Windows.
- **From a terminal**, in the `matey` folder:

```
/Applications/Godot.app/Contents/MacOS/Godot --path . res://tools/story_maker.tscn
```

- **Story:** open a story or start a new one, then give it a name (the file
  name) and notes. You can pick a seascape and choose whether it repeats.
- **Step:** pick a kind of step (wait, message, switch on or off, on or off
  for a while, set a slider, rank up a player, or any other line, such as
  `wait until` or `in coast from cove`) and what it changes. Then
  press **Add step**. Pick a step in the list to change it, or use Up, Down,
  Copy and Delete.
- **The file:** shows exactly what will be saved. **Save** writes it to
  `stories/`, and **Save and play** also starts a battle with the story
  playing. **Back to the game** starts a battle without saving, and asks
  first if there are changes.

The lists come from the game itself, so new switches, sliders and seascapes
show up on their own. Opening a hand-written story keeps its steps and its
notes at the top. Notes in between the steps are lost when it's saved.
Both makers only work from the project: the exported games leave them out. Re-export to add new
stories and seascapes to the exported games.

## Credits

3D models by Kenney and Quaternius. See [CREDITS.md](CREDITS.md).
