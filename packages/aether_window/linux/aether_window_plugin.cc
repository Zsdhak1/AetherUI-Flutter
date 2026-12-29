#include "include/aether_window/aether_window_plugin.h"

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <unistd.h>

#define AETHER_WINDOW_PLUGIN(obj)                                     \
  (G_TYPE_CHECK_INSTANCE_CAST((obj), aether_window_plugin_get_type(), \
                              AetherWindowPlugin))

struct _AetherWindowPlugin {
  GObject parent_instance;
  FlPluginRegistrar* registrar;  // Weak pointer; breaks GObject ref cycle.
  FlMethodChannel* channel;      // Weak pointer; messenger holds channel alive.
  GtkWindow* window;
  gulong state_handler_id;
  gulong active_handler_id;
  gulong scale_handler_id;
  gulong button_press_handler_id;
  gulong destroy_handler_id;
  guint32 last_button_press_time;
  gdouble last_button_press_x;
  gdouble last_button_press_y;
  gboolean has_button_press;
  gboolean has_view_id;
  gint64 view_id;
  gboolean attached;
  gboolean maximized;
  gboolean minimized;
  gboolean fullscreen;
  gboolean always_on_top;
  gboolean tool_window;
  gdouble opacity;
  gboolean active;
  gboolean foreground_listener_enabled;
};

G_DEFINE_TYPE(AetherWindowPlugin, aether_window_plugin, g_object_get_type())

static FlValue* map_field(FlValue* args, const gchar* key) {
  if (!args || fl_value_get_type(args) != FL_VALUE_TYPE_MAP) return nullptr;
  return fl_value_lookup_string(args, key);
}

static FlValue* extract_payload(FlValue* args) {
  FlValue* value = map_field(args, "value");
  return value ? value : args;
}

static gboolean extract_bool(FlValue* value, gboolean* out) {
  if (!value || fl_value_get_type(value) != FL_VALUE_TYPE_BOOL) return FALSE;
  *out = fl_value_get_bool(value);
  return TRUE;
}

static gboolean extract_double(FlValue* value, gdouble* out) {
  if (!value) return FALSE;
  const FlValueType type = fl_value_get_type(value);
  if (type == FL_VALUE_TYPE_FLOAT) {
    *out = fl_value_get_float(value);
    return TRUE;
  }
  if (type == FL_VALUE_TYPE_INT) {
    *out = static_cast<gdouble>(fl_value_get_int(value));
    return TRUE;
  }
  return FALSE;
}

static void capture_view_id(AetherWindowPlugin* self, FlValue* args) {
  FlValue* raw = map_field(args, "viewId");
  if (raw && fl_value_get_type(raw) == FL_VALUE_TYPE_INT) {
    self->has_view_id = TRUE;
    self->view_id = fl_value_get_int(raw);
  }
}

static FlValue* make_rect_value(gdouble left, gdouble top, gdouble width,
                                gdouble height) {
  FlValue* list = fl_value_new_list();
  fl_value_append_take(list, fl_value_new_float(left));
  fl_value_append_take(list, fl_value_new_float(top));
  fl_value_append_take(list, fl_value_new_float(width));
  fl_value_append_take(list, fl_value_new_float(height));
  return list;
}

static FlValue* build_display_map(GdkMonitor* monitor) {
  if (!monitor) return nullptr;
  GdkRectangle geometry{};
  GdkRectangle workarea{};
  gdk_monitor_get_geometry(monitor, &geometry);
  gdk_monitor_get_workarea(monitor, &workarea);
  const gint scale = std::max(1, gdk_monitor_get_scale_factor(monitor));
  const gdouble s = static_cast<gdouble>(scale);
  FlValue* map = fl_value_new_map();
  fl_value_set_string_take(
      map, "bounds",
      make_rect_value(geometry.x * s, geometry.y * s, geometry.width * s,
                      geometry.height * s));
  fl_value_set_string_take(
      map, "workArea",
      make_rect_value(workarea.x * s, workarea.y * s, workarea.width * s,
                      workarea.height * s));
  fl_value_set_string_take(map, "scaleFactor", fl_value_new_float(s));
  fl_value_set_string_take(
      map, "primary",
      fl_value_new_bool(gdk_monitor_is_primary(monitor) != FALSE));
  return map;
}

static FlValue* build_foreground_map(AetherWindowPlugin* self) {
  const gboolean active =
      self->window && gtk_window_is_active(self->window) != FALSE;
  FlValue* map = fl_value_new_map();
  fl_value_set_string_take(
      map, "windowId",
      fl_value_new_int(active
                           ? static_cast<gint64>(
                                 reinterpret_cast<uintptr_t>(self->window))
                           : 0));
  if (active) {
    fl_value_set_string_take(map, "processId",
                             fl_value_new_int(static_cast<gint64>(getpid())));
  }
  fl_value_set_string_take(map, "isCurrentProcess", fl_value_new_bool(active));
  fl_value_set_string_take(map, "isManagedWindow", fl_value_new_bool(active));
  if (active && self->has_view_id) {
    fl_value_set_string_take(map, "managedViewId",
                             fl_value_new_int(self->view_id));
  }
  if (active) {
    const gchar* title = gtk_window_get_title(self->window);
    if (title && title[0] != '\0') {
      fl_value_set_string_take(map, "title", fl_value_new_string(title));
    }
  }
  return map;
}

static void publish_state(AetherWindowPlugin* self) {
  if (!self->attached || !self->channel || !self->window) return;
  gint dpi = 96;
  gint scale = gtk_widget_get_scale_factor(GTK_WIDGET(self->window));
  if (scale > 0) dpi = scale * 96;

  g_autoptr(FlValue) state = fl_value_new_map();
  fl_value_set_string_take(state, "maximized",
                           fl_value_new_bool(self->maximized));
  fl_value_set_string_take(state, "minimized",
                           fl_value_new_bool(self->minimized));
  fl_value_set_string_take(state, "fullscreen",
                           fl_value_new_bool(self->fullscreen));
  fl_value_set_string_take(state, "alwaysOnTop",
                           fl_value_new_bool(self->always_on_top));
  fl_value_set_string_take(state, "toolWindow",
                           fl_value_new_bool(self->tool_window));
  fl_value_set_string_take(state, "opacity", fl_value_new_float(self->opacity));
  fl_value_set_string_take(state, "active", fl_value_new_bool(self->active));
  fl_value_set_string_take(state, "maximizeHovered", fl_value_new_bool(FALSE));
  fl_value_set_string_take(state, "maximizePressed", fl_value_new_bool(FALSE));
  fl_value_set_string_take(state, "dpi", fl_value_new_int(dpi));
  if (self->has_view_id) {
    fl_value_set_string_take(state, "viewId", fl_value_new_int(self->view_id));
  }
  fl_method_channel_invoke_method(self->channel, "stateChanged", state, nullptr,
                                  nullptr, nullptr);
}

static void disconnect_window_signals(AetherWindowPlugin* self) {
  if (!self->window) return;
  if (self->state_handler_id != 0) {
    g_signal_handler_disconnect(self->window, self->state_handler_id);
    self->state_handler_id = 0;
  }
  if (self->active_handler_id != 0) {
    g_signal_handler_disconnect(self->window, self->active_handler_id);
    self->active_handler_id = 0;
  }
  if (self->scale_handler_id != 0) {
    g_signal_handler_disconnect(self->window, self->scale_handler_id);
    self->scale_handler_id = 0;
  }
  if (self->button_press_handler_id != 0) {
    g_signal_handler_disconnect(self->window, self->button_press_handler_id);
    self->button_press_handler_id = 0;
  }
  if (self->destroy_handler_id != 0) {
    g_signal_handler_disconnect(self->window, self->destroy_handler_id);
    self->destroy_handler_id = 0;
  }
}

static void detach_window(AetherWindowPlugin* self) {
  if (!self->attached && !self->window) return;
  if (self->window) {
    if (self->fullscreen) gtk_window_unfullscreen(self->window);
    if (self->always_on_top) gtk_window_set_keep_above(self->window, FALSE);
    if (self->tool_window) {
      gtk_window_set_skip_taskbar_hint(self->window, FALSE);
      gtk_window_set_skip_pager_hint(self->window, FALSE);
    }
    if (self->opacity < 1.0) {
      gtk_widget_set_opacity(GTK_WIDGET(self->window), 1.0);
    }
  }
  disconnect_window_signals(self);
  self->window = nullptr;
  self->attached = FALSE;
  self->has_button_press = FALSE;
  self->has_view_id = FALSE;
  self->view_id = 0;
  self->last_button_press_time = GDK_CURRENT_TIME;
  self->maximized = FALSE;
  self->minimized = FALSE;
  self->fullscreen = FALSE;
  self->always_on_top = FALSE;
  self->tool_window = FALSE;
  self->opacity = 1.0;
  self->active = FALSE;
  self->foreground_listener_enabled = FALSE;
}

static gboolean on_window_state_event(GtkWidget* widget,
                                      GdkEventWindowState* event,
                                      gpointer user_data) {
  AetherWindowPlugin* self = AETHER_WINDOW_PLUGIN(user_data);
  if (!self->attached) return FALSE;
  GdkWindowState state = event->new_window_state;
  gboolean next_maximized = (state & GDK_WINDOW_STATE_MAXIMIZED) != 0;
  gboolean next_minimized = (state & GDK_WINDOW_STATE_ICONIFIED) != 0;
  gboolean next_fullscreen = (state & GDK_WINDOW_STATE_FULLSCREEN) != 0;
  // Wayland compositors may not report ABOVE; only overwrite when explicitly changed.
  gboolean next_above = (event->changed_mask & GDK_WINDOW_STATE_ABOVE) != 0
                            ? ((state & GDK_WINDOW_STATE_ABOVE) != 0)
                            : self->always_on_top;
  if (next_maximized != self->maximized || next_minimized != self->minimized ||
      next_fullscreen != self->fullscreen ||
      next_above != self->always_on_top) {
    self->maximized = next_maximized;
    self->minimized = next_minimized;
    self->fullscreen = next_fullscreen;
    self->always_on_top = next_above;
    publish_state(self);
  }
  return FALSE;
}

static void on_is_active_notify(GObject* object, GParamSpec* pspec,
                                gpointer user_data) {
  AetherWindowPlugin* self = AETHER_WINDOW_PLUGIN(user_data);
  if (!self->attached || !self->window) return;
  gboolean next_active = gtk_window_is_active(self->window) != FALSE;
  if (next_active != self->active) {
    self->active = next_active;
    publish_state(self);
    if (self->foreground_listener_enabled && self->channel) {
      g_autoptr(FlValue) fg = build_foreground_map(self);
      fl_method_channel_invoke_method(self->channel, "foregroundWindowChanged",
                                      fg, nullptr, nullptr, nullptr);
    }
  }
}

static void on_scale_factor_notify(GObject* object, GParamSpec* pspec,
                                   gpointer user_data) {
  AetherWindowPlugin* self = AETHER_WINDOW_PLUGIN(user_data);
  if (!self->attached || !self->window) return;
  publish_state(self);
}

static gboolean on_button_press_event(GtkWidget* widget, GdkEventButton* event,
                                      gpointer user_data) {
  AetherWindowPlugin* self = AETHER_WINDOW_PLUGIN(user_data);
  if (event && event->button == 1) {
    self->last_button_press_time = event->time;
    self->last_button_press_x = event->x_root;
    self->last_button_press_y = event->y_root;
    self->has_button_press = TRUE;
  }
  return FALSE;
}

static void on_window_destroy(GtkWidget* widget, gpointer user_data) {
  AetherWindowPlugin* self = AETHER_WINDOW_PLUGIN(user_data);
  self->state_handler_id = 0;
  self->active_handler_id = 0;
  self->scale_handler_id = 0;
  self->button_press_handler_id = 0;
  self->destroy_handler_id = 0;
  self->window = nullptr;
  self->attached = FALSE;
  self->has_button_press = FALSE;
}

static gboolean attach_window(AetherWindowPlugin* self, FlValue* args) {
  capture_view_id(self, args);
  if (self->attached) return TRUE;
  if (!self->registrar) return FALSE;
  FlView* view = fl_plugin_registrar_get_view(self->registrar);
  if (!view) return FALSE;
  GtkWidget* toplevel = gtk_widget_get_toplevel(GTK_WIDGET(view));
  if (!GTK_IS_WINDOW(toplevel)) return FALSE;

  self->window = GTK_WINDOW(toplevel);
  GdkWindow* gdk_window = gtk_widget_get_window(toplevel);
  GdkWindowState state = gdk_window ? gdk_window_get_state(gdk_window)
                                    : static_cast<GdkWindowState>(0);
  self->maximized = (state & GDK_WINDOW_STATE_MAXIMIZED) != 0;
  self->minimized = (state & GDK_WINDOW_STATE_ICONIFIED) != 0;
  self->fullscreen = (state & GDK_WINDOW_STATE_FULLSCREEN) != 0;
  self->always_on_top = (state & GDK_WINDOW_STATE_ABOVE) != 0;
  self->tool_window = gtk_window_get_skip_taskbar_hint(self->window) != FALSE;
  self->opacity = gtk_widget_get_opacity(GTK_WIDGET(self->window));
  self->active = gtk_window_is_active(self->window) != FALSE;

  self->state_handler_id =
      g_signal_connect(self->window, "window-state-event",
                       G_CALLBACK(on_window_state_event), self);
  self->active_handler_id = g_signal_connect(
      self->window, "notify::is-active", G_CALLBACK(on_is_active_notify), self);
  self->scale_handler_id =
      g_signal_connect(self->window, "notify::scale-factor",
                       G_CALLBACK(on_scale_factor_notify), self);
  self->button_press_handler_id =
      g_signal_connect(self->window, "button-press-event",
                       G_CALLBACK(on_button_press_event), self);
  self->destroy_handler_id = g_signal_connect(
      self->window, "destroy", G_CALLBACK(on_window_destroy), self);
  self->attached = TRUE;
  publish_state(self);
  return TRUE;
}

static void set_fullscreen(AetherWindowPlugin* self, gboolean enabled) {
  if (!self->window) return;
  if (enabled) {
    gtk_window_fullscreen(self->window);
  } else {
    gtk_window_unfullscreen(self->window);
  }
  if (self->fullscreen != enabled) {
    self->fullscreen = enabled;
    publish_state(self);
  }
}

static void set_always_on_top(AetherWindowPlugin* self, gboolean enabled) {
  if (!self->window) return;
  gtk_window_set_keep_above(self->window, enabled);
  if (self->always_on_top != enabled) {
    self->always_on_top = enabled;
    publish_state(self);
  }
}

static void set_tool_window(AetherWindowPlugin* self, gboolean enabled) {
  if (!self->window) return;
  gtk_window_set_skip_taskbar_hint(self->window, enabled);
  gtk_window_set_skip_pager_hint(self->window, enabled);
  if (self->tool_window != enabled) {
    self->tool_window = enabled;
    publish_state(self);
  }
}

static void set_opacity(AetherWindowPlugin* self, gdouble opacity) {
  if (!self->window) return;
  const gdouble clamped =
      std::isfinite(opacity) ? std::max(0.0, std::min(1.0, opacity)) : 1.0;
  gtk_widget_set_opacity(GTK_WIDGET(self->window), clamped);
  self->opacity = clamped;
  publish_state(self);
}

static void start_drag(AetherWindowPlugin* self) {
  if (!self->window || self->fullscreen) return;
  gint root_x = 0;
  gint root_y = 0;
  GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(self->window));
  if (!display) display = gdk_display_get_default();
  if (display) {
    if (GdkSeat* seat = gdk_display_get_default_seat(display)) {
      if (GdkDevice* pointer = gdk_seat_get_pointer(seat)) {
        gdk_device_get_position(pointer, nullptr, &root_x, &root_y);
      }
    }
  }
  if (root_x == 0 && root_y == 0 && self->has_button_press) {
    root_x = static_cast<gint>(self->last_button_press_x);
    root_y = static_cast<gint>(self->last_button_press_y);
  }
  const guint32 timestamp = self->has_button_press
                                ? self->last_button_press_time
                                : gtk_get_current_event_time();
  gtk_window_begin_move_drag(self->window, 1, root_x, root_y, timestamp);
}

static void handle_method_call(FlMethodChannel* channel,
                               FlMethodCall* method_call, gpointer user_data) {
  AetherWindowPlugin* self = AETHER_WINDOW_PLUGIN(user_data);
  const gchar* method = fl_method_call_get_name(method_call);
  FlValue* args = fl_method_call_get_args(method_call);
  g_autoptr(FlMethodResponse) response = nullptr;

  if (std::strcmp(method, "getDisplays") == 0) {
    g_autoptr(FlValue) list = fl_value_new_list();
    GdkDisplay* display = self->window
                              ? gtk_widget_get_display(GTK_WIDGET(self->window))
                              : gdk_display_get_default();
    if (display) {
      const gint count = gdk_display_get_n_monitors(display);
      for (gint i = 0; i < count; ++i) {
        GdkMonitor* monitor = gdk_display_get_monitor(display, i);
        if (FlValue* info = build_display_map(monitor)) {
          fl_value_append_take(list, info);
        }
      }
    }
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(list));
  } else if (std::strcmp(method, "getScreenWorkArea") == 0) {
    GdkDisplay* display = self->window
                              ? gtk_widget_get_display(GTK_WIDGET(self->window))
                              : gdk_display_get_default();
    GdkMonitor* monitor = nullptr;
    if (display) {
      GdkWindow* gdk_window =
          self->window ? gtk_widget_get_window(GTK_WIDGET(self->window))
                       : nullptr;
      monitor = gdk_window
                    ? gdk_display_get_monitor_at_window(display, gdk_window)
                    : gdk_display_get_primary_monitor(display);
      if (!monitor && gdk_display_get_n_monitors(display) > 0) {
        monitor = gdk_display_get_monitor(display, 0);
      }
    }
    if (FlValue* info = build_display_map(monitor)) {
      g_autoptr(FlValue) owned = info;
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(owned));
    } else {
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    }
  } else if (std::strcmp(method, "getForegroundWindow") == 0) {
    g_autoptr(FlValue) fg = build_foreground_map(self);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(fg));
  } else if (std::strcmp(method, "setForegroundWindowListener") == 0) {
    gboolean enabled = FALSE;
    if (extract_bool(args, &enabled)) {
      self->foreground_listener_enabled = enabled;
      g_autoptr(FlValue) ok = fl_value_new_bool(TRUE);
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(ok));
    } else {
      response = FL_METHOD_RESPONSE(fl_method_error_response_new(
          "foreground", "Expected bool argument", nullptr));
    }
  } else if (std::strcmp(method, "attach") == 0) {
    g_autoptr(FlValue) ok = fl_value_new_bool(attach_window(self, args));
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(ok));
  } else if (!self->attached) {
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "detach") == 0) {
    detach_window(self);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "setFullScreen") == 0) {
    gboolean enabled = FALSE;
    if (extract_bool(extract_payload(args), &enabled)) {
      set_fullscreen(self, enabled);
    }
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "toggleFullScreen") == 0) {
    set_fullscreen(self, !self->fullscreen);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "setAlwaysOnTop") == 0) {
    gboolean enabled = FALSE;
    if (extract_bool(extract_payload(args), &enabled)) {
      set_always_on_top(self, enabled);
    }
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "setToolWindow") == 0) {
    gboolean enabled = FALSE;
    if (extract_bool(extract_payload(args), &enabled)) {
      set_tool_window(self, enabled);
    }
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "setOpacity") == 0) {
    gdouble opacity = 1.0;
    if (extract_double(extract_payload(args), &opacity)) {
      set_opacity(self, opacity);
    }
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "getBounds") == 0) {
    gint x = 0;
    gint y = 0;
    gint w = 0;
    gint h = 0;
    gtk_window_get_position(self->window, &x, &y);
    gtk_window_get_size(self->window, &w, &h);
    const gdouble s = static_cast<gdouble>(
        std::max(1, gtk_widget_get_scale_factor(GTK_WIDGET(self->window))));
    g_autoptr(FlValue) bounds = make_rect_value(x * s, y * s, w * s, h * s);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(bounds));
  } else if (std::strcmp(method, "setBounds") == 0) {
    gdouble left = 0, top = 0, width = 0, height = 0;
    if (!extract_double(map_field(args, "left"), &left) ||
        !extract_double(map_field(args, "top"), &top) ||
        !extract_double(map_field(args, "width"), &width) ||
        !extract_double(map_field(args, "height"), &height) || width <= 0 ||
        height <= 0) {
      response = FL_METHOD_RESPONSE(
          fl_method_error_response_new("bounds", "Invalid window bounds",
                                       nullptr));
    } else {
      const gdouble s = static_cast<gdouble>(
          std::max(1, gtk_widget_get_scale_factor(GTK_WIDGET(self->window))));
      gtk_window_move(self->window, static_cast<gint>(std::lround(left / s)),
                      static_cast<gint>(std::lround(top / s)));
      gtk_window_resize(
          self->window, std::max(1, static_cast<gint>(std::lround(width / s))),
          std::max(1, static_cast<gint>(std::lround(height / s))));
      gboolean activate = FALSE;
      if (extract_bool(map_field(args, "activate"), &activate) && activate) {
        gtk_window_present(self->window);
      }
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    }
  } else if (std::strcmp(method, "setPosition") == 0) {
    gdouble left = 0, top = 0;
    if (!extract_double(map_field(args, "left"), &left) ||
        !extract_double(map_field(args, "top"), &top)) {
      response = FL_METHOD_RESPONSE(
          fl_method_error_response_new("position", "Invalid window position",
                                       nullptr));
    } else {
      const gdouble s = static_cast<gdouble>(
          std::max(1, gtk_widget_get_scale_factor(GTK_WIDGET(self->window))));
      gtk_window_move(self->window, static_cast<gint>(std::lround(left / s)),
                      static_cast<gint>(std::lround(top / s)));
      gboolean activate = FALSE;
      if (extract_bool(map_field(args, "activate"), &activate) && activate) {
        gtk_window_present(self->window);
      }
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    }
  } else if (std::strcmp(method, "minimize") == 0) {
    if (self->window) gtk_window_iconify(self->window);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "toggleMaximize") == 0) {
    if (self->window) {
      if (self->fullscreen) {
        set_fullscreen(self, FALSE);
      } else if (self->maximized) {
        gtk_window_unmaximize(self->window);
      } else {
        gtk_window_maximize(self->window);
      }
    }
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "close") == 0) {
    if (self->window) gtk_window_close(self->window);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "startDrag") == 0) {
    start_drag(self);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "setDarkMode") == 0 ||
             std::strcmp(method, "setCornerPreference") == 0 ||
             std::strcmp(method, "setBackdrop") == 0 ||
             std::strcmp(method, "setHitRegions") == 0) {
    // Windows DWM / non-client hit-test methods are no-ops on GTK3.
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  fl_method_call_respond(method_call, response, nullptr);
}

static void aether_window_plugin_dispose(GObject* object) {
  AetherWindowPlugin* self = AETHER_WINDOW_PLUGIN(object);
  detach_window(self);
  if (self->channel) {
    g_object_remove_weak_pointer(G_OBJECT(self->channel),
                                 reinterpret_cast<gpointer*>(&self->channel));
    self->channel = nullptr;
  }
  if (self->registrar) {
    g_object_remove_weak_pointer(G_OBJECT(self->registrar),
                                 reinterpret_cast<gpointer*>(&self->registrar));
    self->registrar = nullptr;
  }
  G_OBJECT_CLASS(aether_window_plugin_parent_class)->dispose(object);
}

static void aether_window_plugin_class_init(AetherWindowPluginClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = aether_window_plugin_dispose;
}

static void aether_window_plugin_init(AetherWindowPlugin* self) {
  self->registrar = nullptr;
  self->channel = nullptr;
  self->window = nullptr;
  self->state_handler_id = 0;
  self->active_handler_id = 0;
  self->scale_handler_id = 0;
  self->button_press_handler_id = 0;
  self->destroy_handler_id = 0;
  self->last_button_press_time = GDK_CURRENT_TIME;
  self->last_button_press_x = 0;
  self->last_button_press_y = 0;
  self->has_button_press = FALSE;
  self->has_view_id = FALSE;
  self->view_id = 0;
  self->attached = FALSE;
  self->maximized = FALSE;
  self->minimized = FALSE;
  self->fullscreen = FALSE;
  self->always_on_top = FALSE;
  self->tool_window = FALSE;
  self->opacity = 1.0;
  self->active = FALSE;
  self->foreground_listener_enabled = FALSE;
}

void aether_window_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {
  AetherWindowPlugin* plugin = AETHER_WINDOW_PLUGIN(
      g_object_new(aether_window_plugin_get_type(), nullptr));
  plugin->registrar = registrar;
  g_object_add_weak_pointer(G_OBJECT(registrar),
                            reinterpret_cast<gpointer*>(&plugin->registrar));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_autoptr(FlMethodChannel) channel = fl_method_channel_new(
      fl_plugin_registrar_get_messenger(registrar), "aether_window",
      FL_METHOD_CODEC(codec));
  plugin->channel = channel;
  g_object_add_weak_pointer(G_OBJECT(channel),
                            reinterpret_cast<gpointer*>(&plugin->channel));
  fl_method_channel_set_method_call_handler(
      channel, handle_method_call, g_object_ref(plugin), g_object_unref);

  g_object_unref(plugin);
}
