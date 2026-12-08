# Audit implementation — 2026-09-14

Implemented with one GPT-5.6 Sol agent (BIM), two GPT-5.6 Luna agents (MCP and panels), and parent integration/review. Changes are local; this is not a packaged or installed SketchUp release.

## Implemented

- Schedule groups by system, diameter, storey **and material**. Lengths remain precise until final row/total formatting; total includes unlabelled lengths and both panels explain that policy.
- New routes use metadata for recognition; legacy `MEP Route` names remain readable without mutating the model during discovery. Runtime source identity derives from SketchUp persistent IDs, so copied route attributes do not collide.
- Nested **groups** are traversed with composed transforms in one pass. Schedule, route panel and unlabelled MCP results share those transforms. Storeys are loaded once per pass.
- Solids record their source route and geometry fingerprint. Unchanged solids retain their identity; changed routes and moved solids rebuild. Root orphan solids are removed. Name-only legacy `MEP Pipe` solids remain eligible for replacement.
- Positive finite fractional diameters are preserved. Invalid diameter values are rejected before label attributes change.
- Transport uses nonblocking queued writes, partial-write handling and backpressure. Each timer tick accepts at most 4 clients, processes at most 8 request lines, and moves at most 256 KiB total I/O. Limits: 16 clients, 8 MiB/request line, 16 MiB/pending response. Complete oversized lines are rejected before parsing. Client priority rotates each tick.
- `create_components` is capped at `SKETCHUP_MCP_MAX_ITEMS` (default 100). A tool that reports failure now aborts its operation before returning an error.
- Python preserves structured results instead of replacing them with a text preview. Raw `eval_ruby` remains clamped by the Ruby extension.
- `get_scene_info` accepts `offset` and returns `offset`, `limit`, `next_offset`, `total_entities`, `scope: top_level`, and `geometry_units: inches`. `units` still reports model display units. Clients should page a stable model to avoid index shifts.
- Panel snapshots are invalidated after commit, abort, undo, redo and model activation. Notifications coalesce into a deferred refresh. Selection no longer recomputes route state, and unchanged route data does not rebuild table rows.
- Server panel distinguishes waiting for a connection from connected. A persistent idle socket no longer claims active transmission.

Observer integration follows the documented [ModelObserver lifecycle](https://ruby.sketchup.com/Sketchup/ModelObserver.html) and [AppObserver lifecycle](https://ruby.sketchup.com/Sketchup/AppObserver.html). Callbacks invalidate UI state only; they do not edit geometry or attributes.

## Verification

Passed against the fake SketchUp API:

```sh
ruby tests/test_bim.rb
ruby tests/test_extension.rb
ruby tests/test_server_budget.rb
ruby tests/test_panel_state.rb
.venv/bin/python -B tests/test_transport.py
.venv/bin/python -B tests/test_end_to_end.py
```

Panel inline scripts passed JavaScript syntax checks. Focused VM checks verified same-route selection preserves unsaved input and identical route data does not rebuild the table.

## Remaining work and release checks

1. Run in real SketchUp before packaging. Test moved/scaled/rotated routes, nested groups, undo/redo, model switching, and closing a model with panels open. Active group/component edit contexts have special coordinate semantics and remain unverified.
2. Routes inside component instances are not traversed. Legacy name-only routes renamed before receiving metadata remain undiscoverable. Solids moved inside another group are outside the root-solid reconciliation scope. Direct user edits to a solid's internal geometry are not detected by its source/transform fingerprint.
3. Socket budgets cannot interrupt a single expensive geometry command or `eval_ruby`. For long operations, a future job/progress/cancellation design needs a deliberate undo contract.
4. Benchmark actual SketchUp with 100, 1,000 and 10,000 routes: panel open/selection latency, schedule generation, first solid build, unchanged rebuild and one-route rebuild. Record elapsed time, p50/p95 over repeated runs, longest UI pause and memory. No real-SketchUp speedup percentage is claimed by this change.
5. Further usability work: bulk labelling/presets, model-to-panel selection sync, route search/virtualization, export destination picker/reveal action, and command duration/progress. These are still roadmap items.
