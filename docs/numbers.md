# First-pass numbers

Numbers from the design doc are marked **doc**; the rest are prototype picks, to be tuned.

## Map (doc)
- Dock shore, 32 x 24 tiles, 1 beach lane (from the south-east) and 1 channel (from the west to the dock).
- Tiles are drawn 48 px (16 art pixels at x3).

## Fog
| Thing | Value | Where it lives |
|---|---|---|
| Fog per tile | 0 to 3 (**doc**) | `FogGrid.MAX_FOG` |
| Level of a tile | rounded: under 0.5 Clear, 0.5 Haze, 1.5 Fog, 2.5 Thick | `FogGrid.level()` |
| Simulation steps | 10 per second | `main.gd TICK` |
| Spread | 0.12 per second per neighbour | `FogGrid.spread_rate` |
| Thinning | 0.012 levels per second (a full bank lasts about 4 minutes, one night) | `FogGrid.thin_rate` |
| Wind | 8 directions, strength 0 to 3 (**doc**) | `FogGrid.wind_index/wind_strength` |
| Wind drift | 6% of a tile's fog moves one tile downwind per second, per strength step | `FogGrid.drift_per_strength` |
| Fog blown off the map edge | lost | `FogGrid._drift()` |
| Keeper's Light | burns 1.2 levels per second, radius 1.5 tiles round the cabin | `main.gd` |
| Debug brush | 4 levels per second, radius 0 to 4 tiles | `main.gd` |

The doc says fog drifts "every few seconds". The prototype drifts a little every
step instead, so the fog slides smoothly; the average speed is the same idea.

## Lanes and enemies (milestone 2)
| Thing | Value | Where it lives |
|---|---|---|
| Bloated Sailor | 60 HP, 0.6 tiles/s (**doc**) | `EnemyTypes.STATS` |
| Bone Crab | 25 HP, 1.6 tiles/s (**doc**) | `EnemyTypes.STATS` |
| Fog slows the drowned | Haze 10%, Fog 25%, Thick 40% (**doc**) | `EnemyTypes.FOG_SLOW` |
| Wrong turns in Fog | 15% chance per second (**doc**) | `EnemyTypes.FOG_WRONG_TURN_PER_S` |
| Wandering in Thick | each step has a 50% chance to go a random way | `EnemyTypes.THICK_WANDER_CHANCE` |
| Mud slows walkers | 25% | `EnemyTypes.MUD_SLOW` |
| Path cost | 1 per tile, mud 1.6, reeds 1.3, +0.3 per fog level | `LanePaths` |
| Drowned per night | 6 + 3n in 3 waves, HP x (1 + 0.12n) (**doc**) | `NightDirector` |
| Wave sizes | 25%, 35%, 40% of the night | `NightDirector.WAVE_SHARES` |
| Bone Crab share | 25% on night 1, +5% a night, at most 50% | `NightDirector.crab_share()` |
| Spawning | 1.4 s between drowned, 10 s between waves | `NightDirector` |
| Cabin windows | 4 (**doc**), the nearest lit one goes dark | `CabinLives` |
| Debug zap | 25 damage within 0.7 tiles | `main.gd` |

Not yet: thick-fog drowned hitting each other (doc), swimmers (Gar Swimmer comes with the full roster).

## Milestone 3: towers and light

| What | Value | Source |
|---|---|---|
| Start stock | 12 Planks, 4 Glow Dust, 3 Bog Gas, 0 Scrap | doc |
| Dawn pay | 6 Planks, 2 Glow Dust, 2 Bog Gas, 1-4 Scrap | doc |
| Lantern Post cost | 3 Planks + 1 Glow Dust | doc |
| Build rule | dry ground or dock, fog level 0 (lit), one tower per tile | doc |
| Lantern Post attack | a light pulse every 1.5 s, 15 damage to every drowned in reach (= 10 dmg/s) | pulse is the owner's idea; timing a pick |
| Lantern Post reach | 3 tiles; Haze -20%, Fog -50% (fog on the post's tile) | doc |
| Thick fog | drowned standing in Thick are hidden from the light | doc |
| Fog burn | burns fog radius 1 at 1 level/s | doc radius, rate a pick |
| Upgrades | tier 2: 2 Scrap, +30% damage; tier 3: 4 Scrap, +30% reach | doc |
| Tier 4 | 6 Scrap: Lighthouse Lens +30% reach again, or Burner Lantern +30% damage and burns fog radius 2 | pick |

## Milestone 3: Fog Bellows and Spike Barricade

| Thing | Number | Source |
|---|---|---|
| Fog Bellows cost | 4 Planks, then 1 Bog Gas each night (idle that night without one) | doc |
| Fog Bellows push | +2 fog on 6 tiles of the nearest walking lane, toward the cabin | doc |
| Fog Bellows squeeze | every 12 s, first one 2 s into the night | pick |
| Fog Bellows placement | dry lit ground within 2 tiles of a walking lane | pick |
| Spike Barricade cost / HP | 4 Planks, 200 HP | doc |
| Spike Barricade placement | on a walking lane (ground, beach, mud or bridge), lit | pick |
| Bashing | Bloated Sailor 12 HP/s, Bone Crab 6 HP/s | pick |

## Milestone 4: Charlie

| Thing | Number | Source |
|---|---|---|
| Charlie's speed | 2.4 tiles/s | pick |
| His lantern | clears fog in a 1.8-tile circle | pick |
| Dawn wreckage | 3 piles of 2 Planks, 2 Glow Dust jars, 2 Bog Gas jars, 2-4 Scrap, on shore tiles | doc totals, piles are a pick |
| Drops at night | Bloated Sailor 40% 1 Scrap, Bone Crab 30% 1 Glow Dust | pick |
| Mending | E next to a Spike Barricade: 1 Scrap for 60 HP | doc says Scrap; amount is a pick |
