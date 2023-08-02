/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-label.h
 * Copyright (C) 2021-2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __G_LABEL_H__
#define __G_LABEL_H__

#include "g-widget.h"
#include <pango/pangocairo.h>

C_BEGIN_DECLS

typedef struct {
  GWidget          widget;
  PangoLayout     *layout;
  PangoContext    *context;
  PangoFontMap    *fontmap;
  cairo_surface_t *surface;
  cairo_t         *cr;
  Visual          *visual;
} GLabel;

GLabel*  g_label_new               (const char *text);
void     g_label_free              (GLabel *label);
void     g_label_get_size          (GLabel *label, int *width, int *height);
int      g_label_get_baseline      (GLabel *label);
void     g_label_set_text          (GLabel *label, const char *text);
void     g_label_set_font_family   (GLabel *label, const char *family);
void     g_label_set_font_size     (GLabel *label, int size);
void     g_label_set_font_style    (GLabel *label, CFontStyle    style);
void     g_label_set_font_weight   (GLabel *label, CFontWeight   weight);
void     g_label_set_font_stretch  (GLabel *label, CFontStretch  stretch);
void     g_label_set_font_desc     (GLabel *label, const CFontDesc *desc);

C_END_DECLS

#endif /* __G_LABEL_H__ */
