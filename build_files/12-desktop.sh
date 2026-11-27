#!/usr/bin/env bash
# Desktop apps and runtime dependencies.
set -euxo pipefail

# GNOME Tweaks: fonts, titlebar buttons, legacy app theme, startup apps.
# Not on Flathub, so it has to be in the image.
# PyGObject provides the file and logind event watches for gdm-display-sync.
dnf5 -y install gnome-tweaks python3-gobject-base

# Resources is installed from Flathub by flathub-migrate.
if rpm -q gnome-system-monitor >/dev/null; then
    dnf5 -y remove --no-autoremove gnome-system-monitor
fi
