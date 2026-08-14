class_name CombatPlayer
extends CharacterBody2D

signal basic_attack_landed(target)
signal homing_skill_fired(target)
signal falling_star_landed(point: Vector2)
signal action_rejected(reason: String)
signal manual_override

const SPEED := 300.0
const APPROACH_SPEED := 235.0
const ARENA_RECT := Rect2(48, 96, 1184, 576)

enum ActiveSkill { HOMING, FALLING_STAR }

var selected_active_skill := ActiveSkill.HOMING
var selected_target: Node2D
var basic_attack_target: Node2D
var auto_approach_target: Node2D
var auto_approach_ground_point := Vector2.ZERO
var has_auto_approach_ground_point := false
var queued_action := ""
var hard_cast_point := Vector2.ZERO
var hard_cast_remaining := 0.0
var basic_cooldown := 0.0
var homing_cooldown := 0.0
var falling_star_cooldown := 0.0
var basic_attack_definition: Dictionary
var targeted_active_skill_definition: Dictionary
var ground_active_skill_definition: Dictionary

func configure(class_definition: Dictionary, skills_by_id: Dictionary) -> void:
	basic_attack_definition = skills_by_id[class_definition.basic_attack_id]
	for skill_id in class_definition.active_skill_ids:
		var skill_definition: Dictionary = skills_by_id[skill_id]
		if skill_definition.targeting == "selected_enemy":
			targeted_active_skill_definition = skill_definition
		elif skill_definition.targeting == "ground":
			ground_active_skill_definition = skill_definition

func _ready() -> void:
	global_position = Vector2(300, 390)
	queue_redraw()

func _physics_process(delta: float) -> void:
	basic_cooldown = maxf(0.0, basic_cooldown - delta)
	homing_cooldown = maxf(0.0, homing_cooldown - delta)
	falling_star_cooldown = maxf(0.0, falling_star_cooldown - delta)
	var input_direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var movement := Vector2(
		input_direction.x - input_direction.y,
		(input_direction.x + input_direction.y) * 0.5
	).normalized() if input_direction != Vector2.ZERO else Vector2.ZERO
	if movement != Vector2.ZERO:
		if auto_approach_target or has_auto_approach_ground_point or hard_cast_remaining > 0.0:
			auto_approach_target = null
			has_auto_approach_ground_point = false
			hard_cast_remaining = 0.0
			queued_action = ""
			manual_override.emit()
		velocity = movement * SPEED
	else:
		velocity = Vector2.ZERO
		_process_auto_approach()
		_process_hard_cast(delta)
		if hard_cast_remaining <= 0.0 and not auto_approach_target and not has_auto_approach_ground_point:
			_process_basic_attack()
	move_and_slide()
	global_position.x = clampf(global_position.x, ARENA_RECT.position.x + 24.0, ARENA_RECT.end.x - 24.0)
	global_position.y = clampf(global_position.y, ARENA_RECT.position.y + 24.0, ARENA_RECT.end.y - 24.0)
	queue_redraw()

func select_active_skill(skill: ActiveSkill) -> void:
	selected_active_skill = skill
	basic_attack_target = null
	auto_approach_target = null
	has_auto_approach_ground_point = false
	hard_cast_remaining = 0.0
	queued_action = ""

func request_basic_attack(target: Node2D) -> void:
	if not is_instance_valid(target):
		action_rejected.emit("Select a living target for Basic Attack.")
		return
	selected_target = target
	basic_attack_target = target
	auto_approach_target = null
	has_auto_approach_ground_point = false
	queued_action = ""
	_process_basic_attack()

func request_selected_active_skill(target: Node2D, point: Vector2) -> void:
	basic_attack_target = null
	if selected_active_skill == ActiveSkill.HOMING:
		_request_homing_skill(target)
	else:
		_request_falling_star(point)

func cancel_action() -> void:
	basic_attack_target = null
	auto_approach_target = null
	has_auto_approach_ground_point = false
	hard_cast_remaining = 0.0
	queued_action = ""

func _request_homing_skill(target: Node2D) -> void:
	if not is_instance_valid(target):
		action_rejected.emit("Select a living target for the Homing Active Skill.")
		return
	selected_target = target
	if homing_cooldown > 0.0:
		return
	if global_position.distance_to(target.global_position) > targeted_active_skill_definition.range:
		auto_approach_target = target
		queued_action = "homing"
		return
	_fire_homing_skill(target)

func _request_falling_star(point: Vector2) -> void:
	if falling_star_cooldown > 0.0 or hard_cast_remaining > 0.0:
		return
	var valid_point := Vector2(
		clampf(point.x, ARENA_RECT.position.x + 1.0, ARENA_RECT.end.x - 1.0),
		clampf(point.y, ARENA_RECT.position.y + 1.0, ARENA_RECT.end.y - 1.0)
	)
	if global_position.distance_to(valid_point) > ground_active_skill_definition.range:
		auto_approach_target = null
		auto_approach_ground_point = valid_point
		has_auto_approach_ground_point = true
		queued_action = "falling_star"
		return
	_start_falling_star(valid_point)

func _start_falling_star(point: Vector2) -> void:
	auto_approach_target = null
	has_auto_approach_ground_point = false
	queued_action = ""
	hard_cast_point = point
	hard_cast_remaining = ground_active_skill_definition.cast_seconds

func _process_auto_approach() -> void:
	if has_auto_approach_ground_point:
		if global_position.distance_to(auto_approach_ground_point) > ground_active_skill_definition.range:
			velocity = global_position.direction_to(auto_approach_ground_point) * APPROACH_SPEED
			return
		_start_falling_star(auto_approach_ground_point)
		return
	if not is_instance_valid(auto_approach_target):
		auto_approach_target = null
		queued_action = ""
		return
	var required_range: float = targeted_active_skill_definition.range
	if global_position.distance_to(auto_approach_target.global_position) > required_range:
		velocity = global_position.direction_to(auto_approach_target.global_position) * APPROACH_SPEED
		return
	var target := auto_approach_target
	auto_approach_target = null
	var action := queued_action
	queued_action = ""
	if action == "homing":
		_fire_homing_skill(target)

func _process_basic_attack() -> void:
	if not is_instance_valid(basic_attack_target):
		basic_attack_target = null
		return
	if global_position.distance_to(basic_attack_target.global_position) > basic_attack_definition.range:
		velocity = global_position.direction_to(basic_attack_target.global_position) * APPROACH_SPEED
		return
	if basic_cooldown <= 0.0:
		_land_basic_attack(basic_attack_target)

func _process_hard_cast(delta: float) -> void:
	if hard_cast_remaining <= 0.0:
		return
	hard_cast_remaining -= delta
	if hard_cast_remaining <= 0.0:
		falling_star_cooldown = ground_active_skill_definition.cooldown_seconds
		falling_star_landed.emit(hard_cast_point)

func _land_basic_attack(target: Node2D) -> void:
	basic_cooldown = basic_attack_definition.cooldown_seconds
	target.take_damage(basic_attack_definition.damage)
	basic_attack_landed.emit(target)

func _fire_homing_skill(target: Node2D) -> void:
	homing_cooldown = targeted_active_skill_definition.cooldown_seconds
	homing_skill_fired.emit(target)

func _draw() -> void:
	draw_circle(Vector2.ZERO, 22, Color("7ccf91"))
	draw_arc(Vector2.ZERO, 22, 0.0, TAU, 24, Color("e1ffea"), 3.0)
	if hard_cast_remaining > 0.0:
		draw_arc(Vector2.ZERO, 32, 0.0, TAU, 24, Color("e7b24a"), 3.0)
