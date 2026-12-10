-- IDE features for Neovim: completion, errors, go-to-definition, rename and
-- format-on-save, through language servers. Uses only what Neovim has built in
-- (0.11 or newer), so there are no plugins to install or update.
--
-- Each language's tools come from that language's own installer, so the
-- terminal and Neovim use the same copies:
--   Python  uv tool install ruff basedpyright
--   Rust    rustup component add rust-analyzer clippy rustfmt
--   C/C++   apt install clangd-19 clang-format-19 clang-tidy-19
--           (xmake projects: xmake project -k compile_commands, see below)
-- A server that is not installed is skipped, so this file is safe on any
-- machine. :checkhealth vim.lsp shows what is running.
--
-- Keys (Neovim defaults unless marked *):
--   completion menu opens as you type; Tab or Enter picks, Ctrl-e closes,
--   Ctrl-n / Ctrl-p move, * Ctrl-Space opens it by hand
--   K        hover docs              gd *     go to definition
--   grr      references              gri      go to implementation
--   grn      rename                  gra      code actions (quick fixes)
--   gO       symbols in this file    Ctrl-s   signature help (insert mode)
--   ]d / [d  next / previous error   * <space>e   show the error in a float
--   * :Format   format now           * :FormatOnSaveToggle
if vim.fn.has('nvim-0.11') == 0 then
  return
end

-- Servers ------------------------------------------------------------------

-- Debian names some LLVM tools with a version suffix (clangd-19).
local function find(names)
  for _, name in ipairs(names) do
    if vim.fn.executable(name) == 1 then
      return name
    end
  end
end

local servers = {
  -- Ruff: linting, formatting, import sorting. Fast, and the same rules as
  -- `ruff check` / `ruff format` in the terminal, from pyproject.toml.
  ruff = {
    cmd = { 'ruff', 'server' },
    filetypes = { 'python' },
    root_markers = { 'pyproject.toml', 'ruff.toml', '.ruff.toml', '.git' },
    -- basedpyright gives better hover docs, so ruff leaves hover to it
    on_attach = function(client)
      client.server_capabilities.hoverProvider = false
    end,
  },
  -- basedpyright: completion, go-to-definition, type checking.
  basedpyright = {
    cmd = { 'basedpyright-langserver', '--stdio' },
    filetypes = { 'python' },
    root_markers = { 'pyproject.toml', 'uv.lock', 'setup.py', 'requirements.txt', '.git' },
    settings = {
      basedpyright = {
        -- ruff sorts imports; 'standard' type checking without the very
        -- strict extras basedpyright turns on by default
        disableOrganizeImports = true,
        analysis = { typeCheckingMode = 'standard' },
      },
    },
  },
  -- rust-analyzer, with clippy's lints on save
  rust_analyzer = {
    cmd = { 'rust-analyzer' },
    filetypes = { 'rust' },
    root_markers = { 'Cargo.toml', '.git' },
    settings = {
      ['rust-analyzer'] = { check = { command = 'clippy' } },
    },
  },
  -- clangd: C and C++. Needs compile_commands.json in the project root to
  -- know your include paths and flags; single files work without it.
  clangd = {
    cmd = { find({ 'clangd', 'clangd-19', 'clangd-18' }) or 'clangd', '--background-index',
            '--clang-tidy', '--completion-style=detailed', '--header-insertion=never' },
    filetypes = { 'c', 'cpp', 'objc', 'objcpp', 'cuda' },
    root_markers = { 'compile_commands.json', '.clangd', 'xmake.lua', 'CMakeLists.txt',
                     'meson.build', 'Makefile', '.git' },
  },
}

for name, config in pairs(servers) do
  vim.lsp.config(name, config)
  if vim.fn.executable(config.cmd[1]) == 1 then
    vim.lsp.enable(name)
  end
end

-- Completion ---------------------------------------------------------------

-- Menu opens as you type with the first item highlighted (like VS Code);
-- nothing is inserted until you pick it. 'popup' shows docs beside the menu.
vim.opt.completeopt = { 'menuone', 'noinsert', 'popup', 'fuzzy' }
vim.opt.shortmess:append('c')

-- Tab picks the highlighted item. The local-ai package maps Tab too (to
-- accept its ghost text) and checks the menu first, so this only matters on
-- machines without it.
vim.keymap.set('i', '<Tab>', function()
  return vim.fn.pumvisible() == 1 and '<C-y>' or '<Tab>'
end, { expr = true, desc = 'Pick completion item' })

-- Diagnostics (errors and warnings) ------------------------------------------

vim.diagnostic.config({
  virtual_text = { spacing = 2, prefix = '●' },
  severity_sort = true,
  float = { border = 'rounded', source = true },
  update_in_insert = false,
})
vim.keymap.set('n', '<space>e', vim.diagnostic.open_float, { desc = 'Show error under cursor' })

-- Per-buffer setup when a server attaches ------------------------------------

local format_on_save = true

-- Python has two servers; let ruff format so results match `ruff format`.
local function formatter(client)
  return client.name ~= 'basedpyright'
end

-- Some servers (ruff) announce formatting only after they start, so this is
-- checked when saving rather than when the server attaches.
local function can_format(buf)
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
    if formatter(client) and client:supports_method('textDocument/formatting', buf) then
      return true
    end
  end
  return false
end

local function format(buf)
  vim.lsp.buf.format({ bufnr = buf, timeout_ms = 2000, filter = formatter })
end

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('ide', { clear = true }),
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if not client then
      return
    end
    local buf = args.buf
    local function map(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc })
    end

    if client:supports_method('textDocument/completion') then
      vim.lsp.completion.enable(true, client.id, buf, { autotrigger = true })
    end
    map('i', '<C-Space>', vim.lsp.completion.get, 'Open completion menu')
    map('n', 'gd', vim.lsp.buf.definition, 'Go to definition')

    if not vim.b[buf].ide_format_autocmd then
      vim.b[buf].ide_format_autocmd = true
      vim.api.nvim_create_autocmd('BufWritePre', {
        buffer = buf,
        callback = function()
          if format_on_save and can_format(buf) then
            format(buf)
          end
        end,
      })
    end
  end,
})

vim.api.nvim_create_user_command('Format', function()
  format(0)
end, { desc = 'Format this file with its language server' })
vim.api.nvim_create_user_command('FormatOnSaveToggle', function()
  format_on_save = not format_on_save
  vim.notify('Format on save ' .. (format_on_save and 'on' or 'off'))
end, {})
