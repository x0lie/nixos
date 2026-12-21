return {
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      on_attach = function(bufnr)
        local gitsigns = require("gitsigns")
        local map = vim.keymap.set

        map("n", "]c", function()
          gitsigns.nav_hunk("next", { target = "all" })
        end, { buffer = bufnr, desc = "Next git hunk" })
        map("n", "[c", function()
          gitsigns.nav_hunk("prev", { target = "all" })
        end, { buffer = bufnr, desc = "Previous git hunk" })

        map("n", "<leader>hs", gitsigns.stage_hunk, { buffer = bufnr, desc = "Stage hunk" })
        map("n", "<leader>hr", gitsigns.reset_hunk, { buffer = bufnr, desc = "Reset hunk" })
        map("n", "<leader>hp", gitsigns.preview_hunk, { buffer = bufnr, desc = "Preview hunk" })
        map("n", "<leader>hb", gitsigns.blame_line, { buffer = bufnr, desc = "Blame line" })
        -- Toggle: close any open gitsigns diff window in this tab, else open one.
        -- Closing it makes gitsigns turn off diff mode in the working copy.
        map("n", "<leader>hd", function()
          local closed = false
          for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            local name = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win))
            if name:match("^gitsigns://") then
              vim.api.nvim_win_close(win, false)
              closed = true
            end
          end
          if not closed then
            gitsigns.diffthis()
          end
        end, { buffer = bufnr, desc = "Toggle diff against index" })
      end,
    },
  },

  {
    "akinsho/toggleterm.nvim",
    version = "*",
    opts = {
      open_mapping = [[<c-\>]],
    },
    config = function(_, opts)
      require("toggleterm").setup(opts)

      local Terminal = require("toggleterm.terminal").Terminal
      local lazygit = Terminal:new({
        cmd = "lazygit",
        hidden = true,
        direction = "float",
      })

      vim.keymap.set("n", "<leader>gg", function()
        lazygit:toggle()
      end, { desc = "Open lazygit" })
    end,
  },
}
