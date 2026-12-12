# First-pass numbers

Numbers from the design doc are marked **doc**; the rest are prototype picks, to be tuned.

## Map (doc)
- Dock shore, 16 x 12 tiles, 1 beach lane (from the south-east) and 1 channel (from the west to the dock).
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
