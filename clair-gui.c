#include <X11/Xlib.h>
#include "clair-gui.h"

Display  *c_gui_display;
CHashMap *c_gui_windows;

void c_gui_init ()
{
  if (!c_gui_display)
    c_gui_display = XOpenDisplay (NULL);

  if (!c_gui_windows)
    c_gui_windows = c_hash_map_new (C_HASH_DIRECT, c_ptr_equal, NULL, NULL);
}

void c_gui_fini ()
{
  if (c_gui_display)
  {
    XCloseDisplay (c_gui_display);
    c_gui_display = NULL;
  }

  if (c_gui_windows)
  {
    c_hash_map_free (c_gui_windows);
    c_gui_windows = NULL;
  }
}

void c_gui_loop ()
{
  while (1)
  {
    XEvent event;
    XNextEvent (c_gui_display, &event);

    if (event.type == Expose)
    {
      CWidget *widget;
      widget = c_hash_map_lookup (c_gui_windows,
                                  C_UINT_TO_VOIDP (event.xexpose.window));
      if (widget->expose)
        widget->expose (widget, &event);
    }
    else if (event.type == ClientMessage)
    {
      CWindow *window;
      window = c_hash_map_lookup (c_gui_windows,
                                  C_UINT_TO_VOIDP (event.xexpose.window));
      if (event.xclient.data.l[0] == window->delete_window)
        break;
    }
  }
}
