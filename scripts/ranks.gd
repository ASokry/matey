class_name Ranks
extends CanvasLayer
## Naval ranks: each player earns points for what they do in battle and
## rises through 13 ranks, from Landsman to Admiral of the Fleet. The rank
## is only ever shown as an icon (art/ranks/) at the top, beside the
## player's own wind sock: player 1's just left of it, player 2's just right.
## A promotion makes it pop.
##
## EARNING POINTS (see POINTS)
##   Hitting a ship (cannon or ram) 1, hitting a kraken tentacle 1,
##   picking up a bottle 2, sinking a ship 10, winning a battle 10.
##   Each rank needs GROWTH times the points of the one before (geometric),
##   starting at FIRST_PROMOTION: 10, 20, 40, 80 ... 20480.
## INSTANT PROMOTIONS
##   Beating a kraken tentacle or sinking the French (pirate) ship moves the
##   player straight up one rank, whatever their points.
## Nobody goes past the top rank. Only players count: the computer's ship
## and the French ship never earn a rank.
##
## Ranks belong to the player 1 and player 2 positions on the cabinet (there
## are no accounts). Every battle starts both players at Landsman, and a
## player keeps their rank when they sail a new ship in after sinking.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene for the icons. The
##   game calls the static functions: boat.gd (hits, sinkings), tentacle.gd,
##   bottle.gd and restart.gd (wins).

## Rank names, lowest first. Never shown; they name the icon files.
const RANK_NAMES := ["landsman", "ordinary_seaman", "able_seaman", "midshipman",
	"masters_mate", "lieutenant", "commander", "captain", "commodore",
	"rear_admiral", "vice_admiral", "admiral", "admiral_of_the_fleet"]
const TOP_RANK := 12  # index of the last name
const ICON_FILE := "res://art/ranks/rank_%02d_%s.png"
## Points for the first promotion; each one after needs GROWTH times more.
const FIRST_PROMOTION := 10
const GROWTH := 2.0
## Points for each achievement.
const POINTS := {"hit": 1, "kraken hit": 1, "bottle": 2, "sink": 10, "win": 10}
# Where the wind socks are drawn (wind.gd), so the icons can sit beside them.
const WindSock := preload("res://scripts/wind.gd").WindSock
const DIVIDER_WIDTH := 4  # split_screen.gd's gap between the halves

## Icon size, in pixels (a wind sock's disc is 68 across).
@export var icon_size := 56.0
## Gap between the icon and the wind sock beside it, in pixels.
@export var gap := 10.0
## How much bigger the icon starts when it pops for a promotion.
@export var promotion_pop := 1.8

# Each player's points this battle: {player: int}.
static var points_by_player := {}

# This battle's icons: {player: TextureRect}.
var icons := {}


# =============================================================================
# POINTS AND RANKS (static: called from the ships, tentacles and bottles)
# =============================================================================

## Points needed for `rank` (0 = Landsman, which needs none).
static func points_for(rank: int) -> int:
	if rank <= 0:
		return 0
	return roundi(FIRST_PROMOTION * pow(GROWTH, rank - 1))


## The rank (0 to TOP_RANK) that `points` reaches.
static func rank_for(points: int) -> int:
	var rank := 0
	while rank < TOP_RANK and points >= points_for(rank + 1):
		rank += 1
	return rank


## A player's points so far.
static func points_of(player: int) -> int:
	return points_by_player.get(player, 0)


## A player's rank (0 to TOP_RANK).
static func rank_of(player: int) -> int:
	return rank_for(points_of(player))


## True if `ship` is a player's own ship (not the computer's, not the
## French ship). Left untyped: it may be a freed node or a tentacle.
static func is_ranked(ship) -> bool:
	return is_instance_valid(ship) and ship.is_in_group("ships") \
		and ship.player in [1, 2] and ship.captain == null


## Gives `ship`'s player the points for `achievement` (a key of POINTS).
static func award(ship, achievement: String) -> void:
	if is_ranked(ship):
		set_points(ship, points_of(ship.player) + POINTS[achievement])


## Moves `ship`'s player straight up one rank (not past the top).
static func promote(ship) -> void:
	if is_ranked(ship):
		var rank := rank_of(ship.player)
		if rank < TOP_RANK:
			set_points(ship, maxi(points_of(ship.player), points_for(rank + 1)))


## After `victim` takes a hit from `attacker`: points for the hit, and for a
## sinking, either points or (the French ship) a promotion.
static func credit_hit(attacker, victim: Node3D) -> void:
	if attacker == victim:
		return
	award(attacker, "hit")
	if victim.sinking:
		if victim.is_in_group("french_ship"):
			promote(attacker)
		else:
			award(attacker, "sink")


# Sets the new points and updates the icon, popping it on a promotion.
static func set_points(ship: Node3D, points: int) -> void:
	var player: int = ship.player
	var was := rank_of(player)
	points_by_player[player] = points
	ship.get_tree().call_group("ranks", "show_rank", player, rank_of(player) > was)


# =============================================================================
# THE ICONS
# =============================================================================

func _ready() -> void:
	add_to_group("ranks")
	add_to_group(GameMode.PLAYERS_CHANGED)
	points_by_player.clear()  # a new battle: everyone starts at Landsman
	# Wait a frame so every ship (and the computer's captain) is set up.
	await get_tree().process_frame
	_on_players_changed()


# An icon for each player sailing a ship, made the first time they do.
func _on_players_changed() -> void:
	for ship in get_tree().get_nodes_in_group("ships"):
		if is_ranked(ship) and not icons.has(ship.player):
			icons[ship.player] = make_icon()
			show_rank(ship.player, false)


# Keeps each icon beside its wind sock, which moves over for the kraken timer.
func _process(_delta: float) -> void:
	for player in icons:
		icons[player].position = icon_center(player) - Vector2(icon_size, icon_size) / 2.0


# Where `player`'s icon goes: level with the player's wind sock (wind.gd),
# player 1's just left of it and player 2's just right.
func icon_center(player: int) -> Vector2:
	var width := get_viewport().get_visible_rect().size.x
	var split := SplitScreen.is_on(get_tree())
	var view_left := 0.0
	var view_width := width
	if split:
		# Each player's sock is in their own half.
		view_width = (width - DIVIDER_WIDTH) / 2.0
		if player == 2:
			view_left = width - view_width
	var sock_x := view_left + WindSock.center_x(get_tree(), view_width, player, split)
	var reach := WindSock.RADIUS + gap + icon_size / 2.0
	return Vector2(sock_x - reach if player == 1 else sock_x + reach, WindSock.CENTER_Y)


## Shows `player`'s rank icon; `promoted` makes it pop.
func show_rank(player: int, promoted: bool) -> void:
	var icon: TextureRect = icons.get(player)
	if icon == null:
		return  # not playing this battle
	var rank := rank_of(player)
	icon.texture = load(ICON_FILE % [rank + 1, RANK_NAMES[rank]])
	if promoted:
		icon.scale = Vector2.ONE * promotion_pop
		icon.modulate = Color(2.0, 2.0, 2.0)  # a bright flash, fading to normal
		var pop := create_tween().set_parallel(true)
		pop.tween_property(icon, "scale", Vector2.ONE, 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(icon, "modulate", Color.WHITE, 0.8)


# An `icon_size` square icon; _process keeps it in place.
func make_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(icon_size, icon_size)
	icon.pivot_offset = icon.size / 2.0  # pop from the middle
	add_child(icon)
	return icon
