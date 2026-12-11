# Case 2 cast: "Explosion in the Chocolate Factory"

Recipes for the new faces are `game/data/characters/{lord_potts,dr_pharizon,mr_smith}.json`. Dialogues are in `game/data/dialog/`. Wick, Garrick, Hannah Penhallow and Crale have no recipe yet.

| Id | Who | Look | Silhouette |
|---|---|---|---|
| `lord_potts` | Lord Potts, 62, sponsor of the Metropolis Water and Sewers Bill | Heavy and pale, grey side-whiskers (`#BDB8B0`), black frock coat, shawl over his knees, a fan held by a clerk | Round and slumped in a chair |
| `dr_pharizon` | Dr Pharizon, 48, the House surgeon | Lean, tired, brown hair, dark frock coat and bowler, rolled shirt-sleeves, an inkpot and notebook | Thin, sleeves up, a bag at his side |
| `mr_smith` | "A. Smith, inspector of weights" (the false name Crale uses at the Works) | Crale in disguise: **brown mutton-chop whiskers** (`#4A3524`, "lambchops", false and gummed on), a bowler, a plain frock coat, a smile that is a little too good | Square and ordinary, the whiskers are the whole face |

## Smith and Crale
Mr Smith is **not a separate person**: he is Augustus Crale with false whiskers. Crale himself is clean-shaven with a long, pale, pleasant face, a good coat and an adjustable smile. The tell is the loose whisker stuck to his collar in `crale_confrontation` (Clara: "Gum arabic, I think"). Clues that point at the disguise: Garrick's "pair of lambchops", Hannah's margin note in the gate book, the gate-book clue text. Recipe note: `facial_hair.removable` is `true`.

## Build status
- The recipe schema now accepts an optional `facial_hair` object (`style`, `colour`, `removable`). **The builder does not render it yet**: face hair needs a mesh or a texture decal, and none exists. Until then, Smith and Potts are bare-faced in game.
- Hair, clothing and body are the same MPFB `game_engine` rig as the crowd kit (12k tris, 55 bones).
