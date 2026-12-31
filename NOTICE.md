# Third-Party Notice

This is an unofficial community project. It is not affiliated with Xiaomi, Redmi, POCO, Qualcomm, or fnOS.

## Credit / source

This skeleton is adapted from the community project
[qwer1234-1234/K40-fnOS](https://github.com/qwer1234-1234/K40-fnOS)
(Redmi K40 / POCO F3 / Mi 11X, codename `alioth`, SM8250). Its boot/initramfs flow,
rootfs privacy-cleanup approach, first-boot identity services, and userspace policy
script frameworks are referenced here; device-specific kernel, DTB, firmware, and
peripheral drivers for mondrian (SM8475) have **not** been produced yet.

Third-party components that may later be referenced, bundled, or redistributed:

- **fnOS** system files, services, firmware, and rootfs base — governed by their respective licenses/terms.
- **Linux kernel** and Qualcomm SM8475/mondrian drivers, firmware, and mainline/community patches — governed by GPL and firmware licenses.
- **adb.exe / AdbWinApi.dll / AdbWinUsbApi.dll** — Android SDK Platform Tools, governed by their original license.
- **BusyBox** (ARM64 static binary in the flash package) — governed by GPLv2.
- **Python / OpenSSL / systemd / Debian packages** in rootfs — governed by their original licenses.

No commercial license is granted for this repository. You are responsible for complying with the original licenses of any component you redistribute and for the risks of flashing or modifying your device.

Never publish device-unique data such as IMEI, EFS/modem backups, Wi-Fi passwords, or SSH private keys.
