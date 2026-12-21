class_name ScreenFade
extends CanvasLayer
## A dark cut between two screens (M22d, GDD §48d): into and out of battles, maps, mini games and the
## main menu. Call cut() right before the screens change: a picture of the last frame darkens over
## the new screen, which then comes out of the dark. The change itself happens at once, so nothing
## in the game waits for it.

const OUT_TIME := 0.13
const IN_TIME := 0.18
## Above everything but the touch tooltip.
const LAYER := 110
const NODE_NAME := "ScreenFade"

var _age := 0.0
var _picture: TextureRect
var _dark: ColorRect


static func cut() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return
	var running := tree.root.get_node_or_null(NODE_NAME) as ScreenFade
	if running != null:
		if running._age < OUT_TIME:
			return
		running.name = "Old"
		running.queue_free()
	var image := tree.root.get_texture().get_image()
	if image == null or image.is_empty():
		return
	var fade := ScreenFade.new()
	fade.name = NODE_NAME
	fade._build(ImageTexture.create_from_image(image))
	tree.root.add_child(fade)


func _build(last_frame: Texture2D) -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dark = ColorRect.new()
	_dark.color = Color.BLACK
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dark)
	_picture = TextureRect.new()
	_picture.texture = last_frame
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	# A click meant for the old screen must not reach the new one under it.
	_picture.mouse_filter = Control.MOUSE_FILTER_STOP
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_picture)


func _process(delta: float) -> void:
	# Loading the new screen can make one long frame: it must not eat the whole fade.
	_age += minf(delta, 1.0 / 30.0)
	_picture.modulate = Color.WHITE.darkened(minf(1.0, _age / OUT_TIME))
	if _age < OUT_TIME:
		return
	_picture.hide()
	_dark.color.a = 1.0 - (_age - OUT_TIME) / IN_TIME
	if _age >= OUT_TIME + IN_TIME:
		queue_free()
