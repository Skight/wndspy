#if _MSC_VER >= 1000
#pragma once
#endif
#ifndef HS_WS_SPYDLL_OPT_H
#define HS_WS_SPYDLL_OPT_H

///////////////////////////////////////////////////////////////////
#define WS_LIB_DLLENTRYPOINT

#define HS_NO_GLOBALVAR_HERE
#include "..\WndSpy.h"

///////////////////////////////////////////////////////////////////

// 原实现在此用 /nodefaultlib 排除 MSVC 运行时并把入口直接指到 DllMain，
// 以配合 Libctiny 精简 CRT 达到最小体积。
// Libctiny 未被本工程引用（属历史遗留死代码），现代工具链下保留这些指令
// 只会造成链接失败，故改为使用标准 CRT。

#if _MSC_VER <=1200
#pragma comment(linker, "/OPT:NOWIN98")
#endif

#pragma comment(lib, "kernel32.lib")
#pragma comment(lib, "user32.lib")

#ifdef WS_LIB_DLLENTRYPOINT
// 使用标准 CRT 时入口为 _DllMainCRTStartup，由 CRT 完成初始化后再调用 DllMain。
BOOL WINAPI DllMain(HINSTANCE hinstDLL, DWORD fdwReason, LPVOID lpvReserved);
#endif //WS_LIB_DLLENTRYPOINT


//////////////////////////////////////////////////////////////////////////
/* 
	#define WS_LIB_MAP_MSG_PARAM
*/
#ifdef WS_LIB_MAP_MSG_PARAM

BOOL wsMapDataToTarget(HWND hwnd, BOOL IsHex, INT iAlign, LPTSTR szWParam, LPTSTR szLParam);
LRESULT CALLBACK HookProc_MapData(int nCode,
								WPARAM wParam,
								LPARAM lParam);

void LibMapDataString(void);
void DoMapDataString(LPTSTR szString);

INT Lib_MapStringToAdr(LPTSTR szString, LPTSTR szGlobalBuf, INT iAdrPos, INT iMaxGloBufLen);
INT Lib_MapStructToAdr(LPTSTR szString, TCHAR chStart, TCHAR chEnd, BOOL isHex, INT iAlign, 
					 BYTE* pGlobalDataBuf, INT iAdrPos, INT iMaxGloBufSize);


#ifdef _HS_COMMON_FUN_STR2INT
INT Lib_HexStrToInt(LPTSTR szHex);
INT Lib_DecStrToInt(LPTSTR szDecNum);
#endif //_HS_COMMON_FUN

INT Lib_NumStrToStruct(LPTSTR szDataStr, PVOID lpData, INT iAlign, BOOL IsHex, INT iMaxByte);

#endif //WS_LIB_MAP_MSG_PARAM


///////////////////////////////////////////////////////////////////



#endif //HS_WS_SPYDLL_OPT_H