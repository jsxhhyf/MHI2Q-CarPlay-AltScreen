# Audi B9 · MHI2Q_ER_AUG22_P4212 / MU1177

开档 2026-12-14。只写已知信息，其余标 **[待确认]**。上车步骤见 [../operation-manual-b9.md](../operation-manual-b9.md)，方案见 [../mhi2q-mib-unification.md](../mhi2q-mib-unification.md)。

## 1. 车辆档案

| 项 | 值 | 来源 |
|---|---|---|
| 平台 | Audi B9 | 车主（2026-12-14） |
| 车型 / 年款 | [待确认]（A4 / A5 …） | — |
| VIN | [待确认] | — |
| 车机固件 | `MHI2Q_ER_AUG22_P4212`（欧洲区 ER，AUG22） | 车主 |
| MU | MU1177 | 车主 |
| 车机硬件号 / 零件号 | [待确认] | — |
| 仪表 | [待确认]（有无 Virtual Cockpit、经典 / 运动布局） | — |
| 中控屏 | [待确认] | — |
| HMI 变体、仪表布局类 | [待确认]（推测 `LayoutMIB2HighB9` / `LayoutMIB2HighB9Sport`，同 MHI2 仓库的 A4 B9） | probe 后核对 |
| 第二路视频输出 | [待确认] | probe 后核对 |
| `libairplay` 偏移 | [待确认]（Q7 P3638 和 CN 不同） | probe 后核对 |
| `dio_manager.json` RGI 数组 | [待确认] | probe 后核对 |
| 原厂防火墙放行端口 | [待确认] | probe 后核对 |
| M.I.B. | 计划 V3.8.0；兼容表列了 `MHI2Q_ER_AUG22_P4212_MU1177` [社区]；本车 [待确认] | M.I.B. wiki |

## 2. 适配

- 适配 id 定为 `vehicles/mu1177/`（主人 2026-12-14 定）。现在不建载荷；probe 回来再定路线，倾向从 MHI2 仓库的 `vehicles/mu1438/` 复制（路线 A）。
- 上车计划：第一次上车只装 M.I.B.、做 Backup + `app.img to folder structure` 备份、probe、logs；第二次上车装 SSH（操作手册阶段 6）。
- 本地证据：`ref/b9-mu1177-p4212/`（不进 Git）。

## 3. 记录

| 日期 | 做了什么 | 结果 |
|---|---|---|
| 2026-12-14 | 开档；survey 卡（只装 M.I.B. + 备份 + probe + logs）在 Mac 上做好 | 未上车 |

## 4. 待确认

1. 车型、年款、VIN、车机零件号、仪表类型和布局。
2. M.I.B. Launcher 能否装上，是否出 SVM 5F。
3. probe 结果：指纹、HMI 变体、布局类、NvSS 输出、`libairplay` 偏移、RGI 数组、pf 规则、`/dev` 分区（决定以后能否用 M.I.B. 的 `app.img` 备份）。
4. 适配路线 A / B（probe 后定，倾向 A）。
5. SSH 装得上、热点不受影响（第二次上车）。
