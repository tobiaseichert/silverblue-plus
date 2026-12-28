# silverblue-plus

Fedora Silverblue + codecs, gaming, 1Password and sensible defaults. Signed,
rebuilt daily.

Stock **Fedora Silverblue 45** with **RPM Fusion** for full media codecs and
gaming, plus a few defaults that make a fresh install ready to use. Same GNOME
as Silverblue plus a dock, no Steam Gaming Mode.

## What's included

| Area | Content |
|---|---|
| Codecs | full `ffmpeg`, GStreamer libav/bad-freeworld/ugly |
| HW video | `mesa-va-drivers-freeworld` (H.264/HEVC on AMD); skipped for a day if RPM Fusion's build doesn't match Fedora's Mesa yet |
| Gaming | `steam`, `steam-devices`, `gamescope`, `mangohud` (+ i686) |
| Desktop | [baseDOCK](https://github.com/tobiaseichert/basedock) (dock built on GNOME's dash), on by default |
| Apps | 1Password desktop app + `op` CLI (works with the preinstalled Firefox RPM and Chrome), Google Chrome, GNOME Tweaks, Zed (installed on first login) |
| Shell & CLI | `zsh`, `vim`, `btop`, `duf`, `fastfetch`, `glow`, `gum`, `lsb_release`; archives: `lzip`, 7-Zip, `unrar`; `fuse-libs` for AppImages; [`mise`](https://mise.jdx.dev) for per-user dev tools (`mise use -g go helm kind kubectl`) |
| Tools | `distrobox`, `libva-utils`, `vulkan-tools`, `ddcutil` (monitor control via DDC/CI), `nvtop` (GPU monitor), `compsize` (Btrfs on-disk size), Btrfs Assistant, [`sb-plus-edid-override`](#monitor-off-at-boot-amdgpu) (manual fix for a monitor that stays black) |
| Flatpaks | Flathub only; on first boot: Bazaar, Resources, Pika Backup, Flatseal |
| Defaults | automatic OS updates with a notification (never auto-reboots), `ntsync` loaded, monthly Btrfs scrub, Fractal Adjust udev rule (WebHID), GDM uses your display settings, signature policy for this image |
| Replaced | `ffmpeg-free` → full `ffmpeg`; `mesa-va-drivers` → `mesa-va-drivers-freeworld` (when RPM Fusion's build matches Fedora's Mesa); GNOME System Monitor → Resources (Flathub); Fedora's Flatpak remotes and apps → Flathub (on first boot) |
| Removed | GNOME Maps (Fedora's preinstalled Flatpak, on first boot) |

RPM Fusion, 1Password's and Google's repos are only used while the image is built; none
is left on the system. Their packages are updated with each new image.

## Installation

From an existing Fedora Silverblue or Fedora Atomic desktop:

```bash
# Drop layered packages and RPM Fusion release RPMs — the image ships them now
rpm-ostree reset

# 1st rebase: unverified (the signature policy isn't on the system yet)
rpm-ostree rebase ostree-unverified-registry:ghcr.io/tobiaseichert/silverblue-plus:latest
systemctl reboot

# 2nd rebase: switch to the signed transport (the policy now ships in the image)
rpm-ostree rebase ostree-image-signed:docker://ghcr.io/tobiaseichert/silverblue-plus:latest
systemctl reboot
```

### First boot

When GNOME's first-boot setup asks about third-party repositories, choose
**Enable** so Flathub stays switched on.

Two setup steps need the network and run on their own: the
[switch to Flathub](#flathub-only-flatpaks) (once per system) and the
[Zed install](#zed) (once per user). Without network, both retry every minute
until they succeed.

### Tags and rollback

| Tag | Follows |
|---|---|
| `latest` | every new build |
| `45` | every new build for Fedora 45 |
| `45-YYYYMMDD` | one specific build |

The image is checked daily but only published when something actually changed
(Silverblue base, RPM Fusion, 1Password, baseDOCK or this repo), so not every day has a
dated tag. To go back to the previous version: `rpm-ostree rollback`.

### Verifying the signature

Every published image is signed with the key in [`cosign.pub`](cosign.pub):

```bash
cosign verify --key cosign.pub ghcr.io/tobiaseichert/silverblue-plus:latest
```

With the `ostree-image-signed` transport from the second rebase, `rpm-ostree`
checks this signature on every update by itself.

## Updates

OS updates are downloaded and staged in the background (1 hour after boot,
then daily) and installed on the next restart. The system never restarts on
its own. Flatpaks are kept up to date by GNOME Software as usual.

GNOME Software doesn't list OS updates that are already staged, so
`sb-plus-update-notify` shows a notification once per staged update, with a
**Restart** button that opens GNOME's restart dialog.

- Turn it off for good: Settings → Notifications → Silverblue Plus Updates.
- Quiet for a while: Do Not Disturb, or `sb-plus-update-notify mute 3d`
  (`unmute` ends it early, `status` shows the state).

Muting only silences the notification; updates are still installed on restart.

## Details

### Flathub-only Flatpaks

A fresh Silverblue install puts some GNOME apps (Calculator, Calendar, Clocks,
LibreOffice, …) on the system as Flatpaks from Fedora's remote.
`flathub-migrate.service` runs once after the first boot with network:

1. adds and enables Flathub,
2. uninstalls GNOME Maps and moves every other Fedora-remote app to Flathub
   (app data is kept),
3. removes the Fedora runtime and the `fedora` / `fedora-testing` remotes,
4. installs Bazaar (app store, alongside GNOME Software), Resources
   (system monitor with GPU stats), Pika Backup and Flatseal
   (Flatpak permissions) from Flathub,
5. writes `/var/lib/silverblue-plus/flathub-migrate.done` and never runs again.

If single apps fail to install, the others still go ahead; the run is retried
up to 5 times, then the failed apps are listed in the log and the migration
ends. Each app's runtime is downloaded before the Fedora build is removed, and
an app whose Flathub install fails afterwards is retried on the next run. If an
app is not on Flathub (or can't be installed from there), the Fedora build and
remote are kept. Check progress with `journalctl -u flathub-migrate`.

### Start Steam silently at login

In **GNOME Tweaks → Startup Applications**, click **+**, select **Steam (silent)**
and click **Add**. Leave Steam's **Run Steam when my computer starts** off
to avoid launching it twice. Remove **Steam (silent)** in Tweaks to undo.

The option is off by default. You can also launch **Steam (silent)** from
the app grid to start Steam in the background once. The regular **Steam**
launcher still opens the main window.

### Steam temporary files

Steam can leave its Chromium socket behind even when you quit normally.
The socket name (`/tmp/steam_chrome_shmem_uid…_spid…`) includes Steam's
process ID, so stale sockets can pile up in the desktop's `/tmp` across
repeated launches.

To keep those sockets out of the shared directory, `/usr/bin/steam` launches
Steam in a systemd user service with `PrivateTmp=yes`. Steam and its games
share a private `/tmp` and `/var/tmp`. Systemd removes the private files when
the service exits, even if Steam crashes.

The launcher keeps the desktop's Xwayland sockets in `/tmp/.X11-unix`
accessible so Steam and games that use X11 can still display their windows
on Wayland.

If a game needs to exchange files with another app through the desktop's
`/tmp`, quit Steam completely and run `/usr/lib/steam/bin_steam.sh` to launch
without isolation.

### 1Password

Installed from 1Password's official repo, so every image carries the current
release. Browser integration needs a native browser, so Firefox stays the
Fedora RPM. Because `/opt` lives in `/var` on atomic systems, the app is moved
to `/usr/lib/1Password` and linked back to `/opt/1Password` at boot. The
`onepassword` (1500), `onepassword-cli` (1600) and `onepassword-mcp` (1700)
groups have fixed GIDs via `sysusers.d`.

At logout, GNOME normally stops 1Password's helper processes but not the app
itself, which makes it crash. A systemd drop-in for its scope
(`app-com.onepassword.OnePassword-.scope.d`) lets the app quit first, and
`1password-adopt-helpers@.service` moves helpers that started in GNOME's
session manager to a scope of their own. This works however 1Password was
started, including its own start-at-login setting.

### Google Chrome

Installed from Google's official repo, so every image carries the current
stable release (Chrome doesn't update itself on Linux; the daily image does).
Being native, WebHID (e.g. Fractal Adjust) and the 1Password integration work
without Flatpak workarounds. Like 1Password, it is moved to `/usr/lib/google`
and linked back to `/opt/google` at boot. An SELinux equivalence rule
(`semanage fcontext -e /opt/google /usr/lib/google`) keeps Fedora's
Chrome-specific labels, including the confined domain for the setuid sandbox
helper. Google's repo file and the cron job that would re-add it are removed.

### Zed

Zed lives in each user's home directory, so it can't be part of the image.
On a user's first login, `zed-install.service` installs it with Zed's official
script into `~/.local`; from then on Zed updates itself. Removing it with
`zed --uninstall` is respected; it isn't reinstalled. Log:
`journalctl --user -u zed-install`.

### baseDOCK

[baseDOCK](https://github.com/tobiaseichert/basedock) puts GNOME's dash on the
desktop as a resizable dock. Each image carries its latest release, and it is
in GNOME's default list of enabled extensions. If you changed that list before
(e.g. in the Extensions app), your list stays as it is: turn baseDOCK on in the
Extensions app. A copy you installed yourself in
`~/.local/share/gnome-shell/extensions` takes precedence over the image's.

### GDM display settings

After the first GNOME sign-in, GDM uses the last active session's saved
monitor profile on the primary local seat. Changes confirmed in GNOME Settings
apply to the next greeter GDM starts, including after a reboot. The profile
carries fractional scaling and refresh rate for the matching displays.

### Monitor off at boot (amdgpu)

With amdgpu, a monitor that was off at boot sometimes stays black when turned
on later, until suspend/resume. `sb-plus-edid-override` stores the monitor's
EDID and forces its port on from boot. It only runs when you start it, and
changes take effect after the next reboot:

```bash
sudo sb-plus-edid-override apply        # monitor on: finds its port (or: apply DP-2)
sudo sb-plus-edid-override status       # ports and override state
sudo sb-plus-edid-override remove       # undo
```

After moving the monitor to another port, GNOME shows an invisible extra
screen on the old one until you run `apply` again and reboot. Details:
`sb-plus-edid-override --help`.
