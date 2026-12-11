# Fog & Gaslight: creative brief

![Fog & Gaslight banner](../assets/brand/banner.png)

*A brief for a story writer or creative partner. No engineering knowledge needed.*
*Working title: Fog & Gaslight (repo name `baby-lewis`). Everything below comes from what is already written in this repository. Where the repo says nothing, this brief says **Open question** rather than inventing an answer.*

**Contents:** [Premise](#1-the-premise) | [World](#2-world-and-setting-london-1854) | [Tone](#3-tone) | [Characters](#4-characters) | [Story structure](#5-story-structure-and-case-design) | [Visual look](#6-the-visual-look) | [Built vs planned](#7-what-is-built-and-what-is-planned) | [Open questions](#8-open-questions-for-the-writer) | [Glossary](#9-glossary) | [Where to read more](#10-the-rest-of-the-documentation)

## 1. The premise

London, late summer 1854. Cholera is spreading through Soho, the fog off the Thames never lifts, and a string of deaths that look like the outbreak are not what they seem.

**Clara Vane**, 26, works by day as a compositor (a typesetter) at a print shop on Golden Square. By night she sells crime columns to a penny weekly under a man's name, and to write them she has to solve the cases first.

You play Clara in third person, on foot and in full view: you see her whole body, her coat, her face. You question witnesses, read scenes, piece clues into deductions, and fight or run when a suspect pushes back. The game is a **mystery first, an action game second**: fighting and chasing are how a deduction gets tested, not padding.

The slice we are building is **Case 1, "The Water Is Clean"**, about 60 to 90 minutes, set in Soho and on the Thames riverfront, over one night.

**The four pillars** (from `spec/02-overview.md`)
1. **London is a character.** Fog, the hiss of gas lamps, wet cobbles, the river smell you can almost see.
2. **Think, then act.** Investigation drives progress; action tests a deduction.
3. **A heroine you watch.** The camera frames Clara fully. Costume, posture and expression matter as much as the streets.
4. **Grounded history, light touch.** 1854 is real. History is texture, not a lecture.

## 2. World and setting: London, 1854

All of this is from the story spec ([`spec/07-story-and-dialog.md`](../spec/07-story-and-dialog.md)).

- **The Broad Street cholera outbreak**, late August to September 1854: about 616 deaths centred on the Broad Street pump in Soho. Dr John Snow mapped the deaths and persuaded the parish to remove the pump handle on 8 September. The official view was still "miasma" (bad air).
- **The Crimean War** is on, so the papers are full of it.
- **The Lion Brewery** workers mostly escaped the outbreak because they drank beer. The Poland Street workhouse was barely touched (it had its own well).
- **The Thames is a sewer**, but the Great Stink (1858) and Bazalgette's embankments are still to come. In 1854 the river is open foreshore, wharves and stairs.
- **Policing:** the Metropolitan Police (1829) has a small Detective Branch (1842). Private inquiry agents exist and are not respected.
- **Rule for history:** real people appear only in the background (a notice signed by the parish board, a mention of "Dr Snow's map"). We do not give them invented crimes or speeches. Real deaths are backdrop; the crimes are fictional.

**Places in the slice**

| Place | What it is | Feel |
|---|---|---|
| Soho: Broad Street and the pump | The junction at the centre of the outbreak | Hush, shuttered windows, lime-wash crosses, cholera notices, queue of buckets |
| Golden Square | Where the clerk dies; the print shop door is here | More open sky, plane trees, pearl dawn light |
| Poland Street court | A narrow court with laundry lines | Densest fog, one lamp, an open door spilling light |
| The pub on Broad Street | Mrs Okafor's pub | Fire, beer engine, pewter, cool blue windows |
| The print shop | Clara's day job | Lantern light on paper, type cases, hanging proofs |
| The riverfront | Wharf, river stairs, warehouses, lighters, foreshore at low tide | Cold, exposed, brazier as the only warm light |
| Cole's Wharf warehouse | Where the ledgers burn | Stealth, then a confrontation |

Source: [`art/bible/districts/soho.md`](../art/bible/districts/soho.md), [`art/bible/districts/riverfront.md`](../art/bible/districts/riverfront.md).

## 3. Tone

"Victorian lady-detective dramas: **witty, stubborn, period-aware, a little romantic, never grim for its own sake.**" (`spec/02-overview.md`)

- Dialogue is period-flavoured but readable. No pastiche ("forsooth"). Contractions are fine. Lines stay under 200 characters.
- The mood of the look is *calm, lonely, romantic, a little uneasy* by night (a hush with one human figure) and *hope and fatigue* at dawn. See [section 6](#6-the-visual-look).
- **Originality is a hard rule.** No character, name, plot or look may echo *Miss Scarlet and the Duke* or any other TV show. Every review checks for this.
- **Violence level** is an open question (see section 8). The current design is fisticuffs: strikes, counters, shoves into the river, improvised weapons (bottle, chair, oar). No firearms in the slice.

## 4. Characters

All original. Historical figures appear only as background references. Full bibles (silhouette, personality-to-posture, face, costume, expressions, gestures) are in [`art/bible/characters/`](../art/bible/characters/README.md).

| Who | Age | Role | One-line read |
|---|---|---|---|
| **Clara Vane** | 26 | Heroine. Compositor by day, anonymous crime writer by night | Stubborn, curious, wry, guarded. Deep teal redingote with a short pelerine over a grey day dress, ink-stained fingers, chestnut hair pinned up with loose strands, a satchel (notebook, pencil, a hatpin she uses as a lockpick). Expressive brows; her right brow lifts more easily. |
| **Mrs Adaeze Okafor** | 50 | Landlady of the Broad Street pub. Witness | Sharp, protective, dry humour, warm underneath. Crossed plum shawl, apron, indigo headwrap tied in a London fashion; her mother was Igbo. |
| **Inspector Tobias Hale** | 38 | Metropolitan Police Detective Branch. Rival and reluctant ally | Weary-observant, proud, dry, reluctantly kind (softens at Finn). Greatcoat with a short cape; **soft hat, not a bowler** (an owner decision, so he does not look like a generic TV detective). |
| **Finn** | 12 | Mudlark and river informant | Wary, cheeky, hungry, brave when cornered, loyal-ish. Jacket far too big, sleeves past his hands, bare feet, mud to the knees. Trades what he saw for a coin. |
| **Josiah Slade** | 45 | Water-company agent. The killer | Controlled, smooth, "pleasant at 5 m, wrong at 1 m". Top hat, narrow tailcoat gone shabby; **frayed cuffs are a key clue**. |
| **Wharf heavies** (`thug_a`, `thug_b`) | n/a | Enemies in the wharf brawl | Bullies; cautious when a counter lands; loyal to pay. Cloth caps, waistcoats, rolled sleeves. |
| **Miss Pell** | n/a | The dead clerk's sister | Appears in the case data as the person who says her brother was poisoned. In the pub dialogue Mrs Okafor calls her "Annie". No bible exists yet. **Open question.** |
| **Mr Pell** | n/a | The dead water-company clerk | Never seen alive. Wrote a cesspit report and meant to take it to the parish board. |
| **The crowd** | n/a | Ambient pedestrians | Modular: 3 bodies, 6 outfits, 4 hats (labourer, clerk, costermonger, working woman, respectable lady or gentleman, cholera-aware mourner). |

**Silhouette rule** (a design tool, useful for you too): each named character must be recognisable as a black shape. Clara is the fitted flare with "T" shoulders; Hale the tall rectangle; Okafor the wide A-triangle; Finn the small slouching sack; Slade the thin chimney. Colour is reserved too: **teal belongs to Clara**, oxblood to enemies and danger, plum to Okafor.

The recipes and look of Clara have been built as a real 3D character. See [`CHARACTER-PIPELINE`](ARCHITECTURE.md#4-procedural-character-pipeline) and the reel frames in section 6.

## 5. Story structure and case design

The full narrative design document is [`STORY.md`](STORY.md). Summary:

**Case 1, "The Water Is Clean".**
- **Setup.** A water-company clerk, Mr Pell, dies in Golden Square with "cholera" symptoms. His sister says he was poisoned. Clara needs a story for Saturday's column.
- **Truth.** Pell found the company's records showing a cracked cesspit beside a private supply line and threatened to go to the parish board. Slade, the company agent, poisoned him with arsenic to pass it off as the outbreak (the symptoms overlap), and is burning the ledgers at Cole's Wharf.
- **Beats.** (1) Golden Square: the body site and the sister. (2) The pub: Mrs Okafor. (3) First deduction: not cholera. (4) The print shop: back issues give the company's wharf address. (5) The riverfront: Finn, then a brawl with two heavies. (6) Inside the warehouse: stealth, then half-burnt ledgers. (7) Second deduction (motive), the accusation with Hale arriving, and a chase along the wharf onto a barge. (8) Coda: Clara writes the column; the Hale and Clara rivalry is seeded.

**How a case works (design rules).**
- Every clue has **one physical place**, a text for the player's casebook, and a tag: *who, what, where, when, how, why*.
- A **deduction** links 2 or 3 clues or facts on a board. At least one input must come from talking or examining, not just picking something up.
- Every fact that opens a door has **at least two independent routes**, so a missed clue never blocks the story.
- **No pixel hunting:** clues shimmer when Clara is within 2 m and looking.
- **No game over.** A wrong accusation or a failed "present evidence" costs *composure* (5 points at the start). At zero the suspect walks out and you take a longer route through another witness.

![Case loop](img/case-loop.png)

*The loop of play: explore, examine, talk, record, deduce, unlock, test with action, accuse.*

**Dialogue tools you will use.** Dialogue is written as small graphs: each line has a speaker and text; the player chooses replies; a reply can be a **press** (push on a statement to get more) or a **present** (show a clue to contradict someone). Lines can reveal clues and carry hints for camera and gesture. Writer notes go in a `notes` field, never in the spoken text. See [`HOWTO.md`](HOWTO.md#4-write-or-edit-dialogue-for-a-writer) for how to propose changes without touching code.

## 6. The visual look

Chosen direction (owner-approved): **D1 "Grimshaw Wet Gaslight"** for night, with **D3 "Pearl Dawn Haze"** for morning and resolution scenes. D1 is a street after rain as Atkinson Grimshaw painted it: a dark mirror, lamps doubled in puddles, one human figure. D3 is the fog at 5 a.m., lamps being put out, the city grey-pink and exhausted. A little sulphur tint is allowed on the riverfront. Photoreal materials, soft bloom, and a *light* anime touch (soft face ramp, rim light, bright eye catchlights; **no outlines, no flat fills, no chibi proportions**).

**Palette in one glance** (full table in [`art/bible/look-bible.md`](../art/bible/look-bible.md)): gaslight `#FFB45A`, fog `#6E7F86`, haze `#8DA0A8`, moon `#7F95B0`, night shadow `#1B2430`, soot brick `#6B3B2E` / `#3A2620`, **Clara teal `#1F5C5A`** (unique to her), danger oxblood `#7A1E22` (one small spot per frame at most).

### Mood frames (generated with nano-banana, scored against the rubric)

Scores are from [`art/reviews/2026-12-06-mood-frames-round1.md`](../art/reviews/2026-12-06-mood-frames-round1.md). Pass bar for concept art: 70. Round 2 scores are visual estimates.

| Frame | Image | Score | Verdict |
|---|---|---|---|
| 01 Broad Street pump, wide (D1) | ![pump](../art/reviews/shots/moods/01_soho_pump_wide.png) | 78 | PASS. Strongest frame: three fog planes, halo on every lamp, wet setts |
| 02 Clara under a lamp (round 2) | ![clara](../art/reviews/shots/moods/02_clara_lamp_rim_r2.png) | 64, then about 78 | PASS after re-roll. The approved costume came through |
| 03 Court with laundry lines | ![court](../art/reviews/shots/moods/03_court_laundry.png) | 78 | PASS. Excellent brick; open door is the brightest value |
| 04 Pub interior (round 2) | ![pub](../art/reviews/shots/moods/04_pub_interior_r2.png) | 68, then about 74 | PASS with crop (thin black bars) |
| 05 Print shop (round 2) | ![print shop](../art/reviews/shots/moods/05_print_shop_night_r2.png) | 72, then about 76 | PASS with crop |
| 06 Wharf at low tide | ![low tide](../art/reviews/shots/moods/06_wharf_low_tide.png) | 78 | PASS. Brazier as the only warm accent |
| 07 Wharf at high tide | ![high tide](../art/reviews/shots/moods/07_wharf_high_tide.png) | 75 | PASS. Black water, lamp streaks |
| 08 Dawn, Golden Square (D3) | ![dawn](../art/reviews/shots/moods/08_dawn_golden_sq.png) | 73 | PASS. No black anywhere |
| 09 Chiaroscuro reveal | ![reveal](../art/reviews/shots/moods/09_chiaroscuro_reveal.png) | 78 | PASS. One lamp, a top hat that points to Slade |
| 10 Dialogue over the shoulder (round 2) | ![dialog](../art/reviews/shots/moods/10_dialog_bokeh_r2.png) | 73, then about 74 | REVISE (the generator keeps putting a bowler on the inspector) |

Mean of round 1: 74. Frames 02, 04, 05 and 10 were re-rolled once (12 credits) after prompt fixes. Lessons learned about prompting (garment parts work, adjectives drift; hat styles are unreliable) are at the end of the review file.

### Clara, built in 3D

Clara now exists as a procedurally built, rigged, animated 3D character: teal redingote with pelerine and split tails, skirt, bonnet, boots, hair, 15 mouth shapes (visemes) and 8 expressions. Contact sheet from the first animation reel (idle, walk, sprint, roll, punch, skirt test, faces under lamp, fog and interior lighting):

![Clara reel contact sheet](../art/reviews/clara-reel-r1/clara-contact-sheet.png)

The reel has not yet been scored against the rubric (the gate is 75 or more). **Open question for the art lead.**

### What the look rules mean for a writer
- Describe scenes in light and fog, not just objects: *where is the lamp, what does it pick out, what is half-seen?*
- Each location has a signature light source (the pump lamp, the court's open door, the pub fire, the print-shop lantern, the wharf brazier). A beat is stronger if it uses it.
- Teal on screen means Clara. If something else is teal, it is a deliberate signal.

## 7. What is built and what is planned

| Area | State | Notes |
|---|---|---|
| Design spec, look bible, character bibles | **Written** | `spec/` (draft), `art/bible/` |
| Mood frames | **10 made, 4 re-rolled** | Mean 74 in round 1; 6 usable as lookdev references |
| Clara (3D, rigged, animated, springy coat) | **Built, reel rendered, not yet scored** | 46,992 triangles, 77 bones, procedural, zero Meshy credits |
| Crowd man (test figure) | **Built** | Proves the pipeline: 11.9k triangles, 31 bones |
| Other cast (Hale, Okafor, Finn, Slade, thugs, crowd) | **Planned** | Bibles and prompt files exist; 3D builds are phase P1c |
| Case 1 data | **Built** (clues, deductions, accusations, gates) | 14 clues, 8 deductions, 3 accusations |
| Dialogue | **1 of 4 written**: `okafor_interview` | `sister_interview`, `finn_trade`, `slade_confrontation` are referenced but not yet written. **Open: writer opportunity** |
| Props (65 catalogued) | **Planned**, none generated | Pump, lamps, press, ledger, notice board, and so on |
| Soho: Broad Street block | **First pass playable**, not yet scored | Pump, pub, print shop front, brewery gate, court; no interiors, people or sound |
| Riverfront | **Planned** (district art bible exists) | Look-dev has first renders and a gap list |
| Audio | **Planned**: 10 music cues specified, prompts ready, no audio files yet | Songs by hand in Flow Music; generative score as fallback |
| Combat, chase, stealth, deduction UI | **Engine skeleton and tests exist**; content planned | Phases P4 and P5 |

The plan, in order: **P1** characters (Clara first, then the cast), **P2** key props, **P3** the Soho block, **P4** the investigation slice, **P5** action, **P6** audio, **P7** release. Details and budgets are in [`spec/16-revised-plan-procedural-first.md`](../spec/16-revised-plan-procedural-first.md) and summarised in [`PURPOSE.md`](PURPOSE.md#how-we-make-things-the-asset-ladder).

The index of everything made so far, with status per file, is the [asset library](../assets/library/INDEX.md).

## 8. Open questions for the writer

These are gaps in the repo. Please answer or push back; none are decided.

**Story and world**
1. **The penny weekly.** Its name, its editor, the male pen name Clara uses, who (if anyone) knows. The repo says only that she sells crime columns under a man's name. **Open question.**
2. **Clara's backstory.** Where she learned to fight, pick locks, and read evidence; family; why she needs the work. Not specified. **Open question.**
3. **Hale and Clara.** "Rival and reluctant ally", a rivalry "seeded" in the coda. How do they know each other? Is there romance (the tone says "a little romantic")? **Open question.**
4. **The Pells.** First names, the sister's character (Okafor calls her "Annie"), how Clara first hears of the death. **Open question.**
5. **Slade.** Is he alone, or does the water company know? The spec says only that he is the agent who poisoned Pell. The company's name and owner are not given. **Open question.**
6. **The ending.** Exactly what the Saturday column says, what Hale does with Slade, and what happens to the cesspit (the history says the pump handle is removed on 8 September; where does our night fall relative to that?). **Open question.**
7. **Season arc.** The spec lists "further cases and the season arc" as out of scope for the slice and gives no content. **Open question.**
8. **Real-world sensitivity.** The design keeps real deaths as backdrop. Is that boundary right for the stories you want to tell?

**Dialogue to write** (the case data already says what each must reveal)
9. `sister_interview`: reveals *no_pump_water*, *parish_threat*, and a second route to *quick_death*.
10. `finn_trade`: Finn trades for a coin; reveals *ledgers_burned*.
11. `slade_confrontation`: the accusation scene; Hale arrives; Slade runs.
12. Barks (short idle lines) for each character, and Hale's and Finn's first meetings with Clara.

**Design decisions pending with the owner** (from `spec/14`)
13. Confirm that "second person" means a full-body third-person camera, or whether there are true second-person moments (seeing Clara through someone else's eyes).
14. Keep the title *Fog & Gaslight* and the name *Clara Vane*, or replace.
15. Rating and violence: fisticuffs only, or blood and weapons.
16. Voice acting: none, placeholder text-to-speech, or cast actors.

## 9. Glossary

| Term | Meaning |
|---|---|
| **Casebook** | The player's notebook: every clue found and every fact established |
| **Clue** | A single piece of evidence with one location and a tag (who, what, where, when, how, why) |
| **Fact** | A conclusion the game now treats as true, created by a deduction (for example *not cholera*) |
| **Deduction** | Linking 2 or 3 clues or facts on the board to yield a new fact |
| **Accusation** | Naming a suspect with the facts that prove it; wrong ones cost composure |
| **Composure** | A 0 to 5 pool that replaces a fail state; at zero the suspect walks and you take a longer route |
| **Press / Present** | In conversation: press a statement for more; present a clue to contradict it |
| **Keen Eye** | A technique that shows clue shimmer from 6 m instead of 2 m |
| **Mood frame** | A concept image used to fix the look, not a game asset |
| **D1 / D3** | The two chosen look directions: Grimshaw Wet Gaslight and Pearl Dawn Haze |
| **Look bible** | The document that defines palette, light, fog and rules for the look |
| **Silhouette test** | Can you tell who it is from a black shape? |
| **Setts** | The granite paving blocks of 1850s streets (not round cobbles) |
| **Mudlark** | A scavenger who searches the river foreshore at low tide |
| **Redingote / pelerine** | Clara's fitted knee-length coat and its short shoulder cape |
| **Rung (asset ladder)** | How an asset is made: code, CC0 library, LLM-authored recipe, or paid generator |
| **Procedural** | Built by a script from a recipe and a seed, identical every time |
| **Phase P1 to P7** | The build order: characters, props, districts, investigation, action, audio, release |

## 10. The rest of the documentation

| Document | For |
|---|---|
| [`README.md`](../README.md) | Project front page and quick start |
| [`docs/README.md`](README.md) | Index of all documentation |
| [`STORY.md`](STORY.md) | Narrative design: case graph, beats, dialogue format, writer workflow |
| [`PURPOSE.md`](PURPOSE.md) | Why this project exists, its principles and constraints |
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | How the game and the tools are built (technical) |
| [`HOWTO.md`](HOWTO.md) | Recipes: run, build a character, edit a case, regenerate graphics and the library |
| [`GAME-FACTORY-UPSTREAM.md`](GAME-FACTORY-UPSTREAM.md) | Tooling worth sharing with the wider game factory |
| [`assets/library/INDEX.md`](../assets/library/INDEX.md) | Index of every asset with status, scores and credits |
| [`spec/README.md`](../spec/README.md) | The original design spec, file by file |
| [`art/bible/look-bible.md`](../art/bible/look-bible.md) | The look: palette, light, fog |
| [`art/bible/characters/README.md`](../art/bible/characters/README.md) | The cast bibles |
| [`art/reviews/README.md`](../art/reviews/README.md) | The scoring rubric for art |
