# Progress notes — Ubuntu Touch / Halium 9 on Zenfone 3 (ZE552KL)

Last updated: 18 Dec 2026. Everything below was observed on a real device unless marked *hypothesis*.

## Milestones

1. **Backups.** Critical partitions copied through `adb` (the stock TWRP cannot mount the encrypted `/data`). MD5 verified.
2. **Tree.** `halium-9.0` + local manifest (`manifests/zenfone3.xml`). `hybris-patches/apply-patches.sh --mb` applied once.
3. **Device tree changes.** system-as-root, `console=tty0`, vendor path fix (`vendor/asus/zenfone3`), extra root mount points (`persist`, `asusfw`, `asdf`, `ADF`, `APD`, `factory`, `persdata/absolute`), Halium product (`halium.mk`), SELinux file contexts for those folders, Wi-Fi lib lines disabled.
4. **Kernel.** Halium options from `halium/halium-boot/check-kernel-config` plus virtual console. Final `.config` verified with `check-kernel-config.sh` (0 missing).
5. **Install.** `halium-install -p ut16.04 -s` with the xenial/android9 rootfs; Android image as `/data/android-rootfs.img` (raw). `halium-boot.img` written to `boot` (mmcblk0p58) from TWRP with `dd`.
6. **First boots.**
   - Initramfs fell back to its panic/telnet shell (`192.168.2.15`). Cause: `run-init: opening console: No such device` — kernel had no `tty0` (`CONFIG_VT` off). Fixed with `VT/VT_CONSOLE/CONSOLE_TRANSLATIONS`.
   - After the fix the initramfs switches root and Ubuntu Touch 16.04.7 starts; RNDIS comes up as `rndis0` (`10.15.19.82`) and sshd answers.
7. **SSH login.** Password for `phablet` was not accepted. The live `/var/lib/extrausers` is the one under `/data/system-data` (not the copy inside `rootfs.img`); the hash there was replaced with a freshly generated SHA-512 one. Root password login is disabled by design (`PermitRootLogin prohibit-password`).

## Current blocker: Android container

`/var/lib/lxc/android/config` lives on the read-only rootfs and has two mount entries that fail:

| Line | Entry | Problem |
|---|---|---|
| 25 | `lxc.mount.entry = /vendor vendor bind rbind 0 0` | `vendor` is a symlink inside the Android root (no vendor partition) → "was a symbolic link" |
| 27 | `lxc.mount.entry = /android/efs efs bind bind 0 0` | the device has no efs partition → "No such file or directory" |

Workaround used for testing (not persistent): copy the config to `/tmp`, comment both lines and start with
`lxc-start -n android -d -f /tmp/android.config -- /init` (`/sbin/init` does not exist in Android). `tools/phone/prep-android.sh` and `test-android.sh` automate this.

With that the container starts, and Android's `init` (9.0, userdebug) reads all `.rc` files, starts `logd`, `servicemanager`, `hwservicemanager`, `vndservicemanager`, `fpseek`, `settingsd_HYBRIS`, `vendor.keymaster-3-0`, begins `post-fs-data` (`init.rc:397`) and then restarts. Subsequent laps print `Failed to initialize property area` followed by `Reboot start, reason: reboot, rebootTarget: bootloader` — this is only a side effect of stale files in `/dev/__properties__` (they must be deleted before each try).

**The first lap ends with `init: Reboot ending, jumping to kernel` and no `Reboot start` line.** *Hypothesis:* on userdebug builds Android 9's `init` installs a handler for fatal signals (SIGSEGV/SIGABRT/...) that reboots to the bootloader directly, which prints exactly this. So `init` (PID 1 of the container) probably **crashes** about 3 ms after `post-fs-data` starts. The kernel does not log anything about it.

### Ruled out
- `lxc.arch`: `armhf` and `aarch64` both give 37 init laps in 9 s.
- Missing mount points in the Android image (`persist`, `factory`, `asdf`, `asusfw`, `APD` exist).
- Kernel features required by Halium (checker reports 0 missing).
- USB/RNDIS (works with the legacy android_usb gadget).

### Noise (not the cause as far as seen)
`Read-only property was already set`, `/odm/build.prop` / `/factory/factory.prop` / `/product/etc/init` missing, `mkdir`/`symlink` failing on `/mnt` and `/cache` (read-only), `write tracing_on` denied, `load_all_props` invalid keyword, 5 s wait of the `charger` action for `by-name/system`, `settingsd_HYBRIS` exiting with 1 (`/bin/sleep infinity`).

### Things that look wrong and should be checked
- `/system/etc/halium.prop` is missing from the image (the Halium `init` patch tries to read it).
- Service `droid_init_done` runs `/bin/sh /usr/bin/droid/droid-init-done.sh` (exit 127): the script and `/usr/libexec/droid-hybris` do not exist in the Ubuntu rootfs (only `bluebinder_*.sh` are in `/usr/bin/droid`).
- Kernel logs hundreds of `OPEN (/factory/COUNTRY) failed` / `open (/asdf/gaugeMappingBackup) fail`: `/factory` and `/asdf` do not exist in the Ubuntu root (they are mounted under `/android/`). Symlinks would fix this.
- `mount-android.log`: mount points `/ADF`, `/asdf`, `/asusfw`, `/persdata/absolute` do not exist on the read-only Ubuntu root; `persist` → `/persist` fails with "Not a directory".

## Next steps (ideas, in order)
1. Find which command in the first lines of `post-fs-data` crashes `init`: print `init.rc` around line 397, look for SELinux/`restorecon` handling (Halium patches stub SELinux), check whether `strace`/`gdb` exist on the phone.
2. Bisect without touching the disk: copy `init.rc` to `/tmp`, remove suspect commands, bind-mount it over `/init.rc` with an extra `lxc.mount.entry` in `/tmp/android.config`.
3. Compare with a known-working Halium 9 `system.img` (check for `halium.prop`, `droid-init-done.sh`).
4. When the container is stable: make the config changes permanent inside `rootfs.img` (loop mount in TWRP, chroot, backup first) and create `/factory`, `/asdf` symlinks.
5. Then check `lxc-android-config` events (`initctl emit android`), lightdm/Unity8 and the graphics HAL.

## Reproducing the phone-side tests
```
sudo sh ~/prep-android.sh armhf     # config copy in /tmp with vendor/efs commented
sudo sh ~/test-android.sh 9         # start container 9 s, stop, save kernel log to /tmp/rawlog2.txt
sed -n '1,/Reboot ending/p' /tmp/rawlog2.txt | tail -45
```
`/tmp` is wiped on every reboot. Stop the container when done (`sudo lxc-stop -n android -k`); it restarts itself in a loop and can reboot the phone.

## Safety notes
- Phone backups of `persist`, `modemst1/2`, `fsg`, `fsc`, `factory`, `asdf`, `boot` stay offline. Do not publish them or raw `dmesg`/`/proc/cmdline` dumps (they contain the device serial).
- Keep `/data/android-rootfs.img.antigo` and `/data/rootfs.img.pre-vendor-fix` until a boot is fully working.
- To go back to LineageOS: write the saved original `boot.img` to the `boot` partition and format `/data` in TWRP; the LineageOS `/system` partition is not touched by this port.
