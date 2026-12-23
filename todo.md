# todo

- [ ] **Signed `.xcarchive` of the iOS app (de.jvim.generalszh, team UW3RU82G9M)**, requested 2026-12-23. First build of this app, — ⚠️ archive built (build 10, `build/GeneralsXZH.xcarchive.zip`), engine + app compile on the MacBook; signing job 998edfc1 was not approved in Telegram, so no signed copy yet; see user-needed.md
  so the deliverable is a signed archive for manual App Store Connect upload (IOS-SIGNING.md §4a "First build of every new app").
  Steps: (1) bundle id/team/version variables in `ios/project.yml` + `ios/Stub/Info.plist`, `BUILD_NUMBER` ledger;
  (2) toolchain on the MacBook (`scripts/build/ios/setup-mac-toolchain.sh`); (3) committed `ios/GeneralsXZH.xcodeproj`
  (the bridge cannot run xcodegen) whose build phase builds the engine with the `ios-vulkan` CMake preset and embeds the
  engine binary, DXVK/SDL3/OpenAL dylibs and MoltenVK.framework; no game assets (they come from the user's own copy via Files);
  (4) archive through the bridge, sign through SigningAgent (`testflight.py`), hand over the signed archive.
  Progress 2026-12-23: disk freed (DerivedData + DeviceSupport), toolchain installed over SSH, root `GeneralsXZH.xcodeproj` +
  `scripts/build/ios/xcode-ios-engine.sh`, DXVK libc++ fix in `Patches/dxvk-ios.patch`; TestFlight upload stopped (no App Store record, as intended).
