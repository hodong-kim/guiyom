/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-grid.c
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "g-grid.h"
#include "c-mem.h"
#include <stdlib.h>
#include <string.h>
#include "c-log.h"
#include "guiyom.h"

static void cb_grid_realize (GWidget* widget)
{
  c_log_info ("cb_grid_realize");

  GGrid* grid = (GGrid*) widget;

  int y = 0;

  for (int row = 0; row < grid->n_rows; row++)
  {
    int h = 0;

    for (int col = 0; col < grid->n_cols; col++)
    {
      GWidget* child = grid->data[row][col];

      if (child && child->realize)
      {
        child->realize (child);
        h = C_MAX (h, child->height);
        child->y = y;
        child->x = col * child->width;
        XMoveWindow (g_display, child->window, child->x, child->y);
      }
    }

    y = h;
  }

  XFlush (g_display);
}

static void cb_grid_expose (GWidget* widget, XEvent* event)
{
  GGrid* grid = (GGrid*) widget;

  for (int row = 0; row < grid->n_rows; row++)
  {
    for (int col = 0; col < grid->n_cols; col++)
    {
      GWidget* child = grid->data[row][col];

      if (child && child->expose)
        child->expose (child, event);
    }
  }
}

GGrid* g_grid_new ()
{
  GGrid* grid = c_calloc (1, sizeof (GGrid));

  grid->widget.realize   = cb_grid_realize;
  grid->widget.expose    = cb_grid_expose;
  grid->widget.free_func = (GWidgetFreeFunc) g_grid_free;

  return grid;
}

void g_grid_free (GGrid* grid)
{
  for (int row = 0; row < grid->n_rows; row++)
  {
    for (int col = 0; col < grid->n_cols; col++)
    {
      GWidget* child = grid->data[row][col];

      if (child)
        child->free_func (child);
    }

    free (grid->data[row]);
  }

  free (grid->data);
  free (grid);
}

void g_grid_add (GGrid* grid, GWidget* child,
                 int row, int col, int row_span, int col_span)
{
  if (grid->n_rows < row + 1)
  {
    grid->data = c_realloc (grid->data, (row + 1) * sizeof (GWidget**));

    for (int i = grid->n_rows; i < row + 1; i++)
      grid->data[i] = nullptr;

    grid->n_rows = row + 1;
  }

  if (grid->n_cols < col + 1)
  {
    for (int i = 0; i < grid->n_rows; i++)
    {
      grid->data[i] = c_realloc (grid->data[i], (col + 1) * sizeof (GWidget*));

      for (int j = grid->n_cols; j < col + 1; j++)
        grid->data[i][j] = nullptr;
    }

    grid->n_cols = col + 1;
  }

  if (grid->data[row] == nullptr)
    grid->data[row] = c_calloc (col + 1, sizeof (GWidget*));

  grid->data[row][col] = child;

  if (!child->parent)
    child->parent = (GWidget*) grid;
  else
    c_log_warning ("The child's parent already exists.");
}
