# 13 — QA and verification gates

Gates are never weakened to get green. Fix the cause.

## Automated gates
| Gate | Command | Pass |
|---|---|---|
| Factory tests | `node --test test/` (factory) | green, including new capabilities on all four surfaces |
| Game unit/headless | `tools/run_tests.sh` | green |
| Case | `mystery.validate data/cases/*.json` + `mystery.simulate --seeds 1,2,3` | ok; no dead ends; two routes to every gating fact |
| Dialog | `dialog.validate data/dialog/*.json` + `dialog.simulate` | ok; every case clue revealable |
| Districts | `district.validate`, `buildings.validate` | ok |
| Props | `props.validate`, `meshy.verify` per GLB, `textures.audit` | ok; budgets met |
| Licences | `library.license-audit` | clean |
| Secrets | `meshy.mcp-doctor`; `gitleaks detect` (or `grep -r msy_`) | no key in repo, config or logs |
| Bot playthrough | headless Godot bot runs Case 1 on 3 seeds | completes in under 15 min sim-time |

## Look-dev screenshot QA
`look.shots --district soho|river --cams bookmarks.json` renders headless at 1920×1080 on the build host and writes a contact sheet. A reviewer (human, or a Fable 5.2 agent judging against the look bible and the checklist from `04`) marks each shot pass or fail. Automated sanity checks: no frame with > 5% pure black (luma < 0.01), no frame with > 2% clipped white, mean luma in the night band (0.08–0.22).

## Performance budgets
| Target | Resolution | FPS | Notes |
|---|---|---|---|
| Recommended (RTX 3060-class) | 1440p | 60 | volumetric fog full, SDFGI on, 12 shadowed lamps |
| Minimum (GTX 1660 / RX 580-class) | 1080p | 30 | fog half res, SDFGI off (baked probes), 4 shadowed lamps |
| Frame | — | — | ≤ 2,500 draw calls, ≤ 3 M tris visible, ≤ 4 GB VRAM |
Measure with `tools/bench.sh` along a fixed camera path per district.

## Manual playtest checklist (slice)
- [ ] Clara is readable and the controls feel responsive (no input lag above 100 ms).
- [ ] You can follow the investigation without a guide; hints are adequate.
- [ ] The counter window feels fair; enemy telegraphs are visible in fog.
- [ ] The chase can be lost and recovered; there is no soft-lock.
- [ ] Dialog camera never clips through walls or characters.
- [ ] Skirt and coat don't clip in sprint, dodge or climb.
