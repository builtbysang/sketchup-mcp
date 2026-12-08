# Design manifest — sketchup-mcp

Scanned 2026-09-14. The panel UI is a small shared CSS system rather than a
component framework: five SketchUp HtmlDialogs use the tokens and primitives
in `su_mcp/su_mcp/panels/panel.css`.

## What exists

| Layer | Where | Notes |
|---|---|---|
| Menu | `su_mcp/su_mcp/main.rb` (bottom) | `UI.menu("Plugins")` submenu "Phanton Sketchup MCP". One `UI::Command` per window, built by walking `DIALOGS`: Máy chủ MCP, Tầng nhà, Tuyến ống, Thống kê ống, Cài đặt. |
| Toolbar | same file | Reuses the **same `UI::Command` objects** as the menu, so state and labels can never diverge. `toolbar.restore` remembers whether it was showing. Icons: `su_mcp/su_mcp/icons/dialog-*-32.png` and `-48.png`. |
| Panels | `su_mcp/su_mcp/panels/*.html` | One `UI::HtmlDialog` per window, all sharing `panels/panel.css`. A page owns no truth: it calls `ready()` on load and Ruby answers by calling `render(state)` into it. |

## Inventory

| Component | Source | Reused by |
|---|---|---|
| `UI::Command` × 5 | main.rb | menu + toolbar (one object each, two surfaces) |
| Panel status block | panels/server.html, panels/settings.html | server and settings state readouts |
| Panel button styles | panels/panel.css | shared solid, ghost, danger, and small actions |
| Panel form fields and toggle | panels/routes.html, panels/settings.html, panels/storeys.html | shared `.field`, `.form`, `.toggle`, and input styles |
| Panel schedule table | panels/schedule.html | grouped labelled routes and total |
| Panel warning line | panels/routes.html, panels/schedule.html | unlabelled-metres notice; `--warn`, never `--bad` |

## Tokens

Declared as CSS custom properties at the top of `panels/panel.css`. The panels
use a light surface with shared typography, spacing, radius, and status tokens:

| Token | Value | Used for |
|---|---|---|
| `--ok` / `--ok-surface` | green | running and connected states |
| `--bad` / `--bad-surface` | red | error text and error surfaces |
| `--warn` / `--warn-surface` | amber | unlabelled metres — warning, not an error |
| `--page` / `--card` / `--sunken` | light surfaces | page, cards, and field backgrounds |
| `--k-*` | black opacity scale | text, dividers, borders, and shadows |
| `--r-*`, `--shadow-*`, `--font`, `--num`, `--ease` | shared geometry and type | controls, numbers, motion |

## Icons

Iconoir 7.12.1 (MIT), `solid` set, rasterized to PNG at 48px (large) and 32px
(small) — 2× the documented 24/16 so they stay crisp on retina, which SketchUp
scales down. Source SVGs are colorized before rasterizing; `currentColor` does
not survive a PNG.

| Dialog / command | Iconoir name | Color |
|---|---|---|
| Máy chủ MCP bật | `solid/play` | `--ok` |
| Máy chủ MCP tắt | `solid/pause` | `--bad` |
| Five dialog commands | `dialog-server`, `dialog-storeys`, `dialog-routes`, `dialog-schedule`, `dialog-settings` | shared dialog icon assets |

## Rules for future UI work here

- A new command belongs to **one** `UI::Command` object shared by menu and
  toolbar. Never build a second command with the same label.
- Panel colors come from the token block, not literals.
- Panel strings stay Vietnamese, matching the current product UI and dialog titles.
- No blocking `UI.messagebox` for status. That was removed on purpose in
  1c6917f; the menu, toolbar and panel are the status readout.
