# Prefer Wayland for GTK and Qt apps, falling back to X11.
#
# Linux only. On macOS Qt has neither platform plugin, only cocoa, so with
# QT_QPA_PLATFORM='wayland;xcb' a Qt app started from a terminal finds no
# usable plugin and refuses to start.
case "$(uname -s)" in
    Linux)
        export GDK_BACKEND=wayland,x11
        export QT_QPA_PLATFORM='wayland;xcb'
        ;;
esac
