class_name ComicHud
extends HudSkin
## The Comic's display: a caption box with the hearts in it, and a star that counts
## what happened in the last few seconds.

const BOX := Vector2(46.0, 15.0)

var design: ComicDesign

var _had_star := false


func is_moving() -> bool:
	var had := _had_star
	_had_star = design.star_left > 0.0
	return had or _had_star


func draw(hud: Hud, content: Rect2) -> void:
	var at := content.position
	var more := "" if hud.relics_total <= 0 else "%d/%d" % [hud.relics, hud.relics_total]
	var teeth := hud.teeth_text()
	var wide := 6.0 + 12.0 * hud.max_health
	if more != "":
		wide += 14.0 + UiFont.width(more, UiFont.Cut.TEXT)
	if teeth != "":
		wide += 14.0 + UiFont.width(teeth, UiFont.Cut.TEXT)
	hud.draw_rect(Rect2(at + Vector2(2.0, 2.5), Vector2(wide, BOX.y)), Palette.ink)
	hud.draw_rect(Rect2(at, Vector2(wide, BOX.y)), Palette.light_soft)
	hud.draw_rect(Rect2(at, Vector2(wide, BOX.y)), Palette.ink, false, 1.5)
	for i: int in hud.max_health:
		_heart(hud, at + Vector2(9.0 + 12.0 * i, 7.0), i < hud.health)
	var x := at.x + 8.0 + 12.0 * hud.max_health
	if more != "":
		UiMarks.lozenge(hud, Vector2(x + 2.0, at.y + 7.5), 4.0, Palette.shadow_warm)
		UiFont.draw_text(hud, more, Vector2(x + 9.0, at.y + 4.0), UiFont.Cut.TEXT, Palette.ink)
		x += 14.0 + UiFont.width(more, UiFont.Cut.TEXT)
	if teeth != "":
		Teeth.draw_one(hud, Vector2(x + 2.0, at.y + 10.0))
		UiFont.draw_text(hud, teeth, Vector2(x + 8.0, at.y + 4.0), UiFont.Cut.TEXT, Palette.ink)
	if design.game.phase == Game.Phase.DYING:
		_draw_end(hud)
	if design.star_left > 0.0:
		_star(hud, at + Vector2(46.0, 54.0))


## The title of the issue: a box, set a little askew, and it leaves by shrinking. A
## box does not fade.
func draw_card(hud: Hud, band: Rect2, alpha: float) -> bool:
	var card := hud.card()
	if alpha <= 0.02 or String(card.get("title", "")) == "":
		return true
	var title := String(card["title"]).to_upper()
	var line := String(card.get("epigraph", "")).to_upper()
	var half := Lettering.width(title, Lettering.Cut.SHOUT, 30) * 0.5
	hud.draw_set_transform(Vector2(band.get_center().x, band.position.y + 8.0), -0.05,
		Vector2.ONE * minf(1.0, alpha * 1.6))
	var box := Rect2(-half - 14.0, -20.0, half * 2.0 + 28.0, 38.0)
	hud.draw_rect(Rect2(box.position + Vector2(3.0, 4.0), box.size), Palette.ink)
	hud.draw_rect(box, Palette.cloth)
	hud.draw_rect(box, Palette.ink, false, 2.4)
	for i: int in 5:
		Lettering.write(hud, title, Vector2(-half + i * 0.6, 8.0 + i * 0.6), Lettering.Cut.SHOUT,
			30, Palette.ink, 2.2, Palette.ink)
	Lettering.write(hud, title, Vector2(-half, 8.0), Lettering.Cut.SHOUT, 30, Palette.light)
	if line != "":
		var wide := Lettering.width(line, Lettering.Cut.SPEECH, 9) + 12.0
		var under := Rect2(-wide * 0.5 + 14.0, 14.0, wide, 14.0)
		hud.draw_rect(under, Palette.light_soft)
		hud.draw_rect(under, Palette.ink, false, 1.5)
		Lettering.write(hud, line, under.position + Vector2(6.0, 10.2), Lettering.Cut.SPEECH, 9,
			Palette.ink)
	hud.draw_set_transform(Vector2.ZERO)
	return true


## The narrator knows how it is played, too.
func draw_lesson(hud: Hud, band: Rect2, alpha: float, lines: Array[String]) -> bool:
	if alpha < 0.5:
		return true
	var y := band.position.y + 10.0
	for i: int in lines.size():
		if lines[i] == "":
			continue
		var wide := Lettering.width(lines[i], Lettering.Cut.SPEECH, 9) + 12.0
		var box := Rect2(band.get_center().x - wide * 0.5 + 6.0 * i, y + 13.0 * i, wide, 14.0)
		hud.draw_rect(Rect2(box.position + Vector2(2.0, 2.5), box.size), Palette.ink)
		hud.draw_rect(box, Palette.paper if i == 0 else Palette.light)
		hud.draw_rect(box, Palette.ink, false, 1.5)
		Lettering.write(hud, lines[i], box.position + Vector2(6.0, 10.2), Lettering.Cut.SPEECH, 9,
			Palette.ink)
	return true


## What is printed under the last picture of every issue.
func _draw_end(hud: Hud) -> void:
	var words := "TO BE CONTINUED"
	var half := Lettering.width(words, Lettering.Cut.SPEECH, 15) * 0.5
	hud.draw_set_transform(Vector2(hud.size.x * 0.5, 42.0), 0.03)
	var box := Rect2(-half - 10.0, -13.0, half * 2.0 + 20.0, 20.0)
	hud.draw_rect(Rect2(box.position + Vector2(2.5, 3.0), box.size), Palette.ink)
	hud.draw_rect(box, Palette.light_soft)
	hud.draw_rect(box, Palette.ink, false, 2.0)
	Lettering.write(hud, words, Vector2(-half, 3.0), Lettering.Cut.SPEECH, 15, Palette.ink)
	hud.draw_set_transform(Vector2.ZERO)


static func _heart(hud: Hud, at: Vector2, whole: bool) -> void:
	var points := PackedVector2Array()
	for i: int in 25:
		var t := TAU * float(i) / 24.0
		points.append(at + Vector2(pow(sin(t), 3.0) * 4.6,
			-(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) * 0.28))
	hud.draw_colored_polygon(points.slice(0, 24), Palette.cloth if whole else Palette.paper)
	hud.draw_polyline(points, Palette.ink, 1.2)
	if whole:
		hud.draw_circle(at + Vector2(-2.0, -1.8), 0.9, Palette.paper)


## Sixteen points, and it arrives too large and settles.
func _star(hud: Hud, at: Vector2) -> void:
	var age := ComicDesign.STAR_TIME - design.star_left
	var size := 1.0 + 0.5 * exp(-age * 12.0) * cos(age * 30.0)
	if design.star_left < 0.15:
		size *= design.star_left / 0.15
	hud.draw_set_transform(at, -0.09, Vector2.ONE * maxf(size, 0.05))
	var points := PackedVector2Array()
	for i: int in 32:
		var a := TAU * float(i) / 32.0
		var reach := 1.0 if i % 2 == 0 else 0.72
		points.append(Vector2(cos(a) * 36.0, sin(a) * 26.0) * reach)
	hud.draw_colored_polygon(points, Palette.cloth)
	points.append(points[0])
	hud.draw_polyline(points, Palette.ink, 2.2)
	var count := "x%d" % design.combo
	var half := Lettering.width(count, Lettering.Cut.SHOUT, 26) * 0.5
	for i: int in 4:
		Lettering.write(hud, count, Vector2(-half + i * 0.7, 6.0 + i * 0.7),
			Lettering.Cut.SHOUT, 26, Palette.ink, 2.0, Palette.ink)
	Lettering.write(hud, count, Vector2(-half, 6.0), Lettering.Cut.SHOUT, 26, Palette.paper)
	half = Lettering.width("COMBO", Lettering.Cut.SPEECH, 9) * 0.5
	Lettering.write(hud, "COMBO", Vector2(-half, 17.0), Lettering.Cut.SPEECH, 9,
		Palette.light_soft, 1.4, Palette.ink)
	hud.draw_set_transform(Vector2.ZERO)
