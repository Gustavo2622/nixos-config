-- Core Neovim options
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.signcolumn = "yes"
vim.opt.undofile = true
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.updatetime = 250
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.termguicolors = true
vim.opt.clipboard = "unnamedplus"

vim.opt.shiftwidth = 2
vim.opt.tabstop = 2
vim.opt.expandtab = true

vim.opt.foldlevel = 99
vim.opt.foldcolumn = "0"

-- 4-space indentation for languages where it's idiomatic
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "rust", "python", "java", "c", "cpp" },
  callback = function()
    vim.opt_local.shiftwidth = 4
    vim.opt_local.tabstop = 4
  end,
})

-- Clean diagnostic presentation (native Neovim 0.11+)
vim.diagnostic.config({
  virtual_text = { spacing = 4, prefix = "●" },
  signs = true,
  underline = true,
  update_in_insert = false,
  severity_sort = true,
  float = { border = "rounded", source = true },
})

-- VimTeX (activated automatically on .tex files; cross-platform viewer)
vim.g.vimtex_view_method = vim.fn.has("mac") == 1 and "skim" or "zathura"
vim.g.tex_flavour = "latex"
vim.g.vimtex_quickfix_mode = 0
vim.g.tex_conceal = "abdmg"
