# HUD art pieces (for the art thread)

The HUD is laid out and working with plain placeholder boxes. Drop a PNG with the
name below into `art/hud/` and the game uses it instead, with no code change
(`scripts/ui/ui_kit.gd` looks for each file). Our swamp style: dark wet wood, iron
fittings, a little moss, warm lantern gold for highlights. Layout references from the
owner are only references, not to be copied.

Sizes are the size on screen at 1280 x 720, at 1x (no upscaling). **9-slice** pieces
are stretched to fit: keep everything decorative inside the corner margin given, and
make the middle plain so it can stretch.

## Top middle panel (lives | buttons | START | buttons | Glow Dust)
| File | Size | Notes |
|---|---|---|
| `top_panel.png` | 620 x 84 | 9-slice, corners 16 px. The frame behind the whole strip. |
| `start_button_normal/_hover/_pressed/_disabled.png` | 190 x 44 | 9-slice, corners 10. Text "START" / "NIGHT 3" is drawn by the game on top. |
| `small_button_normal/_hover/_pressed/_disabled.png` | 40 x 40 | Square button. `_pressed` is also the "on" look (pause, x4). |
| `icon_pause.png`, `icon_speed.png`, `icon_guide.png`, `icon_fog.png` | 24 x 24 | Glyphs on the small buttons: pause bars, fast-forward, a "?", a fog swirl. |
| `icon_lights.png` | 40 x 40 | Our "heart": a lit cabin window. The number of lit windows sits under it. |
| `icon_dust.png` | 40 x 40 | Optional: a nicer Glow Dust jar (the game uses `art/ui/glow_dust.png` now). |
| `bar_back.png`, `bar_fill.png` | 190 x 8 | 9-slice, corners 4. Tonight's progress over START; also the boss bar (320 x 12). |

## Night track (top left)
| File | Size | Notes |
|---|---|---|
| `track_panel.png` | about 290 x 70 | 9-slice, corners 14. |
| `pip_done.png`, `pip_now.png`, `pip_next.png` | 16 x 16 | A moon per night: held, tonight, still to come. |
| `pip_done_boss.png`, `pip_now_boss.png`, `pip_next_boss.png` | 30 x 30 | The frame round the Captain's nights (5 and 10). |
| `icon_boss.png` | 26 x 26 | The Bloated Captain's face, inside the boss pip. |

## Build bar (bottom middle)
| File | Size | Notes |
|---|---|---|
| `build_bar.png` | about 210 x 84 | 9-slice, corners 14. |
| `slot_normal/_hover/_pressed/_disabled.png` | 56 x 56 | One square per tower; `_pressed` = the one being built. Key and cost print under it. |
| `icon_lantern_post.png`, `icon_fog_bellows.png`, `icon_spike_barricade.png` | 40 x 40 | Optional cleaner icons (now cut from the tower art). |

## Tile menu, guide and tooltips
| File | Size | Notes |
|---|---|---|
| `menu_panel.png` | about 250 x 160 | 9-slice, corners 12. The pop-up when you click a tile or a post; also the Guide. |
| `menu_row_normal/_hover/_pressed/_disabled.png` | 230 x 40 | 9-slice, corners 10. One row per tower or upgrade, icon and cost on top. |
| `tip_panel.png` | any | 9-slice, corners 8. The fog readout box. |

That is 39 files; the four button sets are the most important, then the three panels.
