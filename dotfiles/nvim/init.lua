-- Minimal, hot-editable plain-Lua Neovim config (plugins installed reproducibly by Nix).
-- All keybindings are centralized in lua/keymaps.lua.
vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("options")
require("plugins")
require("lsp")
require("keymaps")
