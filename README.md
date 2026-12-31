# Redmi K60（mondrian）飞牛 fnOS 移植套件

> 源项目：[K40-fnOS](https://github.com/qwer1234-1234/K40-fnOS)（Redmi K40 / POCO F3 / Mi 11X，代号 **alioth**，骁龙 870 / SM8250）
> 目标机型：**Redmi K60 / POCO F5 Pro / Mi 13 国内对应版，代号 `mondrian`，骁龙 8+ Gen 1 / SM8475**
> 本套件状态：**移植工程骨架与方案文档**，尚未产出可刷机的 K60 镜像；内核、DTB、固件与外设驱动需在实机 bring-up。

---

## 一句话结论

**不能把 K40 的刷机包直接刷到 K60。** K40（SM8250）与 K60（SM8475）是两代高通平台，内核映像、设备树（DTB）、板级 DTS、Wi-Fi/蓝牙/基带/音频/触控/GPU 固件与驱动全部不同；K40 包里带的 `boot-fnos-generic.img` 无法在 K60 上启动。

可以复用的是 **fnOS 的 ARM64 用户态 rootfs**、**按分区标签找根分区的通用 initramfs 流程**、**rootfs 隐私清理与首次开机身份初始化**，以及一批用户态策略脚本（zram、UPS/充电、温控、APN、控制台标题、应用中心权限、FN Connect 修复等）的框架；这些脚本里的硬件节点路径、固件名、传感器映射都要按 K60 重新核对。

详细对照、阶段路线和待办见：

- [`docs/K60-fnOS-移植方案.md`](docs/K60-fnOS-移植方案.md) — 硬件对照、复用边界、分阶段 bring-up、内核/固件来源、风险与限制
- [`PORTING-CHECKLIST.md`](PORTING-CHECKLIST.md) — 可勾选的移植任务清单
- [`tools/`](tools/) — 从源项目改造的 boot 解包/重打包与 initramfs 骨架（mondrian 适配点已标注）
- [`rootfs-overlay/`](rootfs-overlay/) — 首次开机身份/隐私初始化骨架（沿用源项目思路，节点待 K60 核对）
- [`flash-package/`](flash-package/) — 主机侧 BAT/PS1 安装器 + ADB 侧 arm64 工具脚本骨架

## 目录结构（对照源仓库）

```text
K60-fnOS-port/
├── README.md
├── NOTICE.md
├── PORTING-CHECKLIST.md
├── docs/
│   └── K60-fnOS-移植方案.md
├── tools/
│   ├── init_fnos_generic.sh   # 通用 fnOS initramfs（按 PARTLABEL=fnos_root 找根分区）
│   ├── extract_boot.sh        # 解包 Android boot 镜像（参考源仓库）
│   └── build_boot_generic.sh  # 替换 ramdisk 重打包 boot（参考源仓库）
├── rootfs-overlay/
│   ├── etc/systemd/system/    # 首次开机服务占位
│   └── usr/local/bin/         # 首次开机脚本占位
└── flash-package/
    ├── 安装飞牛.bat / .ps1     # Windows 主机侧安装器骨架（设备校验=mondrian）
    └── tools/arm64/
        ├── precheck.sh        # 刷机前机型/分区/文件系统检查
        ├── restore_rootfs.sh  # 流式恢复 fnos-rootfs.tar.gz 到 fnos_root
        └── write_boot.sh      # 写入目标槽位 boot
```

## 风险提示

- 解锁 Bootloader、刷写第三方内核有变砖、丢基带、丢数据风险；动手前备份 `modemst1/modemst2/fsg/fsc` 等 EFS/基带分区，**本套件不包含任何基带/固件二进制**。
- 屏下指纹、相机、NFC、红外、无线充电在 Linux 侧大概率不可用或需单独驱动；基带数据通路在 SM8475 社区成熟度有限，可能先只能走 USB 网卡/Wi-Fi 联网。
- 本项目为非官方社区移植，与小米、飞牛 fnOS 官方无关。
