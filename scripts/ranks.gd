class_name Ranks
extends CanvasLayer
## Naval ranks: each player earns points for what they do in battle and
## rises through 13 ranks, from Landsman to Admiral of the Fleet. The rank
## is only ever shown as an icon (art/ranks/) sewn on a navy cloth patch at
## the top, beside the player's own wind sock: player 1's just left of it,
## player 2's just right. A promotion makes it pop.
##
## EARNING POINTS (see POINTS)
##   Hitting a ship (cannon or ram) 1, hitting a kraken tentacle 1,
##   picking up a bottle 2, sinking a ship 10, being the last player ship
##   afloat ("win") 10.
##   Each rank needs GROWTH times the points of the one before, starting at
##   FIRST_PROMOTION, until that reaches STEP_CAP; after that each rank needs
##   STEP_CAP more: 10, 20, 40, 80, 100 (Lieutenant), 200 ... 800.
## INSTANT PROMOTIONS
##   Beating the kraken (the last tentacle of a wave, kraken.gd; other
##   tentacles of a wave count as a sinking) or sinking the French (pirate)
##   ship moves the
##   player straight up one rank, whatever their points. So does a story's
##   "rank up player 1" line (story.gd), for finishing the story.
## Nobody goes past the top rank. Only players count: the computer's ship
## and the French ship never earn a rank.
##
## Ranks belong to the cabinet's player 1 and 2 positions (no accounts).
## Ranks last until the game is quit: restarting, rejoining, or changing the
## story or seascape keeps them.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene for the icons. The
##   game calls the static functions: boat.gd (hits, sinkings), tentacle.gd,
##   kraken.gd, bottle.gd and restart.gd (wins).

## Rank names, lowest first. Never shown; they name the icon files.
const RANK_NAMES := ["landsman", "ordinary_seaman", "able_seaman", "midshipman",
	"masters_mate", "lieutenant", "commander", "captain", "commodore",
	"rear_admiral", "vice_admiral", "admiral", "admiral_of_the_fleet"]
const TOP_RANK := 12  # index of the last name
const ICON_FILE := "res://art/ranks/rank_%02d_%s.png"
## Points for the first promotion; each one after needs GROWTH times more,
## but never more than STEP_CAP above the rank before.
const FIRST_PROMOTION := 10
const GROWTH := 2.0
const STEP_CAP := 100
## Points for each achievement.
const POINTS := {"hit": 1, "kraken hit": 1, "bottle": 2, "sink": 10, "win": 10}
# Where the wind socks are drawn (wind.gd), so the icons can sit beside them.
const WindSock := preload("res://scripts/wind.gd").WindSock

## Patch size, in pixels (a wind sock's disc is 68 across).
@export var icon_size := 56.0
## Gap between the icon and the wind sock beside it, in pixels.
@export var gap := 10.0
## How much bigger the icon starts when it pops for a promotion.
@export var promotion_pop := 1.8

# Each player's points since the game started: {player: int}. Static, so
# it outlives scene reloads; only quitting clears it.
static var points_by_player := {}

# This scene's patches: {player: Patch}.
var icons := {}


# =============================================================================
# POINTS AND RANKS (static: called from the ships, tentacles and bottles)
# =============================================================================

## Points needed for `rank` (0 = Landsman, which needs none).
static func points_for(rank: int) -> int:
	var points := 0
	for next in range(1, rank + 1):
		var doubled := roundi(FIRST_PROMOTION * pow(GROWTH, next - 1))
		# Up to the next whole STEP_CAP at most: 80 goes to 100, not 160.
		points = mini(doubled, points - points % STEP_CAP + STEP_CAP)
	return points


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


## Moves `player` (1 or 2) straight up one rank, with or without a ship
## afloat (story.gd's "rank up"). Only a seat a person is playing.
static func promote_player(tree: SceneTree, player: int) -> void:
	if GameMode.seats.get(player) != GameMode.PLAYER:
		return
	var rank := rank_of(player)
	if rank < TOP_RANK:
		set_player_points(tree, player, maxi(points_of(player), points_for(rank + 1)))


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
	set_player_points(ship.get_tree(), ship.player, points)


static func set_player_points(tree: SceneTree, player: int, points: int) -> void:
	var was := rank_of(player)
	points_by_player[player] = points
	var promoted := rank_of(player) > was
	if promoted:
		Audio.play_sfx("rank_up")
	tree.call_group("ranks", "show_rank", player, promoted)


# =============================================================================
# THE ICONS
# =============================================================================

func _ready() -> void:
	layer = 6  # over the 16-bit look (eight_bit.gd), so the icons stay sharp
	add_to_group("ranks")
	add_to_group(GameMode.PLAYERS_CHANGED)
	# Wait a frame so every ship (and the computer's captain) is set up.
	await get_tree().process_frame
	if is_inside_tree():  # not if the battle was replaced meanwhile
		_on_players_changed()


# An icon for each player sailing a ship, made the first time they do.
func _on_players_changed() -> void:
	for ship in get_tree().get_nodes_in_group("ships"):
		if is_ranked(ship) and not icons.has(ship.player):
			icons[ship.player] = make_icon()
			show_rank(ship.player, false)


# Keeps each icon beside its wind sock, which moves over for the kraken timer.
func _process(_delta: float) -> void:
	var half_icon := Vector2(icon_size, icon_size) / 2.0
	for player in icons:
		icons[player].position = icon_center(player) - half_icon


# Where `player`'s icon goes: level with the player's wind sock (wind.gd),
# player 1's just left of it and player 2's just right.
func icon_center(player: int) -> Vector2:
	var width := get_viewport().get_visible_rect().size.x
	var split := SplitScreen.is_on(get_tree())
	var view_left := 0.0
	var view_width := width
	if split:
		# Each player's sock is in their own half.
		view_width = (width - SplitScreen.DIVIDER_WIDTH) / 2.0
		if player == 2:
			view_left = width - view_width
	# The kraken of the sea this player is in (game_mode.gd's separate seas).
	var holder := GameMode.home_of(player)
	var sea: Node = holder.get_child(0) if holder and holder.get_child_count() > 0 else self
	var sock_x := view_left + WindSock.center_x(Sea.first(sea, "kraken"), view_width, player, split)
	var reach := WindSock.RADIUS + gap + icon_size / 2.0
	return Vector2(sock_x - reach if player == 1 else sock_x + reach, WindSock.CENTER_Y)


## Shows `player`'s rank icon; `promoted` makes it pop.
func show_rank(player: int, promoted: bool) -> void:
	var icon: Patch = icons.get(player)
	if icon == null:
		return  # not playing this battle
	var rank := rank_of(player)
	icon.show_icon(load(ICON_FILE % [rank + 1, RANK_NAMES[rank]]))
	if promoted:
		icon.scale = Vector2.ONE * promotion_pop
		icon.modulate = Color(2.0, 2.0, 2.0)  # a bright flash, fading to normal
		var pop := create_tween().set_parallel(true)
		pop.tween_property(icon, "scale", Vector2.ONE, 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(icon, "modulate", Color.WHITE, 0.8)


# An `icon_size` square patch; _process keeps it in place.
func make_icon() -> Patch:
	var patch := Patch.new()
	patch.size = Vector2(icon_size, icon_size)
	patch.pivot_offset = patch.size / 2.0  # pop from the middle
	add_child(patch)
	return patch


## A cloth patch: a navy badge (round top, pointed bottom) with a gold
## stitched edge and a soft shadow, with the rank icon sewn on in the middle.
class Patch extends Control:
	const CLOTH := Color(0.1, 0.16, 0.34)
	const CLOTH_EDGE := Color(0.05, 0.08, 0.18)
	const THREAD := Color(0.95, 0.78, 0.35)
	const SHADOW := Color(0, 0, 0, 0.45)
	const SHADOW_OFFSET := Vector2(2, 3)
	const STITCH_INSET := 4.0  # from the edge to the stitching, in pixels
	const STITCH_LENGTH := 3.0
	const BADGE_SHARE := 0.6  # the box the icon fits in, as a share of the patch's width

	var badge := TextureRect.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(badge)
		resized.connect(fit_badge)

	func _ready() -> void:
		fit_badge()  # its size was set before it joined the scene

	# Shows `icon` trimmed to its visible part, so every rank fills the
	# patch alike (some icon files have wide empty margins).
	func show_icon(icon: Texture2D) -> void:
		var trimmed := AtlasTexture.new()
		trimmed.atlas = icon
		trimmed.region = icon.get_image().get_used_rect()
		badge.texture = trimmed

	# The icon centred a little above the middle (the point takes the bottom).
	func fit_badge() -> void:
		var side := size.x * BADGE_SHARE
		badge.size = Vector2(side, side)
		badge.position = Vector2(size.x - side, size.y * 0.88 - side) / 2.0

	func _draw() -> void:
		var outline := shape(0.0)
		var shadow := PackedVector2Array()
		for point in outline:
			shadow.append(point + SHADOW_OFFSET)
		draw_colored_polygon(shadow, SHADOW)
		draw_colored_polygon(outline, CLOTH)
		outline.append(outline[0])
		draw_polyline(outline, CLOTH_EDGE, 2.0, true)
		var stitches := shape(STITCH_INSET)
		stitches.append(stitches[0])
		draw_dashed_line_loop(stitches)

	# The badge outline, `inset` pixels in from the patch's edge: a half
	# circle on top, straight sides, and a point at the bottom.
	func shape(inset: float) -> PackedVector2Array:
		var w := size.x - inset * 2.0
		var h := size.y - inset * 2.0
		var radius := w / 2.0
		var center := Vector2(size.x / 2.0, inset + radius)
		var points := PackedVector2Array()
		for i in 13:  # the round top, left to right
			var angle := PI + PI * i / 12.0
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
		var shoulder := inset + h * 0.62
		points.append(Vector2(size.x - inset, shoulder))
		points.append(Vector2(size.x / 2.0, inset + h))  # the point
		points.append(Vector2(inset, shoulder))
		return points

	# Gold stitching: short dashes all the way round `points`.
	func draw_dashed_line_loop(points: PackedVector2Array) -> void:
		for i in points.size() - 1:
			draw_dashed_line(points[i], points[i + 1], THREAD, 2.0, STITCH_LENGTH, false)
