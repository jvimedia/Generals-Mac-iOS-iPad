#!/bin/bash
# One-time setup of the iOS build toolchain on a signing/build Mac (run it yourself in
# Terminal on that Mac, not over SSH). It installs only build tools; nothing is signed here.
#
#   cd ~/"Software Projects/Generals-Mac-iOS-iPad" && ./scripts/build/ios/setup-mac-toolchain.sh
#
# What it does:
#   1. stops unless at least 30 GB are free (vcpkg's FFmpeg, DXVK and the engine build
#      need roughly 15-20 GB, and macOS gets unstable when the disk is nearly full)
#   2. brew install ninja meson glslang automake autoconf-archive libtool
#      (glslang compiles DXVK's shaders; automake/autoconf-archive/libtool build vcpkg's gperf host tool)
#   3. full clone of vcpkg into ~/vcpkg (a shallow clone breaks the manifest baseline) + bootstrap
#   4. MoltenVK iOS release (pinned + checksum) into ~/GeneralsX/MoltenVK via fetch-moltenvk.sh;
#      its static xcframework and Vulkan headers stand in for the LunarG Vulkan SDK
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MIN_FREE_GB=30
BREW="$(command -v brew || echo /opt/homebrew/bin/brew)"

free_gb=$(df -g "${HOME}" | awk 'NR==2 {print $4}')
echo "==> Free disk space in ${HOME}: ${free_gb} GB"
if (( free_gb < MIN_FREE_GB )); then
    echo "ERROR: at least ${MIN_FREE_GB} GB free space needed, only ${free_gb} GB available."
    echo "  Free some space first (e.g. Xcode: ~/Library/Developer/Xcode/DerivedData, old simulators,"
    echo "  'xcrun simctl delete unavailable', ~/Library/Developer/Xcode/iOS DeviceSupport), then re-run."
    exit 1
fi

if [[ ! -x "${BREW}" ]]; then
    echo "ERROR: Homebrew not found (expected ${BREW})."
    exit 1
fi

echo "==> Installing build tools with Homebrew"
HOMEBREW_NO_AUTO_UPDATE=1 "${BREW}" install ninja meson glslang automake autoconf-archive libtool

VCPKG_DIR="${HOME}/vcpkg"
if [[ -x "${VCPKG_DIR}/vcpkg" ]]; then
    echo "==> vcpkg already present at ${VCPKG_DIR}"
    if [[ -f "${VCPKG_DIR}/.git/shallow" ]]; then
        echo "    shallow clone detected, fetching full history"
        git -C "${VCPKG_DIR}" fetch --unshallow
    fi
else
    echo "==> Cloning vcpkg (full history) into ${VCPKG_DIR}"
    git clone https://github.com/microsoft/vcpkg "${VCPKG_DIR}"
    "${VCPKG_DIR}/bootstrap-vcpkg.sh" -disableMetrics
fi

echo "==> Fetching MoltenVK for iOS"
"${SCRIPT_DIR}/fetch-moltenvk.sh"

echo
echo "==> Toolchain check"
for t in cmake ninja meson glslangValidator automake pkg-config xcodegen; do
    printf '    %-17s %s\n' "$t" "$(PATH="$(dirname "${BREW}"):${PATH}" command -v "$t" || echo MISSING)"
done
printf '    %-17s %s\n' vcpkg "$([[ -x "${VCPKG_DIR}/vcpkg" ]] && echo "${VCPKG_DIR}/vcpkg" || echo MISSING)"
MVK="${HOME}/GeneralsX/MoltenVK/MoltenVK/MoltenVK"
printf '    %-17s %s\n' MoltenVK "$([[ -d "${MVK}/static/MoltenVK.xcframework" ]] && echo "${MVK}" || echo MISSING)"
echo "    free space now: $(df -g "${HOME}" | awk 'NR==2 {print $4}') GB"
echo
echo "Done. Tell the bot in Telegram that the Mac toolchain is set up."
