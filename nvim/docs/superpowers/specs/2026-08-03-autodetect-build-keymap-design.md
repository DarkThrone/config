# Autodetected build keymap

## Problem

Building a project currently means manually typing the right command in a
terminal (`make`, `cargo build`, `npm run build`, ...). Want a keymap that
detects which build system the current project uses and runs it, with
output shown live and errors landing in the quickfix list.

## Scope

Covers: Makefile, Cargo, Go modules, and npm/yarn/pnpm projects. Odin is
explicitly out of scope for now — it has no manifest-file convention in
this config yet, so there's no reliable marker to detect it by. Add it
later if/when a marker convention exists (e.g. an `ols.json` file).

## Plugin

Add `stevearc/overseer.nvim` as a new lazy.nvim spec at
`lua/plugins/overseer.lua`, following the same file-per-plugin pattern as
the rest of this config (see `lua/plugins/dap.lua`, `lua/plugins/toggleterm.lua`).

Overseer is a task runner: it runs shell commands as async jobs, can
display their output in a terminal-like buffer, and has a component
(`on_output_quickfix` or equivalent — confirm exact name against the
installed version's source) that parses task output into the quickfix
list using the buffer's `errorformat`.

## Detection

An ordered table of `{marker, cmd}` pairs, first match wins:

| Marker | Command |
|---|---|
| `Makefile` | `make` |
| `Cargo.toml` | `cargo build` |
| `go.mod` | `go build ./...` |
| `package-lock.json` | `npm run build` |
| `yarn.lock` | `yarn build` |
| `pnpm-lock.yaml` | `pnpm build` |
| `package.json` (fallback, no lockfile matched) | `npm run build` |

Detection searches upward from the current buffer's directory (via
`vim.fs.find` with `upward = true`, in table order, stopping at the
first marker found across the whole table — not per-detector root-finding
per LSP's `root_pattern`, since we want strict priority order, not
"whichever root is closest"). The directory containing the matched
marker becomes the task's `cwd`, so this works correctly for files nested
in a subdirectory of the project.

If no marker is found anywhere up the directory tree, show
`vim.notify("No build system detected", vim.log.levels.WARN)` and do
nothing — no prompt, no fallback shell.

## Execution and concurrent builds

One in-flight task is tracked per detected project root (a Lua table
keyed by `cwd`), not a single global "last task" — so builds in different
projects don't interfere with each other.

When `<leader>Bb` runs:
1. Detect the marker/command/root as above.
2. If a task is already tracked for this root and still running, stop/cancel
   it first (via whatever the installed overseer version's task lifecycle
   API provides for this — `task:restart()` if it does what's needed, or
   manual stop + `new_task` otherwise).
3. Start a fresh `overseer.new_task({ cmd, cwd, components })` and track it
   under this root.

If a tracked task for some *other* root is still running, it's left alone.

On the task's exit:
- Non-zero exit: parse output into the quickfix list and open it
  automatically, so failures immediately give a jumpable error list.
- Zero exit: leave the quickfix list untouched and closed.

Per-tool `errorformat` correctness (make/gcc-style vs. cargo vs. tsc vs.
go) is expected to need small adjustments once real output from each tool
is seen — treat as an implementation detail to refine per tool, not
something to fully nail down upfront.

## Keymaps

New `<leader>B` namespace, mirroring the existing `<leader>D` (DAP)
convention in `lua/plugins/dap.lua` — capital-letter prefix, lowercase
action letters:

| Keymap | Action |
|---|---|
| `<leader>Bb` | Detect and run the build for the current project |
| `<leader>Bo` | Open/view the output of the most recently run task for the current project root (a normal split; closing it is just `:q`/`<C-w>q`, not a true open/close toggle) |
| `<leader>Bl` | Toggle overseer's task list sidebar (view/re-run/cancel past tasks) |

## Out of scope

- Odin build detection (no manifest convention yet).
- Handling more than one build system matching in the same directory
  (first table match wins, no prompting to choose).
- Customizing per-project build commands (e.g. a `.nvim-build` override
  file) — always runs the table's default command for the detected marker.
