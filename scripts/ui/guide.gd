class_name Guide
## The words behind the tooltips and the Guide panel: what each tower and fog level does.

const TOWERS := {
	TowerTypes.Kind.CROW_ROOST: "A dead tree full of crows. Every 0.4 s a crow darts at the nearest drowned: small, fast pecks. Crows fly over the fog, so it never shortens their reach.\nAt tier 3, pick a Murder of Crows (two crows at once) or a Raven Roost (harder pecks that slow).",
	TowerTypes.Kind.HARPOON_STUMP: "Every 2.5 s it fires one heavy harpoon at the toughest drowned in reach: best against the Captain. It needs to see, so fog shortens its reach.\nAt tier 3, pick the Whaler (the harpoon goes through a whole line) or the Chain Harpoon (holds its target still).",
	TowerTypes.Kind.WITCH_CAULDRON: "Every 2 s it lobs a glob of bog sludge onto the thickest group: it hurts every drowned in the splash and slows them. Fog shortens its reach.\nAt tier 3, pick Brimming (a bigger splash) or Hex Brew (the sludge poisons).",
}


## What one fog level does, in a line.
static func fog_line(level: int) -> String:
	var slow := int(round(EnemyTypes.FOG_SLOW[level] * 100.0))
	var reach := int(round(TowerTypes.FOG_RANGE[level] * 100.0))
	match level:
		0:
			return "Clear: the drowned walk at full speed and your towers see them."
		1:
			return "Haze: drowned %d%% slower. A tower standing in it reaches %d%% as far." % [slow, reach]
		2:
			return "Fog: drowned %d%% slower and they lose their way now and then. Towers in it reach %d%% as far." % [slow, reach]
		_:
			return "Thick: drowned %d%% slower and wander about, and only crows can find them in it. Towers in it reach %d%% as far." % [slow, reach]


static func panel_text() -> String:
	var lines: Array[String] = [
		"[b]How to play[/b]",
		"Click a dry tile to build on it, or click a tower to upgrade it. Everything costs Glow Dust: some drowned drop it when put down, the Captain always does, and every dawn pays %d." % Stock.DAWN_PAY,
		"Press START (or Enter) when you are ready. The drowned walk out of the water to the cabin; each one that reaches it puts out a window. When the last window goes dark, the Tide is lost.",
		"A Tide is %d nights, with the Bloated Captain on nights 5 and 10. After each night you pick 1 of 3 relics. Win or lose, you earn Keeper's Marks to spend on the Keeper's Lore for the next Tide." % Lore.TIDE_NIGHTS,
		"",
		"[b]The fog[/b]",
		"At night the fog rolls in off the water. The cabin's light burns it back, and every tower keeps it off its own tile.",
	]
	for lv in 4:
		lines.append("  • " + fog_line(lv))
	lines.append("")
	lines.append("[b]Towers[/b]  (click a tile, or keys 1 to 3)")
	for k in TOWERS:
		lines.append("  • [b]%s[/b] (%d Glow Dust): %s" % [TowerTypes.KIND_NAMES[k], TowerTypes.cost(k),
				TOWERS[k].replace("\n", " ")])
	lines.append("")
	lines.append("[b]Keys[/b]  Enter start · Space pause · T speed · 1-3 build · U, Shift+U upgrade · Esc cancel · H this guide")
	lines.append("[b]Camera[/b]  Wheel to zoom, hold the right mouse button to pan, Home to go back.")
	return "\n".join(lines)
