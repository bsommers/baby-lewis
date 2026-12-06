# Wharf heavies (`thug_a`, `thug_b`) and the thug archetype - compact bible

Enemy archetype shared by `thug_a` and `thug_b` (the same body and skeleton; separate outfits, faces and weapons). 1.80 m and 1.74 m, 7.3 heads, broad. NPC budget <=30k tris. **Silhouette: the flat-cap barrel.** Wide shoulders, no neck, flat cap, rolled sleeves.

## 1. Six concepts (archetype)
| # | Concept | Pitch / 30 m read | Verdict |
|---|---|---|---|
| A | **Flat cap, waistcoat, rolled sleeves** | Bulky torso with a wedge cap | CHOSEN |
| B | Sailor in a pea jacket | Reads sailors in crowds | Rejected |
| C | Coal-whipper's leather hat | Odd for Soho | Rejected (river crowd) |
| D | Navvy in smock and neckerchief | Reads friendly | Rejected |
| E | Gentleman bruiser in a frock coat | Collides with Slade/Hale | Rejected |
| F | Hooded thief | Face hidden | Rejected |
Period: flat caps were not yet universal in 1854; use a soft, round, peaked cloth cap (a "billycock/jockey cap") with a shallow brim. Waistcoats and rolled shirtsleeves were typical of dock labour.

## 2. Personality to posture
Bully: chest forward, head low. Lazy cruelty: slow roll of the shoulders, cracking knuckles. Cautious animal: backs when a counter lands. Loyal to pay: looks at Slade's silhouette for orders.

## 3. Faces
`thug_a`: heavy jaw, broken nose, tiny dark eyes `#2E2A27`, stubble, scar over the lip, pink-red skin. `thug_b`: wiry, long face, gap teeth, red moustache `#8A4A2A`, squinting grey eyes. Faces are "character", not idealised.

## 4. Costume (colour-coded for fast identification)
| | thug_a | thug_b |
|---|---|---|
| Cap | tweed brown `#5A4A38` | charcoal `#3C3C3E` |
| Waistcoat | **oxblood `#7A1E22`** (the danger accent) | dusty grey-green `#5C6256` |
| Shirt | dirty cream sleeves rolled | blue-grey striped sleeves rolled |
| Trousers | dark brown `#3A2F26` | black-brown `#2B2A28` |
| Boots | heavy black | worn tan |
| Weapon | belaying pin / bottle | boat hook / short cudgel |
Wear: grease marks, sweat patch, a neckerchief `#9A7A3A` (a), a ripped pocket (b). No variants needed; a `thug_wet` material alt is allowed.

## 5. Expressions (6) and gestures (4)
`neutral`, `sneer`, `angry`, `pained`, `stunned`, `fear_flee`. Gestures: `g_crack_knuckles`, `g_point_menace`, `g_beckon`, `g_shrug`.

## 6. Combat locomotion
Telegraph: shoulder dip then swing, lamp-glint on the weapon (a metal ring or brass tip on the weapon is required). Clips: guard idle, swing, lunge, grab, stagger, knockdown, flee. Attack-limit rule: max 3 active; others circle. Cloth: waistcoat tails (1 chain x 2), cap rigid, neckerchief (1 x 2).
