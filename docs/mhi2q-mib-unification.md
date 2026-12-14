# MHI2Q 改用 M.I.B.，和 MHI2 仓库统一：可行性与方案

日期：2026-12-14。起因：新车 Audi B9，`MHI2Q_ER_AUG22_P4212` / MU1177。主人要求「这次我想用MIB来搞和MHI2的车型统一起来」。

标记：**[已验证]** 读过源码、文件或在 Mac 上跑过；**[社区]** M.I.B. wiki、兼容表等第三方说法；**[推断]** 由已知事实推出、没直接核对；**[未验证]** 需要上车或拿到原厂文件才能确认。

参考仓库（只读）：`~/Repos/MHI2-CarPlay-AltScreen`，下文简称 MHI2 仓库。M.I.B. 源码：`Mr-MIBonk/M.I.B._More-Incredible-Bash` V3.8.0（提交 `0e04189`），wiki 同名仓库的 `.wiki`。

## 1. 结论

- **M.I.B. 能装 P4212/MU1177 的可能性高，但没有本车实证。** M.I.B. 的补丁兼容表列了 `MHI2Q_ER_AUG22_P4212_MU1177`（AUDI / EU / A4/A5/Q5/Q7）[社区]；wiki 说 MHI2Q 和 MHI2 是「1:1 identical hardware and compatible」[社区]；M.I.B. 脚本里有专门的 `*MHI2Q*` 分支 [已验证，读源码]。本仓库和 MHI2 仓库都没有人在 MHI2Q 上装过 M.I.B. [未验证]。
- **第一次上车只做四件事：装 M.I.B.、备份、probe、拉日志。** 不打补丁、不装 SSH、不装 AltScreen。卡由 `tools/build_package.py --survey` 生成，GEM 里只有 probe 和 logs 两个按钮 [已验证，Mac]。SSH 放到第二次上车（主人已定，见 5.5）。
- **备份要挑选项。** M.I.B. 的整盘备份在 MHI2Q 上有一处没判型号（`backupplus -app` 直接读 `/dev/mnand0t177`），第一次只用「Backup」和「app.img to folder structure」，详见第 3 节。
- **仓库统一可以做，主要是归位，不需要重写。** 公共安装器、probe/logs 列表、GEM 菜单、打包脚本已经从 MHI2 仓库拿过来并改好（本 PR）；Q7 P3638 保持现有 Toolbox 方案不动，以后遇到 Q7 或相近固件再用 M.I.B. 从零开发（见 5.3）。第 5.5 节是主人已拍板的结论。

## 2. M.I.B. 支不支持 MHI2Q / P4212

| 依据 | 内容 | 标记 |
|---|---|---|
| wiki `MHI2-M.I.B.-patch-FW-compatibility-table.md` 第 49–53 行 | `MHI2Q_ER_AUG22_P3638_MU0916`、`_MU0917`、`MHI2Q_ER_AUG22_P4212_MU1177`、`P5092_MU1329`、`P5152_MU1329`，都是 AUDI / EU / A4/A5/Q5/Q7 | [社区] |
| wiki `Which-MIB2-units-are-supported?.md`「MHI2Q」一节 | Audi A4-A5-Q5-Q7 用 MHI2Q；和 MHI2「1:1 identical hardware and compatible」 | [社区] |
| `config/MIBCHECK` | `1 = MIB2 HARMAN High: MHI2 with FW higer MU ~400 or MHI2Q`：MHI2Q 归在 M.I.B. 支持的第 1 类 | [已验证] |
| `apps/backup` 第 74、158、390 行 | `if [[ "$TRAINVERSION" != *MHI2Q* ]]`：MHI2Q 上跳过 `MMX_fs0` 备份和 `fdisk mnand0` 分区表 | [已验证] |
| `apps/backupplus` `-mmx` | `# TODO: NOT ready` / `# check MHI2Q`，只打印 `MXX export not supported yet` | [已验证] |
| `apps/delnavdb` 第 31 行 | `MHI2Q unit not supported` | [已验证] |
| `apps/setlang`、`apps/settrain` | 有 `MHI2Q_ER_AUG22*` 分支；`settrain` 的目标 train 写死 `MHI2Q_ER_AUG22_P5092` | [已验证] |
| `metainfo2.txt` | 装 Launcher 走 SWDL，按硬件变体匹配，不按 train 拒装 [推断] | [推断] |

**判断**：M.I.B. 作者知道 MHI2Q，并且有意识地给它绕开了一部分功能，说明有人在 MHI2Q 上跑过。P4212/MU1177 在兼容表里，但兼容表是补丁口令表，只说明有人为这个版本做过 patch，**不等于**本仓库验证过 Launcher 安装、GEM 菜单和 `on -f mmx` 在这台车上可用 [未验证]。

**不要用的 M.I.B. 功能**（这次全部不碰）：

- `settrain`：改 train，改原厂。
- 补丁（`patch_unit_aio`）、SSH、`CarPlayMapsVC`（脚本写死 MU1440 的哈希，不适用）。
- `backupplus -app`（见下节）。

## 3. 备份：MHI2Q 上该选哪几项

M.I.B. GEM 菜单 `esd/Launcher-sda0.esd` 的备份项和在 MHI2Q 上的判断：

| GEM 里的项 | 脚本 | 读什么 | MHI2Q 上 | 第一次上车 |
|---|---|---|---|---|
| Backup（约 5 分钟） | `apps/backup` | 原厂 EEPROM/持久区、RCC 镜像、版本信息；MHI2Q 跳过 `MMX_fs0` | 有 MHI2Q 判断 [已验证，读源码] | **做** |
| backup plus → app.img to folder structure（10–20 分钟） | `backupplus -appf` | `on -f mmx cp -cr /net/mmx/mnt/app/*` 按文件拷 | 只读文件，不依赖分区号 [已验证，读源码] | **做**，这就是我们的「整盘」原厂系统 |
| backup plus → special folders（5–10 分钟） | `-sf` | efs-system、efs-persist、mmx persist、序列号 | 只读 | 不做（主人定：第一次只做上面两项） |
| backup plus → system folder（10–15 分钟） | `-sys` | `/mnt/system` | 只读 | 不做（同上；SSH 那一趟装之前再做，见操作手册阶段 6） |
| backup plus → app.img（10–20 分钟） | `-app` | `cat /dev/mnand0t177` | **没判 MHI2Q**，分区号是 MHI2 的；MHI2Q 上 `mnand0t177` 是不是 app 分区 [未验证] | **不做**，等 probe 的 `ls -l /dev` 看清分区再说 |
| backup plus → ALL（45 分钟以上） | 包含 `-app` | 同上 | 同上 | **不做** |
| MMX dump | `-mmx` | 未实现 | — | 不做 |

`-app` 只是读，不会写坏车机，风险在于读错分区得到一个没用的镜像、或者读不存在的设备卡住 GEM [推断]。所以第一次用按文件拷贝代替，`/mnt/app` 是我们以后唯一要改的地方（MHI2 规矩：`/mnt/system` 不动），按文件拷已经够恢复用。

## 4. MHI2Q 和 MHI2 的差别，对安装器和 probe 的影响

| 项 | MHI2（MHI2 仓库 mu1438，A4 B9 `MHI2_ER_AUG22_K3344`） | MHI2Q（本仓库） | 影响 | 标记 |
|---|---|---|---|---|
| 硬件 | MMX（Tegra）+ RCC，QNX 6.5 | wiki 说 1:1 相同；Q7 P3638 上 Toolbox 的 Tegra 二进制能跑 | `altscreen.sh` 的 `on -f mmx`、`/net/mmx/fs/sda0` 路径照用 | [社区]+[推断] |
| train 名 | `MHI2_ER_AUG22_*` | `MHI2Q_ER_AUG22_*` | 同属 AUG22 系列；profile 的 `train` 行照样写，认车只靠 `fp` 哈希 | [已验证] |
| 原厂文件路径 | `/ifs/lsd.jxe`、`/mnt/app/eso/lib/libairplay.so`、`/mnt/app/armle/lib/libnvss_video.so`、`/mnt/app/armle/lib/dll/ipod-drvr-iap2.so`、`/mnt/app/eso/bin/apps/dio_manager` | Q7 P3638 的 Toolbox 脚本用的是同一组路径 | probe.list 用同样路径，外加 MHI2Q 可能不同的位置（`ls -lR` 全列出来） | [推断，P4212 未验证] |
| libairplay 结构体偏移 | 以 MU1438 为准 | Q7 P3638 和 CN 版有两处不同（`SCREEN_STREAM_VIDEO_IMPL_OFF` `0x38→0x48`，`SERVER_PROCESS_FRAMES_TIMEOUT_OFF` `0x1c8→0xc8`） | probe 把 `libairplay.so` 整个拷回来，离线核对；P4212 的偏移 [未验证] | [已验证，P3638 档案] |
| `dio_manager.json` RGI 数组 | — | ER P3638 没有，靠 Identify hook | probe 拷 `/etc/eso/production/*` | [已验证，P3638 档案] |
| HMI 变体、仪表布局类 | `LayoutMIB2HighB9` / `LayoutMIB2HighB9Sport` | B9 很可能同名 | probe 拷 `lsd.jxe`、`jars/*`，离线搜布局类 | [推断] |
| 第二路视频输出 | NvSS output 1 | [未验证] | probe 拷 `libnvss_video.so`、显示配置 `/etc/system/config/*.conf` | [未验证] |
| 防火墙 | 原厂 pf 挡 6031，MHI2 用 6000 | [未验证] | probe 跑 `pfctl -sr`、拷 `pf*.conf` | [未验证] |
| M.I.B. 的 `MMX_fs0` 备份 | 有 | 跳过 | 备份用 `-appf` | [已验证，读源码] |
| 正在运行的进程 | aberbic：`cluster_runtime`、`dio_manager` | Q7 Toolbox：`carplay-alt111-mirror-display`、`maneuver_render`、`gal` | `altscreen.sh` 的 `busy()` 两边都认 | [已验证] |
| 校验工具 | aberbic 的 `altscreen-sha256`（QNX ARM ELF） | 应该能跑 [推断] | `altscreen.sh` 改成：跑不起来时 probe/logs 照样做、哈希写 `sha256-unavailable`；install/check/restore 直接拒绝 | [已验证，Mac 上模拟跑不起来的情况] |

### probe 读什么

`package/probe.list` 按 MHI2Q 调整过，内容分三类，全部只读：

1. **指纹（`hash`）**：以后 profile 的 `fp` 候选 —— `lsd.jxe`、`libairplay.so`、`dio_manager`、`smartphone_integrator`、`gal`、`libautoreceiver.so`、`libnvss_video.so`、`ipod-drvr-iap2.so`、`libNmeBaseClasses`、`libKD`、`lsd.sh`、`jars/*`、`production/*`、`startup.sh`、`lib-target/*`。
2. **结构（`cmd`）**：`uname -a`、版本文件、`ls /net`、`ls -l /dev`（看 mnand 分区，决定以后能不能用 `-app`）、`df -k`、`/proc/boot`、`pidin ar`（进程和启动参数，看 HMI 变体、显示服务）、`pidin -p dio_manager mem`、`pfctl -sr/-sn`、`ifconfig`、`ls -lR` 关键目录。
3. **原厂文件（`copy`）**：版本文件、`/etc/eso/production/*`、`pf*.conf`、`startup.sh`、`scripts/*`、`/etc/system/config/*.conf`、`lsd/*.sh|*.properties|*.txt`、上面的二进制、`jars/*`，最后是最大的 `lsd.jxe`。

拿回来以后离线要回答：train/MU、HMI 变体和仪表布局类（反编译 `lsd.jxe` 搜 `Layout*`）、`libairplay` 偏移、`dio_manager.json` 有没有 RGI 数组、NvSS 输出号、防火墙放行哪些端口、`/dev` 分区表。

## 5. 仓库怎么统一

### 5.1 目标结构（和 MHI2 仓库一致）

| 路径 | 内容 | 现状 |
|---|---|---|
| `package/altscreen.sh` | 公共安装器：probe / logs / check / install / restore | **本 PR 已加**（MHI2 0.2.6 引擎，版本 `0.2.6-q1`） |
| `package/probe.list`、`package/logs.list` | probe、logs 读什么 | **本 PR 已加**，按 MHI2Q 路径 |
| `package/mib/` | `custom.sh`、`command.sh`、GEM 菜单 `altscreen-vc.esd` | **本 PR 已加**（custom/command 与 MHI2 逐字相同） |
| `tools/build_package.py` | 自动发现 `vehicles/*/*.profile`，按哈希把载荷放上卡 | **本 PR 已加**，新增 `--survey` |
| `vehicles/<id>/<id>.profile` 等 | 每个适配一个目录 | 本 PR 还没有适配；`vehicles/mu1177/` probe 回来再建，现在不建载荷。Q7 P3638 不做成适配（见 5.3） |
| `docs/vehicles/*.md` | 每台车一份档案 | Q7 P3638 已有；本 PR 加 B9 P4212 |
| `ref/<车型>-<MU>-<train>/` | 本地证据，不进 Git | B9 用 `ref/b9-mu1177-p4212/` |
| `package/Toolbox/` | 旧的 Toolbox 方案（luka V3.7，main 上是上游原版） | 本 PR 不动；Q7 继续用它，M.I.B. 版可用后再删（见 5.3） |

### 5.2 新车 B9 P4212 放哪个 id

- 按 MHI2 规矩，适配 id 用 MU：**`vehicles/mu1177/`**，profile `id mu1177`、`train MHI2Q_ER_AUG22_P4212`。
- 先 probe。如果将来出现同 MU 不同 train 的车，指纹全对上就复用 `mu1177`，否则另起（例如 `mu1177-p5xxx`）。
- **方案选择要等 probe**：
  - 路线 A：照 MHI2 仓库，从 `vehicles/mu1438/`（同为 AUG22、A4 B9、带中控屏、VC）复制，用 aberbic 系载荷。理由：硬件 1:1、HMI 很可能同样是 `LayoutMIB2HighB9`；MHI2 仓库在 A4 B9 上已经跑通。
  - 路线 B：把 Q7 P3638 的 luka 系载荷（`er-rgi-card`）做成 profile。理由：同是 MHI2Q ER，`libairplay` 偏移和 RGI 处理已经在 MHI2Q 上验证过。
  - [推断] 倾向 A：安装器、打包、仪表布局读取都是 MHI2 那一套，统一才有意义；B 的价值主要在偏移和 Identify hook 的知识，可以当补丁移植进 A。
  - **已决定**：probe 回来再定，倾向 A。现在不建 `vehicles/mu1177/` 的载荷。

### 5.3 Q7 P3638 怎么处理

Q7 的代码在远端 `er-p3638-fix4`、`er-rgi-dev`、`er-rgi-test1*`、`er-rgi-card`（头 `56f5c52`）上，是 Toolbox V3.7 方案（`package/Toolbox/`），和 M.I.B. 安装器不兼容（安装器只认 profile + 载荷哈希）。

**已决定（主人）：Q7 现有方案不动。** 原话：「原来那辆Q7的解决方案可以不动，下次如果再遇到Q7或者相近的固件，可以使用MIB从零开始开发，等有MIB版本的解决方案之后就把现在这个Q7的解决方案删掉」。

1. `package/Toolbox/` 和 `er-*` 分支原样保留，Q7 P3638 继续用 Toolbox/GEM 方式装。
2. 以后遇到 Q7 或相近固件（MHI2Q ER），用 M.I.B. 从零开发成 `vehicles/<id>/` 适配（先上 survey 卡 probe，按 B9 的流程走），不从 `er-rgi-card` 搬。
3. M.I.B. 版在车上可用之后，删除现有 Q7 的 Toolbox 方案。
4. 之前试过把 `er-rgi-card` 搬成 `vehicles/q7-p3638/`（含补丁、可逐字节复现的构建脚本、不写 `/mnt/system` 的替代分析），已撤出本 PR，留在 tag `archive/q7-p3638-mib-port` 供参考。Toolbox 版改 `pf.conf`（6031）、`startup.sh` 的问题随之作废，不再处理。

### 5.4 从 MHI2 拿什么、改什么

| 部分 | 直接拿 | 要改 |
|---|---|---|
| `package/mib/custom.sh`、`command.sh` | 是，逐字 | — |
| `package/mib/altscreen-vc.esd` | 是 | 头注释改仓库名（已改） |
| `package/altscreen.sh` | 引擎照搬 | 已改：版本号后缀 `-q1`、校验工具跑不起来时只读模式继续、`busy()` 认 Toolbox 的进程 |
| `package/probe.list`、`logs.list` | 格式照搬 | 已改为 MHI2Q 路径，多读 Toolbox 的位置和 `/dev` |
| `tools/build_package.py` | 照搬 | 已改：默认载荷目录、`--survey`、没有 profile 时自动出 survey 卡 |
| `altscreen-sha256` | 用 aberbic bundle 里的那个 | 本仓库 `ref/` 没有 aberbic bundle，打包时用 `--payload ~/Repos/MHI2-CarPlay-AltScreen/ref/aberbic/out/bundle` |
| `native/patches`、`vehicles/mu1438/` 的 HMI 补丁 | probe 后决定 | 原厂类哈希锁定，P4212 的 `lsd.jxe` 不同就要重做 |
| 模拟器（QEMU MU1438） | 暂不拿 | 需要 P4212 固件镜像 |

### 5.5 已决定（主人，2026-12-14）

1. **第一次上车备份范围**：只做 Backup + `app.img to folder structure`。**不做 `-app` / ALL**（也不做 special folders、system folder）。
2. **适配路线**：probe 回来再定，倾向 A（从 MHI2 的 `vehicles/mu1438/` 复制）。现在不建 `vehicles/mu1177/` 的载荷。
3. **Q7 P3638**：保持现有 Toolbox 方案，不改造成 M.I.B. 适配；以后遇到 Q7 或相近固件，用 M.I.B. 从零开发成 `vehicles/` 适配；M.I.B. 版可用之后删除现有 Q7 的 Toolbox 方案（见 5.3）。`pf.conf` 的问题随之作废。
4. **新车 id**：`mu1177`。
5. **SSH**：以后要装，放在第二次上车（操作手册阶段 6，会改 `inetd.conf` 和 pf，写了回滚）。这次的勘察卡不装。

## 6. 风险和退路

| 风险 | 可能性 | 退路 |
|---|---|---|
| M.I.B. Launcher 在 P4212 上 SWDL 不认 | 低–中 [推断] | 软件更新会在开始前停下、不写车机；拔卡重启即可。不硬做，回来查 metainfo 变体 |
| 装完后 SVM 报 5F | wiki 说常见 [社区] | GEM 里的 SVM fix（wiki 安装页） |
| GEM 里看不到 m.i.b. 或 altscreen-vc | 中 | 退出再进 GEM；不行用 M.I.B. Advanced Settings → Run Custom Script（读 `MODE`，默认 probe） |
| `altscreen-sha256` 在 MHI2Q 上跑不起来 | 低 [推断] | probe/logs 照样做，哈希离线算 |
| backup 卡住 | 低 | 不按 BACK、不拔卡，等 30 分钟；仍不动就拍照、拔卡重启（只读操作，不会写坏车机） |
