# shellcheck shell=sh
# mise shims on PATH for login shells (bash; zsh via Fedora's /etc/zprofile),
# so tools installed with `mise use -g` also reach apps started from GNOME.
# Shims pick the version from the nearest mise.toml at run time.
if command -v mise >/dev/null 2>&1 && [ "$(id -u)" -ne 0 ]; then
    PATH="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims:$PATH"
    export PATH
fi
