# TODO

- [ ] **Pop!_OS laptop: unfold before the next `./install.sh popos`.**
  Since `0bd0efa`, stow runs with `--no-folding` (except `cosmic`). The laptop
  was stowed the old way, so `~/.local`, `~/.ssh` and others are links into
  this repo with local data inside, and a plain re-install will hit conflicts.
  Follow "Unfolding a machine stowed before `--no-folding`" under
  Troubleshooting in README.md, with `PKGS="common kitty"`. Afterwards, check
  that COSMIC settings still show up in `git diff` (change a COSMIC Terminal
  setting and look). Then delete this item.

- [ ] **apollo (desktop): unfold too, before its next `./install.sh popos`.**
  Same problem as the laptop: checked 2026-12-17, apollo still has folded
  directory links into this repo outside `cosmic`: `~/.profile.d`,
  `~/.config/tmux`, `~/.config/kitty`, `~/.ssh/config.d`, `~/.xmake/templates`,
  `~/.config/nvim/lua` (from `local-ai`) and `~/.local/share/backgrounds`.
  Anything a program writes in them lands in the repo. Follow the same README
  section with `PKGS="common kitty local-ai"`. To list what is still folded:
  `find ~ -maxdepth 3 -type l -lname '*.dotfiles*' -xtype d`. Then delete
  this item.
