#!/usr/bin/env bash
# Google Chrome (stable) from Google's official repo, baked into the image.
# Native, so WebHID (e.g. Fractal Adjust, see 70-fractal-adjust.rules) and the
# 1Password browser integration work without Flatpak sandbox workarounds.
#
# Atomic-specific handling (same as 25-1password.sh):
#  - /opt is a symlink to /var/opt, and /var is not updated by image
#    upgrades. Chrome is therefore moved to /usr/lib/google and linked back
#    to /opt/google at boot via tmpfiles.d.
#  - Chrome's package adds its own repo file and a daily cron job that
#    re-adds it. Both are removed: updates come with the image.
#  - SELinux: Fedora's policy has Chrome-specific labels for /opt/google
#    (bin_t, chrome_sandbox_exec_t for the setuid sandbox, textrel_shlib_t).
#    An equivalence rule makes /usr/lib/google get the same labels. The rule
#    lives in the policy store under /etc/selinux, so it ships with the image.
set -euxo pipefail

# Package signing key (Fedora 45 enforces RPM signatures)
rpmkeys --import https://dl.google.com/linux/linux_signing_key.pub

cat > /etc/yum.repos.d/google-chrome.repo <<'EOF'
[google-chrome]
name=google-chrome
baseurl=https://dl.google.com/linux/chrome/rpm/stable/$basearch
enabled=1
gpgcheck=1
gpgkey=https://dl.google.com/linux/linux_signing_key.pub
EOF

# /opt -> /var/opt only exists at runtime; give the RPM somewhere to write
mkdir -p /var/opt

dnf5 -y install google-chrome-stable

# Move out of /var into the immutable image, keep the old path working
mv /var/opt/google /usr/lib/google
rmdir /var/opt || true

# rpm no longer owns the moved files; tag them so rechunking (see the build
# workflow) puts them in their own layer and not the catch-all layer
find /usr/lib/google ! -type l -exec setfattr -n user.component -v google-chrome {} +

cat > /usr/lib/tmpfiles.d/google-chrome.conf <<'EOF'
d /var/opt 0755 root root -
L /opt/google - - - - /usr/lib/google
EOF

# Label /usr/lib/google like /opt/google (-N: no policy reload, nothing is
# loaded while building)
semanage fcontext -N -a -e /opt/google /usr/lib/google
matchpathcon /usr/lib/google/chrome/chrome | grep -q ':bin_t:'
matchpathcon /usr/lib/google/chrome/chrome-sandbox | grep -q ':chrome_sandbox_exec_t:'

# Sanity checks: launcher exists, sandbox helper kept its setuid bit
test -x /usr/lib/google/chrome/google-chrome
stat -c '%A %U' /usr/lib/google/chrome/chrome-sandbox | grep -q '^-..s..x..x root$'
# /usr/bin launcher points into /opt/google (resolves once tmpfiles ran)
[[ "$(readlink /usr/bin/google-chrome-stable)" == /opt/google/chrome/* ]]

# No repo, and no cron job (plus its settings file) that would re-add it
rm -f /etc/yum.repos.d/google-chrome.repo /etc/cron.daily/google-chrome \
    /etc/default/google-chrome
# Fails the build if Google's install script ever adds a repo under another name
if grep -rlF dl.google.com /etc/yum.repos.d; then
    echo "Google repo file left behind (see above)" >&2
    exit 1
fi
