# Meshy hero props (2026-12-20, 90 credits)

Six props made with Meshy text-to-3D: `meshy-t2` smart topology preview (5 credits), then a PBR texture refine at 2K
(10 credits). Each folder keeps the untextured preview and the textured result exactly as downloaded.
The game copies in `game/assets/props/hero/` come from `tools/props/meshy_prop_prep.py` (real size, origin at the
bottom centre, 1K textures). Credits are logged in `docs/MESHY-CREDITS.md`.

| Prop | Preview task | Texture task | Tris | Game size | Used in |
|---|---|---|---|---|---|
| pump | `01a29386-339a` | `01a2938a-9ff1` | 4,365 | 2.0 m high | Broad Street pump |
| lamp_head | `01a29386-88f9` | `01a2938c-1c16` | 3,081 | 0.8 m high | every gas lamp (`gas_lamp.gd`, `hero_head`) |
| boiler | `01a29386-9c8d` | `01a293d7-e406` | 8,043 | 3.4 m long | boiler house, `DonkeyBoiler` |
| gauge_valve | `01a29386-f998` | `01a293d9-cce1` | 2,873 | 0.7 m wide | boiler house east wall, `FeedValve` |
| copper_pan | `01a29387-0979` | `01a293da-3eb7` | 4,281 | 1.4 m wide | boiling house, `ChocolatePan` |
| cart | `01a29387-5029` | `01a293da-aaec` | 6,085 | 2.9 m long | both Crale chase carts (`ChaseCourse`); made two-wheeled after prep |

Prompts are in `game/assets/props/catalog.json`. Licence: per Meshy's terms for the owner's paid plan (not re-checked
here; confirm before a commercial release), the same as Clara's Meshy model.

Re-make a game copy: `blender -b --factory-startup -P tools/props/meshy_prop_prep.py -- <textured.glb> game/assets/props/hero/<id>.glb <axis> <metres>`
(axes and sizes as in the table: pump y 2.0, lamp_head y 0.8, boiler x 3.4, gauge_valve x 0.7, copper_pan x 1.4, cart x 2.9).
The cart then goes through `blender -b --factory-startup -P tools/props/cart_two_wheel.py -- game/assets/props/hero/cart.glb game/assets/props/hero/cart.glb`,
which drops the front pair of wheels Meshy made, moves the back pair under the middle of the bed and removes the
old back-axle hangers. Run it on a fresh prep output: on a cart that is already two-wheeled it stops with an error.
