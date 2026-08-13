extends Node2D

const EnemyScene := preload("res://scripts/enemy.gd")
const ProjectileScene := preload("res://scripts/projectile.gd")
const ContentPackageLoader := preload("res://scripts/content_package.gd")
const AccountLoginScreenScene := preload("res://scripts/account_login_screen.gd")
const CONTENT_PACKAGE_PATH := "res://content/packages/phase_0_combat.json"
const RUNTIME_SIMULATION_COMPATIBILITY := "phase_0.combat.v1"

@onready var player = $Player
@onready var enemies = $Enemies
@onready var hud = $Hud

var right_click_held := false
var right_click_point := Vector2.ZERO
var repeat_interval := 0.18
var repeat_remaining := 0.0
var defeated_count := 0
var active_package: Dictionary
var skills_by_id := {}
var monsters_by_id := {}
var active_map: Dictionary

func _ready() -> void:
	var admission = ContentPackageLoader.admit_from_file(CONTENT_PACKAGE_PATH, RUNTIME_SIMULATION_COMPATIBILITY)
	if not admission.accepted:
		push_error("Map admission rejected: %s" % admission.reason)
		get_tree().quit(1)
		return
	active_package = admission.authoritative.package
	for skill_definition in active_package.definitions.skills:
		skills_by_id[skill_definition.id] = skill_definition
	for monster_definition in active_package.definitions.monsters:
		monsters_by_id[monster_definition.id] = monster_definition
	player.configure(active_package.definitions.classes[0], skills_by_id)
	active_map = active_package.definitions.maps[0]
	player.basic_attack_landed.connect(func(_target): hud.show_status("Basic Attack engaged — continuing until another action is selected."))
	player.homing_skill_fired.connect(_spawn_homing_projectile)
	player.falling_star_landed.connect(_land_falling_star)
	player.manual_override.connect(func(): hud.show_status("Manual WASD override cancelled assisted movement or hard cast."))
	player.action_rejected.connect(hud.show_status)
	hud.show_status("Sign in to enter %s." % admission.display.package_id)
	var account_login_screen = AccountLoginScreenScene.new()
	account_login_screen.character_selected.connect(_on_character_selected)
	add_child(account_login_screen)

func _on_character_selected(_account_id: String, _character_id: String) -> void:
	_spawn_dense_pack()
	hud.show_status("Character admitted to %s." % active_map.display_name)

func _process(delta: float) -> void:
	if not right_click_held:
		return
	repeat_remaining -= delta
	if repeat_remaining <= 0.0:
		_repeat_selected_active_skill()
		repeat_remaining = repeat_interval

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		if event.keycode == KEY_1:
			player.select_active_skill(0)
			hud.show_status("Arcane Lance selected.")
		elif event.keycode == KEY_2:
			player.select_active_skill(1)
			hud.show_status("Falling Star selected.")
		elif event.keycode == KEY_ESCAPE:
			player.cancel_action()
			hud.show_status("Current action cancelled; target selection preserved.")
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed():
			var target = _enemy_at(get_global_mouse_position())
			player.request_basic_attack(target)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			right_click_held = event.is_pressed()
			right_click_point = get_global_mouse_position()
			if right_click_held:
				_repeat_selected_active_skill()
				repeat_remaining = repeat_interval
	if event is InputEventMouseMotion:
		right_click_point = get_global_mouse_position()

func _repeat_selected_active_skill() -> void:
	player.request_selected_active_skill(_enemy_at(right_click_point), right_click_point)

func _spawn_dense_pack() -> void:
	var monster_definition: Dictionary = monsters_by_id[active_map.monster_ids[0]]
	for point in [Vector2(700, 230), Vector2(770, 205), Vector2(840, 242), Vector2(730, 300), Vector2(805, 320), Vector2(885, 303), Vector2(760, 375), Vector2(850, 390), Vector2(930, 365), Vector2(690, 430)]:
		var enemy := EnemyScene.new()
		enemy.configure(monster_definition)
		enemy.position = point
		enemy.defeated.connect(_on_enemy_defeated)
		enemies.add_child(enemy)

func _enemy_at(point: Vector2):
	var closest
	var closest_distance := INF
	for enemy in enemies.get_children():
		if is_instance_valid(enemy):
			var distance = enemy.global_position.distance_to(point)
			if distance <= 28.0 and distance < closest_distance:
				closest = enemy
				closest_distance = distance
	return closest

func _spawn_homing_projectile(target) -> void:
	var projectile := ProjectileScene.new()
	projectile.global_position = player.global_position
	projectile.target = target
	projectile.damage = player.targeted_active_skill_definition.damage
	add_child(projectile)
	hud.show_status("Arcane Lance fired at its original target.")

func _land_falling_star(point: Vector2) -> void:
	for enemy in enemies.get_children():
		if is_instance_valid(enemy) and enemy.global_position.distance_to(point) <= player.ground_active_skill_definition.radius:
			enemy.take_damage(player.ground_active_skill_definition.damage)
	hud.show_status("Falling Star landed at its locked point.")

func _on_enemy_defeated(_enemy) -> void:
	defeated_count += 1
	if defeated_count == 10:
		hud.show_status("Dense pack cleared. The next pack slice will build on this real project.")
