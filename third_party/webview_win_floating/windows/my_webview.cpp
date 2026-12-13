#include "my_webview.h"
#include "pending_permissions.h"
#include "presentation_keys.h"

#include <functional>
#include <iostream>
#include <map>
#include <utility> // std::pair
#include <regex>
#include <vector>

#include <windows.h>
#include <WebView2.h>
#include <WebView2EnvironmentOptions.h>

#include <wrl.h>
#include <wil/com.h>

using namespace Microsoft::WRL;

std::string utf8_encode(const std::wstring& wstr)
{
    if (wstr.empty()) return std::string();
    int size_needed = WideCharToMultiByte(CP_UTF8, 0, &wstr[0], (int)wstr.size(), NULL, 0, NULL, NULL);
    std::string strTo(size_needed, 0);
    WideCharToMultiByte(CP_UTF8, 0, &wstr[0], (int)wstr.size(), &strTo[0], size_needed, NULL, NULL);
    return strTo;
}

std::string Utf8FromUtf16(LPWSTR wstr) {
    DWORD dBufSize = WideCharToMultiByte(CP_UTF8, 0, wstr, -1, NULL, 0, NULL, FALSE);
    char* dBuf = new char[dBufSize];
    int nRet = WideCharToMultiByte(CP_UTF8, 0, wstr, -1, dBuf, dBufSize, NULL, FALSE);
    if (nRet <= 0) return "";
    std::string result = std::string(dBuf);
    delete[]dBuf;
    return result;
}

// --------------------------------------------------------------------------

class MyWebViewImpl : public MyWebView
{
public:
    explicit MyWebViewImpl(MyWebViewCreateParams params) : m_params(std::move(params)) {}
    void Initialize(const std::shared_ptr<MyWebViewImpl>& self, HWND hWnd,
                    PCWSTR pwUserDataFolder, PCWSTR pwProfileName);

    virtual ~MyWebViewImpl() override;

	void setHasNavigationDecision(bool hasNavigationDecision);
    void allowNavigationRequest(int requestId, bool isAllowed);

    HRESULT loadUrl(PCWSTR url);
    HRESULT loadHtmlString(PCWSTR html);
    HRESULT runJavascript(PCWSTR javaScriptString, bool ignoreResult, std::function<void(std::string)> callback);

    HRESULT addScriptChannelByName(LPCWSTR channelName, std::function<void(HRESULT)> completed);
    void removeScriptChannelByName(LPCWSTR channelName);

    void enableJavascript(bool bEnable);

    void enableStatusBar(bool bEnable);

    void enableIsZoomControl(bool bEnable);

    HRESULT setUserAgent(LPCWSTR userAgent);

    HRESULT updateBounds(RECT& bounds);
    HRESULT getBounds(RECT& bounds);
    HRESULT setVisible(bool isVisible);
    HRESULT setBackgroundColor(int32_t argb);
    HRESULT requestFocus(bool isNext);
    void setPresentationKeys(bool enabled) override { m_presentationKeys = enabled; }

    bool canGoBack();
    bool canGoForward();
    void goBack();
    void goForward();
    void reload();
    void cancelNavigate();

    HRESULT clearCache();
    HRESULT clearCookies();

	HRESULT suspend();
	HRESULT resume();

    void askFlutterPermission(wil::com_ptr<ICoreWebView2PermissionRequestedEventArgs> args, OnAskPermissionFunc onAskPermission);
    void MyWebViewImpl::grantPermission(int deferralId, BOOL isGranted);

    void openDevTools() override;

private:
    MyWebViewCreateParams m_params;
    bool m_isNowGoBackForward = false;

    void __sendOnNavigationRequest(std::wstring utf16Url, std::string utf8Url, bool isNewWindow);
    void __sendOnPageStarted(std::string url, UINT64 navigationId);

    std::map<UINT64, std::string> m_navigationMap;
    std::map<int, std::wstring> m_navigationRequestMap;
    int m_lastNavigationRequestId = 0;
  	bool m_hasNavigationDecision = false;

    std::wstring nowLoadingUrl;

    template<class T> wil::com_ptr<T> getProfile();

    std::map<std::wstring, std::wstring> channelMap; // channel name -> id of RemoveScriptToExecuteOnDocumentCreated
    bool m_hasRegisteredChannel = false;

    PendingPermissions m_permissions;
    bool m_presentationKeys = false;
    EventRegistrationToken m_acceleratorToken{};

    wil::com_ptr<ICoreWebView2> m_pWebview;
    wil::com_ptr<ICoreWebView2Controller> m_pController;
    wil::com_ptr<ICoreWebView2Settings> m_pSettings;
    RECT m_bounds = { 0,0,0,0 };
};
using WebViewEnvironment = wil::com_ptr<ICoreWebView2Environment>;
using EnvironmentKey = std::pair<std::wstring, bool>;
// A video opt-in must never mutate an environment used by a normal browser or
// the offline renderer. WebView2 also requires distinct user-data folders for
// environments with different browser arguments.
std::map<EnvironmentKey, WebViewEnvironment> g_environments;
using EnvironmentCallback = std::function<void(HRESULT, WebViewEnvironment)>;
std::map<EnvironmentKey, std::vector<EnvironmentCallback>> g_pending_environments;

void CompleteEnvironment(const EnvironmentKey& key, HRESULT result,
                         WebViewEnvironment environment) {
    auto entry = g_pending_environments.find(key);
    if (entry == g_pending_environments.end()) return;
    auto callbacks = std::move(entry->second);
    g_pending_environments.erase(entry);
    if (SUCCEEDED(result)) g_environments[key] = environment;
    for (const auto& callback : callbacks) callback(result, environment);
}

// --------------------------------------------------------------------------

void MyWebView::Create(HWND hWnd,
    MyWebViewCreateParams params,
    PCWSTR pwUserDataFolder,
    PCWSTR pwProfileName)
{
    auto view = std::make_shared<MyWebViewImpl>(std::move(params));
    view->Initialize(view, hWnd, pwUserDataFolder, pwProfileName);
}

HRESULT InitWebViewRuntime(PCWSTR userDataFolder, bool allowMediaAutoplay,
    std::function<void(HRESULT, WebViewEnvironment)> callback)
{
    if (allowMediaAutoplay && (!userDataFolder || !*userDataFolder)) {
        callback(E_INVALIDARG, WebViewEnvironment{});
        return E_INVALIDARG;
    }
    const EnvironmentKey key(userDataFolder ? userDataFolder : L"", allowMediaAutoplay);
    const auto existing = g_environments.find(key);
    if (existing != g_environments.end()) {
        callback(S_OK, existing->second);
        return S_OK;
    }
    auto& pending = g_pending_environments[key];
    pending.push_back(std::move(callback));
    if (pending.size() > 1) return S_OK;
    auto options = Microsoft::WRL::Make<CoreWebView2EnvironmentOptions>();
    if (allowMediaAutoplay) {
        const auto result = options->put_AdditionalBrowserArguments(
            L"--autoplay-policy=no-user-gesture-required");
        if (FAILED(result)) {
            CompleteEnvironment(key, result, {});
            return result;
        }
    }
    const auto creationResult = CreateCoreWebView2EnvironmentWithOptions(nullptr, userDataFolder, options.Get(),
        Callback<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler>(
            [key](HRESULT result, ICoreWebView2Environment* env) -> HRESULT {
                WebViewEnvironment environment = env;
                if (SUCCEEDED(result) && !env) result = E_POINTER;
                CompleteEnvironment(key, result, environment);
                return result;
            }).Get());
    if (FAILED(creationResult)) CompleteEnvironment(key, creationResult, {});
    return creationResult;
}

void MyWebViewImpl::Initialize(const std::shared_ptr<MyWebViewImpl>& self,
                             HWND hWnd, PCWSTR pwUserDataFolder,
                             PCWSTR pwProfileName) {
    const auto params = m_params;
    std::wstring profileName = (pwProfileName != NULL) ? pwProfileName : L"";

    InitWebViewRuntime(pwUserDataFolder, params.allowMediaAutoplay,
        [=](HRESULT hr, WebViewEnvironment environment) -> void {
        if (params.creationCancelled()) return;
        if (FAILED(hr)) {
            params.onCreated(hr, nullptr);
            return;
        }

        // Lambda that handles the controller after creation (shared by both paths)
        auto onControllerCreated = Callback<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler>(
            [=](HRESULT hr, ICoreWebView2Controller* controller) -> HRESULT {
                if (params.creationCancelled()) {
                    if (controller) controller->Close();
                    return S_OK;
                }
                if (FAILED(hr) || !controller) {
                    params.onCreated(FAILED(hr) ? hr : E_POINTER, nullptr);
                    return FAILED(hr) ? hr : E_POINTER;
                }

                m_pController = controller;
                hr = controller->get_CoreWebView2(&m_pWebview);
                if (SUCCEEDED(hr) && m_pWebview) hr = m_pWebview->get_Settings(&m_pSettings);
                if (FAILED(hr) || !m_pSettings) {
                    params.onCreated(FAILED(hr) ? hr : E_POINTER, nullptr);
                    return FAILED(hr) ? hr : E_POINTER;
                }
                if (params.offscreen) {
                    RECT viewport = {0, 0, 1024, 768};
                    m_pController->put_IsVisible(FALSE);
                    m_pController->put_Bounds(viewport);
                }

                m_pSettings->put_AreDefaultContextMenusEnabled(FALSE);
#ifndef _DEBUG
                m_pSettings->put_AreDevToolsEnabled(FALSE);
#endif

                m_pWebview->add_NavigationStarting(
                    Callback<ICoreWebView2NavigationStartingEventHandler>(
                        [=](ICoreWebView2* sender, ICoreWebView2NavigationStartingEventArgs* args) -> HRESULT {
                            m_permissions.CancelAll();

                            wil::unique_cotaskmem_string url;
                            args->get_Uri(&url);
                            auto utf16Url = std::wstring(url.get());
                            auto utf8Url = utf8_encode(utf16Url);

                            BOOL isRedirected = FALSE;
                            args->get_IsRedirected(&isRedirected);

                            BOOL isPostMethod = FALSE;
                            ICoreWebView2HttpRequestHeaders* headers = NULL;
                            args->get_RequestHeaders(&headers);
                            if (headers != nullptr) {
                                // http POST method always set "Content-Type" header,
                                // so if "Content-Type" header exists,
                                // always allow navigation, without asking client code in dart side.
                                // If we skip the POST request below, all the headers will be discard,
                                // so the POST request will be failed, and this makes most of the html login-form failed.
                                headers->Contains(L"Content-Type", &isPostMethod);
                            }

                            bool userInitiated = true;
                            if (m_isNowGoBackForward
                                || isPostMethod == TRUE
                                || isRedirected == TRUE
                                || nowLoadingUrl.compare(url.get()) == 0
                                || utf16Url.rfind(L"data:text/html;", 0) == 0) {
                                // is triggered by loadUrl() or loadHtmlString(), not user initiated
                                // or is triggered by goBack / goForward
                                // then we don't ask client Dart code (onNavigationRequest) to allow/prevent loading url
                                nowLoadingUrl = L"";
                                m_isNowGoBackForward = false;
                                userInitiated = false;
                            }


                            if (m_hasNavigationDecision && userInitiated) {
                                // for a user-initiated request,
                                // cancel the request first, 
                                // and ask dart code to grant/deny this request
                                // if dart code deny, nothing happen
                                // if dart code grant, call loadUrl() to load url again
                                // Windows WebView2 doesn't support asynchronous decision,
                                // so we must cancel the request here, before dart code make decision
                                args->put_Cancel(TRUE);
                                __sendOnNavigationRequest(utf16Url, utf8Url, false);
                            } else {
                                // for a non-user-initiated request,
                                // just allow the request, and notify dart code onPageStarted()
                                UINT64 navigationId;
                                args->get_NavigationId(&navigationId);
                                __sendOnPageStarted(utf8Url, navigationId);
                            }                            
                            return S_OK;
                        }).Get(), NULL);

                m_pWebview->add_NewWindowRequested(
                    Callback<ICoreWebView2NewWindowRequestedEventHandler>(
                        [=](ICoreWebView2* sender, ICoreWebView2NewWindowRequestedEventArgs* args) -> HRESULT {
                            wil::unique_cotaskmem_string url;
                            args->get_Uri(&url);
                            auto utf16Url = std::wstring(url.get());
                            auto utf8Url = utf8_encode(utf16Url);

                            if (m_hasNavigationDecision) {
                                __sendOnNavigationRequest(utf16Url, utf8Url, true);
                            } else {
                                loadUrl(url.get());
                            }

                            args->put_Handled(TRUE); // ignore default handler
                            return S_OK;
                        }).Get(), NULL);

                m_pWebview->add_NavigationCompleted(
                    Callback<ICoreWebView2NavigationCompletedEventHandler>(
                        [=](ICoreWebView2* sender, ICoreWebView2NavigationCompletedEventArgs* args) -> HRESULT {
                            UINT64 navigationId = 0;
                            args->get_NavigationId(&navigationId);
                            std::string url = m_navigationMap[navigationId];
                            m_navigationMap.erase(navigationId);

                            BOOL success = FALSE;
                            args->get_IsSuccess(&success);
                            if (success) {
                                params.onPageFinished(url);
                                return S_OK;
                            }

                            int errCode = 0;
                            wil::com_ptr<ICoreWebView2NavigationCompletedEventArgs> _args = args;
                            auto args2 = _args.try_query<ICoreWebView2NavigationCompletedEventArgs2>();
                            if (args2) args2->get_HttpStatusCode(&errCode);

                            if (errCode != 0) { // no http status code found
                                params.onHttpError(url, errCode);                                    
                                params.onPageFinished(url);
                                return S_OK;
                            }

                            COREWEBVIEW2_WEB_ERROR_STATUS webErrorStatus;
                            args->get_WebErrorStatus(&webErrorStatus);
                            errCode = webErrorStatus;

                            // SSL certification error
                            switch (errCode) {
                                case COREWEBVIEW2_WEB_ERROR_STATUS_OPERATION_CANCELED:
                                    // user cancel navigation, or deny navigation. 
                                    // ignore this error
                                    return S_OK;
                                case COREWEBVIEW2_WEB_ERROR_STATUS_CERTIFICATE_COMMON_NAME_IS_INCORRECT:
                                case COREWEBVIEW2_WEB_ERROR_STATUS_CERTIFICATE_EXPIRED:
                                case COREWEBVIEW2_WEB_ERROR_STATUS_CLIENT_CERTIFICATE_CONTAINS_ERRORS:
                                case COREWEBVIEW2_WEB_ERROR_STATUS_CERTIFICATE_REVOKED:
                                case COREWEBVIEW2_WEB_ERROR_STATUS_CERTIFICATE_IS_INVALID:
                                    // for SSL certificate error
                                    params.onSslAuthError(url);
                                    params.onPageFinished(url);
                                    return S_OK;
                            }

                            // other non-http and non-ssl error
                            const char *errType = NULL;
                            switch (errCode) {
                                case COREWEBVIEW2_WEB_ERROR_STATUS_SERVER_UNREACHABLE:
                                    errType = "hostLookup";
                                    break;
                                case COREWEBVIEW2_WEB_ERROR_STATUS_TIMEOUT:
                                    errType = "timeout";
                                    break;
                                case COREWEBVIEW2_WEB_ERROR_STATUS_CONNECTION_ABORTED:
                                case COREWEBVIEW2_WEB_ERROR_STATUS_CONNECTION_RESET:
                                case COREWEBVIEW2_WEB_ERROR_STATUS_DISCONNECTED:
                                case COREWEBVIEW2_WEB_ERROR_STATUS_CANNOT_CONNECT:
                                    errType = "connect";
                                    break;
                                case COREWEBVIEW2_WEB_ERROR_STATUS_HOST_NAME_NOT_RESOLVED:
                                    errType = "hostLookup";
                                    break;
                                case COREWEBVIEW2_WEB_ERROR_STATUS_REDIRECT_FAILED:
                                    errType = "redirectLoop";
                                    break;
                                case COREWEBVIEW2_WEB_ERROR_STATUS_VALID_AUTHENTICATION_CREDENTIALS_REQUIRED:
                                    errType = "authentication";
                                    break;
                                case COREWEBVIEW2_WEB_ERROR_STATUS_VALID_PROXY_AUTHENTICATION_REQUIRED:
                                    errType = "proxyAuthentication";
                                    break;
                                case COREWEBVIEW2_WEB_ERROR_STATUS_ERROR_HTTP_INVALID_SERVER_RESPONSE:
                                case COREWEBVIEW2_WEB_ERROR_STATUS_OPERATION_CANCELED:
                                case COREWEBVIEW2_WEB_ERROR_STATUS_UNEXPECTED_ERROR:
                                default:
                                    errType = "unknown";
                                    break;
                            }
                            if (errType != NULL) {
                                // std::cout << "[native] errCode: " << errCode << std::endl;
                                params.onWebResourceError(url, errCode, errType);
                                params.onPageFinished(url);
                            }

                            return S_OK;
                        }).Get(), NULL);

                m_pWebview->add_DocumentTitleChanged(
                    Callback<ICoreWebView2DocumentTitleChangedEventHandler>(
                        [=](ICoreWebView2* sender, IUnknown* args) -> HRESULT {
                            wil::unique_cotaskmem_string title;
                            HRESULT hr = sender->get_DocumentTitle(&title);
                            if (FAILED(hr)) return S_OK;

                            auto utf8Title = utf8_encode(std::wstring(title.get()));
                            params.onPageTitleChanged(utf8Title);
                            return S_OK;
                        }).Get(), NULL);

                m_pWebview->add_HistoryChanged(
                    Callback<ICoreWebView2HistoryChangedEventHandler>(
                        [=](ICoreWebView2* sender, IUnknown* args) -> HRESULT {
                            if (params.onHistoryChanged) {
                                params.onHistoryChanged();
                            }

                            return S_OK;
                        })
                        .Get(), NULL);

                hr = m_pWebview->add_WebMessageReceived(
                    Callback<ICoreWebView2WebMessageReceivedEventHandler>(
                        [=](ICoreWebView2* sender, ICoreWebView2WebMessageReceivedEventArgs* args) -> HRESULT {
                            if (params.onWebMessageReceived != NULL) {
                                wil::unique_cotaskmem_string json;
                                HRESULT hr = args->get_WebMessageAsJson(&json);
                                if (SUCCEEDED(hr)) {
                                    params.onWebMessageReceived(Utf8FromUtf16(json.get()));
                                }
                            }
                            return S_OK;
                        }).Get(), NULL); /// &m_webMessageReceivedToken

                m_pController->add_AcceleratorKeyPressed(
                    Callback<ICoreWebView2AcceleratorKeyPressedEventHandler>(
                        [this](ICoreWebView2Controller*, ICoreWebView2AcceleratorKeyPressedEventArgs* args) -> HRESULT {
                            UINT key = 0;
                            COREWEBVIEW2_KEY_EVENT_KIND kind;
                            COREWEBVIEW2_PHYSICAL_KEY_STATUS status{};
                            if (FAILED(args->get_VirtualKey(&key)) ||
                                FAILED(args->get_KeyEventKind(&kind)) ||
                                FAILED(args->get_PhysicalKeyStatus(&status))) return S_OK;
                            const bool down = kind == COREWEBVIEW2_KEY_EVENT_KIND_KEY_DOWN ||
                                              kind == COREWEBVIEW2_KEY_EVENT_KIND_SYSTEM_KEY_DOWN;
                            const auto decision = PresentationKey(m_presentationKeys, key, down, status.WasKeyDown);
                            if (!decision.handled) return S_OK;
                            // Synchronously consume before sending anything to Flutter. The
                            // focused cross-origin player must never see this as a seek.
                            args->put_Handled(TRUE);
                            if (decision.dispatch && m_params.onPresentationKey) {
                                auto pressed = [](int vk) { return (GetKeyState(vk) & 0x8000) != 0; };
                                m_params.onPresentationKey(static_cast<int>(key), pressed(VK_CONTROL),
                                    pressed(VK_SHIFT), pressed(VK_MENU), pressed(VK_LWIN) || pressed(VK_RWIN));
                            }
                            return S_OK;
                        }).Get(), &m_acceleratorToken);

                hr = m_pController->add_MoveFocusRequested(
                    Callback<ICoreWebView2MoveFocusRequestedEventHandler>(
                        [=](ICoreWebView2Controller* sender, ICoreWebView2MoveFocusRequestedEventArgs* args) -> HRESULT {
                            COREWEBVIEW2_MOVE_FOCUS_REASON reason;
                            args->get_Reason(&reason);
                            params.onMoveFocusRequest(reason == COREWEBVIEW2_MOVE_FOCUS_REASON_NEXT);
                            return S_OK;
                        }).Get(), NULL);

                hr = m_pWebview->add_ContainsFullScreenElementChanged(
                    Callback<ICoreWebView2ContainsFullScreenElementChangedEventHandler>(
                        [=](ICoreWebView2* sender, IUnknown* args) -> HRESULT {
                            BOOL isFullScreen;
                            m_pWebview->get_ContainsFullScreenElement(&isFullScreen);
                            params.onFullScreenChanged(isFullScreen);
                            return S_OK;
                        })
                    .Get(), nullptr);

                hr = m_pWebview->add_PermissionRequested(
                    Callback<ICoreWebView2PermissionRequestedEventHandler>(
                        [=](ICoreWebView2* sender, ICoreWebView2PermissionRequestedEventArgs* args) -> HRESULT {
                            askFlutterPermission(args, params.onAskPermission);                           
                            return S_OK;
                    }).Get(), NULL);

                params.onCreated(hr, self);
                return hr;
            });

        // If a profileName is specified, use ICoreWebView2Environment10 to create
        // a controller with profile-based isolation (shared process, separate sessions).
        // See: https://learn.microsoft.com/en-us/microsoft-edge/webview2/concepts/multi-profile-support
        if (!profileName.empty()) {
            auto env10 = environment.try_query<ICoreWebView2Environment10>();
            if (env10 != NULL) {
                wil::com_ptr<ICoreWebView2ControllerOptions> options;
                HRESULT optHr = env10->CreateCoreWebView2ControllerOptions(&options);
                if (SUCCEEDED(optHr) && options != NULL) {
                    options->put_ProfileName(profileName.c_str());
                    const HRESULT started = env10->CreateCoreWebView2ControllerWithOptions(
                        hWnd, options.get(), onControllerCreated.Get());
                    if (FAILED(started)) params.onCreated(started, nullptr);
                    return;
                }
                std::cout << "[webview_win_floating] CreateCoreWebView2ControllerOptions failed, falling back to default controller" << std::endl;
            } else {
                std::cout << "[webview_win_floating] ICoreWebView2Environment10 not available, profileName ignored" << std::endl;
            }
        }

        // Standard path: no profile name, or profile API unavailable
        const HRESULT started = environment->CreateCoreWebView2Controller(
            hWnd, onControllerCreated.Get());
        if (FAILED(started)) params.onCreated(started, nullptr);
        });
}

void MyWebViewImpl::askFlutterPermission(wil::com_ptr<ICoreWebView2PermissionRequestedEventArgs> args, OnAskPermissionFunc onAskPermission)
{
    wil::com_ptr<ICoreWebView2Deferral> deferral;
    COREWEBVIEW2_PERMISSION_KIND kind;                           
    wil::unique_cotaskmem_string uri;

    if (FAILED(args->get_PermissionKind(&kind)) ||
        FAILED(args->get_Uri(&uri)) || !uri || !onAskPermission) {
        args->put_State(COREWEBVIEW2_PERMISSION_STATE_DENY);
        return;
    }
    // Autoplay is a per-request opt-in in OciDeck, never a saved site grant.
    // COREWEBVIEW2_PERMISSION_KIND_AUTOPLAY is ID 9 in newer runtimes; keeping
    // the wire ID here also supports SDKs predating that enum member.
    if (static_cast<int>(kind) == 9) {
        auto scoped = args.try_query<ICoreWebView2PermissionRequestedEventArgs3>();
        if (!scoped || FAILED(scoped->put_SavesInProfile(FALSE))) {
            args->put_State(COREWEBVIEW2_PERMISSION_STATE_DENY);
            return;
        }
    }
    if (FAILED(args->GetDeferral(&deferral)) || !deferral) {
        args->put_State(COREWEBVIEW2_PERMISSION_STATE_DENY);
        return;
    }
    const int id = m_permissions.Add([args, deferral](bool granted) {
        args->put_State(granted ? COREWEBVIEW2_PERMISSION_STATE_ALLOW
                               : COREWEBVIEW2_PERMISSION_STATE_DENY);
        deferral->Complete();
    });
    if (id == 0) return;
    try {
        onAskPermission(utf8_encode(std::wstring(uri.get())), kind, id);
    } catch (...) {
        m_permissions.Respond(id, false);
    }
}

void MyWebViewImpl::grantPermission(int deferralId, BOOL isGranted)
{
    m_permissions.Respond(deferralId, isGranted != FALSE);
}

MyWebViewImpl::~MyWebViewImpl()
{
    m_permissions.Close();
    m_presentationKeys = false;
    if (m_pController) {
        m_pController->remove_AcceleratorKeyPressed(m_acceleratorToken);
        m_pController->Close();
    }
    std::cout << "[webview_win_floating] MyWebViewImpl::~MyWebViewImpl()" << std::endl;
}

void MyWebViewImpl::setHasNavigationDecision(bool hasNavigationDecision)
{
    m_hasNavigationDecision = hasNavigationDecision;
}

void MyWebViewImpl::__sendOnNavigationRequest(std::wstring utf16Url, std::string utf8Url, bool isNewWindow) {
    m_lastNavigationRequestId++;
    m_navigationRequestMap[m_lastNavigationRequestId] = utf16Url;
    m_params.onNavigationRequest(m_lastNavigationRequestId, utf8Url, isNewWindow);
}

void MyWebViewImpl::__sendOnPageStarted(std::string url, UINT64 navigationId) {
    m_navigationMap[navigationId] = url;
    m_params.onPageStarted(url);

    // TODO: 
    // how to listen url change in WebView2 ?
    // we simulate 'onUrlChange' event here
    // but this cannot detect any url changed by javascript pushState()...
    m_params.onUrlChange(url);
}

void MyWebViewImpl::allowNavigationRequest(int requestId, bool isAllowed) {
    if (isAllowed) {
        auto utf16Url = m_navigationRequestMap[requestId];
        loadUrl(utf16Url.c_str());
    }
    m_navigationRequestMap.erase(requestId);
}

HRESULT MyWebViewImpl::loadUrl(LPCWSTR url)
{
    m_permissions.CancelAll();
    nowLoadingUrl = url;
    return m_pWebview->Navigate(url);
}

HRESULT MyWebViewImpl::loadHtmlString(LPCWSTR html)
{
    m_permissions.CancelAll();
    return m_pWebview->NavigateToString(html);
}

HRESULT MyWebViewImpl::runJavascript(LPCWSTR javaScriptString, bool ignoreResult, std::function<void(std::string)> callback)
{
    return m_pWebview->ExecuteScript(javaScriptString, Callback<ICoreWebView2ExecuteScriptCompletedHandler >(
        [callback, ignoreResult](HRESULT hr, LPCWSTR resultObjectAsJson) -> HRESULT {
            if (callback != nullptr) {
                if (ignoreResult) callback("");
                else callback(utf8_encode(resultObjectAsJson));
            }
            return hr;
        }).Get());
}

HRESULT MyWebViewImpl::addScriptChannelByName(
    LPCWSTR channelName, std::function<void(HRESULT)> completed)
{
    const std::wstring name(channelName);
    if (name.empty() || name.size() > 30 ||
        name.find_first_not_of(L"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_$") != std::wstring::npos) {
        return E_INVALIDARG;
    }
    // One document-start script; do not navigate until WebView2 confirms the
    // registration. Otherwise the bootstrap can run before its channel exists.
    const auto script = L"const " + name +
        L" = {postMessage(message) { window.chrome.webview.postMessage({JkChannelName:'" +
        name + L"', msg:message}); }};";
    return m_pWebview->AddScriptToExecuteOnDocumentCreated(script.c_str(),
        Callback<ICoreWebView2AddScriptToExecuteOnDocumentCreatedCompletedHandler>(
            [this, name, completed](HRESULT error, PCWSTR id) -> HRESULT {
                if (SUCCEEDED(error)) channelMap[name] = id;
                completed(error);
                return S_OK;
            }).Get());
}

void MyWebViewImpl::removeScriptChannelByName(LPCWSTR channelName)
{
    std::wstring key = channelName;
    if (channelMap.find(key) != channelMap.end())
    {
        std::wstring id = channelMap[key];
        m_pWebview->RemoveScriptToExecuteOnDocumentCreated(id.c_str());
        channelMap.erase(key);
    }
}

HRESULT MyWebViewImpl::updateBounds(RECT& bounds)
{
    m_bounds = bounds;
    return m_pController->put_Bounds(bounds);
}

HRESULT MyWebViewImpl::getBounds(RECT& bounds)
{
    bounds = m_bounds;
    return S_OK;
}

HRESULT MyWebViewImpl::setVisible(bool isVisible)
{
    return m_pController->put_IsVisible(m_params.offscreen ? FALSE : isVisible);
}

HRESULT MyWebViewImpl::setBackgroundColor(int32_t argb)
{
    COREWEBVIEW2_COLOR value;
    value.R = GetBValue(argb);
    value.G = GetGValue(argb);
    value.B = GetRValue(argb);
    value.A = 255;
    wil::com_ptr<ICoreWebView2Controller2> controller2 = m_pController.query<ICoreWebView2Controller2>();
    return controller2->put_DefaultBackgroundColor(value);
}

HRESULT MyWebViewImpl::requestFocus(bool isNext)
{
    m_pController->MoveFocus(isNext ? COREWEBVIEW2_MOVE_FOCUS_REASON_NEXT : COREWEBVIEW2_MOVE_FOCUS_REASON_PREVIOUS);
    return S_OK;
}

void MyWebViewImpl::enableJavascript(bool bEnable)
{
    m_pSettings->put_IsScriptEnabled(bEnable);
}

void MyWebViewImpl::enableStatusBar(bool bEnable)
{
    m_pSettings->put_IsStatusBarEnabled(bEnable);
}

void MyWebViewImpl::enableIsZoomControl(bool bEnable)
{
    m_pSettings->put_IsZoomControlEnabled(bEnable);
}

HRESULT MyWebViewImpl::setUserAgent(LPCWSTR userAgent)
{
    wil::com_ptr<ICoreWebView2Settings2> pSettings2;
    HRESULT hr = m_pSettings->QueryInterface(&pSettings2);
    if (SUCCEEDED(hr)) {
        hr = pSettings2->put_UserAgent(userAgent);
        return hr;
    }
    return E_FAIL;
}

bool MyWebViewImpl::canGoBack()
{
    BOOL value = FALSE;
    m_pWebview->get_CanGoBack(&value);
    return value;
}

bool MyWebViewImpl::canGoForward()
{
    BOOL value = FALSE;
    m_pWebview->get_CanGoForward(&value);
    return value;
}

void MyWebViewImpl::goBack()
{
    m_isNowGoBackForward = true;
    m_pWebview->GoBack();
}

void MyWebViewImpl::goForward()
{
    m_isNowGoBackForward = true;
    m_pWebview->GoForward();
}

void MyWebViewImpl::reload()
{
    m_pWebview->Reload();
}

void MyWebViewImpl::cancelNavigate()
{
    m_pWebview->Stop();
}

template<class T> wil::com_ptr<T> MyWebViewImpl::getProfile() {
    static_assert(std::is_base_of<ICoreWebView2Profile, T>::value, "T must inherit from <ICoreWebView2Profile>");
    wil::com_ptr<ICoreWebView2Profile> pProfile;

    auto pWebView_13 = m_pWebview.try_query<ICoreWebView2_13>();
    if (pWebView_13 != NULL) {
        pWebView_13->get_Profile(&pProfile);
    }

    if (pProfile == NULL) return wil::com_ptr<T>();
    return pProfile.try_query<T>();
}

HRESULT MyWebViewImpl::clearCache()
{
    HRESULT hr = E_FAIL;
    auto pProfile_2 = getProfile<ICoreWebView2Profile2>();
    if (pProfile_2 != NULL) {
        hr = pProfile_2->ClearBrowsingDataAll(NULL);
    }
    return hr;
}

HRESULT MyWebViewImpl::clearCookies()
{
    wil::com_ptr<ICoreWebView2CookieManager> cookieManager;
    auto webview2_2 = m_pWebview.try_query<ICoreWebView2_2>();
    if (webview2_2 == NULL) return E_FAIL;

    webview2_2->get_CookieManager(&cookieManager);
    if (cookieManager == NULL) return E_FAIL;

    return cookieManager->DeleteAllCookies();
}

HRESULT MyWebViewImpl::suspend()
{
    auto webview2_3 = m_pWebview.try_query<ICoreWebView2_3>();
    if (webview2_3 == NULL) return E_FAIL;
    return webview2_3->TrySuspend(Callback<ICoreWebView2TrySuspendCompletedHandler>(
        [=](HRESULT errorCode, BOOL isSuccessful) -> HRESULT {
            return S_OK;
        }).Get());
}

HRESULT MyWebViewImpl::resume()
{
    auto webview2_3 = m_pWebview.try_query<ICoreWebView2_3>();
    if (webview2_3 == NULL) return E_FAIL;
    return webview2_3->Resume();
}

void MyWebViewImpl::openDevTools()
{
    m_pWebview->OpenDevToolsWindow();
}