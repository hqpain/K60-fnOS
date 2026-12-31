# K60（mondrian）fnOS 移植检查清单

> 对应文档：[`docs/K60-fnOS-移植方案.md`](docs/K60-fnOS-移植方案.md)。
> 「待实机核对」项拿到机器或下游内核/DTS 后确认；勾选表示已在 K60 实机或等价构建环境验证通过。

## P0 启动链

- [ ] 解锁 Bootloader，提取并备份 stock `boot_a/boot_b`、`dtbo`、vendor 镜像
- [ ] 备份基带/EFS 分区（modemst1/2、fsg、fsc、mdm1m9kefs*），刷机包不携带
- [ ] 拉取 mondrian 下游内核源码（5.10 GKI / CAF），确认板级 DTS 与固件清单
- [ ] 构建可启动内核 + DTB，串口或 USB NCM 救援 shell 可访问
- [ ] 核对 K60 boot header 版本、页大小、vendor_boot/dtbo 布局
- [ ] 创建 GPT 分区 `fnos_root`（ext4，≥12 GiB，建议 24 GiB）、`fnos_vol`（不格式化）
- [ ] initramfs 按 `PARTLABEL=fnos_root` 挂载 root 并 chroot `/sbin/init`，不写死块设备号
- [ ] 救援模式（rootfs 缺失/挂载失败）可进入 shell，USB gadget 可用
- [ ] 主机侧安装脚本（BAT/PS1）改造：设备名校验改为 mondrian、推送 busybox、payload SHA256 校验、槽位备份与回退、rootfs 流式传输与写 boot 流程

## P1 存储、显示、输入

- [ ] UFS 根分区稳定读写；`fnos_vol` 可被存储池识别
- [ ] 面板 DSI 点亮：3200×1440、120Hz、DSC、背光可调、挖孔避让
- [ ] 触摸驱动/固件工作，绝对坐标映射正确，抬手/多点正常
- [ ] 电源键、音量键事件可识别；熄屏/亮屏/长按关机框架可调
- [ ] 基础帧缓冲/控制台可用

## P2 网络、音频、电池与温控

- [ ] Wi-Fi（WCN6850 系列，固件型号核对）可扫描/连接/断开/保存
- [ ] 蓝牙 QCA6490（UART QUPv3_2 SE20）固件加载、配对、可扫描
- [ ] X65 基带：状态可读；数据通路能通则通，不通则以 Wi-Fi/USB 网卡为主链路
- [ ] 四网 APN（电信/联通/移动/广电）配置与掉网自愈阈值
- [ ] 音频：扬声器/听筒/麦克风路由打通，AW882XX 功放增益不过载
- [ ] 电池：电量/充放电读数、FCC 上限、低电量通知与自动关机、USB 直供
- [ ] 多传感器加权温控：枚举节点 → 实机测温 → 定限频/强制/重启阈值
- [ ] USB OTG / 网卡 / 大容量存储模式检测与切换不导致失联

## P3 fnOS 桌面、应用与 AI

- [ ] 清理后的 fnOS rootfs 解包；首次开机自动生成 device_id/machine_id/SSH 密钥/modem 播种
- [ ] Weston + Chromium kiosk 桌面、虚拟键盘、状态栏、应用抽屉可用
- [ ] 应用中心权限守护、FN Connect `PrivateTmp=false` drop-in 回归
- [ ] UPS/充电/温控/移动网络面板接入 K60 实际节点
- [ ] 媒体转码、相册、影视/文件管理播放按 SM8475 编解码能力回归
- [ ] CDSP/AI：按 Hexagon 730 重新评估 QNN 后端与模型转换；未就绪回退 CPU
- [ ] 浏览器/第三方应用在应用中心可安装运行；`/vol1` 权限与回收站修复回归

## 硬件信息待核对（从下游 DTS / 实机 /proc/device-tree 取证）

- [ ] 触控芯片型号与固件路径
- [ ] Wi-Fi 固件型号、board-2 配置与 ath11k 支持位宽
- [ ] 蓝牙 UART 通道、HCI 固件文件名与加载顺序
- [ ] 音频功放型号、ALSA 声卡序号与混音器控件名
- [ ] 充电 IC、PMIC、`/sys/class/power_supply/*` 节点与容量上限
- [ ] 温度传感器节点清单（CPU/GPU/电池/主板/基带/充电 IC/Wi-Fi）
- [ ] 基带分区名与 rmtfs 播种来源
- [ ] 指纹/NFC/红外/无线充电/X 轴马达在 Linux 侧的可用性
