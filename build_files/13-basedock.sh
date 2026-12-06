#!/usr/bin/env bash
# baseDOCK (https://github.com/tobiaseichert/basedock): GNOME Shell dock
# extension, installed system-wide from its GitHub release. Enabled by
# default via zz0-silverblue-plus.gschema.override.
set -euxo pipefail

UUID=basedock@basedock
VERSION="${BASEDOCK_VERSION:-latest}"
REPO=https://github.com/tobiaseichert/basedock/releases
if [ "${VERSION}" = latest ]; then
    URL="${REPO}/latest/download/${UUID}.shell-extension.zip"
else
    URL="${REPO}/download/${VERSION}/${UUID}.shell-extension.zip"
fi

EXT="/usr/share/gnome-shell/extensions/${UUID}"
curl -fsSL --retry 3 -o /tmp/basedock.zip "${URL}"
install -d "${EXT}"
unzip -q /tmp/basedock.zip -d "${EXT}"
rm /tmp/basedock.zip

# The release ships the schema source only; compile it in place, like
# `gnome-extensions install` does
glib-compile-schemas --strict "${EXT}/schemas"

grep -q "\"uuid\": *\"${UUID}\"" "${EXT}/metadata.json"
test -f "${EXT}/extension.js"
find "${EXT}" -type d -exec chmod 0755 {} +
find "${EXT}" -type f -exec chmod 0644 {} +
