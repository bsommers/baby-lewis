# Changelog

All notable changes to this project are documented here. Format follows [Keep a Changelog](https://keepachangelog.com/); versions follow [SemVer](https://semver.org/).

## [Unreleased]

## [v0.2.0] - 2026-12-22

Case 2 now opens when the game starts, with new hero props, a two-wheeled chase cart and a fixed skirt for Clara.

### Added
- Shawls and waist aprons for the three bystander women (new `shawl_wool` and `apron_waist` garments), so they no longer look alike.
- Six Meshy hero props (90 credits): the Broad Street pump, a cast-iron lantern on every gas lamp, a donkey boiler and a feed valve in the boiler house, a copper chocolate pan in the boiling house, and the carts in the Crale chase. Code-built stand-ins remain as a fallback.
- `--chase` launch option (`tools/godot.sh --path game -- --chase`) that starts the Crale chase on the Works street, for checking the chase course.
- `tools/props/meshy_prop_prep.py`, which scales a Meshy model to real size, puts its origin at the bottom centre and shrinks its textures for the game.

### Changed
- The chase cart is two-wheeled (`tools/props/cart_two_wheel.py` drops the front pair Meshy made and moves the back pair under the middle, then removes the old back-axle hangers left under the bed).
- The game now opens on Case 2 (`scenes/case02_main.tscn`); Broad Street stays playable from `scenes/main.tscn` (README shows how).
- Shawl hem is a smooth curve with a deeper V at the chest.

### Removed
- The older code-built Clara (model, textures, scene, scripts and tests, including the failing `test_no_thigh_skirt_penetration`), which the game had stopped using. Her recipe and `tools/chars/hero_build.py` stay: the Meshy Clara reads the recipe for sockets and coat springs. The animation reel now shows the Meshy Clara.

### Fixed
- Clara's skirt no longer tears into flaps around her front leg when she jogs or sprints; a new test follows the skirt through five clips.

### Known issues
- Clara's skirt hem flares a little high in the jog, and the top of her stocking shows slightly in front of the hem at full sprint.

## [v0.1.0] - 2026-12-19

First tagged release: a playable Case 2 and the Broad Street block, built procedurally with Meshy-made Clara as the player.

### Added
- Clara (Meshy model) as the playable character: rig, spring-bone skirt and coat, 25 face shapes, blink, walk/run/jump animations.
- Soho Broad Street district: worn-surface shaders, drizzle and chimney smoke, fog banks, lit pub at the far end.
- Case 2, "Explosion in the Chocolate Factory": case data, four locations (Palace Yard, Works Gate, boiling house, boiler house), six dialogued characters with bodies, clue props, casebook and accusation screen, boiler pressure timer and explosion, Crale chase and ending screen.
- Crale chase course: carts and stalls that slow him and make Clara weave, plus a court shortcut.
- Signboards at street ends showing where each way leads.
- Varied NPC dress (neckties, period dresses), three bystander women, trades along the Works street (tannery, butcher, pubs and more), moonlit rooflines, horse and hansom cab, 79 synthesized voice lines.
- Standalone asset library (separate private repository).

### Changed
- Boiling house limewash no longer shows hard brown blotches.

### Fixed
- Walking off the edge of courts, side streets and street ends.

### Known issues
- `test_no_thigh_skirt_penetration` fails (Clara's skirt clips her thighs by up to 8 cm).
- Voice accents are weak; not yet listened to by the owner.
- `main.tscn` still opens Broad Street; Case 2 plays from `scenes/case02_main.tscn`.
