class_name Guide
extends RefCounted
## Plain words for the tooltips and the Guide panel (owner: "some sort of tool tip or a
## menu to describe what fog does, tower does etc?"). One place, so the words and the
## rules can't drift apart: the numbers are read from the rules themselves.

const TOWERS := {
	TowerTypes.Kind.LANTERN_POST: "A lantern on a post. Every 1.5 s it sends out a pulse of light that hurts every drowned in reach.\nFog shortens its reach, and it can't see into Thick fog at all. Its light also burns the fog back around it.\nUpgrade it with Scrap; at tier 3 pick the Lighthouse Lens (far reach) or the Burner Lantern (more damage, burns more fog).\nBuild on dry ground that is clear of fog.",
	TowerTypes.Kind.FOG_BELLOWS: "Bellows that blow bog gas down the nearest lane: every 12 s it thickens the fog on 6 lane tiles.\nFog slows the drowned and makes them lose their way, but it also hides them from your Lantern Posts. Use it where no lantern is watching.\nBurns 1 Bog Gas each night; without one it sits idle. Build beside a lane.",
	TowerTypes.Kind.SPIKE_BARRICADE: "Sharpened stakes across a lane or a bridge. Walkers stop and bash it until it breaks (200 HP).\nCharlie can mend it with E for 1 Scrap. Build right on the lane.",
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
		"[b]How a night goes[/b]",
		"The drowned walk out of the water and along the lanes to the cabin. Each one that reaches it puts out a window. When the last light goes out, the Tide is lost.",
		"A Tide is %d nights. After each night held you pick 1 of 3 relics for the rest of the Tide. Win or lose, the Tide pays Keeper's Marks (1 a night survived, +3 for holding it all), and the Keeper's Lore turns them into lasting help for the next Tide." % Lore.TIDE_NIGHTS,
		"",
		"",
		"[b]The fog[/b]  (the Fog guide button shows it under the mouse)",
		"The fog drifts on the wind (the arrow in the top bar) and gathers back in the dark. Light burns it away: the cabin, every Lantern Post and Charlie's lantern.",
	]
	for lv in 4:
		lines.append("  • " + fog_line(lv))
	lines.append("So: keep the lanes your lanterns watch clear, and use the Fog Bellows to thicken the fog where they don't.")
	lines.append("")
	lines.append("[b]Your defences[/b]  (bottom bar, or keys 1 2 3)")
	for k in TOWERS:
		lines.append("  • [b]%s[/b] (%s): %s" % [TowerTypes.KIND_NAMES[k], TowerTypes.COST_TEXT[k],
				TOWERS[k].replace("\n", " ")])
	lines.append("")
	lines.append("[b]Charlie[/b]  (W A S D)")
	lines.append("Charlie walks the isles with his lantern, which burns the fog around him. If a drowned walks into him he is shoved back, drops a couple of supplies where he stood, and his lantern gutters for a few seconds. At dawn wreckage washes up on the shores, and put-down drowned drop Scrap and Glow Dust: walk over it to pick it up. E next to a broken barricade mends it.")
	lines.append("")
	lines.append("[b]Camera[/b]  Wheel to zoom, hold the right mouse button to pan, Home to go back.")
	return "\n".join(lines)
