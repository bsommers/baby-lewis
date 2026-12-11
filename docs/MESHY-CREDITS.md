# Meshy credit ledger

Add one row per Meshy call, including free and failed ones, and report the cost and running total at each call.
Balance is from `meshy_check_balance` (account-wide pool, shared with other projects). Monthly credits reset 2026-12-21.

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

## Keeping assets

Download every output in the same session it is created. Task records and signed URLs expire after about 3 days: the 2026-12-06 tasks were already gone on 2026-12-09, so only the files downloaded that day survive.

## Free retries (checked 2026-12-10)

- https://www.meshy.ai/pricing lists "Free retries" per task: Free none, Pro 4, Premium 12, Studio 24, Ultra 40, Enterprise 100.
- Not documented there, in the API pricing page or the help-center pages checked: which task types qualify, any time window, whether the API can retry.
- The Meshy MCP tools have no retry call, and the MCP server says API-created tasks do not appear in the web app. So assume every call made from here is charged, including a re-run.
- To use free retries: create the generation in the web app, retry there, then download the result into `assets-src/`. Confirm the retry button and its terms on screen the first time.
