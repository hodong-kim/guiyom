/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
#include "g-window.h"
#include "g-button.h"
#include "g-grid.h"

int main ()
{
  GButton* button1 = g_button_new ("Button 1");
  GButton* button2 = g_button_new ("Button 2");
  GSvg* svg = g_svg_new ("/home/hodong/nimf/data/icons/scalable/nimf-logo.svg");

  GGrid* grid = g_grid_new ();
  g_grid_add (grid, (GWidget*) svg,     0, 0, 1, 1);
  g_grid_add (grid, (GWidget*) button1, 1, 0, 1, 1);
  g_grid_add (grid, (GWidget*) button2, 1, 1, 1, 1);

  GWindow* window = g_window_new ();
  g_window_set_child (window, (GWidget*) grid);
  g_window_show (window);

  g_window_run (window);

  g_window_free (window);

  return 0;
}
