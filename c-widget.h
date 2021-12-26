/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * c-widget.h
 * Copyright (C) 2021 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __C_WIDGET_H__
#define __C_WIDGET_H__

#include <clair.h>
#include <X11/Xlib.h>

C_BEGIN_DECLS

typedef struct _CWidget CWidget;
struct _CWidget {
  Window window;
  void (* get_size)  (CWidget *widget, int *width, int *height);
  void (* expose)    (CWidget *widget, XEvent *event);
  void (* free_func) (CWidget *widget);
};

typedef void (* CWidgetFreeFunc)    (CWidget *widget);
typedef void (* CWidgetGetSizeFunc) (CWidget *widget, int *, int *);

void c_widget_get_size (CWidget *widget, int *width, int *height);
void c_widget_free     (CWidget *widget);

C_END_DECLS

#endif /* __C_WIDGET_H__ */
