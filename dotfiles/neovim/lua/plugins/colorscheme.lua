return {
  "catppuccin/nvim",
  name = "catppuccin",
  priority = 1000, -- load before other plugins so highlight groups exist
  opts = {
    flavour = "mocha",
    transparent_background = true,
    integrations = {
      cmp = false,
      blink_cmp = true,
      gitsigns = true,
      telescope = true,
      neotree = true,
      which_key = true,
      aerial = true,
      treesitter = true,
    },
    styles = {
      conditionals = {}
    },
    custom_highlights = function(colors)
      return {
        -- Functions/methods passed as values rather than called (see lsp.lua)
        FunctionValue = { fg = colors.blue, italic = true, underline = true },
      }
    end,
  },
  config = function(_, opts)
    require("catppuccin").setup(opts)
    vim.cmd.colorscheme("catppuccin")
  end,
}
