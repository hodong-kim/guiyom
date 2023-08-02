/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-surface.h
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __G_SURFACE_H__
#define __G_SURFACE_H__

#include "c-macros.h"
#include "skia-c.h"

C_BEGIN_DECLS

typedef struct _GSurface  GSurface;
struct _GSurface
{
  vk_window_context_t* vk_context;
  sk_surface_t* sk_surface;
};

GSurface* g_surface_new   (Display* display, Window window);
void      g_surface_free  (GSurface* surface);
void      g_surface_flush (GSurface* surface);

C_END_DECLS

#endif /* __G_SURFACE_H__ */
