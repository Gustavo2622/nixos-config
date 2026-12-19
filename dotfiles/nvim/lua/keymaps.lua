-- Centralized Neovim Keybindings (every custom mapping in one readable place).
-- Press <leader>? to search all mapped keys & descriptions via mini.pick.

local map = vim.keymap.set

-- ── Pickers & Files (mini.pick, mini.files, mini.visits, zoxide) ──
map("n", "<leader>f", function() MiniPick.builtin.files({}) end, { desc = "Find files" })
map("n", "<leader>g", function() MiniPick.builtin.grep_live({}) end, { desc = "Live grep" })
map("n", "<leader>b", function() MiniPick.builtin.buffers({}) end, { desc = "Buffers" })
map("n", "<leader>/", function() MiniPick.builtin.grep({ pattern = vim.fn.expand("<cword>") }) end, { desc = "Grep word under cursor" })
map("n", "<leader>h", function() MiniPick.builtin.help({}) end, { desc = "Help tags" })
map("n", "<leader>v", function() MiniVisits.select_path() end, { desc = "Recent files" })
map("n", "<leader>e", function() MiniFiles.open(vim.api.nvim_buf_get_name(0)) end, { desc = "File explorer (mini.files)" })
map("n", "<leader>z", function()
  local items = vim.fn.systemlist("zoxide query -l")
  MiniPick.start({ source = { items = items, name = "Zoxide" } })
end, { desc = "Zoxide directories" })

-- Searchable keymap explorer
map("n", "<leader>?", function()
  local keymaps = {}
  for _, m in ipairs(vim.api.nvim_get_keymap("n")) do
    if m.desc and m.desc ~= "" then
      table.insert(keymaps, string.format("%-20s  %s", m.lhs, m.desc))
    end
  end
  for _, m in ipairs(vim.api.nvim_buf_get_keymap(0, "n")) do
    if m.desc and m.desc ~= "" then
      table.insert(keymaps, string.format("%-20s  %s (buf)", m.lhs, m.desc))
    end
  end
  table.sort(keymaps)
  MiniPick.start({
    source = {
      items = keymaps,
      name = "Keymaps",
      choose = function(item)
        local lhs = vim.trim(item:match("^(%S+)"))
        vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(lhs, true, false, true), "m", false)
      end,
    },
  })
end, { desc = "Keymap explorer" })

-- ── Motion (Flash — disabled inside mini.pick buffers so <CR> selects items) ──
map({ "n", "x", "o" }, "<CR>", function() require("flash").jump() end, { desc = "Flash jump" })
map("o", "<leader>r", function() require("flash").remote() end, { desc = "Flash remote" })
vim.api.nvim_create_autocmd("FileType", {
  pattern = "minipick",
  callback = function(args)
    map("n", "<CR>", "<CR>", { buffer = args.buf, remap = false })
  end,
})

-- ── Native LSP & Formatting ──
map("n", "gd", vim.lsp.buf.definition, { desc = "Go to definition" })
map("n", "gy", vim.lsp.buf.type_definition, { desc = "Go to type definition" })
map("n", "gr", vim.lsp.buf.references, { desc = "References" })
map("n", "K", function() vim.lsp.buf.hover({ border = "rounded" }) end, { desc = "Hover docs" })
map("n", "<leader>rn", vim.lsp.buf.rename, { desc = "LSP rename" })
map("n", "<leader>ca", vim.lsp.buf.code_action, { desc = "LSP code action" })
map("n", "]d", function() vim.diagnostic.jump({ count = 1, float = true }) end, { desc = "Next diagnostic" })
map("n", "[d", function() vim.diagnostic.jump({ count = -1, float = true }) end, { desc = "Prev diagnostic" })
map("n", "<leader>lf", function()
  require("conform").format({ async = true, lsp_fallback = true })
end, { desc = "Format buffer (explicit)" })

-- ── Git (Diffview 3-way merge & commit/file history + Gitsigns hunks) ──
map("n", "<leader>gd", "<cmd>DiffviewOpen<CR>", { desc = "Git diff / 3-way merge view" })
map("n", "<leader>gh", "<cmd>DiffviewFileHistory %<CR>", { desc = "Current file git history (browse old commits)" })
map("n", "<leader>gH", "<cmd>DiffviewFileHistory<CR>", { desc = "Repo git history (browse old versions)" })
map("n", "<leader>gq", "<cmd>DiffviewClose<CR>", { desc = "Close Diffview" })
map("n", "]h", function() require("gitsigns").nav_hunk("next") end, { desc = "Next git hunk" })
map("n", "[h", function() require("gitsigns").nav_hunk("prev") end, { desc = "Prev git hunk" })
map("n", "<leader>gp", function() require("gitsigns").preview_hunk() end, { desc = "Preview git hunk" })
map("n", "<leader>gs", function() require("gitsigns").stage_hunk() end, { desc = "Stage git hunk" })
map("n", "<leader>gr", function() require("gitsigns").reset_hunk() end, { desc = "Reset git hunk" })
map("n", "<leader>gb", function() require("gitsigns").blame_line({ full = true }) end, { desc = "Git blame line" })

-- ── Utility & Terminal ──
map("n", "<leader>u", "<cmd>UndotreeToggle<CR>", { desc = "Undo tree" })
map("n", "<leader>ti", "<cmd>InspectTree<CR>", { desc = "Inspect Treesitter AST" })
map("t", "<Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

-- ── Treesitter incremental selection ──
local ts_stack = {}
local function ts_select(node)
  if not node then return end
  local sr, sc, er, ec = node:range()
  vim.fn.setpos("'<", { 0, sr + 1, sc + 1, 0 })
  vim.fn.setpos("'>", { 0, er + 1, ec, 0 })
  vim.cmd("normal! gv")
end

map("n", "<C-space>", function()
  local node = vim.treesitter.get_node()
  if node then
    ts_stack = { node }
    ts_select(node)
  end
end, { desc = "Init Treesitter selection" })

map("v", "<C-space>", function()
  local cur = ts_stack[#ts_stack]
  if cur and cur:parent() then
    table.insert(ts_stack, cur:parent())
    ts_select(cur:parent())
  end
end, { desc = "Expand Treesitter selection" })

map("v", "<C-S-space>", function()
  if #ts_stack > 1 then
    table.remove(ts_stack)
    ts_select(ts_stack[#ts_stack])
  end
end, { desc = "Shrink Treesitter selection" })
