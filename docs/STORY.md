# Story and narrative design

[Back to the creative brief](CREATIVE-BRIEF.md) | [Docs index](README.md)

Narrative design for *Fog & Gaslight*. It describes what is **already decided** in the repo (spec 02, 06, 07; the Case 1 data in `game/data/cases/case01_water_is_clean.json`; the dialogue in `game/data/dialog/`) and marks every gap as **Open question**. Nothing here is invented beyond those sources.

## 1. Story spine

| Element | Content | Source |
|---|---|---|
| Protagonist | Clara Vane, 26, compositor and anonymous crime writer | spec/02 |
| Time and place | London, late summer 1854, Soho and the Thames | spec/02, 07 |
| Engine of plot | Solve crimes in order to write them; a column due Saturday | spec/07 |
| Antagonist (Case 1) | Josiah Slade, water-company agent | spec/07 |
| Foil | Inspector Tobias Hale: rival and reluctant ally | spec/05 |
| Theme | Truth against official belief: miasma versus water, the company line versus the ledger | spec/07 (implicit in the outbreak) |
| Season arc | Out of scope for the slice. **Open question** | spec/02 |

## 2. Case 1: the truth and the player's path

**Truth (what really happened).** Mr Pell, a water-company clerk, found records showing a cracked cesspit beside a private supply line. He signed a report and said he had "papers the parish board must see". Slade poisoned him with arsenic, whose symptoms overlap with cholera, so the death would pass as the outbreak. Slade is now burning the company ledgers each night at Cole's Wharf.

**What the player experiences.**

```
Golden Square -> pub -> (deduction: not cholera) -> print shop -> riverfront (Finn, brawl)
   -> Cole's warehouse (stealth, ledgers) -> (deduction: motive) -> accusation -> chase -> coda
```

| # | Beat | Place | Mode | Clues gained | Source of clue |
|---|---|---|---|---|---|
| 1 | The body site and Pell's sister | Golden Square | examine, dialogue | no_pump_water, parish_threat, quick_death, metal_cup, healthy_household | dialogue `sister_interview`; spots: tin cup, body site, lodging kitchen |
| 2 | Mrs Okafor | Pub on Broad Street | dialogue (press, present) | shabby_gentleman, new_coins, river_mud | `okafor_interview`; spot: corner bench |
| 3 | **Deduction: not cholera** | any | deduction board | fact: not_cholera | see section 3 |
| 4 | Back issues at the print shop | Print shop | examine | wharf_address | spot: back issues |
| 5 | Finn the mudlark; two heavies | Riverfront | dialogue (trade a coin), brawl | ledgers_burned, burnt_scrap, night_watch | `finn_trade`; spots: river stairs, gate log |
| 6 | Half-burnt ledgers | Cole's warehouse | stealth, examine | cesspit_report, slade_payroll | spots: burnt ledgers, agent desk |
| 7 | **Deduction: motive**, accusation, chase | warehouse then wharf | deduction, dialogue, chase | fact: motive | `slade_confrontation`; Hale arrives; Slade runs, chase onto a moored barge; win with a counter into the river or by cutting off the stairs |
| 8 | Coda | Print shop | cutscene | none | Clara writes the column; the Hale and Clara rivalry is seeded |

## 3. The case graph

All 14 clues, 8 deductions and 3 accusations below are taken from the case file. Two independent routes to every gating fact is a validator rule.

```mermaid
flowchart LR
  subgraph Clues
    NPW[no_pump_water]:::dlg
    PT[parish_threat]:::dlg
    QD[quick_death]:::dlg
    MC[metal_cup]:::spot
    HH[healthy_household]:::spot
    SG[shabby_gentleman]:::dlg
    NC[new_coins]:::dlg
    RM[river_mud]:::spot
    WA[wharf_address]:::spot
    LB[ledgers_burned]:::dlg
    BS[burnt_scrap]:::spot
    NW[night_watch]:::spot
    CR[cesspit_report]:::spot
    SP[slade_payroll]:::spot
  end
  NPW & MC & QD --> D1{{d_not_cholera}}
  QD & HH --> D2{{d_not_cholera_household}}
  D1 --> F1([FACT not_cholera])
  D2 --> F1
  SG & WA --> D3{{d_wharf_advert}}
  NC & RM --> D4{{d_wharf_mud}}
  D3 --> F2([FACT wharf_known])
  D4 --> F2
  LB & WA --> D5{{d_ledgers_finn}}
  BS & NW --> D6{{d_ledgers_scrap}}
  D5 --> F3([FACT ledgers_at_coles])
  D6 --> F3
  CR & F1 --> D7{{d_motive_report}}
  PT & SP --> D8{{d_motive_payroll}}
  D7 --> F4([FACT motive])
  D8 --> F4
  F2 -.opens.-> RIV[[riverfront]]
  F3 -.opens.-> WH[[Cole's warehouse]]
  F4 -.opens.-> SL[[Slade accusation]]
  F1 & F4 --> ACC((accuse Slade))
  classDef dlg fill:#2b3a45,stroke:#FFB45A,color:#fff
  classDef spot fill:#3a2620,stroke:#8DA0A8,color:#fff
```

Legend: amber outline = learned in dialogue, grey outline = found by examining a place or object. Gates from the case file: the riverfront needs *wharf_known*, the warehouse needs *ledgers_at_coles*, Finn needs the coin item, Slade needs *motive*.

**Accusations.** `accuse_slade` (needs *not_cholera* and *motive*) is correct. Two wrong ones are written as red herrings: `accuse_okafor` ("served the poison") and `accuse_finn` ("set the fires"). **Open question:** what the wrong accusations should say in scene, and whether the red herrings should be seeded in dialogue.

**Items.** One: a shilling (`coin`, Clara starts with one). The pub dialogue lets Clara pay it ("A writer. Paying."), and Finn is gated on holding it. As written, a player who pays Mrs Okafor has no coin for Finn. **Open question** (design check): is there a second coin source, or is the "paying" reply meant to be the costly shortcut?

## 4. Dialogue

### 4.1 Written: `okafor_interview` (15 nodes)

Clara opens by being challenged ("You're not police, and you're not drinking. So what are you?"). Choices: a friend of Mr Pell's sister; a writer, paying (spends the coin); present the metal cup; or lie that she is Detective Branch (which costs composure once, and Okafor sees through it). Then a hub where Clara can ask who Pell drank with, press about the gentleman (revealing *new_coins*), ask whether he seemed frightened, discuss the cup ("Arsenic's got a smell, if you know it. Garlic and old pennies."), or say it was not cholera.

What it shows about voice: Okafor is blunt and funny and gives information in exchange for respect, not pity. A model line: "Writers. God help us. Still, coin's coin."

### 4.2 Not yet written

| Dialogue id | Must reveal | Notes from the repo |
|---|---|---|
| `sister_interview` | no_pump_water, parish_threat, quick_death (second route) | The sister is "Miss Pell"; Okafor calls her "Annie". Golden Square. |
| `finn_trade` | ledgers_burned | Finn is gated on the coin; "Mudlark. Trades what he saw for a coin." |
| `slade_confrontation` | resolves the accusation | Slade is gated on *motive*; Hale arrives; Slade runs. |
| Barks | n/a | One idle line per speaker. Okafor has "Mind the step." and "Pump's shut, love." as examples. |

### 4.3 Format (what a writer needs to know)

A dialogue is a set of **nodes**. A **line node** has a speaker, the text (under 200 characters), and where to go next. A **choice node** offers replies. Extras:
- **press**: pushing on a statement jumps to a follow-up node.
- **present**: a reply that is only available if Clara holds a particular clue.
- **reveals**: the line writes a clue to the casebook.
- **if / effects**: conditions on facts, clues or items; effects that change them (for example spending the coin).
- **shot / anim**: hints for the camera (two-shot, over-the-shoulder, push-in) and the gesture.
- **notes**: for the writer only; never spoken.

Spoken-voice rule: period-flavoured, readable, no pastiche, contractions allowed. Voice lines are keyed `<dialogue id>.<node id>`.

The full contract is in [`ARCHITECTURE.md`](ARCHITECTURE.md#5-data-contracts); a worked editing recipe is in [`HOWTO.md`](HOWTO.md#4-write-or-edit-dialogue-for-a-writer).

## 5. Characters in the story

| Character | Wants | Speaks like | Gestures | Source |
|---|---|---|---|---|
| Clara | The truth, and a story to sell | Wry, stubborn | half-smile before a quip; hand on satchel strap when guarded | `art/bible/characters/clara.md` |
| Mrs Okafor | To protect her pub and her regulars | Sharp, dry | crossed arms, lips pressed before a quip | `mrs_okafor.md` |
| Hale | Order, credit for the arrest | Dry, tired | slow blink before replies; hands clasped behind | `inspector_hale.md` |
| Finn | A coin, and not to be caught | Cheeky, wary | head swivels; eyes follow the coin | `finn.md` |
| Slade | To bury the cesspit report | Smooth, controlled | head tilt; fingers on the cane head | `slade.md` |

The bibles also list eight expressions and six gestures per named character. They are the vocabulary the animators use, so a writer can specify them in `shot` and `anim` hints.

## 6. Tone guide

- **Witty, stubborn, period-aware, a little romantic, never grim for its own sake.**
- Use history as texture and fuel. Historical people only in the background.
- Allowed set pieces: the pump, a notice board, a funeral cart, the river at low tide, the lamplighter at dawn.
- Avoid: pastiche, lecturing about germ theory, reproducing any TV show's characters or plots.

## 7. Open questions (narrative)

See the numbered list in [`CREATIVE-BRIEF.md` section 8](CREATIVE-BRIEF.md#8-open-questions-for-the-writer). In short: the weekly's name and pen name, Clara's backstory, the Hale and Clara arc, the Pells, what the company knew, the exact ending and column, red-herring scenes, and the season arc.

## 8. Writer workflow

1. Read this file and the creative brief.
2. Draft in plain text or Markdown using the node layout above; mark clue reveals with `[reveals: clue_id]`.
3. An engineer (or the agent) converts the draft to `dialog/v1` JSON and runs the dialogue tests (`tools/run_tests.sh`).
4. Review in game or in the generated Mermaid graph; keep writer notes in `notes`.
