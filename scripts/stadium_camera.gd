extends Node3D
## Stable camera presets that future match logic can replace with tracking.
const Rules = preload("res://scripts/stadium_rules.gd")
var camera: Camera3D
var mode := "Broadcast"

func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "ArenaCamera"
	camera.near = 0.05
	camera.far = 260
	camera.current = true
	add_child(camera)
	set_mode("Broadcast")

func set_mode(next: String) -> bool:
	if not next in Rules.CAMERA_MODES:
		return false
	mode = next
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 62
	var focus := Vector3.ZERO
	var up := Vector3.UP
	match next:
		"Broadcast":
			camera.position = Vector3(72,42,0)
			focus = Vector3(0,0,0)
		"Aerial":
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = 112.0
			camera.position = Vector3(0,120,0)
			up = Vector3.LEFT # Orient long pitch axis horizontally on the screen.
		"Goal view":
			camera.position = Vector3(12,7,62)
			focus = Vector3(0,0,25)
			camera.fov = 72
		"Ball view":
			camera.position = Vector3(1.05,0.80,1.28)
			focus = Vector3(0,0.12,0)
			camera.fov = 55
	camera.look_at(focus,up)
	camera.make_current()
	return true
