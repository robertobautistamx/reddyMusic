#ifndef RUNNER_WINDOWS_SMTC_CHANNEL_H_
#define RUNNER_WINDOWS_SMTC_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>
#include <windows.media.h>
#include <wrl/client.h>

#include <memory>
#include <string>

// Canal nativo C++ (WinRT ABI) para integrar Reddy Music con los controles
// multimedia de Windows (SMTC) y las teclas multimedia físicas del teclado,
// sin depender de Rust ni cargokit.
class WindowsSmtcChannel {
 public:
  // Mensaje Win32 interno para enviar eventos de SMTC al hilo de interfaz.
  static constexpr UINT kSmtcButtonMessage = WM_APP + 101;

  WindowsSmtcChannel(HWND hwnd, flutter::BinaryMessenger* messenger);
  ~WindowsSmtcChannel();

  // Debe llamarse desde FlutterWindow::MessageHandler en el hilo principal.
  bool HandleWindowMessage(UINT message, WPARAM wparam);

 private:
  void InitializeSmtc();
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void UpdateTrackMetadata(const std::string& title,
                           const std::string& artist,
                           const std::string& album);
  void UpdatePlaybackStatus(const std::string& status);
  void ClearMetadata();

  HWND hwnd_ = nullptr;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  Microsoft::WRL::ComPtr<ABI::Windows::Media::ISystemMediaTransportControls>
      smtc_;
  EventRegistrationToken button_token_{};
  bool has_button_token_ = false;
  bool ro_initialized_ = false;
};

#endif  // RUNNER_WINDOWS_SMTC_CHANNEL_H_
