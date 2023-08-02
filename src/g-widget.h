/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * c-widget.h
 * Copyright (C) 2021 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __G_WIDGET_H__
#define __G_WIDGET_H__

#include <clair.h>
#include <X11/Xlib.h>

C_BEGIN_DECLS

typedef struct _GWidget GWidget;
struct _GWidget {
  Window   window;
  GWidget* parent;
  int x;
  int y;
  int width;
  int height;
  void (*realize)   (GWidget* widget);
  void (*expose)    (GWidget* widget, XEvent* event);
  void (*free_func) (GWidget* widget);
};

typedef void (*GWidgetFreeFunc) (GWidget* widget);

void g_widget_free (GWidget* widget);

C_END_DECLS

#endif /* __G_WIDGET_H__ */
