#!/system/bin/sh
# mondrian fnOS rootfs 恢复脚本（TWRP 内经 adb shell stdin 运行）
# 参数: $1 = 根分区块设备（PARTLABEL=fnos_root）
# 从 stdin 读 gzip tar rootfs 并解压到已存在的 ext4 分区；不分区、不格式化任何块设备。
BB=/tmp/fnos-busybox
DEV="$1"
MNT=/mnt/mondrian_fnroot

if [ -z "$DEV" ] || [ ! -b "$DEV" ]; then
  echo "ERR: rootfs block device missing: $DEV"
  exit 2
fi
# 安全：确认目标是 GPT 分区 fnos_root
PNAME=""
for u in /sys/class/block/$(basename "$DEV")/uevent; do
  [ -f "$u" ] || continue
  PNAME=$(grep '^PARTNAME=' "$u" | cut -d= -f2-)
done
if [ "$PNAME" != "fnos_root" ]; then
  BYNAME=$(readlink -f /dev/block/by-name/fnos_root 2>/dev/null || true)
  TARGET=$(readlink -f "$DEV" 2>/dev/null || true)
  if [ "$PNAME" = "" ] && [ -n "$BYNAME" ] && [ "$BYNAME" = "$TARGET" ]; then
    PNAME="fnos_root"
  fi
fi
if [ "$PNAME" != "fnos_root" ]; then
  echo "ERR: target $DEV PARTNAME is '$PNAME', expected fnos_root; refusing to write"
  exit 3
fi

$BB mkdir -p "$MNT"
$BB umount "$MNT" 2>/dev/null || true
if ! $BB mount -t ext4 -o rw "$DEV" "$MNT"; then
  echo "ERR: cannot mount $DEV as ext4 (partition must be pre-formatted ext4)"
  exit 4
fi
echo "MOUNTED $DEV -> $MNT"

# 仅清理 fnos_root 分区旧内容（保留文件系统本身）
for x in "$MNT"/* "$MNT"/.[!.]* "$MNT"/..?*; do
  [ -e "$x" ] || [ -L "$x" ] || continue
  $BB rm -rf "$x"
done

echo "EXTRACTING_STDIN"
if ! $BB tar -xzf - -C "$MNT" --numeric-owner; then
  echo "ERR: tar extract failed"
  $BB umount "$MNT" 2>/dev/null || true
  exit 5
fi
$BB mkdir -p "$MNT/vol1" "$MNT/vol00" "$MNT/tmp" "$MNT/run" "$MNT/dev" "$MNT/dev/pts" "$MNT/dev/shm" "$MNT/proc" "$MNT/sys" "$MNT/mnt" "$MNT/media"
$BB chmod 755 "$MNT/vol1" "$MNT/mnt" "$MNT/media" 2>/dev/null || true
$BB chmod 1777 "$MNT/tmp" "$MNT/run" "$MNT/dev/shm" 2>/dev/null || true
$BB chmod 000 "$MNT/vol00" 2>/dev/null || true
$BB sync
$BB umount "$MNT" 2>/dev/null || true
echo "RESTORE_OK"
