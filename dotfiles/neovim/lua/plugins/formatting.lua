return {
  "stevearc/conform.nvim",
  keys = {
    {
      "<leader>cf",
      function()
        require("conform").format({ async = true, lsp_format = "fallback" })
      end,
      desc = "Format buffer",
    },
  },
  event = "BufWritePre",
  opts = {
    formatters_by_ft = {
      go = { "goimports", "gofumpt" },
      json = { "prettier" },
      jsonc = { "prettier" },
      lua = { "stylua" },
      markdown = { "prettier" },
      nix = { "nixfmt" },
      python = { "ruff_organize_imports", "ruff_format" },
      yaml = { "prettier" },
    },
    formatters = {
      prettier = {
        -- leave code blocks in markdown alone (keeps hand-aligned comments)
        prepend_args = function(_, ctx)
          if vim.bo[ctx.buf].filetype == "markdown" then
            return { "--embedded-language-formatting=off" }
          end
          return {}
        end,
      },
    },
    format_on_save = function(bufnr)
      -- base filetype, so compound ones like "yaml.docker-compose" still match
      local ft = vim.split(vim.bo[bufnr].filetype, ".", { plain = true })[1]
      if ft == "go" then
        return { timeout_ms = 1000, lsp_format = "fallback" }
      elseif ft == "nix" or ft == "python" then
        return { timeout_ms = 1000 }
      elseif ft == "markdown" or ft == "yaml" or ft == "json" or ft == "jsonc" then
        return { timeout_ms = 3000 }
      end
    end,
  },
}
