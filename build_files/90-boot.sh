#!/usr/bin/env bash
# Boot polish: sharp, centred Fedora logo splash and a faster boot.
#  - Plymouth theme "fedora-sharp": a copy of the stock spinner theme with
#    the Fedora logo rendered from the SVG at its final pixel size, drawn 1:1
#    (DeviceScale=1), so it stays sharp on HiDPI screens.
#  - The initramfs is rebuilt so the theme is used at boot. Runs late so the
#    initramfs includes every earlier change.
#  - Boot doesn't wait for network-online (flathub-migrate retries on its own).
#  - grub-boot-success.timer masked: it can never succeed with a read-only
#    /boot and bootupd's static GRUB config.
# The plymouth.use-simpledrm kernel argument comes from
# system_files/usr/lib/bootc/kargs.d/ (applied by bootc).
set -euxo pipefail

# The "f" bubble from fedora-logos (also the update notification icon)
LOGO_SVG=/usr/share/pixmaps/fedora-logo-sprite.svg
# Physical pixels, drawn 1:1: ~360 for 3840x2160, ~240 for 2560x1440
LOGO_HEIGHT=360
# 1 = keep the stock spinner below the logo, 0 = still logo only
KEEP_SPINNER=1

THEMES=/usr/share/plymouth/themes
SRC="${THEMES}/spinner"
DST="${THEMES}/fedora-sharp"
THEME="${DST}/fedora-sharp.plymouth"

test -f "${LOGO_SVG}"

# rsvg-convert is only needed while building
RSVG_INSTALLED=0
if ! rpm -q librsvg2-tools >/dev/null; then
    dnf5 -y install librsvg2-tools
    RSVG_INSTALLED=1
fi

# 1. Copy the stock theme (keeps password prompt images, fonts, spinner frames)
rm -rf "${DST}"
cp -a "${SRC}" "${DST}"
mv "${DST}/spinner.plymouth" "${THEME}"

# 2. Render the logo from the vector at its final size (no upscaling = sharp)
rsvg-convert --keep-aspect-ratio -h "${LOGO_HEIGHT}" "${LOGO_SVG}" -o "${DST}/watermark.png"

# 3. Still-logo variant: drop the spinner frames
if [[ "${KEEP_SPINNER}" != "1" ]]; then
    rm -f "${DST}"/throbber-*.png "${DST}"/animation-*.png
fi

# 4. Theme file: name, image dir, centred logo, spinner below it, never the
#    firmware (vendor) logo as background
sed -i \
    -e '/^Name\[/d' \
    -e 's|^Name=.*|Name=Fedora Sharp|' \
    -e 's|^Description=.*|Description=Centred, vector-rendered Fedora logo|' \
    -e "s|^ImageDir=.*|ImageDir=${DST}|" \
    -e 's|^WatermarkHorizontalAlignment=.*|WatermarkHorizontalAlignment=.5|' \
    -e 's|^WatermarkVerticalAlignment=.*|WatermarkVerticalAlignment=.45|' \
    -e 's|^VerticalAlignment=.*|VerticalAlignment=.75|' \
    -e 's|^UseFirmwareBackground=.*|UseFirmwareBackground=false|' \
    "${THEME}"
# Keys the stock theme may not have: add them to [two-step]
for kv in WatermarkHorizontalAlignment=.5 WatermarkVerticalAlignment=.45 \
          UseFirmwareBackground=false; do
    grep -q "^${kv%%=*}=" "${THEME}" || sed -i "/^\[two-step\]/a ${kv}" "${THEME}"
done

# 5. Make it the default. DeviceScale=1 so the pre-sized logo is drawn 1:1.
DEFAULTS=/usr/share/plymouth/plymouthd.defaults
set_key() {  # set_key KEY VALUE: replace if present, else add under [Daemon]
    if grep -q "^$1=" "${DEFAULTS}"; then
        sed -i "s|^$1=.*|$1=$2|" "${DEFAULTS}"
    else
        sed -i "/^\[Daemon\]/a $1=$2" "${DEFAULTS}"
    fi
}
set_key Theme fedora-sharp
set_key DeviceScale 1
set_key ShowDelay 0

if [[ "${RSVG_INSTALLED}" == 1 ]]; then
    dnf5 -y remove librsvg2-tools
fi

# Sanity checks: theme points at its own images, logo rendered at the set size
grep -qx "ImageDir=${DST}" "${THEME}"
grep -qx 'UseFirmwareBackground=false' "${THEME}"
grep -qx 'Theme=fedora-sharp' "${DEFAULTS}"
PNG_HEIGHT="$(od -An -j20 -N4 -tx1 "${DST}/watermark.png" | tr -d ' \n')"  # IHDR height
(( 16#${PNG_HEIGHT} == LOGO_HEIGHT ))

# 6. Rebuild the initramfs so it contains the new theme (same mode as before)
mapfile -t KERNELS < <(ls /usr/lib/modules)
(( ${#KERNELS[@]} == 1 ))
KVER="${KERNELS[0]}"
INITRAMFS="/usr/lib/modules/${KVER}/initramfs.img"
MODE="$(stat -c '%a' "${INITRAMFS}")"
dracut --no-hostonly --kver "${KVER}" --reproducible --zstd -v --add ostree \
    -f "${INITRAMFS}"
chmod "${MODE}" "${INITRAMFS}"
# (via a file: grep -q on a pipe would SIGPIPE lsinitrd and trip pipefail)
lsinitrd "${INITRAMFS}" > /tmp/initramfs.list
grep -qF "${DST#/}/watermark.png" /tmp/initramfs.list
rm -f /tmp/initramfs.list

# --- Faster boot
systemctl disable NetworkManager-wait-online.service
systemctl --global mask grub-boot-success.timer
