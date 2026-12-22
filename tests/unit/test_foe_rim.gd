extends GutTest
## A foe can be seen in every theme (FoeRim).
##
## A theme either rims its foes in a tone far from all its dark stone and from
## the foe, or its stone is bright enough to do without. City Night's Caracal
## was navy on navy. Seen to fail: with City Night's `foe_rim` emptied the
## second test goes red, with it set to shadow_warm the first does, and with
## the dress() call taken out of Foe the third does.

## OKLab distance x 100: 10 is plainly different, 20 is a glance.
const GLANCE := 20.0
## The tones a foe's body is filled with, and the ones it is seen against.
const BODY: Array[StringName] = [&"ink", &"shadow_pit", &"shadow_deep"]
const STONE: Array[StringName] = [&"ink", &"shadow_pit", &"shadow_deep", &"shadow", &"shadow_warm"]


func after_each() -> void:
	GameTheme.reset()


func test_a_rim_stands_off_the_stone_and_the_foe() -> void:
	var rimmed := 0
	for id: StringName in GameTheme.ids():
		var tone: StringName = GameTheme.CATALOGUE[id]["foe_rim"]
		if tone == &"":
			continue
		assert_has(Palette.TONES, tone, "%s: the rim is a tone of the palette" % id)
		GameTheme.use(id)
		for other: StringName in STONE + BODY:
			assert_gt(_de(Palette.tone(tone), Palette.tone(other)), GLANCE,
				"%s: the rim is a glance from %s" % [id, other])
		rimmed += 1
	assert_gt(rimmed, 0, "some theme rims its foes")


## Without a rim, a dark foe needs the wall itself to be a glance away.
func test_a_theme_without_a_rim_does_not_need_one() -> void:
	for id: StringName in GameTheme.ids():
		if GameTheme.CATALOGUE[id]["foe_rim"] != &"":
			continue
		GameTheme.use(id)
		assert_gt(_de(Palette.shadow, Palette.shadow_pit), GLANCE,
			"%s: a dark figure shows on its stone" % id)


func test_every_foe_wears_it_and_the_reference_wears_none() -> void:
	var foes := 0
	for kind: String in EntityRegistry.kinds():
		var script := EntityRegistry.script_for(kind)
		if not EntityRegistry._extends(script, Foe):
			continue
		foes += 1
		for id: StringName in GameTheme.ids():
			GameTheme.use(id)
			var foe := EntityRegistry.make(kind) as Foe
			foe.process_mode = Node.PROCESS_MODE_DISABLED
			add_child(foe)
			var material := foe.material as ShaderMaterial
			var tone: StringName = GameTheme.CATALOGUE[id]["foe_rim"]
			assert_eq(material != null, tone != &"", "%s in %s" % [kind, id])
			if material != null:
				assert_eq(material.get_shader_parameter(&"rim"), Palette.tone(tone),
					"%s in %s: in the theme's tone" % [kind, id])
			foe.free()
	assert_gte(foes, 6, "every foe was asked")


static func _de(a: Color, b: Color) -> float:
	return (_oklab(a) - _oklab(b)).length() * 100.0


## Bjorn Ottosson's OKLab, as test_blood_ramp.gd has it.
static func _oklab(c: Color) -> Vector3:
	var lin := c.srgb_to_linear()
	var l := pow(0.4122214708 * lin.r + 0.5363325363 * lin.g + 0.0514459929 * lin.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * lin.r + 0.6806995451 * lin.g + 0.1073969566 * lin.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * lin.r + 0.2817188376 * lin.g + 0.6299787005 * lin.b, 1.0 / 3.0)
	return Vector3(
		0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
