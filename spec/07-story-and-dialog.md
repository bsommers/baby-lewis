# 07 — Story and dialog

## Historical frame (1854)
- **Broad Street cholera outbreak**, late August to September 1854: about 616 deaths, centred on the Broad Street pump in Soho. Dr John Snow mapped the deaths and persuaded the parish to remove the pump handle on 8 September. Miasma theory ("bad air") was still the official view.
- The Crimean War is under way, so the papers are full of it. The Lion Brewery workers mostly escaped the outbreak because they drank beer. The Poland Street workhouse was barely touched (it had its own well).
- The Thames is a sewer. The Great Stink is 1858 and Bazalgette's embankments come later, so in 1854 the river is open foreshore, wharves and stairs.
- Policing: the Metropolitan Police (1829) with a small Detective Branch (1842). Private inquiry agents exist and are not respected.

Use history as texture and plot fuel. Historical people appear only in the background (a notice signed by the parish board, a reference to "Dr Snow's map"). Don't give them invented crimes or speeches.

## Case 1 — "The Water Is Clean"
**Setup.** A water-company clerk dies in Golden Square with "cholera" symptoms. His sister says he was poisoned. Clara needs a story for Saturday's column.

**Truth.** The clerk found the company's records showing a cracked cesspit beside a private supply line and threatened to go to the parish board. Slade, the company agent, poisoned him with arsenic to make it look like the outbreak (the symptoms overlap) and is burning the ledgers at a riverside warehouse.

**Beats (≈ 60–90 min).**
1. Golden Square: examine the body site and talk to the sister → clues: *the clerk didn't drink pump water* (sister), *metallic smell on his cup* (examine).
2. The pub on Broad Street: interview Mrs Okafor → *the clerk met a man in a good coat gone shabby*. Press → *he paid in new coins*.
3. Deduction: **not cholera** (no pump water + metallic cup + death too quick).
4. The print shop: Clara pulls back issues → *the company advert lists a wharf address*.
5. Riverfront: Finn the mudlark (trade: a coin) → *ledgers burned at Cole's Wharf each night*. Brawl with two heavies on the wharf.
6. Inside the warehouse: stealth, then examine half-burnt ledgers → *a cesspit report signed by the victim*.
7. Deduction: **motive**. Accusation scene with Slade and Inspector Hale arriving. Slade runs, and there's a chase along the wharf onto a moored barge. You win it with a counter into the river, or by cutting off the stairs.
8. Coda: Clara writes the column. The Hale/Clara rivalry is seeded.

## Dialog format `dialog/v1` (JSON, schema in the factory)
```json
{
  "schema": "dialog/v1",
  "id": "okafor_interview",
  "speakers": { "clara": {"name": "Clara"}, "okafor": {"name": "Mrs Okafor"} },
  "start": "n1",
  "nodes": {
    "n1": { "speaker": "okafor", "text": "You're not police, and you're not drinking. So what are you?",
            "shot": "two_shot", "anim": "arms_crossed", "next": "c1" },
    "c1": { "choices": [
      { "text": "A friend of Mr Pell's sister.", "next": "n2" },
      { "text": "A writer. Paying.", "if": "fact:has_coin", "effects": ["item:-coin"], "next": "n3" },
      { "text": "[Present] The metal cup.", "present": "clue:metal_cup", "next": "n4" }
    ]},
    "n2": { "speaker": "okafor", "text": "He sat with a gentleman. Good coat, worn cuffs.",
            "reveals": ["clue:shabby_gentleman"], "press": "n2p", "next": "end" },
    "n2p": { "speaker": "okafor", "text": "...paid in new coin. Bright as a bride's ring.",
             "reveals": ["clue:new_coins"], "next": "end" },
    "n3": { "speaker": "okafor", "text": "Writers. God help us.", "next": "n2" },
    "n4": { "speaker": "okafor", "text": "Smells like the dye works. That's no fever.", "next": "n2" }
  },
  "barks": { "idle": ["Mind the step.", "Pump's shut, love."] }
}
```
Rules:
- **Conditions** (`if`) reference facts, clues, items and flags. **Effects** set them.
- **`reveals`** writes clues to the casebook. **`present`** consumes nothing; it checks that the player holds the clue.
- **`shot`** and **`anim`** are hints to the dialog director (camera and gesture). Voice lines are keyed `<dialogId>.<nodeId>`.
- Text style: period-flavoured but readable. No pastiche "forsooth". Contractions are fine. Under 200 characters per line.

## Tooling (`dialog.*` capabilities, see `10`)
- `dialog.validate`: schema, dangling `next`, unreachable nodes, unknown clue/fact ids (checked against the case JSON), line length, missing voice keys.
- `dialog.simulate`: walks every path given a starting fact set; reports reachable reveals and dead ends. It also proves that every clue a case needs is revealable.
- `dialog.export`: CSV/PO for VO scripts and localisation; `dialog.import` merges the translations back.
- `dialog.graph`: a Mermaid graph of a dialog for review.
- LLM-assisted drafting is allowed, but every generated line goes through `dialog.validate` and a human pass. Put writer notes in `notes` fields, never in `text`.
