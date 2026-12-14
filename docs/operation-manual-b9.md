# 操作手册：B9（MHI2Q_ER_AUG22_P4212 / MU1177）——第一次上车装 M.I.B.、备份、probe；第二次上车装 SSH

- 日期：2026-12-14
- 目标车：Audi B9 平台（具体车型 [待确认]），车机 `MHI2Q_ER_AUG22_P4212` / MU1177
- 第一次上车（阶段 1–5）**不改车机原厂功能**：只装 M.I.B.、备份原厂系统、跑 probe、拉日志。不打补丁、不装 SSH、不装 AltScreen
- 第二次上车（阶段 6）装 SSH：会改 `/mnt/system/etc/inetd.conf` 和 pf 防火墙配置，有回滚步骤。勘察卡本身不变、不装 SSH；阶段 6 只在同一张 M.I.B. 卡上加一把公钥（6.2）
- 格式照 MHI2 仓库 `docs/operation-manual.md`；背景和取舍见 [mhi2q-mib-unification.md](mhi2q-mib-unification.md)

| 标记 | 含义 |
|---|---|
| **[已验证]** | 本项目读过源码，或在 Mac 上跑过 |
| **[社区]** | M.I.B. wiki、论坛等第三方说法，本项目没复现 |
| **[未验证]** | 推断，或者谁都没在这台车上确认过 |

## 先看结论

1. M.I.B. 的兼容表列了 P4212/MU1177 [社区]，但本项目没人在 MHI2Q 上装过 M.I.B. [未验证]。装不上就停，不硬做。
2. 卡上只有 M.I.B. 本体 + 本仓库的 survey 卡：GEM 里 `altscreen-vc` 只有 `probe`、`logs` 两个按钮，卡上没有任何载荷和 profile [已验证，Mac]。
3. 备份只选「Backup」和「backup plus → app.img to folder structure」（主人已定）。**不选 `app.img` 和 `ALL`**（它们按 MHI2 的分区号读 `/dev/mnand0t177`，MHI2Q 上没核对），special folders、system folder 这一趟也不做。
4. 回来后证据全部放 `ref/b9-mu1177-p4212/`。
5. SSH 是第二次上车的事（阶段 6），等第一次的证据看完再去。

| 阶段 | 做什么 | 能不能撤销 |
|---|---|---|
| 1 | Mac 上做卡 | — |
| 2 | 装 M.I.B. | 装的是 GEM 菜单入口，不改原厂功能 [社区] |
| 3 | 备份 | 只读 |
| 4 | probe、logs | 只读 |
| 5 | 卡拿回 Mac，存证据 | — |
| 6（第二次上车） | 备份 system folder，装 SSH | 改 `inetd.conf`、pf；能回滚（6.5） |

## 全程通用规则

- **接电源维护器**，点火开、不着车，关空调、大灯、座椅加热。[社区]
- **全尺寸 SD 卡**（不要 microSD 加卡套），FAT32，**至少 32 GB**（按文件备份 `/mnt/app` 要好几 GB [未验证]）。插**左边 SD1 槽**。备一张卡。[社区]
- 脚本运行期间**不拔卡、不按 BACK、不熄火**。
- 屏幕上出现本手册没提到的提示：**停下，拍照，别重试**。
- Mac 上的命令在本仓库根目录跑。

### 车机的隐藏菜单怎么进

都在 **HOME 主页**按。B9 中控两侧是拨杆：左边往上是 NAV/MAP，右边往上是 RADIO、往下是 MEDIA。

| 菜单 | 按法 | 用途 |
|---|---|---|
| 红色工程菜单（REM） | 左拨杆往上（NAV/MAP）+ 右拨杆往下（MEDIA），按住 | 看版本、SD 卡刷写 |
| 绿色工程菜单（GEM） | 左拨杆往上（NAV/MAP）+ 右拨杆往上（RADIO），按住 | 运行 M.I.B.（装好之后才有） |
| 重启车机 | 左拨杆往上 + 右拨杆往上 + 按下旋钮，按住 | 装完之后重启 |

依据：M.I.B. wiki「hidden menus - key combinations」A4/A5/Q5 2017–2020 那一行的图示 [社区]；MHI2 仓库在 A4 B9（MHI2）上用过同样按法。MHI2Q 的 B9 上 [未验证]。冷启动后 GEM 可能要等约 5 分钟才进得去。

---

## 阶段 1：Mac 上做卡

### 1.1 下载 M.I.B.

- 版本：**M.I.B. V3.8.0**，<https://github.com/Mr-MIBonk/M.I.B._More-Incredible-Bash/releases/tag/V3.8.0>，下 Source code（zip）。本项目核对过的是提交 `0e04189` [已验证]。
- M.I.B. 本体不进 Git。下载的 zip 存一份到 `ref/b9-mu1177-p4212/mib/`。

### 1.2 格式化、解压

1. 磁盘工具：抹掉 SD 卡，名称 `MIB`，格式 **MS-DOS (FAT)**，方案 **主引导记录（MBR）**。
2. 把 zip 里那一层目录**里面的**内容全部拷到卡根目录。检查：

```sh
ls /Volumes/MIB/metainfo2.txt /Volumes/MIB/esd/Launcher-sda0.esd
```

两个都在才算对。**不要**改名或删除 `_Swdlautorun.txt`（M.I.B. 默认就不自动运行）。

### 1.3 合并 survey 卡

```sh
mkdir -p ~/mib-card-orig && cp /Volumes/MIB/mod/custom.sh /Volumes/MIB/mod/command.sh ~/mib-card-orig/ 2>/dev/null
python3 tools/build_package.py --survey \
  --payload ~/Repos/MHI2-CarPlay-AltScreen/ref/aberbic/out/bundle \
  --card /Volumes/MIB
```

（`--payload` 只用来取校验工具 `altscreen-sha256`；本仓库 `ref/` 里没有 aberbic bundle。）

看到这几行算成功 [已验证，Mac 上用 V3.8.0 源码模拟卡]：

```
survey card: no profiles; GEM offers probe, logs
9 files in .../out/sd; checksums in ALTSCREEN-SHA256SUMS
card /Volumes/MIB: mod/ merged; AltScreen VC screen in esd/Launcher-MHIG-sda0.esd, esd/Launcher-sda0.esd
```

再检查：

```sh
cat /Volumes/MIB/mod/altscreen/MODE      # probe
ls /Volumes/MIB/mod/altscreen/gem        # logs.sh probe.sh（没有 install.sh）
ls /Volumes/MIB/mod/altscreen/profiles 2>&1   # No such file or directory
diskutil eject /Volumes/MIB
```

---

## 阶段 2：装 M.I.B.

1. 点火，等车机完全起来。卡插 SD1。
2. 进 REM → **软件更新（Software update）** → 选 **SD1** → **标准（Standard）**。
3. 列表里应只有 **M.I.B. Launcher V1.0** 一项。开始。
   - 列表空、或提示不兼容 / 变体不符：**停**，拍照，拔卡。软件更新还没开始写，不会改车机 [社区]。回来查 `metainfo2.txt` 的变体。
4. 过程中车机会**重启 3 次左右，共 5–10 分钟**。不拔卡、不熄火。
5. 结束时出现汇总，按 **Y / 继续**。如果弹出「Start diagnostic tester」之类，按 **CANCEL**。[社区]
6. 进 GEM，主菜单里出现 **`m.i.b.`** 即装好。
7. 如果仪表或 MMI 报 SVM 5F（组件保护类提示）：按 wiki 安装页的「SVM fix」在 GEM → `m.i.b.` 里做 [社区]：<https://github.com/Mr-MIBonk/M.I.B._More-Incredible-Bash/wiki/Prepare-M.I.B-SD-card-&-install-M.I.B>。没报就不做。

| 看到 | 意思 | 怎么办 |
|---|---|---|
| GEM 里有 `m.i.b.` | 装好了 | 进阶段 3 |
| GEM 进不去 | 冷启动没就绪 | 等 5 分钟再试；仍不行按重启组合键 |
| GEM 里没有 `m.i.b.` | Launcher 没装上 | 拍 REM 版本页，回来分析，**不重装** |

## 阶段 3：备份原厂系统

GEM → `m.i.b.` → 备份菜单（Backup / backup plus）。每项开始后看屏幕上的输出，直到显示完成再做下一项。

| 顺序 | 菜单项 | 大约时间 | 必做 |
|---|---|---|---|
| 1 | **Backup** | 5 分钟 | 是 |
| 2 | backup plus → **app.img to folder structure** | 10–20 分钟 | 是 |
| — | backup plus → special folders、system folder | — | 这一趟不做（system folder 放到阶段 6 装 SSH 之前） |
| — | backup plus → **app.img**、**ALL**、MMX | — | **不做** |

- 成功：输出最后是完成提示，没有 `ERROR`。卡上 `backup/` 下出现以 MU 号命名的目录 [社区]。
- 某一项 30 分钟没动：拍照，退出 GEM 再进；还不行重启车机。备份只读，不会写坏车机。

## 阶段 4：probe 和 logs

1. 先连一次 CarPlay（手机插线，等 CarPlay 出来，开一下导航），再拔手机。这样 `/tmp` 里有 CarPlay 的运行日志。
2. GEM → `m.i.b.` → **`altscreen-vc`** → **`probe - read-only: survey this unit`**。约几分钟。屏幕上应看到：

```
AltScreen VC 0.2.6-q1: probe
report: /net/mmx/fs/sda0/mod/altscreen/reports/run1-<数字>
profile: none. This unit is not supported yet; bring the report back.
...
PROBE DONE. Nothing on the unit was changed.
AltScreen VC: done, rc=0. Log: mod/altscreen/LAST.txt
```

3. 再点 **`logs - read-only: collect run-time logs from /tmp`**，最后同样是 `done, rc=0`。

| 看到 | 意思 | 怎么办 |
|---|---|---|
| `profile: none ...` | 正常：卡上本来就没有 profile | 继续 |
| `WARNING: checksum tool does not run here; hashes.txt will say sha256-unavailable.` | aberbic 的校验工具在这台车上跑不起来 | 不影响，文件照拷，回来离线算哈希 |
| `FAIL: cannot write … (SD card locked or full?)` | 卡写保护或满了 | 拍照，回来换卡 |
| `an M.I.B. … job is still running` | 备份还没完 | 等完再点 |
| `Script not found!` / 菜单里没有 `altscreen-vc` | 菜单文件没重读 | 退出 GEM 再进；还不行：GEM → `m.i.b.` → Advanced Settings → Run Custom Script（跑 `MODE` 里的 probe） |
| 卡住超过 15 分钟 | — | 拍照，退出 GEM；probe 只读 |

4. 拍一张 REM 版本页（train、MU、HW 号）。
5. 熄火前拔卡。

## 阶段 5：证据存档（Mac）

```sh
D=ref/b9-mu1177-p4212
mkdir -p $D/photos
rsync -a /Volumes/MIB/backup/ $D/mib-backup/
rsync -a /Volumes/MIB/mod/altscreen/reports/ $D/reports/
cp /Volumes/MIB/mod/altscreen/LAST.txt $D/
# 照片放 $D/photos/；再拷一份到 Mac 以外的地方
```

`ref/` 不进 Git。拷完以后在 `docs/vehicles/Audi-B9_MHI2Q-ER-AUG22-P4212.md` 补上 [待确认] 的项。

## 验收

- [ ] GEM 里有 `m.i.b.`，车机原厂功能正常（CarPlay、收音机、导航、仪表）
- [ ] 备份 1、2 完成，卡上 `backup/` 有内容
- [ ] probe、logs 都是 `rc=0`，`reports/` 下有 `summary.txt`、`cmd/`、`files/`
- [ ] REM 版本页照片
- [ ] 证据在 `ref/b9-mu1177-p4212/`，另有一份异地副本

---

## 阶段 6：第二次上车——装 SSH

前提：阶段 1–5 做完，证据看过，M.I.B. 在这台车上能用。照 MHI2 仓库 `operation-manual.md` 的 2.6，按 MHI2Q 改。下面说的脚本行为都来自 M.I.B. V3.8.0 源码 `mod/sshd/scripts/sshd_install.sh` 和 `apps/sshd` [已验证，读源码]；在 MHI2Q 上跑 [未验证]。

### 6.1 它会改什么

| 位置 | 改动 | 原厂备份 |
|---|---|---|
| `/mnt/app/eso/hmi/engdefs/scripts/ssh/` | 新建：sshd、ssh 工具、`sshd_config`、主机密钥（rsa 1024、dsa） | 原来没有 |
| `/mnt/app/root/.ssh/authorized_keys` | 新建：从卡上 `Custom/id_rsa.pub` 拷来 | 原来有没有，看阶段 3 的 `app.img to folder structure` 备份 |
| `/mnt/app/root/.profile`、`/mnt/app/root/scp` | 新建（`.profile` 整个覆盖） | 同上 |
| `/mnt/system/etc/inetd.conf` | 删掉含 `sshd` 的行，末尾加一行 `ssh stream tcp nowait root …/start_sshd in.sshd` | 首次装时自动存 `inetd.conf.bu` |
| `/mnt/system/etc/pf*.conf`（只改含 `$wlan_if` 的） | 在 DNS 放行那段下面插 `pass in quick on $wlan_if proto tcp … port 22`：只在车机 Wi-Fi 热点上开 22 口 | 首次装时自动存 `<文件>.bu` |
| 运行中 | `pfctl -ef /mnt/system/etc/pf.conf` 重载防火墙；重启 `inetd` | — |

MHI2Q 的路径：脚本用的 `/net/mmx/mnt/app`、`/net/mmx/mnt/system`、`/mnt/app/armle/sbin/pfctl` 和 MHI2 相同。阶段 4 的 probe 已拷回 `pf*.conf`、读了 `pfctl -sr`；装之前在 `ref/b9-mu1177-p4212/reports/` 里确认：有 `/mnt/system/etc/pf.conf`、至少一个 `pf*.conf` 里有 `$wlan_if`、`pfctl` 在 `/mnt/app/armle/sbin/`。任一条不对：**不装**，回来改方案。

### 6.2 做卡（Mac）

用阶段 1 的同一张 M.I.B. 卡（V3.8.0，卡上已有 `mod/sshd/`）。

```sh
ssh-keygen -t rsa -b 2048 -f ~/.ssh/mib_rsa -N ''
mkdir -p /Volumes/MIB/Custom
cp ~/.ssh/mib_rsa.pub /Volumes/MIB/Custom/id_rsa.pub
ls /Volumes/MIB/mod/sshd/scripts/sshd_install.sh
diskutil eject /Volumes/MIB
```

卡上有没有 survey 卡（`mod/altscreen/`）都行，阶段 6 不用它。

### 6.3 车上

1. 先备份：GEM → `m.i.b.` → backup plus → **system folder**（10–15 分钟）。这份里有原版 `inetd.conf` 和 `pf*.conf`，是 `.bu` 之外的第二份原厂副本。
2. GEM → `m.i.b.` → **Advanced Settings → Install SSHD** → 下一页 **install SSHD server on unit** [菜单位置读自 `esd/Launcher-sda0.esd`，车上未验证]。
3. 成功时输出里有 `SSH public key installed from …`、`Updated /net/mmx/mnt/system/etc/pf….conf (WiFi-only SSH access)`、`Reloaded pf.conf with wlan rules`、最后 `Done.`。
   - 看到 `SSH public key not at SD/Custom/id_rsa.pub - password login only`：卡上的公钥没放对，按 6.5 回滚后重做。
   - 没有任何 `Updated … pf` 行：没有含 `$wlan_if` 的 pf 文件，22 口没开；拍照，回来看。
4. MMI 里打开 Wi-Fi 热点，Mac 连上。车机地址 = Mac 拿到的网关（`route -n get default`）。

### 6.4 Mac 上连

`~/.ssh/config`：

```
Host mib
  HostName <车机地址>
  User root
  IdentityFile ~/.ssh/mib_rsa
  HostKeyAlgorithms +ssh-rsa
  PubkeyAcceptedAlgorithms +ssh-rsa
```

```sh
ssh mib 'uname -a'      # 应是 QNX mmx 6.5.0 …（MHI2Q 上的输出 [未验证]）
```

验收：
- [ ] `ssh mib` 能登录
- [ ] 热点上手机能正常上网（pf 重载没打断热点的 NAT）
- [ ] CarPlay、收音机、导航、仪表正常；5F 没有新故障码
- [ ] system folder 备份已拷到 `ref/b9-mu1177-p4212/mib-backup/`

### 6.5 回滚

M.I.B. 的 GEM 菜单里**没有**卸载 SSH 的项 [已验证，读 `esd/Launcher-sda0.esd`]；卸载在 `apps/sshd -u`。它做的事：删 `engdefs/scripts/ssh/`、`/mnt/app/root/scp*`、`.profile`、`.ssh`；`inetd.conf.bu` → `inetd.conf`；每个 `pf*.conf.bu` → `pf*.conf`；`pfctl -ef /mnt/system/etc/pf.conf` 重载。

- SSH 还能连：卡插在车上，

  ```sh
  ssh mib 'sh /net/mmx/fs/sda0/apps/sshd -u'
  ```

  输出最后是 `sshd now uninstalled!` [未验证]。然后重启车机（6.3 之前的状态即恢复；inetd 重启后就不再起 sshd）。
- SSH 连不上：需要另一条 shell 路径。用 GEM → `m.i.b.` → Advanced Settings → Run Custom Script，卡上的 `mod/custom.sh` 临时换成一行 `sh /net/mmx/fs/sda0/apps/sshd -u` [未验证]；做完把原来的 `custom.sh` 换回来。
- 注意：`-u` 会删 `/mnt/app/root/.profile` 和 `.ssh`。如果阶段 3 的备份显示原厂本来就有这两个，回滚后从备份拷回。
- `.bu` 也丢了：用 6.3 第 1 步的 system folder 备份手工拷回 `inetd.conf`、`pf*.conf`。
