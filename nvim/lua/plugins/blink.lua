return {
  "saghen/blink.cmp",
  version = "1.*",
  dependencies = { "brenoprata10/nvim-highlight-colors" },
  opts = {
    keymap = { preset = "enter" },
    appearance = {
      nerd_font_variant = "mono",
    },
    completion = {
      documentation = { auto_show = true },
      menu = {
        draw = {
          components = {
            kind_icon = {
              text = function(ctx)
                local icon = ctx.kind_icon
                if ctx.item.source_name == "LSP" then
                  local color_item = require("nvim-highlight-colors").format(
                    ctx.item.documentation,
                    { kind = ctx.kind }
                  )
                  if color_item and color_item.abbr ~= "" then
                    icon = color_item.abbr
                  end
                end
                return icon .. ctx.icon_gap
              end,
              highlight = function(ctx)
                local highlight = "BlinkCmpKind" .. ctx.kind
                if ctx.item.source_name == "LSP" then
                  local color_item = require("nvim-highlight-colors").format(
                    ctx.item.documentation,
                    { kind = ctx.kind }
                  )
                  if color_item and color_item.abbr_hl_group then
                    highlight = color_item.abbr_hl_group
                  end
                end
                return highlight
              end,
            },
          },
        },
      },
    },
    sources = {
      default = { "lazydev", "lsp", "path", "snippets", "buffer" },
      providers = {
        lsp = {
          -- emmet_ls floods completions in JSX; expand it with <C-y>, (lsp.lua).
          transform_items = function(_, items)
            return vim.tbl_filter(function(item)
              return item.client_name ~= "emmet_ls"
            end, items)
          end,
        },
        lazydev = {
          name = "Lazydev",
          module = "lazydev.integrations.blink",
          score_offset = 100,
        },
      },
    },
    fuzzy = { implementation = "prefer_rust_with_warning" },
    signature = { enabled = true },
  },
  opts_extend = { "sources.default" },
}
