local autocmd = vim.api.nvim_create_autocmd
local group = vim.api.nvim_create_augroup("core", { clear = true })

-- Per-language indentation (global default of 2 spaces is in options.lua).
-- A repo's own .editorconfig still overrides these.
autocmd("FileType", {
  group = group,
  pattern = { "sh", "bash", "python" },
  callback = function()
    vim.opt_local.tabstop = 4
    vim.opt_local.shiftwidth = 4
    vim.opt_local.expandtab = true
  end,
})

-- gofmt mandates tabs
autocmd("FileType", {
  group = group,
  pattern = { "go", "gomod", "gowork" },
  callback = function()
    vim.opt_local.expandtab = false
  end,
})

-- Strip trailing whitespace on save, keeping the cursor and view in place
autocmd("BufWritePre", {
  group = group,
  callback = function()
    if vim.bo.binary or not vim.bo.modifiable then
      return
    end
    local view = vim.fn.winsaveview()
    vim.cmd([[keeppatterns silent! %s/\s\+$//e]])
    vim.fn.winrestview(view)
  end,
})
