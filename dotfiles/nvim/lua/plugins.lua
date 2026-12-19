-- Lean, zero-overlap plugin setup (all plugins provided by Nix; no runtime plugin manager needed).

-- Colorscheme
vim.cmd.colorscheme("tokyonight-moon")

-- mini.nvim essentials (fast, cohesive, zero bloat)
require("mini.icons").setup()
require("mini.statusline").setup()
require("mini.tabline").setup()
require("mini.pick").setup()
require("mini.files").setup()
require("mini.visits").setup()
require("mini.surround").setup()
require("mini.bracketed").setup()
require("mini.splitjoin").setup({ mappings = { toggle = "gS" } })
require("mini.move").setup({
  mappings = {
    left = "<C-M-h>",
    right = "<C-M-l>",
    down = "<C-M-j>",
    up = "<C-M-k>",
    line_left = "<C-M-h>",
    line_right = "<C-M-l>",
    line_down = "<C-M-j>",
    line_up = "<C-M-k>",
  },
})

local ai = require("mini.ai")
ai.setup({
  custom_textobjects = {
    f = ai.gen_spec.treesitter({ a = "@function.outer", i = "@function.inner" }),
    c = ai.gen_spec.treesitter({ a = "@class.outer", i = "@class.inner" }),
    o = ai.gen_spec.treesitter({ a = "@conditional.outer", i = "@conditional.inner" }),
    a = ai.gen_spec.treesitter({ a = "@parameter.outer", i = "@parameter.inner" }),
    B = ai.gen_spec.treesitter({ a = "@block.outer", i = "@block.inner" }),
  },
})

-- Completion (Tab accepts; Enter stays plain newline)
require("blink.cmp").setup({
  keymap = {
    preset = "none",
    ["<C-space>"] = { "show", "fallback" },
    ["<CR>"] = { "fallback" },
    ["<C-e>"] = { "hide", "fallback" },
    ["<C-n>"] = { "select_next", "fallback" },
    ["<C-p>"] = { "select_prev", "fallback" },
    ["<Tab>"] = { "select_and_accept", "snippet_forward", "fallback" },
    ["<S-Tab>"] = { "snippet_backward", "fallback" },
    ["<M-f>"] = { "scroll_documentation_down", "fallback" },
    ["<M-b>"] = { "scroll_documentation_up", "fallback" },
  },
  sources = {
    default = { "lsp", "path", "buffer" },
  },
})

-- Motion (flash.nvim without overriding vanilla f/t)
require("flash").setup({
  modes = { char = { enabled = false } },
})

-- Explicit-only formatting (never auto-format on save; trigger via <leader>lf)
require("conform").setup({
  format_on_save = nil,
  formatters_by_ft = {
    nix = { "alejandra" },
    lua = { "stylua" },
    rust = { "rustfmt" },
    ocaml = { "ocamlformat" },
    python = { "ruff_format" },
  },
})

-- Git: strictly 2 non-overlapping plugins (gitsigns + diffview)
require("gitsigns").setup()
require("diffview").setup({
  enhanced_diff_hl = true,
  view = {
    merge_tool = {
      layout = "diff3_mixed", -- 3-way split (LOCAL | BASE | REMOTE + editable working file)
    },
  },
})

-- Treesitter highlighting (grammars installed by Nix via nvim-treesitter.withAllGrammars)
vim.api.nvim_create_autocmd("FileType", {
  callback = function(args)
    pcall(vim.treesitter.start, args.buf)
  end,
})
