extends Node2D
## Runs the waves, score, HUD and impact effects.

const ENEMY := preload("res://enemy/enemy.tscn")
const PICKUP := preload("res://pickup/pickup.tscn")
const BOSSES: Array[PackedScene] = [
	preload("res://boss/rival.tscn"),
	preload("res://boss/chef.tscn"),
	preload("res://boss/governor.tscn"),
]
const RIOT_OFFICER := preload("res://boss/riot_officer.tscn")
## The first wave with a riot officer. After it, each wave may have one.
const RIOT_WAVE := 5
const MAX_FREEZE := 0.16
## Let the last hit sink in before the menu appears under the mouse.
const GAME_OVER_DELAY := 0.8
const TOUCH_ZOOM := 1.25
## Waves fought in each room before its boss arrives.
const WAVES_PER_ROOM := 3
const FADE_TIME := 0.3
## Ordinary hits stop the action at most this often, or crowds turn into treacle.
const HIT_STOP_GAP_MSEC := 500
## How long, in real seconds, and how far the action slows when a boss falls.
const FINISH_TIME := 0.6
const FINISH_SPEED := 0.3

## Set after the first game, so that restarting goes straight back into the action.
static var skip_title := false
## Always play in the first room. For testing.
static var fixed_room := false

## Chance that a small enemy drops a power-up. Brutes always do.
@export_range(0.0, 1.0) var drop_chance := 0.14
@export_range(0.0, 1.0) var riot_chance := 0.4
@export_range(0.0, 1.0) var crate_drop_chance := 0.25

@export_group("Pillar shock wave")
@export var shock_radius := 280.0
## Speed given to anything right beside the pillar. Fades with distance.
@export var shock_speed := 950.0

@export_group("Barrel blast")
@export var blast_radius := 190.0
## Done to guards right beside the barrel. Halves by the edge of the blast.
@export var blast_damage := 100.0
## How long before a blast sets off the obstacles around it.
@export var blast_delay := 0.12

var wave := 0
var score := 0
var room := 1
var _boss: Boss
var _boss_beaten := false
var _alive := 0
var _freeze_until_msec := 0
var _slow_until_msec := 0
var _next_hit_stop_msec := 0
## Bombs and eggs in the air, so that they can be cleared along with their boss.
var _projectiles := Node2D.new()

@onready var _player: Player = $Player
@onready var _ball: Ball = $Ball
@onready var _arena: Arena = $Arena
@onready var _enemies: Node2D = $Enemies
@onready var _pickups: Node2D = $Pickups
@onready var _start: StartScreen = $Start
@onready var _fx: Fx = $Fx
@onready var _sfx: Sfx = $Sfx
@onready var _stats: Control = $HUD/Stats
@onready var _wave_label: Label = $HUD/Stats/Wave
@onready var _score_label: Label = $HUD/Stats/Score
@onready var _boss_bar: BossBar = $HUD/BossBar
@onready var _fade: ColorRect = $HUD/Fade
@onready var _message: Label = $HUD/Message
@onready var _help: Label = $HUD/Help
@onready var _touch: TouchControls = $HUD/Touch
@onready var _menu: GameMenu = $GameMenu


func _ready() -> void:
	add_child(_projectiles)
	_player.hurt.connect(_on_player_hurt)
	_player.died.connect(_on_player_died)
	_player.shocked.connect(func() -> void:
		_sfx.play(&"zap", -3.0, 0.8)
		_freeze(0.06))
	_player.launched.connect(_on_player_launched)
	_player.launch_armed.connect(func() -> void: _sfx.play(&"tick", -14.0))
	_player.spin_recovered.connect(func() -> void: _sfx.play(&"tick", -10.0, 1.5))
	_player.chain_snapped_taut.connect(func(jerk: float) -> void:
		_sfx.play(&"clink", lerpf(-15.0, -5.0, clampf(jerk / 800.0, 0.0, 1.0)), randf_range(0.9, 1.1)))
	_touch.activated.connect(_on_touch_activated)
	_touch.menu_pressed.connect(_pause)
	_menu.restart_pressed.connect(_restart)
	_ball.enemy_hit.connect(_on_enemy_hit)
	_ball.wall_hit.connect(_on_wall_hit)
	_ball.shot_blocked.connect(func() -> void: _sfx.play(&"clang", -5.0, 1.3))
	_arena.obstacle_broke.connect(_on_obstacle_broke)
	_arena.clutter_broke.connect(_on_clutter_broke)
	_arena.player = _player
	_player.arena = _arena
	_start.started.connect(_on_alarm_rung)
	if skip_title:
		_start.free()
		if not fixed_room:
			_arena.build_room(room)
		_begin()
	else:
		_stats.hide()
		WebPage.offer()
		# Clear of the chalk, but there to be smashed.
		_arena.scatter_clutter(700.0)


func _process(_delta: float) -> void:
	# The only place that sets time_scale during play. Overlapping hits extend one freeze.
	var now := Time.get_ticks_msec()
	if now < _freeze_until_msec:
		Engine.time_scale = 0.05
	else:
		Engine.time_scale = FINISH_SPEED if now < _slow_until_msec else 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## Shows controls for whichever of the keyboard and controller was used last.
func _input(event: InputEvent) -> void:
	if _touch.active or not is_instance_valid(_start):
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_start.spin_hint = "START_SPIN_PAD"
		_help.text = "HUD_HELP_PAD"
	elif event is InputEventKey or event is InputEventMouseButton:
		_start.spin_hint = "START_SPIN"
		_help.text = "HUD_HELP"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		_restart()
	elif event.is_action_pressed("soft_effects"):
		Juice.toggle_soft_effects()
	elif event.is_action_pressed("mute"):
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	elif event.is_action_pressed("toggle_fullscreen"):
		_menu.toggle_fullscreen()
	elif event.is_action_pressed("menu"):
		_pause()


func _notification(what: int) -> void:
	# The back button on Android.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_pause()


func _pause() -> void:
	if _player.health <= 0 or _menu.visible:
		return
	_freeze_until_msec = 0
	_slow_until_msec = 0
	Engine.time_scale = 1.0
	_menu.open_pause()


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


## Phones have small screens and no keys, so zoom in and drop the key list.
func _on_touch_activated() -> void:
	_help.hide()
	_menu.use_large_buttons()
	if is_instance_valid(_start):
		# The start screen needs the full view. Zoom in once the alarm rings.
		_start.spin_hint = "START_SPIN_TOUCH"
	else:
		_player.zoom_camera(TOUCH_ZOOM)


func _on_alarm_rung() -> void:
	skip_title = true
	WebPage.stop_offering()
	if _touch.active:
		_player.zoom_camera(TOUCH_ZOOM)
	_freeze(0.1)
	_player.shake(0.8)
	_fx.ring(StartScreen.BELL_POSITION, Color("ff5c5c"), AlarmBell.RADIUS, 420.0, 0.7)
	_fx.ring(StartScreen.BELL_POSITION, Color("ffd166"), AlarmBell.RADIUS, 260.0, 0.5)
	_sfx.play(&"alarm", -3.0)
	_begin()


func _begin() -> void:
	_help.hide()
	_stats.show()
	_next_wave()


func _next_wave() -> void:
	wave += 1
	_boss_beaten = false
	var is_new_room := wave > 1 and (wave - 1) % WAVES_PER_ROOM == 0 and not fixed_room
	if is_new_room:
		await _change_room()
		if _player.health <= 0:
			return
	_update_stats()
	var key := "ROOM_START" if is_new_room else "WAVE_START"
	_message.text = tr(key).format({wave = wave, room = room})
	_pop(_message, 1.4, 0.25)
	_sfx.play(&"wave", -8.0)
	await get_tree().create_timer(1.5, false).timeout
	if _player.health <= 0:
		return
	_message.text = ""
	var brutes := wave / 3
	var total := 3 + wave * 2 + brutes
	_alive = total
	var tasers := mini(wave / 2, 4)
	for i in total:
		if i < brutes:
			_spawn(Enemy.Kind.BRUTE)
		elif i < brutes + tasers:
			_spawn(Enemy.Kind.TASER)
		else:
			_spawn(Enemy.Kind.GRUNT)
	if wave == RIOT_WAVE or (wave > RIOT_WAVE and randf() < riot_chance):
		_alive += 1
		_place_heavy(RIOT_OFFICER.instantiate())


## The bosses take turns, and come back tougher once all have been beaten.
func _start_boss() -> void:
	_boss = BOSSES[(room - 1) % BOSSES.size()].instantiate()
	_boss.toughen((room - 1) / BOSSES.size())
	_message.text = tr(_boss.title_key)
	_pop(_message, 1.8, 0.4)
	_sfx.play(&"alarm", -9.0, 0.7)
	_alive = 1
	await get_tree().create_timer(1.6, false).timeout
	if _player.health <= 0:
		_boss.free()
		return
	_message.text = ""
	if _boss is Chef:
		_boss.egg_thrown.connect(_throw_egg)
	elif _boss is Governor:
		_boss.bomb_thrown.connect(_throw_bomb)
		_boss.gun_fired.connect(func(at: Vector2, direction: Vector2) -> void:
			_sfx.play(&"boom", -5.0, 1.6)
			_fx.burst(at, direction, 900.0, Color("ffd166"), 40, rad_to_deg(Governor.GUN_ANGLE)))
		_boss.guards_called.connect(func(count: int) -> void:
			for i in mini(count, 5 - _alive):
				_alive += 1
				_spawn(Enemy.Kind.GRUNT))
	_place_heavy(_boss)
	_boss_bar.track(_boss)


## For bosses and elites, which have sounds and shakes of their own.
func _place_heavy(heavy: Boss) -> void:
	heavy.called.connect(func(sound: StringName, volume_db: float, pitch: float) -> void:
		_sfx.play(sound, volume_db, pitch))
	heavy.shook.connect(_player.shake)
	if heavy is RiotOfficer:
		heavy.shield_hit.connect(func(at: Vector2) -> void:
			_sfx.play(&"clang", -3.0, 1.2)
			_fx.burst(at, heavy.global_position.direction_to(at), 350.0, Color("9fd3ff"), 12, 60.0))
	_place(heavy, 480.0)


func _throw_egg(from: Vector2, direction: Vector2) -> void:
	var egg := Egg.new()
	egg.position = from
	egg.velocity = direction * Egg.SPEED
	egg.target = _player
	egg.arena = _arena
	egg.splatted.connect(func(at: Vector2) -> void:
		_arena.splat_egg(at)
		_fx.burst(at, Vector2.UP, 160.0, Color("ffd34d"), 6, 180.0)
		_sfx.play_impact(&"thud", -16.0, 1.9))
	_projectiles.add_child(egg)


func _throw_bomb(from: Vector2, to: Vector2, delay: float) -> void:
	var limit := Arena.SIZE / 2.0 - Vector2(40, 40)
	var bomb := Bomb.new()
	bomb.from = from
	bomb.delay = delay
	bomb.reach = Governor.BOMB_REACH
	bomb.position = to.clamp(-limit, limit)
	bomb.landed.connect(_explode)
	_projectiles.add_child(bomb)


## The guards lose heart and give up along with their boss.
func _clear_guards() -> void:
	for enemy: Enemy in _enemies.get_children():
		enemy.take_hit(9999.0, Vector2.from_angle(randf() * TAU) * 400.0)


func _on_boss_killed(boss: Boss) -> void:
	_boss = null
	_boss_beaten = true
	var at := boss.global_position
	for projectile in _projectiles.get_children():
		projectile.queue_free()
	if _player.health > 0:
		_message.text = tr("BOSS_BEATEN").format({name = tr(boss.title_key)})
		_pop(_message, 1.8, 0.4)
	_player.shake(1.0)
	_freeze(MAX_FREEZE)
	_slow_until_msec = _freeze_until_msec + int(FINISH_TIME * 1000.0)
	_fx.flash(at, 260.0)
	_finish_bursts(at, boss.color, boss.radius)
	_fx.ring(at, boss.color, boss.radius, 320.0, 0.6)
	_fx.ring(at, Color("ffd166"), boss.radius, 220.0, 0.45)
	_fx.burst(at, Vector2.UP, 700.0, boss.color, 60, 180.0)
	_sfx.play(&"boom", -3.0, 0.8)
	_drop_pickup(at + Vector2(-40, 0))
	_drop_pickup(at + Vector2(40, 0))
	_clear_guards.call_deferred()


## A few more bangs as a boss goes down.
func _finish_bursts(at: Vector2, color: Color, spread: float) -> void:
	for i in 3:
		await get_tree().create_timer(0.16, false, false, true).timeout
		var spot := at + Vector2.from_angle(randf() * TAU) * spread
		_fx.burst(spot, Vector2.UP, 600.0, color if i % 2 else Color("ffd166"), 26, 180.0)
		_fx.ring(spot, Color("ffd166"), 10.0, 130.0, 0.35)
		_player.shake(0.6)
		_sfx.play(&"boom", -9.0, 1.2 + 0.15 * i)


## Fades out, then brings the player into the middle of a new room.
func _change_room() -> void:
	# Let the last kill sink in first.
	await get_tree().create_timer(1.5, false).timeout
	if _player.health <= 0:
		return
	await create_tween().tween_property(_fade, "color:a", 1.0, FADE_TIME).finished
	if _player.health <= 0:
		_fade.color.a = 0.0
		return
	room += 1
	for pickup: Pickup in _pickups.get_children():
		# Nothing useful gets left behind, and nothing useless comes along.
		pickup.collect()
		pickup.queue_free()
	_player.teleport(Vector2.ZERO)
	_ball.teleport(Vector2(120, 0))
	_arena.build_room(room)
	create_tween().tween_property(_fade, "color:a", 0.0, FADE_TIME)


func _spawn(kind: Enemy.Kind) -> void:
	var enemy: Enemy = ENEMY.instantiate()
	enemy.setup(kind)
	enemy.taser_aimed.connect(func() -> void: _sfx.play(&"charge", -14.0))
	enemy.taser_fired.connect(func(from: Vector2, to: Vector2) -> void:
		_fx.bolt(from, to)
		_fx.burst(to, to.direction_to(from), 260.0, Color("7df9ff"), 8, 60.0)
		_sfx.play(&"zap", -12.0))
	_place(enemy, 550.0)


func _place(enemy: Enemy, min_distance: float) -> void:
	enemy.target = _player
	enemy.arena = _arena
	enemy.position = _arena.random_spawn(_player.position, min_distance)
	enemy.killed.connect(_on_enemy_killed)
	_enemies.add_child(enemy)
	_fx.ring(enemy.position, enemy.color, enemy.radius * 3.0, enemy.radius, Enemy.APPEAR_TIME)


func _on_enemy_hit(enemy: Enemy, impact: Vector2) -> void:
	var strength := Juice.strength(impact.length())
	var heading := impact.normalized()
	_player.shake(0.3 + 0.35 * strength)
	_player.kick(heading * (3.0 + 9.0 * strength))
	_fx.burst(enemy.global_position, heading, impact.length(), enemy.color, 10)
	_sfx.play_impact(&"thud", lerpf(-12.0, -2.0, strength), lerpf(1.15, 0.8, strength))
	var now := Time.get_ticks_msec()
	if strength >= 0.3 and now >= _next_hit_stop_msec:
		_next_hit_stop_msec = now + HIT_STOP_GAP_MSEC
		_freeze(0.02 + 0.05 * strength)


func _on_enemy_killed(enemy: Enemy) -> void:
	score += enemy.score
	_alive -= 1
	var at := enemy.global_position
	var impact := enemy.last_impact
	_fx.burst(at, impact.normalized(), impact.length(), enemy.color, 24, 60.0)
	_fx.corpse(at, impact * 0.6, enemy.get_texture(), enemy.radius * Enemy.DRAW_SCALE)
	_arena.add_splat(at, impact.normalized(), enemy.color, enemy.radius)
	_sfx.play(&"crunch", -4.0, 0.7 if enemy.kind == Enemy.Kind.BRUTE else 1.0)
	_extend_freeze(0.06 if enemy.kind == Enemy.Kind.BRUTE else 0.03)
	if enemy.kind == Enemy.Kind.BRUTE:
		_fx.ring(at, enemy.color, enemy.radius, 90.0, 0.25)
		_player.shake(0.85)
	if enemy == _boss:
		_on_boss_killed(_boss)
	elif enemy is Boss or enemy.kind == Enemy.Kind.BRUTE or randf() < drop_chance:
		_drop_pickup(at)
	_update_stats()
	_pop(_score_label, 1.25, 0.15)
	if _alive == 0 and _player.health > 0:
		if wave % WAVES_PER_ROOM == 0 and not _boss_beaten:
			_start_boss()
		else:
			_next_wave()


## Drops either power-up at random, but never health when there is none to restore.
func _drop_pickup(at: Vector2) -> void:
	var pickup: Pickup = PICKUP.instantiate()
	pickup.kind = Pickup.Kind.STAMINA
	if _player.can_use(Pickup.Kind.HEALTH) and randf() < 0.5:
		pickup.kind = Pickup.Kind.HEALTH
	pickup.target = _player
	pickup.position = at
	pickup.collected.connect(_on_pickup_collected)
	_pickups.add_child(pickup)


func _on_pickup_collected(pickup: Pickup) -> void:
	var color := Pickup.COLORS[pickup.kind]
	_fx.ring(pickup.global_position, color, 15.0, 80.0, 0.35)
	_fx.burst(pickup.global_position, Vector2.UP, 250.0, color, 14, 180.0)
	_sfx.play(&"pickup", -7.0, 1.0 if pickup.kind == Pickup.Kind.HEALTH else 1.25)


func _on_wall_hit(at: Vector2, normal: Vector2, force: float) -> void:
	var strength := Juice.strength(force)
	_player.shake(0.15 + 0.25 * strength)
	_fx.burst(at, normal, force * 0.5, Color("a9afc0"), 8, 60.0)
	_sfx.play_impact(&"clang", lerpf(-18.0, -6.0, strength), lerpf(1.1, 0.85, strength))


func _on_obstacle_broke(obstacle: Obstacle) -> void:
	match obstacle.kind:
		Obstacle.Kind.PILLAR:
			_release_shock_wave(obstacle.position, obstacle.radius)
		Obstacle.Kind.CRATE:
			_player.shake(0.3)
			_fx.burst(obstacle.position, Vector2.UP, 380.0, Color("b07a45"), 22, 180.0)
			_sfx.play(&"crumble", -9.0, 1.7)
			if randf() < crate_drop_chance:
				_drop_pickup(obstacle.position)
		Obstacle.Kind.BARREL:
			_explode(obstacle.position)


func _release_shock_wave(at: Vector2, radius: float) -> void:
	_player.shake(1.0)
	_freeze(0.12)
	_fx.ring(at, Color("ffd166"), radius, shock_radius, 0.45)
	_fx.ring(at, Color.WHITE, radius * 0.5, shock_radius * 0.8, 0.35)
	_fx.burst(at, Vector2.UP, 520.0, Color("6f7598"), 45, 180.0)
	_sfx.play(&"crumble", -1.0)
	_player.push(_shock_from(_player.global_position, at))
	_arena.push_clutter(_shock_from.bind(at))
	for enemy: Enemy in _enemies.get_children():
		enemy.push(_shock_from(enemy.global_position, at))


## Small and frequent, so it barely shakes the camera and never stops the action.
func _on_clutter_broke(clutter: Clutter) -> void:
	var color := Clutter.COLORS[clutter.kind]
	_player.shake(0.12)
	_fx.burst(clutter.global_position, clutter.linear_velocity.normalized(), 320.0, color, 12, 90.0)
	if clutter.kind == Clutter.Kind.BUCKET:
		_sfx.play_impact(&"clang", -14.0, 1.8)
	else:
		_sfx.play_impact(&"crumble", -13.0, 2.3 if clutter.kind == Clutter.Kind.POT else 1.7)


## Hurts guards and the player alike, and sets off anything close by.
func _explode(at: Vector2, reach := blast_radius) -> void:
	_player.shake(1.0)
	_freeze(0.08)
	_fx.flash(at, reach * 0.6)
	_fx.ring(at, Color("ffd166"), 20.0, reach, 0.35)
	_fx.ring(at, Color("ff5c2e"), 10.0, reach * 0.8, 0.45)
	_fx.burst(at, Vector2.UP, 620.0, Color("ff8c42"), 50, 180.0)
	_fx.burst(at, Vector2.UP, 300.0, Color("4a4a55"), 30, 180.0)
	_sfx.play(&"boom", -1.0)
	if at.distance_to(_player.global_position) < reach:
		_player.take_hit(at)
	for enemy: Enemy in _enemies.get_children():
		var distance := at.distance_to(enemy.global_position)
		if distance < reach:
			var fade := lerpf(1.0, 0.5, distance / reach)
			enemy.take_hit(blast_damage * fade, at.direction_to(enemy.global_position) * 900.0 * fade)
	_arena.push_clutter(_shock_from.bind(at))
	await get_tree().create_timer(blast_delay, false).timeout
	_arena.damage_near(at, reach * 0.8, 1.0)


## The velocity a shock wave gives to something at a point. Zero out of range.
func _shock_from(at: Vector2, center: Vector2) -> Vector2:
	var distance := center.distance_to(at)
	if distance > shock_radius:
		return Vector2.ZERO
	return center.direction_to(at) * shock_speed * lerpf(1.0, 0.4, distance / shock_radius)


func _on_player_launched(heading: Vector2) -> void:
	# All on the ball, since it is the ball that does the pulling.
	_player.kick(heading * 14.0)
	_fx.ring(_ball.global_position, Color("ffd166"), Ball.RADIUS, 85.0, 0.3)
	_fx.burst(_ball.global_position, -heading, 400.0, Color("ff8c42"), 16, 40.0)
	_sfx.play(&"launch", -4.0)


func _on_player_hurt() -> void:
	_sfx.play(&"hurt", -5.0)
	_freeze(0.08)


func _on_player_died() -> void:
	_message.text = ""
	var at := _player.global_position
	_player.shake(1.0)
	_freeze(MAX_FREEZE)
	_fx.ring(at, Color("ef476f"), Player.RADIUS, 200.0, 0.5)
	_fx.burst(at, Vector2.UP, 560.0, Color("7fe3f0"), 26, 180.0)
	_fx.burst(at, Vector2.UP, 380.0, Color("f4f4f8"), 18, 180.0)
	await get_tree().create_timer(GAME_OVER_DELAY, true, false, true).timeout
	_menu.open_game_over(wave, score)


func _update_stats() -> void:
	_wave_label.text = tr("HUD_WAVE").format({wave = wave})
	_score_label.text = str(score)


## Holds the action still for an instant so that hits feel heavy.
func _freeze(seconds: float) -> void:
	_freeze_until_msec = maxi(_freeze_until_msec, Time.get_ticks_msec() + int(seconds * 1000.0))


func _extend_freeze(seconds: float) -> void:
	var now := Time.get_ticks_msec()
	_freeze_until_msec = mini(maxi(_freeze_until_msec, now) + int(seconds * 1000.0), now + int(MAX_FREEZE * 1000.0))


## Makes a label jump in size and settle back.
func _pop(label: Label, from: float, duration: float) -> void:
	# Grow from the edge the text is aligned to, so that it stays on screen.
	var centred := label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
	label.pivot_offset = label.size * Vector2(0.5 if centred else 0.0, 0.5)
	label.scale = Vector2.ONE * from
	var tween := label.create_tween().set_ignore_time_scale()
	tween.tween_property(label, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
