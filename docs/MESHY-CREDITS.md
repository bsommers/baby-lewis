# Meshy credit ledger

Add one row per Meshy call, including free and failed ones, and report the cost and running total at each call.
Balance is from `meshy_check_balance` (account-wide pool, shared with other projects). Monthly credits reset 2027-01-15 (last reset seen 2026-12-20).

| Date | Call | Task id | Cost | Project total | Balance after |
|---|---|---|---|---|---|
| 2026-12-06 | Clara concept sheet (image generation) | not recorded | 18 | 18 | not recorded |
| 2026-12-06 | image-to-3d, option 1 (t2.5 + n1) | `01a24cef-1084` | 15 | 33 | not recorded |
| 2026-12-06 | multi-image-to-3d, option 2 (7.1) | `01a24cef-221b` | 30 | 63 | not recorded |
| 2026-12-09 | check_balance | - | 0 | 63 | 805 |
| 2026-12-09 | retexture, local paths (rejected: needs URLs) | - | 0 | 63 | 805 |
| 2026-12-09 | retexture, input_task_id (404, task expired) | - | 0 | 63 | 805 |
| 2026-12-09 | list_tasks | - | 0 | 63 | 805 |
| 2026-12-09 | retexture option 1, meshy-7 4K PBR | `01a25cb4-1997` | 10 | 73 | 795 |
| 2026-12-09 | get_task_status, download_model | - | 0 | 73 | 795 |
| 2026-12-09 | rig (includes walk and run) | `01a25d2a-6119` | 5 | 78 | 790 |
| 2026-12-09 | get_task_status | - | 0 | 78 | 790 |
| 2026-12-09 | check_balance | - | 0 | 78 | 790 |
| 2026-12-20 | check_balance (monthly credits reset; 2325 monthly + 310 permanent) | - | 0 | 78 | 2635 |
| 2026-12-20 | hero prop preview, pump (text-to-3d, meshy-t2 smart topology) | `01a29386-339a` | 5 | 83 | 2630 |
| 2026-12-20 | hero prop preview, lamp head (text-to-3d, meshy-t2 smart topology) | `01a29386-88f9` | 5 | 88 | 2625 |
| 2026-12-20 | hero prop preview, boiler (text-to-3d, meshy-t2 smart topology) | `01a29386-9c8d` | 5 | 93 | 2620 |
| 2026-12-20 | hero prop preview, gauge + valve (text-to-3d, meshy-t2 smart topology) | `01a29386-f998` | 5 | 98 | 2615 |
| 2026-12-20 | hero prop preview, copper pan (text-to-3d, meshy-t2 smart topology) | `01a29387-0979` | 5 | 103 | 2610 |
| 2026-12-20 | hero prop preview, cart (text-to-3d, meshy-t2 smart topology) | `01a29387-5029` | 5 | 108 | 2605 |
| 2026-12-20 | hero prop texture, pump (refine, PBR, 2K) | `01a2938a-9ff1` | 10 | 118 | 2595 |
| 2026-12-20 | hero prop texture, lamp head (refine, PBR, 2K) | `01a2938c-1c16` | 10 | 128 | 2585 |
| 2026-12-20 | hero prop texture, boiler (refine, PBR, 2K) | `01a293d7-e406` | 10 | 138 | 2575 |
| 2026-12-20 | hero prop texture, gauge + valve (refine, PBR, 2K) | `01a293d9-cce1` | 10 | 148 | 2565 |
| 2026-12-20 | hero prop texture, copper pan (refine, PBR, 2K) | `01a293da-3eb7` | 10 | 158 | 2555 |
| 2026-12-20 | hero prop texture, cart (refine, PBR, 2K) | `01a293da-aaec` | 10 | 168 | 2545 |
| 2026-12-20 | get_task_status x6, download previews x6 | - | 0 | 108 | 2605 (before textures) |
| 2026-12-20 | get_task_status x6, download textured x6, check_balance | - | 0 | 168 | 2545 |

## Keeping assets

Download every output in the same session it is created. Task records and signed URLs expire after about 3 days: the 2026-12-06 tasks were already gone on 2026-12-09, so only the files downloaded that day survive.

## Free retries (checked 2026-12-10)

- https://www.meshy.ai/pricing lists "Free retries" per task: Free none, Pro 4, Premium 12, Studio 24, Ultra 40, Enterprise 100.
- Not documented there, in the API pricing page or the help-center pages checked: which task types qualify, any time window, whether the API can retry.
- The Meshy MCP tools have no retry call, and the MCP server says API-created tasks do not appear in the web app. So assume every call made from here is charged, including a re-run.
- To use free retries: create the generation in the web app, retry there, then download the result into `assets-src/`. Confirm the retry button and its terms on screen the first time.
