# todo-done

## 2026-12-23

- [x] Install the iOS build toolchain on the MacBook over SSH (user: "Yes, run it over SSH"). DONE: Homebrew ninja/meson/glslang/automake, vcpkg (~/vcpkg), MoltenVK v1.4.1 (~/GeneralsX/MoltenVK). Side effect: Homebrew also upgraded dependents (libtool, hamlib, gpredict, php 8.5.3 → 8.6 and their libraries).
- [x] Delete Xcode DeviceSupport folders on the MacBook (user chose "DeviceSupport only"). DONE: iOS 27.2.1 + watchOS 26.5 symbol caches, 9.1 GB; free 64 → 73 GiB. Script `SSH space/workdir/mac-devicesupport-clean.sh`.
- [x] Delete Xcode DerivedData on the MacBook (user: "Kill the derived data"). DONE: 81 entries / 14.3 GB removed, 4 live bridge entries kept; free 5.1 → 16 GiB. Script `SSH space/workdir/mac-deriveddata-clean.sh`, logbook `SSH space/logbook/summaries/2026-12-23-macbook-deriveddata-clean.md`.
