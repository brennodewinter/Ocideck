#include "webview_win_floating_plugin.h"

// This must be included before many other Windows headers.
#include <windows.h>

// For getPlatformVersion; remove unless needed for your plugin implementation.
#include <VersionHelpers.h>

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <sstream>

// Jacky {
#include "my_webview.h"

// utf8ToUtf16(): convert utf8 to utf16, with MultiByteToWideChar()
std::wstring utf8ToUtf16(const std::string& utf8Str) {
  if (utf8Str.empty()) return std::wstring();
    
  int wideLen = MultiByteToWideChar(CP_UTF8, 0, utf8Str.c_str(), -1, nullptr, 0);
  if (wideLen == 0) {
    std::cout << "[webview_win_floating][native] MultiByteToWideChar fail" << std::endl;
    return std::wstring();
  }
    
  std::vector<wchar_t> wideBuffer(wideLen);
  int result = MultiByteToWideChar(CP_UTF8, 0, utf8Str.c_str(), -1, wideBuffer.data(), wideLen);
  if (result == 0) return std::wstring();
    
  return std::wstring(wideBuffer.data(), wideLen - 1);
}

// Jacky }

namespace webview_win_floating {

namespace {
template <typename T>
const T* GetArgument(const flutter::EncodableMap& arguments, const char* key) {
  const auto it = arguments.find(flutter::EncodableValue(key));
  return it == arguments.end() ? nullptr : std::get_if<T>(&it->second);
}
}  // namespace

void WebviewWinFloatingPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows *registrar) {
  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          registrar->messenger(), "webview_win_floating",
          &flutter::StandardMethodCodec::GetInstance());

  auto plugin = std::make_unique<WebviewWinFloatingPlugin>();

  channel->SetMethodCallHandler(
      [plugin_pointer = plugin.get()](const auto &call, auto result) {
        plugin_pointer->HandleMethodCall(call, std::move(result));
      });

  //Jacky {
  plugin->m_nativeHWND = registrar->GetView()->GetNativeWindow();
  plugin->m_MethodChannel = std::move(channel);
  // Jacky }

  registrar->AddPlugin(std::move(plugin));
}

WebviewWinFloatingPlugin::WebviewWinFloatingPlugin() {}

WebviewWinFloatingPlugin::~WebviewWinFloatingPlugin() {
  std::cout << "[webview_win_floating] ~WebviewWinFloatingPlugin(): plugin disposing now" << std::endl;
  destroyAllWebViews(false);
}

void WebviewWinFloatingPlugin::createWebview(const flutter::MethodCall<flutter::EncodableValue> &method_call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> &result,
    int webviewId, std::string url, std::string userDataFolder, std::string profileName) {

  m_pendingCreations[webviewId] = std::move(result);
  std::weak_ptr<CreationResult> pending = m_pendingCreations.at(webviewId);
  MyWebViewCreateParams params;
  const auto& creation = std::get<flutter::EncodableMap>(*method_call.arguments());
  const auto* hidden = GetArgument<bool>(creation, "offscreen");
  params.offscreen = hidden && *hidden;
  const auto* autoplay = GetArgument<bool>(creation, "allowMediaAutoplay");
  params.allowMediaAutoplay = autoplay && *autoplay;

  params.creationCancelled = [pending] { return pending.expired(); };
  params.onCreated = [this, pending, webviewId, url](
      HRESULT hr, std::shared_ptr<MyWebView> webview) {
    const auto reply = pending.lock();
    if (!reply) return;
    m_pendingCreations.erase(webviewId);
    if (webview != nullptr && SUCCEEDED(hr)) {
      m_webviewMap[webviewId] = webview;
      std::cout << "[webview] native create: id = " << webviewId << std::endl;
      if (!url.empty()) webview->loadUrl(utf8ToUtf16(url).c_str());
      reply->Success(flutter::EncodableValue(true));
    } else {
      std::cerr << "[webview] native create failed. result = " << hr << std::endl;
      reply->Error("[webview] native create failed.");
    }
  };

  params.onNavigationRequest = [=](int requestId, std::string url, bool isNewWindow) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("requestId")] = flutter::EncodableValue(requestId);
    arguments[flutter::EncodableValue("url")] = flutter::EncodableValue(url);
    arguments[flutter::EncodableValue("isNewWindow")] = flutter::EncodableValue(isNewWindow);
    m_MethodChannel->InvokeMethod("onNavigationRequest", std::make_unique<flutter::EncodableValue>(arguments));
  };
  
  params.onPageStarted = [=](std::string url) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("url")] = flutter::EncodableValue(url);
    m_MethodChannel->InvokeMethod("onPageStarted", std::make_unique<flutter::EncodableValue>(arguments));
  };
  
  params.onPageFinished = [=](std::string url) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("url")] = flutter::EncodableValue(url);
    m_MethodChannel->InvokeMethod("onPageFinished", std::make_unique<flutter::EncodableValue>(arguments));
  };
  
  params.onHttpError = [=](std::string url, int errCode) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("url")] = flutter::EncodableValue(url);
    arguments[flutter::EncodableValue("errCode")] = flutter::EncodableValue(errCode);
    m_MethodChannel->InvokeMethod("onHttpError", std::make_unique<flutter::EncodableValue>(arguments));
  };
  
  params.onSslAuthError = [=](std::string url) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("url")] = flutter::EncodableValue(url);
    m_MethodChannel->InvokeMethod("onSslAuthError", std::make_unique<flutter::EncodableValue>(arguments));
  };

  params.onWebResourceError = [=](std::string url, int errCode, std::string errType) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("url")] = flutter::EncodableValue(url);
    arguments[flutter::EncodableValue("errCode")] = flutter::EncodableValue(errCode);
    arguments[flutter::EncodableValue("errType")] = flutter::EncodableValue(errType);
    m_MethodChannel->InvokeMethod("onWebResourceError", std::make_unique<flutter::EncodableValue>(arguments));
  };

  params.onUrlChange = [=](std::string url) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("url")] = flutter::EncodableValue(url);
    m_MethodChannel->InvokeMethod("onUrlChange", std::make_unique<flutter::EncodableValue>(arguments));
  };

  params.onPageTitleChanged = [=](std::string title) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("title")] = flutter::EncodableValue(title);
    m_MethodChannel->InvokeMethod("onPageTitleChanged", std::make_unique<flutter::EncodableValue>(arguments));
  };
  
  params.onWebMessageReceived = [=](std::string message) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("message")] = flutter::EncodableValue(message);
    m_MethodChannel->InvokeMethod("OnWebMessageReceived", std::make_unique<flutter::EncodableValue>(arguments));
  };
  
  params.onMoveFocusRequest = [=](bool isNext) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("isNext")] = flutter::EncodableValue(isNext);
    m_MethodChannel->InvokeMethod("onMoveFocusRequest", std::make_unique<flutter::EncodableValue>(arguments));
  };
  
  params.onFullScreenChanged = [=](BOOL isFullScreen) -> void {
    // TODO: Android webview does'n support fullscreen listener... should we support ONLY in windows ???
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("isFullScreen")] = flutter::EncodableValue(isFullScreen ? true : false);
    m_MethodChannel->InvokeMethod("OnFullScreenChanged", std::make_unique<flutter::EncodableValue>(arguments));
  };
  
  params.onHistoryChanged = [=]() -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    m_MethodChannel->InvokeMethod("onHistoryChanged", std::make_unique<flutter::EncodableValue>(arguments));
  };
  
  params.onPresentationKey = [=](int key, bool control, bool shift, bool alt, bool meta) {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("key")] = flutter::EncodableValue(key);
    arguments[flutter::EncodableValue("control")] = flutter::EncodableValue(control);
    arguments[flutter::EncodableValue("shift")] = flutter::EncodableValue(shift);
    arguments[flutter::EncodableValue("alt")] = flutter::EncodableValue(alt);
    arguments[flutter::EncodableValue("meta")] = flutter::EncodableValue(meta);
    m_MethodChannel->InvokeMethod("onPresentationKey", std::make_unique<flutter::EncodableValue>(arguments));
  };

  params.onAskPermission = [=](std::string url, int kind, int deferralId) -> void {
    flutter::EncodableMap arguments;
    arguments[flutter::EncodableValue("webviewId")] = flutter::EncodableValue(webviewId);
    arguments[flutter::EncodableValue("url")] = flutter::EncodableValue(url);
    arguments[flutter::EncodableValue("kind")] = flutter::EncodableValue(kind);
    arguments[flutter::EncodableValue("deferralId")] = flutter::EncodableValue(deferralId);
    m_MethodChannel->InvokeMethod("onAskPermission", std::make_unique<flutter::EncodableValue>(arguments));
  };

  MyWebView::Create(m_nativeHWND, params, utf8ToUtf16(userDataFolder).c_str(), utf8ToUtf16(profileName).c_str());
}

void WebviewWinFloatingPlugin::destroyAllWebViews(bool notify) {
  auto pending = std::move(m_pendingCreations);
  m_pendingCreations.clear();
  m_webviewMap.clear();
  if (notify) {
    for (const auto& entry : pending) entry.second->Error("creation_cancelled");
  }
}

void WebviewWinFloatingPlugin::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue> &method_call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {

  //std::cout << "native HandleMethodCall(): " << method_call.method_name() << std::endl;

  if (method_call.method_name().compare("init") == 0) {
    // called when hot-restart in debug mode, and clear all the old webviews which created before hot-restart
    destroyAllWebViews(true);
    result->Success();
    return;
  }

  const auto* values = std::get_if<flutter::EncodableMap>(method_call.arguments());
  if (!values) return result->Error("invalid_arguments", "Expected an argument map");
  const auto& arguments = *values;
  const auto* id = GetArgument<int>(arguments, "webviewId");
  if (!id) return result->Error("invalid_arguments", "Expected an integer webviewId");
  const int webviewId = *id;

  const auto& method = method_call.method_name();
  if (method == "dispose") {
    const auto pending = m_pendingCreations.find(webviewId);
    if (pending != m_pendingCreations.end()) {
      pending->second->Error("creation_cancelled");
      m_pendingCreations.erase(pending);
    }
    m_webviewMap.erase(webviewId);
    return result->Success(flutter::EncodableValue(true));
  }
  const bool isCreateCall = method == "create";
  const auto existing = m_webviewMap.find(webviewId);
  auto webview = existing == m_webviewMap.end() ? nullptr : existing->second;
  if (webview == nullptr && !isCreateCall) {
    result->Error("webview hasn't created");
    return;
  }

  if (isCreateCall) {
    if (webview || m_pendingCreations.count(webviewId)) {
      return result->Error("webview_exists");
    }
    const auto* urlArg = GetArgument<std::string>(arguments, "url");
    if (!urlArg) return result->Error("invalid_arguments", "Invalid url");
    const auto& url = *urlArg;
    const auto* userDataFolderArg = GetArgument<std::string>(arguments, "userDataFolder");
    if (!userDataFolderArg) return result->Error("invalid_arguments", "Invalid userDataFolder");
    const auto& userDataFolder = *userDataFolderArg;
    const auto* profileNameArg = GetArgument<std::string>(arguments, "profileName");
    if (!profileNameArg) return result->Error("invalid_arguments", "Invalid profileName");
    const auto& profileName = *profileNameArg;
    createWebview(method_call, result, webviewId, url, userDataFolder, profileName);
  } else if (method_call.method_name().compare("setHasNavigationDecision") == 0) {
    const auto* hasNavigationDecisionArg = GetArgument<bool>(arguments, "hasNavigationDecision");
    if (!hasNavigationDecisionArg) return result->Error("invalid_arguments", "Invalid hasNavigationDecision");
    const auto& hasNavigationDecision = *hasNavigationDecisionArg;
    webview->setHasNavigationDecision(hasNavigationDecision);
    result->Success();
  } else if (method_call.method_name().compare("allowNavigationRequest") == 0) {
    const auto* requestIdArg = GetArgument<int>(arguments, "requestId");
    if (!requestIdArg) return result->Error("invalid_arguments", "Invalid requestId");
    const auto& requestId = *requestIdArg;
    const auto* isAllowedArg = GetArgument<bool>(arguments, "isAllowed");
    if (!isAllowedArg) return result->Error("invalid_arguments", "Invalid isAllowed");
    const auto& isAllowed = *isAllowedArg;
    webview->allowNavigationRequest(requestId, isAllowed);
    result->Success();
  } else if (method_call.method_name().compare("updateBounds") == 0) {
    const auto* left = GetArgument<int>(arguments, "left");
    const auto* top = GetArgument<int>(arguments, "top");
    const auto* right = GetArgument<int>(arguments, "right");
    const auto* bottom = GetArgument<int>(arguments, "bottom");
    if (!left || !top || !right || !bottom) {
      return result->Error("invalid_arguments", "Invalid bounds");
    }
    RECT bounds{*left, *top, *right, *bottom};
    webview->updateBounds(bounds);
    result->Success(flutter::EncodableValue(true));
  } else if (method_call.method_name().compare("loadUrl") == 0) {
    const auto* urlArg = GetArgument<std::string>(arguments, "url");
    if (!urlArg) return result->Error("invalid_arguments", "Invalid url");
    const auto& url = *urlArg;
    auto hr = webview->loadUrl(utf8ToUtf16(url).c_str());
    result->Success(flutter::EncodableValue(SUCCEEDED(hr)));
  } else if (method_call.method_name().compare("loadHtmlString") == 0) {
    const auto* htmlArg = GetArgument<std::string>(arguments, "html");
    if (!htmlArg) return result->Error("invalid_arguments", "Invalid html");
    const auto& html = *htmlArg;
    auto hr = webview->loadHtmlString(utf8ToUtf16(html).c_str());
    result->Success(flutter::EncodableValue(SUCCEEDED(hr)));

    const auto baseUrl = arguments.find(flutter::EncodableValue("baseUrl"));
    if (baseUrl != arguments.end() && !baseUrl->second.IsNull()) {
      static bool g_isPrompted_baseUrl = false;
      if (!g_isPrompted_baseUrl) {
        std::cout << "[win_webview_floating] loadHtmlString() ignore 'baseUrl' parameter in Windows. WebView2 doesn't support. ref: https://github.com/MicrosoftEdge/WebView2Feedback/issues/530" << std::endl;
        g_isPrompted_baseUrl = true;
      }
    }

  } else if (method_call.method_name().compare("runJavascript") == 0) {
    const auto* javaScriptStringArg = GetArgument<std::string>(arguments, "javaScriptString");
    if (!javaScriptStringArg) return result->Error("invalid_arguments", "Invalid javaScriptString");
    const auto& javaScriptString = *javaScriptStringArg;
    const auto* ignoreResultArg = GetArgument<bool>(arguments, "ignoreResult");
    if (!ignoreResultArg) return result->Error("invalid_arguments", "Invalid ignoreResult");
    const auto& ignoreResult = *ignoreResultArg;
    std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>> shared_result = std::move(result);
    auto hr = webview->runJavascript(utf8ToUtf16(javaScriptString).c_str(), ignoreResult, [shared_result, ignoreResult](std::string result) -> void {
      if (ignoreResult) {
        shared_result->Success();
      } else {
        shared_result->Success(flutter::EncodableValue(result));
      }
    });
    if (FAILED(hr)) shared_result->Error("runJavascript() error");
  } else if (method_call.method_name().compare("addScriptChannelByName") == 0) {
    const auto* channelNameArg = GetArgument<std::string>(arguments, "channelName");
    if (!channelNameArg) return result->Error("invalid_arguments", "Invalid channelName");
    const auto& channelName = *channelNameArg;
    std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>> completion = std::move(result);
    auto hr = webview->addScriptChannelByName(utf8ToUtf16(channelName).c_str(), [completion](HRESULT error) {
      if (SUCCEEDED(error)) completion->Success();
      else completion->Error("script_channel_registration_failed");
    });
    if (FAILED(hr)) completion->Error("script_channel_registration_failed");
  } else if (method_call.method_name().compare("removeScriptChannelByName") == 0) {
    const auto* channelNameArg = GetArgument<std::string>(arguments, "channelName");
    if (!channelNameArg) return result->Error("invalid_arguments", "Invalid channelName");
    const auto& channelName = *channelNameArg;
    webview->removeScriptChannelByName(utf8ToUtf16(channelName).c_str());
    result->Success();
  } else if (method_call.method_name().compare("setFullScreen") == 0) {
    const auto* isFullScreenArg = GetArgument<bool>(arguments, "isFullScreen");
    if (!isFullScreenArg) return result->Error("invalid_arguments", "Invalid isFullScreen");
    const auto& isFullScreen = *isFullScreenArg;
    if (isFullScreen) {
      RECT bounds;
      if (!GetClientRect(m_nativeHWND, &bounds)) {
        return result->Error("invalid_bounds", "Could not read the WebView parent bounds");
      }
      webview->updateBounds(bounds);
    }
    result->Success(flutter::EncodableValue(true));
  } else if (method_call.method_name().compare("setVisibility") == 0) {
    const auto* isVisibleArg = GetArgument<bool>(arguments, "isVisible");
    if (!isVisibleArg) return result->Error("invalid_arguments", "Invalid isVisible");
    const auto& isVisible = *isVisibleArg;
    webview->setVisible(isVisible);
    result->Success(flutter::EncodableValue(true));
  } else if (method_call.method_name().compare("enableJavascript") == 0) {
    const auto* isEnableArg = GetArgument<bool>(arguments, "isEnable");
    if (!isEnableArg) return result->Error("invalid_arguments", "Invalid isEnable");
    const auto& isEnable = *isEnableArg;
    webview->enableJavascript(isEnable);
    result->Success(flutter::EncodableValue(true));
  } else if (method_call.method_name().compare("enableStatusBar") == 0) {
       const auto* isEnableArg = GetArgument<bool>(arguments, "isEnable");
       if (!isEnableArg) return result->Error("invalid_arguments", "Invalid isEnable");
       const auto& isEnable = *isEnableArg;
       webview->enableStatusBar(isEnable);
       result->Success(flutter::EncodableValue(true));
  } else if (method_call.method_name().compare("enableIsZoomControl") == 0) {
         const auto* isEnableArg = GetArgument<bool>(arguments, "isEnable");
         if (!isEnableArg) return result->Error("invalid_arguments", "Invalid isEnable");
         const auto& isEnable = *isEnableArg;
         webview->enableIsZoomControl(isEnable);
         result->Success(flutter::EncodableValue(true));
  } else if (method_call.method_name().compare("setUserAgent") == 0) {
    const auto* userAgentArg = GetArgument<std::string>(arguments, "userAgent");
    if (!userAgentArg) return result->Error("invalid_arguments", "Invalid userAgent");
    const auto& userAgent = *userAgentArg;
    HRESULT hr = webview->setUserAgent(utf8ToUtf16(userAgent).c_str());
    result->Success(flutter::EncodableValue(SUCCEEDED(hr) ? true : false));
  } else if (method_call.method_name().compare("canGoBack") == 0) {
    bool allow = webview->canGoBack();
    result->Success(flutter::EncodableValue(allow));
  } else if (method_call.method_name().compare("canGoForward") == 0) {
    bool allow = webview->canGoForward();
    result->Success(flutter::EncodableValue(allow));
  } else if (method_call.method_name().compare("goBack") == 0) {
    webview->goBack();
    result->Success();
  } else if (method_call.method_name().compare("goForward") == 0) {
    webview->goForward();
    result->Success();
  } else if (method_call.method_name().compare("reload") == 0) {
    webview->reload();
    result->Success();
  } else if (method_call.method_name().compare("cancelNavigate") == 0) {
    webview->cancelNavigate();
    result->Success();

  } else if (method_call.method_name().compare("clearCache") == 0) {
    webview->clearCache();
    result->Success();
  } else if (method_call.method_name().compare("clearCookies") == 0) {
    HRESULT hr = webview->clearCookies();
    result->Success(flutter::EncodableValue(SUCCEEDED(hr)));

  } else if (method_call.method_name().compare("setPresentationKeys") == 0) {
    const auto* enabled = GetArgument<bool>(arguments, "enabled");
    if (!enabled) return result->Error("invalid_arguments", "Invalid enabled");
    webview->setPresentationKeys(*enabled);
    result->Success();

  } else if (method_call.method_name().compare("requestFocus") == 0) {
    webview->requestFocus(true);
    result->Success();

  } else if (method_call.method_name().compare("setBackgroundColor") == 0) {
    const auto* wide = GetArgument<int64_t>(arguments, "color");
    const auto* narrow = GetArgument<int>(arguments, "color");
    if (!wide && !narrow) return result->Error("invalid_arguments", "Invalid color");
    webview->setBackgroundColor(wide ? static_cast<int32_t>(*wide) : *narrow);
    result->Success();

  } else if (method_call.method_name().compare("suspend") == 0) {
    webview->setVisible(false);
    webview->suspend();
    result->Success();
  } else if (method_call.method_name().compare("resume") == 0) {
    webview->resume();
    webview->setVisible(true);
    result->Success();

  } else if (method_call.method_name().compare("grantPermission") == 0) {
    const auto* deferralIdArg = GetArgument<int>(arguments, "deferralId");
    if (!deferralIdArg) return result->Error("invalid_arguments", "Invalid deferralId");
    const auto& deferralId = *deferralIdArg;
    const auto* isGrantedArg = GetArgument<bool>(arguments, "isGranted");
    if (!isGrantedArg) return result->Error("invalid_arguments", "Invalid isGranted");
    const auto& isGranted = *isGrantedArg;
    webview->grantPermission(deferralId, isGranted);
    result->Success();    
  } else if (method_call.method_name().compare("openDevTools") == 0) {
    webview->openDevTools();
    result->Success();
  } else {
    result->NotImplemented();
  }
}

}  // namespace webview_win_floating
