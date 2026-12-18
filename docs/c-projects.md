# C projects with xmake

[xmake](https://xmake.io) is a build tool for C and C++ that works like cargo
or uv: one tool to create, build, run and pull in libraries. It also writes
`compile_commands.json`, which clangd needs.

```bash
xmake create -l c hello      # -l c++ for C++
cd hello
xmake                        # build
xmake run                    # run
xmake f -m debug && xmake    # debug build
```

`common/.xmake/templates/{c,c++}/console` replaces xmake's built-in `console`
template, because xmake looks in `~/.xmake/templates` before its own. So the
command above needs no `-t` flag and every new project gets:

- `add_rules("plugin.compile_commands.autoupdate", {outputdir = "."})`, which
  rewrites `compile_commands.json` on every build, so clangd in Neovim always
  matches the project's flags
- `set_warnings("all", "extra")` (`-Wall -Wextra`)
- a short cheat sheet of commands at the top of `xmake.lua`
- a `.gitignore` for `build/`, `.xmake/` and `compile_commands.json`

Using a library, for example zlib:

```lua
add_requires("zlib")          -- top of xmake.lua

target("hello")
    add_packages("zlib")      -- inside the target
```

To use xmake's built-in template for one project, temporarily rename
`~/.dotfiles/common/.xmake/templates/c/console`.

`./install.sh popos` installs xmake ([Packages](packages.md)). On Pop!_OS
24.04, apt's xmake is 2.8.7 and the regular 3.x Linux build needs a newer glibc
than 24.04 has, so it uses the portable `xmake-bundle-*.cosmocc` build from the
[releases page](https://github.com/xmake-io/xmake/releases) as
`~/.local/bin/xmake`.
