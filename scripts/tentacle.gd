extends Node3D
## One kraken tentacle: it rises out of the sea, feels around, and goes back
## under. The Kraken node (kraken.gd) decides when and where it appears.
##
## WHAT IT DOES
##   1. Rises out of the water with a splash and pokes up (Poke animation).
##   2. Feels around for `stay_time` seconds: sways (Idle animation) and
##      creeps slowly toward the nearest ship, turning to face it.
##   3. Then one of three things:
##        Touches a ship -> strikes it (Attack animation): the ship takes
##                          `grab_damage` hits. Then it sinks back under,
##                          unless it's been hit (see FIGHTING BACK).
##        Beaten         -> it has `max_hp` (10). A cannonball takes 1, a
##                          ship ramming it takes `ram_damage` (2). At 0
##                          it's destroyed in a big splash, and (if the
##                          Kraken's "Slayer Sails" is on) the ship that
##                          dealt the last blow gets red sails (turn_red()
##                          in boat.gd), the mark of a kraken slayer.
##        Neither        -> when stay_time runs out, it sinks back under.
##   Either way it sends `gone`, so the Kraken can start its next countdown.
##
## RAMMING IT
##   A ship sailing into the tentacle at `ram_min_speed` (1) or faster rams
##   it. Slower than that, or the tentacle creeping into a ship that's
##   sitting still, is just a touch. Ramming doesn't protect the ship: the
##   tentacle strikes back at whatever touches it.
##
## FIGHTING BACK
##   Once it's hit (by a cannonball or a ram), the tentacle is angry:
##     * It goes after the LAST ship that hit it, at `chase_speed`, instead
##       of creeping toward the nearest one. Hit it with the other ship and
##       it turns on that one.
##     * It no longer gives up when stay_time runs out.
##     * While it's touching a ship it strikes every `attack_interval`
##       seconds (2), counted from the start of one strike to the next.
##   It keeps this up until one of its strikes sinks a ship (then it sinks
##   back under, satisfied) or it's beaten. (Switching the kraken off in the
##   debug panel still sends it back under.)
##
## The model ("Tentacle" by Quaternius, CC0) is rigged and comes with its
## own animations; this script only picks which one plays.

## Sent once, when the tentacle is finished: destroyed, or back under water.
signal gone

## Hit points. A cannonball takes 1; a ram takes ram_damage.
@export var max_hp := 10
## Hit points a ship takes off it by ramming it.
@export var ram_damage := 2
## A ship must be sailing into it at least this fast (units per second) for
## a touch to count as a ram. Top sailing speed is about 4.
@export var ram_min_speed := 1.0
## Seconds it spends feeling around before it gives up and sinks (unless
## it's been hit).
@export var stay_time := 12.0
## How fast it creeps toward the nearest ship, in units per second.
@export var creep_speed := 0.6
## Once angry: how fast it goes after the last ship that hit it.
@export var chase_speed := 1.2
## Hits a ship takes when the tentacle strikes it.
@export var grab_damage := 1
## Once angry: seconds from the start of one strike to the start of the
## next, while it's touching a ship.
@export var attack_interval := 2.0

# How far below the water it hides, and how long rising and sinking take.
const HIDE_DEPTH := 7.0
const RISE_TIME := 1.5
const SINK_TIME := 1.5
# Destroyed: how quickly it drops away.
const DESTROYED_SINK_TIME := 0.7
# Splash sizes (see splash.gd): rising/sinking, a cannonball hit, destroyed.
const SPLASH_SMALL := 1.0
const SPLASH_HIT := 0.4
const SPLASH_BIG := 1.5
# How quickly it turns to face the ship it's going after (radians/s).
const TURN_SPEED := 1.0
# While creeping, it checks this far ahead for open water before moving.
const LOOK_AHEAD := 1.0
# Its animations' names in the model all end like this.
const ANIM_IDLE := "Tentacle_Idle"
const ANIM_POKE := "Tentacle_Poke"
const ANIM_ATTACK := "Tentacle_Attack|"  # the "|" skips Tentacle_Attack2

## The WaterVolume, for splashes and rings. Set by kraken.gd.
var water: Area3D
## Whether the ship that finishes it off gets red sails. Set by kraken.gd
## (its "Slayer Sails" setting, the debug panel's "Kraken slayer" switch).
var slayer_sails := false

var hp := 0
# What it's doing: "rising", "feeling" (creeping toward a ship), "striking"
# (playing its attack) or "leaving" (sinking back or destroyed).
var state := "rising"
# Seconds spent feeling around so far (it gives up at stay_time, unless angry).
var time_up := 0.0
# True once it's been hit: it stays and fights (see FIGHTING BACK above).
var angry := false
# The last ship to hit it (by cannonball or ram): the one it goes after.
var last_attacker: Node3D = null
# Seconds until it can strike again (counts down from attack_interval).
var rest_timer := 0.0

@onready var model: Node3D = $Model
@onready var animations: AnimationPlayer = $Model/AnimationPlayer
@onready var hitbox: Area3D = $Hitbox


func _ready() -> void:
	hp = max_hp
	hitbox.body_entered.connect(_on_body_entered)
	hitbox.area_entered.connect(_on_area_entered)  # a ship's hitbox touching it
	# Start hidden under the water, then rise.
	var surface := global_position
	global_position = surface + Vector3.DOWN * HIDE_DEPTH
	splash(surface, SPLASH_SMALL)
	play(ANIM_POKE)
	var rise := create_tween()
	rise.tween_property(self, "global_position", surface, RISE_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_callback(func():
		start_feeling())


func _physics_process(delta: float) -> void:
	# The time between strikes counts down during the strike itself too, so
	# strikes are attack_interval apart from start to start.
	if rest_timer > 0.0:
		rest_timer -= delta
		if rest_timer <= 0.0 and state == "feeling":
			strike_anything_touching()  # ready again: a ship still touching gets it
	if state != "feeling":
		return
	time_up += delta
	if time_up >= stay_time and not angry:
		sink_back()  # didn't touch anything and nobody hit it: give up
		return
	creep_toward(target_ship(), delta)


# Back to swaying and creeping toward the ships.
func start_feeling() -> void:
	state = "feeling"
	play(ANIM_IDLE, true)
	# A ship that was already touching it (as it rose, say) counts too.
	strike_anything_touching()


# Strikes the first ship found touching it (if any).
func strike_anything_touching() -> void:
	for area in hitbox.get_overlapping_areas():
		var ship := area.get_parent()
		if ship.is_in_group("ships"):
			strike(ship)
			return


# The ship it's going after: the last one that hit it, if it's still
# afloat; otherwise the nearest.
func target_ship() -> Node3D:
	if angry and is_instance_valid(last_attacker) and not last_attacker.sinking:
		return last_attacker
	return nearest_ship()


# Moves a little toward `target` and turns to face it, but only through deep
# water (never onto the island or a rock). Creeps until angry, then chases.
func creep_toward(target: Node3D, delta: float) -> void:
	if target == null:
		return
	var to_ship := target.global_position - global_position
	to_ship.y = 0.0
	if to_ship.length() < 0.01:
		return
	var heading := to_ship.normalized()
	var speed := chase_speed if angry else creep_speed
	if Sea.is_open_water(self, global_position + heading * LOOK_AHEAD):
		global_position += heading * speed * delta
	# Turn the tentacle to face the ship, gradually.
	var want := atan2(to_ship.x, to_ship.z)
	rotation.y = rotate_toward(rotation.y, want, TURN_SPEED * delta)


# The closest ship that isn't already sinking, or null if there's none.
func nearest_ship() -> Node3D:
	var best: Node3D = null
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.sinking:
			continue
		if best == null or ship.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
			best = ship
	return best


# A cannonball flew into the tentacle: 1 point of damage.
func _on_body_entered(body: Node3D) -> void:
	if state == "leaving" or not body.has_meta("shooter"):
		return
	var where := body.global_position
	body.queue_free()  # the ball is spent
	take_damage(1, body.get_meta("shooter"), where)


# A ship's hitbox touched the tentacle: a ram if the ship was sailing into
# it fast enough, then the tentacle strikes back.
func _on_area_entered(area: Area3D) -> void:
	var ship := area.get_parent()
	if not ship.is_in_group("ships") or ship.sinking or state == "leaving":
		return
	if is_ram(ship):
		take_damage(ram_damage, ship, ship.global_position + Vector3.UP)
	strike(ship)


# True if `ship` is sailing into the tentacle at ram_min_speed or faster.
func is_ram(ship: Node3D) -> bool:
	var toward_me := global_position - ship.global_position
	toward_me.y = 0.0
	if toward_me.length() < 0.001:
		return false
	return ship.velocity.dot(toward_me.normalized()) >= ram_min_speed


# Loses `amount` hit points to `attacker` (a ship), with a splash at `where`.
# It gets angry and goes after that ship; at 0 it's beaten.
func take_damage(amount: int, attacker: Node3D, where: Vector3) -> void:
	hp = maxi(hp - amount, 0)
	angry = true
	last_attacker = attacker
	splash(where, SPLASH_HIT * amount)
	flinch()
	if hp <= 0:
		destroy(attacker)


# Strikes `ship` (Attack animation): it takes grab_damage hits. Only while
# feeling around and not waiting between strikes. Afterwards:
#   not angry          -> back under (one blow and done)
#   angry, ship sank   -> back under (it got what it came for)
#   angry, ship afloat -> carries on fighting
func strike(ship: Node3D) -> void:
	if state != "feeling" or rest_timer > 0.0 or ship.sinking:
		return
	state = "striking"
	rest_timer = attack_interval
	play(ANIM_ATTACK)
	Audio.play_sfx("whip")
	for i in grab_damage:
		ship.take_hit(ship.global_position + Vector3.UP, self)
	await animations.animation_finished
	if state != "striking":
		return  # beaten or sent under while it was striking
	if angry and not ship.sinking:
		start_feeling()
	else:
		sink_back()


# Slides back under the water.
func sink_back() -> void:
	state = "leaving"
	splash(Vector3(global_position.x, 0.0, global_position.z), SPLASH_SMALL)
	var sink := create_tween()
	sink.tween_property(self, "global_position:y", global_position.y - HIDE_DEPTH, SINK_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sink.tween_callback(finish)


# Out of hit points: a big splash and it drops away. The ship that dealt the
# last blow (`slayer`) gets red sails, if that reward is switched on.
func destroy(slayer: Node3D) -> void:
	Audio.play_sfx("kraken_death")
	Audio.play_sfx("slayer")
	state = "leaving"
	if slayer_sails and is_instance_valid(slayer) and slayer.has_method("turn_red"):
		slayer.turn_red()
	var surface := Vector3(global_position.x, 0.0, global_position.z)
	splash(surface, SPLASH_BIG)
	splash(surface + Vector3(0.8, 0.0, 0.4), SPLASH_SMALL)
	splash(surface + Vector3(-0.6, 0.0, -0.7), SPLASH_SMALL)
	var drop := create_tween().set_parallel(true)
	drop.tween_property(self, "global_position:y", global_position.y - HIDE_DEPTH, DESTROYED_SINK_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(model, "rotation:z", deg_to_rad(40.0), DESTROYED_SINK_TIME)  # keels over
	drop.chain().tween_callback(finish)


# Done: tell the Kraken, then remove the tentacle.
func finish() -> void:
	gone.emit()
	queue_free()


# A quick squash when hit, so you can see the shot landed.
func flinch() -> void:
	var size := model.scale
	var tween := create_tween()
	tween.tween_property(model, "scale", size * Vector3(1.15, 0.9, 1.15), 0.06)
	tween.tween_property(model, "scale", size, 0.15)


# Plays one of the model's animations, found by the end of its name.
func play(short_name: String, looping := false) -> void:
	for anim_name in animations.get_animation_list():
		if short_name in anim_name:
			if looping:
				animations.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
			animations.play(anim_name)
			return


# A splash and ring on the water at `where` (same effect as cannonballs).
func splash(where: Vector3, size: float) -> void:
	if water == null:
		return
	var effect = water.splash_scene.instantiate()
	get_tree().current_scene.add_child(effect)
	effect.global_position = Vector3(where.x, water.water_height, where.z)
	effect.setup(size)
	water.add_impact(Vector3(where.x, water.water_height, where.z), size)
