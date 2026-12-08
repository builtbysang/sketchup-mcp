Installed for SketchUp 2024 on macOS and Codex.

Origin is the personal fork `builtbysang/sketchup-mcp`; upstream `mhyrr/sketchup-mcp`
stays on the `upstream` remote. The earlier local patches (pin MCP SDK below 2,
per-request connection) are now in the fork itself and were dropped from the
working tree on 2026-09-08.

Extension files live in
`~/Library/Application Support/SketchUp 2024/SketchUp/Plugins/` as `su_mcp.rb`
plus the whole `su_mcp/` folder (`main.rb`, `panel.html`, `icons/`,
`extension.json`), copied straight from `su_mcp/` in this repo — no .rbz round
trip. After a pull: `rm -rf` the installed `su_mcp/` folder, `cp -R` the repo's
`su_mcp/su_mcp` in its place, re-copy `su_mcp.rb` and `extension.json`, then
restart SketchUp. Copying only `main.rb` now leaves the toolbar icons behind.

Start inside SketchUp: Extensions > MCP Server > Start Server, or tick
Start on Launch once.
Python environment: .venv (Python 3.11), mcp 1.29.1.
Codex reads it as `[mcp_servers.sketchup]` -> `.venv/bin/python -m sketchup_mcp`.
Tests: `ruby tests/test_extension.rb`, `.venv/bin/python tests/test_transport.py`,
`.venv/bin/python tests/test_end_to_end.py` — none need SketchUp.
