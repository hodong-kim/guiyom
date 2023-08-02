/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-widget.c
 * Copyright (C) 2021-2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "g-widget.h"

void g_widget_free (GWidget *widget)
{
  if (widget->free_func)
    widget->free_func (widget);
}
