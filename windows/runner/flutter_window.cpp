#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {

// Dove si ricordano posizione e grandezza della finestra.
constexpr wchar_t kChiave[] = L"Software\\DuckySaving";
constexpr wchar_t kValore[] = L"Finestra";

}  // namespace

// Rimette la finestra (ancora nascosta) dov'era l'ultima volta, se quel
// punto è ancora su uno schermo collegato.
void FlutterWindow::RipristinaPosizione() {
  WINDOWPLACEMENT wp{};
  DWORD dimensione = sizeof(wp);
  if (RegGetValueW(HKEY_CURRENT_USER, kChiave, kValore, RRF_RT_REG_BINARY,
                   nullptr, &wp, &dimensione) != ERROR_SUCCESS ||
      dimensione != sizeof(wp) || wp.length != sizeof(wp)) {
    return;
  }
  RECT& r = wp.rcNormalPosition;
  if (r.right - r.left < 400 || r.bottom - r.top < 300 ||
      MonitorFromRect(&r, MONITOR_DEFAULTTONULL) == nullptr) {
    return;
  }
  massimizzata_ = wp.showCmd == SW_SHOWMAXIMIZED;
  wp.showCmd = SW_HIDE;
  wp.flags = 0;
  SetWindowPlacement(GetHandle(), &wp);
}

void FlutterWindow::SalvaPosizione() {
  HWND finestra = GetHandle();
  if (finestra == nullptr) return;
  WINDOWPLACEMENT wp{};
  wp.length = sizeof(wp);
  if (!GetWindowPlacement(finestra, &wp)) return;
  if (wp.showCmd == SW_SHOWMINIMIZED) wp.showCmd = SW_SHOWNORMAL;
  RegSetKeyValueW(HKEY_CURRENT_USER, kChiave, kValore, REG_BINARY, &wp,
                  sizeof(wp));
}

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  RipristinaPosizione();
  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
    if (massimizzata_) ShowWindow(GetHandle(), SW_MAXIMIZE);
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_CLOSE:
    case WM_DESTROY:
      SalvaPosizione();
      break;
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
