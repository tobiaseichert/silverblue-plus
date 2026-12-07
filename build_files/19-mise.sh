#!/usr/bin/env bash
# mise (polyglot tool version manager) from its official signed repo; not
# packaged by Fedora. Developer tools (Go, Helm, kind, kubectl, ...) are
# installed per user with `mise use -g <tool>` into ~/.local/share/mise, so
# their versions can follow projects and clusters instead of the image.
# The repo is removed afterwards: mise updates come with the image (the RPM
# build also disables `mise self-update`).
set -euxo pipefail

# Package signing key (Fedora 45 enforces RPM signatures)
rpmkeys --import https://mise.jdx.dev/gpg-key.pub

cat > /etc/yum.repos.d/mise.repo <<'REPO'
[mise]
name=mise
baseurl=https://mise.jdx.dev/rpm
enabled=1
gpgcheck=1
gpgkey=https://mise.jdx.dev/gpg-key.pub
REPO

dnf5 -y install mise
mise --version

rm -f /etc/yum.repos.d/mise.repo
