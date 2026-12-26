# MenuLite

[English](README.md) | [简体中文](README.zh-CN.md)

[![CI](https://github.com/0x01111/MenuLite/actions/workflows/ci.yml/badge.svg)](https://github.com/0x01111/MenuLite/actions/workflows/ci.yml)
[![Platform](https://img.shields.io/badge/platform-macOS%2012%2B%20(Universal)-blue.svg)](#兼容性)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

轻量级双语 AppKit 菜单栏系统监控工具，支持 **macOS 12+**（Intel 与 Apple Silicon 通用二进制）。无外部运行时、无需 sudo、无独立后台守护进程。监控数据完全留在本地，仅手动或开启自动检查更新时会访问 GitHub。

![MenuLite 主题预览](docs/themes.png)

---

## 快速开始

### 方式一：下载预编译安装包
1. 前往 [GitHub Releases](https://github.com/0x01111/MenuLite/releases) 下载 **`MenuLite-*-Universal.dmg`**（或 `.zip`）。
2. 打开 DMG，将 **`MenuLite.app`** 拖入 **应用程序（Applications）**。
3. 启动 **`MenuLite.app`**。由于采用本地临时签名（未公证），首次打开如遇 Gatekeeper 提示，请右键 **`MenuLite.app`** → **打开**。

### 方式二：源码构建并安装
依赖：macOS 12 及以上，安装 macOS SDK 与 Swift 编译器（`xcode-select --install`）。

```sh
git clone https://github.com/0x01111/MenuLite.git
cd MenuLite
./test.sh
./build.sh
cp -R build/MenuLite.app /Applications/
open /Applications/MenuLite.app
```

运行 `./package.sh` 可构建并校验 Universal DMG、ZIP 和 SHA-256 校验文件（输出到 `build/`）。

---

## 使用说明

打开 `MenuLite.app` 后点击菜单栏中的 **CPU / RAM** 查看详情，或从菜单打开 **「监控与设置」**（双击已运行的应用也会唤醒设置窗口，全局只保留一个实例）。没有 Dock 图标，退出请使用菜单底部的退出项。

### 菜单栏定制
- **显示字段与刷新间隔**：可自由勾选显示字段及 **1 / 3 / 5 / 10 秒** 刷新间隔（默认 **3 秒**），设置自动保存。
- **双行紧凑显示与 CPU 迷你图**：两个开关可独立控制；只选一个字段时保留单行；迷你图显示最近 16 次整机 CPU 样本。
- **排序、图标与字号**：在「监控与设置」中拖动已启用的字段调整顺序，支持切换图标标签及调整单行字号（双行保持 9 pt）。
- **配色主题**：可选系统、青绿、海蓝、紫罗兰、玫红、琥珀。默认开启 CPU 高负载变色（整机达到 75% 显示橙色，90% 显示红色）。

### 监控与设置（v1.0.0）
- **历史趋势**：支持最近 5、15、60 分钟的 CPU、内存、网络和磁盘曲线（橙色表示上传或写入）。数据仅保存在内存中，重启后清空。
- **应用与连接**：每 3 秒统计一次，按应用包合并 Helper，独立进程按名称分组。进程 CPU 以单核满载为 100%，RSS 可能重复计算共享页；TCP 仅统计可读的已建立连接数，不保存端点或通信内容。
- **通知提醒（默认关闭）**：开启后需授予系统通知权限。CPU 和温度超过阈值持续 30 秒才提醒；低电量仅在电池供电时提醒；每种提醒至少间隔 15 分钟。温度提醒依赖 SmartFan。
- **检查更新（默认关闭）**：可手动检查或每天检查一次 GitHub Releases。先确认再下载，校验发布者 Ed25519 签名与版本后原子替换应用并重新打开。

### 电池、SSD 与可选 SmartFan
- **电池**：显示满充容量与设计容量比值（可能超过 100%）、循环次数和电池端功率（正值充电、负值放电，接电时为零不代表整机不耗电）。
- **NVMe SSD**：每 5 分钟原生读取首个支持的内置 NVMe SMART 信息（无需安装 `smartctl`），显示已用比例估算、严重警告位掩码及相对本地当天首次成功采样的写入量。
- **温度与风扇（可选）**：只读 `/var/run/smartfan_state.json`（由可选的 [SmartFan](https://github.com/0x01111/SmartFan) 提供），未安装或数据超过 15 秒显示横线。MenuLite 不写入 SMC。

### 登录时启动
建议先将 `MenuLite.app` 放入 `/Applications` 再勾选 **「登录时启动」**。
- **macOS 12**：写入 `~/Library/LaunchAgents/io.github.0x01111.MenuLite.plist`，移动或删除应用前请先取消勾选。
- **macOS 13 及以上**：使用 `SMAppService`，系统可能要求在登录项设置中确认。

---

## 数据口径

- **CPU**：主面板使用所有逻辑核心忙碌占比（整机满载为 100%）；进程列表按单核满载为 100%，多线程可超过 100%。
- **内存**：按活跃页 + 联动页 + 压缩器所占物理页估算，与活动监视器口径可能略有差异。
- **网速**：汇总活动的 `en*` 接口，跳过 VPN 虚拟隧道。首次采样与唤醒后需等待一个周期。
- **磁盘 I/O**：汇总 `IOBlockStorageDriver` 设备计数器（可能含外接盘或虚拟设备），新接入设备的首个样本不计入差值。

---

## 隐私与卸载

- 曲线仅保存在内存中，设置与当天 SSD 计数基线保存在本机偏好设置。
- **不上传任何监控数据**；仅手动或开启自动更新检查时访问 GitHub。
- **卸载**：如已开启登录自启请先取消勾选，从菜单栏退出 MenuLite，再删除 `/Applications/MenuLite.app`。

---

## 发布签名

发布机将 Ed25519 私钥保存在仓库外。运行 `SIGN_RELEASE=1 ./package.sh` 可构建、签名并验证 Universal ZIP 及更新防篡改测试。发布时必须同时上传 `.zip` 与同次构建生成的 `.zip.sig`。更新包签名与 Apple 公证是两项独立的验证。

---

## 兼容性

- 需要 **macOS 12+**。
- 安装包为 **`x86_64` + `arm64`** 通用二进制。
- 实机验证环境为 Intel Mac（macOS 12.7.6）；Apple Silicon 机型可能缺少部分电池或 NVMe 指标，温度和风扇依赖兼容的 SmartFan 守护进程。
- 采用本地 ad-hoc 签名，未经过 Apple 公证。

## 开源协议

[MIT](LICENSE)
