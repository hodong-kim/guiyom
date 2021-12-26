/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * c-label.h
 * Copyright (C) 2021 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __C_LABEL_H__
#define __C_LABEL_H__

#include "c-widget.h"
#include <pango/pangocairo.h>

C_BEGIN_DECLS

typedef struct {
  CWidget          widget;
  PangoLayout     *layout;
  PangoContext    *context;
  PangoFontMap    *fontmap;
  cairo_surface_t *surface;
  cairo_t         *cr;
  Visual          *visual;
} CLabel;

CLabel *c_label_new               (const char *text);
void    c_label_free              (CLabel *label);
void    c_label_get_size          (CLabel *label, int *width, int *height);
int     c_label_get_baseline      (CLabel *label);
void    c_label_set_text          (CLabel *label, const char *text);
void    c_label_set_font_family   (CLabel *label, const char *family);
void    c_label_set_font_size     (CLabel *label, int size);
void    c_label_set_font_style    (CLabel *label, CFontStyle    style);
void    c_label_set_font_weight   (CLabel *label, CFontWeight   weight);
void    c_label_set_font_stretch  (CLabel *label, CFontStretch  stretch);
void    c_label_set_font_desc     (CLabel *label, const CFontDesc *desc);

C_END_DECLS

#endif /* __C_LABEL_H__ */
