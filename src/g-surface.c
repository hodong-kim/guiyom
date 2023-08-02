/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-surface.c
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "g-surface.h"
#include "c-mem.h"
#include <stdlib.h>

GSurface* g_surface_new (Display* display, Window window)
{
  GSurface* surface = (GSurface*) c_calloc (1, sizeof (GSurface));
  surface->vk_context = vk_window_context_new (display, window);
  return surface;
}

void g_surface_free (GSurface* surface)
{
  vk_window_context_free (surface->vk_context);
  free (surface);
}

void g_surface_flush (GSurface* surface)
{
  if (surface->sk_surface)
    sk_surface_flush (surface->sk_surface);

  vk_window_contex_swap_buffers (surface->vk_context);
  sk_surface_unref (surface->sk_surface);
}
