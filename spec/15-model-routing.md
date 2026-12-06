# 15 — Model routing

> **Update 2026-12-05 (owner decision):** Fable 5.2 ran out of usage credits, so the creative tasks (W1-V, W1-K) run on **Sonnet** for now. Rule going forward: where the table below says Fable, use **Opus** unless Haiku or Sonnet is enough. Fable can return for critique passes once credits are added. The `[allow-expensive-model]` token is still needed for Opus.

The owner's decision (2026-12-05): **Fable 5.2 (`claude-fable-5-2`) does the imaginative exploration and the crafting of visuals and characters.** The other tiers keep their usual jobs.

| Model | Use it for | Don't use it for |
|---|---|---|
| **Fable 5.2** (`model: "fable"`) | Look bible and mood frames; palette and lighting studies; district visual identity; character bibles, silhouettes, costumes, expression and gesture sheets; concept-image and Meshy prompt crafting (including the shared look suffix); hero-prop design; critique of concepts, Meshy outputs, turntables and district screenshots against the bible | Pipeline code, schemas, validators, batch runs, mechanical edits |
| **Sonnet 5.5** | Capabilities, Godot scripts, shaders (implementing what Fable specified), integration, debugging, code review, planning and research agents | Final judgement on whether the look is right |
| **Haiku 5.5** | Meshy batch execution from an approved `props.plan`, file moves, lint and format fixes, intake runs | Creative decisions |
| **Opus 5.5** | Only for architecture or a high-risk security audit (for example, reviewing the key-handling wrapper before first real use) | Everything else |

## Where Fable sits in the pipeline
```
Fable: explore (many options) → converge (2–3 picks) → owner approves
   → Fable writes prompts / specs  → Haiku/Sonnet run Meshy + build
   → look.shots / turntables       → Fable critiques against the bible → Sonnet fixes → repeat
```
- **Divergent first:** each exploration task produces at least 6 distinct directions before narrowing (e.g. six Clara silhouettes, five Soho lighting moods).
- **Outputs are files, not chat:** `art/bible/look-bible.md`, `art/bible/characters/<id>.md`, `art/prompts/*.json` (prompt, negative, seed, look suffix, intended Meshy tool), `art/reviews/<date>-<subject>.md` (verdict, specific fixes).
- **Credits stay gated:** Fable writes prompts. Every credit-spending Meshy call still goes through the `ask` permission rules (`09`). Fable explores in text and with cheap `meshy_text_to_image` previews, never with mass 3D generation.
- **Originality:** the bible states the no-show-likeness rule (`02`). Fable's critique pass checks every character concept against it.

## Spawning
The global hook `cheap-planning-model-guard.py` blocks Opus/Fable for planning-type agents unless the prompt contains `[allow-expensive-model]`. Creative agents for this project add that token. That is the owner's approval for these tasks only, not for planning or research agents:
```
Agent({ description: "Clara character bible", model: "fable",
        prompt: "[allow-expensive-model] Craft Clara Vane's character bible per spec/05 ..." })
```
Keep Fable agent replies short (a summary plus the file paths written). The work goes into the files.

## Factory follow-up
- Add a `creative` tier to `guide.route` model suggestions: tasks tagged `visual-exploration`, `character-crafting`, `lookdev-critique` and `prompt-crafting` → `fable`.
- Swarm templates: a `role: art-director` (fable) that owns `art/bible/**` and `art/prompts/**`. Other agents read those paths and never write them.
- Record in `docs/LEARNINGS-BABY-LEWIS.md` whether Fable's prompts actually reduced Meshy retries, so the factory has data on whether the cost is worth it.
