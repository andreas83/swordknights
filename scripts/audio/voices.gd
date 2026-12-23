class_name Voices
extends RefCounted
## The catalogue: one entry per sound the game can make.
##
## A voice is a name, a recipe (a function below that writes samples with
## Synth) and a spec row that says how loud it should end up and how the
## director is allowed to vary it. AudioDirector bakes all of these into
## AudioStreamWAVs at load; nothing here touches the scene tree, so the
## catalogue can be rendered to .wav or measured in a headless test.
##
## Adding a voice is three edits — a row in `specs()`, a `match` arm in
## `_render()` and a builder function. docs/audio.md walks through it.
##
## Scoring notes. The art direction is a sun-bleached Moorish city, and the
## sound takes the sun, not the shadow. It was written once around the crimson:
## damage low, stone low, everything over a thump. Most voices then had three
## quarters of their energy under 300 Hz, and the game sounded dark. So:
##
## * a low thump is a hint of weight under a sound, never most of it. Only the
##   hard landing, the kill and falling masonry are allowed to be heavy, and
##   they carry a crack on top (tests/unit/test_sound_is_bright.gd);
## * no reverb tails -- decays are dry and short, like sound in open air off
##   pale stone;
## * footfalls and scrapes are filtered noise around 2-4 kHz: sand, not mud;
## * anything metal or precious rings in tune. A clash is steel, but the relic,
##   the door and the secret are bells on the notes of the music's D major;
## * damage is a sharp, short, readable knock, and a death is a phrase that
##   comes to rest, not a dirge.
##
## `peak` is a normalisation target, not a limiter: the mix balance between a
## footstep (0.4) and a hard landing (0.95) is baked into the samples, so the
## director's per-event trim and the bus faders are the only other gain stages.


## The lift every voice gets above AIR_HZ, unless its row says otherwise. Last in
## the chain before saturation, so it is one place to turn the whole game
## brighter or softer.
const AIR_HZ := 3000.0
const AIR_DB := 3.0


## name -> spec. Keys:
##   peak          normalisation target, 0..1 — the baked mix balance
##   db            constant trim applied at playback (default 0)
##   seed          PRNG seed; fixed per voice so the samples never move
##   rate          mix rate for this voice (defaults to Synth.RATE)
##   loop          bake loop points (ambience only)
##   pitch_jitter  +/- fraction of pitch the director may vary per trigger
##   gain_jitter   +/- dB the director may vary per trigger
##   min_gap       seconds before the same voice may retrigger (anti machine-gun)
##   duck          dB to pull the music down by when this plays
##   air           dB of lift above AIR_HZ (default AIR_DB)
static func specs() -> Dictionary:
	return {
		# --- feet and body ---
		"step_run": {
			"peak": 0.40, "seed": 1101, "pitch_jitter": 0.09, "gain_jitter": 2.5,
			"min_gap": 0.055,
		},
		"step_walk": {
			"peak": 0.26, "seed": 1102, "pitch_jitter": 0.08, "gain_jitter": 2.0,
			"min_gap": 0.09,
		},
		"cloth": {
			"peak": 0.22, "seed": 1103, "pitch_jitter": 0.12, "gain_jitter": 3.0,
			"min_gap": 0.07,
		},
		"jump": {
			"peak": 0.52, "seed": 1104, "pitch_jitter": 0.06, "gain_jitter": 1.5,
			"min_gap": 0.06,
		},
		"land_soft": {
			"peak": 0.62, "seed": 1105, "pitch_jitter": 0.07, "gain_jitter": 1.5,
			"min_gap": 0.05,
		},
		"land_hard": {
			"peak": 0.95, "seed": 1106, "pitch_jitter": 0.05, "gain_jitter": 1.0,
			"min_gap": 0.05, "duck": 4.5,
		},
		"ledge_grab": {
			"peak": 0.60, "seed": 1107, "pitch_jitter": 0.06, "gain_jitter": 1.5,
			"min_gap": 0.1,
		},
		"climb": {
			"peak": 0.46, "seed": 1108, "pitch_jitter": 0.07, "gain_jitter": 1.5,
			"min_gap": 0.2,
		},
		"ladder": {
			"peak": 0.38, "seed": 1109, "pitch_jitter": 0.10, "gain_jitter": 2.5,
			"min_gap": 0.1,
		},

		# --- sword and damage ---
		# Every voice here ducks the music: a fight is the one time the player
		# has to hear what happened, and the duck is how the mix says so. The
		# depths rise with the stakes -- a swing, a wound, a clash, a death.
		"sword": {
			"peak": 0.78, "air": 0.0, "seed": 1201, "pitch_jitter": 0.08, "gain_jitter": 1.5,
			"min_gap": 0.07, "duck": 2.5,
		},
		"sword_hit": {
			"peak": 0.86, "seed": 1202, "pitch_jitter": 0.07, "gain_jitter": 1.5,
			"min_gap": 0.05, "duck": 4.0,
		},
		"guard_hit": {
			"peak": 0.80, "seed": 1203, "pitch_jitter": 0.08, "gain_jitter": 2.0,
			"min_gap": 0.05, "duck": 4.0,
		},
		"hurt": {
			"peak": 0.84, "seed": 1204, "pitch_jitter": 0.05, "gain_jitter": 1.0,
			"min_gap": 0.1, "duck": 6.0,
		},
		"die": {
			"peak": 0.95, "seed": 1205, "pitch_jitter": 0.02, "gain_jitter": 0.0,
			"min_gap": 0.5, "duck": 12.0,
		},
		# The duel's steel, and the kill in both modes (docs/audio.md, "The
		# mix"). A clash is two blades meeting and neither giving; a disarm is
		# one of them leaving a hand; a kill is the blow that ends someone.
		"clash": {
			"peak": 0.92, "seed": 1206, "pitch_jitter": 0.05, "gain_jitter": 1.0,
			"min_gap": 0.05, "duck": 5.0,
		},
		"disarm": {
			"peak": 0.90, "seed": 1207, "pitch_jitter": 0.04, "gain_jitter": 1.0,
			"min_gap": 0.2, "duck": 6.0,
		},
		"slow_in": {
			"peak": 0.6, "seed": 1209, "pitch_jitter": 0.0, "gain_jitter": 0.0,
			"min_gap": 1.0,
		},
		"slow_out": {
			"peak": 0.5, "seed": 1210, "pitch_jitter": 0.0, "gain_jitter": 0.0,
			"min_gap": 1.0,
		},
		"bonk": {
			"peak": 0.88, "seed": 1211, "pitch_jitter": 0.04, "gain_jitter": 0.5,
			"min_gap": 0.1, "duck": 6.0,
		},
		# A severed head with something to say (scripts/world/gerald.gd).
		"mutter": {
			"peak": 0.55, "seed": 1212, "pitch_jitter": 0.1, "gain_jitter": 0.5,
			"min_gap": 0.3,
		},
		"kill": {
			"peak": 0.95, "seed": 1208, "pitch_jitter": 0.04, "gain_jitter": 0.5,
			"min_gap": 0.15, "duck": 10.0,
		},

		# --- world ---
		"relic": {
			"peak": 0.70, "seed": 1301, "pitch_jitter": 0.03, "gain_jitter": 1.0,
			"min_gap": 0.08, "duck": 2.0,
		},
		"exit": {
			"peak": 0.72, "seed": 1302, "pitch_jitter": 0.02, "gain_jitter": 0.0,
			"min_gap": 0.4, "duck": 3.0,
		},
		"level_complete": {
			"peak": 0.86, "seed": 1303, "pitch_jitter": 0.0, "gain_jitter": 0.0,
			"min_gap": 1.0, "duck": 8.0,
		},
		"secret": {
			"peak": 0.74, "seed": 1304, "pitch_jitter": 0.0, "gain_jitter": 0.0,
			"min_gap": 0.6, "duck": 5.0,
		},
		"masonry": {
			"peak": 0.88, "seed": 1305, "pitch_jitter": 0.06, "gain_jitter": 1.0,
			"min_gap": 0.2, "duck": 4.0,
		},
		# Counterweights (docs/campaign.md): a lift's haul and rattle, a gate's
		# chain, and the five ticks of a counterweight's last second. Short
		# enough to tick every 12 frames without smearing into one.
		"chain": {
			"peak": 0.55, "seed": 1306, "pitch_jitter": 0.08, "gain_jitter": 1.5,
			"min_gap": 0.05,
		},
		# The Caracal (docs/campaign.md): the hiss under its crouch, the one
		# sound in its tell that nothing else in the game makes, and the yowl
		# it dies with. Nothing in the catalogue is a throat, so both are new.
		"hiss": {
			"peak": 0.46, "air": 0.0, "seed": 1701, "pitch_jitter": 0.06, "gain_jitter": 1.5,
			"min_gap": 0.2,
		},
		"yowl": {
			"peak": 0.62, "seed": 1702, "pitch_jitter": 0.05, "gain_jitter": 1.0,
			"min_gap": 0.3,
		},
		# The goose (scripts/entities/goose.gd).
		"honk": {
			"peak": 0.7, "seed": 1703, "pitch_jitter": 0.05, "gain_jitter": 1.0,
			"min_gap": 0.1,
		},
		# The Glassbearer (docs/campaign.md): the aim's rising whine, which is
		# his telegraph and so is never jittered off its pitch, and his glass
		# breaking when he dies.
		"glass_charge": {
			"peak": 0.4, "seed": 1401, "pitch_jitter": 0.0, "gain_jitter": 0.0,
			"min_gap": 0.3,
		},
		"shatter": {
			"peak": 0.6, "seed": 1402, "pitch_jitter": 0.05, "gain_jitter": 1.0,
			"min_gap": 0.2,
		},
		# The owl (docs/campaign.md, "The owl"): a cat's throat is not a
		# bird's, and a hunter that is heard before it is seen is a hunter that
		# can be read in the dark.
		"hoot": {
			"peak": 0.5, "seed": 1307, "pitch_jitter": 0.03, "gain_jitter": 1.5,
			"min_gap": 0.4,
		},

		# --- interface ---
		"ui_move": {
			"peak": 0.42, "seed": 1401, "pitch_jitter": 0.05, "gain_jitter": 1.0,
			"min_gap": 0.05,
		},
		"ui_confirm": {
			"peak": 0.58, "seed": 1402, "pitch_jitter": 0.02, "gain_jitter": 0.0,
			"min_gap": 0.1,
		},
		"ui_back": {
			"peak": 0.50, "seed": 1403, "pitch_jitter": 0.02, "gain_jitter": 0.0,
			"min_gap": 0.1,
		},
		"pause_in": {
			"peak": 0.58, "seed": 1404, "pitch_jitter": 0.0, "gain_jitter": 0.0,
			"min_gap": 0.15, "duck": 6.0,
		},
		"pause_out": {
			"peak": 0.54, "seed": 1405, "pitch_jitter": 0.0, "gain_jitter": 0.0,
			"min_gap": 0.15,
		},

		# --- ambience ---
		# The kept sun (scripts/entities/eclipse.gd). One rising tone for every
		# time the King gathers light: at pitch 1 it is the finale's 54-frame
		# gather, at 2 a bolt's 27-frame charge, so the long tell is heard as
		# the short one held twice as long.
		"sun_gather": {
			"peak": 0.62, "seed": 1601, "pitch_jitter": 0.0, "gain_jitter": 0.0,
			"min_gap": 0.2,
		},
		"sunrise": {
			"peak": 0.8, "seed": 1602, "pitch_jitter": 0.0, "gain_jitter": 0.0,
			"min_gap": 2.0, "duck": 6.0,
		},
		# Half the mix rate: the wind carries nothing above 5 kHz, so this halves
		# the resident memory of the longest effect in the game. Quieter than it
		# was, because it is brighter, and bright noise that never stops is hiss.
		"wind": {
			"peak": 0.30, "db": -17.0, "seed": 1501, "rate": 16000, "loop": true, "air": 0.0,
			"pitch_jitter": 0.0, "gain_jitter": 0.0, "min_gap": 0.0,
		},
	}


## Shorthand the game is allowed to use, so a caller can say `play("land")`
## without knowing that landings come in two weights.
static func aliases() -> Dictionary:
	return {
		"land": "land_soft",
		"step": "step_run",
		"footstep": "step_run",
		"attack": "sword",
		"swing": "sword",
		"hit": "sword_hit",
		"grab": "ledge_grab",
		"mantle": "climb",
		"death": "die",
		"died": "die",
		"pickup": "relic",
		# A thrown sword slapped into a palm: the guard's steel-on-steel thunk,
		# which the duel scene pitches up a little so it is not heard as a parry.
		"catch": "guard_hit",
		"door": "exit",
		"complete": "level_complete",
		"menu_move": "ui_move",
		"menu_confirm": "ui_confirm",
		"menu_back": "ui_back",
		"pause": "pause_in",
		"unpause": "pause_out",
		"resume": "pause_out",
		"ambience": "wind",
	}


static func names() -> PackedStringArray:
	var out := PackedStringArray()
	for name: String in specs():
		out.append(name)
	return out


## Every string the game may hand to AudioDirector.play(). The test walks this
## list and fails if any of it stops resolving.
static func event_names() -> PackedStringArray:
	var out := names()
	for alias: String in aliases():
		out.append(alias)
	return out


static func resolve(event: String) -> String:
	if specs().has(event):
		return event
	var alias: String = aliases().get(event, "")
	return alias


static func spec(name: String) -> Dictionary:
	var resolved := resolve(name)
	return specs().get(resolved, {})


static func rate_of(name: String) -> int:
	return int(spec(name).get("rate", Synth.RATE))


## The finished sample buffer for one voice, after normalisation. Tests and the
## preview renderer measure this; `build()` wraps it for playback.
static func build_buffer(name: String) -> PackedFloat32Array:
	var resolved := resolve(name)
	var row: Dictionary = specs().get(resolved, {})
	if row.is_empty():
		push_warning("Voices: unknown voice '%s'" % name)
		return PackedFloat32Array()

	var rate := int(row.get("rate", Synth.RATE))
	var buf := _render(resolved, rate, int(row.get("seed", 1)))
	Synth.remove_dc(buf)
	# A 35 Hz highpass on everything. Nothing in this game is meant to be felt
	# rather than heard, a phone speaker reproduces none of it, and infrasonic
	# energy from an asymmetric square or a swept membrane only eats headroom
	# that normalisation would then take out of the audible part.
	Synth.one_pole(buf, 35.0, true, rate)
	Synth.air(buf, AIR_HZ, float(row.get("air", AIR_DB)), rate)
	# Stacked layers can poke past full scale; saturate the transient rather
	# than let normalisation pull the whole voice down around one spike.
	Synth.soft_clip(buf, 1.15)
	# Fades before normalisation, so the declared peak is the peak the baked
	# sample actually has even when the loudest moment is the first transient.
	if not bool(row.get("loop", false)):
		Synth.fade_edges(buf, 0.0008, 0.004, rate)
	Synth.normalize(buf, float(row.get("peak", 0.8)))
	return buf


static func build(name: String) -> AudioStreamWAV:
	var resolved := resolve(name)
	var row: Dictionary = specs().get(resolved, {})
	if row.is_empty():
		return null
	var buf := build_buffer(resolved)
	return Synth.to_wav(buf, int(row.get("rate", Synth.RATE)),
		bool(row.get("loop", false)))


## --- recipes ---------------------------------------------------------------

static func _render(name: String, rate: int, seed_value: int) -> PackedFloat32Array:
	match name:
		"step_run": return _step(rate, seed_value, 1.0)
		"step_walk": return _step(rate, seed_value, 0.55)
		"cloth": return _cloth(rate, seed_value)
		"jump": return _jump(rate, seed_value)
		"land_soft": return _land(rate, seed_value, false)
		"land_hard": return _land(rate, seed_value, true)
		"ledge_grab": return _ledge_grab(rate, seed_value)
		"climb": return _climb(rate, seed_value)
		"ladder": return _ladder(rate, seed_value)
		"sword": return _sword(rate, seed_value)
		"sword_hit": return _sword_hit(rate, seed_value)
		"guard_hit": return _guard_hit(rate, seed_value)
		"hurt": return _hurt(rate, seed_value)
		"die": return _die(rate, seed_value)
		"clash": return SteelVoices.clash(rate, seed_value)
		"disarm": return SteelVoices.disarm(rate, seed_value)
		"bonk": return SteelVoices.bonk(rate, seed_value)
		"mutter": return CreatureVoices.mutter(rate, seed_value)
		"kill": return SteelVoices.kill(rate, seed_value)
		"slow_in": return SteelVoices.slow_in(rate, seed_value)
		"slow_out": return SteelVoices.slow_out(rate, seed_value)
		"relic": return GoldVoices.relic(rate, seed_value)
		"exit": return GoldVoices.exit(rate, seed_value)
		"level_complete": return GoldVoices.level_complete(rate, seed_value)
		"secret": return GoldVoices.secret(rate, seed_value)
		"masonry": return _masonry(rate, seed_value)
		"chain": return _chain(rate, seed_value)
		"hiss": return CreatureVoices.hiss(rate, seed_value)
		"yowl": return CreatureVoices.yowl(rate, seed_value)
		"honk": return CreatureVoices.honk(rate, seed_value)
		"glass_charge": return _glass_charge(rate, seed_value)
		"shatter": return _shatter(rate, seed_value)
		"hoot": return CreatureVoices.hoot(rate, seed_value)
		"ui_move": return _ui_move(rate, seed_value)
		"ui_confirm": return _ui_arpeggio(rate, seed_value, true)
		"ui_back": return _ui_arpeggio(rate, seed_value, false)
		"pause_in": return _pause(rate, seed_value, true)
		"pause_out": return _pause(rate, seed_value, false)
		"wind": return _wind(rate, seed_value)
		"sun_gather": return GoldVoices.sun_gather(rate, seed_value)
		"sunrise": return GoldVoices.sunrise(rate, seed_value)
		_: return PackedFloat32Array()


## A boot on warm stone: a short scuff of grit with sand on top, over just
## enough of a knock to have a foot in it. `weight` scales walk down from run.
static func _step(rate: int, seed_value: int, weight: float) -> PackedFloat32Array:
	var buf := Synth.buffer(0.085, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.075, "cutoff": 2900.0 * (0.85 + 0.15 * weight),
		"cutoff_end": 1500.0, "q": 1.2, "decay": 0.05, "curve": 3.2,
		"amp": 0.5 * weight, "seed": seed_value,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.03, "cutoff": 5500.0, "band": "high", "q": 0.6,
		"decay": 0.022, "curve": 2.0, "amp": 0.12 * weight, "seed": seed_value + 7,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.05, "freq": 260.0, "freq_end": 170.0,
		"decay": 0.04, "curve": 2.4, "amp": 0.12 * weight, "attack": 0.002,
	})
	return buf


## Cloak movement: light cotton, not wool. Band-limited noise swept up, quiet
## enough to sit under everything else; the director retriggers it constantly.
static func _cloth(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.14, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.12, "cutoff": 1500.0, "cutoff_end": 3800.0,
		"sweep_curve": 0.7, "q": 0.8, "attack": 0.02, "decay": 0.1, "curve": 1.6,
		"amp": 0.42, "seed": seed_value,
	})
	return buf


## The push-off: air opening upward, and a small rising note inside it so a jump
## feels like a lift rather than a shove. Still no "boing".
static func _jump(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.2, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.16, "cutoff": 1100.0, "cutoff_end": 4800.0,
		"sweep_curve": 0.8, "q": 1.0, "attack": 0.01, "decay": 0.14, "curve": 2.0,
		"amp": 0.42, "seed": seed_value,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.12, "freq": 294.0, "freq_end": 440.0,
		"attack": 0.006, "decay": 0.11, "curve": 2.2, "amp": 0.13,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.05, "cutoff": 2600.0, "cutoff_end": 1700.0,
		"q": 1.2, "decay": 0.04, "curve": 3.0, "amp": 0.24, "seed": seed_value + 3,
	})
	return buf


## Landing. The soft and hard weights are the same instrument at different
## scales so a scaled-by-impact landing reads as one event, not two sounds.
static func _land(rate: int, seed_value: int, hard: bool) -> PackedFloat32Array:
	var length := 0.36 if hard else 0.2
	var buf := Synth.buffer(length, rate)
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.22 if hard else 0.12, "freq": 230.0 if hard else 270.0,
		"freq_end": 78.0 if hard else 150.0, "sweep_curve": 0.6,
		"decay": 0.2 if hard else 0.1, "curve": 2.4,
		"amp": 0.5 if hard else 0.2, "attack": 0.0015,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.13 if hard else 0.08, "cutoff": 2700.0,
		"cutoff_end": 1100.0, "q": 1.0, "decay": 0.11 if hard else 0.07,
		"curve": 2.6, "amp": 0.8 if hard else 0.46, "seed": seed_value,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.05 if hard else 0.03, "cutoff": 5200.0, "band": "high",
		"q": 0.7, "decay": 0.04 if hard else 0.024, "curve": 1.8,
		"amp": 0.4 if hard else 0.12, "seed": seed_value + 11,
	})
	if hard:
		# Chips of stone skittering off, where there used to be a rumble.
		for i: int in 3:
			Synth.add_noise(buf, {
				"rate": rate, "start": 0.09 + 0.07 * float(i), "len": 0.03,
				"cutoff": 4200.0 - 600.0 * float(i), "q": 1.6, "decay": 0.025,
				"curve": 2.0, "amp": 0.2 - 0.05 * float(i), "seed": seed_value + 19 + i,
			})
	return buf


## Hands catching an edge: a bright slap of palms, a knock, and a little cloth.
static func _ledge_grab(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.24, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.09, "cutoff": 4200.0, "cutoff_end": 1500.0,
		"sweep_curve": 1.4, "q": 1.0, "decay": 0.08, "curve": 3.0,
		"amp": 0.55, "seed": seed_value,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.07, "freq": 310.0, "freq_end": 220.0,
		"decay": 0.06, "curve": 2.2, "amp": 0.2,
	})
	Synth.add_noise(buf, {
		"rate": rate, "start": 0.03, "len": 0.16, "cutoff": 1700.0,
		"cutoff_end": 3200.0, "q": 0.8, "attack": 0.02, "decay": 0.14,
		"curve": 1.8, "amp": 0.16, "seed": seed_value + 5,
	})
	return buf


## The mantle: one scrape over the lip that rises as he does, with the grain of
## the stone in it, ending on the foot that plants.
static func _climb(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.34, rate)
	var rng := Synth.Rng.new(seed_value)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.27, "cutoff": 1500.0, "cutoff_end": 3000.0,
		"q": 0.9, "attack": 0.02, "decay": 0.25, "curve": 1.5, "amp": 0.2,
		"seed": seed_value + 90,
	})
	for i: int in 4:
		Synth.add_noise(buf, {
			"rate": rate, "start": 0.01 + float(i) * 0.05,
			"len": 0.08, "cutoff": 2000.0 + rng.unit() * 1800.0,
			"cutoff_end": 1400.0, "q": 1.2, "attack": 0.006, "decay": 0.07,
			"curve": 2.4, "amp": 0.24 + rng.unit() * 0.12, "seed": seed_value + i * 13,
		})
	Synth.add_noise(buf, {
		"rate": rate, "start": 0.25, "len": 0.06, "cutoff": 2600.0, "cutoff_end": 1500.0,
		"q": 1.2, "decay": 0.05, "curve": 2.6, "amp": 0.24, "seed": seed_value + 77,
	})
	return buf


## A wooden rung: a hard, heavily damped pluck, which is a tap with a pitch.
static func _ladder(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.1, rate)
	Synth.add_pluck(buf, {
		"rate": rate, "len": 0.095, "freq": 587.33, "decay": 0.08,
		"brightness": 0.85, "amp": 0.5, "seed": seed_value, "release": 0.03,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.02, "cutoff": 3400.0, "q": 0.8, "decay": 0.016,
		"curve": 2.0, "amp": 0.2, "seed": seed_value + 3,
	})
	return buf


## The sword: a silk rip. The air opens up to 6 kHz and closes again, and one
## high thread of steel sings through it. The old one fell three octaves to
## 700 Hz, and a falling whistle is something being dropped.
static func _sword(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.28, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.07, "cutoff": 2400.0, "cutoff_end": 6000.0,
		"q": 1.6, "attack": 0.004, "decay": 0.066, "curve": 1.2, "amp": 0.6,
		"seed": seed_value,
	})
	Synth.add_noise(buf, {
		"rate": rate, "start": 0.035, "len": 0.19, "cutoff": 5600.0, "cutoff_end": 1900.0,
		"sweep_curve": 1.2, "q": 1.8, "attack": 0.012, "decay": 0.17,
		"curve": 2.0, "amp": 0.6, "seed": seed_value + 9,
	})
	Synth.add_tone(buf, {
		"rate": rate, "start": 0.01, "len": 0.24, "freq": 3520.0, "freq_end": 3140.0,
		"attack": 0.01, "decay": 0.22, "curve": 2.8, "amp": 0.11,
	})
	Synth.add_tone(buf, {
		"rate": rate, "start": 0.01, "len": 0.18, "freq": 2349.3, "freq_end": 2093.0,
		"attack": 0.008, "decay": 0.16, "curve": 2.8, "amp": 0.12,
	})
	return buf


## Steel on steel, turned aside: a crack and a clear high ring. Two pairs of
## partials a few hertz apart, so it shimmers for its fifth of a second.
static func _sword_hit(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.4, rate)
	var partials := [1760.0, 1768.0, 2794.0, 4186.0, 4200.0, 6100.0]
	var gains := [0.3, 0.24, 0.32, 0.2, 0.16, 0.1]
	for i: int in partials.size():
		Synth.add_tone(buf, {
			"rate": rate, "len": 0.36, "freq": float(partials[i]),
			"freq_end": float(partials[i]) * 0.995, "decay": 0.34 - 0.035 * float(i),
			"curve": 2.6, "amp": float(gains[i]), "attack": 0.001,
		})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.04, "cutoff": 5200.0, "band": "high", "q": 0.8,
		"decay": 0.03, "curve": 2.0, "amp": 0.42, "seed": seed_value,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.05, "cutoff": 1900.0, "cutoff_end": 1200.0, "q": 1.4,
		"decay": 0.04, "curve": 2.2, "amp": 0.3, "seed": seed_value + 4,
	})
	return buf


## Sword into a guard: a slap through cloth and a wooden knock, no ring. The one
## blow with no metal in it, which is how it is told from sword_hit -- by its
## material, not by being darker.
static func _guard_hit(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.24, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.07, "cutoff": 3400.0, "cutoff_end": 1700.0,
		"q": 1.2, "decay": 0.06, "curve": 2.2, "amp": 0.75, "seed": seed_value + 5,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.12, "cutoff": 1700.0, "cutoff_end": 900.0,
		"q": 1.0, "decay": 0.1, "curve": 2.6, "amp": 0.45, "seed": seed_value,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.11, "freq": 520.0, "freq_end": 350.0,
		"shape": Synth.SHAPE_TRIANGLE, "attack": 0.002, "decay": 0.09,
		"curve": 2.4, "amp": 0.34,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.12, "freq": 230.0, "freq_end": 140.0,
		"sweep_curve": 0.7, "decay": 0.1, "curve": 2.4, "amp": 0.24,
	})
	return buf


## Taking a hit: a sharp smack and a short falling cry, F sharp to D, on a
## triangle. It was a square wave sliding down under a 110 Hz drone; this says
## "that cost you" and gets out of the way.
static func _hurt(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.32, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.09, "cutoff": 3200.0, "cutoff_end": 1400.0,
		"q": 1.0, "decay": 0.08, "curve": 2.4, "amp": 0.7, "seed": seed_value,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.28, "freq": 740.0, "freq_end": 587.33,
		"sweep_curve": 0.5, "shape": Synth.SHAPE_TRIANGLE,
		"attack": 0.003, "decay": 0.26, "curve": 2.2, "amp": 0.36,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.2, "freq": 1480.0, "freq_end": 1174.66,
		"sweep_curve": 0.5, "attack": 0.003, "decay": 0.18, "curve": 2.4, "amp": 0.18,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.12, "freq": 240.0, "freq_end": 150.0,
		"decay": 0.1, "curve": 2.0, "amp": 0.18,
	})
	return buf


## Death: the blow, then the music's own string walking down A, F sharp, E and
## resting on D. A phrase that ends, so the player is let go of rather than
## mourned over -- he will be back at the torch in a moment. Fits inside
## Game.DEATH_HOLD.
static func _die(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(1.5, rate)
	SteelVoices.blow(buf, rate, seed_value + 11, 1.0)
	var steps := [880.0, 739.99, 659.26, 587.33]
	for i: int in steps.size():
		var start := 0.14 + float(i) * 0.16
		var last := i == steps.size() - 1
		Synth.add_pluck(buf, {
			"rate": rate, "start": start, "len": 1.45 - start, "freq": float(steps[i]),
			"decay": 0.8 if last else 0.4, "brightness": 0.75,
			"amp": 0.42 - 0.04 * float(i), "seed": seed_value + i, "release": 0.3,
		})
		Synth.add_tone(buf, {
			"rate": rate, "start": start, "len": 0.5 if last else 0.24,
			"freq": float(steps[i]), "shape": Synth.SHAPE_TRIANGLE, "attack": 0.012,
			"decay": 0.48 if last else 0.22, "curve": 2.2, "amp": 0.13,
			"vibrato_hz": 5.5, "vibrato_cents": 14.0,
		})
	return buf


## Masonry giving way: a crack, the fill pouring out as dry rubble, and the last
## few stones landing. Heavy because it is a wall, but plaster and sandstone.
static func _masonry(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.8, rate)
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.2, "freq": 170.0, "freq_end": 90.0,
		"attack": 0.002, "decay": 0.18, "curve": 2.2, "amp": 0.3,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.04, "cutoff": 4600.0, "band": "high", "q": 0.7,
		"decay": 0.03, "curve": 1.8, "amp": 0.34, "seed": seed_value + 2,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.5, "cutoff": 2500.0, "cutoff_end": 800.0,
		"q": 0.9, "attack": 0.004, "decay": 0.46, "curve": 2.0, "amp": 0.55,
		"seed": seed_value,
	})
	for i: int in 5:
		var start := 0.2 + float(i) * 0.09 + float(i % 2) * 0.03
		Synth.add_noise(buf, {
			"rate": rate, "start": start, "len": 0.05, "cutoff": 3400.0 - 350.0 * i,
			"q": 1.5, "attack": 0.002, "decay": 0.04, "curve": 2.0,
			"amp": 0.36 - 0.05 * i, "seed": seed_value + 7 * (i + 1),
		})
	return buf


## Bright links over a drum: one knocking the next. Karplus-Strong on a short
## delay -- plucks pitched so high their strings are a few dozen samples long
## -- rings like struck metal and stops dry, two links a hair apart. The cue
## pitches it: down for a gate's haul, up for a lift's rattle, and a
## counterweight's last second is five of them.
static func _chain(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.12, rate)
	Synth.add_pluck(buf, {
		"rate": rate, "len": 0.11, "freq": 1480.0, "decay": 0.08,
		"brightness": 0.95, "amp": 0.5, "seed": seed_value, "release": 0.03,
	})
	Synth.add_pluck(buf, {
		"rate": rate, "start": 0.012, "len": 0.095, "freq": 2217.5, "decay": 0.06,
		"brightness": 0.9, "amp": 0.34, "seed": seed_value + 5, "release": 0.03,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.015, "cutoff": 4200.0, "q": 0.9, "decay": 0.012,
		"curve": 2.0, "amp": 0.22, "seed": seed_value + 9,
	})
	return buf


## A burning glass gathering the sun: a sine swept 900 to 1800 Hz over the
## 27 frames of the aim -- an octave, rising, so it is heard as "now" the way
## the sentinel's raise is seen -- with a fifth above it a little behind, for
## the edge of glass rather than a whistle. The pitch climbs while the level
## falls away, so the rise is what is heard and the shot lands on its end.
## The cue stretches it for LONGER WARNINGS by pitching it down, so it still
## ends on the shot.
static func _glass_charge(rate: int, _seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.47, rate)
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.45, "freq": 900.0, "freq_end": 1800.0, "sweep_curve": 1.0,
		"amp": 0.32, "attack": 0.03, "decay": 0.44, "curve": 1.1,
		"vibrato_hz": 11.0, "vibrato_cents": 12.0,
	})
	Synth.add_tone(buf, {
		"rate": rate, "start": 0.08, "len": 0.37, "freq": 1350.0, "freq_end": 2700.0,
		"amp": 0.16, "attack": 0.06, "decay": 0.36, "curve": 1.1,
	})
	return buf


## His glass breaking: a high crack of noise, then a scatter of bright
## plucks -- shards ringing off stone -- at uneven times, each a little lower
## than the last. The ladder's pluck again, very high and very short.
static func _shatter(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.55, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.06, "cutoff": 5200.0, "cutoff_end": 2600.0, "q": 1.4,
		"decay": 0.05, "curve": 2.2, "amp": 0.6, "seed": seed_value,
	})
	var times := [0.02, 0.07, 0.13, 0.2, 0.29, 0.38]
	for i: int in times.size():
		Synth.add_pluck(buf, {
			"rate": rate, "start": times[i], "len": 0.12, "freq": 3400.0 - 260.0 * i,
			"decay": 0.06, "brightness": 0.98, "amp": 0.34 - 0.04 * i,
			"seed": seed_value + 3 + i, "release": 0.02,
		})
	return buf


## Menu cursor: a light tick, like a fingernail on glass-topped wood. Short
## enough to hold a key down against.
static func _ui_move(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.075, rate)
	Synth.add_pluck(buf, {
		"rate": rate, "len": 0.07, "freq": 1174.66, "decay": 0.06,
		"brightness": 0.7, "amp": 0.5, "seed": seed_value, "release": 0.025,
	})
	return buf


## Confirm rises a fifth, D to A; back falls it. Same instrument, inverted
## gesture, with a small bell on the note it arrives at.
static func _ui_arpeggio(rate: int, seed_value: int, rising: bool) -> PackedFloat32Array:
	var buf := Synth.buffer(0.36, rate)
	var notes := [587.33, 880.0] if rising else [880.0, 587.33]
	for i: int in notes.size():
		Synth.add_pluck(buf, {
			"rate": rate, "start": float(i) * 0.07, "len": 0.34 - float(i) * 0.07,
			"freq": float(notes[i]), "decay": 0.3, "brightness": 0.75,
			"amp": 0.42 if i == 0 else 0.34, "seed": seed_value + i,
			"release": 0.12,
		})
	Synth.add_bell(buf, {
		"rate": rate, "start": 0.07, "freq": float(notes[1]) * 2.0, "decay": 0.24,
		"amp": 0.12 if rising else 0.07,
	})
	return buf


## Pause: a page turned one way, and back for resume, on two notes that swap
## places, so the two bracket the pause rather than repeating.
static func _pause(rate: int, seed_value: int, closing: bool) -> PackedFloat32Array:
	var buf := Synth.buffer(0.34, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.2,
		"cutoff": 4200.0 if closing else 1500.0,
		"cutoff_end": 1500.0 if closing else 4200.0,
		"q": 1.0, "attack": 0.012, "decay": 0.18, "curve": 2.0, "amp": 0.24,
		"seed": seed_value,
	})
	var notes := [880.0, 587.33] if closing else [587.33, 880.0]
	for i: int in notes.size():
		Synth.add_pluck(buf, {
			"rate": rate, "start": 0.09 * float(i), "len": 0.22, "freq": float(notes[i]),
			"decay": 0.2, "brightness": 0.65, "amp": 0.42 - 0.08 * float(i),
			"seed": seed_value + 2 + i, "release": 0.08,
		})
	return buf


## A warm breeze over a rooftop: overlapping breaths of band-passed noise at
## drifting cutoffs, over a thin steady bed, then crossfaded into a seamless
## loop. No oscillator anywhere, so it never reads as a pad.
static func _wind(rate: int, seed_value: int) -> PackedFloat32Array:
	var raw := 4.4
	var buf := Synth.buffer(raw, rate)
	var rng := Synth.Rng.new(seed_value)

	for i: int in 11:
		var start := rng.unit() * (raw - 1.3)
		var length := 0.7 + rng.unit() * 0.9
		var base := 800.0 + rng.unit() * 1300.0
		Synth.add_noise(buf, {
			"rate": rate, "start": start, "len": length, "cutoff": base,
			"cutoff_end": base * (0.65 + rng.unit() * 0.9), "q": 0.9,
			"attack": length * 0.45, "decay": length, "curve": 1.2,
			"amp": 0.18 + rng.unit() * 0.22, "seed": seed_value + 17 * (i + 1),
		})
	# The bed, so the gaps between breaths are not silence.
	Synth.add_noise(buf, {
		"rate": rate, "len": raw, "cutoff": 700.0, "q": 0.6,
		"env": "asr", "attack": 0.4, "release": 0.4, "amp": 0.16,
		"seed": seed_value + 101,
	})
	return Synth.crossfade_loop(buf, 0.9, rate)
