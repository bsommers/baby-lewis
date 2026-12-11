# District: Penhallow's Cocoa Works (Case 2, "Explosion in the Chocolate Factory")

Case data: `game/data/cases/case02_chocolate_factory.json`. Tests: `game/tests/investigation/test_casebook_case02.gd`.

## The story in one paragraph
Penhallow & Daughter, a Quaker cocoa works in Bermondsey, has just launched the first solid milk chocolate and sent the House of Commons its Refreshment Rooms order. Forty-one Members are purged within the hour of the four o'clock tray, the night before the Metropolis Water and Sewers Bill divides by one vote. The papers say cholera and the bad air of Westminster. Clara reads it as a crime: croton oil in the milk, put there by Augustus Crale, a director of the Metropolitan Conduit Company (Slade's employer in Case 1), whose Company would have to lay clean pipes if the Bill passed. At the Works, Crale has wedged the boiler safety valve, so the dawn firing blows up the boiling house and the vats with it. The explosion is the climax; Clara has to stop it, or get out in front of it.

## Tone
Dark comedy with a straight spine. The title and the Members' predicament carry the jokes, and nothing is played at the expense of the real 1854 dead (they stay backdrop, per `docs/STORY.md`). No gore: the sickness is told through a sick-list, a surgeon's note, empty benches and a queue at the necessary house. Hannah Penhallow never lies and never raises her voice, and is the moral centre.

## Anachronisms, on purpose
- Solid milk chocolate is a 1870s invention; here it is the Works' fictional first.
- Cadbury (Birmingham) is the model for the Works: Quaker, paternalist, a model village planned. The firm is fictional and in Bermondsey.
- The Palace of Westminster is real and was still being finished; the Water and Sewers Bill is fictional.

## Locations (match the case file)
| Id | Scene | Role | Feel |
|---|---|---|---|
| `palace_yard` | westminster | Start. Sick-list, surgeon's note, refreshment table, dropped tin | Dawn-grey stone, Big Ben scaffold silhouette, cabs, anxious clerks |
| `works_gate` | factory | Gate book, milk-cart seals, Garrick, Miss Penhallow | Brick yard, milk churns, steam from the boiling house |
| `boiling_house` | factory | Milk vat, foreman's desk, copper pans, melangeur stones | Sweet heat, copper and brown, the one warm room in the game |
| `boiler_house` | factory | Wedged valve, stoker's board, Crale, the chase | Black iron, red glow from the firebox, a gauge needle creeping up |

## Look
Reuses the Soho palette (look-bible) with three changes: warmth (the boiling house is the only place gaslight is not the warmest light, the firebox is), a cocoa-brown and copper accent set (`#5A3A26`, `#B8733A`, cream `#EBDDBF`), and a sugar-sweet haze in the fog (a light brown mix on the factory side). Quaker plainness: no gilt, no carved signs, painted black-on-cream lettering.

## Set pieces (the 3D blockout order)
1. **The Refreshment Room table.** Half-eaten tray, silver tongs, a dropped tin. Clue density: 3 clues in one frame.
2. **The dairy yard.** Churns with lead seals, a cart, Garrick whistling. Seals are readable at 2 m.
3. **The boiling house.** Copper pans, a long vat, belt-driven stirrers, the milk vat with the brown bottle behind it.
4. **The boiler house chase.** Gauge needle rising (the timer), Crale runs for the stokehole, catwalk over the firebox, pipes that hiss on a countdown.
5. **The explosion.** Triggered if the valve is not freed in time, or by Crale's own fire. Rendered as a hero beat: the shutters blow out, melted chocolate rains over the yard (the visual joke), then quiet.

## Not yet built
- All dialogue (`steward_interview`, `garrick_interview`, `penhallow_interview`, `crale_confrontation`).
- The Westminster and factory scenes, props, and character models (Wick, Garrick, Penhallow, Crale).
- The explosion and the pressure timer.
- Meshy assets: none ordered. A hero list would be copper pan, milk churn, conching machine, boiler and gauge.
