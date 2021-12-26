/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * c-widget.c
 * Copyright (C) 2021 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "c-widget.h"

void c_widget_get_size (CWidget *widget, int *width, int *height)
{
  if (widget->get_size)
    widget->get_size (widget, width, height);
}

void c_widget_free (CWidget *widget)
{
  if (widget->free_func)
    widget->free_func (widget);
}
