class_name WorldDesign
extends Node2D
## What draws a level as one world of the Adventure: the terrain, what is
## behind it, how the figures are drawn, the display, the blood and the way out.
##
## Game asks for one with every level (install()) and gets null for every theme,
## so The Last Light and Endless are drawn exactly as they were. A world gets the
## same level, the same tiles underfoot and the same simulation; it hides what
## the tile maps draw and draws its own. Nothing here may decide anything a fight
## or a jump can feel. A world's one rule that does -- a word to stand on, a gust,
## a pull -- is a mechanism or a realm, and says so to the reachability proof.
##
## Installed before the level's entities are placed, so a foe is dressed as it
## enters and never shows in the clothes of the city; furnish() comes last, once
## the prince, the camera and the display are there.

## Behind the prince and the entities, in front of the backdrop.
const TERRAIN_Z := -2
const BACKDROP_Z := -8
## Floor beyond this many tiles says no more about where one comes from.
const FLOOR_ENOUGH := 12

var game: Game
var level: Level
var blood: WorldBlood
## The way out of this world, and who is waiting at it.
var mirror: WorldMirror
var gerald: WorldGerald


static func install(for_game: Game, entities: Node) -> WorldDesign:
	var path := String(GameTheme.recipe().get("design", ""))
	if path == "":
		return null
	var design := (load(path) as GDScript).new() as WorldDesign
	design.name = "World"
	design.game = for_game
	design.level = for_game.level
	for_game.add_child(design)
	for_game.move_child(design, for_game.level.get_index() + 1)
	GameAudio.set_score(GameTheme.current, design)
	design._clear_the_stage()
	design.blood = WorldBlood.install(design, design.blood_style())
	design.set_the_stage()
	entities.child_entered_tree.connect(design._on_entity)
	for_game.ways.told.connect(design.on_kill)
	for_game.restarted.connect(design.on_restart)
	return design


## The city's own drawing, off: the tile maps still collide, and answer every
## question the character asks.
func _clear_the_stage() -> void:
	for layer: TileMapLayer in [level.tilemap, level.decor_map, level.props_map,
			level.foreground_map]:
		layer.visible = false
	if level.ambience != null:
		level.ambience.visible = false
	(game.sky.get_parent() as CanvasLayer).visible = false
	# Its drops and pools, not what has come off somebody: that is a child.
	game.blood.self_modulate.a = 0.0


## --- for a world to override ------------------------------------------------

func blood_style() -> WorldBlood.Style:
	return WorldBlood.Style.COMIC


## Terrain and backdrop.
func set_the_stage() -> void:
	pass


## The prince, the camera and the display. Game's last step.
func furnish() -> void:
	pass


## The art of a guard here, or null for a foe that brings its own.
func foe_art(_foe: Foe) -> FoeArt:
	return null


## Anything placed that is not a foe.
func dress_prop(_node: Node) -> void:
	pass


## `foe` died as `way`, and paid `coins`.
func on_kill(_foe: Foe, _way: KillWays.Way, _coins: int) -> void:
	pass


## He sets out from the first step: a chapter begun, not one taken up at a torch or
## started over. Where a world has an opening it begins here.
func begin() -> void:
	pass


func on_restart() -> void:
	blood.clear()


## The mirror in the way out of this world.
func hang_the_mirror() -> WorldMirror:
	return WorldMirror.new()


## Gerald at the way out of this world.
func wait_at_the_mirror() -> WorldGerald:
	return WorldGerald.new()


## What Gerald has to say of the place: at most four short lines.
func geralds_lines() -> Array[String]:
	return []


## The side of the way out at `door` one arrives on, which is where there is more floor: -1.0
## the left, as in most levels. Behind the glass nobody could have reached Gerald, and on the
## Moon a blow that reaches him is one of the two endings.
func side_to_wait(door: Vector2) -> float:
	var floors := {-1.0: 0, 1.0: 0}
	for side: float in floors:
		var at := door + Vector2(side * Level.TILE, Level.TILE * 0.5)
		while floors[side] < FLOOR_ENOUGH and level.is_solid_at(at) \
				and not level.is_solid_at(at - Vector2(0.0, Level.TILE)):
			floors[side] += 1
			at.x += side * Level.TILE
	return 1.0 if floors[1.0] > floors[-1.0] else -1.0


## --- entities ---------------------------------------------------------------

func _on_entity(node: Node) -> void:
	var foe := node as Foe
	if foe != null:
		if foe.get_node_or_null(^"Art") == null:
			var art := foe_art(foe)
			if art != null:
				art.name = "Art"
				foe.add_child(art)
		return
	var door := node as ExitDoor
	if door != null:
		door.self_modulate.a = 0.0
		mirror = hang_the_mirror()
		mirror.name = "Mirror"
		mirror.design = self
		door.add_child(mirror)
		if not geralds_lines().is_empty():
			gerald = wait_at_the_mirror()
			gerald.name = "GeraldsHead"
			gerald.design = self
			gerald.side = side_to_wait(door.global_position)
			gerald.position = Vector2(gerald.side * WorldGerald.WAITS_AT, 0.0)
			door.add_child(gerald)
		return
	dress_prop(node)


## --- helpers ----------------------------------------------------------------

## A child that draws with `draw_with`, at depth `z`.
func painter(called: String, z: int, draw_with: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = called
	node.z_index = z
	node.draw.connect(draw_with.bind(node))
	add_child(node)
	return node


## Where words `half` as wide as that have their middle, so that all of them can be read: at
## `x` over `on`, or as far in as the picture's edge asks. Who is not in the picture himself
## keeps his words with him.
func in_view(on: CanvasItem, x: float, half: float) -> float:
	var view := shown(-4.0)
	var stands := on.get_global_transform().origin.x
	if stands < view.position.x or stands > view.end.x or view.size.x < half * 2.0:
		return x
	return clampf(stands + x, view.position.x + half, view.end.x - half) - stands


## The rectangle of the world the camera shows, a little widened.
func shown(margin: float = 24.0) -> Rect2:
	var to_screen := get_viewport().get_canvas_transform()
	var view := get_viewport_rect().size
	return Rect2(to_screen.affine_inverse() * Vector2.ZERO,
		view / to_screen.get_scale()).grow(margin)


## Words somebody says, over `at` in `on`'s own space. In the game's smallest cut
## unless the world has a way of its own.
func speak(on: CanvasItem, at: Vector2, words: String) -> void:
	var half := UiFont.width(words, UiFont.Cut.MICRO) * 0.5 + 3.0
	at.x = in_view(on, at.x, half)
	on.draw_rect(Rect2(at - Vector2(half, 10.0), Vector2(half * 2.0, 9.0)),
		Palette.with_alpha(Palette.paper, 0.85))
	UiFont.draw_text(on, words, at - Vector2(0.0, 8.0), UiFont.Cut.MICRO, Palette.ink,
		UiFont.Align.CENTER)
