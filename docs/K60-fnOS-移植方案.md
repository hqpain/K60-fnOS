# Redmi K60（mondrian）fnOS 移植方案

> 源项目：<https://github.com/qwer1234-1234/K40-fnOS>（alioth / SM8250 / 骁龙 870，fnOS 1.2.1011，内核 Linux 7.2.2-alioth #49）
> 目标：Redmi K60 / POCO F5 Pro（mondrian，SM8475 / 骁龙 8+ Gen 1 降频版，Adreno 730）
> 编制日期：2026-12-31。标注「待实机核对」的条目必须在拿到机器或下游内核/DTS 后确认，不要直接写死。

---

## 0. 结论

1. **K40 刷机包不可直接刷入 K60。** 两者平台不同，boot 镜像里的内核、DTB、板级 DTS、固件加载与外设驱动互不通用；直接刷写会停在 fastboot / 黑屏 / 反复重启。
2. **fnOS 用户态 rootfs 可直接作为基础。** fnOS 本身是 ARM64 Linux 发行体系，rootfs 与具体手机 SoC 解耦；K60 移植以「mondrian 可启动内核 + 通用 initramfs + 同一套清理后的 fnOS rootfs」为骨架。
3. **真正的工作量在底层 bring-up**：内核与设备树、显示/触摸、Wi-Fi/蓝牙/基带、音频、电池充电与温控、GPU 与编解码、CDSP/AI 链路。源项目里这些都已在 alioth 上调好，不能照搬到 mondrian。

---

## 1. 机型硬件对照

| 项目 | K40 / alioth（源项目） | K60 / mondrian（目标） | 移植影响 |
|---|---|---|---|
| SoC | SM8250（骁龙 870） | SM8475（骁龙 8+ Gen 1 降频版，台积电 4nm） | 内核/DTS/固件全部重做 |
| CPU | 1×A77 3.2GHz + 3×A77 2.42 + 4×A55 1.8 | 1×Cortex-X2 3.0 + 3×A710 2.75 + 4×A510 1.8 | 调频驱动/频率表按 DTS 重配 |
| GPU | Adreno 650 | Adreno 730 | 固件/Mesa(freedreno/Turnip) 或下游驱动需重配；K40 的 Adreno 650 固件不可复用 |
| 内存/存储 | LPDDR5 / UFS 3.1 | LPDDR5 / UFS 3.1 | 存储栈基本通用，根分区按 GPT 标签查找 |
| 基带 | SDX55M | Snapdragon X65（SDX65，**待实机核对**） | MHI/ESOC/rmtfs/ModemManager 适配路径不同 |
| Wi-Fi | ath11k / QCA6390 | WCN6850 系列（ath11k，**固件型号待核对**） | 固件包与 board-name 需替换 |
| 蓝牙 | 板载蓝牙固件 | QCA6490，经 QUPv3_2 SE20 UART（来源：mondrian 社区记录） | HCI/UART 通道与固件加载单独适配 |
| 屏幕 | AMOLED（具体型号见下游 DTS） | 6.67" 3200×1440 AMOLED，华星光电，120Hz，中置挖孔 | DSI/DPU/DSC/背光/挖孔避让按新面板重写 |
| 触控 | FT8756 | 型号待核对（下游 DTS 中确认，常见 Goodix/Synaptics 系列） | 触摸驱动、固件、坐标映射重做 |
| 音频功放 | CS35L41（GPIO reset TLMM 114，+6dB 增益） | AW882XX 智能功放（Baalam 内核记录） | ALSA 路由、功放节点、增益曲线重调 |
| 电池/充电 | 4520mAh；5V/2A 10W 策略，UPS 滞回 | 5500mAh；67W 有线 + 30W 无线充电（**充电 IC/节点待核对**） | PMIC/charger 节点、FCC 上限、直供策略重写 |
| 附加外设 | — | 屏下指纹、NFC、红外、X 轴线性马达、无线充电、双扬 | Linux 侧多数需单独评估；指纹/相机首版通常不工作 |
| 内核基线 | 项目自维护 Linux 7.2.2-alioth #49 | 下游 5.10 GKI（android12-5.10 / CAF，Baalam 系）；mainline 可参考 SM8475 社区 | 内核二选一：下游内核移植到 Linux rootfs 启动链，或走 SM8475 mainline |
| 系统层 | fnOS 1.2.1011 rootfs | 复用同一 ARM64 fnOS rootfs，清理隐私后重打包 | 用户态框架沿用 |

> 规格来源：小米官方规格页、LineageOS mondrian Wiki、Baalam/CAF 内核说明、mondrian 社区移植记录。具体板级节点、固件文件名以 K60 下游内核源码与实机 `/sys`、`/proc/device-tree` 为准。

---

## 2. 复用边界（哪些直接拿、哪些改、哪些重做）

### 2.1 可直接复用（与 SoC 解耦的部分）

- **fnOS rootfs 本体**：ARM64 用户态应用、服务、Web 栈、应用中心框架。
- **通用 initramfs 启动流程**：按 GPT `PARTLABEL=fnos_root` 查找根分区（失败再扫 ext4 标记）、挂载 root、绑定 `/dev /proc /sys`、`exec chroot /sbin/init`；USB NCM/ACM 救援 shell 思路保留。
- **rootfs 隐私清理类别**：个人 WiFi 配置、SSH 主机密钥与 authorized_keys、IMEI/EFS/rmtfs 数据、相册/媒体数据库、Samba TDB、旧 machine-id/device_id、远端连接证书、临时与日志文件。
- **首次开机身份初始化框架**：唯一 `device_id` / `machine_id` 生成与同步、SSH 主机密钥重新生成、本机 modem 数据播种（脚本框架沿用，数据源分区按 K65 基带改）。
- **用户态守护脚本框架**（逻辑可参考，节点路径必须改）：
  - zram 压缩 swap（zstd，默认内存 50%、上限 4 GiB）；
  - 应用中心 `*-tpk` / `@appshare` 目录权限自动修复；
  - FN Connect：`trim_nginx` 的 `PrivateTmp=false` drop-in；
  - 控制台固定标题（logo / 主机名 / IP / Web 端口）；
  - 电源键单击熄屏/亮屏、长按关机的框架；
  - 四网 APN（电信/联通/移动/广电）与基带自愈框架。

### 2.2 改参复用（硬件节点/固件名不同，需逐点核对）

| 模块 | 源项目（alioth） | K60（mondrian）需要改的地方 |
|---|---|---|
| 充电 / UPS 策略 | `qcom_pm8150b_charger`、FCC 上限、DCP/CDP 1.8A 识别、70–80% 区间与 USB 直供 | 核对 K60 PMIC/charger 驱动与 `/sys/class/power_supply/*` 节点；FCC/电压/滞回阈值按 5500mAh 电池与 67W 充电 IC 重设 |
| 温控 | CPU/GPU/电池/主板/基带/充电 IC/Wi-Fi 七路加权，50/58/66℃ 阈值 | 重新枚举 K60 各传感器节点与温度域；权重与阈值实机测温后调整 |
| 移动网络 | SDX55M，MHI/ESOC/rmtfs，ModemManager，5G 30 秒回落 LTE 自愈 | SDX65 基带的固件路径、MHI 枚举时序、rmtfs 播种分区、自愈阈值重新适配；首版可先不追求 5G |
| 音频 | CS35L41，`TERT_TDM_RX_0 Audio Mixer MultiMedia1` 路由，PCM 817→865 | AW882XX 功放、ALSA 声卡序号/混音器控件、增益曲线按 K60 DTS 重配 |
| Wi-Fi / 蓝牙 | ath11k QCA6390 固件；板载 BT 固件 | 替换 WCN6850/QCA6490 固件与 board-2 配置；确认 UART 通道（QUPv3_2 SE20）与 HCI 加载 |
| USB gadget | 序列号字符串 `alioth`，UDC 取 `/sys/class/udc` 第一个 | 改 `mondrian` 标识；UDC 名称与 gadget 功能在实机核对 |
| 面板/输入 | FT8756 触摸、1080×2400 壁纸、挖孔居中避让 | 3200×1440 面板 DSI 点亮；触摸固件与坐标映射；壁纸/挖孔按新分辨率改 |

### 2.3 必须重做（SoC 绑定，不可从 K40 拷贝）

- 内核映像与 **DTB / 板级 DTS**：SM8475 平台的 CPU 频率表、时钟、电源域、内存、UFS、USB、显示、触摸、传感器、ADSP/CDSP/modem remoteproc 节点。
- 显示子系统：DSI 控制器、面板初始化序列、DSC、刷新率（120Hz）、背光、挖孔避让。
- GPU 与编解码：Adreno 730 固件与用户态驱动（Turnip/freedreno 或下游）；Venus V4L2 硬件编解码按 SM8475 重新核对。
- 各协处理器固件：ADSP（音频）、CDSP（NPU/AI）、modem（X65）、蓝牙/ Wi-Fi 固件及其加载链路。
- **AI 加速（QNN/CDSP）链路不可沿用**：K40 用 Hexagon 698（V66）DSP + QNN 2.32 V66 skel；SM8475 的 CDSP 为 Hexagon 730 系列，DSP 后端架构版本不同，模型需重新离线转换/量化校准，不能直接拷 V66 的 `.so`。
- 指纹、相机、NFC、红外、无线充电、X 轴马达：按 Linux 主线/社区可用性单独评估，首版可列为不可用。

---

## 3. 分阶段 bring-up 路线

### P0 — 启动链（先让内核起来，能进救援 shell）

1. 解锁 Bootloader，提取 stock `boot_a/boot_b`、`dtbo`、vendor 相关镜像；备份基带/EFS 分区。
2. 获取 mondrian 下游内核源码（见 §5），按 SM8475 配置构建内核 + DTB；优先让串口或 USB NCM 救援 shell 可访问。
3. 用本套件 `tools/extract_boot.sh` 拆 stock boot，`tools/build_boot_generic.sh` 替换为 fnOS initramfs，打包 `boot-fnos-mondrian.img`。
4. 在 TWRP/分区工具中创建 `fnos_root`（ext4，建议 ≥24 GiB，最低 12 GiB）与 `fnos_vol`（存储池用，不格式化）。
5. initramfs 能按 `PARTLABEL=fnos_root` 挂载并 chroot；rootfs 未就绪时进入救援 shell，不写死块设备号。

### P1 — 存储、显示、输入

1. UFS 根分区稳定读写；`fnos_vol` 可被 fnOS 存储池识别。
2. 面板 DSI 点亮（3200×1440，120Hz），背光可调，挖孔区域避让正确。
3. 触摸驱动与固件工作，坐标绝对映射正确；电源键/音量键事件可识别。
4. 控制台/基础帧缓冲可用，后续再接 Weston/Chromium 桌面。

### P2 — 网络、音频、电池与温控

1. Wi-Fi（WCN6850 系列）可扫描/连接；蓝牙 QCA6490 UART 加载与配对。
2. 基带数据通路：先保证 ModemManager/蜂窝状态可读；数据连接按 X65 适配，失败则保留 USB 网卡/Wi-Fi 作为主链路。
3. 音频：扬声器/麦克风/听筒路由打通，功放增益不过载；耳机/OTG 按需。
4. 电池与充电：电量读数、充放电状态、FCC 上限、低电量通知与自动关机、USB 直供策略；多传感器加权温控实机测温后定阈值。

### P3 — fnOS 桌面、应用与 AI

1. 解压清理后的 fnOS rootfs，首次开机身份初始化（device_id/machine-id/SSH 密钥/modem 播种）自动完成。
2. Weston + Chromium kiosk 桌面、虚拟键盘、状态栏、应用中心权限守护、FN Connect 修复逐项回归。
3. UPS/充电/温控/移动网络面板接入 K60 实际节点；媒体转码、相册、影视播放按 SM8475 编解码能力回归。
4. CDSP/AI 加速：按 Hexagon 730 重新评估 QNN 后端与模型转换；未就绪前回退 CPU，不影响主系统。

---

## 4. rootfs 适配与隐私清理（沿用源项目流程）

基础 rootfs 来自 fnOS 安装镜像，解包后按 `docs/BUILD.md`（源仓库）清理：

- 网络：`/etc/NetworkManager/system-connections/*`、`/var/lib/NetworkManager/` 的 leases/state/secret/seen-bssid；
- 身份：旧 SSH 主机密钥、`authorized_keys`、`/etc/machine-id`、`/var/lib/dbus/machine-id`、旧 `device_id`/`machine_id`、trim 授权文件与远端证书；
- 基带：`/var/lib/rmtfs/*`、`/var/lib/mhi-efs/*`（**刷机包不携带任何 IMEI/EFS/射频校准**）；
- 应用数据：相册/媒体数据库、PostgreSQL、Samba TDB、下载目录、第三方应用残留、日志与临时文件；
- 首次开机由本机 modem 分区重新播种 rmtfs，重新生成 SSH 主机密钥与设备 ID。

打包（不带 xattrs，兼容 busybox tar）：

```bash
cd /opt/mondrian-rootfs-clean
tar --no-xattrs --no-acls --numeric-owner -czpf \
  /path/to/payload/fnos-rootfs.tar.gz .
```

> K60 的 modem 分区名（modemst1/2、fsg、fsc、mdm1m9kefs* 等）以实机 GPT 为准，`k60-rmtfs-seed` 类脚本要按 §2.2 核对后改。

---

## 5. 内核与设备树来源（供选型，需自行核对许可证与成熟度）

### 5.1 mondrian 下游内核 / 设备树（Android 侧，5.10 GKI）

- Xiaomi-SM8475-Mondrian 组织：<https://github.com/Xiaomi-SM8475-Mondrian/kernel_xiaomi_sm8450>（CLO 内核 + 设备树/modules）
- device tree：<https://github.com/flakeforever/device_xiaomi_mondrian>
- Baalam 内核（SM8475，android12-5.10）：<https://github.com/LowTension/android_kernel_xiaomi_sm8475>
- mondrian 补丁集（GKI/LXC/KernelSU 等参考）：<https://github.com/kde-yyds/device_xiaomi_mondrian-patch>

### 5.2 SM8475 主线 Linux / 同类设备参考

- Legion Y700 2023（TB320FC，同为 SM8475）mainline Linux 工程：<https://github.com/Lik-Msj/y700-2023-mainline-linux>
- mondrian 非 Android 移植记录（HakiOS，xNekom/hakios-mondrian）：社区内可查到触摸、Wi-Fi、蓝牙、ADSP 音频、传感器、马达可用，modem/IPA 与相机仍在 bring-up 的状态表，可作为外设可用性参照。
- postmarketOS mainlining 通用方法：<https://wiki.postmarketos.org/wiki/Mainlining>

### 5.3 选型建议

- **第一版优先下游 5.10 GKI**：外设固件与板级支持最完整，能最快点亮屏幕/触摸/音频/Wi-Fi；把 fnOS rootfs 挂到该内核启动链上。
- **主线 Linux 作为中期目标**：复用 SM8475 社区 mainline 成果，减少对 Android 下游闭源 blob 的依赖；显示/调制解调器成熟度需逐设备确认。

---

## 6. 刷机包结构与脚本改造点

对照源仓库 `flash-package/`，K60 包建议结构：

```text
flash-package/
├── 安装飞牛.bat / .ps1
├── payload/
│   ├── boot-fnos-mondrian.img     # mondrian 内核 + DTB + 通用 initramfs
│   ├── fnos-rootfs.tar.gz         # 清理后的 fnOS rootfs
│   └── checksums.sha256
└── tools/arm64/
    ├── busybox
    ├── precheck.sh                # 校验机型 mondrian、fnos_root 为 ext4 且 ≥12GiB
    ├── restore_rootfs.sh          # 流式解压 rootfs 到 fnos_root
    └── write_boot.sh              # 备份原 boot 后写 boot_a/boot_b
```

脚本改造要点：

- 机型校验：源项目检查 `alioth`，改为检查 `mondrian`（`ro.product.name` / fastboot 产品名 / 设备树 compatible 字段，实机二选一稳定来源）。
- 分区名沿用 `fnos_root` / `fnos_vol`；initramfs 不硬编码 `/dev/sdxx`。
- boot 重打包前核对 K60 boot header 版本、页大小（4096 还是 16384）、vendor_boot/dtbo 布局；`build_boot_generic.sh` 中的 header 解析按实机镜像调整。
- A/B 槽启动策略沿用源项目经验：A 槽正常开机；B 槽可能需 Recovery 组合键进入；回退写回备份 boot。

---

## 7. 已知限制与首版不工作项（预判，需实机验证）

- 指纹（屏下）、相机、NFC、红外、无线充电在 Linux 侧大概率首版不可用。
- 基带通话/数据（X65 IPA 通路）在 SM8475 非 Android 移植中成熟度有限；首版联网优先 Wi-Fi / USB 网卡。
- 2K AMOLED 面板点亮、DSC 与 120Hz 是显示侧最大难点，可能先以 1080p 降级模式启动。
- 第三方应用（DDNS-GO、浏览器、迅雷等）不预装，刷入后在应用中心安装；AI 人脸/分类模型需在新存储池上重新下载。
- fnOS 大版本升级可能覆盖前端/服务/getty 配置，升级后需重新跑守护脚本恢复 K60 适配项（对应源项目 `k40-fnos-guard` 思路）。

## 8. 参考资料

- 源仓库 README / 构建文档 / 刷机说明：<https://github.com/qwer1234-1234/K40-fnOS>
- mondrian 规格：<https://wiki.lineageos.org/devices/mondrian/>
- 小米 Redmi K60 官方规格：<https://www.mi.com/redmi-k60/specs>
- 同类 SM8475 mainline：<https://github.com/Lik-Msj/y700-2023-mainline-linux>
