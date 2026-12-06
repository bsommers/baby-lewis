# 14 — Risks and open questions

## Risks
| Risk | Impact | Mitigation |
|---|---|---|
| Meshy style drift across assets (some too clean, some too "game-y") | inconsistent look | Always generate from our concept images; shared look suffix; one retexture pass per batch; contact-sheet review |
| Meshy rigs and cloth (skirts and long coats) | clipping, stiff motion | Split cloth meshes, spring-bone chains, test poses early (W2-A first) |
| Volumetric fog cost at 1440p | FPS below target | Fog volumes over global density, half-res fog option, lamp shadow budget |
| Credit overrun | money | `ask` permissions, `props.plan` estimates, wave budgets, low account top-up |
| Meshy output retention (3 days) | lost paid assets | Download the same day; `meshy.mcp-intake` the same session |
| Key leakage | account abuse | Wrapper + key file 600 + no `--env` in config + deny rules + doctor + gitleaks (`09`) |
| Supply chain (`npx -y` unpinned) | arbitrary code with key | Pin the version; optional local install with integrity check |
| Similarity to an existing show | IP and legal | Original characters, names, plots and costumes; reference only public-domain art and period photos; check during review |
| Historical sensitivity (real epidemic, real victims) | tone | Keep real deaths as backdrop; fictional crimes; no real people as villains |
| Facial animation from Meshy | flat dialog scenes | Blendshape pass in Blender early; budget time |

## Open questions for the owner
1. **Camera:** confirm "second person" means a third-person full-body camera (as specced). Or do you want true second-person moments, seeing Clara through another character's eyes?
2. **Title and names:** working title *Fog & Gaslight* and heroine *Clara Vane*. Keep, or replace?
3. **Meshy plan:** which tier (Pro / Studio)? It decides the asset licence, the API access and the credit budget (≈3,400 for the slice; see `01`).
4. **Engine:** Godot 4.7 as specced, or should the slice also run in the browser (three.js path)?
5. **Rating and violence level:** fisticuffs only, or blood and weapons?
6. **Voice acting** for the slice: placeholder TTS, or none?
7. **Asset library:** public CC0 for our procedural kit and textures (fine), private for Meshy-derived assets? Confirm.
8. **Key storage:** plain `~/.meshy-api-key.env` (600) is the default. Do you want the keyring option on by default?
