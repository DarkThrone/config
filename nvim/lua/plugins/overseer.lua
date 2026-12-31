return {
  "stevearc/overseer.nvim",
  event = "VeryLazy",
  config = function()
    local overseer = require("overseer")
    overseer.setup()

    -- make and go's compiler output already match nvim's default
    -- 'errorformat' (both emit plain `file:line:col: message`), so they're
    -- left unset below and fall back to it. cargo and tsc need their own:
    -- rustc reports the message on one line and the file:line:col on a
    -- later "--> " line, and tsc uses `file(line,col): message`.
    local RUST_ERRORFORMAT = table.concat({
      [[%-Gerror: aborting %.%#]],
      [[%-Gerror: could not compile %.%#]],
      [[%-Gwarning: %.%# generated %.%# warning%.%#]],
      [[%Eerror[%.%#]: %m]],
      [[%Eerror: %m]],
      [[%Wwarning: %m]],
      [[%Inote: %m]],
      [[%-Z%.%#--> %f:%l:%c]],
      [[%-G%.%#]],
    }, ",")

    -- tsc's output format depends on whether it thinks stdout is a TTY:
    -- compact `file(line,col): message` when piped, "pretty" multi-line
    -- `file:line:col - message` when attached to one (overseer's terminal
    -- strategy runs tasks against a pty, so builds hit the pretty form).
    local TSC_ERRORFORMAT = table.concat({
      [[%f(%l\,%c): error %m]],
      [[%f(%l\,%c): warning %m]],
      [[%f:%l:%c - error %m]],
      [[%f:%l:%c - warning %m]],
      [[%-GFound %.%# error%.%#]],
      [[%-G%.%#]],
    }, ",")

    -- Ordered {marker, cmd, errorformat} entries; first match wins,
    -- searched upward from the current buffer's directory.
    local BUILD_DETECTORS = {
      { marker = "Makefile", cmd = { "make" } },
      { marker = "Cargo.toml", cmd = { "cargo", "build" }, errorformat = RUST_ERRORFORMAT },
      { marker = "go.mod", cmd = { "go", "build", "./..." } },
      { marker = "package-lock.json", cmd = { "npm", "run", "build" }, errorformat = TSC_ERRORFORMAT },
      { marker = "yarn.lock", cmd = { "yarn", "build" }, errorformat = TSC_ERRORFORMAT },
      { marker = "pnpm-lock.yaml", cmd = { "pnpm", "build" }, errorformat = TSC_ERRORFORMAT },
      { marker = "package.json", cmd = { "npm", "run", "build" }, errorformat = TSC_ERRORFORMAT },
    }

    local function detect_build()
      local start_path = vim.fn.expand("%:p:h")
      for _, detector in ipairs(BUILD_DETECTORS) do
        local found = vim.fs.find(detector.marker, { upward = true, path = start_path })[1]
        if found then
          return detector, vim.fs.dirname(found)
        end
      end
    end

    -- One in-flight task per project root, so restarting a build in one
    -- project doesn't touch a build still running in another.
    local tasks_by_root = {}

    local function run_build()
      local detector, root = detect_build()
      if not detector then
        vim.notify("No build system detected", vim.log.levels.WARN)
        return
      end

      local existing = tasks_by_root[root]
      if existing and not existing:is_disposed() then
        existing:restart(true)
        return
      end

      local task = overseer.new_task({
        cmd = detector.cmd,
        cwd = root,
        components = {
          "default",
          {
            "on_output_quickfix",
            open_on_exit = "failure",
            open_height = 12,
            errorformat = detector.errorformat,
          },
        },
      })
      tasks_by_root[root] = task
      task:start()
    end

    local function open_build_output()
      local _, root = detect_build()
      local task = root and tasks_by_root[root]
      if not task or task:is_disposed() then
        vim.notify("No build has been run for this project yet", vim.log.levels.WARN)
        return
      end
      task:open_output("horizontal")
    end

    vim.keymap.set("n", "<leader>Bb", run_build, { desc = "Detect and run build" })
    vim.keymap.set("n", "<leader>Bo", open_build_output, { desc = "Open last build output" })
    vim.keymap.set("n", "<leader>Bl", function()
      overseer.toggle()
    end, { desc = "Toggle task list" })
  end,
}
