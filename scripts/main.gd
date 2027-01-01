extends Control

## Title, play, pause, and game over. Drawing stays in this scene; rules live in SnakeLogic.

const SAFE := 0.05
const STICK_DEADZONE := 0.45

const COLOR_BG := Color("10141c")
const COLOR_PANEL := Color("171d29")
const COLOR_GRID := Color("1c2433")
const COLOR_FOOD := Color("ff4d6d")
const COLOR_TEXT := Color("f4f7fb")
const COLOR_MUTED := Color("9aa6b8")
const COLOR_P1 := Color("3dff8a")
const COLOR_P1_BODY := Color("22c96a")
const COLOR_P2 := Color("4dc3ff")
const COLOR_P2_BODY := Color("2a8fd4")
const COLOR_DEAD := Color("5b6472")

enum Screen { TITLE, PLAY, PAUSE, GAME_OVER }

var screen: Screen = Screen.TITLE
var menu_index: int = 0
var logic: SnakeLogic
var tick_accum: float = 0.0
var high_score: int = 0
var last_classic_score: int = 0
var sfx: Sfx

var title_items: PackedStringArray = ["1 Player", "2 Player Versus", "Quit"]
var pause_items: PackedStringArray = ["Resume", "Quit to Title"]
var over_items: PackedStringArray = ["Play Again", "Title"]


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	high_score = HighScore.load_classic()
	sfx = Sfx.new()
	add_child(sfx)
	queue_redraw()


func _process(delta: float) -> void:
	if screen != Screen.PLAY or logic == null or logic.game_over:
		return
	tick_accum += delta
	var step := logic.tick_seconds()
	while tick_accum >= step and not logic.game_over:
		tick_accum -= step
		var before_food := logic.foods_eaten
		var living_before := logic.living_count()
		logic.step()
		if logic.foods_eaten > before_food:
			sfx.play_eat()
		if logic.living_count() < living_before:
			sfx.play_die()
		step = logic.tick_seconds()
	if logic.game_over:
		_enter_game_over()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		_handle_stick(event)
		return
	if event is InputEventJoypadButton and event.pressed:
		_handle_joy_button(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event)


func _handle_stick(event: InputEventJoypadMotion) -> void:
	if screen != Screen.PLAY:
		return
	var dir := Vector2i.ZERO
	if event.axis == JOY_AXIS_LEFT_X and absf(event.axis_value) >= STICK_DEADZONE:
		dir = SnakeLogic.DIR_RIGHT if event.axis_value > 0.0 else SnakeLogic.DIR_LEFT
	elif event.axis == JOY_AXIS_LEFT_Y and absf(event.axis_value) >= STICK_DEADZONE:
		dir = SnakeLogic.DIR_DOWN if event.axis_value > 0.0 else SnakeLogic.DIR_UP
	if dir != Vector2i.ZERO:
		_steer(_player_for_device(event.device), dir)


func _handle_joy_button(event: InputEventJoypadButton) -> void:
	match event.button_index:
		JOY_BUTTON_START:
			_on_pause()
		JOY_BUTTON_A:
			_on_confirm()
		JOY_BUTTON_B:
			_on_back()
		JOY_BUTTON_DPAD_UP:
			_menu_or_steer(event.device, SnakeLogic.DIR_UP)
		JOY_BUTTON_DPAD_DOWN:
			_menu_or_steer(event.device, SnakeLogic.DIR_DOWN)
		JOY_BUTTON_DPAD_LEFT:
			_menu_or_steer(event.device, SnakeLogic.DIR_LEFT)
		JOY_BUTTON_DPAD_RIGHT:
			_menu_or_steer(event.device, SnakeLogic.DIR_RIGHT)


func _handle_key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_ESCAPE, KEY_P:
			_on_pause()
		KEY_ENTER, KEY_SPACE:
			_on_confirm()
		KEY_BACKSPACE:
			_on_back()
		KEY_UP:
			_menu_or_steer_keyboard(0, SnakeLogic.DIR_UP)
		KEY_DOWN:
			_menu_or_steer_keyboard(0, SnakeLogic.DIR_DOWN)
		KEY_LEFT:
			_menu_or_steer_keyboard(0, SnakeLogic.DIR_LEFT)
		KEY_RIGHT:
			_menu_or_steer_keyboard(0, SnakeLogic.DIR_RIGHT)
		KEY_W:
			_menu_or_steer_keyboard(1, SnakeLogic.DIR_UP)
		KEY_S:
			_menu_or_steer_keyboard(1, SnakeLogic.DIR_DOWN)
		KEY_A:
			_menu_or_steer_keyboard(1, SnakeLogic.DIR_LEFT)
		KEY_D:
			_menu_or_steer_keyboard(1, SnakeLogic.DIR_RIGHT)


func _menu_or_steer(device: int, dir: Vector2i) -> void:
	if screen == Screen.PLAY:
		_steer(_player_for_device(device), dir)
	elif dir == SnakeLogic.DIR_UP:
		_move_menu(-1)
	elif dir == SnakeLogic.DIR_DOWN:
		_move_menu(1)


func _menu_or_steer_keyboard(player: int, dir: Vector2i) -> void:
	if screen == Screen.PLAY:
		# In classic, both arrow keys and WASD steer the only snake.
		if logic != null and logic.mode == SnakeLogic.Mode.CLASSIC:
			_steer(0, dir)
		else:
			_steer(player, dir)
	elif player == 0 or (logic != null and logic.mode == SnakeLogic.Mode.CLASSIC):
		if dir == SnakeLogic.DIR_UP:
			_move_menu(-1)
		elif dir == SnakeLogic.DIR_DOWN:
			_move_menu(1)
	elif screen != Screen.PLAY:
		if dir == SnakeLogic.DIR_UP:
			_move_menu(-1)
		elif dir == SnakeLogic.DIR_DOWN:
			_move_menu(1)


func _player_for_device(device: int) -> int:
	if logic == null or logic.mode == SnakeLogic.Mode.CLASSIC:
		return 0
	# First connected pad is player 1, second is player 2. Extra pads steer player 2.
	var pads := Input.get_connected_joypads()
	pads.sort()
	if pads.size() >= 2 and device == pads[1]:
		return 1
	if pads.size() >= 1 and device == pads[0]:
		return 0
	return 0 if device <= 0 else 1


func _steer(player: int, dir: Vector2i) -> void:
	if logic == null or screen != Screen.PLAY:
		return
	logic.queue_turn(player, dir)


func _move_menu(delta: int) -> void:
	var items := _current_menu()
	if items.is_empty():
		return
	menu_index = posmod(menu_index + delta, items.size())
	sfx.play_ui()
	queue_redraw()


func _current_menu() -> PackedStringArray:
	match screen:
		Screen.TITLE:
			return title_items
		Screen.PAUSE:
			return pause_items
		Screen.GAME_OVER:
			return over_items
		_:
			return PackedStringArray()


func _on_confirm() -> void:
	match screen:
		Screen.TITLE:
			sfx.play_start()
			match menu_index:
				0:
					_start_game(SnakeLogic.Mode.CLASSIC)
				1:
					_start_game(SnakeLogic.Mode.VERSUS)
				2:
					get_tree().quit()
		Screen.PAUSE:
			if menu_index == 0:
				screen = Screen.PLAY
			else:
				_go_title()
			sfx.play_ui()
		Screen.GAME_OVER:
			if menu_index == 0:
				_start_game(logic.mode)
			else:
				_go_title()
			sfx.play_ui()
		Screen.PLAY:
			pass
	queue_redraw()


func _on_back() -> void:
	match screen:
		Screen.PAUSE:
			screen = Screen.PLAY
		Screen.GAME_OVER:
			_go_title()
		Screen.TITLE:
			pass
		Screen.PLAY:
			_on_pause()
	sfx.play_ui()
	queue_redraw()


func _on_pause() -> void:
	if screen == Screen.PLAY:
		screen = Screen.PAUSE
		menu_index = 0
		sfx.play_ui()
	elif screen == Screen.PAUSE:
		screen = Screen.PLAY
		sfx.play_ui()
	queue_redraw()


func _start_game(mode: SnakeLogic.Mode) -> void:
	logic = SnakeLogic.new(mode)
	tick_accum = 0.0
	screen = Screen.PLAY
	menu_index = 0
	queue_redraw()


func _enter_game_over() -> void:
	screen = Screen.GAME_OVER
	menu_index = 0
	if logic.mode == SnakeLogic.Mode.CLASSIC:
		last_classic_score = logic.classic_score()
		high_score = HighScore.save_classic(last_classic_score)
	queue_redraw()


func _go_title() -> void:
	screen = Screen.TITLE
	menu_index = 0
	logic = null
	queue_redraw()


func _draw() -> void:
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BG)
	var margin := Vector2(size.x * SAFE, size.y * SAFE)
	var safe := Rect2(margin, size - margin * 2.0)
	match screen:
		Screen.TITLE:
			_draw_title(safe)
		Screen.PLAY, Screen.PAUSE:
			_draw_play(safe)
			if screen == Screen.PAUSE:
				_draw_overlay(safe, "Paused", pause_items)
		Screen.GAME_OVER:
			_draw_play(safe)
			_draw_game_over(safe)


func _draw_title(safe: Rect2) -> void:
	_draw_centered(safe, "SNAKE", 96, COLOR_P1, -180)
	_draw_centered(safe, "Xbox Series X  ·  Dev Mode", 28, COLOR_MUTED, -100)
	_draw_centered(safe, "Classic high score  %d" % high_score, 28, COLOR_TEXT, -50)
	_draw_menu(safe, title_items, 20)
	_draw_centered(safe, "A / Enter confirm    B / Esc back    Menu / Start pause", 22, COLOR_MUTED, 280)


func _draw_play(safe: Rect2) -> void:
	if logic == null:
		return
	var hud_h := 48.0
	var board_area := Rect2(safe.position + Vector2(0, hud_h), Vector2(safe.size.x, safe.size.y - hud_h))
	var cell := floorf(minf(board_area.size.x / float(SnakeLogic.COLS), board_area.size.y / float(SnakeLogic.ROWS)))
	var board_size := Vector2(cell * SnakeLogic.COLS, cell * SnakeLogic.ROWS)
	var origin := board_area.position + (board_area.size - board_size) * 0.5

	draw_rect(Rect2(origin - Vector2(8, 8), board_size + Vector2(16, 16)), COLOR_PANEL)
	for y in SnakeLogic.ROWS:
		for x in SnakeLogic.COLS:
			var r := Rect2(origin + Vector2(x, y) * cell + Vector2(1, 1), Vector2(cell - 2, cell - 2))
			draw_rect(r, COLOR_GRID)

	if logic.food.x >= 0:
		var food_rect := Rect2(origin + Vector2(logic.food) * cell + Vector2(4, 4), Vector2(cell - 8, cell - 8))
		draw_rect(food_rect, COLOR_FOOD)

	for snake in logic.snakes:
		var head_color := COLOR_P1 if int(snake["color_id"]) == 0 else COLOR_P2
		var body_color := COLOR_P1_BODY if int(snake["color_id"]) == 0 else COLOR_P2_BODY
		if not snake["alive"]:
			head_color = COLOR_DEAD
			body_color = COLOR_DEAD
		var cells: Array = snake["cells"]
		for i in cells.size():
			var cell_pos: Vector2i = cells[i]
			var inset := 3.0 if i == 0 else 5.0
			var rect := Rect2(origin + Vector2(cell_pos) * cell + Vector2(inset, inset), Vector2(cell - inset * 2.0, cell - inset * 2.0))
			draw_rect(rect, head_color if i == 0 else body_color)

	var hud := "Score  %d" % logic.classic_score()
	if logic.mode == SnakeLogic.Mode.VERSUS:
		hud = "P1  %d     P2  %d     Last alive wins" % [int(logic.snakes[0]["score"]), int(logic.snakes[1]["score"])]
	else:
		hud += "     High  %d" % high_score
	draw_string(ThemeDB.fallback_font, Vector2(safe.position.x, safe.position.y + 32), hud, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COLOR_TEXT)


func _draw_overlay(safe: Rect2, title: String, items: PackedStringArray) -> void:
	draw_rect(safe, Color(0.04, 0.05, 0.07, 0.82))
	_draw_centered(safe, title, 64, COLOR_TEXT, -80)
	_draw_menu(safe, items, 10)


func _draw_game_over(safe: Rect2) -> void:
	draw_rect(safe, Color(0.04, 0.05, 0.07, 0.86))
	_draw_centered(safe, "Game Over", 64, COLOR_FOOD, -140)
	if logic.mode == SnakeLogic.Mode.CLASSIC:
		_draw_centered(safe, "Score  %d" % last_classic_score, 36, COLOR_TEXT, -70)
		_draw_centered(safe, "High score  %d" % high_score, 28, COLOR_P1, -28)
	else:
		var line := "Draw"
		if logic.winner == 0:
			line = "Player 1 wins"
		elif logic.winner == 1:
			line = "Player 2 wins"
		_draw_centered(safe, line, 36, COLOR_TEXT, -70)
		_draw_centered(safe, "P1  %d     P2  %d" % [int(logic.snakes[0]["score"]), int(logic.snakes[1]["score"])], 28, COLOR_MUTED, -28)
	_draw_menu(safe, over_items, 40)


func _draw_menu(safe: Rect2, items: PackedStringArray, y_off: float) -> void:
	for i in items.size():
		var selected := i == menu_index
		var color := COLOR_P1 if selected else COLOR_TEXT
		var prefix := "> " if selected else "   "
		_draw_centered(safe, prefix + items[i], 36, color, y_off + i * 48)


func _draw_centered(safe: Rect2, text: String, font_size: int, color: Color, y_off: float) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(safe.position.x + (safe.size.x - width) * 0.5, safe.position.y + safe.size.y * 0.5 + y_off)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
