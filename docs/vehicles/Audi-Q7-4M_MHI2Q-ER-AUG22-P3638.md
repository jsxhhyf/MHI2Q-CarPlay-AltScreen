# Audi Q7（4M）· MHI2Q_ER_AUG22_P3638

本项目（MHI2Q-CarPlay-AltScreen）里唯一一台自己上车做过的车。整理于 2026-10-26，依据只有本仓库 `er-*` 分支上的提交和代码差异；车上日志、备份不在仓库里，文中凡是没有提交记录佐证的都标了 **[未记录]**。

## 1. 车辆档案

| 项 | 值 | 来源 |
|---|---|---|
| 车型 | Audi Q7（4M） | 车主确认（2026-10-26） |
| 年款 | **[未记录]** | — |
| VIN / MU 号 | **[未记录]** | — |
| 车机固件 | `MHI2Q_ER_AUG22_P3638`（欧洲区 ER，AUG22） | 提交 `399a89c` |
| 手机 | 两台 iPhone：iOS 27.0（24A446）、iOS 27.1 beta（24B5099f） | 提交 `8c49daf` |
| 上游基线 | V3.7Fix3 → V3.7Fix4 → V3.7Fix6 | 各提交 |
| 工作时间 | 2026-10-13 18:28 至 2026-10-14 18:08（+1100） | git |

**关键结论：P3638 不能直接用上游 CN 版。** 有三处差异要单独处理：`libairplay` 的两处结构体偏移、`dio_manager.json` 里没有 RGI 消息数组、仪表视频 URL 拿不到转向卡片。下面逐个说明。

## 2. 分支与测试包

所有 ER 改动只在远端分支上，本地 `main` 是上游原样。看代码要先 `git switch <分支>`。

```mermaid
flowchart LR
  F4[v3.7-fix4] --> A["er-p3638-fix4<br/>399a89c 两处偏移<br/>V3.7Fix4-ER-P3638-TEST"]
  A --> B["er-rgi-dev<br/>3874a75 / 3ef8d66<br/>clang rgi_meta + Identify 登记"]
  B --> C["er-rgi-test1<br/>0df3cb9<br/>RGI-TEST1 ✅ 实车 RGI"]
  C --> D["er-rgi-test1-nologo<br/>8cda47c<br/>关开机动画"]
  C --> E["er-rgi-test1-audi<br/>e8b1a56<br/>四环开机动画"]
  D --> G["er-rgi-card<br/>8c49daf + 7a7c356<br/>Fix4 CARD-NOLOGO"]
  F6[v3.7-fix6] --> H["er-rgi-card<br/>56f5c52<br/>Fix6 CARD-NOLOGO"]
  G --> H
```

| 绿菜单版本号 | 分支 / 提交 | 内容 | 上车情况 |
|---|---|---|---|
| （Fix3 上的 ER 测试版） | 不在仓库里 | 两处偏移 | ✅ 副屏可用（`399a89c` 的说明里提到） |
| `V3.7Fix4-ER-P3638-TEST` | `er-p3638-fix4` / `399a89c` | Fix4 + 两处偏移 | [未记录] |
| `V3.7Fix4-ER-P3638-RGI-TEST1` | `er-rgi-test1` / `0df3cb9` | + clang 版 rgi_meta、Identify 登记 RGI | ✅ RGI 实车验证（`e8b1a56` 的说明里提到） |
| `V3.7Fix4-ER-P3638-RGI-TEST1-NOLOGO` | `er-rgi-test1-nologo` / `8cda47c` | + 关闭第二屏开机动画 | ✅ 2026-10-14 中午时车上装的就是这版（`7a7c356` 的说明里提到） |
| `V3.7Fix4-ER-P3638-RGI-TEST1-AUDI` | `er-rgi-test1-audi` / `e8b1a56` | 开机动画换成四环 + CarPlay 图标 | [未记录] |
| `V3.7Fix4-ER-P3638-RGI-CARD-NOLOGO` | `er-rgi-card` / `7a7c356` | NOLOGO + 仪表请求基础 URL | [未记录] |
| `V3.7Fix6-ER-P3638-RGI-CARD-NOLOGO` | `er-rgi-card` / `56f5c52`（当前分支头） | 上一行合并到上游 Fix6 | **未上车**，OemMapStartupGate 在 ER 上没验证 |

所有测试包都只能装到 ER P3638，**不要装到 CN 车机**：两处偏移在 CN 上是错的。

## 3. 问题、分析、改动、验证

### 3.1 副屏起不来：`video_impl=0`，安全中止

- **现象**：用 CN 偏移时，副屏在 `NATIVE_111_ATTACH_STAGE` 报 `video_impl=0`，然后安全中止。
- **原因**：P3638 的 `libairplay` 和 CN 有两处内存布局不同。
  | 宏 | 文件 | CN | ER P3638 |
  |---|---|---|---|
  | `SCREEN_STREAM_VIDEO_IMPL_OFF` | `src/p1404_cockpit_native.c` | `0x38` | `0x48` |
  | `SERVER_PROCESS_FRAMES_TIMEOUT_OFF` | `src/p1404_private111_backend.c` | `0x1c8` | `0xc8`（ER 的 server 对象只有 8+216 B） |
- **改动**：改这两个宏，各加一条注释写明 CN 值（`399a89c`）。
- **验证**：
  - 两处偏移在 V3.7Fix3 上先改过一版，实车副屏可用。
  - 在 Fix4 上重做：Debian clang/lld 19.1.7 不改源码重编，结果和官方 Fix4 `.so` 逐字节一致；ER 版和官方版只差这两条指令。
  - 合并到 Fix6 后：不改源码重编，和官方 Fix6 `.so`（`1f7c1c0d…`）逐字节一致；ER 版去掉地址后只差两条立即数（`#456→#200`、`#56→#72`）和 URL 字符串，导出符号、NEEDED 都一致。
- **结论**：ER 固件的结构体偏移不能沿用 CN 的。换固件版本要先核对这两处偏移，再做别的。

### 3.2 RGI 没有转向数据：ER 的 dio_manager 不登记 RGI 消息

- **原因**：iPhone 只收发配件在 Identify（`0x1D01`）里声明过的消息，声明在参数 6（配件发出）和参数 7（配件接收）里。CN 上，安装脚本 `altscreen_v33_rgi_config.sh` 往 `dio_manager.json` 里补 `0x5200..0x5204`，dio_manager 再据此生成这两份列表。**ER P3638 的 `dio_manager.json` 里根本没有这两个数组**，所以 iPhone 不会发 RGI。
- **改动**（`3874a75`）：
  - `rgi_native/src/routeguidance/rgd_identify.{c,h}`：在发出去的 Identify 帧里，参数 6 补 `0x5200`、`0x5203`，参数 7 补 `0x5201`、`0x5202`、`0x5204`，和配置脚本写的是同一组 ID。已有的 ID 不动，所以 CN 车上帧逐字节不变；帧或列表格式异常就整帧不改。
  - `rgd_identify_patcher`：先补 `0x001E` 组件（RouteGuidanceDisplayComponent），再补消息 ID。原始帧按 200 字节一段写进日志，还记录改前改后的消息列表，供离线测试用。
  - 记录 IdentificationRejected（`0x1D03`）里 iPhone 拒绝的参数 ID，只写日志，不消费这条消息。
  - `hook_framework.c` 的 Decode 兜底：原厂 Decode 拒收、但有模块在 `msg_filter` 里显式列出的消息，原始帧照样分给模块；原厂的返回值不变，被拒收的帧不进状态处理。原因是 ER 的 dio_manager 没登记这些消息，Cinemo 可能拒收它们。
  - `altscreen_v33_rgi_config.sh`：5 个键都没有数组时返回 `NO_ARRAYS`，不改 json，输出 `V33_RGI_CONFIG=UNCHANGED state=NO_ARRAYS registration=identify_hook`，verify 判通过。只缺一部分仍然判 `INVALID`。
- **验证**：主机测试 `test_rgd_identify`（ASan/UBSan）、`test_rgd_patcher`、`test_rgi_config`（含 ER 的 `dio_manager.json`）都通过；RGI-TEST1 实车 RGI 可用。
- **结论**：ER 上 RGI 要靠 hook 直接改 Identify 帧，不能靠改 `dio_manager.json`。

### 3.3 没有 QNX SDP 也要能编 rgi_meta

- **原因**：官方 `libcarplay_rgi_meta.so` 用 QNX SDP（GCC 8.5）编译，要改 RGI 必须能自己编。
- **改动**（`3874a75`）：
  - `rgi_native/qnxshim/`：QNX 6.5 兼容头文件。每个布局和常量都从官方 SDP 版 `.so` 里取，注释写明出处。Linux 上的值有好几处是错的，比如 `ENOTCONN=257`、`sockaddr_in` 带 `sin_len`、`O_CREAT=0x100`。
  - `rgi_native/qnxrt/aeabi_div.c`：静态链接 `__aeabi_idiv/idivmod/uldivmod`，内部只用官方版已经导入的无符号除法；有 qemu ARM 测试。
  - `Tools/build_rgi_meta_clang.sh`：clang 19 + lld，`-nostdinc`，在 docker 镜像 `altscreen-clang19:local` 里编。
  - `Tools/compare_rgi_meta_abi.py`：和官方版逐项对比导出、导入、符号版本、DT_NEEDED、ARM ABI 属性、每个同名数据对象的大小（`g_fw` 0x570、`g_rgd` 0x15498）。
- **验证**：Fix4 上的产物 `381b7511…` 和 Fix6 上的产物 `e687060a…` 都可复现，ABI 对比 PASS；未改源码的官方 Fix6 也 PASS；`test_qnxrt_aeabi` PASS。
- **注意**：`er-rgi-dev` 的 `.gitignore` 末尾放行了 `rgi_native/tests/` 下的测试。上游不发布测试，往上游提 PR 前要删掉这一段。

### 3.4 第二屏开机动画（NOLOGO / AUDI）

- **NOLOGO**（`8cda47c`，从 `0184c68` cherry-pick 过来，原提交不在仓库里）：`start_vehicle.sh` 启动 mirror 程序时带上 `ALT111_MIRROR_RESTART_REASON=sidecar_abnormal`。程序只用这个变量决定跳过内嵌开机动画，mirror 二进制不变，脚本自己的 `RESTART_REASON` 也不受影响。
- **AUDI**（`e8b1a56`）：开机动画从 137 帧换成 75 帧（2.5 秒）：黑底，四环依次淡入，CarPlay 图标随后淡入，再照常用 550 ms 淡出到 CarPlay 画面。
  - 没重新编译：在 release 版 mirror 程序的 `.rodata` 里原位替换 `ALTLOGO1` 素材槽（偏移 67736，槽长 3016439，新素材 1419212，余下补零）。程序大小和 ELF 布局都不变。
  - 验证：用没改过的 `startup_logo.cpp` 在主机上解析补丁后的整个槽，75 帧全部能解码，像素 CRC32 `f7ae1f1b`，和设计稿一致。
  - 工具：`mirror_display/tools/build_audi_carplay_logos.py`、`patch_startup_logo_slot.py`、`assets/carplay_icon_124.png`。
  - 只在 `er-rgi-test1-audi` 上，**没带进 `er-rgi-card`**。卡片版用的是 NOLOGO。

### 3.5 仪表地图上没有 Apple 的转向卡片

- **现象**：一位欧洲网友用上游 Fix4 开 CarPlay 导航，仪表地图顶部有转向卡片（箭头 + 距离 + 路牌），我们这台车没有。
- **分析**：卡片是 iPhone 画进 type111 仪表视频里的，不是仪表根据 BAP 画的：字体、蓝色 Autobahn 路牌都是 Apple 地图的样式。底栏的「● A93」才是我们发的 FctID 19。showUI 一直请求 `maps:/car/instrumentcluster/map`，而 iOS 27 把仪表画面分成三种：`/map` 只有地图，`/instructioncard` 只有卡片，基础的 `maps:/car/instrumentcluster` 是地图加卡片。车上两台 iPhone 都是 iOS 27。
- **改动**（`8c49daf`）：`altscreen_core.h` 里的 `CP_ALT_CLUSTER_MAP_URL` 去掉 `/map`，查询参数原样保留（`maneuverLayout` 仍为空，和欧洲那台车一样）；`build_qnx_arm.sh` 里的运行时标记同步改。
- **验证**（编译层面）：不改源码重编，和车上的 ER `.so`（`e17214b0…`）逐字节一致；改后大小不变（338476 B），反汇编 53765 行指令一致，dynsym、NEEDED 一致，字符串只差这一条，`.rodata` 少 4 字节。
- **实车效果**：[未记录]。有没有出现卡片、地图是否被卡片挤压，都还没确认。

### 3.6 合并上游 V3.7Fix6（`56f5c52`）

- 上游从 Fix4 以来的改动：111 数据端口固定为 6031；LTE 换 IP、ECM 拨号时的防火墙规则；冷启动时等原车仪表地图就绪（OemMapStartupGate）；RGI 车道缓存修复；新开屏视频；绿菜单精简为三项。
- 冲突处理：
  - 绿菜单版本号改为 `V3.7Fix6-ER-P3638-RGI-CARD-NOLOGO`。
  - `build_rgi_qnx.sh`、`build_rgi_meta_clang.sh` 的源文件列表同时包含 `rgd_identify.c`（ER）和 `oemmap/oem_map_gate.c`（上游）。
  - 三个二进制和 `SHA256SUMS-SD.txt` 重新生成。
- ER 改动原样保留，和 Fix4 上的差异逐行一致：两处偏移、基础 URL、Identify 登记、`NO_ARRAYS`、NOLOGO。
- 二进制来源：
  - `universal/libcarplay_altscreen.so`：`939b42a0…`，自己编译。
  - `rgi_meta/libcarplay_rgi_meta.so`：`e687060a…`，可复现。
  - HMI jar、mirror 程序和它们的 BUILD_INFO：取自官方 `V3.7Fix6.zip`，因为 tag 里只有源码。
  - `hmi/BUILD_INFO.txt`：三处哈希改成 ER 二进制的。
  - `SHA256SUMS-SD.txt`：和官方 Fix6 包只差 ER 相关的 7 项。
- **风险**：OemMapStartupGate 等 ER HMI 的 `MapKombi.isInitialized()` 返回真，**没有超时**。ER 上还没验证；如果 ER 的 HMI 上它一直不返回真，冷启动后第二屏就一直不请求画面。

## 4. 待确认

1. 年款、VIN、MU 号、仪表类型和布局（经典 / 运动 / 宽屏）。
2. `V3.7Fix6-ER-P3638-RGI-CARD-NOLOGO` 上车：冷启动后第二屏能不能出来（OemMapStartupGate），转向卡片有没有出来。
3. `RGI-TEST1-AUDI` 和 Fix4 版 `RGI-CARD-NOLOGO` 有没有装过、效果如何。
4. Fix3 上的 ER 测试版和 `0184c68`（`er-p3638-fix4-nologo`）不在本地仓库里；要留档的话，从当时的工作目录或卡上找回来。
5. 车上的原车备份、安装日志、`IdentificationRejected` 日志、Identify 原始帧 hexdump，都要从 SD 卡拷回来存档。

## 5. 以后再碰 ER 固件的检查顺序

1. 看固件 train。不是 `MHI2Q_ER_AUG22_P3638` 的话，先核对 `libairplay` 的两处偏移，不要直接装本文的包。
2. 看 `dio_manager.json` 有没有 RGI 数组。没有的话，确认安装输出是 `state=NO_ARRAYS registration=identify_hook`，日志里没有 `IdentificationRejected`。
3. 编完先做「不改源码重编 = 官方二进制」的逐字节核对，再比 ER 版的指令差异，差异要和预期完全一致。
4. 每个测试包用独立的绿菜单版本号，并写进 `SHA256SUMS-SD.txt`。

## 6. 归位：`vehicles/q7-p3638/`（2026-12-14）

按 [MHI2Q 统一方案](../mhi2q-mib-unification.md) 5.3，把 `er-rgi-card`（`56f5c52`）的载荷做成 M.I.B. 安装器的适配。`er-*` 分支不删。

- **临时 id `q7-p3638`**：MU 号没记录，`mu<MU>` 起不了名；probe 读到 MU 后改名。
- **原生库可复现**：`vehicles/q7-p3638/build_native.sh` 在 `main` 源码上打 3 个补丁（01 libairplay 偏移 + 仪表基础 URL；02 Identify 登记 + clang shim；03 退回 292 mm 面板尺寸，因为车上跑的是改尺寸前的代码），Docker `altscreen-clang19:local`（Debian clang/LLD 19.1.7）编出的 `libcarplay_altscreen.so`（`939b42a0…`）、`libcarplay_rgi_meta.so`（`e687060a…`）和 `er-rgi-card` 逐字节一致 [Mac]。
- **HMI jar 原样带**：`hmi/src` 和 `er-rgi-card` 一致，但重编要 P3638 的原厂 lsd 类（`ref/q7-p3638/lsd-stock.jar`，从备份的 `/ifs/lsd.jxe` 转），现在没有；`build_hmi.sh` 没跑通过 [未验证]。
- **profile 不能装，故意的**：
  1. 没有 `fp` 行。P3638 原厂文件指纹从没记录，不编造；没有 `fp` 时安装器选不中这个 profile，`check`/`install` 会拒绝。补法：下次上车用 survey 卡（`tools/build_package.py --survey`）跑 probe，把报告里 `/ifs/lsd.jxe`、`lsd.sh`、`libairplay.so`、`libnvss_video.so` 等的 sha256 填成 `fp` 行。
  2. Toolbox 安装器还改 `/mnt/system` 下四个文件；主人定了「学 MHI2，不碰 `/mnt/system`」，各项替代做法见第 7 节。
- **旧 Toolbox/GEM 方式**：`package/Toolbox/` 原样保留，在 profile 补齐之前它仍是 Q7 唯一能装的方式；车上若装过 Toolbox 版，换 M.I.B. 版之前先用 Toolbox 的 `RESTORE ORIGINAL` 还原。

## 7. 不碰 `/mnt/system`：Toolbox 四处改动的替代（2026-12-14）

主人定的规矩：学 MHI2（`~/Repos/MHI2-CarPlay-AltScreen/vehicles/mu1438/mu1438.profile` 开头写明「nothing on /mnt/system」），Q7 的 M.I.B. 版不往 `/mnt/system` 写任何文件。Toolbox 安装器（`er-rgi-card` 的 `altscreen_install_transaction.sh`、`start_mmi_cockpit_carplay_rx_test.sh`）改了下面四处，逐项处理如下。

| Toolbox 改的 | 作用 | M.I.B. 版怎么做 | 现状 | 依据 |
|---|---|---|---|---|
| `/mnt/system/etc/pf.conf` 加 6031 放行 | 放行 iPhone→车机的 111 视频流 | **不加**。hook 自带运行时回退 | 现在就能用 | 见 7.1 |
| `/mnt/system/etc/eso/production/dio_manager.json` | 登记 RGI 消息 | **不改**。P3638 没有 RGI 数组，Toolbox 本来也不改（`NO_ARRAYS`） | 现在就能用 | 3.2 节 [已验证，实车日志] |
| `/mnt/system/etc/eso/production/smartphone_integrator.json` 加 LD preload | 让 `dio_manager` 加载两个 hook 库 | 改成给 `/mnt/app/eso/bin/apps/dio_manager` 嫁接一个 `DT_NEEDED`（MHI2 做法） | 缺原厂 `dio_manager` + 一个原生补丁 | 见 7.2 |
| `/mnt/system/etc/boot/startup.sh` 加自启动块 | 开机拉起 `stream_supervisor.sh` | 改成 hook 库在 CarPlay 进程里拉起（MHI2 `cluster_supervisor` 做法） | 缺一个原生补丁 | 见 7.3 |

结论：防火墙和 `dio_manager.json` 两项现在就不需要 `/mnt/system`；加载和自启动两项能做到，但要 probe 拿回原厂 `dio_manager` 并加原生补丁，**这次没有硬做**，原因见 7.4。

### 7.1 6031 端口：不需要 `pf.conf`

- **谁用 6031**：iPhone 经 `carplay0`（跨设备）连车机上 hook 开的 111 数据端口，不是本机回环。`native/altscreen_hook/p1404_firewall.h:19-23` 定义 `P1404_ALT111_FIXED_DATA_PORT 6031u`；规则是 `pass in quick on carplay0 proto tcp from any to any port = %u keep state`（`native/altscreen_hook/p1404_firewall.c`）[已验证，读源码]。本机回环的只有 RGI 总线 `127.0.0.1:19810`（`native/rgi_native/src/framework/bus_protocol.h:58`）和镜像租约（`native/mirror_display/src/stream_supervisor_lease.h:27`），回环不过 pf，不用放行。
- **没有静态规则时**：`native/altscreen_hook/p1404_private111_backend.c:615-650` 先查 `/etc/pf.conf` 里有没有 6031 静态规则；没有就记 `mode=dynamic_fallback ... reason=static_rule_not_loaded`，改开临时端口，用 `pfctl -sr` 取当前规则、插入只放行这个端口的一条、`pfctl -f /tmp/carplay_alt111_pf_<pid>_<port>.conf` 加载，流关掉时撤掉。全在内存和 `/tmp`，不落盘 [已验证，读源码]。`er-rgi-card` 的安装器自己也把「没有静态规则」当成可接受（`firewall=runtime_fallback`，`STATIC_FIREWALL_RULE_ABSENT` 只是 WARN）[已验证，读源码]。
- **Q7 上跑过**：Fix4 那几版实车包（`399a89c`、`0df3cb9` RGI-TEST1、`7a7c356`）还没有固定 6031，只走运行时规则，实车可用 [推断：由实车可用推出，当时日志没逐行核对这一项]。
- **代价**：上游加固定 6031 是为了两个已知问题：`97a4ba5`（冷启动时 `pfctl` 超时导致仪表黑屏）、`5afac40`（LTE 换 IP 重载规则时仪表流被切断）。不写 `pf.conf` 就回到这两个风险 [推断，Q7 上没复现过]。
- **以后可选的更稳做法（MHI2 patch 01 思路）**：把 111 端口换成原厂 `carplay0` 规则已经放行的端口（MHU1438 是 6000，见 `~/Repos/MHI2-CarPlay-AltScreen/docs/altscreen-vc-package.md:29-36`），既不写 `pf.conf` 也不在运行时跑 `pfctl`。P3638 放行哪些端口不知道 [未验证]，要 probe 的 `pf-rules`（`pfctl -sr`）和 `copy /etc/pf*.conf` 结果（`package/probe.list:44,73-74`）定。

### 7.2 hook 加载：嫁接 `dio_manager`，不改 `smartphone_integrator.json`

- 宿主进程是 `dio_manager`（每次连手机由 `smartphone_integrator` 拉起；`native/altscreen_hook/p1404_abi.h:24-40` 默认路径 `/mnt/app/eso/bin/apps/dio_manager`）。
- MHI2 做法：`~/Repos/MHI2-CarPlay-AltScreen/vehicles/mu1339/native/tt_patch_loader.py` 把编译机留下的 `DT_RPATH` 标签和字符串改成一条额外的 `DT_NEEDED`，补丁锁定原厂哈希；补好的 `dio_manager` 作为 profile 最后一条 `put`，`old` = 原厂 sha（`mu1339.profile:29`）。文件在 `/mnt/app`，引擎允许写（`package/altscreen.sh:231`），`restore` 会放回原厂文件。
- Q7 的问题：
  1. 没有 P3638 原厂 `dio_manager`，补不了也算不出 `old` 哈希。probe 会 `hash` 和 `copy` 它（`package/probe.list:14,85`）。
  2. 只有一个空位，Q7 要加载两个库（`libcarplay_altscreen.so`、`libcarplay_rgi_meta.so`）。要么让 `libcarplay_altscreen.so` 启动时 `dlopen` 后者（原生补丁 04），要么找第二个空位 [未验证，要看原厂二进制]。

### 7.3 自启动：hook 拉起 supervisor，不改 `startup.sh`

- Toolbox 的块（`start_mmi_cockpit_carplay_rx_test.sh:493-509`）：开机时若有 `/mnt/app/root/carplay-altscreen/state/basevideo3.enabled`，后台跑 `stream_supervisor.sh`。`stream_supervisor.sh` 本身只是等 hook 写出 `/tmp/altscreen-private111.stream-ready` 再跑 `start_vehicle.sh` [已验证，读源码]。也就是说真正的触发点本来就是 hook。
- MHI2 做法：hook 库从 CarPlay 进程里拉起 `cluster_supervisor.sh`，随 CarPlay 父进程退出（`mu1438.profile`）。MHI2Q 的 hook 现在只 `spawnl` 了 dmdt（`p1404_cockpit_native.c:463-469`），没有拉 supervisor，所以要加原生补丁（与 7.2 的补丁 04 合并）：hook 首次进入 111 流程时、`basevideo3.enabled` 存在才 spawn `stream_supervisor.sh`，带单实例锁。
- 另一条路（HMI jar 开机就被 J9 加载）也行，但 `build_hmi.sh` 要原厂 lsd 类，现在编不了。

### 7.4 为什么这次没硬做

- 7.2 没有原厂 `dio_manager` 就做不出可安装的文件；编造哈希违反「fp 不编造」。
- 补丁 04 会改 `libcarplay_altscreen.so`，它就不再和实车验证过的 `er-rgi-card` 逐字节一致（`939b42a0…`）。在没有上车验证前，宁可让 profile 保持「不能装」，也不放一个没测过的库。
- profile 本来就没有 `fp` 行，安装器选不中它，所以现在不完整不会误装。

### 7.5 下次上车要做的（survey 卡，只读）

1. probe 报告里取：`dio_manager`、`smartphone_integrator`、`/ifs/lsd.jxe`、`libairplay.so`、`libnvss_video.so` 的 sha256 → `fp` 行和 `dio_manager` 的 `old` 哈希。
2. `files/` 里的 `dio_manager` 放到 `ref/q7-p3638/`，给嫁接脚本用；`/etc/pf*.conf` 和 `pf-rules` 决定是否换端口（7.1）。
3. `files/` 里的 `startup.sh` 和 `production/*.json` 看车上是不是还留着 Toolbox 的改动（`# BEGIN ALT111 BASEVIDEO3 AUTOSTART`、`altscreen_preload`）。

### 7.6 和 Toolbox 版的差别、回滚
## 6. 以后怎么办（主人，2026-12-14）

| | Toolbox 版 | M.I.B. 版（本目录） |
|---|---|---|
| 写 `/mnt/system` | 4 个文件 | 无 |
| 防火墙 | 静态 6031（开机加载） | 运行时临时规则（只在内存） |
| hook 加载 | LD preload（json） | `dio_manager` 嫁接（`/mnt/app`） |
| 自启动 | `startup.sh` | hook 拉起 |
| 回滚 | Toolbox `RESTORE ORIGINAL` | M.I.B. 里 AltScreen VC → `restore`（按安装记录放回 `/mnt/app` 原文件；新增文件移进备份目录改名 `.disabled`，`package/altscreen.sh:326-336`），`/mnt/system` 无需回滚 |
这套 Toolbox/GEM 方案（`package/Toolbox/`、`er-*` 分支）原样保留，不改造成 M.I.B. 适配。以后再遇到 Q7 或相近的 MHI2Q ER 固件，用 M.I.B. 从零开发成 `vehicles/<id>/` 适配；M.I.B. 版在车上可用之后，删掉这套 Toolbox 方案。见 [MHI2Q 统一方案](../mhi2q-mib-unification.md) 5.3。

- 车上装过 Toolbox 版的，先用 Toolbox `RESTORE ORIGINAL` 去掉那 4 处改动，再装 M.I.B. 版；不然 LD preload 和 `dio_manager` 嫁接会让 hook 加载两次。
- 运行时防火墙规则断电即失，没有要回滚的东西。
曾经试过的移植（`vehicles/q7-p3638/`，补丁 01–03 可逐字节复现 `er-rgi-card` 的两个库）留在 tag `archive/q7-p3638-mib-port`，只作参考。
