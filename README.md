# Ubuntu Touch port for Asus Zenfone 3 (ZE552KL / ZE520KL)

Work in progress. Codename: `zenfone3` (device tree), model `ASUS_Z012D`. SoC: Snapdragon 625 (msm8953), kernel 3.18.

## Status

- `halium-boot.img` builds (Halium 9.0).
- `system.img` builds (device-specific, system-as-root).
- **Not booted on a device yet.** Nothing here is confirmed working.

The Zenfone 3 has no Treble (`ro.treble.enabled=false`) and no separate `vendor` partition,
so the generic Halium GSI cannot be used. This port builds its own `system.img`
from the LineageOS 16.0 device tree.

## What is in this repository

| Path | What it is |
|---|---|
| `manifests/zenfone3.xml` | `repo` local manifest (device tree, kernel, devicesettings, vendor blobs) |
| `patches/device-zenfone3-halium.patch` | Changes to `device/asus/zenfone3` (system-as-root, Halium product, SELinux file contexts, vendor path) |
| `patches/kernel-msm8953-halium.patch` | Halium/Ubuntu Touch options added to `zenfone3-perf_defconfig` |
| `halium-z012d.config` | The same kernel options as a mergeable fragment |
| `check-kernel-config.sh` | Checks a kernel `.config` for the options Halium needs |
| `tools/fstab.halium-z012d.qcom` | Draft fstab (not used by the build yet, untested) |
| `tools/` | Scripts to back up critical partitions (persist, modemst1/2, fsg, factory, ...) before flashing |

Proprietary blobs, partition backups and built images are **not** included.

## Building

Ubuntu 20.04 (WSL2 works), Python 2, ~100 GB free disk, 8 GB+ RAM plus swap.

```
repo init -u https://github.com/Halium/android -b halium-9.0 --depth=1
mkdir -p .repo/local_manifests
cp manifests/zenfone3.xml .repo/local_manifests/
repo sync -c -j4
hybris-patches/apply-patches.sh --mb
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

## Known issues / notes

- The Wi-Fi driver library lines (`BOARD_WLAN_DEVICE`, `*_PRIVATE_LIB`) are commented out in `BoardConfig.mk` to get the build through. Android-side Wi-Fi may be affected.
- `PRODUCT_BOOT_JARS` entries for `telephony-ext` and `WfdCommon` were removed (Halium product has no telephony stack from LineageOS).
- Kernel uses AppArmor as default security (`CONFIG_DEFAULT_SECURITY="apparmor"`); the USB gadget is still the legacy `USB_G_ANDROID` (no configfs), which may matter for USB debugging in the initramfs.
- The device encrypts `/data` (`forceencrypt=footer`); Halium needs an unencrypted `/data`.

## Before flashing anything

Back up `persist`, `modemst1`, `modemst2`, `fsg`, `fsc`, `factory`, `asdf` and `boot` (see `tools/`).
These hold IMEI, calibration and device-unique data.
