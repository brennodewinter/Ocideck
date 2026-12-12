#include "system_capture.h"

#include "../../native/audio_tools/capture_startup_state.h"

#include <audioclient.h>
#include <mmdeviceapi.h>

#include <flutter/encodable_value.h>
#include <flutter/event_channel.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <cstring>
#include <atomic>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;

constexpr int kPcmMessage = 1;
constexpr int kEndedMessage = 2;

HWND g_window = nullptr;
std::unique_ptr<flutter::EventSink<EncodableValue>> g_sink;
std::unique_ptr<flutter::MethodChannel<EncodableValue>> g_methods;
std::unique_ptr<flutter::EventChannel<EncodableValue>> g_channel;
std::thread g_thread;
HANDLE g_stop = nullptr;
std::atomic<bool> g_running{false};
bool g_deliver_events = false;

void PostEnded(const char* cause) {
  if (g_window == nullptr) return;
  auto* text = new std::string(cause);
  if (!PostMessage(g_window, kSystemCaptureMessage, kEndedMessage,
                   reinterpret_cast<LPARAM>(text))) delete text;
}

void PostPcm(std::vector<uint8_t> bytes) {
  if (g_window == nullptr || bytes.empty()) return;
  auto* owned = new std::vector<uint8_t>(std::move(bytes));
  if (!PostMessage(g_window, kSystemCaptureMessage, kPcmMessage,
                   reinterpret_cast<LPARAM>(owned))) delete owned;
}

void AppendS16(const BYTE* data, UINT32 frames, const WAVEFORMATEX* format,
               std::vector<uint8_t>* out) {
  const UINT32 channels = format->nChannels;
  bool is_float = format->wFormatTag == WAVE_FORMAT_IEEE_FLOAT;
  WORD bits = format->wBitsPerSample;
  if (format->wFormatTag == WAVE_FORMAT_EXTENSIBLE && format->cbSize >= 22) {
    const auto* ext = reinterpret_cast<const WAVEFORMATEXTENSIBLE*>(format);
    if (ext->Samples.wValidBitsPerSample != 0) {
      bits = ext->Samples.wValidBitsPerSample;
    }
    static const GUID kIeeeFloat = {
        0x00000003, 0x0000, 0x0010,
        {0x80, 0x00, 0x00, 0xaa, 0x00, 0x38, 0x9b, 0x71}};
    is_float = ext->SubFormat == kIeeeFloat;
  }
  const size_t before = out->size();
  out->resize(before + static_cast<size_t>(frames) * channels * 2);
  auto* dst = reinterpret_cast<int16_t*>(out->data() + before);
  if (is_float && bits == 32) {
    const auto* src = reinterpret_cast<const float*>(data);
    for (UINT32 i = 0; i < frames * channels; ++i) {
      float s = src[i];
      if (s > 1) s = 1;
      if (s < -1) s = -1;
      dst[i] = static_cast<int16_t>(s * 32767);
    }
    return;
  }
  if (!is_float && bits == 16) {
    memcpy(dst, data, static_cast<size_t>(frames) * channels * 2);
    return;
  }
  memset(dst, 0, static_cast<size_t>(frames) * channels * 2);
}

struct CaptureArgs {
  ocideck::CaptureStartupState startup;
};

void CaptureMain(std::shared_ptr<CaptureArgs> args) {
  const HRESULT init = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  IMMDeviceEnumerator* enumerator = nullptr;
  IMMDevice* device = nullptr;
  IAudioClient* client = nullptr;
  IAudioCaptureClient* capture = nullptr;
  WAVEFORMATEX* mix = nullptr;
  HANDLE audio_event = CreateEvent(nullptr, FALSE, FALSE, nullptr);

  class Notify : public IMMNotificationClient {
   public:
    STDMETHODIMP QueryInterface(REFIID riid, void** object) override {
      if (riid == __uuidof(IUnknown) ||
          riid == __uuidof(IMMNotificationClient)) {
        *object = this;
        AddRef();
        return S_OK;
      }
      *object = nullptr;
      return E_NOINTERFACE;
    }
    STDMETHODIMP_(ULONG) AddRef() override {
      return InterlockedIncrement(&references_);
    }
    STDMETHODIMP_(ULONG) Release() override {
      const auto remaining = InterlockedDecrement(&references_);
      if (remaining == 0) delete this;
      return remaining;
    }
    void Deactivate() {
      std::lock_guard<std::mutex> lock(callback_mutex_);
      active_ = false;
    }
    STDMETHODIMP OnDeviceStateChanged(LPCWSTR, DWORD) override { return S_OK; }
    STDMETHODIMP OnDeviceAdded(LPCWSTR) override { return S_OK; }
    STDMETHODIMP OnDeviceRemoved(LPCWSTR) override { return S_OK; }
    STDMETHODIMP OnDefaultDeviceChanged(EDataFlow flow, ERole,
                                        LPCWSTR) override {
      // Een nieuw standaard-uitvoerapparaat volgen we niet. Stoppen.
      if (flow == eRender) {
        HandleSourceLoss();
      }
      return S_OK;
    }
    STDMETHODIMP OnPropertyValueChanged(LPCWSTR, const PROPERTYKEY) override {
      return S_OK;
    }
   private:
    void HandleSourceLoss() {
      std::lock_guard<std::mutex> lock(callback_mutex_);
      if (!active_) return;
      active_ = false;
      SetEvent(g_stop);
      PostEnded("sourceLost");
    }
    volatile LONG references_ = 1;
    std::mutex callback_mutex_;
    bool active_ = true;
  };

  HRESULT hr = CoCreateInstance(
      __uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
      __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(&enumerator));
  Notify* notify = nullptr;
  if (SUCCEEDED(hr)) {
    hr = enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device);
  }
  if (SUCCEEDED(hr) && device != nullptr) {
    notify = new Notify();
    enumerator->RegisterEndpointNotificationCallback(notify);
    hr = device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr,
                          reinterpret_cast<void**>(&client));
  }
  if (SUCCEEDED(hr)) hr = client->GetMixFormat(&mix);
  if (SUCCEEDED(hr)) {
    hr = client->Initialize(
        AUDCLNT_SHAREMODE_SHARED,
        AUDCLNT_STREAMFLAGS_LOOPBACK | AUDCLNT_STREAMFLAGS_EVENTCALLBACK,
        1000000, 0, mix, nullptr);
  }
  if (SUCCEEDED(hr)) hr = client->SetEventHandle(audio_event);
  if (SUCCEEDED(hr)) {
    hr = client->GetService(__uuidof(IAudioCaptureClient),
                            reinterpret_cast<void**>(&capture));
  }
  if (SUCCEEDED(hr) && WaitForSingleObject(g_stop, 0) == WAIT_OBJECT_0) {
    hr = E_ABORT;
  }
  if (SUCCEEDED(hr)) hr = client->Start();
  const int rate = SUCCEEDED(hr) && mix != nullptr ? mix->nSamplesPerSec : 0;
  const int channels = SUCCEEDED(hr) && mix != nullptr ? mix->nChannels : 0;
  args->startup.Publish({static_cast<int32_t>(hr), rate, channels});
  if (SUCCEEDED(hr)) {
    std::vector<uint8_t> pending;
    const size_t flush_at =
        static_cast<size_t>(rate > 0 ? rate : 1) * channels;
    while (WaitForSingleObject(g_stop, 0) != WAIT_OBJECT_0) {
      const auto waited = WaitForSingleObject(audio_event, 200);
      if (WaitForSingleObject(g_stop, 0) == WAIT_OBJECT_0) break;
      if (waited == WAIT_TIMEOUT) continue;
      if (waited != WAIT_OBJECT_0) {
        PostEnded("sourceLost");
        break;
      }
      while (WaitForSingleObject(g_stop, 0) != WAIT_OBJECT_0) {
        UINT32 packet = 0;
        HRESULT status = capture->GetNextPacketSize(&packet);
        if (FAILED(status)) {
          PostEnded("sourceLost");
          SetEvent(g_stop);
          break;
        }
        if (packet == 0) break;
        BYTE* data = nullptr;
        UINT32 frames = 0;
        DWORD flags = 0;
        status = capture->GetBuffer(&data, &frames, &flags, nullptr, nullptr);
        if (FAILED(status)) {
          PostEnded("sourceLost");
          SetEvent(g_stop);
          break;
        }
        if ((flags & AUDCLNT_BUFFERFLAGS_SILENT) != 0 || data == nullptr) {
          std::vector<BYTE> zeros(
              static_cast<size_t>(frames) * mix->nBlockAlign, 0);
          AppendS16(zeros.data(), frames, mix, &pending);
        } else {
          AppendS16(data, frames, mix, &pending);
        }
        if (FAILED(capture->ReleaseBuffer(frames))) {
          PostEnded("sourceLost");
          SetEvent(g_stop);
          break;
        }
        if (pending.size() >= flush_at) {
          PostPcm(std::move(pending));
          pending.clear();
        }
      }
    }
    if (!pending.empty()) PostPcm(std::move(pending));
    client->Stop();
  }
  if (notify != nullptr && enumerator != nullptr) {
    notify->Deactivate();
    const auto unregistered = enumerator->UnregisterEndpointNotificationCallback(notify);
    if (SUCCEEDED(unregistered) || unregistered == HRESULT_FROM_WIN32(ERROR_NOT_FOUND)) {
      notify->Release();
    }
  }
  if (mix != nullptr) CoTaskMemFree(mix);
  if (capture != nullptr) capture->Release();
  if (client != nullptr) client->Release();
  if (device != nullptr) device->Release();
  if (enumerator != nullptr) enumerator->Release();
  if (audio_event != nullptr) CloseHandle(audio_event);
  if (SUCCEEDED(init)) CoUninitialize();
  g_running = false;
}

void Fail(std::unique_ptr<flutter::MethodResult<EncodableValue>> result,
          const char* code, const char* message) {
  result->Error(code, message);
}

std::unique_ptr<flutter::MethodResult<EncodableValue>> g_open_result;
std::shared_ptr<CaptureArgs> g_start_args;
UINT_PTR g_start_timer = 0;
std::chrono::steady_clock::time_point g_start_deadline;

void FinishPendingStartup() {
  KillTimer(nullptr, g_start_timer);
  g_start_timer = 0;
  g_start_args.reset();
}

void CALLBACK CheckStartup(HWND, UINT, UINT_PTR timer, DWORD) {
  if (timer != g_start_timer || !g_start_args || !g_open_result) return;
  const auto started = g_start_args->startup.WaitFor(std::chrono::milliseconds(0));
  if (!started && std::chrono::steady_clock::now() < g_start_deadline) return;
  FinishPendingStartup();
  auto result = std::move(g_open_result);
  const HRESULT hr = started ? static_cast<HRESULT>(started->status)
                             : HRESULT_FROM_WIN32(ERROR_TIMEOUT);
  if (!started || FAILED(hr) || !g_running ||
      started->sample_rate <= 0 || started->channels <= 0) {
    SetEvent(g_stop);
    const char* code = hr == E_ACCESSDENIED ? "permissionDenied" : "sourceUnavailable";
    Fail(std::move(result), code, "systeemgeluid openen mislukt");
    return;
  }
  g_deliver_events = true;
  EncodableMap ok;
  ok[EncodableValue("sampleRate")] = EncodableValue(started->sample_rate);
  ok[EncodableValue("channels")] = EncodableValue(started->channels);
  result->Success(EncodableValue(ok));
}

void DiscardQueuedCaptureMessages() {
  MSG message;
  while (PeekMessage(&message, g_window, kSystemCaptureMessage, kSystemCaptureMessage, PM_REMOVE)) {
    if (message.wParam == kPcmMessage) {
      delete reinterpret_cast<std::vector<uint8_t>*>(message.lParam);
    } else if (message.wParam == kEndedMessage) {
      delete reinterpret_cast<std::string*>(message.lParam);
    }
  }
}

void HandleOpen(
    std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
  if (g_running || g_open_result) {
    Fail(std::move(result), "sourceUnavailable", "systeemgeluid is al open");
    return;
  }
  if (g_thread.joinable()) g_thread.join();
  g_deliver_events = false;
  DiscardQueuedCaptureMessages();
  if (g_stop == nullptr) g_stop = CreateEvent(nullptr, TRUE, FALSE, nullptr);
  if (!g_stop) {
    Fail(std::move(result), "sourceUnavailable", "systeemgeluid openen mislukt");
    return;
  }
  ResetEvent(g_stop);
  auto args = std::make_shared<CaptureArgs>();
  g_start_timer = SetTimer(nullptr, 0, 20, CheckStartup);
  if (!g_start_timer) {
    Fail(std::move(result), "sourceUnavailable", "systeemgeluid openen mislukt");
    return;
  }
  g_open_result = std::move(result);
  g_start_args = args;
  g_start_deadline = std::chrono::steady_clock::now() + std::chrono::seconds(5);
  g_running = true;
  g_thread = std::thread(CaptureMain, args);
}

void HandleStop() {
  g_deliver_events = false;
  if (g_stop != nullptr) SetEvent(g_stop);
  if (g_open_result) {
    FinishPendingStartup();
    Fail(std::move(g_open_result), "sourceUnavailable", "systeemgeluid openen geannuleerd");
  }
}

class SystemEvents : public flutter::StreamHandler<EncodableValue> {
 protected:
  std::unique_ptr<flutter::StreamHandlerError<EncodableValue>> OnListenInternal(
      const EncodableValue*,
      std::unique_ptr<flutter::EventSink<EncodableValue>>&& events) override {
    g_sink = std::move(events);
    return nullptr;
  }
  std::unique_ptr<flutter::StreamHandlerError<EncodableValue>> OnCancelInternal(
      const EncodableValue*) override {
    g_sink.reset();
    return nullptr;
  }
};

}  // namespace

void RegisterSystemCapture(flutter::BinaryMessenger* messenger, HWND window) {
  g_window = window;
  g_methods = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "ocideck/system_capture",
      &flutter::StandardMethodCodec::GetInstance());
  g_channel = std::make_unique<flutter::EventChannel<EncodableValue>>(
      messenger, "ocideck/system_capture_pcm",
      &flutter::StandardMethodCodec::GetInstance());
  g_channel->SetStreamHandler(
      std::unique_ptr<flutter::StreamHandler<EncodableValue>>(
          std::make_unique<SystemEvents>()));
  g_methods->SetMethodCallHandler(
      [](const flutter::MethodCall<EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
        if (call.method_name() == "describe") {
          EncodableMap body;
          body[EncodableValue("availability")] =
              EncodableValue("tryAfterPermission");
          body[EncodableValue("inputs")] = EncodableValue(flutter::EncodableList());
          result->Success(EncodableValue(body));
        } else if (call.method_name() == "open") {
          HandleOpen(std::move(result));
        } else if (call.method_name() == "stop") {
          HandleStop();
          result->Success();
        } else if (call.method_name() == "freeBytes") {
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
}

void ShutdownSystemCapture() {
  HandleStop();
  if (g_thread.joinable()) g_thread.join();
  DiscardQueuedCaptureMessages();
  g_sink.reset();
  g_methods.reset();
  g_channel.reset();
  if (g_stop != nullptr) {
    CloseHandle(g_stop);
    g_stop = nullptr;
  }
  g_window = nullptr;
}

void HandleSystemCaptureMessage(WPARAM wparam, LPARAM lparam) {
  if (wparam == kPcmMessage) {
    auto* bytes = reinterpret_cast<std::vector<uint8_t>*>(lparam);
    if (g_deliver_events && g_sink != nullptr && bytes != nullptr) {
      g_sink->Success(EncodableValue(*bytes));
    }
    delete bytes;
    return;
  }
  if (wparam == kEndedMessage) {
    auto* cause = reinterpret_cast<std::string*>(lparam);
    if (g_deliver_events && g_sink != nullptr && cause != nullptr) {
      g_deliver_events = false;
      EncodableMap event;
      event[EncodableValue("event")] = EncodableValue("ended");
      event[EncodableValue("cause")] = EncodableValue(*cause);
      g_sink->Success(EncodableValue(event));
    }
    delete cause;
  }
}
