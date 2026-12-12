class_name Guide
## The words behind the tooltips and the Guide panel: what each tower and fog level does.

const TOWERS := {
	TowerTypes.Kind.LANTERN_POST: "Every 1.5 s it sends out a pulse of light that hurts every drowned in reach. Its light burns the fog back around it, but it can't see into Thick fog.\nUpgrade it twice, then pick the Lighthouse Lens (far reach) or the Burner Lantern (hits harder, burns more fog).",
	TowerTypes.Kind.FOG_BELLOWS: "Blows fog down the nearest lane every 12 s. Fog slows the drowned and makes them lose their way, but hides them from your lanterns: use it where no lantern is watching.\nBuild it beside a lane.",
	TowerTypes.Kind.SPIKE_BARRICADE: "Stakes across a lane or a bridge. Walkers stop and bash it until it breaks (200 HP).\nBuild it right on the lane.",
}


## What one fog level does, in a line.
static func fog_line(level: int) -> String:
	var slow := int(round(EnemyTypes.FOG_SLOW[level] * 100.0))
	var reach := int(round(TowerTypes.FOG_RANGE[level] * 100.0))
	match level:
		0:
			return "Clear: the drowned walk at full speed and your lanterns see them."
		1:
			return "Haze: drowned %d%% slower. A post standing in it reaches %d%% as far." % [slow, reach]
		2:
			return "Fog: drowned %d%% slower and they lose their way now and then. Posts in it reach %d%% as far." % [slow, reach]
		_:
			return "Thick: drowned %d%% slower and wander about, but no lantern can see them in it. Posts in it reach %d%% as far." % [slow, reach]


static func panel_text() -> String:
	var lines: Array[String] = [
		"[b]How to play[/b]",
		"Click a dry tile to build on it, or click a Lantern Post to upgrade it. Everything costs Glow Dust: some drowned drop it when put down, the Captain always does, and every dawn pays %d." % Stock.DAWN_PAY,
		"Press START (or Enter) when you are ready. The drowned walk out of the water to the cabin; each one that reaches it puts out a window. When the last window goes dark, the Tide is lost.",
		"A Tide is %d nights, with the Bloated Captain on nights 5 and 10. After each night you pick 1 of 3 relics. Win or lose, you earn Keeper's Marks to spend on the Keeper's Lore for the next Tide." % Lore.TIDE_NIGHTS,
		"",
		"[b]The fog[/b]",
		"At night the fog rolls in off the water. Light burns it back: the cabin and every Lantern Post.",
	]
	for lv in 4:
		lines.append("  • " + fog_line(lv))
	lines.append("")
	lines.append("[b]Your defences[/b]  (click a tile, or keys 1 2 3)")
	for k in TOWERS:
		lines.append("  • [b]%s[/b] (%d Glow Dust): %s" % [TowerTypes.KIND_NAMES[k], TowerTypes.cost(k),
				TOWERS[k].replace("\n", " ")])
	lines.append("")
	lines.append("[b]Keys[/b]  Enter start · Space pause · T speed · 1 2 3 build · U upgrade · Esc cancel · H this guide")
	lines.append("[b]Camera[/b]  Wheel to zoom, hold the right mouse button to pan, Home to go back.")
	return "\n".join(lines)
