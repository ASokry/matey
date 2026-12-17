extends "res://scripts/french_ship.gd"
## A ship of the Royal Battle Fleet of King Louis XIV (royal_fleet.gd brings
## them in). It's the French ship in royal colours, white Bourbon flags and
## royal blue sails with a gold stripe, and it never hoists the Jolly Roger.
## With `french_colours` it keeps the French ship's tricolour look instead
## (the fleet's first ship), so it can't be told from her by sight.
## Its captain sails as the "fleet" (computer_captain.gd): it cruises, and
## fights only a kraken tentacle, a pirate, or whoever attacks the fleet.
##
## HOW TO USE
##   Don't place it by hand: royal_fleet.gd brings the fleet in (the debug
##   panel's "Royal fleet" switch). Tweak it in scenes/royal_ship.tscn.

## The Bourbon royal ensign: plain white.
const ROYAL_FLAG := Color(0.97, 0.96, 0.92)
## Sail stripes, left to right: royal blue, gold, royal blue.
const ROYAL_SAILS: Array[Color] = [Color(0.1, 0.2, 0.6), Color(0.95, 0.75, 0.2), Color(0.1, 0.2, 0.6)]

## Keep the French ship's tricolour flags and sails instead of royal colours.
## Set before it's added to the scene.
var french_colours := false


func _ready() -> void:
	if not french_colours:
		french_flags = ROYAL_SAILS  # french_ship.gd paints the sail stripes from these
	super()
	if not french_colours:
		for part in FLAG_PARTS:
			recolor(part, ROYAL_FLAG, 0.0)
	# Not the French ship: sinking one isn't the promotion that sinking her is
	# (ranks.gd), and it never turns pirate.
	remove_from_group("french_ship")
	add_to_group("royal_fleet")
	peace_left = INF
	captain.personality = "fleet"
	captain.peaceful = false
	captain.add_to_group(captain.FLEET_GROUP)  # its captain was set up as the French one


# The King's ships never turn pirate.
func hoist_jolly_roger() -> void:
	pass
