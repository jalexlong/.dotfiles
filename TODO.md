# TODO

- [ ] **Pop!_OS laptop: unfold before the next `./install.sh popos`.**
  Since `0bd0efa`, stow runs with `--no-folding` (except `cosmic`). The laptop
  was stowed the old way, so `~/.local`, `~/.ssh` and others are links into
  this repo with local data inside, and a plain re-install will hit conflicts.
  Follow "Unfolding a machine stowed before `--no-folding`" under
  Troubleshooting in docs/stow.md, with `PKGS="common kitty"`. Afterwards, check
  that COSMIC settings still show up in `git diff` (change a COSMIC Terminal
  setting and look). Mark the laptop unfolded in docs/history.md, then
  delete this item.

