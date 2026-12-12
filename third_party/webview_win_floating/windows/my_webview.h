#pragma once

#include <string>
#include <functional>
#include <memory>

#include <windows.h>

// NOTE (Jacky, 2022/11/03) :
//		include "WebView2.h" twice, or include in two .cpp files, may cause compile error (keyword "interface" not defined)...
//		so I move WebView2-related identifiers to my_webview.cpp to avoid include WebView2.h here...
//#include <WebView2.h>
 
typedef std::function<void(std::string url, int kind, int deferralId)> OnAskPermissionFunc;

class MyWebView;
class MyWebViewCreateParams {
public:
    bool offscreen = false;
    bool allowMediaAutoplay = false;
    std::function<void(int key, bool control, bool shift, bool alt, bool meta)> onPresentationKey;
	std::function<void(HRESULT, std::shared_ptr<MyWebView>)> onCreated;
    std::function<bool()> creationCancelled;
    std::function<void(int requestId, std::string url, bool isNewWindow)> onNavigationRequest;
	std::function<void(std::string url)> onPageStarted;
	std::function<void(std::string url)> onPageFinished;
	std::function<void(std::string url, int errCode)> onHttpError;	
	std::function<void(std::string url)> onSslAuthError;	
	std::function<void(std::string url, int errCode, std::string errType)> onWebResourceError;	
	std::function<void(std::string)> onUrlChange;
	std::function<void(std::string)> onPageTitleChanged;
	std::function<void(std::string)> onWebMessageReceived;
	std::function<void(bool)> onMoveFocusRequest;
	std::function<void(bool)> onFullScreenChanged;
	std::function<void()> onHistoryChanged;
	OnAskPermissionFunc onAskPermission;
};

class MyWebView
{
public:
	static void Create(HWND hWnd,
		MyWebViewCreateParams params,
		PCWSTR pwUserDataFolder = NULL,
		PCWSTR pwProfileName = NULL);

	//MyWebView();
	virtual ~MyWebView() {};

	virtual void setHasNavigationDecision(bool hasNavigationDecision) = 0;
	virtual void allowNavigationRequest(int requestId, bool isAllowed) = 0;	

	virtual HRESULT loadUrl(LPCWSTR url) = 0;
	virtual HRESULT loadHtmlString(LPCWSTR html) = 0;
	virtual HRESULT runJavascript(LPCWSTR javaScriptString, bool ignoreResult = true, std::function<void(std::string)> callback = NULL) = 0;

	virtual HRESULT addScriptChannelByName(LPCWSTR channelName, std::function<void(HRESULT)> completed) = 0;
	virtual void removeScriptChannelByName(LPCWSTR channelName) = 0;

	virtual void enableJavascript(bool bEnable) = 0;
	virtual void enableStatusBar(bool bEnable) = 0;
	virtual void enableIsZoomControl(bool bEnable) = 0;

	virtual HRESULT setUserAgent(LPCWSTR userAgent) = 0;

	virtual HRESULT updateBounds(RECT& bounds) = 0;
	virtual HRESULT getBounds(RECT& bounds) = 0;
	virtual HRESULT setVisible(bool isVisible) = 0;
	virtual HRESULT setBackgroundColor(int32_t argb) = 0;
	virtual HRESULT requestFocus(bool isNext = true) = 0;
    virtual void setPresentationKeys(bool enabled) = 0;

	virtual bool canGoBack() = 0;
	virtual bool canGoForward() = 0;
	virtual void goBack() = 0;
	virtual void goForward() = 0;
	virtual void reload() = 0;
	virtual void cancelNavigate() = 0;

	virtual HRESULT clearCache() = 0;
	virtual HRESULT clearCookies() = 0;

	virtual HRESULT suspend() = 0;
	virtual HRESULT resume() = 0;

	virtual void grantPermission(int deferralId, BOOL isGranted) = 0;

	virtual void openDevTools() = 0;
};