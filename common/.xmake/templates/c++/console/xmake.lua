-- Build:  xmake          Run:  xmake run          Debug build:  xmake f -m debug
-- Clean:  xmake clean    Add a library:  add_requires("zlib") at the top,
--                        then add_packages("zlib") inside the target
-- (from ~/.xmake/templates/c++/console in your dotfiles)

add_rules("mode.debug", "mode.release")

-- Rewrites compile_commands.json on every build, so clangd in Neovim knows
-- the project's include paths and flags without any extra step.
add_rules("plugin.compile_commands.autoupdate", {outputdir = "."})

target("${TARGET_NAME}")
    set_kind("binary")
    set_warnings("all", "extra")
    add_files("src/*.cpp")
