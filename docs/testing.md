# Testing

CI runs the same checks on every push (`.github/workflows/shellcheck.yml`), against a **pinned** shellcheck rather than `apt install shellcheck`, so a GitHub runner-image bump cannot silently change what is enforced. The version and its SHA256 live in the workflow's `env:` block; bumping is a deliberate commit that changes both together.

The tarball is checksum-verified before it is extracted — the step downloads and then executes a binary, so an unverified download would be arbitrary code execution in CI.

apt on Ubuntu 24.04 ships shellcheck 0.9.0, well behind the pinned 0.12.0 (0.12 added checks such as SC2337 that older versions miss), so a local `apt install shellcheck` can pass code that CI rejects. `./install.sh popos` installs the exact pinned version into `~/.local/bin` ([Packages](packages.md)); on macOS the Brewfile installs the matching version.

To run the checks locally:

```bash
cd "$HOME/.dotfiles"

bash -n install.sh scripts/*.sh                                    # syntax only
shellcheck -x -S style install.sh scripts/*.sh                     # installer
shellcheck -s bash -S style common/.bash_aliases common/.bash_functions
shellcheck -s sh   -S style common/.profile.d/*.sh                 # must stay POSIX

# ~/.local/bin, picked by shebang because the directory is mixed
shellcheck -x -S style $(grep -rlE '^#!.*\bbash\b' common/.local/bin)
python3 -m py_compile $(grep -rlE '^#!.*python' common/.local/bin)
```

The last two are selected by shebang rather than by globbing the directory:
shellcheck errors out on a file it cannot read rather than skipping it, and
`common/.local/bin` holds both bash and Python. `py_compile` only catches
syntax errors, but these run under tmux's `run-shell`, where a broken script
is a key that silently does nothing rather than an error you would see.

`bash -n` alone is not enough, which is why shellcheck is there: it checks syntax only, so it passes code that parses but does the wrong thing, such as `ls --color=always` breaking pipes ([the bug that proved it](history.md#only-the-first-local-aliases-file-loaded)).

The two `-s` flags are not interchangeable. `common/.bash_aliases` and `common/.bash_functions` are bash. `common/.profile.d/*.sh` is sourced by `~/.profile`, which runs under `/bin/sh` on login, so those files must stay POSIX — checking them as bash would let a bashism through.

## Fresh-install test

Lint cannot show whether `./install.sh` works on a new machine, so
`scripts/test-fresh-install.sh` runs it in a throwaway Ubuntu container
(Docker needs root, or membership in the `docker` group):

```bash
sudo docker run --rm -v "$HOME/.dotfiles:/src:ro" ubuntu:24.04 \
    bash /src/scripts/test-fresh-install.sh
```

The container starts with only sudo and git. The test runs `base`, then
`popos`, then `popos` again, which must install nothing, then `--upgrade`, and
checks that every tool is on PATH. It prints `FRESH-INSTALL TEST PASSED` and
exits 0, or names what failed. Add install.sh options at the end to test them,
for example `--no-recommends`. The repo is mounted read-only and copied in, so
the test never changes it.

It takes a while: the `popos` apt step downloads about 400 MB on a bare image,
and GitHub release downloads can be slow. The script refuses to run outside a
container, because it creates a user and changes apt settings.

Run it after a change to `install.sh`, `scripts/` or `packages/`. Its first runs
found three bugs that apollo could not show, because apollo already had
everything: the installer could not see its own installs in `~/.local/bin` (not
on PATH until the next login), it re-read apt's lists on every run (container
images store them compressed), and a partial download was not retried.
