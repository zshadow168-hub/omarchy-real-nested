# Nested-capable Hyprland for Omarchy Real

The [Omarchy Real app](https://github.com/SimonSchubert/omarchy-widgets/pull/604)
writes its own `session.sh`, `screensaver.sh` and `hyprland.lua` into
`~/.local/share/omarchy-real/`. It needs a Hyprland build that can present a
nested Wayland surface into the launcher's compositor.

Arch's packaged `hyprland` does **not** work for this: under omalauncher/proot
it aborts before creating a socket with `CBackend::create() failed`, because
its Aquamarine backend needs a DRM/KMS output and the launcher's parent
surface is shared-memory only. This repository carries the small patches used
to make the nested backend work, pinned to the upstream revisions recorded in
[`omarchy-android`](https://github.com/BlackFireAlex/omarchy-android)'s
`manifest/components.lock`.

## Install

On the phone, inside Arch Linux ARM:

```sh
pacman -S --needed --noconfirm base-devel cmake ninja git hyprland jq socat foot util-linux \
  vulkan-headers hyprwayland-scanner hyprland-protocols glaze quickshell xdg-terminal-exec
# The screensaver effect needs ttfx; on aarch64 the stock AUR package is
# x86_64-only, so use hypa-ttfx-bin (see "ttfx under proot" below).
git clone https://github.com/zshadow168-hub/omarchy-real-nested.git
cd omarchy-real-nested
./build.sh
```

`build.sh` installs into `$HOME/.local/share/omarchy-real` by default. Set
`OMARCHY_REAL_PREFIX` to install somewhere else; export the same value in the
shell before tapping the app's launch button so its scripts find the build.

What it does, exactly:

| Step | Pin |
| --- | --- |
| `git clone https://github.com/hyprwm/aquamarine.git` | `a79fb21b2e2a82dd061a6d071802bcf38bd5c383` |
| `patches/aquamarine.patch` | omarchy-android's `0001-wayland-carry-proven-Android-KGSL-buffer-pipeline.patch`: shared-memory presentation, nested configure handling, surfaceless EGL |
| `git clone https://github.com/hyprwm/Hyprland.git` (+ submodules) | `5c9377c15f85c50648f35ca5a213754f95b93ca0` |
| `patches/hyprland.patch` | omarchy-android's `0001-render-carry-proven-Android-KGSL-presentation-path.patch`: surfaceless EGL init and Android SHM presentation path |
| `cmake -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX"` + `ninja install` | for both components |
| `git clone https://github.com/basecamp/omarchy.git` | `158e8cfb3a03f7b390e4213eaf15edcea0dfaa98` |
| `patches/omarchy.patch` | proot-safe shell/runtime behaviour |

`aquamarine.patch` and `hyprland.patch` are omarchy-android's patches copied
unchanged (`git format-patch` output, which also adds new files such as
Aquamarine's `OutputTiming` and SHM/DMA-heap allocators); `omarchy.patch` is a
plain `git diff`. All apply with `git apply` to the commits above, so you can
read or verify each change before building. Build logs and the source tree stay
in a temporary directory printed at the end of `build.sh`; set
`OMARCHY_REAL_BUILD_DIR` to keep it somewhere specific. `OMARCHY_REAL_JOBS`
(default 4) sets Ninja's parallel jobs; each Hyprland compile job can take over
1 GB of RAM, so use 2 on a phone with little free memory.

### ttfx under proot

omalauncher's Linux runs as root, which `yay`/`makepkg` refuse, and proot has
no SysV IPC, so `fakeroot` cannot start. Fetch and build as an unprivileged
user, then package as root (proot's root is already fake):

```sh
su alarm -c 'cd /tmp && git clone https://aur.archlinux.org/hypa-ttfx-bin.git && cd hypa-ttfx-bin && makepkg'
cd /tmp/hypa-ttfx-bin && FAKEROOTKEY=proot makepkg -F && pacman -U ./*.pkg.tar.*
```

The first `makepkg` verifies the checksums and runs `build()`, then stops at
the fakeroot step; `-F` runs only `package()` and writes the archive.

After building, open the app and tap **install / refresh default scripts**. It
writes the exact scripts and config you can read in the pull request, then tap
**launch / restart Omarchy**.

## Verify

```sh
sig=$(ls /run/user/0/hypr | head -1)
HYPRLAND_INSTANCE_SIGNATURE=$sig "$HOME/.local/share/omarchy-real/bin/hyprctl" monitors -j
HYPRLAND_INSTANCE_SIGNATURE=$sig "$HOME/.local/share/omarchy-real/bin/hyprctl" configerrors
```

You should see one `WAYLAND-*` monitor matching the launcher window, scale 1,
and no config errors. The app's status row turns green only while its recorded
PID is alive and the recorded Wayland socket exists.

## Licences

The patches are modifications of upstream projects and keep their upstream
licences (BSD-3-Clause for Aquamarine and Hyprland, MIT for Omarchy). The build
script and this README are MIT.
