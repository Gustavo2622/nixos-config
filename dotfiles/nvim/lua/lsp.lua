-- Native Neovim 0.11+ LSP configuration (no lspconfig/null-ls/lspsaga bloat).
-- Project LSPs (ocamllsp, rust-analyzer, etc.) are picked up automatically from direnv devShells.

local servers = {
  nil_ls = {
    cmd = { "nil" },
    filetypes = { "nix" },
    root_markers = { "flake.nix", ".git" },
  },
  lua_ls = {
    cmd = { "lua-language-server" },
    filetypes = { "lua" },
    root_markers = { ".luarc.json", ".git" },
    settings = {
      Lua = {
        diagnostics = { globals = { "vim" } },
      },
    },
  },
  ocamllsp = {
    cmd = { "ocamllsp" },
    filetypes = { "ocaml", "ocaml.interface", "ocaml.menhir", "dune" },
    root_markers = { "dune-project", "*.opam", ".git" },
  },
  rust_analyzer = {
    cmd = { "rust-analyzer" },
    filetypes = { "rust" },
    root_markers = { "Cargo.toml", ".git" },
  },
  pyright = {
    cmd = { "pyright-langserver", "--stdio" },
    filetypes = { "python" },
    root_markers = { "pyproject.toml", "flake.nix", ".git" },
  },
  clangd = {
    cmd = { "clangd" },
    filetypes = { "c", "cpp" },
    root_markers = { "compile_commands.json", ".git" },
  },
}

for name, cfg in pairs(servers) do
  vim.lsp.config(name, cfg)
  vim.lsp.enable(name)
end
