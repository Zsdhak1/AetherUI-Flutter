#include "include/aether_window/aether_window_plugin_c_api.h"
#include "hit_geometry.h"

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>
#include <windowsx.h>
#include <commctrl.h>
#include <dwmapi.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <map>
#include <memory>
#include <optional>
#include <string>
#include <vector>

namespace {
using Value = flutter::EncodableValue;
using Map = flutter::EncodableMap;
using List = flutter::EncodableList;
using aether_window::Box;
using aether_window::HitGeometry;

const Value* MapField(const Value* v, const char* key) {
  auto m = v ? std::get_if<Map>(v) : nullptr;
  if (!m) return nullptr;
  auto it = m->find(Value(key));
  return it == m->end() ? nullptr : &it->second;
}

std::optional<int64_t> ReadInt64(const Value* v) {
  if (!v) return std::nullopt;
  if (auto n32 = std::get_if<int32_t>(v)) return static_cast<int64_t>(*n32);
  if (auto n64 = std::get_if<int64_t>(v)) return *n64;
  return std::nullopt;
}

std::optional<double> ReadDouble(const Value* v) {
  if (!v) return std::nullopt;
  if (auto d = std::get_if<double>(v)) return *d;
  if (auto n32 = std::get_if<int32_t>(v)) return static_cast<double>(*n32);
  if (auto n64 = std::get_if<int64_t>(v)) return static_cast<double>(*n64);
  return std::nullopt;
}

std::optional<int64_t> ExtractViewId(const Value* arg) {
  return ReadInt64(MapField(arg, "viewId"));
}

const Value* ExtractPayload(const Value* arg) {
  const Value* field = MapField(arg, "value");
  return field ? field : arg;
}

bool ReadBox(const Value& v, Box& box) {
  auto list = std::get_if<List>(&v);
  if (!list || list->size() != 4) return false;
  for (const auto& n : *list) {
    if (!std::holds_alternative<double>(n)) return false;
  }
  box = {std::get<double>((*list)[0]), std::get<double>((*list)[1]),
         std::get<double>((*list)[2]), std::get<double>((*list)[3])};
  return true;
}

UINT QueryMonitorDpi(HMONITOR hmon, HWND fallback_hwnd) {
  using GetDpiForMonitorFn = HRESULT(WINAPI*)(HMONITOR, int, UINT*, UINT*);
  static GetDpiForMonitorFn fn = []() -> GetDpiForMonitorFn {
    HMODULE shcore = GetModuleHandleW(L"Shcore.dll");
    if (!shcore) shcore = LoadLibraryW(L"Shcore.dll");
    if (!shcore) return nullptr;
    return reinterpret_cast<GetDpiForMonitorFn>(
        GetProcAddress(shcore, "GetDpiForMonitor"));
  }();
  if (fn && hmon) {
    UINT dpi_x = 0;
    UINT dpi_y = 0;
    // MDT_EFFECTIVE_DPI == 0
    if (SUCCEEDED(fn(hmon, 0, &dpi_x, &dpi_y)) && dpi_x > 0) return dpi_x;
  }
  if (fallback_hwnd) {
    UINT dpi = GetDpiForWindow(fallback_hwnd);
    if (dpi > 0) return dpi;
  }
  return 96;
}

std::optional<Map> BuildDisplayMap(HMONITOR hmon, HWND fallback_hwnd) {
  if (!hmon) return std::nullopt;
  MONITORINFO mi{sizeof(mi)};
  if (!GetMonitorInfo(hmon, &mi)) return std::nullopt;
  const UINT dpi = QueryMonitorDpi(hmon, fallback_hwnd);
  auto rect_list = [](const RECT& r) -> Value {
    return Value(List{
        Value(static_cast<double>(r.left)),
        Value(static_cast<double>(r.top)),
        Value(static_cast<double>(r.right - r.left)),
        Value(static_cast<double>(r.bottom - r.top)),
    });
  };
  return Map{
      {Value("bounds"), rect_list(mi.rcMonitor)},
      {Value("workArea"), rect_list(mi.rcWork)},
      {Value("scaleFactor"), Value(static_cast<double>(dpi) / 96.0)},
      {Value("primary"), Value((mi.dwFlags & MONITORINFOF_PRIMARY) != 0)},
  };
}

BOOL CALLBACK CollectMonitorProc(HMONITOR hmon, HDC, LPRECT, LPARAM data) {
  auto* out = reinterpret_cast<List*>(data);
  if (auto info = BuildDisplayMap(hmon, nullptr)) {
    out->push_back(Value(*info));
  }
  return TRUE;
}

std::string ReadWindowTitleUtf8(HWND hwnd) {
  if (!hwnd) return {};
  wchar_t buf[256]{};
  const int len = GetWindowTextW(hwnd, buf, static_cast<int>(sizeof(buf) / sizeof(buf[0])));
  if (len <= 0) return {};
  const int bytes =
      WideCharToMultiByte(CP_UTF8, 0, buf, len, nullptr, 0, nullptr, nullptr);
  if (bytes <= 0) return {};
  std::string out(static_cast<size_t>(bytes), '\0');
  WideCharToMultiByte(CP_UTF8, 0, buf, len, out.data(), bytes, nullptr, nullptr);
  return out;
}

struct Regions {
  HitGeometry geometry;

  bool Parse(const Value& v) {
    auto m = std::get_if<Map>(&v);
    if (!m) return false;
    auto h = std::get_if<double>(MapField(&v, "titleBarHeight"));
    auto d = std::get_if<double>(MapField(&v, "dpr"));
    auto boxes = std::get_if<List>(MapField(&v, "interactiveRects"));
    auto button = MapField(&v, "maximizeButtonRect");
    if (!h || !d || !(*d > 0) || !boxes || !button ||
        !ReadBox(*button, geometry.maximize)) {
      return false;
    }
    geometry.height = *h;
    geometry.scale = *d;
    for (const auto& item : *boxes) {
      Box box{};
      if (!ReadBox(item, box)) return false;
      geometry.exclusions.push_back(box);
    }
    return true;
  }

  int Hit(HWND hwnd, LPARAM pos) const {
    POINT p{GET_X_LPARAM(pos), GET_Y_LPARAM(pos)};
    RECT rc{};
    if (!ScreenToClient(hwnd, &p) || !GetClientRect(hwnd, &rc)) {
      return HTCLIENT;
    }
    return geometry.HitPoint(p.x, p.y, rc.right - rc.left, rc.bottom - rc.top,
                             IsZoomed(hwnd) != FALSE,
                             GetDpiForWindow(hwnd) / 96.0);
  }
};

class WindowHost final {
 public:
  WindowHost(HWND view, std::optional<int64_t> view_id,
             flutter::MethodChannel<Value>* channel)
      : view_(view), view_id_(view_id), channel_(channel) {}

  ~WindowHost() { Detach(); }

  bool attached() const { return attached_; }
  HWND root() const { return root_; }
  HWND view() const { return view_; }
  std::optional<int64_t> view_id() const { return view_id_; }

  bool Attach() {
    if (attached_) return true;
    if (!view_) return false;
    root_ = GetAncestor(view_, GA_ROOT);
    if (!root_ || root_ == view_) return false;
    const auto id = reinterpret_cast<UINT_PTR>(this);
    const auto data = reinterpret_cast<DWORD_PTR>(this);
    if (!SetWindowSubclass(root_, Proc, id, data)) return false;
    if (view_ != root_ && !SetWindowSubclass(view_, Proc, id, data)) {
      RemoveWindowSubclass(root_, Proc, id);
      return false;
    }
    attached_ = true;
    active_ = GetActiveWindow() == root_;
    style_ = GetWindowLongPtr(root_, GWL_STYLE);
    ex_style_ = GetWindowLongPtr(root_, GWL_EXSTYLE);
    SetWindowLongPtr(root_, GWL_STYLE, style_ | WS_CAPTION | WS_THICKFRAME |
                     WS_MINIMIZEBOX | WS_MAXIMIZEBOX | WS_SYSMENU);
    Attribute(33, 2);
    ExtendFrame(backdrop_ > 1 ? -1 : 1);
    FrameChanged();
    SyncViewSize();
    Publish();
    return true;
  }

  void Detach() {
    if (!attached_) return;
    attached_ = false;
    if (!root_) return;
    const auto id = reinterpret_cast<UINT_PTR>(this);
    if (view_ && view_ != root_) RemoveWindowSubclass(view_, Proc, id);
    RemoveWindowSubclass(root_, Proc, id);
    constexpr LONG_PTR kChromeMask = WS_CAPTION | WS_THICKFRAME |
                                     WS_MINIMIZEBOX | WS_MAXIMIZEBOX |
                                     WS_SYSMENU;
    constexpr LONG_PTR kExMask = WS_EX_TOOLWINDOW | WS_EX_APPWINDOW |
                                 WS_EX_LAYERED;
    const bool was_fullscreen = fullscreen_;
    const bool was_layered =
        (GetWindowLongPtr(root_, GWL_EXSTYLE) & WS_EX_LAYERED) != 0;
    const bool added_layered =
        was_layered && (ex_style_ & WS_EX_LAYERED) == 0;
    fullscreen_ = false;
    LONG_PTR current_style = GetWindowLongPtr(root_, GWL_STYLE);
    LONG_PTR restored = (current_style & ~kChromeMask) | (style_ & kChromeMask);
    if (was_fullscreen) restored &= ~(WS_MAXIMIZE | WS_MINIMIZE);
    SetWindowLongPtr(root_, GWL_STYLE, restored);
    if (was_fullscreen) SetWindowPlacement(root_, &saved_placement_);
    if (added_layered) {
      SetLayeredWindowAttributes(root_, 0, 255, LWA_ALPHA);
    }
    LONG_PTR current_ex = GetWindowLongPtr(root_, GWL_EXSTYLE);
    LONG_PTR restored_ex = (current_ex & ~kExMask) | (ex_style_ & kExMask);
    if (restored_ex != current_ex) {
      SetWindowLongPtr(root_, GWL_EXSTYLE, restored_ex);
    }
    if (always_on_top_) {
      always_on_top_ = false;
      SetWindowPos(root_, HWND_NOTOPMOST, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    }
    Attribute(33, 0);
    Attribute(38, 0);
    backdrop_ = 0;
    tool_window_ = false;
    opacity_ = 1.0;
    ExtendFrame(0);
    FrameChanged();
    SyncViewSize();
    max_hovered_ = false;
    max_pressed_ = false;
    nc_tracking_ = false;
    regions_ = {};
  }

  void SetRegions(Regions next) { regions_ = std::move(next); }

  void SetDarkMode(bool dark) { Attribute(20, dark ? 1 : 0); }

  void SetCornerPreference(int pref) { Attribute(33, pref); }

  void SetBackdrop(int backdrop) {
    backdrop_ = backdrop;
    ExtendFrame(backdrop_ > 1 ? -1 : 1);
    Attribute(38, backdrop);
  }

  void Minimize() {
    if (root_) PostMessage(root_, WM_SYSCOMMAND, SC_MINIMIZE, 0);
  }

  void ToggleMaximize() {
    if (!root_) return;
    if (fullscreen_) {
      SetFullScreen(false);
    } else {
      PostMessage(root_, WM_SYSCOMMAND,
                  IsZoomed(root_) ? SC_RESTORE : SC_MAXIMIZE, 0);
    }
  }

  void SetFullScreen(bool enabled) {
    if (!root_ || fullscreen_ == enabled) return;
    if (enabled) {
      saved_fs_style_ = GetWindowLongPtr(root_, GWL_STYLE);
      saved_placement_ = {sizeof(WINDOWPLACEMENT)};
      GetWindowPlacement(root_, &saved_placement_);
      MONITORINFO mi{sizeof(mi)};
      if (!GetMonitorInfo(MonitorFromWindow(root_, MONITOR_DEFAULTTOPRIMARY),
                          &mi)) {
        return;
      }
      fullscreen_ = true;
      SetWindowLongPtr(
          root_, GWL_STYLE,
          saved_fs_style_ & ~(WS_CAPTION | WS_THICKFRAME | WS_MAXIMIZE));
      SetWindowPos(root_, always_on_top_ ? HWND_TOPMOST : HWND_TOP,
                   mi.rcMonitor.left, mi.rcMonitor.top,
                   mi.rcMonitor.right - mi.rcMonitor.left,
                   mi.rcMonitor.bottom - mi.rcMonitor.top,
                   SWP_NOOWNERZORDER | SWP_FRAMECHANGED);
    } else {
      fullscreen_ = false;
      SetWindowLongPtr(root_, GWL_STYLE,
                       saved_fs_style_ & ~(WS_MAXIMIZE | WS_MINIMIZE));
      SetWindowPlacement(root_, &saved_placement_);
      SetWindowPos(root_, always_on_top_ ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0,
                   0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOOWNERZORDER |
                       SWP_FRAMECHANGED | SWP_NOACTIVATE);
    }
    SyncViewSize();
    Publish();
  }

  void ToggleFullScreen() { SetFullScreen(!fullscreen_); }

  void SetAlwaysOnTop(bool enabled) {
    if (!root_) return;
    always_on_top_ = enabled;
    SetWindowPos(root_, enabled ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    Publish();
  }

  void SetToolWindow(bool enabled) {
    if (!root_) return;
    constexpr LONG_PTR kTaskbarMask = WS_EX_TOOLWINDOW | WS_EX_APPWINDOW;
    const LONG_PTR cur = GetWindowLongPtr(root_, GWL_EXSTYLE);
    const LONG_PTR next_ex =
        enabled ? ((cur | WS_EX_TOOLWINDOW) & ~WS_EX_APPWINDOW)
                : ((cur & ~kTaskbarMask) | (ex_style_ & kTaskbarMask));
    if (next_ex != cur) {
      if (IsWindowVisible(root_)) {
        ShowWindow(root_, SW_HIDE);
        SetWindowLongPtr(root_, GWL_EXSTYLE, next_ex);
        SetWindowPos(root_, nullptr, 0, 0, 0, 0,
                     SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE |
                         SWP_FRAMECHANGED);
        ShowWindow(root_, active_ ? SW_SHOW : SW_SHOWNOACTIVATE);
      } else {
        SetWindowLongPtr(root_, GWL_EXSTYLE, next_ex);
        FrameChanged();
      }
    }
    tool_window_ = enabled;
    Publish();
  }

  void SetOpacity(double opacity) {
    if (!root_) return;
    const double clamped =
        std::isfinite(opacity) ? (std::max)(0.0, (std::min)(1.0, opacity)) : 1.0;
    const BYTE alpha = static_cast<BYTE>(std::lround(clamped * 255.0));
    const LONG_PTR cur = GetWindowLongPtr(root_, GWL_EXSTYLE);
    if (alpha < 255) {
      if ((cur & WS_EX_LAYERED) == 0) {
        SetWindowLongPtr(root_, GWL_EXSTYLE, cur | WS_EX_LAYERED);
      }
      SetLayeredWindowAttributes(root_, 0, alpha, LWA_ALPHA);
    } else if ((ex_style_ & WS_EX_LAYERED) == 0 &&
               (cur & WS_EX_LAYERED) != 0) {
      SetLayeredWindowAttributes(root_, 0, 255, LWA_ALPHA);
      SetWindowLongPtr(root_, GWL_EXSTYLE, cur & ~WS_EX_LAYERED);
      RedrawWindow(root_, nullptr, nullptr,
                   RDW_ERASE | RDW_INVALIDATE | RDW_FRAME | RDW_ALLCHILDREN);
    } else if ((cur & WS_EX_LAYERED) != 0) {
      SetLayeredWindowAttributes(root_, 0, 255, LWA_ALPHA);
    }
    opacity_ = clamped;
    Publish();
  }

  std::optional<List> GetBounds() const {
    if (!root_) return std::nullopt;
    RECT rc{};
    if (!GetWindowRect(root_, &rc)) return std::nullopt;
    return List{
        Value(static_cast<double>(rc.left)),
        Value(static_cast<double>(rc.top)),
        Value(static_cast<double>(rc.right - rc.left)),
        Value(static_cast<double>(rc.bottom - rc.top)),
    };
  }

  void SetBounds(double left, double top, double width, double height,
                 bool activate) {
    if (!root_) return;
    const int x = static_cast<int>(std::lround(left));
    const int y = static_cast<int>(std::lround(top));
    const int w = (std::max)(1, static_cast<int>(std::lround(width)));
    const int h = (std::max)(1, static_cast<int>(std::lround(height)));
    SetWindowPos(root_, nullptr, x, y, w, h,
                 SWP_NOZORDER | (activate ? 0 : SWP_NOACTIVATE));
    SyncViewSize();
  }

  void SetPosition(double left, double top, bool activate) {
    if (!root_) return;
    const int x = static_cast<int>(std::lround(left));
    const int y = static_cast<int>(std::lround(top));
    SetWindowPos(root_, nullptr, x, y, 0, 0,
                 SWP_NOSIZE | SWP_NOZORDER | (activate ? 0 : SWP_NOACTIVATE));
  }

  void Close() {
    if (root_) PostMessage(root_, WM_CLOSE, 0, 0);
  }

  void StartDrag() {
    if (!root_ || fullscreen_) return;
    ReleaseCapture();
    POINT pt{};
    GetCursorPos(&pt);
    PostMessage(root_, WM_NCLBUTTONDOWN, HTCAPTION, MAKELPARAM(pt.x, pt.y));
  }

 private:
  void Attribute(DWORD id, int value) {
    if (!root_) return;
    // Unsupported attributes return E_INVALIDARG on earlier Windows builds.
    if (FAILED(DwmSetWindowAttribute(root_, id, &value, sizeof(value)))) return;
  }

  void FrameChanged() {
    if (!root_) return;
    SetWindowPos(root_, nullptr, 0, 0, 0, 0,
                 SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER |
                     SWP_NOACTIVATE);
  }

  void ExtendFrame(int value) {
    if (!root_) return;
    const MARGINS margins =
        value < 0 ? MARGINS{-1, -1, -1, -1} : MARGINS{0, 0, value, 0};
    DwmExtendFrameIntoClientArea(root_, &margins);
  }

  void SyncViewSize() {
    if (!root_ || !view_ || view_ == root_) return;
    RECT rc{};
    if (GetClientRect(root_, &rc)) {
      MoveWindow(view_, 0, 0, rc.right - rc.left, rc.bottom - rc.top, TRUE);
    }
  }

  void SetMaxState(bool hovered, bool pressed) {
    if (max_hovered_ == hovered && max_pressed_ == pressed) return;
    max_hovered_ = hovered;
    max_pressed_ = pressed;
    Publish();
  }

  void Publish(UINT dpi = 0) {
    if (!root_ || !channel_) return;
    Map state{
        {Value("maximized"), Value(IsZoomed(root_) != FALSE)},
        {Value("minimized"), Value(IsIconic(root_) != FALSE)},
        {Value("fullscreen"), Value(fullscreen_)},
        {Value("alwaysOnTop"), Value(always_on_top_)},
        {Value("toolWindow"), Value(tool_window_)},
        {Value("opacity"), Value(opacity_)},
        {Value("active"), Value(active_)},
        {Value("maximizeHovered"), Value(max_hovered_)},
        {Value("maximizePressed"), Value(max_pressed_)},
        {Value("dpi"),
         Value(static_cast<int>(dpi ? dpi : GetDpiForWindow(root_)))},
    };
    if (view_id_.has_value()) {
      state.emplace(Value("viewId"), Value(*view_id_));
    }
    channel_->InvokeMethod("stateChanged", std::make_unique<Value>(state));
  }

  static LRESULT CALLBACK Proc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp,
                               UINT_PTR id, DWORD_PTR data) {
    auto self = reinterpret_cast<WindowHost*>(data);
    if (msg == WM_NCDESTROY) {
      RemoveWindowSubclass(hwnd, Proc, id);
      if (hwnd == self->view_) self->view_ = nullptr;
      if (hwnd == self->root_) {
        if (self->view_) RemoveWindowSubclass(self->view_, Proc, id);
        self->attached_ = false;
        self->root_ = nullptr;
      }
    } else if (msg == WM_NCHITTEST) {
      const int hit = self->fullscreen_
                          ? HTCLIENT
                          : self->regions_.Hit(self->root_, lp);
      // The embedded Flutter child otherwise consumes the entire client rect.
      if (hwnd == self->root_) return hit;
      if (hit != HTCLIENT) return HTTRANSPARENT;
    } else if (hwnd == self->root_) {
      if (msg == WM_NCCALCSIZE) {
        if (wp && !self->fullscreen_ && IsZoomed(hwnd)) {
          auto& rect = reinterpret_cast<NCCALCSIZE_PARAMS*>(lp)->rgrc[0];
          const UINT dpi = GetDpiForWindow(hwnd);
          const int pad = GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
          InflateRect(&rect, -GetSystemMetricsForDpi(SM_CXSIZEFRAME, dpi) - pad,
                      -GetSystemMetricsForDpi(SM_CYSIZEFRAME, dpi) - pad);
        }
        return 0;
      }
      if ((msg == WM_NCLBUTTONDOWN || msg == WM_NCLBUTTONDBLCLK) &&
          wp == HTMAXBUTTON) {
        self->SetMaxState(true, true);
        return 0;
      }
      if (msg == WM_NCLBUTTONUP && wp == HTMAXBUTTON) {
        const bool toggle = self->max_pressed_;
        self->SetMaxState(false, false);
        if (toggle) {
          PostMessage(hwnd, WM_SYSCOMMAND,
                      IsZoomed(hwnd) ? SC_RESTORE : SC_MAXIMIZE, 0);
        }
        return 0;
      }
      if (msg == WM_NCMOUSEMOVE) {
        if (wp == HTMAXBUTTON) {
          if (!self->nc_tracking_) {
            TRACKMOUSEEVENT tme{sizeof(tme), TME_NONCLIENT | TME_LEAVE, hwnd, 0};
            self->nc_tracking_ = TrackMouseEvent(&tme) != FALSE;
          }
          const bool down =
              self->max_pressed_ && (GetKeyState(VK_LBUTTON) & 0x8000) != 0;
          self->SetMaxState(true, down);
        } else {
          self->SetMaxState(false, false);
        }
      } else if (msg == WM_NCMOUSELEAVE) {
        self->nc_tracking_ = false;
        self->SetMaxState(false, false);
      } else if (msg == WM_CAPTURECHANGED) {
        self->SetMaxState(self->max_hovered_, false);
      } else if (msg == WM_SIZE || msg == WM_ACTIVATE || msg == WM_DPICHANGED) {
        if (msg == WM_ACTIVATE) {
          self->active_ = (LOWORD(wp) != WA_INACTIVE);
          if (!self->active_) {
            self->max_hovered_ = false;
            self->max_pressed_ = false;
            self->nc_tracking_ = false;
          }
        }
        self->Publish(msg == WM_DPICHANGED ? LOWORD(wp) : 0);
      }
    }
    // Keep default non-client mouse handling for Snap, drag and double click.
    return DefSubclassProc(hwnd, msg, wp, lp);
  }

  HWND view_ = nullptr;
  HWND root_ = nullptr;
  std::optional<int64_t> view_id_;
  flutter::MethodChannel<Value>* channel_ = nullptr;
  LONG_PTR style_ = 0;
  LONG_PTR ex_style_ = 0;
  LONG_PTR saved_fs_style_ = 0;
  WINDOWPLACEMENT saved_placement_{sizeof(WINDOWPLACEMENT)};
  bool attached_ = false;
  bool active_ = false;
  bool fullscreen_ = false;
  bool always_on_top_ = false;
  bool tool_window_ = false;
  double opacity_ = 1.0;
  bool max_hovered_ = false;
  bool max_pressed_ = false;
  bool nc_tracking_ = false;
  int backdrop_ = 0;
  Regions regions_;
};

class WindowManagerPlugin final : public flutter::Plugin {
 public:
  explicit WindowManagerPlugin(flutter::PluginRegistrarWindows* registrar)
      : registrar_(registrar),
        channel_(registrar->messenger(), "aether_window",
                 &flutter::StandardMethodCodec::GetInstance()) {
    channel_.SetMethodCallHandler([this](const auto& call, auto result) {
      HandleCall(call, std::move(result));
    });
  }

  ~WindowManagerPlugin() override {
    SetForegroundWindowListener(false);
    channel_.SetMethodCallHandler(nullptr);
    windows_.clear();
  }

  void NotifyForegroundChanged(HWND fg) {
    if (fg == last_foreground_hwnd_) return;
    last_foreground_hwnd_ = fg;
    channel_.InvokeMethod("foregroundWindowChanged",
                          std::make_unique<Value>(BuildForegroundMap(fg)));
  }

 private:
  static std::vector<WindowManagerPlugin*>& ActiveForegroundPlugins() {
    static std::vector<WindowManagerPlugin*> plugins;
    return plugins;
  }

  static HWINEVENTHOOK& SharedForegroundHook() {
    static HWINEVENTHOOK hook = nullptr;
    return hook;
  }

  static void CALLBACK ForegroundEventProc(HWINEVENTHOOK, DWORD event,
                                           HWND hwnd, LONG id_object,
                                           LONG id_child, DWORD, DWORD) {
    if (event != EVENT_SYSTEM_FOREGROUND) return;
    if (hwnd != nullptr && (id_object != OBJID_WINDOW || id_child != CHILDID_SELF)) {
      return;
    }
    HWND fg = hwnd ? hwnd : GetForegroundWindow();
    const auto plugins = ActiveForegroundPlugins();
    for (auto* plugin : plugins) {
      auto& active = ActiveForegroundPlugins();
      if (std::find(active.begin(), active.end(), plugin) != active.end()) {
        plugin->NotifyForegroundChanged(fg);
      }
    }
  }

  bool SetForegroundWindowListener(bool enabled) {
    auto& plugins = ActiveForegroundPlugins();
    auto& hook = SharedForegroundHook();
    if (enabled) {
      if (std::find(plugins.begin(), plugins.end(), this) == plugins.end()) {
        plugins.push_back(this);
      }
      if (!hook) {
        hook = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND,
                               nullptr, ForegroundEventProc, 0, 0,
                               WINEVENT_OUTOFCONTEXT);
        if (!hook) {
          plugins.erase(std::remove(plugins.begin(), plugins.end(), this),
                        plugins.end());
          return false;
        }
      }
      last_foreground_hwnd_ = GetForegroundWindow();
      return true;
    }
    plugins.erase(std::remove(plugins.begin(), plugins.end(), this),
                  plugins.end());
    if (plugins.empty() && hook) {
      UnhookWinEvent(hook);
      hook = nullptr;
    }
    last_foreground_hwnd_ = nullptr;
    return true;
  }

  Map BuildForegroundMap(HWND fg) const {
    DWORD pid = 0;
    if (fg) GetWindowThreadProcessId(fg, &pid);
    const bool is_current = pid != 0 && pid == GetCurrentProcessId();
    HWND fg_root = fg ? GetAncestor(fg, GA_ROOT) : nullptr;
    bool is_managed = false;
    std::optional<int64_t> managed_view_id;
    if (fg) {
      for (const auto& entry : windows_) {
        const auto* host = entry.second.get();
        if (!host->attached()) continue;
        if (host->root() == fg_root || host->root() == fg ||
            host->view() == fg) {
          is_managed = true;
          managed_view_id = host->view_id();
          break;
        }
      }
    }
    Map out{
        {Value("windowId"),
         Value(static_cast<int64_t>(reinterpret_cast<uintptr_t>(fg)))},
        {Value("isCurrentProcess"), Value(is_current)},
        {Value("isManagedWindow"), Value(is_managed)},
    };
    if (pid != 0) {
      out.emplace(Value("processId"), Value(static_cast<int64_t>(pid)));
    }
    if (managed_view_id.has_value()) {
      out.emplace(Value("managedViewId"), Value(*managed_view_id));
    }
    const std::string title = ReadWindowTitleUtf8(fg);
    if (!title.empty()) {
      out.emplace(Value("title"), Value(title));
    }
    return out;
  }
  HWND ResolveViewHwnd(std::optional<int64_t> view_id) const {
    if (view_id.has_value()) {
      auto view = registrar_->GetViewById(*view_id);
      return view ? view->GetNativeWindow() : nullptr;
    }
    auto* implicit = registrar_->GetView();
    return implicit ? implicit->GetNativeWindow() : nullptr;
  }

  bool AttachWindow(std::optional<int64_t> view_id) {
    const int64_t key = view_id.value_or(-1);
    auto existing = windows_.find(key);
    if (existing != windows_.end()) {
      if (existing->second->attached()) return true;
      windows_.erase(existing);
    }
    HWND view = ResolveViewHwnd(view_id);
    if (!view) return false;
    HWND root = GetAncestor(view, GA_ROOT);
    if (!root || root == view) return false;
    for (const auto& entry : windows_) {
      if (entry.second->attached() && entry.second->root() == root) {
        return false;
      }
    }
    auto host = std::make_unique<WindowHost>(view, view_id, &channel_);
    if (!host->Attach()) return false;
    windows_.emplace(key, std::move(host));
    return true;
  }

  WindowHost* FindHost(std::optional<int64_t> view_id) {
    const int64_t key = view_id.value_or(-1);
    auto it = windows_.find(key);
    if (it == windows_.end()) return nullptr;
    if (!it->second->attached()) {
      windows_.erase(it);
      return nullptr;
    }
    return it->second.get();
  }

  void HandleCall(const flutter::MethodCall<Value>& call,
                  std::unique_ptr<flutter::MethodResult<Value>> result) {
    const auto& name = call.method_name();
    const auto* arg = call.arguments();
    const auto view_id = ExtractViewId(arg);

    if (name == "getDisplays") {
      List displays;
      EnumDisplayMonitors(nullptr, nullptr, CollectMonitorProc,
                          reinterpret_cast<LPARAM>(&displays));
      result->Success(Value(displays));
      return;
    }
    if (name == "getScreenWorkArea") {
      HWND root = nullptr;
      if (auto* host = FindHost(view_id)) {
        root = host->root();
      } else if (HWND view = ResolveViewHwnd(view_id)) {
        root = GetAncestor(view, GA_ROOT);
      }
      HMONITOR hmon = root ? MonitorFromWindow(root, MONITOR_DEFAULTTONEAREST)
                           : MonitorFromPoint(POINT{0, 0},
                                              MONITOR_DEFAULTTOPRIMARY);
      if (auto info = BuildDisplayMap(hmon, root)) {
        result->Success(Value(*info));
      } else {
        result->Success();
      }
      return;
    }
    if (name == "getForegroundWindow") {
      result->Success(Value(BuildForegroundMap(GetForegroundWindow())));
      return;
    }
    if (name == "setForegroundWindowListener") {
      auto enabled = arg ? std::get_if<bool>(arg) : nullptr;
      if (!enabled) {
        result->Error("foreground", "Expected bool argument");
        return;
      }
      result->Success(Value(SetForegroundWindowListener(*enabled)));
      return;
    }
    if (name == "attach") {
      result->Success(Value(AttachWindow(view_id)));
      return;
    }
    auto* host = FindHost(view_id);
    if (!host) {
      result->Success();
      return;
    }
    if (name == "detach") {
      windows_.erase(view_id.value_or(-1));
    } else if (name == "setHitRegions") {
      Regions next;
      if (!arg || !next.Parse(*arg)) {
        result->Error("geometry", "Invalid hit regions");
        return;
      }
      host->SetRegions(std::move(next));
    } else if (name == "setDarkMode") {
      const auto* payload = ExtractPayload(arg);
      auto dark = payload ? std::get_if<bool>(payload) : nullptr;
      host->SetDarkMode(dark && *dark);
    } else if (name == "setCornerPreference") {
      const auto n = ReadInt64(ExtractPayload(arg));
      if (n.has_value()) host->SetCornerPreference(static_cast<int>(*n));
    } else if (name == "setBackdrop") {
      const auto n = ReadInt64(ExtractPayload(arg));
      if (n.has_value()) host->SetBackdrop(static_cast<int>(*n));
    } else if (name == "minimize") {
      host->Minimize();
    } else if (name == "toggleMaximize") {
      host->ToggleMaximize();
    } else if (name == "setFullScreen") {
      const auto* payload = ExtractPayload(arg);
      auto enabled = payload ? std::get_if<bool>(payload) : nullptr;
      if (enabled) host->SetFullScreen(*enabled);
    } else if (name == "toggleFullScreen") {
      host->ToggleFullScreen();
    } else if (name == "setAlwaysOnTop") {
      const auto* payload = ExtractPayload(arg);
      auto enabled = payload ? std::get_if<bool>(payload) : nullptr;
      if (enabled) host->SetAlwaysOnTop(*enabled);
    } else if (name == "setToolWindow") {
      const auto* payload = ExtractPayload(arg);
      auto enabled = payload ? std::get_if<bool>(payload) : nullptr;
      if (enabled) host->SetToolWindow(*enabled);
    } else if (name == "setOpacity") {
      const auto opacity = ReadDouble(ExtractPayload(arg));
      if (opacity.has_value()) host->SetOpacity(*opacity);
    } else if (name == "getBounds") {
      if (auto bounds = host->GetBounds()) {
        result->Success(Value(*bounds));
      } else {
        result->Success();
      }
      return;
    } else if (name == "setBounds") {
      const auto left = ReadDouble(MapField(arg, "left"));
      const auto top = ReadDouble(MapField(arg, "top"));
      const auto width = ReadDouble(MapField(arg, "width"));
      const auto height = ReadDouble(MapField(arg, "height"));
      auto activate = MapField(arg, "activate")
                          ? std::get_if<bool>(MapField(arg, "activate"))
                          : nullptr;
      if (!left || !top || !width || !height || *width <= 0 || *height <= 0) {
        result->Error("bounds", "Invalid window bounds");
        return;
      }
      host->SetBounds(*left, *top, *width, *height, activate && *activate);
    } else if (name == "setPosition") {
      const auto left = ReadDouble(MapField(arg, "left"));
      const auto top = ReadDouble(MapField(arg, "top"));
      auto activate = MapField(arg, "activate")
                          ? std::get_if<bool>(MapField(arg, "activate"))
                          : nullptr;
      if (!left || !top) {
        result->Error("position", "Invalid window position");
        return;
      }
      host->SetPosition(*left, *top, activate && *activate);
    } else if (name == "close") {
      host->Close();
    } else if (name == "startDrag") {
      host->StartDrag();
    } else {
      result->NotImplemented();
      return;
    }
    result->Success();
  }

  flutter::PluginRegistrarWindows* registrar_;
  flutter::MethodChannel<Value> channel_;
  std::map<int64_t, std::unique_ptr<WindowHost>> windows_;
  HWND last_foreground_hwnd_ = nullptr;
};
}  // namespace

void AetherWindowPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef ref) {
  auto registrar = flutter::PluginRegistrarManager::GetInstance()
                       ->GetRegistrar<flutter::PluginRegistrarWindows>(ref);
  registrar->AddPlugin(std::make_unique<WindowManagerPlugin>(registrar));
}
