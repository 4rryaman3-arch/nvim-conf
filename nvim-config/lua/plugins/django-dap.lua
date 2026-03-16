
-- Put this file at: ~/.config/nvim/lua/plugins/django-dap.lua
-- AstroNvim (Lazy) plugin spec to debug Django's runserver using nvim-dap + debugpy
-- Works on Windows, macOS, Linux. No changes to your Django project required.

return {
  {
    -- Ensure debug adapters are installed via Mason (debugpy for Python)
    "jay-babu/mason-nvim-dap.nvim",
    event = "VeryLazy",
    dependencies = {
      "williamboman/mason.nvim",
      "mfussenegger/nvim-dap",
    },
    opts = {
      ensure_installed = { "python" }, -- installs debugpy
      automatic_installation = true,
      handlers = {},
    },
  },
  {
    "mfussenegger/nvim-dap",
    dependencies = {
      "rcarriga/nvim-dap-ui",
      "mfussenegger/nvim-dap-python",
      "nvim-neotest/nvim-nio",
    },
    keys = {
      -- Feel free to change these to match your preferences / AstroNvim mappings
      { "<leader>dc", function() require("dap").continue() end, desc = "DAP Continue/Start" },
      { "<leader>db", function() require("dap").toggle_breakpoint() end, desc = "DAP Toggle Breakpoint" },
      { "<leader>dB", function() require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: ")) end, desc = "DAP Conditional BP" },
      { "<leader>do", function() require("dap").step_over() end, desc = "DAP Step Over" },
      { "<leader>di", function() require("dap").step_into() end, desc = "DAP Step Into" },
      { "<leader>du", function() require("dap").step_out() end, desc = "DAP Step Out" },
      { "<leader>dr", function() require("dap").repl.toggle() end, desc = "DAP REPL" },
      { "<leader>dui", function() require("dapui").toggle() end, desc = "DAP UI Toggle" },
    },
    config = function()
      local dap = require("dap")
      local dapui = require("dapui")

      -- Nice UI that auto-opens when a session starts
      dapui.setup()
      dap.listeners.after.event_initialized["dapui_config"] = function() dapui.open() end
      dap.listeners.before.event_terminated["dapui_config"] = function() dapui.close() end
      dap.listeners.before.event_exited["dapui_config"] = function() dapui.close() end

      -- Helper: detect the project's Python interpreter (prefers .venv/venv)
      local function project_python()
        local cwd = vim.fn.getcwd()
        local sep = package.config:sub(1,1)
        local candidates = {
          cwd .. sep .. ".venv" .. sep .. "bin" .. sep .. "python",
          cwd .. sep .. ".venv" .. sep .. "Scripts" .. sep .. "python.exe",
          cwd .. sep .. "venv" .. sep .. "bin" .. sep .. "python",
          cwd .. sep .. "venv" .. sep .. "Scripts" .. sep .. "python.exe",
        }
        for _, p in ipairs(candidates) do
          if vim.loop.fs_stat(p) then return p end
        end
        -- Prefer your fixed Windows path if it exists
        local win_customs = {
          "D:\\pam_dev_master\\scripts\\python.exe",
          "D:\\pam_dev_master\\Scripts\\python.exe",
        }
        for _, p in ipairs(win_customs) do
          if vim.loop.fs_stat(p) then return p end
        end
        return "python" -- fallback to PATH
      end

      -- Use Mason's debugpy runtime for the adapter to guarantee availability
      local mason_registry = require("mason-registry")
      if not mason_registry.has_package("debugpy") then
        vim.notify("debugpy is not installed yet. Mason will install it shortly...", vim.log.levels.WARN)
      end
      local debugpy = mason_registry.get_package("debugpy")
      local debugpy_path = (
        function()
          local ok, install_path = pcall(function() return debugpy:get_install_path() end)
          if not ok or not install_path then return nil end
          local sep = package.config:sub(1,1)
          local win = (sep == "\\")
          return install_path .. sep .. "venv" .. sep .. (win and "Scripts" or "bin") .. sep .. (win and "python.exe" or "python")
        end
      )()

      -- nvim-dap-python integrates handy helpers and sets up the adapter
      local ok_py, dap_python = pcall(require, "dap-python")
      if ok_py then
        dap_python.setup(debugpy_path or project_python())
      end

      -- DAP launch configs for Python (add/override; safe if already present)
      dap.configurations.python = dap.configurations.python or {}

      -- 1) Launch Django runserver under the debugger
      table.insert(dap.configurations.python, 1, {
        type = "python",
        request = "launch",
        name = "Django: runserver (debug)",
        -- Point at your project's manage.py
        program = vim.fn.getcwd() .. "/manage.py",
        args = { "runserver", "0.0.0.0:7000", "--noreload", "--insecure" }, -- --noreload avoids multi-process autoreload
        django = true,              -- tells debugpy to apply Django-specific tweaks
        justMyCode = true,          -- set to false to step into site-packages
        console = "integratedTerminal",
        cwd = vim.fn.getcwd(),
        pythonPath = project_python, -- interpreter for your app code
        env = function()
          -- Set DJANGO_SETTINGS_MODULE here or export it in your shell before launching
          local settings = vim.env.DJANGO_SETTINGS_MODULE or "mysite.settings" -- <== change if needed
          return {
            DJANGO_SETTINGS_MODULE = settings,
            PYTHONPATH = vim.fn.getcwd(),
          }
        end,
      })

      -- 2) Attach to an external Django already started with debugpy
      -- Example external launch:
      --   python -m debugpy --listen 5678 --wait-for-client -m django runserver 0.0.0.0:7000 --noreload --insecure
      table.insert(dap.configurations.python, {
        type = "python",
        request = "attach",
        name = "Django: attach (localhost:5678)",
        connect = { host = "127.0.0.1", port = 5678 },
        justMyCode = true,
        pythonPath = project_python,
      })

      -- 3) Generic "file" debug for quick scripts
      table.insert(dap.configurations.python, {
        type = "python",
        request = "launch",
        name = "Python: current file",
        program = "${file}",
        console = "integratedTerminal",
        pythonPath = project_python,
      })
    end,
  },
}

