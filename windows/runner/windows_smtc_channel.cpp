#include "windows_smtc_channel.h"

#include <flutter/standard_method_codec.h>
#include <roapi.h>
#include <systemmediatransportcontrolsinterop.h>
#include <wrl/event.h>
#include <wrl/wrappers/corewrappers.h>

namespace {

using ABI::Windows::Foundation::ITypedEventHandler;
using ABI::Windows::Media::IMusicDisplayProperties;
using ABI::Windows::Media::IMusicDisplayProperties2;
using ABI::Windows::Media::ISystemMediaTransportControls;
using ABI::Windows::Media::ISystemMediaTransportControlsButtonPressedEventArgs;
using ABI::Windows::Media::ISystemMediaTransportControlsDisplayUpdater;
using ABI::Windows::Media::MediaPlaybackStatus;
using ABI::Windows::Media::MediaPlaybackStatus_Paused;
using ABI::Windows::Media::MediaPlaybackStatus_Playing;
using ABI::Windows::Media::MediaPlaybackStatus_Stopped;
using ABI::Windows::Media::MediaPlaybackType_Music;
using ABI::Windows::Media::SystemMediaTransportControls;
using ABI::Windows::Media::SystemMediaTransportControlsButton;
using ABI::Windows::Media::SystemMediaTransportControlsButton_Next;
using ABI::Windows::Media::SystemMediaTransportControlsButton_Pause;
using ABI::Windows::Media::SystemMediaTransportControlsButton_Play;
using ABI::Windows::Media::SystemMediaTransportControlsButton_Previous;
using ABI::Windows::Media::SystemMediaTransportControlsButton_Stop;
using ABI::Windows::Media::SystemMediaTransportControlsButtonPressedEventArgs;
using Microsoft::WRL::Callback;
using Microsoft::WRL::ComPtr;
using Microsoft::WRL::Wrappers::HString;
using Microsoft::WRL::Wrappers::HStringReference;

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return L"";
  const int size_needed = MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  if (size_needed <= 0) return L"";
  std::wstring result(static_cast<size_t>(size_needed), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                      result.data(), size_needed);
  return result;
}

std::string ReadStringArg(const flutter::EncodableMap& map, const char* key) {
  auto it = map.find(flutter::EncodableValue(key));
  if (it != map.end()) {
    if (const auto* value = std::get_if<std::string>(&it->second)) {
      return *value;
    }
  }
  return "";
}

}  // namespace

WindowsSmtcChannel::WindowsSmtcChannel(HWND hwnd,
                                       flutter::BinaryMessenger* messenger)
    : hwnd_(hwnd) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "com.reddy.music/windows_smtc",
      &flutter::StandardMethodCodec::GetInstance());

  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleMethodCall(call, std::move(result)); });

  InitializeSmtc();
}

WindowsSmtcChannel::~WindowsSmtcChannel() {
  if (smtc_ && has_button_token_) {
    smtc_->remove_ButtonPressed(button_token_);
    has_button_token_ = false;
  }
  smtc_.Reset();
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
  }
  if (ro_initialized_) {
    RoUninitialize();
    ro_initialized_ = false;
  }
}

void WindowsSmtcChannel::InitializeSmtc() {
  if (!hwnd_) return;

  const HRESULT ro_hr = RoInitialize(RO_INIT_SINGLETHREADED);
  if (SUCCEEDED(ro_hr)) {
    ro_initialized_ = true;
  }

  ComPtr<ISystemMediaTransportControlsInterop> interop;
  HRESULT hr = RoGetActivationFactory(
      HStringReference(
          RuntimeClass_Windows_Media_SystemMediaTransportControls)
          .Get(),
      IID_PPV_ARGS(&interop));
  if (FAILED(hr) || !interop) return;

  hr = interop->GetForWindow(hwnd_, IID_PPV_ARGS(&smtc_));
  if (FAILED(hr) || !smtc_) return;

  smtc_->put_IsEnabled(TRUE);
  smtc_->put_IsPlayEnabled(TRUE);
  smtc_->put_IsPauseEnabled(TRUE);
  smtc_->put_IsNextEnabled(TRUE);
  smtc_->put_IsPreviousEnabled(TRUE);
  smtc_->put_IsStopEnabled(TRUE);
  smtc_->put_PlaybackStatus(MediaPlaybackStatus_Stopped);

  // El callback de Windows puede ejecutarse en un hilo MTA; enviamos un
  // mensaje Win32 a la ventana para despachar al canal Flutter en el hilo UI.
  HWND target_hwnd = hwnd_;
  auto handler = Callback<ITypedEventHandler<
      SystemMediaTransportControls*,
      SystemMediaTransportControlsButtonPressedEventArgs*>>(
      [target_hwnd](
          ISystemMediaTransportControls*,
          ISystemMediaTransportControlsButtonPressedEventArgs* args)
          -> HRESULT {
        if (!args || !target_hwnd) return S_OK;
        SystemMediaTransportControlsButton button;
        if (SUCCEEDED(args->get_Button(&button))) {
          PostMessage(target_hwnd, kSmtcButtonMessage,
                      static_cast<WPARAM>(button), 0);
        }
        return S_OK;
      });

  if (SUCCEEDED(smtc_->add_ButtonPressed(handler.Get(), &button_token_))) {
    has_button_token_ = true;
  }
}

bool WindowsSmtcChannel::HandleWindowMessage(UINT message, WPARAM wparam) {
  if (message != kSmtcButtonMessage || !channel_) {
    return false;
  }

  const auto button = static_cast<SystemMediaTransportControlsButton>(wparam);
  std::string action;
  switch (button) {
    case SystemMediaTransportControlsButton_Play:
      action = "play";
      break;
    case SystemMediaTransportControlsButton_Pause:
      action = "pause";
      break;
    case SystemMediaTransportControlsButton_Next:
      action = "next";
      break;
    case SystemMediaTransportControlsButton_Previous:
      action = "previous";
      break;
    case SystemMediaTransportControlsButton_Stop:
      action = "stop";
      break;
    default:
      return true;
  }

  channel_->InvokeMethod("buttonPressed",
                         std::make_unique<flutter::EncodableValue>(action));
  return true;
}

void WindowsSmtcChannel::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();

  if (method == "updateTrack") {
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    if (args) {
      UpdateTrackMetadata(ReadStringArg(*args, "title"),
                          ReadStringArg(*args, "artist"),
                          ReadStringArg(*args, "album"));
    }
    result->Success();
    return;
  }

  if (method == "updatePlaybackStatus") {
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    if (args) {
      UpdatePlaybackStatus(ReadStringArg(*args, "status"));
    }
    result->Success();
    return;
  }

  if (method == "clearMetadata") {
    ClearMetadata();
    result->Success();
    return;
  }

  result->NotImplemented();
}

void WindowsSmtcChannel::UpdateTrackMetadata(const std::string& title,
                                             const std::string& artist,
                                             const std::string& album) {
  if (!smtc_) return;

  ComPtr<ISystemMediaTransportControlsDisplayUpdater> updater;
  if (FAILED(smtc_->get_DisplayUpdater(&updater)) || !updater) return;

  updater->put_Type(MediaPlaybackType_Music);

  ComPtr<IMusicDisplayProperties> music_props;
  if (SUCCEEDED(updater->get_MusicProperties(&music_props)) && music_props) {
    HString h_title;
    HString h_artist;
    HString h_album;

    const std::wstring w_title = Utf8ToWide(title);
    const std::wstring w_artist = Utf8ToWide(artist);
    const std::wstring w_album = Utf8ToWide(album);

    h_title.Set(w_title.c_str(), static_cast<unsigned int>(w_title.size()));
    h_artist.Set(w_artist.c_str(), static_cast<unsigned int>(w_artist.size()));
    h_album.Set(w_album.c_str(), static_cast<unsigned int>(w_album.size()));

    music_props->put_Title(h_title.Get());
    music_props->put_Artist(h_artist.Get());

    ComPtr<IMusicDisplayProperties2> music_props2;
    if (SUCCEEDED(music_props.As(&music_props2)) && music_props2) {
      music_props2->put_AlbumTitle(h_album.Get());
    }
  }

  updater->Update();
}

void WindowsSmtcChannel::UpdatePlaybackStatus(const std::string& status) {
  if (!smtc_) return;

  MediaPlaybackStatus mapped = MediaPlaybackStatus_Stopped;
  if (status == "playing") {
    mapped = MediaPlaybackStatus_Playing;
  } else if (status == "paused") {
    mapped = MediaPlaybackStatus_Paused;
  }
  smtc_->put_PlaybackStatus(mapped);
}

void WindowsSmtcChannel::ClearMetadata() {
  if (!smtc_) return;

  ComPtr<ISystemMediaTransportControlsDisplayUpdater> updater;
  if (SUCCEEDED(smtc_->get_DisplayUpdater(&updater)) && updater) {
    updater->ClearAll();
    updater->Update();
  }
  smtc_->put_PlaybackStatus(MediaPlaybackStatus_Stopped);
}
