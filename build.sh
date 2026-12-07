#!/bin/bash
# Build the nested-capable Hyprland stack used by the Omarchy Real launcher app.
set -euo pipefail

HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PREFIX=${OMARCHY_REAL_PREFIX:-$HOME/.local/share/omarchy-real}
WORK=${OMARCHY_REAL_BUILD_DIR:-$(mktemp -d /tmp/omarchy-real-nested.XXXXXX)}

# Pinned in omarchy-android's manifest/components.lock. aquamarine.patch and
# hyprland.patch are omarchy-android's own format-patches (they add new files);
# omarchy.patch is a plain git diff. All apply to exactly these commits.
AQ_REV=a79fb21b2e2a82dd061a6d071802bcf38bd5c383
HL_REV=5c9377c15f85c50648f35ca5a213754f95b93ca0
OM_REV=158e8cfb3a03f7b390e4213eaf15edcea0dfaa98

# Ninja ignores MAKEFLAGS, so the job count is passed to it explicitly. Each
# Hyprland compile job can take over 1 GB of RAM.
JOBS=${OMARCHY_REAL_JOBS:-4}

echo "Installing build dependencies"
pacman -S --needed --noconfirm base-devel cmake ninja git hyprland jq socat foot util-linux \
  vulkan-headers hyprwayland-scanner hyprland-protocols glaze quickshell xdg-terminal-exec

mkdir -p "$PREFIX" "$WORK"

echo "Building patched Aquamarine at $AQ_REV"
git clone --filter=blob:none https://github.com/hyprwm/aquamarine.git "$WORK/aquamarine"
git -C "$WORK/aquamarine" checkout --detach "$AQ_REV"
git -C "$WORK/aquamarine" apply "$HERE/patches/aquamarine.patch"

echo "Building patched Hyprland at $HL_REV"
git clone --filter=blob:none https://github.com/hyprwm/Hyprland.git "$WORK/hyprland"
git -C "$WORK/hyprland" checkout --detach "$HL_REV"
git -C "$WORK/hyprland" submodule update --init --recursive
git -C "$WORK/hyprland" apply "$HERE/patches/hyprland.patch"

cmake -S "$WORK/aquamarine" -B "$WORK/aquamarine/build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX"
ninja -j"$JOBS" -C "$WORK/aquamarine/build" install

# Build Hyprland against the patched Aquamarine just installed, not the
# system one that the hyprland package pulls in.
export PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
export CMAKE_PREFIX_PATH="$PREFIX${CMAKE_PREFIX_PATH:+:$CMAKE_PREFIX_PATH}"
cmake -S "$WORK/hyprland" -B "$WORK/hyprland/build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX"
ninja -j"$JOBS" -C "$WORK/hyprland/build" install

if [ ! -d "$PREFIX/share/omarchy" ]; then
  echo "Installing Omarchy shell source at $OM_REV"
  git clone --filter=blob:none https://github.com/basecamp/omarchy.git "$PREFIX/share/omarchy"
  git -C "$PREFIX/share/omarchy" checkout --detach "$OM_REV"
  git -C "$PREFIX/share/omarchy" apply "$HERE/patches/omarchy.patch"
else
  echo "Keeping existing $PREFIX/share/omarchy"
fi

echo
echo "Done. Binaries and libraries are in $PREFIX."
echo "Open the Omarchy Real app and tap 'install / refresh default scripts',"
echo "then use its launch button. Source tree kept in $WORK."
