// AtlBaseModuleStub.cpp
// ä»¥ NuGet AtlInclude å¤´æä»¶ç¼è¯æ¶æ²¡æ atls.libï¼
// æ¬æä»¶æä¾ CAtlBaseModule å®ä¾ä¸æé /ææå®ä¹ï¼æ¿ä»£ atls.lib ä¸­çå¯¹åºç®æ æ¨¡åã
// æ³¨ï¼æ¬æä»¶å¿é¡»ä¿å­ä¸º UTF-8 BOMï¼å«ä¸­ææ³¨éï¼ã
#include "atlbase.h"

ATL::CAtlBaseModule ATL::_AtlBaseModule;

ATL::CAtlBaseModule::CAtlBaseModule() throw()
{
	cbSize = sizeof(ATL::_ATL_BASE_MODULE);
	m_hInst = ::GetModuleHandle(NULL);
	m_hInstResource = m_hInst;
	dwAtlBuildVer = _ATL_VER;
	pguidVer = NULL;
	m_bInitFailed = false;
	m_csResource.Init();
}

ATL::CAtlBaseModule::~CAtlBaseModule() throw()
{
	m_csResource.Term();
}
