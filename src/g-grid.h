/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-grid.h
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __G_GRID_H__
#define __G_GRID_H__

#include "c-macros.h"
#include "g-widget.h"

C_BEGIN_DECLS

typedef struct _GGrid  GGrid;
struct _GGrid
{
  GWidget    widget;
  GWidget*** data;
  int n_rows;
  int n_cols;
};

GGrid* g_grid_new  ();
void   g_grid_free (GGrid* grid);
void   g_grid_add  (GGrid* grid, GWidget* widget,
                    int row, int col, int row_span, int col_span);

C_END_DECLS

#endif /* __G_GRID_H__ */
