# MenuLite

A small bilingual AppKit menu bar monitor for macOS 12+. No external runtime, elevated privileges, network requests or background daemon. Tested on macOS 12.7.6 Intel.

打开 MenuLite.app，点击菜单栏中的 CPU 和 RAM 查看详情。没有 Dock 图标。可选择显示字段和 1、3、5、10 秒刷新间隔，默认 3 秒。选择会自动保存。退出请用菜单底部的退出项。

- CPU 使用所有逻辑核心的忙碌时间占比，整机满载为 100%。柱状图保留最近 40 个有效样本。
- 内存按活跃页、联动页和压缩器所占物理页估算，和活动监视器的已使用内存口径可能不同。
- 网速汇总活动的 en 接口，跳过 VPN 虚拟隧道。首次采样和唤醒后需等待一个周期。
- 电池与用户主目录所在卷的可用空间约每 30 秒更新一次。
- 温度和风扇来自可选的 SmartFan。只读 /var/run/smartfan_state.json，未安装、字段缺失或数据超过 15 秒显示横线。MenuLite 不写入 SMC。
- 曲线仅保存在内存中。设置和当天的 SSD 计数基线保存在本机偏好设置中。无联网、登录自启默认关闭、无需 sudo。

## Build

With the macOS SDK and Swift compiler installed, run the following in the repository root.

```sh
./test.sh
./build.sh
open build/MenuLite.app
```

Run `./package.sh` for an ad-hoc signed DMG and ZIP for Intel and Apple Silicon. The app is not notarized.

## v0.2.0

- 「双行紧凑显示」将选中的字段分两行显示。只选一个字段时保留单行。「CPU 迷你图」显示最近 16 次整机 CPU 样本。两个开关可独立设置，默认保留原有布局。
- 「菜单栏显示」新增磁盘读取和写入，表示 IOBlockStorageDriver 提供的设备计数器合计速率，可能包含外接盘或虚拟设备。接入设备后的第一个样本不计入差值。
- 打开面板约 1.5 秒后显示 CPU 前三进程，关闭面板停止进程采样。按单个进程统计，单核满载为 100%，多线程可以超过 100%。主面板的 CPU 是整机百分比。两种数值不能直接比较。
- 建议先将 MenuLite.app 放入「应用程序」再勾选「登录时启动」。macOS 12 使用用户目录下的 Library/LaunchAgents/io.github.0x01111.MenuLite.plist，移动或删除应用前请先取消勾选。macOS 13 及以上使用 SMAppService，系统可能要求在登录项设置中确认。

The optional compact title and CPU graph are independent. The top three processes are sampled only while the menu is open. Disk rates sum available block storage counters. Launch at login is opt-in. Install in Applications before enabling it.

## v0.3.0

![MenuLite 主题预览](docs/themes.png)

- 「配色」可选系统、青绿、海蓝、紫罗兰、玫红、琥珀。默认开启 CPU 高负载变色，整机达到 75% 显示橙色，90% 显示红色。菜单栏「移到首位」可调整已选字段的顺序，双行模式依次填满第一行和第二行。
- 「电池与 SSD」显示满充容量与设计容量的比值、循环次数和电池端功率。容量比可能超过 100%。正值表示充电，负值表示放电。接电时为零不代表整机不耗电。
- 每 5 分钟后台读取首个支持原生 SMART 的内置 NVMe 设备。已用比例来自控制器的 Percentage Used 估算。严重警告按原始位掩码显示。横线表示不可用。未调用 smartctl，无需额外安装。
- 写入量是主机写入计数相对本地当天第一次成功采样的差值。起点显示在菜单中。跨天、计数回退或清空偏好设置会重新计数。多内置盘、更换设备时不适合作为精确审计数据。
- 安装包包含 x86_64 和 arm64，实机验证为 Intel Monterey。Apple Silicon 机型可能缺少电池或 NVMe 指标，SmartFan 温度和风扇仍需兼容的守护进程。

Choose a theme or keep the system appearance. CPU colors switch at 75% and 90%. Move any enabled field to the front to reorder the title. Battery power is signed at the battery terminals. The first supported internal NVMe provides wear and host writes since today's first successful sample. Missing readings show a dash. The app ships both Intel and arm64 slices, with runtime testing on Intel only.
