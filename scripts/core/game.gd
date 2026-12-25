class_name Game
extends Node2D
## The playable scene: owns a level's world, actors, camera and presentation,
## and arbitrates the interactions between them.
##
## Everything level-specific comes from the ASCII file it is given, so adding a
## level — hand-authored or generated — means supplying different text, not
## touching this file.
##
## The same holds for what is in a level. Every mark is placed through the
## entity registry (scripts/entities/entity_registry.gd) and every entity met
## the same way, once a frame, through a Contact; a foe hands itself back to
## be refereed against the foe contract (scripts/entities/foe.gd). So no kind
## of thing is named here, and adding one -- a foe, a mechanism, a boss --
## means a new file and a registry line (docs/architecture.md, "Adding a
## foe"). The rules for a sword, a stomp and a cut are the referee's
## (scripts/core/game_referee.gd); what is here is the checkpoint, the tally,
## and the presentation every impact shares.

signal level_completed(elapsed: float, relics: int, relics_total: int)
## --- checkpoints --- a torch taken, by its cell, with the wires latched when
## it was: what a mode that keeps a run between sessions saves (CampaignGame).
signal checkpoint_taken(cell: Vector2i, latched: PackedStringArray)
## The pause menu's RESTART: the run that torch belonged to is over.
signal restarted()
## A guard is dead, whatever killed him (Strike).
signal guard_fell()

enum Phase { PLAYING, DYING, COMPLETE, PAUSED }

# --- feel/flow (additive) --- the death beat, which was a flat 1.1 s hold and
# a hard cut. It is now long enough to read what killed you and short enough
# that the next attempt is the thing you are thinking about; the respawn itself
# happens behind the wipe, so this is the whole of the wait. Mashing jump skips
# it after DEATH_SKIP_DELAY. See docs/feel.md.
const DEATH_HOLD := 0.3
const DEATH_SKIP_DELAY := 0.1
# --- feel/flow (additive) --- one swing, one impact. The attack rect stays
# live for about eight frames and the interaction pass runs every one of them,
# so without this a single swing spends the hitstop budget two or three times
# over and the frame appears to freeze for a fifth of a second.
const IMPACT_COOLDOWN := 0.16
const MENU_SCENE := "res://scenes/menu.tscn"
# --- feel/flow (additive) --- the backstep's camera beat, as a share of a
# full-weight landing's settle: GameCamera.SETTLE_MAX 4 px x 0.3 rounds to one
# pixel. Enough that the weight is felt going back, too little to be seen.
const BACKSTEP_SETTLE := 0.3

@export_file("*.txt") var level_path: String = "res://levels/level_01.txt"
## Set instead of level_path to run a generated level without writing a file.
var level_source: AsciiLevel
## What jump does on the complete screen, when a mode has somewhere further to
## go. Called at full cover of the wipe, like a restart. Unset, jump replays
## this level, as the scene on its own does.
var advance := Callable()
## The word the complete screen gives `advance`: JUMP TO DESCEND in Endless,
## JUMP TO CONTINUE between chapters (CampaignGame).
var advance_label := "DESCEND"
## The guards are sitting this one out (Picket).
var on_strike := false
## Where sword takes the player from the pause and complete screens: the
## title screen, or the chapter select for a chapter of the campaign.
var quit_scene := MENU_SCENE
## --- the pause menu --- what its last two rows say, from the mode: what
## starting over is (the level, the chapter, the ruin) and where leaving goes.
## See GamePause for the list and why it is that list.
var restart_label := "RESTART LEVEL"
var quit_label := "QUIT TO TITLE"
## Test seam: what quitting does instead of the wipe to `quit_scene`, which
## would take the test runner's scene with it.
var leave := Callable()

@onready var level: Level = $Level
@onready var player: Player = $Player
@onready var camera: GameCamera = $Camera
@onready var sky: ParallaxSky = $Sky/ParallaxSky
@onready var hud: Hud = $HudLayer/Hud

var phase: Phase = Phase.PLAYING
var elapsed: float = 0.0
var relics: int = 0
var relics_total: int = 0
## --- checkpoints --- deaths since the level was (re)started, and where the
## next one comes back. See _respawn().
var deaths: int = 0
var checkpoint := Vector2.ZERO

var _death_timer: float = 0.0
var _entities: Node2D
# The level's way out, for measuring which checkpoint is further on. The last
# exit mark's, like the door the level is run toward. See _progress().
var _goal := Vector2.ZERO
var _has_goal := false
# Set by an exit during the interaction pass; the level ends after the pass,
# so everything else touched on the same frame counts first.
var _completing := false
# The prince as the level's entities see him, refreshed every playing frame.
var _contact := Contact.new()
# --- feel/flow (additive) --- last seen value of Flow.is_hitstopped(), so the
# freeze is applied on the edge rather than re-asserted every frame.
var _hitstopped := false
var _impact_cooldown: float = 0.0
# --- checkpoints --- torch cells proved to route to the exit, the marks whose
# entities come back at a respawn -- foes and mechanisms, with their order
# among their kind -- and the posts cleared for good.
var _checkpoint_cells: Array[Vector2i] = []
## --- checkpoints --- with `;! checkpoints route`, the moves left to the door
## from each cell (ReachRoute); empty, and "further" is the door's column.
var _route: Dictionary = {}
var _returning: Array[Dictionary] = []
var _down: Dictionary = {}
# --- checkpoints --- post -> the memory handed to whatever stands there
# (EntitySite.memory). Survives a respawn, as `_down` does; a restart empties
# it, as it does `_down`.
var _kept: Dictionary = {}
# --- checkpoints --- the door he went in by, while he is behind it (PlainDoor).
var _doorstep := Vector2.INF
# --- mechanisms --- the wiring of the mechanisms now placed. A new one every
# time they are placed again, so one on its way out never hears the next.
var _bus := ChannelBus.new()
# The rules for a sword, a stomp and a cut (GameReferee).
var _referee := GameReferee.new(self, _contact)
# --- secrets --- the level's secret rooms: what opens them, what is in them,
# how many are found. See scripts/world/secret_keeper.gd.
var secrets := SecretKeeper.new()
# --- blood --- every foe's death, and the prince's wounds, as blood that
# stays for the life of the level. See scripts/world/bloodshed.gd.
var blood: Bloodshed
# What the foes leave behind, and what of it is safe (Coins).
var coins: Coins
# How each of them died, and FURY (KillWays).
var ways: KillWays
## What an Endless descent has given him, set before _ready; none anywhere else.
var gifts := Gifts.new()
# What those do in a fight (GiftRules).
var rules := GiftRules.new(self)
# What the prince's feet, a plate and a guard make of a head (LooseHeads).
var _heads := LooseHeads.new(self)
# One guard who takes it badly, or rather does not (Gerald).
var _gerald: Gerald
# What the doves think of him, and the guards' strike when there is one.
var _doves: DoveQuarrel
var picket: Picket
## What draws the level as a world of its own; null in the city.
var world: WorldDesign
## --- the pause menu --- the list (PauseMenu), and when it opens and what
## its rows do here (GamePause).
var menu: PauseMenu
var pause := GamePause.new(self)


func _exit_tree() -> void:
	Realm.leave()


func _ready() -> void:
	var data := level_source if level_source != null else AsciiLevel.from_file(level_path)
	if data == null:
		push_error("no level data")
		return
	# Malformed directives and glyphs in no legend: the level still plays, and
	# whoever wrote it hears about it here (tests refuse a shipping level with
	# any).
	for problem: String in data.problems + EntityRegistry.problems_in(data):
		push_warning("%s: %s" % [data.name, problem])

	Realm.enter(Realm.of(data))
	level.build(data)
	_checkpoint_cells = ReachRoute.listed(data)
	if _checkpoint_cells.is_empty():
		_checkpoint_cells = checkpoint_cells(data)
	else:
		_route = ReachRoute.remaining_listed(data)
	var order: PackedStringArray = data.directive("checkpoints").get("args", PackedStringArray())
	if order.size() == 1 and order[0] == "route":
		_route = ReachRoute.remaining(data)
	_entities = Node2D.new()
	_entities.name = "Entities"
	add_child(_entities)
	blood = Bloodshed.install(self, _entities) # --- blood ---
	coins = Coins.install(self)
	ways = KillWays.install(self, _entities)
	rules.begin()
	_gerald = Gerald.install(self, _entities, _heads)
	_doves = DoveQuarrel.install(self)
	if on_strike:
		picket = Picket.install(self, _entities)
	world = WorldDesign.install(self, _entities)
	_contact.exit_reached = func() -> void: _completing = true
	_contact.checkpoint_offered = _offer_checkpoint
	_contact.torch_reached = coins.bank
	_contact.foe_met = _referee.resolve_foe
	_contact.shot_met = _referee.resolve_shot
	_contact.harmed = func(hearts: int, from_x: float) -> bool:
		_referee.culprit = "scythe"
		return harm(hearts, from_x)
	_contact.secret_revealed = func(cell: Vector2i, at: Vector2) -> bool:
		return secrets.open_at(cell, at)
	_contact.gone_through = _go_through
	_contact.blown = player.drift
	_contact.carried = _carry
	_contact.lifted = _lift
	_bus = ChannelBus.for_level(data)
	_spawn_entities(data)

	player.level = level
	player.wear(Swords.worn())
	checkpoint = level.spawn_world_position()
	player.respawn(checkpoint)
	# Player one's saved look (scripts/player/wardrobe.gd). A costume and some
	# colours on the art node; the body, its hitbox and its tuning are the same.
	Wardrobe.open().look(Wardrobe.PLAYER_ONE).dress(player.get_node(^"PlayerArt") as PlayerArt)
	player.landed.connect(_on_landed)
	player.attacked.connect(_referee.begin_swing)
	player.hurt.connect(_on_hurt)
	player.healed.connect(func(_h: int) -> void: _update_hud())
	player.died.connect(_on_died)
	player.plunge_landed.connect(_referee.plunge_landed)
	# The backstep's weight going onto the rear foot: a single pixel of dip,
	# the lightest settle in the game. The lead is held by the camera itself.
	player.backstepped.connect(func() -> void: camera.settle(BACKSTEP_SETTLE))
	# --- the duel's moves --- a kick or a sweep reaches each foe once, as a
	# swing does.
	player.moves.kicked.connect(_referee.begin_swing)
	# --- secrets ---
	secrets.setup(level, player)
	secrets.furnish(_entities)
	secrets.found.connect(_on_secret_found)

	camera.setup(player, level.world_size())
	sky.camera = camera
	sky.seed_value = hash(data.name)
	# The level's hour, `;! time`: nothing at all for an afternoon.
	WorldGrade.install(self, data, sky)

	hud.show_title(data.name)
	_update_hud()
	if world != null:
		world.furnish()
	# --- the pause menu --- last, so it is the last child and a tap on its
	# rows is taken before the touch controls can start a stick with it.
	menu = PauseMenu.install(self)
	menu.chosen.connect(pause.choose)

	# --- feel/flow (additive) --- lift the shadow off whatever just loaded. A
	# no-op when the previous scene already drove the wipe.
	Flow.enter(self)


func _physics_process(delta: float) -> void:
	# --- feel/flow (additive) --- a hitstop holds the actors for a handful
	# of frames so an impact has weight. It is driven from this scene and
	# only this scene: a duel steps in _physics_process and must never be
	# frozen by one peer's local hit. See docs/feel.md.
	var stopped := Flow.is_hitstopped()
	if stopped != _hitstopped:
		_hitstopped = stopped
		_apply_freeze()
	if stopped:
		return
	# --- the pause menu --- PAUSE, Back, the app going away, and a resume
	# landing, read in this step (GamePause.step()).
	pause.step()

	match phase:
		Phase.PAUSED:
			if not Flow.busy():
				menu.caption = pause.caption()
				menu.step(delta)
		Phase.COMPLETE:
			if Flow.busy():
				pass
			elif Input.is_action_just_pressed("jump"):
				Flow.wipe(self, advance if advance.is_valid() else _restart)
			elif Input.is_action_just_pressed("attack"):
				_quit()
		Phase.DYING:
			# --- feel/flow (additive) --- the beat, then the respawn behind
			# the wipe. Nothing is added to the wait: the player is already
			# playing again as the shadow lifts.
			_death_timer -= delta
			var skipped := (
				Input.is_action_just_pressed("jump")
				and _death_timer <= DEATH_HOLD - DEATH_SKIP_DELAY
			)
			if (_death_timer <= 0.0 or skipped) and not Flow.busy():
				Flow.wipe(self, _respawn, Flow.Pace.FAST)
		Phase.PLAYING:
			elapsed += delta
			# --- feel/flow (additive) --- spent in live frames, so a held
			# frame does not count against it.
			_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
			# --- mechanisms --- the wires' clock: holds count down, beats turn.
			_bus.step()
			_resolve_interactions()
	_label_thumbs()


## Everything placed in the level, in the order it is met.
func entities() -> Node2D:
	return _entities


func _set_phase(next: Phase) -> void:
	phase = next
	_apply_freeze()
	hud.set_overlay(_overlay_title(), _overlay_subtitle())
	_label_thumbs()


## --- the app --- Android's Back and the app losing the screen, for the
## pause menu to answer in the next step (GamePause, "Back, and going away").
func _notification(what: int) -> void:
	pause.hear(what)


## Leaves the level for `quit_scene` behind the wipe: the pause menu's last
## row, and SWORD on the complete screen.
func _quit() -> void:
	if leave.is_valid():
		leave.call()
	else:
		Flow.change_scene(self, quit_scene)


## --- labels --- what the thumb buttons say in each phase (TouchControls).
## While a title card is up they still say JUMP and SWORD: the first press of
## either takes the card away, but the press is play too -- the jump happens
## -- and a button lettered SKIP that also jumps would be a lie about the one
## thing the player is about to do (docs/ui.md, "What the buttons say").
func _label_thumbs() -> void:
	var controls := TouchControls.of(self)
	if controls == null:
		return
	match phase:
		Phase.PAUSED:
			if menu != null and menu.is_open():
				controls.set_labels("SELECT", "BACK")
			else:
				controls.set_labels("", "")
		Phase.COMPLETE:
			controls.set_labels(advance_words(), "QUIT")
		Phase.DYING:
			controls.set_labels("RETRY", "")
		_:
			controls.play_labels()


## JUMP's word on the complete screen: the hint's word, and a shorter one for
## a ring that cannot hold it -- CONTINUE is wider than JUMP's circle.
func advance_words() -> String:
	if not advance.is_valid():
		return "REPLAY"
	match advance_label:
		"CONTINUE", "DESCEND":
			return advance_label + "|NEXT"
		"CHAPTERS":
			return "CHAPTERS|DONE"
		_:
			return advance_label + "|NEXT"


# --- feel/flow (additive) --- was the body of _set_phase, with hitstop added
# as a third reason to hold the actors still. Split out so the hitstop edge can
# re-apply the freeze without going through a phase change.
func _apply_freeze() -> void:
	var frozen := (
		phase == Phase.PAUSED
		or phase == Phase.COMPLETE
		or Flow.is_hitstopped()
	)
	player.set_physics_process(not frozen)
	_entities.process_mode = (
		Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
	)


func _overlay_title() -> String:
	# PAUSED has no overlay: the pause menu is a page of its own (PauseMenu).
	match phase:
		Phase.COMPLETE:
			return "ESCAPED"
		_:
			return ""


func _overlay_subtitle() -> String:
	match phase:
		Phase.COMPLETE:
			var next := advance_label if advance.is_valid() else "REPLAY"
			# --- secrets --- counted only where there are any to count. The
			# prompt always takes a line of its own, and says how to leave as
			# well as how to go on: the complete screen is a screen, and every
			# screen shows its way back (docs/ui.md, "Ways back").
			var tally := "%d/%d RELICS  ·  %.1fs" % [relics, relics_total, elapsed]
			if secrets.total > 0:
				tally = "%d/%d RELICS  ·  SECRETS %d/%d  ·  %.1fs" % [
					relics, relics_total, secrets.count, secrets.total, elapsed]
			if coins.tally() != "":
				tally += "\n" + coins.tally()
			return "%s\nJUMP TO %s  ·  SWORD TO QUIT" % [tally, next]
		_:
			return ""


## Every mark, in the level's order, through the registry. Kinds the registry
## does not place (EntityRegistry.ELSEWHERE) are left to whoever does.
func _spawn_entities(data: AsciiLevel) -> void:
	relics = 0
	relics_total = 0
	_returning.clear()
	_has_goal = false
	var counted := {}
	for mark: Dictionary in data.entities:
		var kind := String(mark["kind"])
		var ordinal := int(counted.get(kind, 0))
		counted[kind] = ordinal + 1
		var node := _place(mark, ordinal)
		if node is Foe or node is Mechanism:
			_returning.append({"mark": mark, "ordinal": ordinal})


## One entity from one mark: made by the registry, placed on its site, its
## presentation signals wired to Game's, and into the level.
func _place(mark: Dictionary, ordinal: int) -> Node:
	var kind := String(mark["kind"])
	var node := EntityRegistry.make(kind)
	if node == null:
		if not EntityRegistry.ELSEWHERE.has(kind):
			push_warning("no entity registered for '%s' (scripts/entities/entity_registry.gd)"
				% kind)
		return null
	node.call(&"place", _site_for(mark, ordinal))
	_adopt(node)
	_entities.add_child(node)
	return node


func _site_for(mark: Dictionary, ordinal: int) -> EntitySite:
	var site := EntitySite.new()
	site.kind = String(mark["kind"])
	site.cell = mark["cell"]
	for cell: Vector2i in mark.get("cells", [site.cell]):
		site.cells.append(cell)
	site.params = mark.get("params", {})
	site.at = level.entity_world_position(site.cell)
	site.post = EntitySite.post_of(site.kind, site.cell)
	if not _kept.has(site.post):
		_kept[site.post] = {}
	site.memory = _kept[site.post]
	site.ordinal = ordinal
	site.level = level
	site.checkpoint = _checkpoint_cells.has(site.cell)
	site.bus = _bus
	site.relic_taken = _on_relic_collected
	site.relic_counted = func() -> void: relics_total += 1
	site.exit_declared = _declare_exit
	return site


## A way out was placed at `at`. The last one placed is the door the level is
## run toward, and checkpoints are measured against it (_progress()).
func _declare_exit(at: Vector2) -> void:
	_goal = at
	_has_goal = true


## Wires what an entity asks of the game: its sounds through GameAudio.cue,
## its weight through impact(), and for a foe, its projectiles and the memory
## that it is down.
func _adopt(node: Node) -> void:
	if node.has_signal(&"cue"):
		node.connect(&"cue", _on_cue)
	if node.has_signal(&"impact"):
		node.connect(&"impact", impact)
	var foe := node as Foe
	if foe == null:
		return
	foe.launched.connect(_adopt_runtime)
	foe.summoned.connect(_adopt_runtime)
	foe.said.connect(hud.show_lesson)
	# --- checkpoints --- a foe cut down stays down after a respawn.
	if foe.post != "":
		var post := foe.post
		foe.defeated.connect(func() -> void: _down[post] = true)
	if foe.is_guard():
		foe.defeated.connect(func() -> void: guard_fell.emit())


## Something a foe brought into the level -- a projectile, a summons. It has
## no mark, so a respawn clears it and nothing puts it back.
func _adopt_runtime(node: Node) -> void:
	_adopt(node)
	_entities.add_child(node)


func _on_cue(voice: StringName, options: Dictionary) -> void:
	GameAudio.cue(voice, options)


func _resolve_interactions() -> void:
	var body := player.body_rect()

	if player.is_alive():
		if level.rect_is_deadly(body) or body.position.y > level.world_size().y + 48.0:
			_referee.culprit = _place_of_death(body)
			player.kill()
			return

	_read_contact(body)
	secrets.resolve(player) # --- secrets ---
	_heads.step()
	_gerald.step(get_physics_process_delta_time())
	_doves.step(get_physics_process_delta_time())
	if picket != null:
		picket.step(get_physics_process_delta_time())

	_completing = false
	for node: Node in _entities.get_children():
		if node.has_method(&"meet"):
			node.call(&"meet", _contact)
	if _completing:
		_complete()


## The prince as this frame's pass sees him. Read once, before anything is
## met, so every entity on the frame sees the same body and the same blade.
func _read_contact(_body: Rect2) -> void:
	# --- the duel's moves --- what a foe aims at: the body, tucked under a
	# roll. The world's checks keep the standing body (PrinceMoves.hurt_rect()).
	_contact.body = player.moves.hurt_rect()
	_contact.blade = player.attack_rect()
	_contact.feet = player.position
	_contact.velocity = player.velocity
	_contact.facing = player.facing
	_contact.grounded = player.is_grounded()
	_contact.alive = player.is_alive()
	_contact.plunging = player.is_plunging()
	_contact.up = player.input.up


## What the level itself killed him with (Obituaries).
func _place_of_death(body: Rect2) -> String:
	if level.rect_has_kind(body, [Tiles.Kind.SPIKES]):
		return "spikes"
	return "water" if level.rect_has_kind(body, [Tiles.Kind.WATER]) else "void"


## A plain door was tried (Contact.go_through()). Nothing happens to a prince who
## died or finished while the wipe was closing.
func _go_through(to: Vector2, doorstep: Vector2) -> bool:
	if Flow.busy():
		return false
	Flow.wipe(self, func() -> void:
		if phase != Phase.PLAYING:
			return
		_doorstep = doorstep
		player.put_at(to)
		camera.setup(player, level.world_size()), Flow.Pace.FAST)
	return true


func _complete() -> void:
	GameAudio.cue("level_complete")
	coins.leave() # before the words that count them
	_set_phase(Phase.COMPLETE)
	level_completed.emit(elapsed, relics, relics_total)


## A foe or a mechanism hurt the prince. The frame is held only when it landed:
## false while he cannot be hurt.
func harm(hearts: int, from_x: float) -> bool:
	if not player.can_be_hurt():
		return false
	var before := player.health
	player.damage(rules.cost_of(hearts), from_x)
	rules.hurt(before)
	Flow.hitstop(self, Flow.HURT_FRAMES * Flow.FRAME)
	return true


## A held frame that a world asks for on top of a blow's own beat (WorldDesign). Here for
## the reason impact() is: everything that stops the clock is in this file.
func hold(frames: int) -> void:
	Flow.hitstop(self, frames * Flow.FRAME)


func _restart() -> void:
	for node: Node in _entities.get_children():
		# A mechanism or a shot leaves now, not at the end of the frame. Left
		# in the tree it is met once more: a plate lets go on the bus it was
		# wired to, its old gate shuts and takes back the cells its
		# replacement has just claimed, then clears them as it is freed.
		if node is Mechanism or node is FoeProjectile:
			_entities.remove_child(node)
		node.queue_free()
	_down.clear()
	_kept.clear()
	_doorstep = Vector2.INF
	_bus = ChannelBus.for_level(level.data)
	secrets.reseal() # --- secrets --- behind the wipe, like the rest
	coins.clear()
	ways.clear_row()
	blood.clear() # --- blood --- a restart is the level starting over
	_spawn_entities(level.data)
	secrets.furnish(_entities)
	checkpoint = level.spawn_world_position()
	deaths = 0
	player.respawn(checkpoint)
	camera.setup(player, level.world_size())
	elapsed = 0.0
	_death_timer = 0.0
	_impact_cooldown = 0.0 # --- feel/flow (additive) ---
	_set_phase(Phase.PLAYING)
	_update_hud(true)
	restarted.emit()


## --- secrets --- the found beat. A chime that answers the relic's struck
## brass, the banner with the count, and for a cracked wall the blow landing:
## the sword's own impact, or under a plunge just the shake, since the point
## goes on down into the cellar and lands there with its own beat.
func _on_secret_found(_index: int, kind: String, at: Vector2) -> void:
	GameAudio.cue("secret")
	if kind == "cracked":
		GameAudio.cue("masonry")
		if player.is_plunging():
			camera.shake(2.0, 0.24)
		else:
			impact(at, Flow.HIT_FRAMES, 2.2, 0.6)
	hud.show_secret(secrets.count, secrets.total)


## A relic is a heart as well as a shard: the level's optional objective pays
## for itself in the one currency the prince runs short of. At full health it
## is only a shard, and at the door it is worth a few coins (Coins.leave()). The
## heart itself is never stored: a heal you could keep would turn every relic into
## a reason to stand still in front of a guard.
func _on_relic_collected() -> void:
	GameAudio.cue("relic")
	relics += 1
	# heal() reports through `healed`, which refreshes the HUD with both counts
	# at once; a pickup at full health has to refresh it here instead.
	if not player.heal(1):
		_update_hud()


## A relic he had, left behind (DoveQuarrel). It is off the count, and the heart
## it gave is his.
func give_relic() -> void:
	relics = maxi(0, relics - 1)
	_update_hud(true)


# --- feel/flow (additive) --- one place for "something connected": a few
# frozen frames, a camera settle, sparks at the contact point and a buzz, all
# scaled off the same weight so they cannot disagree.
## One beat of weight, for whatever hit something: a held frame, a shake, a
## settle and sparks, from one budget, so two blows on a frame are one beat.
func impact(at: Vector2, frames: int, shake_amount: float, weight: float) -> void:
	if _impact_cooldown > 0.0:
		return
	_impact_cooldown = IMPACT_COOLDOWN
	Flow.hitstop(self, frames * Flow.FRAME)
	camera.shake(shake_amount, 0.2)
	camera.settle(weight * 0.5)
	var fx := PlayerFx.attach(player)
	if fx != null and fx.is_inside_tree():
		fx.sword_hit(at, weight)


func _on_landed(speed: float) -> void:
	if speed >= Tuning.HARD_LAND_SPEED:
		camera.shake(1.6, 0.18)
	# --- feel/flow (additive) --- the frame settles with the weight of it.
	camera.settle(Tuning.impact_weight(speed))


## Every heart lost reaches the corner. Before this the HUD was told only about
## deaths, restarts and relics, so a hit that did not kill left three marks lit
## and the loss flash in Hud never fired in play -- only its unit test saw it.
func _on_hurt(_remaining: int) -> void:
	camera.shake(2.4, 0.26)
	_update_hud()


func _on_died() -> void:
	Obituaries.add("fall" if player.is_fallen() else _referee.culprit)
	if not rules.died():
		coins.lose()
	ways.clear_row()
	camera.shake(3.0, 0.4)
	deaths += 1
	_death_timer = DEATH_HOLD
	phase = Phase.DYING
	_update_hud()


## `refill` marks the level starting over -- a restart or a respawn -- which
## the HUD takes silently rather than as a gain or a loss.
func _update_hud(refill: bool = false) -> void:
	hud.update_model(player.health, player.max_health, relics, relics_total, refill)


## --- checkpoints ------------------------------------------------------------
##
## A death used to rebuild the whole level and put the character back on the
## spawn. On the Sun Terrace that is a minute of replay for one missed jump; on
## a 170-column Endless ruin it is two, and the player relearns nothing in
## either: they just walk it again. The torches are already where a person
## would put a checkpoint, on the ground and on the main line, and the
## generator spaces them out, so a torch is a checkpoint, claimed by reaching
## it on your feet. Three rules keep that from going wrong:
##
## - **Proved, not assumed.** A torch counts only if `LevelReachability` routes
##   from its cell to the exit. A torch in a dead-end pit is still a torch; it
##   is just never somewhere a death sends you back to, so a respawn can never
##   be a soft lock.
## - **Forward only.** Walking back past an earlier torch does not move the
##   checkpoint backwards. "Further" is measured toward the exit door.
## - **The level remembers what you did.** Relics you picked up stay picked up
##   and foes you cut down stay down; a foe still standing goes back to its
##   post, so the respawn is never into the middle of the fight that killed
##   you, and anything a foe had loosed is gone. The clock keeps running: a
##   death costs the seconds since the torch, which is the point, and nothing
##   more.
## - **A trap resets; a deed does not.** Every plate, gate and crumbling floor
##   is put back as the level text placed it, on a new bus that keeps what the
##   old one latched: a gate whose plate latched it comes back open, a hold
##   that was running does not, and a beat starts its count again. A latched
##   wire is a puzzle solved, and solving it again after every death is replay
##   with nothing to learn. What keeps the first rule true is the proof: a
##   torch is proved from every channel mask the prince can be standing on it
##   under (LevelReachability.prove_checkpoints()) with its traps -- a fallen
##   slab -- put back, and every bit left is a latch, so whatever he respawns
##   with is a state the proof has walked. A
##   latch that drops a floor between a torch and the door costs that torch
##   its checkpoint instead of making the respawn a soft lock. The rest that
##   persists is safe by construction: relics never touch passability, foes
##   being down only removes danger, and found secrets are proved never-a-trap
##   in every combination (audit_secrets).
## - **A post can remember.** Whatever is placed at a post is handed the same
##   dictionary every time (EntitySite.memory), and only a restart empties it.
##   The guards ignore it; the Eclipse writes the phase he has lost there, so
##   a death puts the prince back at the start of the phase he was in with
##   every phase before it still won (scripts/entities/eclipse.gd).

## Torch cells in `data` that a character could respawn on and still finish.
##
## Proved from the door backwards: each torch only has to reach one already
## proved, so the searches are short hops between torches rather than one
## crossing of the whole level per torch. On a 170-column ruin that is the
## difference between about 300 ms of loading and under 100, on a desktop.
static func checkpoint_cells(data: AsciiLevel) -> Array[Vector2i]:
	var exit_x := 0.0
	var torches: Array[Vector2i] = []
	for mark: Dictionary in data.entities:
		match String(mark["kind"]):
			"exit":
				exit_x = float((mark["cell"] as Vector2i).x)
			"torch":
				torches.append(mark["cell"])
	torches.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return absf(float(a.x) - exit_x) < absf(float(b.x) - exit_x))

	var proved := LevelReachability.prove_checkpoints(data, torches)
	# Back in the level's own order, which is what a caller printing it expects.
	var out: Array[Vector2i] = []
	for mark: Dictionary in data.entities:
		if proved.has(mark["cell"]) and String(mark["kind"]) == "torch":
			out.append(mark["cell"])
	return out


## Taken along by what he stands on (Contact.carried): a displacement for the reason
## Player.drift() is one, so a jump off something that moves is the jump it always is.
func _carry(by: Vector2) -> void:
	if player.is_alive():
		player.move_and_collide(by)


## Held by the air he is in (Contact.lifted). Not on a ledge: there he has hold of something.
func _lift(by: Vector2) -> void:
	if player.is_alive() and not player.is_hanging() and player.state != Player.State.CLIMB_UP:
		player.velocity.y = 0.0
		player.move_and_collide(by)


## A torch (or anything else that can be) offered `at` as the place a death
## comes back to. Forward only: taken when it is further on than the one held.
## The torch decides what reaching it means (Torch.meet()); this decides
## whether it counts.
func _offer_checkpoint(at: Vector2) -> bool:
	if _progress(at) <= _progress(checkpoint):
		return false
	checkpoint = at
	GameAudio.cue("relic", {"pitch": 0.72})
	for cell: Vector2i in _checkpoint_cells:
		if level.entity_world_position(cell).is_equal_approx(at):
			checkpoint_taken.emit(cell, _bus.latched())
	return true


## Picks a saved run up at the torch on `cell`: the wires in `latched` held,
## the clock at `clock`, and everything else as a respawn there leaves it --
## which is all a fresh load can promise, so the foes are back and the relics
## too. The torch must be one this level proves a checkpoint, with a latch it
## declares: a saved cell from an older build of the level that no longer
## leads to the door is refused (false) rather than trusted.
func resume_at(cell: Vector2i, latched: PackedStringArray, clock: float) -> bool:
	if not _checkpoint_cells.has(cell):
		return false
	var known := PackedStringArray()
	for channel: String in latched:
		if level.data.channels.has(channel):
			known.append(channel)
	checkpoint = level.entity_world_position(cell)
	_bus = ChannelBus.of_latches(known)
	_respawn()
	elapsed = maxf(0.0, clock)
	return true


## Larger is closer to the exit. Levels run toward their door, which is the
## direction every level agrees on -- until a tower, whose climb zig-zags away
## from the door's column and back. A level that says `;! checkpoints route`
## measures it as the moves left to the door along the proved route instead
## (ReachRoute); a place the route does not know is never further on.
func _progress(at: Vector2) -> float:
	if not _route.is_empty():
		var cell := Vector2i(floori(at.x / Level.TILE), floori(at.y / Level.TILE) - 1)
		return -float(_route.get(cell, INF))
	if not _has_goal:
		return at.x
	return -absf(_goal.x - at.x)


## Back on the last checkpoint, behind the cover of the wipe. Every foe still
## standing goes back to its post, every projectile in the air is gone, every
## mechanism is as authored on a new bus that keeps the old one's latches,
## and the rest of the level stays as the prince left it.
func _respawn() -> void:
	for node: Node in _entities.get_children():
		if node is Foe or node is FoeProjectile or node is Mechanism:
			_entities.remove_child(node)
			node.queue_free()
	_bus = ChannelBus.for_level(level.data, _bus)
	for entry: Dictionary in _returning:
		var mark: Dictionary = entry["mark"]
		if not _down.has(EntitySite.post_of(String(mark["kind"]), mark["cell"])):
			_place(mark, int(entry["ordinal"]))
	player.respawn(_doorstep if _doorstep.is_finite() else checkpoint)
	_doorstep = Vector2.INF
	# The same grace as after a hit: a torch can stand on a guard's beat, and
	# the first half-second back is for reading the room, not for paying again.
	player.invulnerable = Tuning.INVULNERABLE_TIME
	camera.setup(player, level.world_size())
	_death_timer = 0.0
	_impact_cooldown = 0.0
	_set_phase(Phase.PLAYING)
	_update_hud(true)
