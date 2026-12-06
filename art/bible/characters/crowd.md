# Crowd kit (`crowd_*`) - plan

Budget: <=12k tris per assembled figure, <=55 bones, a 1024 atlas per body+outfit family. All share one skeleton (the same rig as the named NPCs, reduced weights). Named-five silhouettes must stay unique; crowd avoids their signature combos: no teal coat, no plum shawl+headwrap, no top hat with a tailcoat, no big-jacket child.

## Bodies (3)
| Body | Height | Build | Notes |
|---|---|---|---|
| `crowd_m_a` | 1.75 m | average man | broad enough for the coat |
| `crowd_m_b` | 1.68 m | stocky man | for labourers, hawkers |
| `crowd_f_a` | 1.62 m | average woman | dress/skirt compatible; a skirt hem ring of 4 bones |
Facial variation: 3 head variants per body (swapped in the material atlas via UV shifts), 4 skin tone ramps, 5 hair colours.

## Outfits (6)
1. Labourer: smock/shirt, braces, rough trousers (browns/greys).
2. Clerk: dark frock coat, white collar (the lower-grade Slade-lite, no top hat).
3. Costermonger: waistcoat, neckerchief, apron, a basket prop (the cheerful note).
4. Working woman: shawl (grey/brown/ochre only), apron, plain skirt.
5. Lady/gentleman respectable: cloak or caped coat, dark bonnet.
6. Mourner/cholera-aware: dark clothes, handkerchief at the mouth (period flavour).
Palette rule: muted browns, greys, slate-blues; no saturated teal, plum, oxblood or ochre scarf. Clothing colours are a small set of 8 tints, shader-tinted.

## Hats (4)
`cap_cloth` (round peaked cap), `bowler` (rare, 20%), `bonnet` (women, 2 colours), `no_hat_hair` (hair-only, tied scarf variant). A top hat is excluded to protect Slade.

## Assembly and tests
- 3 bodies x 6 outfits x 4 hats = 72 combos, but hat/outfit are gated (bonnet only on f_a, skirt only on f_a) so ~48 valid; authored seeded so each street is reproducible.
- Animation: walk x3 speeds, idle x3 (look, stand, lean), talk, flinch, flee; offset phases.
- Silhouette test: 20 crowd figures at 30 m in fog with Clara among them; Clara must be found in <2 s by a first-time viewer.
- Props: basket, umbrella, newspaper, barrel (each as a separate bone-less add-on).
