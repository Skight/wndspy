# WndSpy 现代化改造说明

从 VC6（Visual C++ 6.0）迁移到 VS 2022 / MSVC v143 工具链。

## 一、构建方式

### 前置：安装 MSVC Build Tools

无需安装完整 Visual Studio，仅命令行工具链即可（约 3-4 GB）。

> **必须包含 ATL 组件。** `Source/Contrib/HtmlHelper.cpp` 使用 ATL 的
> `CComPtr` / `CComBSTR` / `CComQIPtr`（IE 网页密码读取功能），
> 且该文件被 `DlgPswSniffer.cpp`、`SpyMainDlg.cpp` 真实调用，非死代码。
> 缺少 ATL 会在编译 `atlbase.h` 时失败。

**需在管理员权限的 PowerShell 中执行：**

```powershell
winget install Microsoft.VisualStudio.2022.BuildTools --override "--quiet --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --add Microsoft.VisualStudio.Component.VC.ATLMFC --includeRecommended"
```

或使用已下载的安装器：

```powershell
& "C:\Users\X1C 2021\AppData\Local\Temp\WinGet\Microsoft.VisualStudio.2022.BuildTools.17.14.45\vs_BuildTools.exe" --quiet --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --add Microsoft.VisualStudio.Component.VC.ATLMFC --includeRecommended
```

若已装好但缺 ATL，可单独补装：

```powershell
winget install Microsoft.VisualStudio.2022.BuildTools --override "--quiet --wait --norestart --add Microsoft.VisualStudio.Component.VC.ATLMFC"
```

### 编译

```bat
build.bat                    :: 默认 Release|Win32
build.bat Debug Win32
build.bat Release x64
```

也可以用 VS 2022 直接打开 `WndSpy.sln`，或：

```bat
msbuild WndSpy.sln /p:Configuration=Release /p:Platform=Win32
```

### 产物

| 文件 | 路径 |
|---|---|
| 主程序 | `bin\<Config>\<Platform>\WndSpy.exe` |
| 钩子库 | `Source\WndSpyLib\<Config>\WndSpy.dll` |

> 首次运行建议**以管理员身份启动**。WndSpy 需要 `SeDebugPrivilege`
> 才能跨进程读取窗口信息，否则部分进程信息取不到。

## 二、构建顺序（重要）

`WndSpy.RC` 第 2222 行把 DLL 作为 RCDATA 嵌入 exe：

```
IDR_WNDSPYDLL           RCDATA  DISCARDABLE     "WndSpyLib\\Release\\WndSpy.dll"
```

因此 **DLL 必须先于 exe 产出**。已通过两重保障固定该顺序：

1. `WndSpy.sln` 中声明 `WndSpy` 项目依赖 `WndSpyLib`
2. `WndSpy.vcxproj` 的 `EnsureSpyDllExists` 目标在资源编译前校验 DLL 存在，
   缺失时给出明确报错而非晦涩的 RC 错误

**请构建整个解决方案，不要单独构建 exe 项目。**

## 三、已做的代码改动

### 1. `Source/AppOpt.h` — 移除 VC6 硬编码路径

原代码硬编码 `C:\Program Files\Microsoft Visual Studio\VC98\Lib`，
在无 VC6 的机器上必然链接失败。已移除该链接补丁。

### 2. `Source/WndSpyLib/WndSpyLibOpt.h` — 改用标准 CRT

原实现用 `/nodefaultlib` 排除 MSVC 运行时，并把入口直接指到 `DllMain`
（配合 Libctiny 精简 CRT）。现改为标准 CRT，入口由 CRT 初始化。

### 3. `Source/WndSpyLib/LibTypeDef.h` — 移除 DLL 体积硬编码校验

原代码用 DLL 文件字节数判断同目录 DLL 是否与当前 exe 匹配：

```cpp
#define CHECK_WNDSPY_DLL_SIZE   10752   // UNICODE
#define CHECK_WNDSPY_DLL_SIZE   9216    // ANSI
```

这两个值来自 VC6 特定构建产物，**重新编译后必然失配**，
会导致每次启动都重复释放 DLL。现改为默认 0（跳过校验），
并可用 `WS_DLL_SIZE_CHECK_DISABLED` 显式表达语义。

### 4. `Source/WndSpy.cpp` — 同步校验逻辑

`InitSpyRuntimeLib()` 中对应分支已支持"跳过校验"语义。

### 5. `Source/WndSpy.RC` 与 `WndSpyLib.rc` — 替换 MFC 头文件

`#include "afxres.h"` → `#include "windows.h"`

`afxres.h` 是 MFC 头文件，现代 Windows SDK 已不再随附。
本工程不使用 MFC，资源脚本只需标准控件样式与对话框常量。

## 四、关于 Libctiny

`Source/Contrib/Libctiny/`（615 行 + `LIBCTINY.LIB`）**是死代码**：

- `.dsp` 工程文件中没有任何 Libctiny 源文件
- 没有任何 `#pragma comment(lib, "libctiny.lib")`
- `Contrib.cpp` 只启用 `USE_FUNCS_WIN32ICONS` 和 `USE_FUNCS_HTMLHELPER`

属历史遗留，**不参与构建，无需处理**。可保留作参考，或确认无用后删除。

## 五、字符集

已从 `_MBCS`（ANSI）改为 `UNICODE`。

代码全程使用 `TCHAR` / `TEXT()` 宏，迁移成本较低。
`LibTypeDef.h` 中 UNICODE / ANSI 两套缓冲区长度定义已保留兼容。

## 六、x64 说明

工程已配置 x64 平台，但需注意：

**hook DLL 需注入目标进程，位数必须与目标一致。**

- x64 版本只能检查 64 位窗口
- 检查 32 位程序需另行构建 Win32 版本

`build.bat` 在构建 x64 后会提示此限制。

## 七、文件变更清单

| 文件 | 状态 |
|---|---|
| `WndSpy.sln` | 新增 |
| `Source/WndSpy.vcxproj` | 新增 |
| `Source/WndSpyLib/WndSpyLib.vcxproj` | 新增 |
| `build.bat` | 新增 |
| `legacy_vc6/` | 新增（原始 .dsp/.dsw 备份） |
| `Source/AppOpt.h` | 修改 |
| `Source/WndSpy.cpp` | 修改 |
| `Source/WndSpy.RC` | 修改 |
| `Source/WndSpyLib/WndSpyLibOpt.h` | 修改 |
| `Source/WndSpyLib/LibTypeDef.h` | 修改 |
| `Source/WndSpyLib/WndSpyLib.rc` | 修改 |
| `Source/HsCommon/WinFuncs.cpp` | 修改（修复原文件括号损坏 + 改用 RtlGetVersion） |

原始 VC6 工程文件已备份到 `legacy_vc6/`，未删除。

## 八、编译期不兼容预修清单

为减少首次编译报错，已对全仓库做系统性扫描并预修。结论如下：

### 8.1 已修复：`Source/HsCommon/WinFuncs.cpp`（原文件损坏）

这是全仓库唯一真正损坏的文件：`GetWinVerType()` 存在**括号错位 + 缺失**
（整个版本判断块嵌在 fallback 分支内、函数体未闭合，文件级括号不平衡），
任何编译器（包括 VC6）都无法通过。同时 `GetVersionEx` 在 Win8.1+ 会因
manifest 限制返回失真版本号（6.2/6.3）。

已重写为 `ntdll!RtlGetVersion`（Win2000 起始终存在）：

- 修复括号结构，返回档位语义与原表（`WINVER_WIN7_OR_LATER` 等）一致
- Win10/11 可获得真实版本号（10.x → `WINVER_WIN7_OR_LATER`）
- 头文件接口未变，调用方 `WndSpy.cpp:522` 无需改动

### 8.2 已加固：vcxproj 预处理器宏

两个 vcxproj 均已加入 `_CRT_SECURE_NO_WARNINGS`、`_CRT_NONSTDC_NO_WARNINGS`，
配合已有的警告抑制（`4996;4267;4244;4018;4311;4312;4800`）。

### 8.3 已排查确认无风险的项（无需改动）

| 检查项 | 结论 |
|---|---|
| VC6 专属链接器 pragma（`/OPT:NOWIN98`、`/nodefaultlib`） | 均在 `#if _MSC_VER <= 1200` 条件内，现代编译器自动跳过 |
| `min` / `max` 宏冲突 | 代码依赖 `windows.h` 的 min/max 宏（约 10 处），**不能**加 `NOMINMAX`；无 `std::min/max` 使用，无冲突 |
| 窄 CRT 函数操作 TCHAR 缓冲区 | 非 Contrib 代码零命中，原作者已完整做 UNICODE 兼容分支 |
| 显式 A/W 后缀 API | 均为显式分支或字节操作（`lstrlenA` + `CHAR`），自洽 |
| `.C` 文件（DIB.C、ICONS.C）C 模式编译 | 纯 C89，无 `bool`/`new` 等 C++ 特性（此前 grep 命中的 "new" 全在注释里） |
| `for` 变量作用域外泄（VC6 默认行为） | 现代编译器下会报"未声明"；全仓库扫描未发现真实案例，无需 `/Zc:forScope-` |
| `typedef wchar_t` 冲突 | 无 |
| `vswprintf` 等签名差异 | 未使用 |
| 旧式头文件（`iostream.h` 等） | 无 |
| `stdafx.h` 预编译头引用 | 无 |
| RC 文件编码 | 自带 `#pragma code_page(936)`，GBK 中文正常解析 |
| `WINVER` 重定义（`WndDlgCtrl.cpp:153`） | 有 `#ifndef` 保护且定义在 windows.h 之后，无效无害 |
| 注入 DLL 的 `GetClassLong` 指针截断 | 仅 x64 存在，见"六、x64 说明"，Win32 不受影响 |

### 8.4 已复核：括号平衡（此前的"死代码失衡"是误报）

对全仓库（除 Libctiny 死代码目录）做字节级 `{` / `}` 统计，**全部平衡**。
此前报告 `StringFunc.cpp`(-3)、`DlgWndEnumer.cpp`(+1)、`SndMsgFunc.cpp`(-2)、
`WndSpyLibOpt.cpp`(-2) 存在失衡，经复核为扫描脚本误报（GBK 多字节解码与
单引号剥离正则误伤），实际源码无任何括号问题，无需处理。

全仓库唯一真实的括号损坏就是 8.1 的 `WinFuncs.cpp`（已修复）。

## 九、首次编译预期

经上述预修，首次编译的错误面已大幅缩小。剩余可能的报错集中在：

- 旧式类型转换在个别文件被提升为错误
- ATL 相关（`HtmlHelper.cpp`）需 ATL 头文件支持（安装命令已含）
- 个别遗漏的 UNICODE 细节（修复成本低，逐个处理即可）

已在 vcxproj 中预置关闭 `4996;4267;4244;4018;4311;4312;4800` 等
会淹没真实错误的警告。

## 九、最终构建记录（2026-12-06，Release|Win32 已通过）

- 产物：`bin/Release/Win32/WndSpy.exe`（279KB）+ `Source/WndSpyLib/Release/WndSpy.dll`（17.5KB）
- ATL：无需安装 ATLMFC 组件。NuGet 包 AtlInclude 14.44.35207 的头文件已 vendor 到
  `atlmfc/include/`（仅头文件），`AtlBaseModuleStub.cpp` 提供 CAtlBaseModule 定义替代
  atls.lib。若日后安装了完整 ATLMFC 组件，可删除 vendor 目录并移除对应 include 路径。
- Manifest：`WndSpy.RC` 已通过 RT_MANIFEST(1,24) 嵌入 WndSpy.Manifest（含 Common-Controls v6），
  因此 vcxproj 必须以**属性**形式设置 GenerateManifest=false / EmbedManifest=false 关闭
  MSBuild 自动 Manifest，否则链接报 CVT1100 资源重复（写在 Link 元数据里无效）。
- 首轮真实编译错误共 4 处，均已修复：UDL 后缀（WndSpy.h）、SEE_MASK_NOZONECHECKS
  （FileOpEx.cpp）、IDC_STATIC（Resource.h）、CAtlBaseModule（AtlBaseModuleStub.cpp）。
- 运行提示：本机 Smart App Control 开启时，无签名的新编译 exe 会被系统拦截
  （与路径无关），需在 Windows 安全中心关闭 SAC 后才能运行；关闭后不可重新开启。
