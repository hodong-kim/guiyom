/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-svg.h
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __G_SVG_H__
#define __G_SVG_H__

#include "g-widget.h"
#include "g-surface.h"

C_BEGIN_DECLS

typedef struct _GSvg  GSvg;
struct _GSvg
{
  GWidget   widget;
  GSurface* surface;
  sk_svg_dom_t* dom;
};

GSvg* g_svg_new  (const char* path);
void  g_svg_free (GSvg* svg);
void  g_svg_free (GSvg* svg);
void  g_svg_set_size (GSvg* svg, float w, float h);

C_END_DECLS

#endif /* __G_SVG_H__ */
