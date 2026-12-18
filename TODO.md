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

- [ ] **Re-run the fresh-install test.** The first container runs found the
  `~/.local/bin` PATH bug; the fix (`b9f06ec`) passed a simulated run on
  apollo but not the container yet. Run the command under "Fresh-install test"
  in docs/testing.md and look for `FRESH-INSTALL TEST PASSED`.
- [ ] **Decide: does `./install.sh base` run on paperweight machines?** If yes,
  paperweight-os and `packages/apt-base.txt` both install some of the same
  tools (harmless, apt skips what is there). Then write the answer into the
  README (how this repo and paperweight-os fit together) and docs/packages.md.
