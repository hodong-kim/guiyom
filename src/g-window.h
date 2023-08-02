/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * c-window.h
 * Copyright (C) 2021-2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __C_WINDOW_H__
#define __C_WINDOW_H__

#include "g-widget.h"

C_BEGIN_DECLS

typedef struct _GWindow  GWindow;

struct _GWindow {
  GWidget  widget;
  GWidget* child;
  Atom     delete_window;
};

typedef enum {
  C_WINDOW_TYPE_NORMAL,
  C_WINDOW_TYPE_DESKTOP,
  C_WINDOW_TYPE_DOCK,
  C_WINDOW_TYPE_TOOLBAR,
  C_WINDOW_TYPE_MENU,
  C_WINDOW_TYPE_UTILITY,
  C_WINDOW_TYPE_SPLASH,
  C_WINDOW_TYPE_DIALOG
} GWindowType;

GWindow* g_window_new        ();
void     g_window_free       (GWindow* window);
void     g_window_set_type   (GWindow* window, GWindowType type);
void     g_window_set_child  (GWindow* window, GWidget* widget);
void     g_window_show       (GWindow* window);
void     g_window_hide       (GWindow* window);
bool     g_window_is_visible (GWindow* window);
void     g_window_move       (GWindow* window, int x, int y);
void     g_window_run        (GWindow* window);
void     g_window_get_size   (GWindow* window, int* width, int* height);

C_END_DECLS

#endif /* __C_WINDOW_H__ */
