extends Node3D
const ROOM_LENGTH := 14.0
const ROOM_WIDTH := 8.0
const ROOM_HEIGHT := 4.0
const ROOM_TYPES := [
	{"name":"Budget", "weight":18, "value":1, "cash":[3,18], "loot":["Old ticket","Toothbrush","Loose change","Snack wrapper"]},
	{"name":"Standard", "weight":30, "value":2, "cash":[8,45], "loot":["Phone charger","Snack","Small keepsake","Coin purse"]},
	{"name":"Comfort", "weight":27, "value":3, "cash":[20,85], "loot":["Power bank","Watch","First-aid pouch","Quality headphones"]},
	{"name":"Premium", "weight":15, "value":4, "cash":[50,160], "loot":["Camera","Silver ring","Gift card","Compact toolkit","Smoke bomb"]},
	{"name":"First Class", "weight":8, "value":5, "cash":[100,300], "loot":["Tablet","Gold-plated pen","Rare collectible","Designer wallet"]},
	{"name":"Royal Suite", "weight":2, "value":6, "cash":[250,650], "loot":["Antique watch","Rare jewel","Luxury timepiece","Collector coin"]}
]
const SLOT_COUNT := 10
var player: CharacterBody3D
var player_collision: CollisionShape3D
var cam: Camera3D
var is_sitting := false
var sitting_seat_index := -1
var seats: Array[Dictionary] = []
const WORK_SUIT_COLORS := {
	"Navy": Color(0.08, 0.16, 0.38),
	"Red": Color(0.72, 0.10, 0.12),
	"Green": Color(0.12, 0.38, 0.20),
	"White": Color(0.88, 0.88, 0.82),
	"Black": Color(0.035, 0.04, 0.055),
	"Purple": Color(0.38, 0.16, 0.55),
	"Orange": Color(0.92, 0.36, 0.08),
	"Teal": Color(0.05, 0.48, 0.48),
	"Gray": Color(0.38, 0.40, 0.44),
	"Yellow": Color(0.85, 0.68, 0.12)
}
var gun_cock_audio: AudioStreamPlayer
var shoot_audio: AudioStreamPlayer
var train_audio: AudioStreamPlayer
var smoke=0
var punch_audio: AudioStreamPlayer
var interact_key_held := false
var suspicion_idle_time := 0.0
var shots_heard_timer := 0.0
const SUSPICION_DECAY_DELAY := 25.0
const SUSPICION_DECAY_RATE := 0.025
var gun_model: Node3D
var gun_out := false
var world_env: WorldEnvironment
var hud: CanvasLayer
var hud_root: Control
var hud_scale := 1.0
var roaming_walk_time: float = 0.0
var roaming_sit_time: float = 0.0
var roaming_rooms: Dictionary = {}

const ROAMING_START_TIME: float = 10.0
const ROAMING_SIT_RESET_TIME: float = 5.0
const ROAMING_SUSPICION_RATE: float = 0.025
var menu_panel: Panel
var inventory_panel: Panel
var search_panel: Panel
var popup_label: Label
var status_label: Label
var room_label: Label
var alert_label: Label
var interaction_label: Label
var seat_interaction_label: Label
var reticle_label: Label
var damage_label: Label
var damage_flash_time := 0.0
var room_index := 0
var current_room_type: Dictionary
var room_nodes: Dictionary = {}
var people: Array[Dictionary] = []
var inventory: Array[String] = ["Hands", "Pocket viewer"]
var selected_slot := 0
var selected_item := "Hands"
var money := 0
var rating := 0.0
var security_alert_count := 0
var game_over := false
var energy := 100.0
var selected_person: Dictionary = {}
var search_items: Array[String] = []
var search_cash := 0
var Bombs = 0
var search_open := false
var inventory_open := false
var menu_open := true
var time_passed := 0.0
var look_sens := 0.0022
var bob_time := 0.0
var message_time := 0.0
var alert_time := 0.0
var camera_gadget_count := 0
var noise_pucks := 0
var speaker_cooldown := 0.0
var rng := RandomNumberGenerator.new()
var exterior: Array[Node3D] = []
var security_units: Array[Dictionary] = []
var security_dispatched := false
var staff_dispatch_cooldown := 0.0
var security_spawn_pending := false
var threatened_rooms: Dictionary = {}
var fist_model: Node3D
var shots_fired := false
var work_suit_equipped := false
var work_suit_visual: Node3D
var shot_room := -1
var shot_position := Vector3.ZERO

func _ready() -> void:
	rng.randomize()
	_setup_input_actions()
	_setup_audio()
	_setup_environment()
	_build_train_shell()
	_create_player()
	_build_hud()
	get_viewport().size_changed.connect(_resize_hud)
	_resize_hud()
	_ensure_rooms()
	_show_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _setup_audio() -> void:
	gun_cock_audio = find_child("Gun_Cock", true, false) as AudioStreamPlayer
	shoot_audio = find_child("Shoot", true, false) as AudioStreamPlayer
	train_audio = find_child("Train", true, false) as AudioStreamPlayer
	punch_audio = find_child("Punch", true, false) as AudioStreamPlayer
	if is_instance_valid(train_audio) and train_audio.stream != null:
		if not train_audio.finished.is_connected(_on_train_audio_finished):
			train_audio.finished.connect(_on_train_audio_finished)
		train_audio.play()

func _on_train_audio_finished() -> void:
	if is_instance_valid(train_audio) and train_audio.stream != null:
		train_audio.play()

func _play_sound(audio: AudioStreamPlayer) -> void:
	if is_instance_valid(audio) and audio.stream != null:
		audio.stop()
		audio.play()

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.20, 0.55, 0.92)
	sky_material.sky_horizon_color = Color(0.58, 0.78, 0.96)
	sky_material.ground_bottom_color = Color(0.20, 0.25, 0.30)
	sky_material.ground_horizon_color = Color(0.48, 0.58, 0.66)
	sky_material.sun_angle_max = 18.0
	env.sky.sky_material = sky_material
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55,0.62,0.72)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35,-25,0)
	sun.light_energy = 0.8
	add_child(sun)

func mat(color: Color, rough := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, name := "Block") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat(color)
	parent.add_child(mi)
	return mi

func solid_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, node_name := "SolidFurniture") -> MeshInstance3D:
	var visual := box(parent, pos, size, color, node_name)
	var body := StaticBody3D.new()
	body.name = node_name + "Collision"
	body.position = pos
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	parent.add_child(body)
	return visual

func _build_train_shell() -> void:
	# Repeating interior shell is generated with the passenger rooms.
	pass

func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0,1.05,2.5)
	add_child(player)
	var col := CollisionShape3D.new()
	player_collision = col
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.8
	col.shape = capsule
	player.add_child(col)
	cam = Camera3D.new()
	cam.position = Vector3(0,0.58,0)
	cam.current = true
	player.add_child(cam)
	var suit_scene := load("res://work_suit.tscn") as PackedScene
	if suit_scene != null:
		work_suit_visual = suit_scene.instantiate() as Node3D
		work_suit_visual.name = "WorkSuitVisual"
		player.add_child(work_suit_visual)
		work_suit_visual.visible = false

	# Simple first-person pistol prop, hidden until right mouse is held.
	gun_model = Node3D.new()
	gun_model.name = "PistolView"
	cam.add_child(gun_model)
	_create_fist_model()
	var grip := MeshInstance3D.new()
	var grip_mesh := BoxMesh.new()
	grip_mesh.size = Vector3(0.12, 0.22, 0.16)
	grip.mesh = grip_mesh
	grip.position = Vector3(0.24, -0.25, -0.48)
	grip.material_override = mat(Color(0.012, 0.014, 0.018),0.72,0.0)
	gun_model.add_child(grip)
	var barrel := MeshInstance3D.new()
	var barrel_mesh := BoxMesh.new()
	barrel_mesh.size = Vector3(0.11, 0.10, 0.34)
	barrel.mesh = barrel_mesh
	barrel.position = Vector3(0.24, -0.17, -0.68)
	barrel.material_override = mat(Color(0.018, 0.020, 0.024), 0.72, 0.0)
	gun_model.add_child(barrel)
	gun_model.visible = false

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	hud_root = Control.new()
	hud_root.position = Vector2.ZERO
	hud_root.size = Vector2(1280, 720)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud_root)
	var root := hud_root
	room_label = Label.new()
	room_label.position = Vector2(18,14)
	room_label.add_theme_font_size_override("font_size",22)
	root.add_child(room_label)
	status_label = Label.new()
	status_label.position = Vector2(18,48)
	status_label.add_theme_font_size_override("font_size",17)
	root.add_child(status_label)
	alert_label = Label.new()
	alert_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	alert_label.position = Vector2(-360,70)
	alert_label.size = Vector2(720,72)
	alert_label.clip_text = false
	alert_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_label.add_theme_font_size_override("font_size",20)
	alert_label.add_theme_color_override("font_color",Color(1.0,0.82,0.35))
	root.add_child(alert_label)
	popup_label = Label.new()
	popup_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	popup_label.position = Vector2(-330,-100)
	popup_label.size = Vector2(660,38)
	popup_label.clip_text = true
	popup_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_label.add_theme_font_size_override("font_size",20)
	root.add_child(popup_label)
	_create_interaction_labels(root)
	damage_label = Label.new()
	damage_label.text = "YOU'RE HIT!"
	damage_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	damage_label.position = Vector2(-300, -105)
	damage_label.size = Vector2(600, 90)
	damage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	damage_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	damage_label.add_theme_font_size_override("font_size", 52)
	damage_label.add_theme_color_override("font_color", Color(1.0, 0.015, 0.025, 1.0))
	damage_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 1.0))
	damage_label.add_theme_constant_override("shadow_offset_x", 3)
	damage_label.add_theme_constant_override("shadow_offset_y", 3)
	damage_label.visible = false
	damage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(damage_label)
	reticle_label = Label.new()
	reticle_label.text = "+"
	reticle_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	reticle_label.position = Vector2(-9.0,-17.0)
	reticle_label.size = Vector2(18.0,34.0)
	reticle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reticle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reticle_label.add_theme_font_size_override("font_size",25)
	reticle_label.add_theme_color_override("font_color",Color(1.0,1.0,1.0,0.95))
	reticle_label.add_theme_color_override("font_shadow_color",Color(0.0,0.0,0.0,0.9))
	reticle_label.add_theme_constant_override("shadow_offset_x",1)
	reticle_label.add_theme_constant_override("shadow_offset_y",1)
	reticle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(reticle_label)
	_update_hud()

func _resize_hud() -> void:
	if not is_instance_valid(hud_root):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var sx := viewport_size.x / 1280.0
	var sy := viewport_size.y / 720.0
	hud_scale = minf(sx, sy)
	# Keep a centered 16:9 logical canvas, scaling every HUD element together.
	hud_root.scale = Vector2.ONE * hud_scale
	hud_root.size = Vector2(1280, 720)
	hud_root.position = (viewport_size - Vector2(1280, 720) * hud_scale) * 0.5
func _create_interaction_labels(root: Control) -> void:
	# BAG prompt — upper label.
	interaction_label = Label.new()
	interaction_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	interaction_label.position = Vector2(-260, -155)
	interaction_label.size = Vector2(520, 38)
	interaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interaction_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	interaction_label.add_theme_font_size_override("font_size", 22)
	interaction_label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.62))
	interaction_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 1.0))
	interaction_label.add_theme_constant_override("shadow_offset_x", 2)
	interaction_label.add_theme_constant_override("shadow_offset_y", 2)
	interaction_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interaction_label.visible = false
	root.add_child(interaction_label)

	# SEAT prompt — separate label directly underneath.
	seat_interaction_label = Label.new()
	seat_interaction_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	seat_interaction_label.position = Vector2(-260, -119)
	seat_interaction_label.size = Vector2(520, 34)
	seat_interaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seat_interaction_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seat_interaction_label.add_theme_font_size_override("font_size", 18)
	seat_interaction_label.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	seat_interaction_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 1.0))
	seat_interaction_label.add_theme_constant_override("shadow_offset_x", 2)
	seat_interaction_label.add_theme_constant_override("shadow_offset_y", 2)
	seat_interaction_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seat_interaction_label.visible = false
	root.add_child(seat_interaction_label)
func _make_panel(title_text: String, size: Vector2) -> Panel:
	var p := Panel.new()
	p.size = size
	p.position = (Vector2(1280,720)-size)/2
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035,0.055,0.08,0.97)
	style.border_color = Color(0.38,0.55,0.68)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	p.add_theme_stylebox_override("panel",style)
	hud_root.add_child(p)
	var title := Label.new()
	title.text = title_text
	title.position = Vector2(22,14)
	title.add_theme_font_size_override("font_size",27)
	p.add_child(title)
	return p

func _show_menu() -> void:
	menu_open = true
	menu_panel = _make_panel("LAST STOP",Vector2(560,450))
	var intro := Label.new()
	intro.text = "Explore the cars. Search bags. Avoid attention."
	intro.position = Vector2(25,68)
	intro.size = Vector2(510,65)
	intro.add_theme_font_size_override("font_size",17)
	menu_panel.add_child(intro)
	var controls := Label.new()
	controls.text = "CONTROLS\nWASD  Move   •   Mouse  Look\nE  Open bag   •   I  Inventory\nRight Mouse  Draw / Holster   •   Left Mouse  Use selected item\nShift  Sprint   •   Esc  Menu"
	controls.position = Vector2(25,145)
	controls.size = Vector2(510,170)
	controls.add_theme_font_size_override("font_size",18)
	menu_panel.add_child(controls)
	var start := Button.new()
	start.text = "BOARD THE TRAIN"
	start.position = Vector2(25,350)
	start.size = Vector2(510,55)
	start.pressed.connect(_close_menu)
	menu_panel.add_child(start)

func _close_menu() -> void:
	if is_instance_valid(menu_panel):
		menu_panel.queue_free()
	menu_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _choose_room_type() -> Dictionary:
	var total := 0
	for t in ROOM_TYPES: total += int(t.weight)
	var pick := rng.randi_range(1,total)
	for t in ROOM_TYPES:
		pick -= int(t.weight)
		if pick <= 0: return t
	return ROOM_TYPES[1]


func _ensure_rooms() -> void:
	# Keep the previous room, current room, and two rooms ahead.
	for idx in range(room_index - 1, room_index + 3):
		if not room_nodes.has(idx):
			var typ: Dictionary = ROOM_TYPES[1] if idx == 0 else _choose_room_type()
			_generate_room(idx, typ)

	# Remove rooms that are now too far behind.
	var old_rooms: Array = []

	for room_id in room_nodes.keys():
		if int(room_id) < room_index - 1:
			old_rooms.append(room_id)

	for room_id in old_rooms:
		var old_room: Node3D = room_nodes[room_id]

		if is_instance_valid(old_room):
			old_room.queue_free()

		room_nodes.erase(room_id)

	# Remove passenger references belonging to deleted rooms.
	for i in range(people.size() - 1, -1, -1):
		if int(people[i].get("room", -1)) < room_index - 1:
			people.remove_at(i)

	# Keep the outside-tree list clean too.
	for i in range(exterior.size() - 1, -1, -1):
		if not is_instance_valid(exterior[i]):
			exterior.remove_at(i)
	_update_next_room_signs()
	_update_hud()


func _update_passenger_gaze(p: Dictionary, delta: float, same_room: bool, distance: float) -> void:
	var head := p.get("head") as Node3D
	var person := p.get("node") as Node3D

	if not is_instance_valid(head) or not is_instance_valid(person):
		return

	if not p.has("idle_watch_timer"):
		p["idle_watch_timer"] = rng.randf_range(2.0, 6.0)
	if not p.has("idle_watch_duration"):
		p["idle_watch_duration"] = 0.0
	if not p.has("idle_watch_active"):
		p["idle_watch_active"] = false
	if not p.has("idle_look_y"):
		p["idle_look_y"] = 0.0

	if not same_room or distance >= 9.0:
		p["idle_watch_active"] = false
		return

	if bool(p.get("scared", false)) or bool(p.get("looking", false)):
		return

	if bool(p["idle_watch_active"]):
		p["idle_watch_duration"] = float(p["idle_watch_duration"]) - delta

		if float(p["idle_watch_duration"]) <= 0.0:
			p["idle_watch_active"] = false
			p["idle_watch_timer"] = rng.randf_range(3.0, 7.0)
			p["idle_look_y"] = rng.randf_range(-0.5, 0.5)
	else:
		p["idle_watch_timer"] = float(p["idle_watch_timer"]) - delta

		if float(p["idle_watch_timer"]) <= 0.0:
			if rng.randf() < 0.45:
				p["idle_watch_active"] = true
				p["idle_watch_duration"] = rng.randf_range(1.8, 3.5)
			else:
				p["idle_look_y"] = rng.randf_range(-0.65, 0.65)
				p["idle_watch_timer"] = rng.randf_range(2.0, 4.0)

	if bool(p["idle_watch_active"]):
		var target := player.global_position + Vector3(0.0, 0.7, 0.0)
		var direction := target - head.global_position
		var local_direction := person.global_transform.basis.inverse() * direction
		var target_yaw := atan2(-local_direction.x, -local_direction.z)

		head.rotation.y = lerp_angle(
			head.rotation.y,
			target_yaw,
			minf(1.0, delta * 3.0)
		)
	else:
		head.rotation.y = lerp_angle(
			head.rotation.y,
			float(p["idle_look_y"]),
			minf(1.0, delta * 2.5)
		)

func _generate_room(idx: int, typ: Dictionary) -> void:
	var root := Node3D.new()
	root.set_meta("room_type_name", str(typ.name))
	root.name = "Room_%d_%s" % [idx,typ.name.replace(" ","")]
	root.position.z = -float(idx)*ROOM_LENGTH
	add_child(root)
	room_nodes[idx] = root
	var floor_col := Color(0.22,0.24,0.27)
	box(root,Vector3(0,-0.12,0),Vector3(ROOM_WIDTH,0.24,ROOM_LENGTH),floor_col,"Floor")
	box(root,Vector3(0,ROOM_HEIGHT,0),Vector3(ROOM_WIDTH,0.22,ROOM_LENGTH),Color(0.83,0.82,0.76),"Ceiling")
	# Build side walls AROUND the windows. A full wall behind the glass makes
	# transparent panes look opaque, so the window areas are genuine openings.
	for side in [-1,1]:
		box(root,Vector3(side*4.0,0.85,0),Vector3(0.22,1.70,ROOM_LENGTH),Color(0.57,0.60,0.63),"LowerSideWall")
		box(root,Vector3(side*4.0,3.50,0),Vector3(0.22,1.0,ROOM_LENGTH),Color(0.57,0.60,0.63),"UpperSideWall")
		for wz in [-6.55,-2.25,2.25,6.55]:
			box(root,Vector3(side*4.0,2.35,wz),Vector3(0.22,1.45,0.65),Color(0.57,0.60,0.63),"WindowDivider")
		for wz in [-4.5,0,4.5]:
			# Four narrow frame pieces leave the middle of the window unobstructed.
			for frame_z in [-1.64,1.64]:
				box(root,Vector3(side*3.96,2.35,wz+frame_z),Vector3(0.10,1.48,0.12),Color(0.08,0.12,0.16),"WindowFrame")
			for frame_y in [-0.68,0.68]:
				box(root,Vector3(side*3.96,2.35+frame_y,wz),Vector3(0.10,0.12,3.40),Color(0.08,0.12,0.16),"WindowFrame")
			var window_view := MeshInstance3D.new()
			window_view.name = "WindowView"
			var glass_mesh := BoxMesh.new()
			glass_mesh.size = Vector3(0.035,1.27,3.15)
			window_view.mesh = glass_mesh
			window_view.position = Vector3(side*3.91,2.35,wz)
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.48,0.68,0.78,0.035)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			window_view.material_override = glass
			root.add_child(window_view)
			box(root,Vector3(side*3.90,1.56,wz),Vector3(0.18,0.08,3.35),Color(0.35,0.25,0.18),"WindowSill")
	# End partitions and doorway.
	for endz in [-6.85,6.85]:
		box(root,Vector3(0,2,endz),Vector3(ROOM_WIDTH,4,0.18),Color(0.48,0.50,0.53),"EndWall")
		box(root,Vector3(0,1.35,endz),Vector3(1.8,2.7,0.25),Color(0.12,0.17,0.21),"ConnectingDoor")
	# seats and tables
	var seat_colors: Array[Color] = [
	Color(0.28, 0.19, 0.16),
	Color(0.22, 0.30, 0.36),
	Color(0.25, 0.33, 0.29),
	Color(0.36, 0.27, 0.19),
	Color(0.34, 0.28, 0.39),
	Color(0.55, 0.42, 0.18)
]

	var seat_color: Color = seat_colors[
		clampi(int(typ.value) - 1, 0, seat_colors.size() - 1)
	]
	var room_seat_indices: Array[int] = []
	for side in [-1,1]:
		for z in [-4.3,-1.3,1.7,4.7]:
			var x: float = float(side) * 2.65
			var seat_id := seats.size()
			seats.append({"room":idx,"position":root.to_global(Vector3(x,0.76,z)),"occupied":false})
			room_seat_indices.append(seat_id)
			solid_box(root,Vector3(x,0.65,z),Vector3(1.45,0.22,1.35),seat_color,"Seat")
			for leg_x in [-0.58, 0.58]:
				for leg_z in [-0.52, 0.52]:
					solid_box(root, Vector3(x + leg_x, 0.27, z + leg_z), Vector3(0.09, 0.54, 0.09), Color(0.16, 0.17, 0.19), "SeatLeg")
			solid_box(root,Vector3(x,1.25,z-0.48),Vector3(1.45,1.05,0.22),seat_color,"SeatBack")
			var table_x := float(side) * 1.35
			solid_box(root,Vector3(table_x,0.9,z),Vector3(0.8,0.08,0.8),Color(0.36,0.27,0.19),"Table")
			for leg_x in [-0.32,0.32]:
				for leg_z in [-0.32,0.32]:
					solid_box(root,Vector3(table_x+leg_x,0.45,z+leg_z),Vector3(0.07,0.9,0.07),Color(0.19,0.17,0.15),"TableLeg")
		# Label above the forward door.
	var sign := Label3D.new()
	sign.name = "NextRoomSign"
	sign.text = "Next room: Unknown"
	sign.position = Vector3(0,3.05,-6.55)
	sign.font_size = 48
	sign.modulate = Color(1.0,0.88,0.55)
	root.add_child(sign)
	var count := 0 if (idx > 0 and rng.randf() < 0.22) else rng.randi_range(3,7)
	var local_people: Array[Dictionary] = []
	var seat_positions: Array[Vector2] = []
	for side in [-1,1]:
		for seat_z in [-4.3, -1.3, 1.7, 4.7]:
			seat_positions.append(Vector2(float(side) * 2.65, seat_z))
	seat_positions.shuffle()
	for n in range(count):
		var seat_pos: Vector2 = seat_positions[n]
		var person := _create_person(root,Vector3(seat_pos.x,0.76,seat_pos.y),typ,n,idx)
		var person_seat_position := root.to_global(Vector3(seat_pos.x,0.76,seat_pos.y))
		var seat_id := -1
		for candidate_id in room_seat_indices:
			if seats[candidate_id].position.distance_to(person_seat_position) < 0.01:
				seat_id = candidate_id
				break
		if seat_id >= 0:
			seats[seat_id]["occupied"] = true
			person["seat_index"] = seat_id
		local_people.append(person)
	people.append_array(local_people)
	_build_outside(root,idx)
func _update_next_room_signs() -> void:
	for room_id in room_nodes.keys():
		var current_room := room_nodes[room_id] as Node3D
		if not is_instance_valid(current_room):
			continue

		var sign := current_room.get_node_or_null("NextRoomSign") as Label3D
		if not is_instance_valid(sign):
			continue

		var next_room := room_nodes.get(int(room_id) + 1) as Node3D

		if is_instance_valid(next_room):
			var next_class := str(next_room.get_meta("room_type_name", "Unknown"))
			sign.text = "Next room: " + next_class
		else:
			sign.text = "Next room: Unknown"
func _create_person(parent: Node3D, pos: Vector3, typ: Dictionary, n: int, idx: int) -> Dictionary:
	var person_root := Node3D.new()
	person_root.position = pos
	person_root.rotation.y = PI * 0.5 if pos.x < 0.0 else -PI * 0.5
	parent.add_child(person_root)

	var colors: Array[Color] = [
		Color(0.30, 0.68, 0.88), Color(0.96, 0.70, 0.27),
		Color(0.55, 0.78, 0.48), Color(0.83, 0.53, 0.73),
		Color(0.91, 0.88, 0.75), Color(0.52, 0.56, 0.86)
	]
	var bean_color: Color = colors[rng.randi_range(0, colors.size() - 1)]

	# Normal 3D shading; head and body share the same material.
	var person_material := mat(bean_color, 0.72)

	var body := MeshInstance3D.new()
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.39
	body_mesh.height = 0.88
	body.mesh = body_mesh
	body.position = Vector3(0, 0.40, 0.02)
	body.scale = Vector3(0.92, 0.88, 0.82)
	body.material_override = person_material
	person_root.add_child(body)

	var head_pivot := Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0, 0.73, 0.0)
	person_root.add_child(head_pivot)

	# No black outline mesh.
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.30
	head_mesh.height = 0.66
	head.mesh = head_mesh
	head.scale = Vector3(0.98, 1.0, 0.88)
	head.material_override = person_material
	head_pivot.add_child(head)

	var face_material := mat(Color(0.035, 0.035, 0.045), 0.35)
	for eye_x in [-0.105, 0.105]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.045
		eye_mesh.height = 0.09
		eye.mesh = eye_mesh
		eye.position = Vector3(eye_x, 0.045, -0.255)
		eye.material_override = face_material
		head_pivot.add_child(eye)

	var expression := rng.randi_range(0, 3)
	var mouth := MeshInstance3D.new()
	var mouth_mesh := BoxMesh.new()
	mouth_mesh.size = Vector3(0.075, 0.09, 0.035) if expression == 3 else Vector3(0.16, 0.028, 0.03)
	mouth.mesh = mouth_mesh
	mouth.position = Vector3(0, -0.075, -0.27)
	mouth.material_override = face_material
	if expression == 2:
		mouth.rotation.z = PI
	head_pivot.add_child(mouth)

	for arm_x in [-0.39, 0.39]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.075
		arm_mesh.height = 0.42
		arm.mesh = arm_mesh
		arm.name = "LeftArm" if arm_x < 0.0 else "RightArm"
		arm.position = Vector3(arm_x, 0.32, -0.02)
		arm.rotation.z = -0.55 if arm_x < 0.0 else 0.55
		arm.material_override = mat(bean_color.darkened(0.12))
		person_root.add_child(arm)

	for foot_x in [-0.19, 0.19]:
		var foot := MeshInstance3D.new()
		var foot_mesh := SphereMesh.new()
		foot_mesh.radius = 0.14
		foot_mesh.height = 0.20
		foot.mesh = foot_mesh
		foot.position = Vector3(foot_x, 0.07, -0.42)
		foot.scale = Vector3(1.0, 0.65, 1.3)
		foot.material_override = mat(Color(0.12, 0.13, 0.16))
		person_root.add_child(foot)

	var bag_name := "Backpack" if typ.value <= 3 else ("Suitcase" if typ.value >= 5 else "Duffle bag")
	var bag_color := Color(0.068, 0.177, 0.0, 1.0) if bag_name == "Backpack" else (Color(0.38, 0.27, 0.16) if bag_name == "Duffle bag" else Color(0.34, 0.36, 0.40))
	box(person_root, Vector3(0.68, 0.25, 0.28), Vector3(0.42, 0.48, 0.28), bag_color, bag_name)

	var cash_range: Array = typ.cash
	var cash := rng.randi_range(int(cash_range[0]), int(cash_range[1]))
	var loot: Array = typ.loot.duplicate()
	loot.shuffle()
	var contents: Array[String] = []
	for i in range(rng.randi_range(1, 3)):
		contents.append(str(loot[i]))
	if typ.value >= 3 and rng.randf() < 0.35:
		contents.append("Pocket camera")
	if typ.value >= 4 and rng.randf() < 0.3:
		contents.append("Noise puck")
	# Rare colored work suit.
	if rng.randf() < 0.04:
		var suit_colors: Array = WORK_SUIT_COLORS.keys()
		var suit_color: String = str(suit_colors[rng.randi_range(0, suit_colors.size() - 1)])
		contents.append("Work suit: " + suit_color)

	return {
		"node": person_root,
		"head": head_pivot,
		"mouth": mouth,
		"health": 100,
		"name": _random_name(),
		"cash": cash,
		"contents": contents,
		"tier": int(typ.value),
		"alert": false,
		"looking": false,
		"sleepy": false,
		"bag": bag_name,
		"room": idx,
		"seat_index": -1,
		"last_look": rng.randf_range(3.0, 7.0),
		"report_timer": -1.0,
		"phone_node": null,
		"call_label": null,
		"phone_arm": null,
		"phone_arm_original_position": Vector3.ZERO,
		"phone_arm_original_rotation": Vector3.ZERO,
		"armed_timer": -1.0,
		"armed_fired": false,
		"weapon_node": null,
		"hostile_triggered": false
	}
	
	
func _equip_work_suit(item: String) -> void:
	var suit_name := item.trim_prefix("Work suit: ")

	if not WORK_SUIT_COLORS.has(suit_name):
		_say("Unknown work suit color.")
		return

	var suit_color: Color = WORK_SUIT_COLORS[suit_name]

	work_suit_equipped = true

	if is_instance_valid(work_suit_visual):
		work_suit_visual.visible = true
		_apply_suit_color(work_suit_visual, suit_color)

	_say("%s work suit equipped!" % suit_name)


func _apply_suit_color(node: Node, suit_color: Color) -> void:
	if node is MeshInstance3D:
		var suit_material := mat(suit_color, 0.72)
		(node as MeshInstance3D).material_override = suit_material

	for child in node.get_children():
		_apply_suit_color(child, suit_color)

func _random_name() -> String:
	var names := ["Alex","Jordan","Morgan","Casey","Riley","Taylor","Jamie","Sam","Avery","Cameron","Drew","Quinn","Robin","Sky"]
	return names[rng.randi_range(0,names.size()-1)]

func _build_outside(parent: Node3D, idx: int) -> void:
	# Trees are world-space objects beyond the carriage walls, visible through the glass.
	for i in range(18):
		var tree := Node3D.new()
		var side := -1.0 if i % 2 == 0 else 1.0
		tree.position = Vector3(
			side * rng.randf_range(6.2,8.2),
			0.0,
			rng.randf_range(-6.2,6.2)
		)
		parent.add_child(tree)
		var trunk := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.15
		cylinder.bottom_radius = 0.24
		cylinder.height = rng.randf_range(4.0,7.0)
		trunk.mesh = cylinder
		trunk.position.y = cylinder.height * 0.5
		trunk.material_override = mat(Color(0.25,0.16,0.10))
		tree.add_child(trunk)
		var crown := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = rng.randf_range(1.0,1.55)
		sphere.height = sphere.radius * 2.0
		crown.mesh = sphere
		crown.position.y = cylinder.height - 0.35
		crown.material_override = mat(Color(0.09,0.34,0.13))
		tree.add_child(crown)
		exterior.append(tree)



func _process(delta: float) -> void:
	staff_dispatch_cooldown = maxf(0.0, staff_dispatch_cooldown - delta)
	time_passed += delta
	message_time = maxf(0.0, message_time - delta)
	alert_time = maxf(0.0, alert_time - delta)
	damage_flash_time = maxf(0.0, damage_flash_time - delta)

	if is_instance_valid(damage_label):
		damage_label.visible = damage_flash_time > 0.0

	speaker_cooldown = maxf(0.0, speaker_cooldown - delta)

	if shots_heard_timer > 0.0:
		shots_heard_timer = maxf(0.0, shots_heard_timer - delta)
		shots_fired = shots_heard_timer > 0.0

	if not menu_open and not game_over:
		var roaming_active: bool = _update_roaming_suspicion(delta)

		if not roaming_active:
			_update_suspicion_decay(delta)

	if message_time <= 0.0:
		popup_label.text = ""

	if alert_time <= 0.0:
		alert_label.text = ""

	if menu_open or search_open or inventory_open or game_over:
		interaction_label.visible = false
		seat_interaction_label.visible = false
		return

	_animate_train(delta)
	_update_people(delta)
	_update_security(delta)

	# Calculate interaction prompts AFTER updating the world.
	_update_interaction_prompt()

	_update_hud()

	if rating >= 4 and speaker_cooldown <= 0.0:
		alert_label.text = "STAFF ANNOUNCEMENT"
		speaker_cooldown = 28.0
		_say("Everyone looks over.")
		
func _update_roaming_suspicion(delta: float) -> bool:
	if not is_instance_valid(player):
		return false

	if is_sitting:
		roaming_sit_time += delta

		if roaming_sit_time >= ROAMING_SIT_RESET_TIME:
			roaming_walk_time = 0.0
			roaming_rooms.clear()

		return false

	roaming_sit_time = 0.0

	var real_velocity: Vector3 = player.get_real_velocity()
	var horizontal_speed: float = Vector2(
		real_velocity.x,
		real_velocity.z
	).length()

	if horizontal_speed < 0.35:
		return false

	roaming_walk_time += delta
	roaming_rooms[room_index] = true

	if roaming_walk_time >= ROAMING_START_TIME and roaming_rooms.size() >= 2:
		rating = minf(5.0, rating + ROAMING_SUSPICION_RATE * delta)
		suspicion_idle_time = 0.0

	return true
func _mark_suspicious_action(amount: float = 0.0) -> void:
	# Actions alone do not increase suspicion.
	# Suspicion increases only when a passenger completes a report.
	suspicion_idle_time = 0.0

func _update_suspicion_decay(delta: float) -> void:
	if rating <= 0.0:
		rating = 0.0
		suspicion_idle_time = 0.0

		if not security_units.is_empty():
			_dismiss_security()

		return

	suspicion_idle_time += delta

	if suspicion_idle_time >= SUSPICION_DECAY_DELAY:
		rating = maxf(0.0, rating - SUSPICION_DECAY_RATE * delta)

		if rating <= 0.001:
			rating = 0.0
			_dismiss_security()

func _dismiss_security() -> void:
	for unit in security_units:
		var guard: Node3D = unit.get("node") as Node3D

		if is_instance_valid(guard):
			guard.queue_free()

	security_units.clear()
	security_dispatched = false
	security_spawn_pending = false


func _animate_train(delta: float) -> void:
	bob_time += delta

	# Animate the camera instead of forcing the player's physics position.
	if not is_sitting:
		player.position.y = 1.05 + sin(time_passed * 8.0) * 0.035 + sin(time_passed * 13.0) * 0.012

	cam.rotation.z = sin(time_passed * 3.2) * 0.008
	cam.rotation.x += sin(time_passed * 7.0) * 0.00035

	# Cycle the exterior trees past the windows.
	for tree in exterior:
		if not is_instance_valid(tree):
			continue

		tree.position.z += delta * 3.2

		if tree.position.z > 8.5:
			tree.position.z = -8.5





func _update_people(delta: float) -> void:
	for p in people:
		var person_node := p.get("node") as Node3D
		if not is_instance_valid(person_node):
			continue

		var head := p.get("head") as Node3D
		var same_room := int(p.get("room", -1)) == room_index
		var distance := person_node.global_position.distance_to(player.global_position)

		# Initialize passenger states.
		if not p.has("idle_look_timer"):
			p["idle_look_timer"] = rng.randf_range(2.0, 5.0)
		if not p.has("idle_watch_active"):
			p["idle_watch_active"] = false
		if not p.has("idle_watch_duration"):
			p["idle_watch_duration"] = 0.0
		if not p.has("idle_look_duration"):
			p["idle_look_duration"] = 0.0
		if not p.has("idle_look_active"):
			p["idle_look_active"] = false
		if not p.has("idle_look_y"):
			p["idle_look_y"] = 0.0
		if not p.has("scared"):
			p["scared"] = false

		# Update passenger facial expressions.
		var passenger_mouth := p.get("mouth") as MeshInstance3D

		if is_instance_valid(passenger_mouth):
			var mouth_mesh := passenger_mouth.mesh as BoxMesh

			if is_instance_valid(mouth_mesh):
				# Remember the original expression.
				if not p.has("normal_mouth_size"):
					p["normal_mouth_size"] = mouth_mesh.size

				var normal_size: Vector3 = p["normal_mouth_size"]
				var target_size := Vector3(0.075, 0.09, 0.035) if bool(p.get("scared", false)) else normal_size

				mouth_mesh.size = mouth_mesh.size.lerp(
					target_size,
					minf(1.0, delta * 8.0)
				)

		# Reset casual glances when the player leaves the car.
		if not same_room:
			p["idle_look_active"] = false
			p["idle_look_timer"] = rng.randf_range(1.5, 4.0)
			p["looking"] = false

		# Work out whether this passenger is paying attention.
		var attention_chance := 0.0

		if rating >= 2.0 and rating < 3.0:
			attention_chance = 0.15 + (rating - 2.0) * 0.30
		elif rating >= 3.0 and rating < 4.0:
			attention_chance = 0.45 + (rating - 3.0) * 0.40
		elif rating >= 4.0:
			attention_chance = 0.85 + (rating - 4.0) * 0.15

		if same_room:
			p["last_look"] = float(p.get("last_look", 3.0)) - delta

			if float(p["last_look"]) <= 0.0:
				p["last_look"] = rng.randf_range(2.0, 5.0)
				p["looking"] = rng.randf() < attention_chance

		# Randomly glance at the player, independently of attention.
		if same_room and not bool(p.get("scared", false)) and not bool(p.get("looking", false)) and distance < 9.0:
			if not bool(p["idle_look_active"]):
				p["idle_look_timer"] = float(p["idle_look_timer"]) - delta

				if float(p["idle_look_timer"]) <= 0.0:
					p["idle_look_active"] = true
					p["idle_look_duration"] = rng.randf_range(1.5, 3.2)
			else:
				p["idle_look_duration"] = float(p["idle_look_duration"]) - delta

				if float(p["idle_look_duration"]) <= 0.0:
					p["idle_look_active"] = false
					p["idle_look_timer"] = rng.randf_range(3.0, 7.0)

		# Smooth head movement.
		if is_instance_valid(head):
			if same_room and distance < 12.0 and (bool(p.get("looking", false)) or bool(p.get("idle_look_active", false))):
				var direction := player.global_position + Vector3(0.0, 0.7, 0.0) - head.global_position
				var local_direction := person_node.global_transform.basis.inverse() * direction
				var target_yaw := atan2(-local_direction.x, -local_direction.z)

				head.rotation.y = lerp_angle(
					head.rotation.y,
					target_yaw,
					minf(1.0, delta * 3.5)
				)
			else:
				head.rotation.y = lerp_angle(
					head.rotation.y,
					0.0,
					minf(1.0, delta * 3.0)
				)

		# High suspicion can cause a passenger to report.
		if rating >= 4.0 and same_room and distance < 8.0:
			if bool(p.get("looking", false)) and not bool(p.get("hostile_triggered", false)):
				p["hostile_triggered"] = true
				_start_person_report(p)

		# Update existing reports.
		if float(p.get("report_timer", -1.0)) >= 0.0:
			p["report_timer"] = maxf(0.0, float(p["report_timer"]) - delta)
			_update_report_phone(p)

			if float(p["report_timer"]) <= 0.0:
				_complete_person_report(p)

	if rating >= 4.0 and speaker_cooldown <= 0.0:
		alert_label.text = "STAFF ALERT"
		speaker_cooldown = 28.0

func _update_report_phone(p: Dictionary) -> void:
	if is_instance_valid(p.get("phone_node")):
		p.phone_bob_time = float(p.get("phone_bob_time", 0.0)) + get_process_delta_time()
		var phone: Node3D = p.phone_node
		phone.position.y = 1.13 + sin(float(p.phone_bob_time) * 7.0) * 0.035

	var label := p.get("call_label") as Label3D
	if is_instance_valid(label):
		label.text = "☎ CALLING STAFF %d" % ceili(float(p.report_timer))

func _cancel_person_report(p: Dictionary) -> void:
	p.report_timer = -1.0

	if is_instance_valid(p.get("phone_node")):
		p.phone_node.queue_free()
	p.phone_node = null

	if is_instance_valid(p.get("call_label")):
		p.call_label.queue_free()
	p.call_label = null

	if is_instance_valid(p.get("phone_arm")):
		var phone_arm: Node3D = p.phone_arm
		var arm_tween := create_tween()
		arm_tween.set_parallel(true)
		arm_tween.tween_property(phone_arm, "position", p.phone_arm_original_position, 0.18)
		arm_tween.tween_property(phone_arm, "rotation", p.phone_arm_original_rotation, 0.18)

	p.phone_arm = null

func _cancel_room_reports(room_id: int) -> void:
	for p in people:
		if int(p.room) == room_id:
			_cancel_person_report(p)

func _complete_person_report(p: Dictionary) -> void:
	_cancel_person_report(p)
	_notify_train_staff()
	
func _notify_train_staff() -> void:
	# A completed passenger report is what raises suspicion.
	rating = minf(5.0, rating + 0.5)
	suspicion_idle_time = 0.0

	_dispatch_security()
	alert_label.text = "STAFF ALERT"
	alert_time = 5.0
	_say("A passenger has reported you. Train security is on the way!")

	_say("A passenger is reporting you!")
func _dispatch_security() -> void:
	security_alert_count += 1

	if not security_units.is_empty():
		if staff_dispatch_cooldown <= 0.0:
			for unit in security_units:
				unit.speed = minf(6.0, float(unit.get("speed", 0.65)) + 0.55)
			staff_dispatch_cooldown = 0.75
		return

	if security_spawn_pending or security_dispatched:
		return

	security_spawn_pending = true
	security_dispatched = true
	staff_dispatch_cooldown = 0.75
	shot_room = room_index
	shot_position = player.global_position
	get_tree().create_timer(1.2).timeout.connect(_spawn_security_guards)
	

func _report_pickpocket_witness(target: Dictionary) -> void:
	if smoke != 0:
		return

	if not is_instance_valid(target.get("node")):
		return

	# The victim always reports if they are watching the player.
	var victim_is_watching: bool = (
		bool(target.get("looking", false))
		or bool(target.get("idle_watch_active", false))
		or bool(target.get("idle_look_active", false))
	)

	if (
		victim_is_watching
		and not bool(target.get("sleepy", false))
		and int(target.get("room", -999)) == room_index
		and target.node.global_position.distance_to(player.global_position) <= 9.0
	):
		_start_person_report(target, true)

	# Other passengers still have a 50% chance to report.
	var watching: Array[Dictionary] = []

	for other in people:
		if other == target or not is_instance_valid(other.get("node")):
			continue

		if int(other.get("room", -999)) != room_index:
			continue

		if bool(other.get("sleepy", false)):
			continue

		var is_watching: bool = (
			bool(other.get("looking", false))
			or bool(other.get("idle_watch_active", false))
			or bool(other.get("idle_look_active", false))
		)

		if not is_watching:
			continue

		if other.node.global_position.distance_to(player.global_position) <= 9.0:
			watching.append(other)

	if watching.is_empty():
		return

	if rng.randf() < 0.5:
		watching.shuffle()
		_start_person_report(watching[0], true)

func _spawn_security_guards() -> void:
	security_spawn_pending = false

	if game_over or rating <= 0.0 or not security_units.is_empty() or not is_instance_valid(player):
		security_dispatched = false
		return

	var staff_scene := load("res://train_staff.tscn") as PackedScene

	if staff_scene == null:
		push_error("Could not load res://train_staff.tscn")
		security_dispatched = false
		return

	for i in range(2):
		var spawn_global := player.global_position + Vector3(
			-1.0 if i == 0 else 1.0,
			-1.05,
			10.0 + float(i)
		)

		var guard := staff_scene.instantiate() as Node3D

		if guard == null:
			push_error("Train staff scene root must be Node3D.")
			continue

		add_child(guard)
		guard.global_position = spawn_global
		guard.name = "TrainStaff_%d" % i

		var tag := Label3D.new()
		tag.name = "StaffTag"
		tag.text = "TRAIN STAFF"
		tag.position = Vector3(0.0, 1.45, 0.0)
		tag.font_size = 20
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.modulate = Color(1.0, 0.82, 0.32)
		guard.add_child(tag)

		security_units.append({
			"node": guard,
			"room": room_index,
			"speed": 0.65
		})





func _spawn_smoke_visual() -> void:
	var room: Node3D = room_nodes.get(room_index) as Node3D
	if not is_instance_valid(room):
		return

	var directions := [
		Vector3(1.0, 0.12, 0.3),
		Vector3(-1.0, 0.08, -0.4),
		Vector3(0.3, 0.1, -1.0),
		Vector3(-0.4, 0.15, 1.0)
	]

	for i in range(4):
		smoke=1
		var particles := GPUParticles3D.new()
		particles.name = "TemporarySmokeVisual"
		particles.amount = 240
		particles.lifetime = 7.0
		particles.one_shot = true
		particles.explosiveness = 0.0
		particles.randomness = 0.65

		var process_material := ParticleProcessMaterial.new()
		process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		process_material.emission_box_extents = Vector3(3.7, 1.7, 6.5)
		process_material.direction = directions[i].normalized()
		process_material.spread = 180.0
		process_material.initial_velocity_min = 0.15
		process_material.initial_velocity_max = 0.65
		process_material.gravity = Vector3(0.0, 0.12, 0.0)
		process_material.damping_min = 0.25
		process_material.damping_max = 0.8
		process_material.scale_min = 1.0
		process_material.scale_max = 2.0

		# White smoke that fades in and out.
		var white := Color(0.85, 0.86, 0.88)

		var fade := Gradient.new()
		fade.add_point(0.0, Color(white.r, white.g, white.b, 0.0))
		fade.add_point(0.2, Color(white.r, white.g, white.b, 0.65))
		fade.add_point(0.65, Color(white.r, white.g, white.b, 0.65))
		fade.add_point(1.0, Color(white.r, white.g, white.b, 0.0))

		var fade_texture := GradientTexture1D.new()
		fade_texture.gradient = fade
		process_material.color_ramp = fade_texture

		particles.process_material = process_material

		var cloud := SphereMesh.new()
		cloud.radius = 0.55
		cloud.height = 1.1
		cloud.radial_segments = 8
		cloud.rings = 4

		var cloud_material := StandardMaterial3D.new()
		cloud_material.albedo_color = Color(white.r, white.g, white.b, 0.65)
		cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cloud_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		cloud_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		cloud.material = cloud_material

		particles.draw_pass_1 = cloud

		particles.position = Vector3(
			rng.randf_range(-0.5, 0.5),
			ROOM_HEIGHT / 2.0,
			rng.randf_range(-0.5, 0.5)
		)

		particles.visibility_aabb = AABB(
			Vector3(-5, -2, -8),
			Vector3(10, 8, 16)
		)

		room.add_child(particles)
		particles.emitting = true

		get_tree().create_timer(8.0).timeout.connect(
			func():
				if is_instance_valid(particles):
					particles.queue_free()
					smoke=0
		)


func _update_security(delta: float) -> void:
	if rating <= 0.0:
		_dismiss_security()
		return

	for i in range(security_units.size() - 1, -1, -1):
		var unit: Dictionary = security_units[i]
		var guard := unit.get("node") as Node3D

		if not is_instance_valid(guard):
			security_units.remove_at(i)
			continue

		var speed := 0.45 + rating * 0.72
		var passing := (
			is_sitting
			and rating < 2.5
			and not bool(unit.get("saw_player_sit", false))
		)

		if passing:
			# Walk all the way to the far end of the current carriage.
			var carriage_end_z := (
				-float(room_index) * ROOM_LENGTH
				- ROOM_LENGTH * 0.5
				- 0.75
			)

			var pass_target := Vector3(
				0.0,
				guard.global_position.y,
				carriage_end_z
			)

			var pass_offset := pass_target - guard.global_position

			if pass_offset.length() <= 0.85:
				guard.queue_free()
				security_units.remove_at(i)
				continue

			guard.global_position = guard.global_position.move_toward(
				pass_target,
				speed * delta
			)

			if pass_offset.length_squared() > 0.0001:
				guard.look_at(pass_target, Vector3.UP)

			continue

		var flat_target := Vector3(
			player.global_position.x,
			guard.global_position.y,
			player.global_position.z
		)

		var offset := flat_target - guard.global_position

		if offset.length() > 0.9:
			guard.global_position = guard.global_position.move_toward(
				flat_target,
				speed * delta
			)

			if offset.length_squared() > 0.0001:
				var desired_yaw := atan2(-offset.x, -offset.z)
				guard.rotation.y = lerp_angle(
					guard.rotation.y,
					desired_yaw,
					minf(1.0, delta * 5.0)
				)
		else:
			_show_game_over("Train staff caught you!")
			return

	if security_units.is_empty():
		security_dispatched = false


func _show_game_over(reason: String) -> void:
	if game_over:
		return
	game_over = true
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var panel := _make_panel("CAUGHT",Vector2(520,260))
	var label := Label.new()
	label.text = reason + "\nYour run is over."
	label.position = Vector2(28,80)
	label.size = Vector2(465,70)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",22)
	panel.add_child(label)
	var restart := Button.new()
	restart.text = "RESTART"
	restart.position = Vector2(28,170)
	restart.size = Vector2(465,48)
	restart.pressed.connect(_restart_run)
	panel.add_child(restart)

func _restart_run() -> void:
	# Keep the pointer available for the restart button until the scene changes.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_deferred("reload_current_scene")


func _physics_process(delta: float) -> void:
	if game_over or menu_open or search_open or inventory_open:
		player.velocity = Vector3.ZERO
		return

	if is_sitting:
		var sit_input := Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
		)

		if sit_input.length() > 0.1:
			_stand_up()
		else:
			player.velocity = Vector3.ZERO
			return

	var input_dir := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)

	var basis := player.global_transform.basis
	var direction := (basis.x * input_dir.x + basis.z * input_dir.y).normalized()

	var speed := 4.0 if Input.is_key_pressed(KEY_SHIFT) else 2.8

	player.velocity.x = direction.x * speed
	player.velocity.z = direction.z * speed

	player.velocity.y -= 18.0 * delta

	player.move_and_slide()

	# Keep the player within the train.
	player.position.x = clampf(player.position.x, -3.45, 3.45)

	var calculated_room := maxi(0, int(floor((-player.position.z + ROOM_LENGTH * 0.5) / ROOM_LENGTH)))

	if calculated_room != room_index:
		var previous_room := room_index
		room_index = calculated_room

		print("ROOM CHANGED: ", previous_room, " -> ", room_index, " PLAYER Z: ", player.position.z)

		_on_player_left_room(previous_room)
		_ensure_rooms()
		_on_player_entered_room()




func _input(event: InputEvent) -> void:
	# Handle E separately so holding it cannot repeat interactions.
	if event is InputEventKey:
		var is_e_key: bool = event.keycode == KEY_E or event.physical_keycode == KEY_E

		if is_e_key:
			if not event.pressed:
				interact_key_held = false
				return

			if event.echo or interact_key_held:
				return

			interact_key_held = true

			if not game_over and not menu_open and not search_open and not inventory_open:
				_interact()

			get_viewport().set_input_as_handled()
			return

	if game_over:
		return

	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not menu_open and not search_open and not inventory_open:
			player.rotate_y(-event.relative.x * look_sens)
			cam.rotate_x(-event.relative.y * look_sens)
			cam.rotation.x = clampf(cam.rotation.x, -1.35, 1.35)
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if search_open:
				_close_search()
			elif inventory_open:
				_close_inventory()
			elif menu_open:
				_close_menu()
			else:
				_show_menu()

			get_viewport().set_input_as_handled()
			return

		if not menu_open and not search_open:
			match event.keycode:
				KEY_I:
					_toggle_inventory()
				KEY_F:
					_use_gadget()

		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed and not inventory_open and not search_open and not menu_open:
			_cycle_slot(-1)
			get_viewport().set_input_as_handled()

		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed and not inventory_open and not search_open and not menu_open:
			_cycle_slot(1)
			get_viewport().set_input_as_handled()

		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if menu_open or inventory_open or search_open:
				return

			if event.pressed:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

				if not gun_out:
					_play_sound(gun_cock_audio)

				gun_out = true
				gun_model.visible = true
				threatened_rooms[room_index] = true

				for p in people:
					if not is_instance_valid(p.get("node")):
						continue

					if int(p.get("room", -999)) == room_index:
						p["scared"] = true
						p["looking"] = true
			else:
				gun_out = false
				gun_model.visible = false

			get_viewport().set_input_as_handled()

		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if menu_open or inventory_open or search_open:
				return

			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif gun_out:
				_fire_gun()
			else:
				_use_selected_item()

			get_viewport().set_input_as_handled()

func _create_fist_model() -> void:
	fist_model = Node3D.new()
	fist_model.name = "PlayerFist"
	fist_model.position = Vector3(0.38, -0.34, -0.62)
	fist_model.visible = false
	cam.add_child(fist_model)
	var fist := MeshInstance3D.new()
	var fist_mesh := SphereMesh.new()
	fist_mesh.radius = 0.13
	fist_mesh.height = 0.22
	fist.mesh = fist_mesh
	fist.scale = Vector3(1.0, 0.85, 1.25)
	fist.material_override = mat(Color(0.72,0.48,0.34),0.7)
	fist_model.add_child(fist)

func _punch() -> void:
	if not is_instance_valid(fist_model):
		_create_fist_model()
	fist_model.visible = true
	fist_model.position = Vector3(0.38,-0.34,-0.62)
	var punch_tween := create_tween()
	punch_tween.tween_property(fist_model, "position:z", -1.12, 0.09)
	punch_tween.tween_property(fist_model, "position:z", -0.62, 0.16)
	punch_tween.tween_callback(func(): fist_model.visible = false)
	var origin: Vector3 = cam.global_position
	var direction: Vector3 = -cam.global_transform.basis.z.normalized()
	var best: Dictionary = {}
	var best_distance := 999.0
	for person in people:
		if not is_instance_valid(person.node) or int(person.room) != room_index:
			continue
		var target: Vector3 = person.node.global_position + Vector3(0,0.75,0)
		var offset: Vector3 = target - origin
		var along: float = offset.dot(direction)
		if along < 0.0 or along > 1.8:
			continue
		var miss: float = (origin + direction * along).distance_to(target)
		if miss < 0.62 and along < best_distance:
			best = person
			best_distance = along
	if not best.is_empty():
		_play_sound(punch_audio)
		_mark_suspicious_action(0.5)
		best.health = int(best.get("health",100)) - 25
		if is_instance_valid(best.get("head")):
			var head_node: Node3D = best.head
			var original_rotation := head_node.rotation
			var head_tween := create_tween()
			head_tween.tween_property(head_node,"rotation",original_rotation + Vector3(-0.48,0.0,0.0),0.07)
			head_tween.tween_property(head_node,"rotation",original_rotation,0.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_report_punch_witnesses(best)
		_spawn_red_sparks(best.node.global_position + Vector3(0,0.75,0))
		_say("You punched %s!" % str(best.name))
		if int(best.health) <= 0:
			_cancel_person_report(best)
			_free_person_seat(best)
			people.erase(best)
			_make_person_fall(best.node)

func _free_person_seat(person: Dictionary) -> void:
	var seat_id := int(person.get("seat_index",-1))
	if seat_id >= 0 and seat_id < seats.size():
		seats[seat_id]["occupied"] = false

func _make_person_fall(victim: Node3D) -> void:
	if not is_instance_valid(victim):
		return
	victim.set_meta("falling", true)
	var fall := create_tween()
	fall.set_parallel(true)
	fall.tween_property(victim, "rotation:x", victim.rotation.x + PI * 0.5, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(victim, "position:y", victim.position.y - 0.22, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.set_parallel(false)
	fall.tween_interval(0.7)
	fall.tween_callback(victim.queue_free)


func _staff_sees_player(guard: Node3D) -> bool:
	if not is_instance_valid(guard):
		return false

	var offset := player.global_position - guard.global_position
	offset.y = 0.0

	if offset.length() > 10.0:
		return false

	if offset.length() < 0.01:
		return true

	var forward := -guard.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()

	return forward.dot(offset.normalized()) > 0.35

func _report_punch_witnesses(victim: Dictionary) -> void:
	if smoke==0:
		var victim_room := int(victim.get("room", room_index))
		var witnesses: Array[Dictionary] = []

		for person in people:
			if person == victim or not is_instance_valid(person.get("node")):
				continue

			if int(person.get("room", -999)) != victim_room:
				continue

			if bool(person.get("sleepy", false)):
				continue

			var is_watching := (
				bool(person.get("looking", false))
				or bool(person.get("idle_watch_active", false))
				or bool(person.get("idle_look_active", false))
			)

			if not is_watching:
				continue

			if person.node.global_position.distance_to(player.global_position) <= 9.0:
				witnesses.append(person)

		if witnesses.is_empty():
			return

		# 50% chance that a witnessed incident results in a report.
		if rng.randf() >= 0.5:
			return

		witnesses.shuffle()
		var report_count := mini(witnesses.size(), rng.randi_range(1, 2))

		for i in range(report_count):
			_start_person_report(witnesses[i], true)
func _on_player_left_room(previous_room: int) -> void:
	if not bool(threatened_rooms.get(previous_room, false)):
		return

	threatened_rooms.erase(previous_room)

	for p in people:
		if not is_instance_valid(p.get("node")):
			continue

		if int(p.get("room", -999)) != previous_room:
			continue

		# Every passenger independently decides whether to report you.
		if float(p.get("report_timer", -1.0)) < 0.0:
			if rng.randf() < 0.35:
				_start_person_report(p, true)

		# They stop watching and being scared once you leave.
		p["scared"] = false
		p["looking"] = false


func _fire_gun() -> void:
	# The pistol is a separate weapon, not an inventory slot.
	# A fired shot alerts every passenger, even if the shot misses.
	shots_fired = true
	shots_heard_timer = 8.0
	_mark_suspicious_action()
	_play_sound(shoot_audio)
	rating +=0.5
	if rating>5:
		rating=5
	shot_room = room_index
	shot_position = player.global_position
	for passenger in people:
		if is_instance_valid(passenger.node):
			passenger.looking = true
			if int(passenger.room) == room_index and int(passenger.tier) >= 5 and not bool(passenger.armed_fired):
				passenger.armed_timer = rng.randf_range(4.5,5.8)
	_dispatch_security()
	alert_label.text = "SHOT HEARD — STAFF RESPONDING"
	alert_time = 3.0
	gun_model.position.z = -0.08
	var recoil := create_tween()
	recoil.tween_property(gun_model, "position:z", 0.0, 0.12)
	var origin: Vector3 = cam.global_position
	var forward: Vector3 = -cam.global_transform.basis.z
	var best_person: Dictionary = {}
	var best_distance := 9999.0
	for p in people:
		if not is_instance_valid(p.node):
			continue
		var target_point: Vector3 = p.node.global_position + Vector3(0.0, 0.8, 0.0)
		var offset: Vector3 = target_point - origin
		var along := offset.dot(forward)
		if along < 0.0 or along > 32.0:
			continue
		var closest_point: Vector3 = origin + forward * along
		var miss_distance := closest_point.distance_to(target_point)
		if miss_distance < 0.85 and along < best_distance:
			best_distance = along
			best_person = p
	if best_person.is_empty():
		_say("The shot missed.")
		return
	var hit_position: Vector3 = best_person.node.global_position + Vector3(0.0, 0.8, 0.0)
	_spawn_red_sparks(hit_position)
	var victim_name := str(best_person.name)
	var victim_node: Node3D = best_person.node
	var victim_room := int(best_person.room)
	_free_person_seat(best_person)
	_cancel_person_report(best_person)
	people.erase(best_person)
	_make_person_fall(victim_node)
	_say("%s has been eliminated!" % victim_name)
	var witnesses_left := 0
	for other in people:
		if is_instance_valid(other.node) and int(other.room) == victim_room:
			witnesses_left += 1
	if witnesses_left == 0:
		_cancel_room_reports(victim_room)

func _spawn_red_sparks(at_position: Vector3) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "RedHitParticles"
	particles.amount = 24
	particles.lifetime = 0.58
	particles.one_shot = true
	particles.explosiveness = 1.0
	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3(0.0, 0.25, 0.0)
	process_material.spread = 180.0
	process_material.initial_velocity_min = 0.65
	process_material.initial_velocity_max = 2.0
	process_material.gravity = Vector3(0.0, -8.0, 0.0)
	process_material.scale_min = 0.24
	process_material.scale_max = 0.42
	process_material.color = Color(1.0, 0.0, 0.015, 1.0)
	particles.process_material = process_material
	var droplet := SphereMesh.new()
	droplet.radius = 0.18
	droplet.height = 0.36
	var droplet_material := StandardMaterial3D.new()
	droplet_material.albedo_color = Color(0.95, 0.0, 0.02, 1.0)
	droplet_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	droplet.material = droplet_material
	particles.draw_pass_1 = droplet
	particles.global_position = at_position
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(1.2).timeout.connect(particles.queue_free)



func _aimed_at_bag(max_distance: float = 5.0) -> Dictionary:
	if not is_instance_valid(cam):
		return {}

	var origin := cam.global_position
	var direction := -cam.global_transform.basis.z.normalized()

	var best: Dictionary = {}
	var best_score := INF

	for person in people:
		var person_node := person.get("node") as Node3D

		if not is_instance_valid(person_node):
			continue

		if int(person.get("room", -999)) != room_index:
			continue

		var targets := [
			Vector3(0.68, 0.25, 0.28),
			Vector3(0.68, 0.45, 0.28),
			Vector3(0.0, 0.75, 0.0)
		]

		for local_target in targets:
			var target := person_node.to_global(local_target)
			var offset := target - origin
			var distance := offset.length()

			if distance < 0.01 or distance > max_distance:
				continue

			var aim_dot := direction.dot(offset.normalized())

			if aim_dot < 0.88:
				continue

			var score := distance - aim_dot * 0.5

			if score < best_score:
				best_score = score
				best = person

	return best
	
func _on_player_entered_room() -> void:
	var attention_chance := 0.0

	if rating >= 2.0 and rating < 3.0:
		attention_chance = 0.15 + (rating - 2.0) * 0.30
	elif rating >= 3.0 and rating < 4.0:
		attention_chance = 0.45 + (rating - 3.0) * 0.40
	elif rating >= 4.0:
		attention_chance = 0.85 + (rating - 4.0) * 0.15

	for person in people:
		if not is_instance_valid(person.get("node")):
			continue

		if int(person.get("room", -999)) != room_index:
			continue

		person.looking = gun_out or shots_fired or rng.randf() < attention_chance
		person.last_look = rng.randf_range(3.0, 5.0)

		if person.looking and is_instance_valid(person.get("head")):
			person.head.look_at(
				player.global_position + Vector3(0.0, 0.7, 0.0),
				Vector3.UP
			)



func _nearest_empty_seat(max_distance: float = 3.5) -> int:
	if not is_instance_valid(cam):
		return -1

	var origin: Vector3 = cam.global_position
	var direction: Vector3 = -cam.global_transform.basis.z.normalized()

	var best_index := -1
	var best_score := INF

	for i in range(seats.size()):
		var seat: Dictionary = seats[i]

		if int(seat.get("room", -999)) != room_index:
			continue

		if bool(seat.get("occupied", false)):
			continue

		var seat_position: Vector3 = seat.get("position", Vector3.ZERO)
		var offset: Vector3 = seat_position - origin
		var distance: float = offset.length()

		if distance < 0.01 or distance > max_distance:
			continue

		var aim_dot: float = direction.dot(offset.normalized())

		# Must be looking reasonably close to the seat.
		if aim_dot < 0.50:
			continue

		# Prefer seats that are closer and more centered.
		var score: float = distance - aim_dot * 0.5

		if score < best_score:
			best_score = score
			best_index = i

	return best_index

	

func _sit_down(seat_index: int) -> void:
	if seat_index < 0 or seat_index >= seats.size():
		return
	if bool(seats[seat_index].get("occupied", false)):
		return

	var seat_position: Vector3 = seats[seat_index].position

	is_sitting = true
	sitting_seat_index = seat_index
	seats[seat_index]["occupied"] = true

	# Record which staff members actually saw the player sit.
	for unit in security_units:
		var guard := unit.get("node") as Node3D
		unit["saw_player_sit"] = _staff_sees_player(guard)

	player.velocity = Vector3.ZERO

	if is_instance_valid(player_collision):
		player_collision.disabled = true

	player.global_position = seat_position
	player.global_position.y = 0.78
	player.rotation.y = -PI * 0.5 if seat_position.x < 0.0 else PI * 0.5
	cam.position.y = 0.47

	gun_out = false
	if is_instance_valid(gun_model):
		gun_model.visible = false

	_say("You sit down. Press E to stand up.")


func _stand_up() -> void:
	if not is_sitting:
		return

	var seat_position: Vector3 = player.global_position

	if sitting_seat_index >= 0 and sitting_seat_index < seats.size():
		seat_position = seats[sitting_seat_index].position
		seats[sitting_seat_index]["occupied"] = false

	# Move well into the aisle so the player capsule clears the table
	# and seat collisions before collision is enabled again.
	var aisle_direction := Vector3.ZERO

	if seat_position.x < 0.0:
		aisle_direction = Vector3(1.0, 0.0, 0.0)
	else:
		aisle_direction = Vector3(-1.0, 0.0, 0.0)

	player.global_position = seat_position + aisle_direction * 2.15
	player.global_position.y = 1.05

	player.velocity = Vector3.ZERO

	is_sitting = false
	sitting_seat_index = -1

	cam.position.y = 0.58

	if is_instance_valid(player_collision):
		player_collision.disabled = false

	_say("You stand up.")





func _update_interaction_prompt() -> void:
	if menu_open or search_open or inventory_open or game_over:
		interaction_label.visible = false
		seat_interaction_label.visible = false
		return

	if is_sitting:
		interaction_label.visible = false
		seat_interaction_label.text = "[E] STAND UP"
		seat_interaction_label.visible = true
		return

	var target := _get_interaction_target()

	interaction_label.visible = false
	seat_interaction_label.visible = false

	if target.is_empty():
		return

	match str(target.get("type", "")):
		"bag":
			interaction_label.text = "[E] OPEN BAG"
			interaction_label.visible = true

		"seat":
			seat_interaction_label.text = "[E] SIT DOWN"
			seat_interaction_label.visible = true


func _interact() -> void:
	if menu_open or search_open or inventory_open or game_over:
		return

	if is_sitting:
		_stand_up()
		return

	# Stop a nearby passenger report first.
	for person in people:
		if not is_instance_valid(person.get("node")):
			continue

		if int(person.get("room", -999)) != room_index:
			continue

		if float(person.get("report_timer", -1.0)) < 0.0:
			continue

		if person.node.global_position.distance_to(player.global_position) <= 2.2:
			_cancel_person_report(person)
			_say("You stopped %s from calling train staff!" % str(person.name))
			return

	# Use exactly the same target detector as the prompt.
	var target := _get_interaction_target()

	if target.is_empty():
		return

	match str(target.get("type", "")):
		"bag":
			_open_search(target.get("person"))
			return

		"seat":
			_sit_down(int(target.get("index", -1)))
			return

func _get_interaction_target() -> Dictionary:
	if not is_instance_valid(cam):
		return {}

	# Passengers and bags get priority over seats.
	var aimed_person := _aimed_at_bag(2.0)

	if not aimed_person.is_empty():
		return {
			"type": "bag",
			"person": aimed_person
		}

	# Use the same distance for showing the prompt and interacting.
	var seat_index := _nearest_empty_seat(2.0)

	if seat_index >= 0:
		return {
			"type": "seat",
			"index": seat_index
		}

	return {}

func _open_search(p: Dictionary, count_notice := true) -> void:
	gun_out = false
	if is_instance_valid(gun_model):
		gun_model.visible = false
	selected_person = p
	search_items = p.contents.duplicate()
	search_cash = int(p.cash)
	search_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	search_panel = _make_panel("%s's %s" % [p.name,p.bag],Vector2(520,420))
	var info := Label.new()
	info.text = "TIER %d   •   CASH $%d" % [p.tier,search_cash]
	info.position = Vector2(22,55)
	info.size = Vector2(475,60)
	info.add_theme_font_size_override("font_size",16)
	search_panel.add_child(info)
	var y := 130
	if search_items.is_empty():
		var empty := Label.new()
		empty.text = "Nothing useful in here."
		empty.position = Vector2(28,y)
		search_panel.add_child(empty)
	for item in search_items:
		var b := Button.new()
		b.text = "Take: "+item
		b.position = Vector2(25,y)
		b.size = Vector2(470,38)
		b.pressed.connect(_take_item.bind(item))
		search_panel.add_child(b)
		y += 47
	var take_cash := Button.new()
	take_cash.text = "Take cash  ($%d)" % search_cash
	take_cash.position = Vector2(25,330)
	take_cash.size = Vector2(220,42)
	take_cash.pressed.connect(_take_cash)
	search_panel.add_child(take_cash)
	var leave := Button.new()
	leave.text = "Close"
	leave.position = Vector2(270,330)
	leave.size = Vector2(225,42)
	leave.pressed.connect(_close_search)
	search_panel.add_child(leave)




func _start_person_report(p: Dictionary, remote_call := false) -> void:
	if not is_instance_valid(p.get("node")):
		return

	if float(p.get("report_timer", -1.0)) >= 0.0:
		return

	p.report_timer = rng.randf_range(2.5, 4.0)

	var phone := Node3D.new()
	phone.name = "ReportingPhone"
	phone.position = Vector3(0.34, 1.13, -0.38)
	p.node.add_child(phone)

	var phone_body := MeshInstance3D.new()
	var phone_mesh := BoxMesh.new()
	phone_mesh.size = Vector3(0.19, 0.31, 0.055)
	phone_body.mesh = phone_mesh
	phone_body.material_override = mat(Color(0.015, 0.018, 0.025), 0.28)
	phone.add_child(phone_body)

	var screen := MeshInstance3D.new()
	var screen_mesh := BoxMesh.new()
	screen_mesh.size = Vector3(0.145, 0.235, 0.012)
	screen.mesh = screen_mesh
	screen.position.z = -0.035
	screen.material_override = mat(Color(0.12, 0.72, 0.95), 0.2)
	phone.add_child(screen)

	var call_dot := MeshInstance3D.new()
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.035
	dot_mesh.height = 0.07
	call_dot.mesh = dot_mesh
	call_dot.position = Vector3(0.0, 0.0, -0.045)
	call_dot.material_override = mat(Color(1.0, 0.08, 0.06), 0.2)
	phone.add_child(call_dot)

	var phone_arm := p.node.get_node_or_null("RightArm") as Node3D

	if is_instance_valid(phone_arm):
		p.phone_arm = phone_arm
		p.phone_arm_original_position = phone_arm.position
		p.phone_arm_original_rotation = phone_arm.rotation

		var arm_tween := create_tween()
		arm_tween.set_parallel(true)
		arm_tween.tween_property(phone_arm, "position", Vector3(0.30, 0.78, -0.28), 0.28)
		arm_tween.tween_property(phone_arm, "rotation:z", 0.12, 0.28)

	var label := Label3D.new()
	label.name = "CallLabel"
	label.text = "CALLING STAFF"
	label.position = Vector3(0.0, 2.05, 0.0)
	label.font_size = 34
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(1.0, 0.12, 0.10)
	label.outline_size = 12
	label.pixel_size = 0.006
	label.no_depth_test = true
	p.node.add_child(label)

	p.phone_node = phone
	p.call_label = label
	p.phone_bob_time = 0.0

	alert_label.text = "%s IS CALLING STAFF — RETURN TO CAR %d" % [str(p.name).to_upper(), int(p.room) + 1]
	alert_time = 6.0
	_say("%s is calling train staff. Go back and interrupt the call!" % str(p.name))
func _take_item(item: String) -> void:
	if inventory.size() >= SLOT_COUNT:
		_say("Inventory full. Open I to make room.")
		return

	_report_pickpocket_witness(selected_person)
	_mark_suspicious_action(0.5)

	inventory.append(item)
	search_items.erase(item)
	selected_person.contents.erase(item)

	_say("Added " + item + " to your inventory.")
	_refresh_search()



func _take_cash() -> void:
	if search_cash > 0:
		_report_pickpocket_witness(selected_person)
		_mark_suspicious_action(0.5)

	money += search_cash
	selected_person.cash = 0
	search_cash = 0

	_say("Collected the cash.")
	_refresh_search()


func _refresh_search() -> void:
	if is_instance_valid(search_panel): search_panel.queue_free()
	search_open=false
	_open_search(selected_person, false)

func _close_search() -> void:
	if is_instance_valid(search_panel): search_panel.queue_free()
	search_open = false
	if not menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _toggle_inventory() -> void:
	if inventory_open: _close_inventory()
	else: _open_inventory()

func _open_inventory() -> void:
	inventory_open = true
	gun_out = false
	if is_instance_valid(gun_model):
		gun_model.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	inventory_panel=_make_panel("INVENTORY  •  $%d" % money,Vector2(520,470))
	var hint := Label.new()
	hint.text="Select an item, then left-click to use it. Hands are always available."
	hint.position=Vector2(22,55)
	hint.size=Vector2(475,45)
	inventory_panel.add_child(hint)
	for i in range(SLOT_COUNT):
		var b:=Button.new()
		var item := inventory[i] if i<inventory.size() else "— Empty —"
		b.text=("▶ " if i == selected_slot else "") + "%d. %s" % [i+1,item]
		b.position=Vector2(25,105+i*31)
		b.size=Vector2(465,28)
		b.pressed.connect(_inventory_slot.bind(i))
		inventory_panel.add_child(b)
	var close:=Button.new()
	close.text="Close"
	close.position=Vector2(25,425)
	close.size=Vector2(465,32)
	close.pressed.connect(_close_inventory)
	inventory_panel.add_child(close)

func _inventory_slot(i: int) -> void:
	_select_slot(i)
	_close_inventory()

func _close_inventory() -> void:
	if is_instance_valid(inventory_panel): inventory_panel.queue_free()
	inventory_open = false
	if not menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _select_slot(i: int) -> void:
	if i < 0 or i >= inventory.size():
		return
	selected_slot = i
	selected_item = inventory[i]
	_say("Selected: %s" % selected_item)

func _cycle_slot(direction: int) -> void:
	if inventory.is_empty():
		return
	selected_slot = posmod(selected_slot + direction, inventory.size())
	selected_item = inventory[selected_slot]
	_say("Selected: %s" % selected_item)

func _use_selected_item() -> void:
	if selected_item == "Hands":
		_punch()
		return
	_use_gadget()


func _use_gadget() -> void:
	if selected_item.begins_with("Work suit: "):
		_equip_work_suit(selected_item)

		if inventory.is_empty():
			selected_slot = -1
			selected_item = ""
		elif not inventory.has(selected_item):
			selected_slot = clampi(selected_slot, 0, inventory.size() - 1)
			selected_item = inventory[selected_slot]
		return

	match selected_item:
		"Noise puck":
			for person in people:
				if is_instance_valid(person.get("node")) and absf(person.node.global_position.z - player.global_position.z) < 14.0:
					person.looking = true

			inventory.erase("Noise puck")
			_say("The noise puck draws nearby passengers' attention.")

		"Pocket viewer":
			camera_gadget_count += 1
			_say("Pocket viewer: no remote cameras placed yet.")
		"Smoke bomb":
			Bombs -=1
			_spawn_smoke_visual()
			_say("You set off the bomb.")

		"Service pass":
			rating = maxf(0.0, rating - 1.0)
			inventory.erase("Service pass")
			_say("The service pass helps you blend in. Suspicion reduced.")

		_:
			_say("%s can't be used right now." % selected_item)

	if inventory.is_empty():
		selected_slot = -1
		selected_item = ""
	elif not inventory.has(selected_item):
		selected_slot = clampi(selected_slot, 0, inventory.size() - 1)
		selected_item = inventory[selected_slot]

func _say(msg: String) -> void:
	popup_label.text = msg.left(54)
	message_time = 2.5

func _show_player_hit() -> void:
	if not is_instance_valid(damage_label):
		return
	damage_label.text = "YOU'RE HIT!"
	damage_label.visible = true
	damage_flash_time = 1.0

func _update_hud() -> void:
	var typ: Dictionary = ROOM_TYPES[1]
	for p in people:
		if int(p.room)==room_index:
			# Room tier is reflected by people; label is set from generated room title below.
			pass
	room_label.text="CAR %d   •   SUSPICION %.1f/5" % [room_index+1,rating]
	status_label.text="Health %d   |   Cash $%d   |   Slots %d/10" % [int(energy),money,inventory.size()]

func _exit_tree() -> void:
	pass

func _ready_input_actions() -> void:
	pass

func _input_map_setup() -> void:
	pass

func _setup_input_actions() -> void:
	_add_key("move_forward",KEY_W)
	_add_key("move_back",KEY_S)
	_add_key("move_left",KEY_A)
	_add_key("move_right",KEY_D)

func _add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action): InputMap.add_action(action)
	var ev:=InputEventKey.new()
	ev.physical_keycode=key
	InputMap.action_add_event(action,ev)
