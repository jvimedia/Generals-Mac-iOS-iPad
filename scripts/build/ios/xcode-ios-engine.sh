#!/bin/bash
# Xcode build phases of GeneralsXZH.xcodeproj (repo root): the bridge between Xcode and the CMake engine build.
#
#   xcode-ios-engine.sh build   (aggregate target "Engine")  builds z_generals with the ios-vulkan CMake preset
#   xcode-ios-engine.sh embed   (app target "GeneralsXZH")   puts the engine and its runtime libraries into the .app
#
# The app target compiles only a placeholder main(); "embed" replaces that executable with the real engine and
# copies DXVK (d3d8/d3d9), SDL3, SDL3_image, OpenAL and MoltenVK.framework into Frameworks/. Signing is NOT done
# here: archives are built with CODE_SIGNING_ALLOWED=NO and signed afterwards (IOS-SIGNING.md / SigningAgent).
# No game assets are bundled: without <bundle>/GameData the engine runs from the app's Documents folder, where the
# user puts the files of their own copy of the game (Files app / Finder).
#
# The CMake tree lives outside Xcode's build folders (GX_IOS_WORK, default ~/Library/Caches/GeneralsX-ios), so the
# expensive parts (vcpkg FFmpeg, DXVK, ~500k lines of C++) are built once and then incrementally, even when Xcode
# runs from a fresh scratch copy of the project. Toolchain: scripts/build/ios/setup-mac-toolchain.sh.
set -euo pipefail

MODE="${1:-}"
WORK="${GX_IOS_WORK:-${HOME}/Library/Caches/GeneralsX-ios}"
SRC="${WORK}/src"
BUILD="${SRC}/build/ios-vulkan"
MVK_ROOT="${GX_MOLTENVK_ROOT:-${HOME}/GeneralsX/MoltenVK}/MoltenVK/MoltenVK"
VCPKG="${VCPKG_ROOT:-${HOME}/vcpkg}"
# Keep in sync with the references/fbraz3-dxvk submodule pin (git ls-tree HEAD references/fbraz3-dxvk).
DXVK_REPO="https://github.com/fbraz3/dxvk.git"
DXVK_COMMIT="46a3bc018bcae408d49d3c500e4e536a11f6789a"
TOOL_PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

die() { echo "error: $*" >&2; exit 1; }

# Run a command with a clean environment: Xcode exports SDKROOT, ARCHS, *_DEPLOYMENT_TARGET etc. to build phases,
# and those would leak into vcpkg's host-tool builds (macOS) and DXVK's meson cross build.
clean_env() {
    env -i HOME="${HOME}" USER="${USER:-$(id -un)}" LOGNAME="${LOGNAME:-$(id -un)}" PATH="${TOOL_PATH}" \
        TMPDIR="${TMPDIR:-/tmp}" LANG="en_US.UTF-8" TERM="dumb" \
        VCPKG_ROOT="${VCPKG}" VCPKG_DISABLE_METRICS=1 VULKAN_SDK="${WORK}/vulkan-sdk" "$@"
}

lock() {
    mkdir -p "${WORK}"
    local waited=0
    until mkdir "${WORK}/.lock" 2>/dev/null; do
        local pid
        pid="$(cat "${WORK}/.lock/pid" 2>/dev/null || true)"
        if [[ -n "${pid}" ]] && ! kill -0 "${pid}" 2>/dev/null; then
            echo "note: removing stale lock of pid ${pid}"
            rm -rf "${WORK}/.lock"
            continue
        fi
        (( waited % 60 == 0 )) && echo "note: another engine build is running (pid ${pid:-?}), waiting"
        sleep 5; waited=$((waited + 5))
        (( waited < 7200 )) || die "engine build lock held for 2 h by pid ${pid:-?}"
    done
    echo $$ > "${WORK}/.lock/pid"
    trap 'rm -rf "${WORK}/.lock"' EXIT
}

check_toolchain() {
    local missing=()
    for t in cmake ninja meson glslangValidator pkg-config; do
        PATH="${TOOL_PATH}" command -v "$t" >/dev/null || missing+=("$t")
    done
    [[ -x "${VCPKG}/vcpkg" ]] || missing+=("vcpkg (${VCPKG})")
    [[ -f "${MVK_ROOT}/static/MoltenVK.xcframework/ios-arm64/libMoltenVK.a" ]] || missing+=("MoltenVK (${MVK_ROOT})")
    (( ${#missing[@]} == 0 )) || die "iOS toolchain incomplete on $(hostname -s): ${missing[*]}. Run scripts/build/ios/setup-mac-toolchain.sh on this Mac."
}

build_engine() {
    check_toolchain
    lock
    local repo="${SRCROOT:?SRCROOT not set: run this from the Xcode build phase}"

    echo "==> Syncing sources into ${SRC}"
    mkdir -p "${SRC}"
    # build/ (CMake tree) and the DXVK checkout are excluded, which also protects them from --delete.
    rsync -a --delete \
        --exclude=/build/ --exclude=/references/fbraz3-dxvk/ --exclude=/ios/build/ \
        --exclude=/.outbox/ --exclude=/DerivedData/ --exclude=/uploads/ --exclude=.DS_Store \
        "${repo}/" "${SRC}/"

    local dxvk="${SRC}/references/fbraz3-dxvk"
    if [[ "$(git -C "${dxvk}" rev-parse HEAD 2>/dev/null || true)" != "${DXVK_COMMIT}" ]]; then
        echo "==> Fetching DXVK fork ${DXVK_COMMIT:0:12}"
        rm -rf "${dxvk}"
        clean_env git clone --quiet "${DXVK_REPO}" "${dxvk}"
        clean_env git -C "${dxvk}" checkout --quiet "${DXVK_COMMIT}"
        clean_env git -C "${dxvk}" submodule update --init --recursive --quiet
    fi
    # CMake applies Patches/dxvk-ios.patch only when the tree carries none of it. When the patch file changes, put
    # the checkout back to the pinned commit and apply the new version, so CMake's reverse-check finds it applied.
    local patch="${SRC}/Patches/dxvk-ios.patch" stamp="${WORK}/dxvk-ios.patch.applied"
    local want
    want="$(shasum -a 256 "${patch}" | cut -d' ' -f1)"
    if [[ "$(cat "${stamp}" 2>/dev/null || true)" != "${want}" ]]; then
        echo "==> Applying Patches/dxvk-ios.patch (${want:0:12}) to the DXVK checkout"
        clean_env git -C "${dxvk}" checkout --quiet -- .
        clean_env git -C "${dxvk}" apply "${patch}"
        echo "${want}" > "${stamp}"
    fi

    # The ios-vulkan preset reads Vulkan headers and the static MoltenVK from $VULKAN_SDK; the pinned MoltenVK
    # release (fetch-moltenvk.sh) carries both, so a small stand-in tree replaces the LunarG SDK.
    mkdir -p "${WORK}/vulkan-sdk/lib"
    ln -sfn "${MVK_ROOT}/include" "${WORK}/vulkan-sdk/include"
    ln -sfn "${MVK_ROOT}/static/MoltenVK.xcframework" "${WORK}/vulkan-sdk/lib/MoltenVK.xcframework"

    if [[ ! -f "${BUILD}/build.ninja" ]]; then
        echo "==> Configuring (cmake --preset ios-vulkan; the first run builds FFmpeg & co. with vcpkg)"
        (cd "${SRC}" && clean_env cmake --preset ios-vulkan)
    fi
    echo "==> Building z_generals"
    (cd "${SRC}" && clean_env cmake --build "${BUILD}" --target z_generals)
    [[ -f "${BUILD}/GeneralsMD/GeneralsXZH.app/GeneralsXZH" ]] || die "engine binary missing after the build"
}

embed_engine() {
    local app="${TARGET_BUILD_DIR:?}/${WRAPPER_NAME:?}"
    local exe="${app}/${EXECUTABLE_NAME:?}"
    local engine="${BUILD}/GeneralsMD/GeneralsXZH.app/GeneralsXZH"
    local dxvk_build="${BUILD}/_deps/dxvk-build-macos"
    [[ -f "${engine}" ]] || die "engine not built (${engine}); the Engine target must run first"

    echo "==> Embedding the engine into ${app}"
    cp "${engine}" "${exe}"
    chmod 755 "${exe}"
    # Debug info only (RelWithDebInfo); symbol tables stay, so crash logs still show function names.
    xcrun strip -S "${exe}"
    PATH="${TOOL_PATH}" install_name_tool -add_rpath "@executable_path/Frameworks" "${exe}" 2>/dev/null || true

    local fw="${app}/Frameworks"
    rm -rf "${fw}"
    mkdir -p "${fw}"
    local lib
    for lib in \
        "${dxvk_build}/src/d3d8/libdxvk_d3d8.0.dylib" \
        "${dxvk_build}/src/d3d9/libdxvk_d3d9.0.dylib" \
        "${BUILD}/_deps/sdl3-build/libSDL3.0.dylib" \
        "${BUILD}/_deps/sdl3_image-build/libSDL3_image.0.dylib" \
        "${BUILD}/_deps/openal_soft-build/libopenal.1.24.2.dylib"; do
        [[ -f "${lib}" ]] || die "runtime library not built: ${lib}"
        cp "${lib}" "${fw}/"
    done
    if [[ -f "${BUILD}/libgamespy.dylib" ]]; then
        cp "${BUILD}/libgamespy.dylib" "${fw}/"
    fi
    # openal-soft's install name is libopenal.1.dylib; the embedded file must carry that name.
    mv "${fw}/libopenal.1.24.2.dylib" "${fw}/libopenal.1.dylib"
    # DXVK dlopens @executable_path/Frameworks/MoltenVK.framework/MoltenVK (Patches/dxvk-ios.patch).
    local mvk="${MVK_ROOT}/dynamic/MoltenVK.xcframework/ios-arm64/MoltenVK.framework"
    [[ -d "${mvk}" ]] || die "MoltenVK.framework missing (${mvk}); run scripts/build/ios/fetch-moltenvk.sh"
    cp -R "${mvk}" "${fw}/"

    # Loose icon PNGs next to the asset catalog (SpringBoard on some iOS versions ignores Assets.car icons of
    # sideloaded builds until a reboot).
    local icon="${SRCROOT}/ios/Stub/Assets.xcassets/AppIcon.appiconset/icon.png"
    if [[ -f "${icon}" ]]; then
        sips -z 120 120 "${icon}" --out "${app}/AppIcon60x60@2x.png" >/dev/null
        sips -z 152 152 "${icon}" --out "${app}/AppIcon76x76@2x.png" >/dev/null
        sips -z 167 167 "${icon}" --out "${app}/AppIcon83.5x83.5@2x.png" >/dev/null
    fi
    echo "    $(du -sh "${app}" | cut -f1) app bundle: $(ls "${fw}" | tr '\n' ' ')"
}

case "${MODE}" in
    build) build_engine ;;
    embed) embed_engine ;;
    *) die "usage: $0 build|embed (run from the Xcode build phases)" ;;
esac
