# Audio

No audio files. The terrain atlas is generated from the palette, the skyline
from a seed, the character from polygons — and every sound in the game is
computed from numbers at load time. There is no `.wav`, `.ogg` or `.mp3`
anywhere in the build, no importer settings for audio, and no
`default_bus_layout.tres`.

```
scripts/audio/
  synth.gd ............ oscillators, filtered noise, plucked strings, envelopes
  voices.gd ........... the catalogue: one entry per sound the game can make
  gold_voices.gd ...... good news: relic, door, secret, level end, the kept sun
  steel_voices.gd ..... the catalogue's fight recipes: clash, disarm, kill, the blow
  creature_voices.gd .. throats: the cat's hiss and yowl, the owl's hoot, a severed head's mutter, the goose
  music.gd ............ the procedural loop, in two stems
  world_score.gd ...... a loop and an air for each world of its own look
  audio_director.gd ... autoload: buses, player pool, variation, ducking
  player_audio.gd ..... the character's body — footsteps, cloth, sword, damage
  fighter_audio.gd .... a duellist's body — the thrust, the clash, the disarm, the kill
  mix.gd .............. the gain law: music trim, mood, duck, drive (read by both below)
  mix_render.gd ....... the mix rendered offline and measured as a phone plays it
  audio_settings.gd ... volumes and mute, persisted to user://
  render_previews.gd .. writes and measures docs/audio/*.wav (a tool, not a build input)
```

## Playing a sound

```gdscript
AudioDirector.play("land", {"pitch": 1.2})
AudioDirector.play("relic")
AudioDirector.set_intensity(0.8)   # raises the music
AudioDirector.duck(6.0)            # pull the music down for a moment
```

`play()` takes `pitch`, `volume_db`, `vary` (set `false` to defeat the random
variation) and `force` (ignore the voice's minimum gap). It returns the player,
or `null` when the sound was deliberately dropped — muted, throttled, still
baking, or waiting for a browser gesture. Dropping is normal; never assume a
return value.

Event names are the voice names in `Voices.specs()`, plus the shorthand in
`Voices.aliases()` (`land`, `step`, `attack`, `hit`, `grab`, `death`, `pickup`,
`door`, `complete`, `menu_move`, `menu_confirm`, `menu_back`, `pause`,
`unpause`, `ambience`). `tests/audio_director_test.gd` fails if any of them
stops resolving.

## The synthesis approach

Four primitives in `synth.gd`, all writing float samples into a
`PackedFloat32Array`:

| Primitive | What it is | What it buys |
| --- | --- | --- |
| `add_tone` | oscillator (sine/triangle/square/saw) with an exponential pitch sweep, vibrato and an AD or ASR envelope | bodies, thumps, drones, the sword's falling whistle |
| `add_noise` | white noise through a resonant zero-delay-feedback state variable filter whose cutoff can sweep | every footstep, scrape, gust and cloth movement |
| `add_pluck` | Karplus–Strong: a noise-filled delay line, averaged and damped as it circulates | the oud, wooden ticks, struck brass |
| envelopes | `env_ad` (percussive) and `env_asr` (held) | the difference between a step and a drone |

A voice is a handful of those stacked at offsets, then put through one fixed
chain in `Voices.build_buffer()`: remove DC, highpass at 35 Hz, `tanh`
saturation, fade the edges, normalise to the voice's declared peak. Baking with
`Synth.to_wav()` produces a mono 16-bit `AudioStreamWAV` held in memory — not
a stream. A phone decodes nothing, seeks nothing, and the download carries no
audio at all.

Three rules make this work as engineering rather than as noise:

**Determinism.** Noise comes from `Synth.Rng`, a seeded xorshift32, never from
`randf()`. The same parameters always produce byte-identical samples. Without
that, the committed previews would be fiction and nothing could be tested.

**Explicit levels.** `normalize()` is called once per voice with the `peak`
from its spec row. The mix balance — a footstep at 0.40, a hard landing at
0.95 — is therefore baked into the samples, and the only other gain stages are
the director's per-event trim and the bus faders.

**Variation at playback, not at bake.** One sample per voice, played with a
small random pitch and gain offset from its spec. A run cycle fires five
footsteps a second; the identical sample five times a second is a buzz, not
footsteps.

### The sound design

A sun-bleached Moorish city, and the sound takes the sun rather than the
shadow. The first catalogue took the crimson -- "damage is low", stone is a
thud, everything over a thump -- and the owner's verdict was that it sounded too
dark. It measured that way: the hard landing had 98% of its energy under
300 Hz, a wound on a guard 84%, the death 74%, the music 95%. It was rewritten:

* **Bright by default.** A low thump is a hint of weight under a sound, never
  most of it. `Synth.brightness_db()` measures how far the part above 1 kHz
  stands under the whole, and `tests/unit/test_sound_is_bright.gd` holds every
  voice above −8 dB, with a short named list of heavier ones.
* **Air on everything.** `Voices.AIR_DB` lifts each voice above 3 kHz as the
  last step before saturation. It is the one knob that turns the whole game
  brighter or softer; a row's `air` overrides it.
* **32 kHz effects.** At 22 kHz there is nothing above 11, and the filters are
  already closing at 8.
* **Sand, not mud.** Feet, hands and scrapes are noise around 2–4 kHz.
* **Steel shimmers, gold is in tune.** Steel is pairs of partials a few hertz
  apart. The relic, the door, the secret and the sun (`gold_voices.gd`) are the
  music's string with a small bell (`Synth.add_bell`) on D major, the music's
  key, so good news never clashes with the score.
* **Damage is a sharp knock, and a death comes to rest.** `hurt` falls F♯ to D;
  `die` walks A, F♯, E and settles on D on the music's own string. No squares,
  no drone.
* **Still no reverb.** Decays are dry and short.

| Above 1 kHz against the whole, dB | Was | Is |
| --- | --- | --- |
| `land_soft` / `land_hard` | −25.1 / −23.2 | −6.8 / −8.5 |
| `guard_hit` | −15.9 | −5.8 |
| `hurt` / `die` / `kill` | −13.9 / −13.9 / −12.2 | −7.7 / −6.1 / −5.3 |
| `exit` / `level_complete` | −14.9 / −12.0 | −5.7 / −6.6 |
| `jump` | −13.7 | −5.2 |
| `step_run` | −8.5 | −3.4 |
| music bed | −26.9 | −9.5 |

**In tune.** The other half of "dark" was sour. A plucked string's loop was
rounded to whole samples and left its own filter out of the sum, so every note
was sharp by its own amount: 25, 32, 35 cents, up to 47. The loop now has an
allpass for the fraction of a sample, and every note measures within 2 cents.

### The music

`music.gd` bakes an **alegrías**, the major-key flamenco of Cádiz: the same
coast as the Andalusian cadence in D minor it replaced, in sunlight. Eight
chords of two bars, D, C, G, D, B minor, G, A, D. The C is the flattened seventh
of the old modes; it keeps the tune in the same town as the arches. Sixteen bars
at 100 BPM is a **38.4 second loop**, written as thirty lines of note data.

A plucked oud has the melody, with a grace note a tone below the long notes; the
same string rolls the chords softly under it; a one-note pad is only warmth.
There is no drone.

It is baked as **two stems of identical length**, not two mixes:

* `bed` — melody, chords and pad, always playing;
* `drive` — a light frame drum, handclaps (*palmas*) on 2 and 4, and a reed that
  doubles the tune over bars 13–15.

**What the first phone test taught, and this keeps.** The very first score was
called annoying: busy in every bar, a shaker on every eighth, and as loud as the
swords. So each four bars are a phrase and a rest, nothing goes above the octave,
there is no shaker, the drive is silent at rest and at most 0.5 in a fight
(`PlayerAudio.combat_intensity`; zero while anything in `PlayerAudio.HUSH` is in
the tree), a duel is 5 dB quieter with no drum (`Mix.MOODS`), and the music sits
under a fixed trim the fader cannot undo (`Mix.MUSIC_TRIM_DB`).

`AudioDirector.set_intensity(0..1)` cross-fades the drive over 2.5 seconds,
capped by the mood's ceiling.
Raising the tension costs a volume ramp, not a re-bake, and because both stems
are one loop long and start in the same frame they stay sample-locked.
`PlayerAudio` drives the intensity from the character's state — wounded and in
combat — so the game gets this for free. `FighterAudio` claims the duel's mood
(`GameAudio.set_mood(Mix.MOOD_DUEL, self)`); the claim lasts while the fighter
is in the tree, so leaving a duel can never leave the menu in its mood.

Every looping buffer is one frame longer than its loop, a copy of the first
frame: the engine's mixer reads that far, and on Android reading past the
buffer kills the app (`Synth.to_wav`).

The loop joins seamlessly: notes are rendered into a buffer three seconds
longer than the loop and the tail is then **folded back onto the head**
(`Synth.fold_tail`), so a pluck ringing past the end rings into the start of
the next pass. The wind, which has no note structure, is crossfaded instead
(`Synth.crossfade_loop`). The tests assert the step across the seam is small
enough not to click.

Music runs at 22 kHz and the wind at 16, both mono: about 1.7 MB resident per
stem. The old score saved half of that by having nothing above 5 kHz.

## The mix

The owner played on a phone and said the music was too annoying, the sword
fighting could not be heard and nor could a death. That is a claim about one
sound against another through a small speaker, which no per-voice number can
check, so `MixRender` (`scripts/audio/mix_render.gd`) mixes a scene offline
with the game's own stems, voices, spec trims, faders, mood and duck (all read
from `Mix`, as the director reads them), and measures it **as a phone plays
it**: through a second-order highpass at 400 Hz, below which a phone speaker
reproduces next to nothing. A cue's level is its loudest 50 ms window at the
gain it was played at; the music under it is the 300 ms after it starts.

Two scenes: a duel exchange (thrusts, two clashes, a disarm, a kill) and an
adventure guard fight (swing, wound, the guard's cut parried, a hit taken, the
killing blow, the prince's death). Rendered at the default faders, from 3 s
into the loop.

**Before** (main at d2db068). The duel cued nothing but the catch, so its
exchange was the music alone; the duel rows below are what the existing
voices *would* have measured had anything cued them.

| Scene | Music RMS (full) | Music RMS (phone) | SFX RMS (phone) | Bed, whole loop (phone) |
| --- | --- | --- | --- | --- |
| duel exchange | −17.9 dBFS | −27.4 | silent | −28.5 |
| guard fight (drive 0.71) | −18.1 dBFS | −27.1 | −23.1 | −26.8 |

| Cue | Level (phone) | Music under | Margin |
| --- | --- | --- | --- |
| `sword` (swing) | −13.4 | −26.9 | +13.5 |
| `guard_hit` (wound on a guard) | −25.6 | −26.9 | **+1.3** |
| `sword_hit` (parry) | −11.0 | −29.1 | +18.1 |
| `hurt` | −15.6 | −30.8 | +15.2 |
| `die` | −14.1 | −32.4 | +18.3 |
| a foe's death | — | — | no voice: only the wound |
| duel clash / disarm / kill | — | — | no voice at all |

The wound on a guard — the sound of the prince's blow landing — was all body
(165 Hz and a low band of noise), which on a phone is nothing: it stood 1.3 dB
over the music. Octave bands said the same: `guard_hit` peaked at 125 Hz and
was at the music's level from 1 kHz up.

**After.**

| Scene | Music RMS (full) | Music RMS (phone) | SFX RMS (phone) | Bed, whole loop (phone) |
| --- | --- | --- | --- | --- |
| duel exchange (mood `duel`) | −31.4 dBFS | −45.8 | −22.9 | −45.3 |
| guard fight (drive 0.35) | −26.9 dBFS | −41.2 | −22.9 | −39.9 |

| Cue | Level (phone) | Margin, duck included | Margin, no duck |
| --- | --- | --- | --- |
| `sword` (duel / adventure) | −13.4 | +33 / +29 | +30 / +25 |
| `clash` | −11.6 | +37 | +33 |
| `disarm` | −10.6 | +39 | +33 |
| `kill` (duel / adventure) | −14.9 | +39 / +33 | +29 / +24 |
| `guard_hit` | −20.6 | +22 | +19 |
| `sword_hit` (parry) | −11.0 | +32 | +28 |
| `hurt` | −15.6 | +29 | +24 |
| `die` | −14.6 | +37 | +27 |

**Now**, with the bright catalogue and score (the tables above are the shadow
version's, kept for the argument they settled). The music carries less bass, so
more of it reaches a phone; the trim went from −4 to −6 dB to pay for most of
that, and the blows gained more than the bed did.

| Scene | Music RMS (full) | Music RMS (phone) | SFX RMS (phone) | Bed, whole loop (phone) |
| --- | --- | --- | --- | --- |
| duel exchange | −39.4 dBFS | −44.8 | −21.4 | −42.1 |
| guard fight (drive 0.35) | −34.2 dBFS | −39.0 | −22.1 | −37.0 |

| Cue | Level (phone) | Margin, duck included | Margin, no duck |
| --- | --- | --- | --- |
| `sword` (duel / adventure) | −12.7 | +37 / +33 | +34 / +29 |
| `clash` | −10.4 | +39 | +35 |
| `disarm` | −10.3 | +44 | +38 |
| `kill` (duel / adventure) | −12.7 | +40 / +37 | +31 / +28 |
| `guard_hit` | −16.2 | +29 | +26 |
| `sword_hit` (parry) | −11.1 | +34 | +31 |
| `hurt` | −13.5 | +36 | +31 |
| `die` | −13.3 | +40 | +28 |

`tests/unit/test_mix_margins.gd` holds this: every combat voice at least
15 dB over the loudest bed a fight plays over (the adventure's drum at the
most a fight raises it), every cue of both scenes 15 dB over the music under
it, the duel's bed a mood's trim under the adventure's, the music at rest
under −24 dBFS RMS, and a kill's duck dipping by its spec and recovering. The
line is 15 because the swing — the quietest thing a fight has to be heard
through — was 13 over the old bed and is 25 over the new one. The suite also
fails if a scene cues a voice that does not exist: the render drops an event
it cannot resolve, and a scene of missing voices would otherwise measure the
music alone and pass.

The two scenes as wav (mix, music and SFX separately) come from a scratch tool
that calls `MixRender.render()` and `Synth.to_wav()`; nothing in the build
needs them.

## Adding a voice

Three edits in `scripts/audio/voices.gd`:

1. A row in `specs()` — the peak to normalise to, a fixed `seed`, and how the
   director may vary it (`pitch_jitter`, `gain_jitter`, `min_gap`, `duck`).
2. A `match` arm in `_render()`.
3. The builder itself: stack `Synth.add_*` calls into a buffer and return it.

```gdscript
"torch": {
    "peak": 0.3, "seed": 1601, "pitch_jitter": 0.1,
    "gain_jitter": 2.0, "min_gap": 0.2,
},
```

```gdscript
static func _torch(rate: int, seed_value: int) -> PackedFloat32Array:
    var buf := Synth.buffer(0.3, rate)
    Synth.add_noise(buf, {
        "rate": rate, "len": 0.3, "cutoff": 700.0, "cutoff_end": 1500.0,
        "q": 1.1, "attack": 0.05, "decay": 0.28, "amp": 0.4,
        "seed": seed_value,
    })
    return buf
```

Then add a length budget to `MAX_SECONDS` in `tests/audio_synth_test.gd`,
re-render the previews and listen:

```bash
godot --headless --path . --script scripts/audio/render_previews.gd
godot --headless --path . --script tests/audio_synth_test.gd
```

The synth test compares the committed `.wav` files against freshly synthesised
samples, so a change that is not re-rendered fails rather than leaving the
documentation lying.

## Verifying without ears

Build machines here have no audio device: ALSA fails, Godot falls back to its
dummy driver, and nobody — human or agent — can listen. So the checks a pair of
ears would make are made numerically.

`render_previews.gd` prints length, mix rate, peak, RMS and DC offset for every
voice, and `tests/audio_synth_test.gd` turns those into assertions: a per-voice
length budget, peak within 0.01 of the declared target and never above 0.98,
RMS above a silence floor and below the peak, |DC| under 0.002, and an
eight-window envelope whose tail has dropped to under half the attack. The
music stems additionally have to be the same length to the sample, and the step
across the loop seam has to stay below 0.08.

That catches the failures that matter without listening: a two-second footstep,
a voice clipping at full scale, a buffer that came out silent, a filter railed
to DC, a loop that clicks, a stem pair that drifts apart.

Two real bugs were found exactly this way and are worth knowing about:

* The first `add_noise` used a naive Chamberlin state variable filter, which is
  only stable while the cutoff stays well below Nyquist. The 4–5 kHz bands that
  give the footsteps their grit blew it up into a DC rail — inaudible on a
  phone, and a measured DC offset of −0.27 on a voice whose other samples were
  tiny. It is now a zero-delay-feedback topology, stable at any cutoff.
* Karplus–Strong circulates whatever DC its excitation had, because the
  averaging filter in the loop has unity gain at DC. Every pluck carried a
  thump under the pitch until the delay line was centred before plucking.

**Known cosmetic artifact.** Godot reports `ObjectDB instances leaked at exit`
whenever an `AudioStreamPlayer` still holds a live playback as the engine shuts
down: `stop()` only queues the playback for removal on the AudioServer's next
mix, and at shutdown that mix never comes. Two places hit it, neither of them a
defect:

* the game at exit, with three playbacks — the two music stems and the wind,
  which are playing by design. It reproduces with nothing but a bare
  `AudioStreamPlayer` and a looping stream, so no amount of cleanup in
  `_exit_tree` prevents it. The director stops its players and drops its
  streams there anyway.
* `tests/audio_director_test.gd`, which fires several dozen one-shots inside a
  two-frame headless run. The test says so on its last line.

### The previews

`docs/audio/` holds one `.wav` per voice, the two music stems, and a 42-second
excerpt of the music with the intensity ramped from the bed alone up to the
full ensemble. They are **documentation for a human ear, not build inputs**:
the directory carries a `.gdignore` so Godot never imports them, and nothing in
the game loads anything from there.

```
| voice | s | rate | peak | rms | dc | file kB |
| --- | --- | --- | --- | --- | --- | --- |
| step_run | 0.085 | 32000 | 0.400 | 0.0545 | -0.00004 | 5 |
| step_walk | 0.085 | 32000 | 0.260 | 0.0360 | -0.00003 | 5 |
| cloth | 0.140 | 32000 | 0.220 | 0.0418 | -0.00000 | 8 |
| jump | 0.200 | 32000 | 0.520 | 0.0914 | -0.00001 | 12 |
| land_soft | 0.200 | 32000 | 0.620 | 0.0676 | -0.00003 | 12 |
| land_hard | 0.360 | 32000 | 0.950 | 0.1438 | +0.00004 | 22 |
| ledge_grab | 0.240 | 32000 | 0.600 | 0.0621 | -0.00001 | 15 |
| climb | 0.340 | 32000 | 0.460 | 0.0694 | -0.00000 | 21 |
| ladder | 0.100 | 32000 | 0.380 | 0.0398 | -0.00012 | 6 |
| sword | 0.280 | 32000 | 0.780 | 0.1375 | -0.00009 | 17 |
| sword_hit | 0.400 | 32000 | 0.860 | 0.1477 | +0.00004 | 25 |
| guard_hit | 0.240 | 32000 | 0.800 | 0.1017 | -0.00002 | 15 |
| hurt | 0.320 | 32000 | 0.840 | 0.1336 | +0.00024 | 20 |
| die | 1.500 | 32000 | 0.950 | 0.0734 | +0.00002 | 93 |
| clash | 0.300 | 32000 | 0.920 | 0.1529 | -0.00017 | 18 |
| disarm | 0.620 | 32000 | 0.900 | 0.1232 | -0.00004 | 38 |
| kill | 0.720 | 32000 | 0.950 | 0.0952 | +0.00004 | 45 |
| relic | 0.600 | 32000 | 0.700 | 0.1391 | -0.00003 | 37 |
| exit | 1.100 | 32000 | 0.720 | 0.0956 | -0.00000 | 68 |
| level_complete | 1.900 | 32000 | 0.860 | 0.1163 | +0.00001 | 118 |
| secret | 1.200 | 32000 | 0.740 | 0.1279 | -0.00002 | 75 |
| masonry | 0.800 | 32000 | 0.880 | 0.0894 | +0.00001 | 50 |
| chain | 0.120 | 32000 | 0.550 | 0.0626 | -0.00013 | 7 |
| hiss | 0.260 | 32000 | 0.460 | 0.0954 | -0.00000 | 16 |
| yowl | 0.420 | 32000 | 0.620 | 0.1727 | -0.00101 | 26 |
| honk | 0.300 | 32000 | 0.700 | 0.1690 | -0.00009 | 18 |
| glass_charge | 0.470 | 32000 | 0.400 | 0.1505 | -0.00000 | 29 |
| shatter | 0.550 | 32000 | 0.600 | 0.0433 | -0.00002 | 34 |
| mutter | 0.720 | 32000 | 0.550 | 0.1062 | -0.00080 | 45 |
| hoot | 0.500 | 32000 | 0.500 | 0.1507 | -0.00011 | 31 |
| ui_move | 0.075 | 32000 | 0.420 | 0.0431 | -0.00009 | 4 |
| ui_confirm | 0.360 | 32000 | 0.580 | 0.0656 | -0.00005 | 22 |
| ui_back | 0.360 | 32000 | 0.500 | 0.0451 | -0.00002 | 22 |
| pause_in | 0.340 | 32000 | 0.580 | 0.0611 | -0.00001 | 21 |
| pause_out | 0.340 | 32000 | 0.540 | 0.0469 | -0.00002 | 21 |
| sun_gather | 0.900 | 32000 | 0.620 | 0.1556 | -0.00010 | 56 |
| sunrise | 2.800 | 32000 | 0.800 | 0.1536 | -0.00011 | 175 |
| wind | 3.500 | 16000 | 0.300 | 0.0602 | -0.00000 | 109 |
| music_excerpt | 42.000 | 22050 | 0.920 | 0.0797 | -0.00000 | 1808 |
| music_bed | 38.400 | 22050 | 0.800 | 0.0963 | -0.00004 | 1653 |
| music_drive | 38.400 | 22050 | 0.550 | 0.0604 | +0.00000 | 1653 |
```

## The character

`PlayerAudio` is a node under `Player`, the same shape as `PlayerArt`: it reads
the parent's state, owns one concern, and nothing in gameplay reads it back.
Remove it and the game is silent but otherwise identical. It needs no changes
to `player.gd` — everything hangs off the existing signals and public state.

Footsteps are **not on a timer**. `PlayerArt` swings the legs with
`sin(state_time * 16)` when running and `sin(state_time * 9)` when walking, so
a foot lands every half cycle of that same wave. `PlayerAudio` watches
`state_time` cross each multiple of π and fires there: 5.09 steps a second
running, 2.87 walking, and a state change restarts the cadence instead of
landing a step mid-stride. Step volume also scales with the actual
`velocity.x`, so the first strides out of idle are lighter than full sprint.

| Event | Sound |
| --- | --- |
| `RUN` / `WALK` cadence | `step_run` / `step_walk`, with cloth every other stride |
| `LADDER` cadence, while moving | `ladder` (a wooden rung) |
| `jumped` | `jump` |
| `landed(impact)` | `land_soft` or `land_hard` above `Tuning.HARD_LAND_SPEED`, with volume from −15 dB and pitch from 1.14 scaled by impact |
| `landed` from a fatal fall (`Player.is_fallen()`) | `land_hard` at pitch 0.68 and +2 dB, `masonry` at 0.6 and −8 dB under it, `cloth` at −1 dB; then `died` adds `die`. Every survivable landing from five tiles down hits at the same speed and sounds the same at 0.92, so this one is pitched apart from all of them |
| `grabbed_ledge` | `ledge_grab` |
| entering `CLIMB_UP` | `climb` |
| `attacked` | `sword` |
| `hurt(remaining)` | `hurt`, pitched down as health drops |
| `died` | `die`, which now opens on the same blow as `kill` |
| entering JUMP/FALL/TURN/CROUCH/LAND/HANG/CLIMB_UP/ATTACK | `cloth`, at a per-state trim |

A foe's death is not the character's to sound: `Bloodshed`
(`scripts/world/bloodshed.gd`) hears every foe's `defeated` and plays `kill`
with the blood, on top of the wound `Game` already plays for the blow.

## The duel

`FighterAudio` is the duel's `PlayerAudio`: a child of `Fighter` in
`scenes/fighter.tscn`, reading the fighter and writing nothing. Before it the
only cue anywhere in `scripts/duel/` was the catch.

| Event | Sound |
| --- | --- |
| entering `THRUSTING` | `sword` |
| entering `DIVEKICK` / `SWEEP` / `POUND` / `ROLLING` / `SNATCH` | `jump` low, `sword` low and soft, `cloth` |
| `clashed` | `clash` (both fighters emit it; the voice's min gap plays it once) |
| `disarmed` | `disarm`: the clash, a lower ring, the blade landing on stone |
| `knocked_down` | `guard_hit` at 0.85 |
| `blade_thrown` | `sword` at 0.7 |
| `died`, unless `replaying` | `kill` |
| slow motion on, off (`SlowSound`, in the scene) | `slow_in`, `slow_out` |

Seat two is pitched a whole tone under seat one, so two thrusts in the air are
still two people. The presentation signals are already silent while the match
replays a mispredicted frame; `died` is not, so it is heard only when the
fighter is not `replaying`, exactly as `FighterArt`'s flash is.
`tests/unit/test_fighter_audio.gd`.

A landing below 40 px/s is silent — stepping off a kerb should not thud — and
the soft and hard voices are the same instrument at two scales, so a landing
scaled by impact reads as one event rather than as two different sounds.

The autoload is resolved with `get_node_or_null("/root/AudioDirector")`, so the
character scene still works in a test or a tool with no autoloads registered.

## Settings

`AudioSettings` keeps master / music / SFX volume as linear 0–1 values and a
mute flag in `user://audio.cfg`, and converts to the bus faders itself
(`linear_to_db`, with anything at or below 0.001 going to −60 dB). A settings
screen can read and write it without touching the mixer. The music defaults to
0.5.

The file is read **field by field**: a key that is missing, not a number, or
not finite falls back to its own default and takes nothing else with it.
Before, `music = "quiet"` read as 0.0 through `float()` — the music silenced
with no way to tell why. `tests/unit/test_audio_settings_fallback.gd`.

A music fader at zero is music off: the director stops the stems rather than
playing them at −60 dB, and starts them from the top when it comes back up.

```gdscript
AudioDirector.set_volume(&"Music", 0.4)   # saves immediately
AudioDirector.toggle_mute()
AudioDirector.settings.music              # 0..1, for a slider
```

`audio_mute` is bound to **M** in `tools/configure_project.gd`, in a function
of its own (`_apply_audio()`), along with the autoload registration. The
director handles the action itself, so mute works from anywhere.

The settings page (`scripts/ui/settings_panel.gd`) has a gauge each for
MASTER, MUSIC and SWORDS (the SFX bus) and a MUTE switch; the MUSIC gauge is
the separate music volume, and run down to empty it is music off.

## Startup cost

Synthesising every voice plus the two music stems is roughly 4 to 5 seconds of
GDScript on a desktop CPU, which would be a visible freeze at load. The
director therefore bakes on a `Thread` (`OS.has_feature("threads")`), gameplay
voices first and the music last, and `play()` is simply a no-op for a voice
that has not been baked yet — counted in `warmup_drops()`. Platforms without
thread support, such as a single-threaded web export, fall back to baking one
item per frame.

The obvious next step if this ever matters on a low-end phone is to cache the
baked PCM to `user://` keyed by a synthesis version, turning a few seconds of
CPU per launch into a few milliseconds of file read per install. Nothing in the
build would change.

## Web

Browsers refuse to start an audio context until the player has interacted with
the page, so the first tap arrives *before* any sound can be made and would
normally be swallowed. On web the director holds the most recent request and
fires it as soon as a key, click or touch unlocks the context, and it does not
start the music or the ambience until then.

## What is weak

Honest list, from code that nobody here has been able to hear:

* **The music is the most likely thing to be wrong.** The notes are
  hand-written data and the harmony is real, but 38 seconds is still a short
  loop, and the oud is a Karplus–Strong string without the slides or finger
  noise that make the instrument.
* **Brightness was measured, not heard.** The numbers say the thud is gone. That
  the result is sunny rather than thin or sharp is for a listener; if it is too
  much, `Voices.AIR_DB` is the first thing to turn down.
* **It takes twice as long to bake** as the catalogue before it: higher rates
  and a longer loop. On a phone that is a background thread and a few more
  dropped cues at launch; on the single-threaded web build it is a longer hitch.
* **The reed in the drive stem is thin.** A ney is mostly breath; a triangle
  with vibrato and a band of noise is a sketch of one. It may sound synthetic
  enough to want cutting at low intensity.
* **The wind may be pointless.** It is eleven overlapping breaths of filtered
  noise at −17 dB. If it reads as tape hiss on a phone speaker, delete `wind`
  from `specs()` and call `set_ambience(false)`; nothing else depends on it.
* **Everything is mono and unpositioned.** There is no panning from the
  character's position relative to the camera, which on headphones is a missed
  opportunity on a game this wide.
* **Nothing is heard below about 300 Hz on a phone speaker.** The low thump of
  a landing, and the frame drum's `dum` are for
  headphones; the voices are stacked so they still read without them, but that
  is an assumption, not a measurement.

## A world's own score

Each world of the Adventure but The Last Light has a loop in two stems and an air (`WorldScore`), and
`GameAudio.set_score(id, claimant)` plays it for as long as the claimant is in the tree. It
is baked on a thread when it is first asked for; until then, and in a build without
threads, the city's music goes on. The mix's law is the same, and
`tests/unit/test_world_score.gd` holds every combat voice 15 dB above each of them.

| World | The loop | The air |
| --- | --- | --- |
| The Comic | walking bass, snapped fingers, a vibraphone; bongos and brass in a fight | a street far below |
| China | one plucked instrument and long rests; a drum far off in a fight | wind and water |
| The Moon | single notes of glass, very far apart; a heartbeat in a fight | breath in a helmet |
