-- Neovim sources plugin/*.lua on its own, so stowing the local-ai package is
-- all it takes to turn this on, and machines without it carry no trace.
-- See lua/local_complete.lua for keys and commands.
require('local_complete').setup()
