return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      local install = require "nvim-treesitter.install"
      install.compilers = { "zig", "gcc", "clang", "cl" }
      return opts
    end,
  },
}
