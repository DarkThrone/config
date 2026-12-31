return {
  "mfussenegger/nvim-dap",
  dependencies = {
    "nvim-neotest/nvim-nio",
    "rcarriga/nvim-dap-ui",
    "leoluz/nvim-dap-go",
  },
  config = function()
    local dap = require("dap")
    local dapui = require("dapui")

    require("dap-go").setup()
    dapui.setup()

    -- JavaScript / TypeScript: run mason's js-debug-adapter directly. Its
    -- `bin/js-debug-adapter` wrapper starts vscode-js-debug's dapDebugServer.js
    -- on the port nvim-dap hands it, so no bridge plugin is needed.
    dap.adapters["pwa-node"] = {
      type = "server",
      host = "localhost",
      port = "${port}",
      executable = {
        command = "js-debug-adapter",
        args = { "${port}" },
      },
    }

    for _, language in ipairs({ "typescript", "javascript" }) do
      dap.configurations[language] = {
        {
          type = "pwa-node",
          request = "launch",
          name = "Launch file",
          program = "${file}",
          cwd = "${workspaceFolder}",
        },
        {
          type = "pwa-node",
          request = "attach",
          name = "Attach",
          processId = require("dap.utils").pick_process,
          cwd = "${workspaceFolder}",
        },
      }
    end

    -- Odin (and anything else lldb can launch). Prefer an lldb-dap on PATH
    -- (Homebrew llvm on the Mac, a distro package on Linux). Debian/Ubuntu
    -- LLVM packages only install a versioned name (lldb-dap-19), so take the
    -- newest of those next. On macOS fall back to the copy in the Xcode
    -- Command Line Tools through xcrun.
    local lldb = vim.fn.exepath("lldb-dap")
    if lldb == "" then
      local best = -1
      local path = table.concat(vim.split(vim.env.PATH or "", ":", { trimempty = true }), ",")
      for _, candidate in ipairs(vim.fn.globpath(path, "lldb-dap-*", false, true)) do
        local version = tonumber(candidate:match("lldb%-dap%-(%d+)$"))
        if version and version > best and vim.fn.executable(candidate) == 1 then
          best, lldb = version, candidate
        end
      end
    end
    if lldb ~= "" then
      dap.adapters.lldb = { type = "executable", command = lldb, name = "lldb" }
    elseif vim.fn.has("mac") == 1 then
      dap.adapters.lldb = { type = "executable", command = "xcrun", args = { "lldb-dap" }, name = "lldb" }
    end

    dap.configurations.odin = {
      {
        type = "lldb",
        request = "launch",
        name = "Launch",
        program = function()
          return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
        end,
        cwd = "${workspaceFolder}",
        stopOnEntry = false,
        args = {},
        preRunCommands = {
          "command script import " .. vim.fn.stdpath("config") .. "/dap/odin_lldb.py",
        },
      },
    }

    dap.listeners.before.attach.dapui_config = function()
      dapui.open()
    end
    dap.listeners.before.launch.dapui_config = function()
      dapui.open()
    end
    dap.listeners.before.event_terminated.dapui_config = function()
      dapui.close()
    end
    dap.listeners.before.event_exited.dapui_config = function()
      dapui.close()
    end

    vim.keymap.set("n", "<leader>Dc", function()
      require("dap").continue()
    end, { desc = "Start/continue debugging" })
    vim.keymap.set("n", "<leader>DB", function()
      require("dap").toggle_breakpoint()
    end, { desc = "Toggle breakpoint" })
    vim.keymap.set("n", "<leader>Dr", function()
      require("dap").repl.open()
    end, { desc = "Open debug REPL" })
    vim.keymap.set("n", "<leader>Do", function()
      require("dap").step_over()
    end, { desc = "Step over" })
    vim.keymap.set("n", "<leader>Di", function()
      require("dap").step_into()
    end, { desc = "Step into" })
    vim.keymap.set("n", "<leader>DO", function()
      require("dap").step_out()
    end, { desc = "Step out" })
    vim.keymap.set("n", "<leader>Du", function()
      require("dapui").toggle()
    end, { desc = "Toggle debug UI" })
  end,
}
