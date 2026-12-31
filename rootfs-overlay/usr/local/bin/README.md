# rootfs-overlay 首次开机脚本占位

本目录对应源仓库 `rootfs-overlay/usr/local/bin/`。服务文件已放在
`../../etc/systemd/system/`（`k60-ssh-keygen.service`、`k60-rmtfs-seed.service`、
`k60-identity-fix.service`），对应的可执行脚本需从源项目 `k40-*` 移植后放到这里。

## 需要移植的脚本（来源：qwer1234-1234/K40-fnOS）

| 本套件目标 | 源项目文件 | 移植要点 |
|---|---|---|
| `k60-rmtfs-seed.sh` | `rootfs-overlay/usr/local/bin/k40-rmtfs-seed.sh` | 从本机 modem 分区播种 `/var/lib/rmtfs`；**K60 为 X65 基带，分区名（modemst1/2、fsg、fsc、mdm1m9kefs*）与 MHI 路径以实机 GPT 为准**，核对后再写；刷机包不携带任何 EFS/IMEI 数据 |
| `k60-fn-identity-fix.py` | `allinone-bat/k40-fn-identity-fix.py` | 幂等生成唯一 `/etc/device_id` 与 `/usr/trim/etc/machine_id`，同步 trim-sac capabilities；逻辑与 SoC 解耦，可基本沿用，仅改设备名/注释 |

## 首次开机要完成的初始化（沿用源项目流程）

1. 生成唯一设备 ID 与 machine-id，同步 trim 侧标识；
2. 重新生成 SSH 主机密钥（`ssh-keygen -A`，服务已就绪）；
3. 从本机基带分区播种 rmtfs，不拷贝任何个人 WiFi/SSH 密钥/相册/日志；
4. 启用 zram、电源键/UPS、应用中心权限守护、控制台标题、APN 等用户态服务（对应源项目 `allinone-bat/` 框架，硬件节点在 K60 上逐项核对）。

> 在实机确认基带分区与节点之前，不要把 rmtfs 播种脚本写死到具体块设备；
> 未就绪时该服务可先禁用，避免首次开机卡住。
