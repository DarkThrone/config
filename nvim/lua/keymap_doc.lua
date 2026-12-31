local M = {}

-- Namespace label lookup table. Keyed by the character right after
-- "<leader>". Extend this as new namespaces get added; anything not
-- listed here (or not a <leader> key at all) lands in "Other".
local GROUP_LABELS = {
  D = "DAP",
  B = "Build",
  w = "Windows",
  f = "File",
  g = "LSP: goto/hover",
  c = "Code actions",
  s = "Search/replace",
  b = "Buffer",
  a = "Harpoon",
  y = "Yank",
  Y = "Yank",
  j = "Java",
  x = "Trouble",
  u = "UI",
}

-- Bare (non-<leader>) normal-mode keys that are movement/jump commands
-- rather than edits or one-off utilities. Exact lhs match, checked only
-- when the key's ONLY mode is "n" (so a terminal-mode copy of a key isn't
-- mistakenly swept in here).
local NAVIGATION_KEYS = {
  ["<C-d>"] = true,
  ["<C-u>"] = true,
  ["n"] = true,
  ["N"] = true,
  ["<C-S-h>"] = true,
  ["<C-S-j>"] = true,
  ["<C-S-k>"] = true,
  ["<C-S-l>"] = true,
  ["gd"] = true,
  ["gD"] = true,
  ["grr"] = true,
  ["gI"] = true,
  ["gy"] = true,
}

local KEYMAP_SET_QUERY = vim.treesitter.query.parse(
  "lua",
  [[
(function_call
  name: (dot_index_expression
    table: (dot_index_expression
      table: (identifier) @_vim
      field: (identifier) @_keymap)
    field: (identifier) @_set
    (#eq? @_vim "vim")
    (#eq? @_keymap "keymap")
    (#eq? @_set "set"))
  arguments: (arguments) @args) @call
]]
)

local KEYS_FIELD_QUERY = vim.treesitter.query.parse(
  "lua",
  [[
(field
  name: (identifier) @_name
  value: (table_constructor) @keys_table
  (#eq? @_name "keys"))
]]
)

local LOCAL_FN_QUERY = vim.treesitter.query.parse(
  "lua",
  [[
(function_declaration
  name: (identifier) @fn_name
  parameters: (parameters) @params
  body: (block) @body)
]]
)

local SIMPLE_CALL_QUERY = vim.treesitter.query.parse(
  "lua",
  [[
(function_call
  name: (identifier) @fn_name
  arguments: (arguments) @args) @call
]]
)

local function eval_lua_expr(text)
  local chunk = load("return " .. text)
  if not chunk then
    return nil
  end
  local ok, value = pcall(chunk)
  if ok then
    return value
  end
  return nil
end

local function named_children(node)
  local children = {}
  for child in node:iter_children() do
    if child:named() then
      table.insert(children, child)
    end
  end
  return children
end

-- Direct positional children of an (arguments ...) node.
local function call_args(args_node)
  return named_children(args_node)
end

local function field_name_text(field, src)
  local name_node = field:field("name")[1]
  if name_node then
    return vim.treesitter.get_node_text(name_node, src)
  end
  return nil
end

local function get_named_field_by_text(table_node, field_name, src)
  for _, field in ipairs(named_children(table_node)) do
    if field:type() == "field" and field_name_text(field, src) == field_name then
      return field:field("value")[1]
    end
  end
  return nil
end

local function get_positional_fields(table_node)
  local positional = {}
  for _, field in ipairs(named_children(table_node)) do
    if field:type() == "field" and not field:field("name")[1] then
      table.insert(positional, field:field("value")[1])
    end
  end
  return positional
end

-- Resolve `opts.desc = "..."` assignments preceding `vim.keymap.set(..., opts)`
-- in the same or enclosing blocks (used in lsp.lua's LspAttach callback).
local function resolve_opts_desc(call_node, opts_node, src)
  if not opts_node then
    return nil
  end
  if opts_node:type() == "table_constructor" then
    return get_named_field_by_text(opts_node, "desc", src)
  end
  if opts_node:type() ~= "identifier" then
    return nil
  end
  local var_name = vim.treesitter.get_node_text(opts_node, src)
  local call_start = select(1, call_node:range())
  local target_lhs = var_name .. ".desc"

  local block = call_node:parent()
  while block do
    if block:type() == "block" or block:type() == "chunk" then
      local best_val = nil
      for _, stmt in ipairs(named_children(block)) do
        local stmt_row = select(1, stmt:range())
        if stmt_row >= call_start then
          break
        end
        if stmt:type() == "assignment_statement" then
          local children = named_children(stmt)
          local var_list, expr_list = children[1], children[2]
          if var_list and expr_list then
            local vars = named_children(var_list)
            local exprs = named_children(expr_list)
            for idx, v in ipairs(vars) do
              if vim.treesitter.get_node_text(v, src) == target_lhs and exprs[idx] then
                best_val = exprs[idx]
              end
            end
          end
        end
      end
      if best_val then
        return best_val
      end
    end
    block = block:parent()
  end
  return nil
end

-- Returns a list of mode strings from a mode expression node (a string
-- literal or a table of them). Defaults to normal mode.
local function extract_modes(node, src)
  if not node then
    return { "n" }
  end
  if node:type() == "string" then
    local mode = eval_lua_expr(vim.treesitter.get_node_text(node, src))
    if mode == nil or mode == "" then
      return { "n" }
    end
    return { mode }
  elseif node:type() == "table_constructor" then
    local modes = {}
    for _, value_node in ipairs(get_positional_fields(node)) do
      local mode = eval_lua_expr(vim.treesitter.get_node_text(value_node, src))
      if mode and mode ~= "" then
        table.insert(modes, mode)
      end
    end
    if #modes == 0 then
      return { "n" }
    end
    return modes
  end
  return { "n" }
end

-- Best-effort human description for a keymap's rhs when there's no
-- explicit `desc`.
local function describe_rhs(node, src)
  if not node then
    return "(default action)"
  end
  local node_type = node:type()
  local text = vim.treesitter.get_node_text(node, src)
  if node_type == "string" then
    local value = eval_lua_expr(text)
    return value or text
  elseif node_type == "function_definition" then
    local body = text:gsub("^function%b()", ""):gsub("end%s*$", "")
    body = vim.trim(body)
    if body == "" then
      return "(anonymous function)"
    end
    local first_stmt = vim.trim(body:match("^[^\n]+") or body)
    if #first_stmt > 70 then
      first_stmt = first_stmt:sub(1, 67) .. "..."
    end
    return first_stmt
  else
    return text
  end
end

local function group_for(lhs)
  local prefix_char = lhs:match("^<leader>(.)")
  if prefix_char and GROUP_LABELS[prefix_char] then
    return prefix_char, GROUP_LABELS[prefix_char]
  end
  return "other", "Other"
end

local function add_record(records, lhs_node, rhs_node, mode_node, desc_node, src, file, lnum)
  if not lhs_node then
    return
  end
  local lhs = eval_lua_expr(vim.treesitter.get_node_text(lhs_node, src))
  if not lhs then
    return
  end
  local modes = extract_modes(mode_node, src)
  local description
  if desc_node then
    description = eval_lua_expr(vim.treesitter.get_node_text(desc_node, src)) or describe_rhs(rhs_node, src)
  else
    description = describe_rhs(rhs_node, src)
  end
  -- Skip internal terminal alias markers (e.g. <c-_> for <c-/>).
  if description == "which_key_ignore" then
    return
  end
  local group_id, group_label = group_for(lhs)
  table.insert(records, {
    lhs = lhs,
    modes = modes,
    description = description,
    file = file,
    line = lnum,
    group_id = group_id,
    group_label = group_label,
  })
end

-- Detect local wrapper helpers like `local function map(lhs, rhs, desc)` in
-- java.lua that forward parameters directly to `vim.keymap.set(...)`.
local function find_keymap_wrappers(root, content)
  local wrappers = {}
  for _, match in LOCAL_FN_QUERY:iter_matches(root, content, 0, -1) do
    local fn_node, params_node, body_node
    for id, nodes in pairs(match) do
      local node = type(nodes) == "table" and nodes[#nodes] or nodes
      local cap = LOCAL_FN_QUERY.captures[id]
      if cap == "fn_name" then
        fn_node = node
      elseif cap == "params" then
        params_node = node
      elseif cap == "body" then
        body_node = node
      end
    end
    if fn_node and params_node and body_node then
      local param_index = {}
      for idx, p in ipairs(named_children(params_node)) do
        if p:type() == "identifier" then
          param_index[vim.treesitter.get_node_text(p, content)] = idx
        end
      end
      for _, km_match in KEYMAP_SET_QUERY:iter_matches(body_node, content, 0, -1) do
        local args_node
        for id, nodes in pairs(km_match) do
          local node = type(nodes) == "table" and nodes[#nodes] or nodes
          if KEYMAP_SET_QUERY.captures[id] == "args" then
            args_node = node
          end
        end
        if args_node then
          local args = call_args(args_node)
          local mode_node, lhs_node, rhs_node, opts_node = args[1], args[2], args[3], args[4]
          local lhs_idx = lhs_node and param_index[vim.treesitter.get_node_text(lhs_node, content)]
          if lhs_idx then
            local rhs_idx = rhs_node and param_index[vim.treesitter.get_node_text(rhs_node, content)]
            local mode_idx = mode_node and param_index[vim.treesitter.get_node_text(mode_node, content)]
            local desc_idx = nil
            if opts_node and opts_node:type() == "table_constructor" then
              local desc_field = get_named_field_by_text(opts_node, "desc", content)
              if desc_field then
                desc_idx = param_index[vim.treesitter.get_node_text(desc_field, content)]
              end
            end
            wrappers[vim.treesitter.get_node_text(fn_node, content)] = {
              lhs_idx = lhs_idx,
              rhs_idx = rhs_idx,
              mode_idx = mode_idx,
              fixed_mode = not mode_idx and mode_node or nil,
              desc_idx = desc_idx,
              decl_row = select(1, fn_node:range()),
            }
          end
        end
      end
    end
  end
  return wrappers
end

local function scan_file(filepath, rel_path, records)
  local f = io.open(filepath, "r")
  if not f then
    return
  end
  local content = f:read("*a")
  f:close()
  if not content or content == "" then
    return
  end

  local ok, parser = pcall(vim.treesitter.get_string_parser, content, "lua")
  if not ok then
    return
  end
  local root = parser:parse()[1]:root()

  for _, match in KEYMAP_SET_QUERY:iter_matches(root, content, 0, -1) do
    local call_node, args_node
    for id, nodes in pairs(match) do
      -- Neovim 0.12 gives a list of nodes per capture; 0.11 gave a single node.
      local node = type(nodes) == "table" and nodes[#nodes] or nodes
      local name = KEYMAP_SET_QUERY.captures[id]
      if name == "call" then
        call_node = node
      elseif name == "args" then
        args_node = node
      end
    end
    if args_node then
      local args = call_args(args_node)
      local mode_node, lhs_node, rhs_node, opts_node = args[1], args[2], args[3], args[4]
      local desc_node = resolve_opts_desc(call_node, opts_node, content)
      local row = select(1, call_node:range())
      add_record(records, lhs_node, rhs_node, mode_node, desc_node, content, rel_path, row + 1)
    end
  end

  local wrappers = find_keymap_wrappers(root, content)
  if next(wrappers) ~= nil then
    for _, match in SIMPLE_CALL_QUERY:iter_matches(root, content, 0, -1) do
      local call_node, fn_node, args_node
      for id, nodes in pairs(match) do
        local node = type(nodes) == "table" and nodes[#nodes] or nodes
        local cap = SIMPLE_CALL_QUERY.captures[id]
        if cap == "call" then
          call_node = node
        elseif cap == "fn_name" then
          fn_node = node
        elseif cap == "args" then
          args_node = node
        end
      end
      if call_node and fn_node and args_node then
        local spec = wrappers[vim.treesitter.get_node_text(fn_node, content)]
        local row = select(1, call_node:range())
        if spec and row > spec.decl_row then
          local args = call_args(args_node)
          local lhs_node = args[spec.lhs_idx]
          local rhs_node = spec.rhs_idx and args[spec.rhs_idx] or nil
          local mode_node = spec.mode_idx and args[spec.mode_idx] or spec.fixed_mode
          local desc_node = spec.desc_idx and args[spec.desc_idx] or nil
          add_record(records, lhs_node, rhs_node, mode_node, desc_node, content, rel_path, row + 1)
        end
      end
    end
  end

  for _, match in KEYS_FIELD_QUERY:iter_matches(root, content, 0, -1) do
    local keys_table
    for id, nodes in pairs(match) do
      local node = type(nodes) == "table" and nodes[#nodes] or nodes
      if KEYS_FIELD_QUERY.captures[id] == "keys_table" then
        keys_table = node
      end
    end
    if keys_table then
      for _, entry in ipairs(get_positional_fields(keys_table)) do
        if entry:type() == "table_constructor" then
          local positional = get_positional_fields(entry)
          local lhs_node, rhs_node = positional[1], positional[2]
          local desc_node = get_named_field_by_text(entry, "desc", content)
          local mode_node = get_named_field_by_text(entry, "mode", content)
          local row = select(1, entry:range())
          add_record(records, lhs_node, rhs_node, mode_node, desc_node, content, rel_path, row + 1)
        end
      end
    end
  end
end

local function html_escape(s)
  s = tostring(s)
  s = s:gsub("&", "&amp;")
  s = s:gsub("<", "&lt;")
  s = s:gsub(">", "&gt;")
  s = s:gsub('"', "&quot;")
  return s
end

local MODE_LABELS = { n = "N", v = "V", x = "X", i = "I", t = "T", o = "O", c = "C" }

local function mode_badge(modes)
  if #modes == 1 and modes[1] == "n" then
    return ""
  end
  local labels = {}
  for _, m in ipairs(modes) do
    table.insert(labels, MODE_LABELS[m] or m:upper())
  end
  return string.format('<span class="mode">%s</span>', table.concat(labels, "/"))
end

local function modes_csv(modes)
  local norm = {}
  for _, m in ipairs(modes) do
    if m == "x" then
      norm["v"] = true
    end
    norm[m] = true
  end
  local out = {}
  for k, _ in pairs(norm) do
    table.insert(out, k)
  end
  table.sort(out)
  return table.concat(out, ",")
end

-- One accent per card, cycled in display order. Bound inline as custom
-- properties so both themes can redefine the colors.
local ACCENTS = { "purple", "teal", "gold", "pink" }

local function render_card(group, index)
  local rows = {}
  local accent = ACCENTS[(index - 1) % #ACCENTS + 1]
  local slug = group.label:lower():gsub("[^a-z0-9]+", "-")
  for _, rec in ipairs(group.records) do
    local search = string.format(
      "%s %s %s %s",
      rec.lhs:lower(),
      rec.description:lower(),
      group.label:lower(),
      rec.file:lower()
    )
    local short_file = rec.file:gsub("^lua/plugins/", ""):gsub("^lua/", "")
    table.insert(
      rows,
      string.format(
        [[<li data-search="%s" data-modes="%s" data-lhs="%s" title="Click to copy · %s:%d">%s<kbd>%s</kbd><span class="desc">%s</span><span class="src">%s:%d</span></li>]],
        html_escape(search),
        html_escape(modes_csv(rec.modes)),
        html_escape(rec.lhs),
        html_escape(rec.file),
        rec.line,
        mode_badge(rec.modes),
        html_escape(rec.lhs),
        html_escape(rec.description),
        html_escape(short_file),
        rec.line
      )
    )
  end
  local heading
  local badge_code = ""
  if group.id == "other" then
    heading = "Other"
  elseif group.no_badge then
    heading = html_escape(group.label)
  else
    local ids = vim.deepcopy(group.ids)
    table.sort(ids)
    badge_code = string.format(" <code>&lt;leader&gt;%s</code>", html_escape(table.concat(ids, "/")))
    heading = html_escape(group.label) .. badge_code
  end
  return string.format(
    [[<section class="card" data-group="%s" style="--accent: var(--%s); --accent-light: var(--%s-light)"><h2><span>%s</span><span class="cnt">%d</span></h2><ul>%s</ul></section>]],
    html_escape(slug),
    accent,
    accent,
    heading,
    #group.records,
    table.concat(rows, "")
  )
end

-- Split around the cards/footer insertion points so string.format never
-- has to scan the CSS/JS blocks, which contain literal "%" (e.g. "100%").
local PAGE_HEAD = [[<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Neovim 0.12+ Architecture &amp; Keymap Cheatsheet</title>
<link href="https://fonts.googleapis.com/css2?family=Bebas+Neue&family=Hanken+Grotesk:wght@400;600;700&family=IBM+Plex+Mono:wght@400;500&display=swap" rel="stylesheet">
<style>
/* Design tokens follow the 0xE8 website (templates/base.html). */
:root {
  --font-display: 'Bebas Neue', 'Arial Narrow', Impact, sans-serif;
  --font-body: 'Canva Sans', 'Hanken Grotesk', -apple-system, BlinkMacSystemFont, sans-serif;
  --font-mono: 'IBM Plex Mono', ui-monospace, Menlo, Consolas, monospace;

  --bg: #0A0A0A;
  --bg-alt: #161318;
  --hero-grad: radial-gradient(120% 120% at 12% 8%, #2A1656 0%, #160B30 38%, #0A0A0A 78%);
  --ink: #FFFFFF;
  --ink-soft: rgba(255,255,255,0.66);
  --ink-softer: rgba(255,255,255,0.55);
  --border: rgba(255,255,255,0.12);
  --surface: rgba(255,255,255,0.03);
  --surface-border: rgba(255,255,255,0.14);
  --surface-border-hover: rgba(255,255,255,0.26);

  --purple: #A24BF5;
  --purple-light: #C49BFF;
  --teal: #00C9A7;
  --teal-light: #2BE8C4;
  --gold: #F5D060;
  --gold-light: #F5D060;
  --pink: #E8256E;
  --pink-light: #FF6F9C;
  color-scheme: dark;
}
:root[data-theme="light"] {
  --bg: #FFFFFF;
  --bg-alt: #F7F4FB;
  --hero-grad: radial-gradient(120% 120% at 12% 8%, #E6D9FF 0%, #F5EFFF 38%, #FFFFFF 78%);
  --ink: #0A0A0A;
  --ink-soft: #5B5663;
  --ink-softer: #6B6673;
  --border: rgba(10,10,10,0.1);
  --surface: rgba(10,10,10,0.02);
  --surface-border: rgba(10,10,10,0.14);
  --surface-border-hover: rgba(10,10,10,0.3);

  --purple: #7B3FE4;
  --purple-light: #7B3FE4;
  --teal: #008B74;
  --teal-light: #007562;
  --gold: #F07820;
  --gold-light: #A84C08;
  --pink: #A8124A;
  --pink-light: #A8124A;
  color-scheme: light;
}

* { box-sizing: border-box; }
body { margin: 0; background: var(--bg); color: var(--ink); font: 15px/1.5 var(--font-body); min-height: 100vh; }
a { color: inherit; text-decoration: none; }
h1, h2, h3, p, ul { margin: 0; }
button { font: inherit; color: inherit; background: none; border: 0; padding: 0; cursor: pointer; }
:focus-visible { outline: 2px solid var(--purple-light); outline-offset: 3px; }
code { font-family: var(--font-mono); font-size: 0.88em; color: var(--ink); }
.container { max-width: 1240px; margin: 0 auto; padding-left: clamp(20px, 5vw, 48px); padding-right: clamp(20px, 5vw, 48px); }

/* Header band */
.hero { background: var(--hero-grad); }
.nav { display: flex; align-items: center; justify-content: space-between; flex-wrap: wrap; gap: 12px 24px; padding-top: 20px; padding-bottom: 20px; }
.wordmark { display: flex; align-items: baseline; gap: 5px; }
.wordmark .ox { font-family: var(--font-mono); font-weight: 500; color: var(--ink-softer); font-size: 21px; }
.wordmark .e8 { font-family: var(--font-display); letter-spacing: 0.04em; font-size: 32px; line-height: 1.2; }
.nav-links { display: flex; gap: 12px 24px; flex-wrap: wrap; }
.nav-links > * { font-size: 14px; font-weight: 600; letter-spacing: 0.08em; text-transform: uppercase; color: var(--ink-soft); }
.nav-links > *:hover { color: var(--purple-light); }
.hero-copy { padding-top: clamp(24px, 4vw, 40px); padding-bottom: clamp(32px, 4vw, 48px); }
.eyebrow { font-size: 14px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: var(--purple-light); margin-bottom: 16px; }
.hero-copy h1 { font-family: var(--font-display); font-weight: 400; text-transform: uppercase; letter-spacing: 0.01em; line-height: 0.92; font-size: clamp(40px, 7vw, 80px); text-wrap: balance; }
.lede { font-size: 18px; line-height: 1.5; color: var(--ink-soft); max-width: 680px; margin-top: 20px; text-wrap: pretty; }

/* Architecture map */
.arch-panel { padding-bottom: clamp(32px, 4vw, 48px); }
.arch-panel[hidden] { display: none; }
.arch-split { display: grid; grid-template-columns: minmax(0, 1fr) 340px; gap: 20px; align-items: stretch; }
.arch-map, .arch-info { border: 1px solid var(--border); border-radius: 14px; background: var(--surface); }
.arch-map { overflow-x: auto; padding: 10px; display: grid; align-items: center; }
.arch-svg { width: 100%; min-width: 640px; height: auto; display: block; }
.arch-info { padding: 26px; }
.arch-info h3 { font-family: var(--font-display); font-weight: 400; font-size: 26px; line-height: 1; text-transform: uppercase; letter-spacing: 0.01em; margin-bottom: 14px; }
.arch-info ul { list-style: none; padding: 0; color: var(--ink-soft); font-size: 14px; line-height: 1.55; }
.arch-info li { border-left: 3px solid var(--purple); padding-left: 12px; overflow-wrap: anywhere; }
.arch-info li + li { margin-top: 12px; }
@media (max-width: 980px) { .arch-split { grid-template-columns: minmax(0, 1fr); } }
.nv-edge { fill: none; stroke: var(--surface-border-hover); stroke-width: 1.5; stroke-dasharray: 5 5; animation: nvflow 1.4s linear infinite; }
@keyframes nvflow { to { stroke-dashoffset: -20; } }
.nv-node { --accent: var(--ink-softer); cursor: pointer; }
.nv-node.ok { --accent: var(--teal); }
.nv-node.violet { --accent: var(--purple); }
.nv-node rect { fill: var(--surface); stroke: color-mix(in srgb, var(--accent) 60%, transparent); stroke-width: 1.2; rx: 10; transition: fill 200ms ease, stroke 200ms ease; }
.nv-node:hover rect { stroke: var(--purple-light); }
.nv-node.active rect { stroke: var(--purple); stroke-width: 2; fill: color-mix(in srgb, var(--purple) 20%, transparent); }
.nv-node text { fill: var(--ink); font-family: var(--font-display); font-size: 17px; letter-spacing: 0.03em; text-transform: uppercase; text-anchor: middle; dominant-baseline: middle; pointer-events: none; }
.nv-node .sub { fill: var(--ink-soft); font-family: var(--font-mono); font-size: 9.5px; letter-spacing: 0; text-transform: none; }

/* Sticky filter strip */
.toolbar { position: sticky; top: 0; z-index: 20; background: var(--bg-alt); border-top: 1px solid var(--border); border-bottom: 1px solid var(--border); }
.toolbar .container { padding-top: 16px; padding-bottom: 16px; display: flex; flex-direction: column; gap: 12px; }
.toolbar-row { display: flex; align-items: center; gap: 12px 24px; flex-wrap: wrap; }
.live-count { font-family: var(--font-display); font-size: 34px; line-height: 1; letter-spacing: 0.02em; text-transform: uppercase; white-space: nowrap; min-width: 218px; }
.search-wrap { position: relative; flex: 1 1 260px; }
.search-wrap input { width: 100%; padding: 10px 40px 10px 16px; font: 15px var(--font-body); color: var(--ink); background: var(--surface); border: 1px solid var(--surface-border); border-radius: 10px; }
.search-wrap input::placeholder { color: var(--ink-softer); opacity: 1; }
.search-wrap input:focus { outline: 2px solid var(--purple); outline-offset: -1px; }
.slash-hint { position: absolute; right: 12px; top: 50%; transform: translateY(-50%); font: 12px var(--font-mono); color: var(--ink-softer); border: 1px solid var(--surface-border); border-radius: 5px; padding: 1px 7px; pointer-events: none; }
.pills { display: flex; gap: 8px; flex-wrap: wrap; align-items: center; }
.pills button { font: 12px/1.4 var(--font-mono); padding: 5px 11px; border-radius: 999px; border: 1px solid var(--surface-border); color: var(--ink-soft); white-space: nowrap; }
.pills button:hover { color: var(--ink); border-color: var(--surface-border-hover); }
.pills button.on { color: var(--accent-light, var(--purple-light)); border-color: var(--accent, var(--purple)); background: color-mix(in srgb, var(--accent, var(--purple)) 20%, transparent); }
@media (max-width: 760px) {
  .toolbar .pills { flex-wrap: nowrap; overflow-x: auto; max-width: 100%; scrollbar-width: none; }
}

/* Keymap cards */
.grid { display: flex; align-items: flex-start; gap: 22px; padding-top: 40px; padding-bottom: 72px; }
.masonry-col { display: flex; flex-direction: column; gap: 22px; flex: 1 1 0; min-width: 0; }
.card { position: relative; overflow: hidden; border: 1px solid var(--surface-border); border-radius: 20px; padding: 24px 22px 16px; background: linear-gradient(155deg, color-mix(in srgb, var(--accent) 16%, transparent) 0, var(--surface) 220px); transition: border-color 200ms ease; }
.card:hover { border-color: var(--surface-border-hover); }
.card::before { content: ""; position: absolute; inset: 0; opacity: 0; pointer-events: none; transition: opacity 260ms ease; background: radial-gradient(440px circle at var(--mx, 0) var(--my, 0), color-mix(in srgb, var(--accent) 24%, transparent), transparent 62%); }
.card:hover::before { opacity: 1; }
.card > * { position: relative; }
.card h2 { display: flex; justify-content: space-between; align-items: center; gap: 12px; margin-bottom: 14px; font-weight: 400; }
.card h2 > span:first-child { display: flex; align-items: center; flex-wrap: wrap; gap: 4px 12px; font-family: var(--font-display); font-size: 30px; line-height: 0.96; text-transform: uppercase; }
.card h2 code { font-size: 12px; line-height: 1.4; text-transform: none; padding: 4px 10px; border-radius: 999px; border: 1px solid color-mix(in srgb, var(--accent) 35%, transparent); color: var(--accent-light); }
.card h2 .cnt { font: 13px var(--font-mono); color: var(--ink-softer); }
.card ul { list-style: none; padding: 0; }
.card li { display: flex; align-items: baseline; gap: 10px; margin: 0 -10px; padding: 8px 10px; border-top: 1px solid var(--border); font-size: 14.5px; line-height: 1.45; cursor: pointer; }
.card li:hover { background: color-mix(in srgb, var(--accent) 20%, transparent); box-shadow: inset 3px 0 0 var(--accent); }
.card.hidden, .card li.hidden { display: none; }
kbd { flex-shrink: 0; font: 12.5px var(--font-mono); white-space: nowrap; color: var(--accent-light); background: var(--surface); border: 1px solid var(--surface-border); border-radius: 6px; padding: 2px 7px; }
.mode { flex-shrink: 0; font: 11px var(--font-mono); color: var(--ink-softer); }
.desc { flex: 1; min-width: 0; overflow-wrap: break-word; }
.src { flex-shrink: 0; font: 11px var(--font-mono); color: var(--ink-softer); white-space: nowrap; }
.empty { display: none; padding-top: 56px; padding-bottom: 96px; font-size: 18px; color: var(--ink-soft); }
.empty.show { display: block; }

.toast { position: fixed; bottom: 24px; right: 24px; z-index: 60; background: var(--bg-alt); border: 1px solid var(--purple); border-left-width: 3px; border-radius: 10px; color: var(--ink); font: 13px var(--font-mono); padding: 11px 16px; opacity: 0; transform: translateY(8px); transition: opacity 200ms ease, transform 200ms ease; pointer-events: none; }
.toast.show { opacity: 1; transform: none; }

.footer { border-top: 1px solid var(--border); }
.footer .container { padding-top: clamp(28px, 6vw, 44px); padding-bottom: clamp(28px, 6vw, 44px); display: flex; justify-content: space-between; align-items: end; gap: 24px; flex-wrap: wrap; }
.footer-meta { display: flex; gap: 8px 26px; flex-wrap: wrap; font: 13px/1.5 var(--font-mono); color: var(--ink-softer); }
.footer-meta code { font-size: 1em; }

@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after { animation: none !important; transition: none !important; }
}
</style>
</head>
<body>

<header class="hero">
  <nav class="container nav" aria-label="Page controls">
    <span class="wordmark"><span class="ox">:</span><span class="e8">Keymaps</span></span>
    <div class="nav-links">
      <a href="index.html" id="site-home">Overview</a>
      <button id="toggle-arch" type="button" aria-controls="arch-panel" aria-expanded="true">Hide map</button>
      <button id="theme-toggle" type="button">Light theme</button>
      <a href="https://github.com/DarkThrone/dotfiles">GitHub</a>
    </div>
  </nav>

  <div class="container hero-copy">
    <div class="eyebrow">Neovim 0.12+</div>
    <h1>Architecture &amp; keymap cheatsheet</h1>
    <p class="lede">Read straight from the config's Lua source with Tree-sitter. Leader is <code>Space</code>. Click any row to copy its keys.</p>
  </div>

  <div class="container arch-panel" id="arch-panel">
    <div class="arch-split">
      <div class="arch-map">
      <svg class="arch-svg" viewBox="0 0 780 265" aria-label="Neovim plugin and LSP architecture">
        <path class="nv-edge" d="M125,132 L185,60"/>
        <path class="nv-edge" d="M125,132 L185,132"/>
        <path class="nv-edge" d="M125,132 L185,204"/>
        <path class="nv-edge" d="M355,60 L415,60"/>
        <path class="nv-edge" d="M355,132 L415,132"/>
        <path class="nv-edge" d="M355,204 L415,204"/>
        <path class="nv-edge" d="M575,60 L625,95"/>
        <path class="nv-edge" d="M575,132 L625,132"/>
        <path class="nv-edge" d="M575,204 L625,170"/>

        <g class="nv-node active" data-nv="core" transform="translate(70,132)">
          <rect x="-54" y="-36" width="108" height="72"/>
          <text y="-12">init.lua</text>
          <text class="sub" y="5">opts · remap</text>
          <text class="sub" y="20">lazy-lock.json</text>
        </g>

        <g class="nv-node" data-nv="snacks" transform="translate(270,60)">
          <rect x="-85" y="-26" width="170" height="52"/>
          <text y="-6">snacks · oil · harpoon2</text>
          <text class="sub" y="11">picker · explorer · terminal</text>
        </g>

        <g class="nv-node ok" data-nv="lsp" transform="translate(270,132)">
          <rect x="-85" y="-26" width="170" height="52"/>
          <text y="-6">10 LSPs + nvim-jdtls</text>
          <text class="sub" y="11">tsc · clangd · MODULE.bazel</text>
        </g>

        <g class="nv-node violet" data-nv="treesitter" transform="translate(270,204)">
          <rect x="-85" y="-26" width="170" height="52"/>
          <text y="-6">treesitter main + blink</text>
          <text class="sub" y="11">22 parsers · conform format</text>
        </g>

        <g class="nv-node" data-nv="tmux" transform="translate(495,60)">
          <rect x="-80" y="-26" width="160" height="52"/>
          <text y="-6">vim-tmux-navigator</text>
          <text class="sub" y="11">&lt;C-S-h/j/k/l&gt; · OSC 52</text>
        </g>

        <g class="nv-node violet" data-nv="dap" transform="translate(495,132)">
          <rect x="-80" y="-26" width="160" height="52"/>
          <text y="-6">nvim-dap + neotest</text>
          <text class="sub" y="11">JS · Go · Java · Odin lldb</text>
        </g>

        <g class="nv-node" data-nv="overseer" transform="translate(495,204)">
          <rect x="-80" y="-26" width="160" height="52"/>
          <text y="-6">overseer + claude-code</text>
          <text class="sub" y="11">per-root build · trouble</text>
        </g>

        <g class="nv-node ok" data-nv="ui" transform="translate(695,132)">
          <rect x="-68" y="-36" width="136" height="72"/>
          <text y="-12">tokyonight</text>
          <text class="sub" y="5">lualine + nyan</text>
          <text class="sub" y="20">screenkey</text>
        </g>
      </svg>
      </div>

      <div class="arch-info" id="nv-detail" aria-live="polite"></div>
    </div>
  </div>
</header>

<div class="toolbar">
  <div class="container">
    <div class="toolbar-row">
      <div class="live-count" id="live-count" aria-live="polite"></div>
      <div class="search-wrap">
        <input type="search" id="filter" placeholder="Filter by key, action, group or file" aria-label="Filter keymaps" autofocus>
        <span class="slash-hint">/</span>
      </div>
      <div class="pills" id="mode-pills" role="group" aria-label="Filter by mode">
        <button type="button" class="on" data-mode="all">All modes</button>
        <button type="button" data-mode="n">Normal</button>
        <button type="button" data-mode="v">Visual</button>
        <button type="button" data-mode="t">Terminal</button>
        <button type="button" data-mode="i">Insert</button>
      </div>
    </div>
    <div class="pills" id="group-pills" role="group" aria-label="Filter by group"></div>
  </div>
</div>

<main>
  <div class="container grid">
]]

local PAGE_TAIL = [[
  </div>
  <p class="container empty" id="empty">No keymaps match. Press <code>Esc</code> in the filter box to clear it, or pick another mode or group.</p>
</main>

<footer class="footer">
  <div class="container">
    <span class="wordmark"><span class="ox">:</span><span class="e8">Keymaps</span></span>
    <div class="footer-meta">
      <span>Generated %s</span>
      <span>%d keymaps in %d files</span>
      <span>Rebuild with <code>:GenerateKeymapDoc</code></span>
    </div>
  </div>
</footer>
<div class="toast" id="toast"></div>
<script>
(function () {
  // The overview page only exists on the published site, not beside the
  // file :GenerateKeymapDoc writes.
  if (location.protocol === 'file:') document.getElementById('site-home').remove();

  // Dark is the default; light is opt-in and remembered
  var root = document.documentElement;
  var themeToggle = document.getElementById('theme-toggle');
  function setTheme(theme) {
    root.setAttribute('data-theme', theme);
    themeToggle.textContent = theme === 'light' ? 'Dark theme' : 'Light theme';
  }
  setTheme(localStorage.getItem('nvim-keymaps-theme') === 'light' ? 'light' : 'dark');
  themeToggle.addEventListener('click', function () {
    var next = root.getAttribute('data-theme') === 'light' ? 'dark' : 'light';
    setTheme(next);
    localStorage.setItem('nvim-keymaps-theme', next);
  });

  // Architecture toggle & interactive node details
  var archPanel = document.getElementById('arch-panel');
  var toggleArch = document.getElementById('toggle-arch');
  toggleArch.addEventListener('click', function () {
    archPanel.hidden = !archPanel.hidden;
    toggleArch.textContent = archPanel.hidden ? 'Show map' : 'Hide map';
    toggleArch.setAttribute('aria-expanded', String(!archPanel.hidden));
  });

  var nvData = {
    core: {
      title: 'Core Options, Remaps & Lock Discipline',
      bullets: [
        'Space is <leader>; visual p maps to "_dP so pasting over text preserves your yank register.',
        'Plugins pinned in lazy-lock.json: run nvim --headless "+Lazy! restore" +qa after git pull (never :Lazy sync).',
        'Headless Linux over SSH automatically enables OSC 52 clipboard integration through tmux.'
      ]
    },
    snacks: {
      title: 'snacks.nvim · oil.nvim · Harpoon 2',
      bullets: [
        'Snacks powers smart file/grep/LSP pickers (<leader><space>, <leader>ff, <leader>sg) and floating/bottom terminals (<C-/>, <C-`>).',
        'oil.nvim edits directories like buffers (- for parent dir, <leader>- for float).',
        'Harpoon 2 pins 4 hot files on <leader>1..4 (<leader>a adds, <C-e> menu).'
      ]
    },
    lsp: {
      title: '10 Native LSPs + Bazel nvim-jdtls',
      bullets: [
        'Enables tsc (TypeScript 7 native, preferring the workspace node_modules/.bin), denols, lua_ls, gopls, rust_analyzer, bashls, emmet_ls (<C-y>,), ols, autotools_ls.',
        'clangd runs from PATH with background indexing and clang-tidy, rooted at compile_commands.json or .clangd.',
        'nvim-jdtls roots at MODULE.bazel (one server per Bazel workspace, 8g heap via $JDTLS_XMX, <leader>j* refactor & test keys).'
      ]
    },
    treesitter: {
      title: 'Treesitter main · blink.cmp · conform.nvim',
      bullets: [
        'nvim-treesitter main branch compiles 22 parsers (including starlark & odin) using Homebrew tree-sitter-cli >= 0.26.1.',
        'blink.cmp uses Rust fuzzy matching + inline CSS swatch icons via nvim-highlight-colors.',
        'conform.nvim formats on save (<leader>= manual): stylua, prettier, rustfmt, gofumpt/goimports, odinfmt.'
      ]
    },
    tmux: {
      title: 'Unified Neovim + tmux Split Movement',
      bullets: [
        '<C-S-h/j/k/l> moves across Neovim splits, embedded terminal buffers, and surrounding tmux panes.',
        'Plain <C-l> stays untouched for clearing the shell and clearing Neovim 0.13 multicursors.'
      ]
    },
    dap: {
      title: 'nvim-dap & neotest Suite',
      bullets: [
        '<leader>D* drives DAP across JS/TS (pwa-node), Go (delve), Java (java-debug bundle), and Odin (lldb-dap + dap/odin_lldb.py).',
        'neotest configures Go, Rust, Vitest, Jest, Playwright, Deno, and Node test runner adapters.'
      ]
    },
    overseer: {
      title: 'overseer.nvim · trouble.nvim · claude-code',
      bullets: [
        '<leader>Bb detects Makefile, Cargo.toml, go.mod, or pnpm/yarn/npm lockfiles upward and runs one build task per project root with Rust/TSC quickfix parsers.',
        '<leader>x* opens Trouble diagnostics, symbols, and LSP reference drawers.'
      ]
    },
    ui: {
      title: 'Tokyo Night · lualine + nyan · screenkey',
      bullets: [
        'Tokyo Night theme paired with lualine and DarkThrone/nyan.nvim (Kitty graphics enabled for Ghostty).',
        'screenkey.nvim groups live keystrokes when pairing or recording demos.'
      ]
    }
  };

  function selectNv(key) {
    var d = nvData[key];
    if (!d) return;
    document.querySelectorAll('.nv-node').forEach(function (n) {
      n.classList.toggle('active', n.getAttribute('data-nv') === key);
    });
    var box = document.getElementById('nv-detail');
    box.innerHTML = '';
    var h = document.createElement('h3');
    h.textContent = d.title;
    var ul = document.createElement('ul');
    d.bullets.forEach(function (b) {
      var li = document.createElement('li');
      li.textContent = b;
      ul.appendChild(li);
    });
    box.appendChild(h);
    box.appendChild(ul);
  }
  document.querySelectorAll('.nv-node').forEach(function (n) {
    n.addEventListener('click', function () { selectNv(n.getAttribute('data-nv')); });
  });
  selectNv('core');

  // Keep original card order before masonry shuffles DOM nodes
  var MIN_COL_WIDTH = 300;
  var COL_GAP = 22;
  var allCards = Array.prototype.slice.call(document.querySelectorAll('.grid .card'));
  var totalItems = document.querySelectorAll('.grid .card li').length;

  // Build namespace quick-filter pills
  var groupPills = document.getElementById('group-pills');
  var activeGroup = 'all';
  var activeMode = 'all';

  function makeGroupBtn(slug, label, accentStyle) {
    var b = document.createElement('button');
    b.type = 'button';
    b.textContent = label;
    b.setAttribute('data-g', slug);
    if (accentStyle) b.setAttribute('style', accentStyle);
    if (slug === 'all') b.classList.add('on');
    b.addEventListener('click', function () {
      activeGroup = (activeGroup === slug && slug !== 'all') ? 'all' : slug;
      Array.prototype.forEach.call(groupPills.querySelectorAll('button'), function (x) {
        x.classList.toggle('on', x.getAttribute('data-g') === activeGroup);
      });
      applyFilters();
    });
    groupPills.appendChild(b);
  }
  makeGroupBtn('all', 'All groups');
  allCards.forEach(function (card) {
    var slug = card.getAttribute('data-group');
    var titleSpan = card.querySelector('h2 span');
    makeGroupBtn(slug, titleSpan ? titleSpan.textContent.trim() : slug, card.getAttribute('style'));
  });

  function gridContentWidth(grid) {
    var cs = getComputedStyle(grid);
    return grid.clientWidth - parseFloat(cs.paddingLeft) - parseFloat(cs.paddingRight);
  }

  function layoutMasonry() {
    var grid = document.querySelector('.grid');
    var columnCount = Math.max(1, Math.floor((gridContentWidth(grid) + COL_GAP) / (MIN_COL_WIDTH + COL_GAP)));
    grid.innerHTML = '';
    var columns = [];
    for (var i = 0; i < columnCount; i++) {
      var col = document.createElement('div');
      col.className = 'masonry-col';
      grid.appendChild(col);
      columns.push(col);
    }
    allCards.forEach(function (card) {
      if (card.classList.contains('hidden')) return;
      var shortest = columns[0];
      for (var i = 1; i < columns.length; i++) {
        if (columns[i].offsetHeight < shortest.offsetHeight) {
          shortest = columns[i];
        }
      }
      shortest.appendChild(card);
    });
  }

  function applyFilters() {
    var q = document.getElementById('filter').value.trim().toLowerCase();
    var shown = 0;
    allCards.forEach(function (card) {
      var groupMatch = activeGroup === 'all' || card.getAttribute('data-group') === activeGroup;
      var visibleInCard = 0;
      Array.prototype.forEach.call(card.querySelectorAll('li'), function (li) {
        var textMatch = !q || li.dataset.search.indexOf(q) !== -1;
        var modes = (li.getAttribute('data-modes') || 'n').split(',');
        var modeMatch = activeMode === 'all' || modes.indexOf(activeMode) !== -1;
        var ok = groupMatch && textMatch && modeMatch;
        li.classList.toggle('hidden', !ok);
        if (ok) { visibleInCard++; shown++; }
      });
      var cnt = card.querySelector('.cnt');
      if (cnt) cnt.textContent = String(visibleInCard);
      card.classList.toggle('hidden', visibleInCard === 0);
    });
    document.getElementById('live-count').textContent = (shown === totalItems ? shown : shown + ' of ' + totalItems) + ' keymaps';
    document.getElementById('empty').classList.toggle('show', shown === 0);
    layoutMasonry();
  }

  document.getElementById('filter').addEventListener('input', applyFilters);
  Array.prototype.forEach.call(document.querySelectorAll('#mode-pills button'), function (btn) {
    btn.addEventListener('click', function () {
      activeMode = btn.getAttribute('data-mode');
      Array.prototype.forEach.call(document.querySelectorAll('#mode-pills button'), function (x) {
        x.classList.toggle('on', x === btn);
      });
      applyFilters();
    });
  });

  // Keyboard shortcuts: '/' focuses filter, Escape clears it
  document.addEventListener('keydown', function (e) {
    var input = document.getElementById('filter');
    if (e.key === '/' && document.activeElement !== input) {
      e.preventDefault();
      input.focus();
      input.select();
    } else if (e.key === 'Escape' && document.activeElement === input) {
      input.value = '';
      applyFilters();
      input.blur();
    }
  });

  // Click any keymap row to copy its keychord
  var toastTimer;
  document.querySelector('.grid').addEventListener('click', function (e) {
    var li = e.target.closest('li[data-lhs]');
    if (!li || !navigator.clipboard) return;
    var lhs = li.getAttribute('data-lhs');
    navigator.clipboard.writeText(lhs).then(function () {
      var t = document.getElementById('toast');
      t.textContent = 'Copied ' + lhs;
      t.classList.add('show');
      clearTimeout(toastTimer);
      toastTimer = setTimeout(function () { t.classList.remove('show'); }, 1300);
    });
  });

  var resizeTimer;
  window.addEventListener('resize', function () {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(layoutMasonry, 150);
  });

  // Card glow follows the pointer
  allCards.forEach(function (card) {
    card.addEventListener('mousemove', function (e) {
      var box = card.getBoundingClientRect();
      card.style.setProperty('--mx', (e.clientX - box.left) + 'px');
      card.style.setProperty('--my', (e.clientY - box.top) + 'px');
    });
  });

  applyFilters();
  // Card heights change once the web fonts arrive
  if (document.fonts) document.fonts.ready.then(layoutMasonry);
})();
</script>
</body>
</html>
]]

local function render_html(groups, total_records, total_files)
  local cards = {}
  for index, group in ipairs(groups) do
    table.insert(cards, render_card(group, index))
  end
  local tail = string.format(PAGE_TAIL, os.date("%Y-%m-%d %H:%M"), total_records, total_files)
  return PAGE_HEAD .. table.concat(cards, "\n") .. tail
end

function M.generate()
  local config_root = vim.fn.stdpath("config")
  local files = vim.fn.globpath(config_root, "lua/**/*.lua", false, true)
  table.insert(files, config_root .. "/init.lua")

  local records = {}
  for _, filepath in ipairs(files) do
    local rel_path = vim.fn.fnamemodify(filepath, ":s?" .. config_root .. "/??")
    scan_file(filepath, rel_path, records)
  end

  -- A non-<leader> key (like harpoon.lua's <C-e>) joins its file's
  -- established group when that file's <leader>-prefixed keys all agree on
  -- a single group (harpoon.lua's only <leader> key, <leader>a, puts it in
  -- "Harpoon"). Files whose <leader> keys span multiple groups (remap.lua
  -- touches File/Buffer/Windows/...) are left alone - there's no single
  -- group their other keys could join - so those stay in "Other".
  local file_group = {}
  local file_group_conflict = {}
  for _, rec in ipairs(records) do
    if rec.group_id ~= "other" then
      local existing = file_group[rec.file]
      if not existing then
        file_group[rec.file] = { id = rec.group_id, label = rec.group_label }
      elseif existing.id ~= rec.group_id then
        file_group_conflict[rec.file] = true
      end
    end
  end
  for _, rec in ipairs(records) do
    local dominant = file_group[rec.file]
    if rec.group_id == "other" and dominant and not file_group_conflict[rec.file] then
      rec.group_id = dominant.id
      rec.group_label = dominant.label
    end
  end

  for _, rec in ipairs(records) do
    if rec.group_id == "other" and #rec.modes == 1 and rec.modes[1] == "n" and NAVIGATION_KEYS[rec.lhs] then
      rec.group_id = "nav"
      rec.group_label = "Navigation"
    end
  end

  -- Keyed by label rather than id: distinct prefixes that share a label
  -- (e.g. "y" and "Y" both "Yank") merge into one card.
  local groups = {}
  local group_order = {}
  for _, rec in ipairs(records) do
    local key = rec.group_id == "other" and "other" or rec.group_label
    if not groups[key] then
      groups[key] = {
        id = rec.group_id,
        ids = {},
        label = rec.group_label,
        records = {},
        no_badge = rec.group_id == "nav",
      }
      table.insert(group_order, key)
    end
    local group = groups[key]
    if not vim.tbl_contains(group.ids, rec.group_id) then
      table.insert(group.ids, rec.group_id)
    end
    table.insert(group.records, rec)
  end

  local group_list = {}
  for _, id in ipairs(group_order) do
    table.insert(group_list, groups[id])
  end

  table.sort(group_list, function(a, b)
    local a_other, b_other = a.id == "other", b.id == "other"
    if a_other ~= b_other then
      return b_other
    end
    if a_other and b_other then
      return false
    end
    if #a.records ~= #b.records then
      return #a.records > #b.records
    end
    return a.label < b.label
  end)

  for _, group in ipairs(group_list) do
    table.sort(group.records, function(a, b)
      return a.lhs < b.lhs
    end)
  end

  local html = render_html(group_list, #records, #files)

  local out_dir = config_root .. "/docs"
  vim.fn.mkdir(out_dir, "p")
  local out_path = out_dir .. "/keymaps.html"
  local f = assert(io.open(out_path, "w"))
  f:write(html)
  f:close()

  local _, open_err = vim.ui.open(out_path)
  if open_err then
    -- Headless box (no xdg-open): the file is still written.
    vim.notify("Keymap cheatsheet written to " .. out_path, vim.log.levels.INFO)
  end
  return out_path, #records, #files
end

return M
