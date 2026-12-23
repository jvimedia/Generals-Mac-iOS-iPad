# todo

- [ ] **Signed `.xcarchive` of the iOS app (de.jvim.generalszh, team UW3RU82G9M)**, requested 2026-12-23. First build of this app, — ⚠️ still blocked (re-checked 2026-12-23): MacBook 14 GB free, ninja/meson/glslang/vcpkg/MoltenVK missing (setup-mac-toolchain.sh not run yet), mini offline; see user-needed.md
  so the deliverable is a signed archive for manual App Store Connect upload (IOS-SIGNING.md §4a "First build of every new app").
  Steps: (1) bundle id/team/version variables in `ios/project.yml` + `ios/Stub/Info.plist`, `BUILD_NUMBER` ledger;
  (2) toolchain on the MacBook (`scripts/build/ios/setup-mac-toolchain.sh`); (3) committed `ios/GeneralsXZH.xcodeproj`
  (the bridge cannot run xcodegen) whose build phase builds the engine with the `ios-vulkan` CMake preset and embeds the
  engine binary, DXVK/SDL3/OpenAL dylibs and MoltenVK.framework; no game assets (they come from the user's own copy via Files);
  (4) archive through the bridge, sign through SigningAgent (`testflight.py`), hand over the signed archive.
  ⚠️ Blocked: the MacBook has only 16 GB free (99 % full) and lacks ninja, meson, glslang, vcpkg, MoltenVK; see user-needed.md.
- [ ] Delete Xcode DeviceSupport folders on the MacBook (user chose "DeviceSupport only", 2026-12-23) to free space for the iOS build.
