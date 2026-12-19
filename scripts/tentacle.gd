extends Node3D
## One kraken tentacle: rises, feels around, and goes back under.
## kraken.gd spawns it and sets `water`; tweak it in scenes/tentacle.tscn.
##
## WHAT IT DOES
##   Rises (Poke animation), then sways (Idle) and creeps toward the nearest
##   ship for "Stay Time" seconds. A ship touching it is struck (Attack) for
##   "Grab Damage" hits, then it sinks back; touching nothing, it gives up and
##   sinks back. Cannonballs take 1 hit point, rams ("Ram Min Speed" or
##   faster) take "Ram Damage"; at 0 it's destroyed. Either way it sends
##   `gone`.
##
## FIGHTING BACK
##   Once hit it's angry: it chases the last ship that hit it at "Chase
##   Speed", no longer gives up, and strikes every "Attack Interval" seconds
##   while touching a ship, until a strike sinks a ship or it's beaten.
##
## The model ("Tentacle" by Quaternius, CC0) brings its own animations.

## Sent when it's beaten, with the ship that landed the last blow (kraken.gd
## gives the red sails and the promotion or points).
signal beaten(slayer: Node3D)
## Sent once, when the tentacle is finished: destroyed, or back under water.
signal gone

## Hit points.
@export var max_hp := 10
## Hit points a ship takes off it by ramming it.
@export var ram_damage := 2
## Speed into it (units/s) for a touch to count as a ram. Top sailing speed is about 4.
@export var ram_min_speed := 1.0
## Seconds it feels around before giving up and sinking (unless it's been hit).
@export var stay_time := 12.0
## How fast it creeps toward the nearest ship (units/s).
@export var creep_speed := 0.6
## Once angry: how fast it goes after the last ship that hit it.
@export var chase_speed := 1.2
## Hits a ship takes when the tentacle strikes it.
@export var grab_damage := 1
## Once angry: seconds from the start of one strike to the next while touching a ship.
@export var attack_interval := 2.0

# How far below the water it hides, and how long rising and sinking take.
const HIDE_DEPTH := 7.0
const RISE_TIME := 1.5
const SINK_TIME := 1.5
const DESTROYED_SINK_TIME := 0.7
# Splash sizes (see splash.gd): rising/sinking, a cannonball hit, destroyed.
const SPLASH_SMALL := 1.0
const SPLASH_HIT := 0.4
const SPLASH_BIG := 1.5
# How quickly it turns to face the ship it's going after (radians/s).
const TURN_SPEED := 1.0
# While creeping, it checks this far ahead for open water before moving.
const LOOK_AHEAD := 1.0
# Animation names are matched by substring (see play()).
const ANIM_IDLE := "Tentacle_Idle"
const ANIM_POKE := "Tentacle_Poke"
const ANIM_ATTACK := "Tentacle_Attack|"  # the "|" skips Tentacle_Attack2

## The WaterVolume, for splashes and rings. Set by kraken.gd.
var water: Area3D

var hp := 0
# What it's doing: "rising", "feeling" (creeping toward a ship), "striking"
# (playing its attack) or "leaving" (sinking back or destroyed).
var state := "rising"
# Seconds spent feeling around so far.
var time_up := 0.0
# True once it's been hit: it stays and fights (see FIGHTING BACK above).
var angry := false
# The last ship to hit it (by cannonball or ram): the one it goes after.
var last_attacker: Node3D = null
# The tween lifting it out of the water as it appears.
var rise: Tween
# Seconds until it can strike again (counts down from attack_interval).
var rest_timer := 0.0

# The squash in progress (see flinch).
var flinch_tween: Tween

@onready var model: Node3D = $Model
@onready var rest_scale: Vector3 = model.scale  # the model's normal size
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
	rise = create_tween()
	rise.tween_property(self, "global_position", surface, RISE_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_callback(start_feeling)


func _physics_process(delta: float) -> void:
	# Counts down during the strike too, so strikes are attack_interval apart
	# from start to start.
	if rest_timer > 0.0:
		rest_timer -= delta
		if rest_timer <= 0.0 and state == "feeling":
			strike_anything_touching()  # ready again: hit a ship still touching
	if state != "feeling":
		return
	time_up += delta
	if time_up >= stay_time and not angry:
		sink_back()  # didn't touch anything and nobody hit it: give up
		return
	creep_toward(target_ship(), delta)


# Back to swaying and creeping toward the ships.
func start_feeling() -> void:
	if state == "leaving":
		return  # beaten or sent back down while rising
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


# Moves toward `target` (only through open water) and turns to face it.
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
	var want := atan2(to_ship.x, to_ship.z)
	rotation.y = rotate_toward(rotation.y, want, TURN_SPEED * delta)


# The closest ship that isn't sinking, or null.
func nearest_ship() -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for ship in Sea.nodes(self, "ships"):
		if ship.sinking:
			continue
		var distance := global_position.distance_to(ship.global_position)
		if distance < best_distance:
			best = ship
			best_distance = distance
	return best


# A cannonball hit it: 1 point of damage.
func _on_body_entered(body: Node3D) -> void:
	if state == "leaving" or not body.has_meta("shooter"):
		return
	var where := body.global_position
	body.queue_free()  # the ball is spent
	var shooter = body.get_meta("shooter")  # untyped: its ship may be gone
	take_damage(1, shooter if is_instance_valid(shooter) else null, where)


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
	if state == "leaving":
		return  # already beaten (two balls in one moment) or going under
	hp = maxi(hp - amount, 0)
	angry = true
	last_attacker = attacker
	splash(where, SPLASH_HIT * amount)
	flinch()
	Ranks.award(attacker, "kraken hit")
	if hp <= 0:
		destroy(attacker)


# Strikes `ship` for grab_damage hits, if feeling around and rested. Then
# sinks back, unless it's angry and the ship is still afloat.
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
	if angry and is_instance_valid(ship) and not ship.sinking:
		start_feeling()
	else:
		sink_back()


# Slides back under the water.
func sink_back() -> void:
	if state == "leaving":
		return  # already on its way down
	state = "leaving"
	stop_rising()
	splash(Vector3(global_position.x, 0.0, global_position.z), SPLASH_SMALL)
	var sink := create_tween()
	sink.tween_property(self, "global_position:y", global_position.y - HIDE_DEPTH, SINK_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sink.tween_callback(finish)


# Out of hit points: a big splash and it drops away. `beaten` tells the
# kraken which ship (`slayer`) dealt the last blow.
func destroy(slayer: Node3D) -> void:
	Audio.play_sfx("kraken_death")
	Audio.play_sfx("slayer")
	state = "leaving"
	stop_rising()
	beaten.emit(slayer)
	var surface := Vector3(global_position.x, 0.0, global_position.z)
	splash(surface, SPLASH_BIG)
	splash(surface + Vector3(0.8, 0.0, 0.4), SPLASH_SMALL)
	splash(surface + Vector3(-0.6, 0.0, -0.7), SPLASH_SMALL)
	var drop := create_tween().set_parallel(true)
	drop.tween_property(self, "global_position:y", global_position.y - HIDE_DEPTH, DESTROYED_SINK_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(model, "rotation:z", deg_to_rad(40.0), DESTROYED_SINK_TIME)  # keels over
	drop.chain().tween_callback(finish)


# Stops the rise out of the water, so it can't fight the way down.
func stop_rising() -> void:
	if rise and rise.is_valid():
		rise.kill()


# Done: tell the kraken, then remove the tentacle.
func finish() -> void:
	gone.emit()
	queue_free()


# A quick squash when hit. Always from and back to the resting size, so a
# broadside can't leave it stuck mid-squash.
func flinch() -> void:
	if flinch_tween:
		flinch_tween.kill()
	flinch_tween = create_tween()
	flinch_tween.tween_property(model, "scale", rest_scale * Vector3(1.15, 0.9, 1.15), 0.06)
	flinch_tween.tween_property(model, "scale", rest_scale, 0.15)


# Plays the first of the model's animations whose name contains `short_name`.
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
	var spot := Vector3(where.x, water.water_height, where.z)
	var effect = water.splash_scene.instantiate()
	Sea.scene_of(self).add_child(effect)
	effect.global_position = spot
	effect.setup(size)
	water.add_impact(spot, size)
