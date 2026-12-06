# 分发与 Smart App Control 合规

> 目标读者：本项目作者 / 未来接手发布的人。
> 针对问题：「怎么编译才能不被 Smart App Control 拦？以后还要给别人在别的电脑上用。」

---

## 0. 结论先行

| 问题 | 答案 |
|---|---|
| 换编译方式（编译器版本、优化选项、静态/动态 CRT、Release/Debug）能绕过 SAC 吗？ | **不能。零效果。** SAC 判定对象是「磁盘上这个 PE 文件的签名与云端信誉」，跟你怎么编出来的无关。 |
| 那唯一正解是什么？ | **用受微软信任的 CA 签发的代码签名证书给所有可执行文件签名，并带 RFC3161 时间戳。** |
| 自签名证书（自己 makecert/New-SelfSignedCertificate）行不行？ | **不行。** SAC 只认 Microsoft Trusted Root Program 里的 CA，自签名的根不在其中，装了根证书也没用。 |
| 关掉自己机器的 SAC 算解决吗？ | 只解决你自己这台机器，**对分发零价值**。好消息是现在**随时可关可开、不需重装**（见 §4），所以它是个合格的本地调试开关，仅此而已。 |
| 不签名、只靠"下载量攒信誉"行不行？ | 理论上行——实测未签名但已有云端信誉的程序（WinSpy++ v1.10.0）在强制模式下也能跑。但信誉不可查询、不可加速、绑定哈希，且本项目是 exe + 运行时释放 DLL 双文件，比单文件工具脆弱得多。当彩票，不当方案。 |
| 本项目最容易踩的坑是什么？ | **签名顺序**。exe 把 DLL 当 RCDATA 内嵌、运行时释放再 `LoadLibrary`，所以 DLL 必须**先签再嵌**。先链接后签名 = 嵌进去的还是未签名副本，SAC 在加载 DLL 那一步照样拦。 |

---

## 1. SAC 到底怎么判（官方 FAQ 的原文顺序）

1. 云端智能服务能**高置信度**判定为安全 → 放行
2. 判定为恶意 / PUA → 拦截
3. **无法判断** → 检查签名；签名有效 → 放行；无签名或签名无效 → 拦截

两个必须记住的细节：

- **签名检查覆盖所有会被加载的可执行文件**，不只是用户双击的那个 exe。本项目运行时释放的 `WndSpy.dll` 一样被检查。
- **官方明确：没有针对单个应用的例外/白名单**（"There is currently no way to bypass Smart App Control protection for individual apps"）。所以任何"给某个 exe 加白"的教程都是错的。

另外一个现实情况，别高估覆盖面也别低估影响：

- SAC 默认开启条件很窄（干净安装的 Win11 消费版 + 未加入域/未托管 + 未开开发者模式 + 开了可选诊断数据）。很多机器其实没开。
- 但**没开 SAC 的机器还有 SmartScreen**，「未知发布者」的蓝色警告一样劝退用户。
- 结论不变：**签名一次性解决这两个问题**。

---

## 2. 为什么"换一种编译方式"这件事根本不存在

SAC 的输入只有三样：文件哈希、Authenticode 签名（含证书链与时间戳）、云端信誉。链接器参数、`/MT` 还是 `/MD`、有没有开 LTO、用什么工具链生成，全都不进入这个判定。所以：

- ✗ 改成静态链接 —— 无关
- ✗ 关掉调试信息 / 加壳 / 改资源 —— 无关，甚至更糟（改字节会重置信誉，加壳还可能直接触发 PUA 判定）
- ✗ 用 MinGW / Clang / Rust 重写 —— 无关
- ✓ 签上名 —— 唯一变量

---

## 3. 可选路线对比（按"中国大陆个人开源作者"的实际情况排序）

| 路线 | 年成本 | 主体门槛 | 对 SAC 有效 | 备注 |
|---|---|---|---|---|
| **A. Certum Open Source Code Signing** | 0（GitHub ≥1k star + 有 Release 可免）/ 约 €69 起 | 中国国籍个人可申，需 OSI 许可证 + 公开仓库提交记录 | ✅ | 推荐首选。云 HSM（SimplySign），私钥不可导出，每证书每月 5000 次签名上限 |
| **B. SignPath Foundation** | 0 | 纯 OSS 项目，需审核（仓库别太新，别混商业代码） | ✅ | 备选。签名身份是 SignPath，不是你 |
| **C. 商业 OV 证书**（Sectigo / Certum / DigiCert） | ¥1000–1800（3 年打包 ¥2800–3500） | 企业为主，**Certum OV 接受个人** | ✅ | 想长期商业发行就走这条，信誉积累最稳 |
| **D. Azure Artifact Signing**（原 Trusted Signing） | $9.99/月 | **地理限制：美国/加拿大可用（组织+个人），欧盟/英国仅组织** | ✅ 但**你用不了** | MS 官方推荐、免 token、CI 友好，可惜不对中国大陆开放 |
| **E. Microsoft Store（MSIX / EXE 提交）** | 0 | 需过商店政策审核 | ✅ | 商店分发天然被信任，但**钩子/注入类工具过审概率很低**，不作为主路径 |
| **F. 提交微软白名单（按哈希）** | 0 | 无 | 🩹 临时 | 走 WDSI 误报提交，Home User → Smart App Control → 上传 → 标记误判。**每个版本、每个文件都要重提**，救急用 |
| **G. 企业 WDAC / Intune 策略** | 0 | 目标机是企业托管 | ✅ | 公司内部分发就找 IT 推补充策略（按签名者或哈希放行），比逐台关 SAC 正确得多 |
| **H. 自签名证书** | 0 | 无 | ❌ | 别浪费时间。SAC 不认私有根 |

> 关于 EV：微软官方 SAC 页面只要求「受信任 CA 签发的有效证书」，并明确支持 RSA 与 ECC，**没有要求 EV**。EV 是**驱动/WHQL**场景的硬要求。第三方文章常把两者混为一谈。EV 的实际好处是身份核验更严、SmartScreen 起量更快，不是 SAC 的门槛。
> 关于有效期：自 2026-03-01 起 CA/B 论坛把代码签名证书最长有效期压到 460 天，**时间戳（`/tr`）变成必须项**，否则证书一过期，老版本签名全部失效。

---

## 4. 开发机自己怎么跑

先记住一个**当前事实**（2026-12 在本机复核并实测过）：**SAC 在 Windows 安全中心里随时可关、随时可开，两个方向都不需要重装系统。**
旧资料里"关掉就再也开不回来、只能重装系统"的说法已经过时。

> 官方原文（Smart App Control FAQ）：
> "You are able to disable Smart App Control in the Windows Security App settings."
> "Recent Windows updates allow Smart App Control to be **re-enabled without requiring a clean installation**."

本机实测的旁证：关闭时 `HKLM\SYSTEM\CurrentControlSet\Control\CI\Policy` 下
`VerifiedAndReputablePolicyState` 由 `1` 变 `0`，`SAC_PreviousState` 记住上一次的值，
CodeIntegrity 日志出现一次策略刷新（事件 3101 / 3102），全程没有任何"需重装"的要求。

按推荐度：

1. **直接开关 SAC 做本机验证**：验完再开回来。可逆，最省事。
2. **开「开发者模式」**：官方 FAQ 把"已配置开发者模式"列为 SAC 关闭的原因之一，相当于系统帮你关。
3. **VM / Windows Sandbox**：宿主保持 SAC 开启，干净，适合验证"签名版在没装过它的机器上是否真的能过"。
4. **WDSI 误报提交**：让某个具体版本的哈希临时进白名单（见路线 F）。

⚠️ **一个必须分清的点：SAC 关闭期间"能跑"不能当作合规证明。**
关掉之后任何未签名程序都能跑，此时的验证结论无效。要证明签名真的过关，只有两条路：
在 SAC 开启状态下测，或在干净 VM（SAC 开启）里测。

---

## 5. 本项目的签名顺序（重点，不能颠倒）

```
WndSpyLib 编译 ──► WndSpy.dll
                     │ ① 签名 DLL（/fd SHA256 /td SHA256 /tr <时间戳>）
                     ▼
                 已签名 WndSpy.dll
                     │ ② rc.exe 把它作为 RCDATA(IDR_WNDSPYDLL) 编进资源
                     ▼
                 链接 ──► WndSpy.exe（内含【已签名】DLL 的完整字节）
                     │ ③ 签名 EXE
                     ▼
                 发布产物
运行时：FindResource → LockResource → WriteFile 逐字节还原 → LoadLibrary
        ↑ 还原出来的 DLL 与已签名 DLL 字节完全一致，签名依然有效
```

反过来做（先链接后签 DLL）的后果：exe 里嵌的是**旧的无签名副本**，用户机器上 exe 能过（它自己签名了），但注入那一步 `LoadLibrary` 的 DLL 未签名 → 弹「Part of this app has been blocked… can't confirm who published WndSpy.dll」。
**这个错误不会在构建时报错，只会在别人的机器上炸**，所以工具链里加了自动校验（见下）。

---

## 6. 已经落地的工具链

| 文件 | 作用 |
|---|---|
| `build.bat Release Win32 sign` | 两阶段签名构建：编译 DLL → 签 DLL → 重新编资源/链接 exe → 签 exe → 校验内嵌哈希 |
| `tools\sign-build.ps1` | 签名与校验驱动。`-Action sign\|verify`、`-Target all\|dll\|exe`，凭据支持 `-SubjectName` / `-Thumbprint` / `-PfxPath` |
| `sign.config.json` | 本地凭据配置（**已 gitignore，绝不入库**）：`subjectName` / `thumbprint` / `pfxPath` / `pfxPassword` / `timestampUrl` |
| `tools\new-test-cert.ps1` | 生成/删除本地测试证书（自签名，仅供验证链路，**不解决 SAC**） |

构建后的自动校验（任何一项失败即 `exit` 非零）：

1. DLL 与 EXE 都有签名；
2. `signtool verify /pa /all` 证书链通过（测试证书降级为 WARN）；
3. **从 exe 的 PE 资源表里解析 RT_RCDATA，比对哈希 == 已签名 DLL 的 SHA256** —— 这一步专门防第 5 节的错序事故。

已实测：
- 正确顺序 → `embedded DLL matches signed DLL` ✅
- 人为让 DLL 与内嵌副本不一致 → 校验失败并打印两边的哈希 ✅

> 注意：Debug 配置下 `WndSpy.RC` 仍然引用 `WndSpyLib\Release\WndSpy.dll`（RC 里的路径是写死的），所以 Debug 产物内嵌的也是 Release 版 DLL。要做 Debug 分发前先把这个路径改成条件化。

---

## 7. 拿到真证书之后怎么落地

1. **申请**：Certum Open Source（先冲 star 试免费档；拿不到就买 €69 起开源版或国内代理的 OV）。材料一般是：GitHub 仓库地址、LICENSE、近 12 个月提交记录、身份证明。
2. **激活**：SimplySign 云签名 —— 装 SimplySign Desktop，登录后虚拟智能卡挂到当前用户证书存储。
3. **填 `sign.config.json`**：

```json
{
  "thumbprint": "证书指纹（或改用 subjectName）",
  "timestampUrl": "http://time.certum.pl"
}
```

4. **出包**：`build.bat Release Win32 sign`
5. **CI 里同样两步**（GitHub Actions 需先把证书拉进 runner 的证书存储，或直接用 PFX + secret）。**别把 PFX 和口令提交进仓库。**

> 用 `subjectName` 时注意：`signtool /n` 是**子串匹配**，写成 `CN=xxx, O=yyy` 这种完整 DN 会匹配不到，报 "No certificates were found"。脚本已自动剥掉 `CN=` 前缀；最稳的还是用 `thumbprint`。

---

## 8. 发布时该给用户什么

```
release\WndSpy-<版本>-win32.zip
  ├─ WndSpy.exe        ← 已签名
  ├─ WndSpy.chm
  ├─ LICENSE
  ├─ README.md
  └─ SHA256SUMS.txt    ← 生成命令见下
```

```powershell
Get-FileHash -Algorithm SHA256 .\WndSpy.exe, .\WndSpy.chm | ForEach-Object {
  "{0}  {1}" -f $_.Hash.ToLower(), (Split-Path $_.Path -Leaf)
} | Set-Content -Encoding ascii SHA256SUMS.txt
```

Release 页文案模板（直接可抄）：

> 本版本所有二进制均已使用代码签名证书签名并带 RFC3161 时间戳，可在开启 Smart App Control 的 Windows 11 上直接运行。
> 校验：`Get-AuthenticodeSignature .\WndSpy.exe` 状态应为 `Valid`，签名者应为 `<你的名字>`。
> 若仍被拦截：请确认系统时间正确、能访问时间戳服务器；并在「Windows 安全中心 → 应用和浏览器控制 → 智能应用控制」查看状态。SAC 不提供单应用白名单，请勿按网上教程改注册表。
> 下载后请用 `SHA256SUMS.txt` 校验完整性。

---

## 9. 排障

| 现象 | 含义 / 处理 |
|---|---|
| 双击无反应、无提示；事件日志有 CodeIntegrity 记录 | SAC 静默拦截。事件查看器 → `应用程序和服务日志 → Microsoft → Windows → CodeIntegrity → Operational`，**3076 = 评估模式，3077 = 强制模式**，配套 `3118 = Smart App Control Block Details`（含文件路径与哈希） |
| 日志里一条拦截都没有，未签名程序却能跑 | 先查 `HKLM\SYSTEM\CurrentControlSet\Control\CI\Policy` 的 `VerifiedAndReputablePolicyState`：`1` = 开启，`0` = 已关闭，`2` = 仅评估。**关着的时候一切"能跑"的结论都无效** |
| 弹「Part of this app has been blocked… can't confirm who published **X.dll**」 | 被拦的是 DLL 而不是 exe → 十有八九是 §5 的顺序错了，或该 DLL 根本没签 |
| `Get-AuthenticodeSignature` 返回 `NotSigned` | 没签 |
| 返回 `NotTrusted` / `UnknownError` | 签了，但证书链不受信（自签名就是这状态）→ 换公共 CA |
| 返回 `HashMismatch` | 签名后文件又被改过（或拷贝时被改）→ 签名后禁止再动文件 |
| `signtool sign` 报 "No certificates were found" | `/n` 写得不对（完整 DN）或证书没在当前用户存储 → 改用 `/sha1 <指纹>` |
| 签名成功但 SAC 仍拦 | 确认签的是**最终发布的那份文件**；确认证书在 Microsoft Trusted Root Program 内；确认带时间戳 |

---

## 10. 一页速查

- 编译方式 ✗ 影响 SAC；签名 ✓ 决定 SAC。
- 自签名 ✗；公共 CA（Certum/Sectigo/DigiCert/GlobalSign）✓。
- 必须签：exe、所有会被加载的 dll、脚本、安装器、卸载器。
- 顺序：**先签 DLL，再嵌入，最后签 EXE。**
- 时间戳必需（`/td SHA256 /tr <url>`）。
- 签完不许再改文件。
- 分发物必须附 SHA256 + 签名者信息。
