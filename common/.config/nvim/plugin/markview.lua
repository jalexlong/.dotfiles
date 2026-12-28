-- Rendered Markdown in the buffer: headings, tables, checkboxes, code blocks.
-- https://github.com/OXY2DEV/markview.nvim
--
-- First third-party plugin in this config. It comes in through vim.pack,
-- Neovim's built-in plugin manager (0.12+), so there is still no plugin
-- manager to install. vim.pack clones the repo into
-- ~/.local/share/nvim/site/pack/core/opt/ on first start, and records the
-- commit in ~/.config/nvim/nvim-pack-lock.json.
--
-- It needs the markdown and markdown_inline Treesitter parsers, which
-- Neovim ships with, so nvim-treesitter is not needed.
--
--   :Markview            toggle rendering everywhere
--   :Markview toggle     toggle it for this buffer only
--   :Markview splitToggle  raw text left, rendered preview right
--   :lua vim.pack.update()  update plugins (shows a diff; :w to accept)
if vim.fn.has('nvim-0.12') == 0 then
  return
end

vim.pack.add({ 'https://github.com/OXY2DEV/markview.nvim' })
