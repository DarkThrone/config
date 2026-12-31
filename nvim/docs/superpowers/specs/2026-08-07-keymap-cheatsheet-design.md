# Keymap cheatsheet generator

## Problem

There's no single place to see all of this config's keybindings at once.
Want a small tool that scans the config and generates a browsable HTML
cheatsheet of every keymap.

## Approach: static parse, not a live boot

A standalone module reads every `.lua` file under the config as plain text
and parses it with `vim.treesitter` (Neovim's bundled Lua parser) to find
keymap definitions directly in the source — no plugins loaded, no LSP
servers booted, no side effects. This was chosen over booting the real
config headlessly and reading back resolved keymaps via
`vim.api.nvim_get_keymap()`, which would be slower, have side effects
(plugin installs, LSP servers spinning up), and still wouldn't catch
buffer-local keymaps (like the LSP `on_attach` ones) without opening a
real file per filetype to trigger them.

Static parsing works because everything we need is already visible as
source text, including calls nested inside autocmd callbacks (like LSP's
`on_attach`) — treesitter walks the whole syntax tree regardless of
nesting.

## Module and entry points

`lua/keymap_doc.lua` — self-contained, uses only Neovim's built-in Lua
runtime (`vim.treesitter`, `vim.fs`, `io`). No dependency on this
project's plugins, so it works whether or not the full config has loaded.
Exposes `M.generate()`.

Two ways to invoke it, both calling the same module:

- `scripts/generate-keymaps.lua` — a thin standalone script run via
  `nvim -l scripts/generate-keymaps.lua` from the shell. `-l` mode
  deliberately does not source `init.lua` or boot lazy.nvim, keeping this
  fast and side-effect-free.
- `:GenerateKeymapDoc` — a user command registered in a new
  `lua/commands.lua` (required from `init.lua`), for regenerating from
  inside a running Neovim session.

Both paths end by opening the generated file via `vim.ui.open()`.

## Extraction

For every `.lua` file under `lua/` and `init.lua`, run treesitter queries
for two shapes:

1. `vim.keymap.set(mode, lhs, rhs, opts)` calls, anywhere in the file.
2. lazy.nvim plugin spec tables with a `keys = { ... }` field (used today
   by `snacks.lua`, `conform.lua`, `trouble.lua`) — each entry becomes its
   own record.

Per match, extract: mode(s) (default `"n"` if unspecified, matching
Neovim's own default), the lhs key string, `opts.desc` if present, and
the source file + line number.

**Description fallback** when there's no `desc` (true for roughly half
the config's keymaps, e.g. all the DAP ones): if the rhs is a plain
string (like `<CMD>w<CR>` or `"+y`), show it as-is. If the rhs is a
function, pull the callback's source text directly from the file between
its start/end lines (treesitter gives us those) and show a cleaned-up
one-liner — e.g. `<leader>Dc` → `require("dap").continue()`.

## Grouping

Keys matching `<leader>X...` group by the first character after
`<leader>` (e.g. `<leader>Dc`/`<leader>DB`/`<leader>Do` all group under
`D`). Each group gets a human label from a hardcoded lookup table kept as
a comment/config block at the **top of the script** (not buried in logic)
so it's easy to extend as new namespaces get added:

```
D -> "DAP"
B -> "Build"
w -> "Windows"
f -> "File"
g -> "LSP: goto/hover"
c -> "Code actions"
s -> "Search/replace"
b -> "Buffer"
a -> "Harpoon"
y/Y -> "Yank"
```

Anything that isn't a `<leader>...` key (`<C-h>`, plain `n`/`N`, `x`,
visual-mode `>`/`<`, etc.) or is a one-off `<leader>` key with no siblings
sharing its first letter (like `<leader>-` for oil) falls into a
catch-all **"Other"** group at the end.

Data model per row: `{ mode, lhs, description, file, line, group }`.
Groups sort by member count (largest first), "Other" always last; rows
within a group sort by lhs.

## Output: cheatsheet, not a spreadsheet

Dense but scannable, poster-style — not one long scrolled table:

- **Search box** pinned at the top: plain text input, live-filters cards
  by key/description/mode/group name (vanilla JS, no framework), and
  collapses any card to nothing when zero rows match.
- **Responsive multi-column grid** of compact group cards, wrapping to
  however many columns fit the window width.
- Each card: group header (e.g. "DAP — `<leader>D`"), then a tight list
  of `key badge → description` rows. Mode only shows as a small marker
  when it's *not* the default Normal mode (so Visual-mode-only keys like
  `J`/`K` for moving a selection are flagged, but the common case stays
  uncluttered). Source file/line is available as a hover tooltip on each
  row, not a permanent column.
- Footer noting generation time and total keymap/file counts, so
  staleness is obvious at a glance.
- Self-contained single HTML file — inline CSS/JS, no CDN, no build
  step, works fine as a bare `file://` page. Respects OS light/dark
  preference (`prefers-color-scheme`).

## File layout

- `lua/keymap_doc.lua` — extraction + HTML generation logic.
- `lua/commands.lua` — registers `:GenerateKeymapDoc`; required from
  `init.lua`.
- `scripts/generate-keymaps.lua` — thin standalone entry point for shell
  use.
- Output: `docs/keymaps.html`, gitignored (regenerated artifact, not
  tracked).

## Out of scope

- Live/dynamic keymap introspection (booting the real config headlessly)
  — explicitly rejected above in favor of static parsing.
- Auto-inferring group labels — the lookup table is maintained by hand.
- Printable/PDF export.
- Detecting keymap conflicts/overrides (e.g. two plugins mapping the same
  key) — this tool documents what's declared in source, not what wins at
  runtime.
