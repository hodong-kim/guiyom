/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * c-window.h
 * Copyright (C) 2021 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __C_WINDOW_H__
#define __C_WINDOW_H__

#include "c-widget.h"

C_BEGIN_DECLS

extern Display  *c_gui_display;
extern CHashMap *c_gui_windows;

typedef struct {
  CWidget widget;
  CArray *children;
  Atom    delete_window;
} CWindow;

typedef enum {
  C_WINDOW_TYPE_NORMAL,
  C_WINDOW_TYPE_DESKTOP,
  C_WINDOW_TYPE_DOCK,
  C_WINDOW_TYPE_TOOLBAR,
  C_WINDOW_TYPE_MENU,
  C_WINDOW_TYPE_UTILITY,
  C_WINDOW_TYPE_SPLASH,
  C_WINDOW_TYPE_DIALOG
} CWindowType;

CWindow *c_window_new        ();
void     c_window_free       (CWindow *window);
void     c_window_set_type   (CWindow *window, CWindowType type);
void     c_window_add        (CWindow *window, CWidget *widget);
void     c_window_show       (CWindow *window);
void     c_window_hide       (CWindow *window);
bool     c_window_is_visible (CWindow *window);
void     c_window_move       (CWindow *window, int x, int y);
void     c_window_get_size   (CWindow *window, int *width, int *height);

C_END_DECLS

#endif /* __C_WINDOW_H__ */
