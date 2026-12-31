-- Java via nvim-jdtls. jdtls, java-debug-adapter and java-test are installed
-- by mason (see lsp.lua); this file only wires them up. Never add "jdtls" to
-- vim.lsp.enable, or lspconfig's generic jdtls starts alongside this one.
return {
  "mfussenegger/nvim-jdtls",
  ft = "java",
  cond = function()
    return vim.fn.executable("java") == 1
  end,
  dependencies = { "williamboman/mason.nvim", "mfussenegger/nvim-dap" },
  config = function()
    -- mason.setup() exports $MASON; fall back to the default install root.
    local mason_share = (vim.env.MASON or (vim.fn.stdpath("data") .. "/mason")) .. "/share"

    -- Debug and test bundles from mason's stable `share/` links. The two
    -- excluded jars are the ones the nvim-jdtls README says to leave out.
    local function bundles()
      local list = {}
      local skip = {
        ["com.microsoft.java.test.runner-jar-with-dependencies.jar"] = true,
        ["jacocoagent.jar"] = true,
      }
      local debug_jar = mason_share .. "/java-debug-adapter/com.microsoft.java.debug.plugin.jar"
      if vim.uv.fs_stat(debug_jar) then
        table.insert(list, debug_jar)
      end
      for _, jar in ipairs(vim.fn.glob(mason_share .. "/java-test/*.jar", true, true)) do
        if not skip[vim.fn.fnamemodify(jar, ":t")] then
          table.insert(list, jar)
        end
      end
      return list
    end

    local function on_attach(_, bufnr)
      local jdtls, jdtls_dap = require("jdtls"), require("jdtls.dap")
      local function map(lhs, rhs, desc)
        vim.keymap.set("n", lhs, rhs, { buffer = bufnr, silent = true, desc = desc })
      end
      map("<leader>jo", jdtls.organize_imports, "Organize imports")
      map("<leader>jv", jdtls.extract_variable, "Extract variable")
      map("<leader>jm", jdtls.extract_method, "Extract method")
      map("<leader>jc", jdtls.extract_constant, "Extract constant")
      map("<leader>jt", jdtls_dap.test_nearest_method, "Test nearest method")
      map("<leader>jT", jdtls_dap.test_class, "Test class")
      -- DAP: nvim-jdtls registers the `java` adapter and main-class configs
      -- itself on attach when java-debug is bundled. :JdtUpdateDebugConfig refreshes.
    end

    local function start(bufnr)
      -- One server per workspace. A Bazel workspace root (MODULE.bazel or
      -- WORKSPACE) beats per-package BUILD files; Maven/Gradle projects
      -- resolve to their own root.
      local root = vim.fs.root(bufnr, {
        { "mvnw", "gradlew", "settings.gradle", "settings.gradle.kts" },
        { "MODULE.bazel", "WORKSPACE", "WORKSPACE.bazel" },
        { "pom.xml", "build.gradle", "build.gradle.kts" },
        ".git",
      })
      if not root then
        return
      end

      -- Per-root workspace data dir; the hash keeps same-named checkouts apart.
      local workspace = vim.fn.stdpath("data")
        .. "/jdtls-workspaces/"
        .. vim.fn.fnamemodify(root, ":t")
        .. "-"
        .. vim.fn.sha256(root):sub(1, 8)

      require("jdtls").start_or_attach({
        name = "jdtls",
        -- mason's `jdtls` launcher (python3) picks the equinox launcher and the
        -- config_<os> directory itself. Heap: $JDTLS_XMX, default 8g for
        -- large workspaces.
        cmd = {
          "jdtls",
          "-data",
          workspace,
          "--jvm-arg=-Xmx" .. (vim.env.JDTLS_XMX or "8g"),
        },
        root_dir = root,
        settings = {
          java = {
            signatureHelp = { enabled = true },
            contentProvider = { preferred = "fernflower" },
            completion = {
              favoriteStaticMembers = {
                "org.junit.Assert.*",
                "org.junit.Assume.*",
                "org.junit.jupiter.api.Assertions.*",
                "org.junit.jupiter.api.Assumptions.*",
                "org.junit.jupiter.api.DynamicContainer.*",
                "org.junit.jupiter.api.DynamicTest.*",
              },
            },
            sources = {
              organizeImports = {
                starThreshold = 9999,
                staticStarThreshold = 9999,
              },
            },
            codeGeneration = {
              toString = {
                template = "${object.className}{${member.name()}=${member.value}, ${otherMembers}}",
              },
              useBlocks = true,
            },
          },
        },
        init_options = { bundles = bundles() },
        capabilities = require("blink.cmp").get_lsp_capabilities(),
        on_attach = on_attach,
      }, {}, { bufnr = bufnr })
    end

    vim.api.nvim_create_autocmd("FileType", {
      pattern = "java",
      group = vim.api.nvim_create_augroup("UserJdtls", { clear = true }),
      callback = function(ev)
        start(ev.buf)
      end,
    })

    -- lazy re-fires FileType for the buffer that triggered this ft-load, so the
    -- autocmd above also covers the first Java buffer. Calling start() again is
    -- harmless (vim.lsp.start reuses the client), so cover the current buffer too.
    local buf = vim.api.nvim_get_current_buf()
    if vim.bo[buf].filetype == "java" then
      start(buf)
    end
  end,
}
