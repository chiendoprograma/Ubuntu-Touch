# Ubuntu Touch port for Asus Zenfone 3 (ZE552KL / ZE520KL)

Work in progress. Codename: `zenfone3` (device tree), model `ASUS_Z012D`. SoC: Snapdragon 625 (msm8953), stock kernel 3.18. Halium 9.0 on top of the LineageOS 16.0 device tree.

## Status (December 2026)

| Stage | State |
|---|---|
| `halium-boot.img` builds | yes |
| `system.img` builds (device-specific, system-as-root) | yes |
| Halium initramfs boots, mounts rootfs + Android image | yes |
| Ubuntu Touch 16.04 userspace starts | yes |
| USB networking (RNDIS) + SSH as `phablet` | yes (`10.15.19.82`) |
| Android container (LXC `android`) stays up | **no** |
| Display / Unity8 / Mir | **no** (screen stays on the ASUS logo) |
| Wi-Fi, modem, audio, camera, sensors | untested |

The Zenfone 3 has no Treble (`ro.treble.enabled=false`) and no separate `vendor` partition, so the generic Halium GSI cannot be used. This port builds its own `system.img` from the LineageOS 16.0 device tree.

**Current blocker:** the Android 9 `init` inside the LXC container restarts in a loop. See [PROGRESS.md](PROGRESS.md) for the evidence, what was ruled out and what to try next.

## What is in this repository

| Path | What it is |
|---|---|
| `PROGRESS.md` | Detailed notes: findings, ruled-out causes, how to reproduce the tests |
| `manifests/zenfone3.xml` | `repo` local manifest (device tree, kernel, devicesettings, vendor blobs) |
| `manifests/pinned-manifest.xml` | Full tree pinned to exact commits (use this to reproduce the build if branches move) |
| `patches/device-zenfone3-halium.patch` | Changes to `device/asus/zenfone3` (system-as-root, Halium product, SELinux file contexts, vendor path, extra root folders) |
| `patches/kernel-msm8953-halium.patch` | Halium/Ubuntu Touch options added to `zenfone3-perf_defconfig` (including virtual console, see notes) |
| `halium-z012d.config` | The same kernel options as a mergeable fragment |
| `check-kernel-config.sh` | Checks a kernel `.config` for the options Halium needs |
| `tools/fstab.halium-z012d.qcom` | Draft fstab (not used by the build yet, untested) |
| `tools/backup-z012d.bat`, `tools/backup-z012d.sh` | Back up critical partitions (persist, modemst1/2, fsg, factory, ...) before flashing |
| `tools/phone/prep-android.sh`, `tools/phone/test-android.sh` | Run on the phone over SSH to test the Android container without touching the disk |

Proprietary blobs, partition backups and built images are **not** included.

## Building

Ubuntu 20.04 (WSL2 works), Python 2, ~100 GB free disk, 8 GB+ RAM plus swap.

```
repo init -u https://github.com/Halium/android -b halium-9.0 --depth=1
mkdir -p .repo/local_manifests
cp manifests/zenfone3.xml .repo/local_manifests/
repo sync -c -j4
hybris-patches/apply-patches.sh --mb          # once
git -C device/asus/zenfone3 apply /path/to/patches/device-zenfone3-halium.patch
git -C kernel/asus/msm8953  apply /path/to/patches/kernel-msm8953-halium.patch

source build/envsetup.sh
lunch lineage_zenfone3-userdebug
mka mkbootimg
export USE_HOST_LEX=yes
mka halium-boot
mka e2fsdroid
mka systemimage
```

Install (phone in TWRP with an unencrypted `/data`): `halium-install -p ut16.04 -s <ubuntu-touch-android9-arm64.tar.gz> system.img` (the raw image; convert the sparse output with `simg2img`), then write `halium-boot.img` to the `boot` partition.

## Notes

- `CONFIG_VT=y`, `CONFIG_VT_CONSOLE=y`, `CONFIG_CONSOLE_TRANSLATIONS=y` are required even with `FRAMEBUFFER_CONSOLE` off. Without them `/dev/console` cannot be opened and the initramfs drops to its panic shell (`run-init: opening console: No such device`).
- The legacy `USB_G_ANDROID` gadget works for RNDIS in the initramfs and in Ubuntu Touch (no configfs needed).
- Kernel uses AppArmor as default security (`CONFIG_DEFAULT_SECURITY="apparmor"`).
- Wi-Fi driver library lines (`BOARD_WLAN_DEVICE`, `*_PRIVATE_LIB`) are commented out in `BoardConfig.mk` to get the build through. Android-side Wi-Fi may be affected.
- `PRODUCT_BOOT_JARS` entries for `telephony-ext` and `WfdCommon` were removed.
- The device encrypts `/data` (`forceencrypt=footer`); Halium needs an unencrypted `/data` (format it in TWRP and do not boot LineageOS in between).

## Before flashing anything

Back up `persist`, `modemst1`, `modemst2`, `fsg`, `fsc`, `factory`, `asdf` and `boot` (see `tools/`). These hold IMEI, calibration and device-unique data. Never publish those images.
