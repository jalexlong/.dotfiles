# Rust/Cargo environment

# Debian/Pop!_OS rustup from apt may not create ~/.cargo/env.
# Add Cargo's user binary directory to PATH when present.

export CARGO_HOME="${CARGO_HOME:-$HOME/.cargo}"
export RUSTUP_HOME="${RUSTUP_HOME:-$HOME/.rustup}"

if [ -d "$HOME/.cargo/bin" ]; then
    case ":$PATH:" in
        *":$CARGO_HOME/bin:"*) ;;
        *) export PATH="$CARGO_HOME/bin:$PATH" ;;
    esac
fi

# macOS: Homebrew's rustup is keg-only (not linked into /opt/homebrew/bin).
# Its bin dir holds rustup plus the cargo/rustc/rustfmt proxies.
if [ -d /opt/homebrew/opt/rustup/bin ]; then
    case ":$PATH:" in
        *":/opt/homebrew/opt/rustup/bin:"*) ;;
        *) export PATH="/opt/homebrew/opt/rustup/bin:$PATH" ;;
    esac
fi
