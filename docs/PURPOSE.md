# Purpose

[Docs index](README.md) | [Creative brief](CREATIVE-BRIEF.md)

## The problem

We want a game where you *watch a heroine think*: a Victorian lady detective in third person, in fog and gaslight, solving a mystery and defending her deductions with her fists and her feet. Three things make that hard for a small team working with AI tooling:

1. **Consistency.** AI image and 3D generators drift in style from one asset to the next. A look as specific as "Grimshaw wet gaslight with a light anime touch" needs a written bible, a scoring rubric and a way to regenerate assets to match it.
2. **Cost and reproducibility.** Paid generators spend credits, return different results each time, and delete outputs after a few days. A project that depends on them cannot be rebuilt.
3. **A mystery has to be solvable.** A case is a graph of clues, deductions and gates. If it is hand-written without validation, a missed clue can soft-lock the story.

## What this project is

*Fog & Gaslight* (working repo name `baby-lewis`) is:
- a **game**: a Godot 4.7 third-person action mystery set in London, 1854; the slice is Case 1, "The Water Is Clean", in Soho and on the Thames;
- a **procedural asset pipeline** that builds rigged, animated characters from JSON recipes with Blender and MPFB2, deterministically;
- a **look and review system** (look bible, character bibles, mood frames, a scoring rubric) that keeps every asset on style;
- a **test bed for the wider game factory**: whatever works here is meant to be fed back as reusable tooling (see [`GAME-FACTORY-UPSTREAM.md`](GAME-FACTORY-UPSTREAM.md)).

It is *not* a Meshy-generated asset dump, a historical documentary, or a clone of any TV show. Every character, name, plot and look is original; reviews check this.

## Principles

| Principle | In practice |
|---|---|
| **Think, then act** | Investigation and deduction drive progress; action tests a deduction. No game over: composure replaces it. |
| **London is a character** | Every scene sells place before plot: fog, lamps, wet setts. |
| **Data first** | Cases, dialogue, looks, characters and audio are validated JSON. Writers can change a case without touching code. |
| **Procedural first (the ladder)** | Code, then CC0 libraries, then LLM-authored recipes, then paid generators only where needed, each with a recorded reason. |
| **Existing art is the specification** | Mood frames, bibles and reviews define what recipes must reproduce, and are the reference for screenshot QA. |
| **Determinism** | Same recipe and seed, same bytes. Generated files are never hand-edited; fixes go into the recipe. |
| **Credits are money** | Every paid call needs approval; budgets per phase; reserve kept until release. |
| **Provenance** | Every imported or AI-generated asset records tool, model, prompt, date and licence. |
| **Originality and sensitivity** | No resemblance to existing shows. Real deaths are backdrop; real people are not villains. |

## Constraints and honest limits

- **Status:** early. One hero character is built; one case is written as data with one of four dialogues; props, districts and audio files are planned. See the table in [`CREATIVE-BRIEF.md`](CREATIVE-BRIEF.md#7-what-is-built-and-what-is-planned).
- **Scores are estimates.** Review scores are one model's visual judgment against the rubric. No automated luma or histogram check has been run yet; the Clara reel has not been scored.
- **Licences to confirm:** MPFB2 is GPLv3 as a tool (its exported assets are CC0, verified from its licence text, not by legal advice). Flow Music commercial terms are unconfirmed. AI output may not be copyrightable.
- **Provider risk:** image generation depends on external services whose models and quota change (the Gemini image wrapper had a 503 on its first call; retries worked).
- **No secrets in the repo:** the Meshy key lives outside it, permission rules gate every credit-spending call (`.claude/settings.json`).

## How we make things: the asset ladder

![The asset ladder](img/asset-ladder.png)

Budget snapshot from [`spec/16`](../spec/16-revised-plan-procedural-first.md): Meshy balance 894 credits (42 spent: 30 on round-1 mood frames and 12 on round-2 re-rolls), optional Meshy work capped at about 40 to 260 credits for the whole minimum viable game, Opus not used in the plan, hard rule to stop and ask if a phase exceeds its estimate by more than 30 percent.

## Who it is for

| You are | Start at |
|---|---|
| A story writer or creative partner | [`CREATIVE-BRIEF.md`](CREATIVE-BRIEF.md), then [`STORY.md`](STORY.md) |
| An engineer or technical artist | [`ARCHITECTURE.md`](ARCHITECTURE.md), then [`HOWTO.md`](HOWTO.md) |
| An art director or reviewer | [`art/bible/look-bible.md`](../art/bible/look-bible.md) and [`art/reviews/README.md`](../art/reviews/README.md) |
| Working on the game factory | [`GAME-FACTORY-UPSTREAM.md`](GAME-FACTORY-UPSTREAM.md) |

## Definition of done for the minimum viable game

One playable Case 1 slice on a foggy 1854 night: Clara rigged and animated, the cast and a crowd, Broad Street, one court, the pub and the print shop, about 15 key props, investigation, dialogue with evidence, deduction, one chase, one counter-fight, ambience, foley and a theme, 60 fps at 1440p. Stealth, the Thames wharf as a full district, a second case and voice acting are later. Phases P0 to P7 and their exit gates are in `spec/16`.
