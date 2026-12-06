#if _MSC_VER >= 1000
#pragma once
#endif
#ifndef HS_HEADER_DEF_HESUNG_VCPROJECT_OPTION_H
#define HS_HEADER_DEF_HESUNG_VCPROJECT_OPTION_H

//////////////////////////////////////////////////////////////////////////

#if defined(_UNICODE) && !defined(UNICODE)
#define UNICODE
#endif

#if defined(UNICODE) && !defined(_UNICODE)
#define _UNICODE
#endif

//////////////////////////////////////////////////////////////////////////

// 现代工具链（VS2015+）已不再需要 VC6 时代的 shell32/uuid 手动链接补丁。
// 旧代码在此硬编码了 "C:\Program Files\Microsoft Visual Studio\VC98\Lib"，
// 在没有 VC6 的机器上会导致链接错误，故移除。
// 保留 MSVC6_DIR 宏定义仅为兼容可能引用它的旧代码。
#define MSVC6_DIR	"C:\\Program Files\\Microsoft Visual Studio\\VC98\\Lib"

#if _MSC_VER ==1200 && _DEBUG //--------------------------------

#pragma comment (linker, "/nodefaultlib:shell32.lib")
#pragma comment (linker, "/nodefaultlib:uuid.lib")
#pragma comment (lib, MSVC6_DIR"\\shell32.lib")
#pragma comment (lib, MSVC6_DIR"\\uuid.lib")

#else //--------------------------------------------------------

// uuid.lib 在现代 Windows SDK 中由链接器自动解析，无需显式指定。

#endif //_MSC_VER ==1200 && _DEBUG //---------------------------

//////////////////////////////////////////////////////////////////////////
//#define _TEST_ONLY
//#define _TEST_FUNC
#include "..\TempWork.h"

//////////////////////////////////////////////////////////////////////////

#endif //HS_HEADER_DEF_HESUNG_VCPROJECT_OPTION_H