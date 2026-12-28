#!/usr/bin/env bash
# Gaming: Steam (RPM Fusion), Gamescope, MangoHud. No Steam Gaming Mode.
set -euxo pipefail

dnf5 -y install \
    steam \
    steam-devices \
    gamescope \
    mangohud \
    mangohud.i686

# Keep the RPM launcher intact and route desktop, URL and CLI launches through
# the same private /tmp setup. Catch changes to RPM Fusion's layout at build time.
test "$(readlink -f /usr/bin/steam)" = /usr/lib/steam/bin_steam.sh
test -x /usr/lib/steam/bin_steam.sh
chmod 0755 /usr/libexec/steam-private-tmp
ln -sfn /usr/libexec/steam-private-tmp /usr/bin/steam

# Distrobox: run other distros in containers, export their apps
dnf5 -y install distrobox
