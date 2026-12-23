class_name ChinaHud
extends HudSkin
## China's display is that there is none: draw() is left as HudSkin has it. The opening
## and the lessons are a line of ink on the paper, small, and they go away again.

func draw_card(hud: Hud, band: Rect2, alpha: float) -> bool:
	var card := hud.card()
	var at := Vector2(band.position.x + 34.0, band.position.y - 6.0)
	Lettering.write(hud, String(card.get("title", "")).to_lower(), at, Lettering.Cut.THIN, 26,
		Palette.with_alpha(Palette.ink, alpha))
	Lettering.write(hud, String(card.get("epigraph", "")).to_lower(), at + Vector2(1.0, 15.0),
		Lettering.Cut.THIN, 9, Palette.with_alpha(Palette.shadow, alpha))
	return true


func draw_lesson(hud: Hud, band: Rect2, alpha: float, lines: Array[String]) -> bool:
	for i: int in lines.size():
		var line := lines[i].to_lower()
		var half := Lettering.width(line, Lettering.Cut.THIN, 10) * 0.5
		Lettering.write(hud, line, Vector2(band.get_center().x - half, band.position.y + 8.0
			+ 13.0 * i), Lettering.Cut.THIN, 10,
			Palette.with_alpha(Palette.ink if i == 0 else Palette.shadow, alpha))
	return true
