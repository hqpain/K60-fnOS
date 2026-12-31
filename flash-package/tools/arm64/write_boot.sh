#!/system/bin/sh
# 写 boot 镜像到指定槽位（设备侧辅助脚本，TWRP 内经 adb shell 运行）
# 参数: $1 = boot 块设备，$2 = 设备上 boot 镜像路径
BB=/tmp/fnos-busybox
DEV="$1"
IMG="$2"
if [ -z "$DEV" ] || [ ! -b "$DEV" ]; then echo "ERR: boot device missing: $DEV"; exit 2; fi
if [ -z "$IMG" ] || [ ! -f "$IMG" ]; then echo "ERR: boot image missing: $IMG"; exit 3; fi
NAME=""
for u in /sys/class/block/$(basename "$DEV")/uevent; do
  [ -f "$u" ] || continue
  NAME=$(grep '^PARTNAME=' "$u" | cut -d= -f2-)
done
if [ "$NAME" != "boot_a" ] && [ "$NAME" != "boot_b" ]; then
  # 旧内核 by-name 符号链接兜底
  BYA=$(readlink -f /dev/block/by-name/boot_a 2>/dev/null || true)
  BYB=$(readlink -f /dev/block/by-name/boot_b 2>/dev/null || true)
  TARGET=$(readlink -f "$DEV" 2>/dev/null || true)
  if [ -n "$TARGET" ] && [ "$TARGET" = "$BYA" ]; then NAME="boot_a"; fi
  if [ -n "$TARGET" ] && [ "$TARGET" = "$BYB" ]; then NAME="boot_b"; fi
fi
if [ "$NAME" != "boot_a" ] && [ "$NAME" != "boot_b" ]; then
  echo "ERR: target $DEV PARTNAME is '$NAME', not boot_a/boot_b"; exit 4
fi
$BB dd if="$IMG" of="$DEV" bs=1M conv=fsync || exit 5
$BB sync
echo "BOOT_OK $NAME"
