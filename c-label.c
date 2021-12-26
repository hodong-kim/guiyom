/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * c-label.c
 * Copyright (C) 2021 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */

#include "c-label.h"
#include <cairo-xlib.h>
#include "clair-gui.h"

void c_label_free (CLabel *label)
{
  if (label->cr)
    cairo_destroy (label->cr);

  if (label->surface)
    cairo_surface_destroy (label->surface);

  g_object_unref (label->layout);
  g_object_unref (label->context);
  g_object_unref (label->fontmap);
  free (label);
}

/* width, height can be NULL. */
void c_label_get_size (CLabel *label, int *width, int *height)
{
  pango_layout_get_pixel_size (label->layout, width, height);
}

int c_label_get_baseline (CLabel *label)
{
  return pango_layout_get_baseline (label->layout) / PANGO_SCALE;
}

void on_label_expose (CWidget *widget, XEvent *event)
{
  Display *display = event->xexpose.display;
  Window   window  = event->xexpose.window;
  CLabel  *label   = (CLabel *) widget;

  int width, height;

  c_label_get_size (label, &width, &height);

  if (!label->surface)
    label->surface = cairo_xlib_surface_create (display, window, label->visual,
                                                width, height);
  cairo_xlib_surface_set_size (label->surface, width, height);

  if (!label->cr)
    label->cr = cairo_create (label->surface);

  cairo_set_source_rgb (label->cr, 1.0, 1.0, 1.0);
  cairo_paint (label->cr);
  pango_cairo_update_layout (label->cr, label->layout);
  pango_cairo_show_layout (label->cr, label->layout);
}

void c_label_set_text (CLabel *label, const char *text)
{
  CWidget *widget = (CWidget *) label;
  pango_layout_set_text (label->layout, text, -1);

  if (widget->window)
  {
    int width, height;
    c_label_get_size (label, &width, &height);
    XResizeWindow (c_gui_display, widget->window, width, height);
    XExposeEvent event  = { 0 };
    event.type    = Expose;
    event.display = c_gui_display;
    event.window  = widget->window;
    XSendEvent (c_gui_display, widget->window, True,
                ExposureMask, (XEvent *) &event);
  }
}

void c_label_set_font_desc (CLabel *label, const CFontDesc *desc)
{
  PangoFontDescription *current_desc;
  const char  *current_family;
  int          current_size;
  PangoStyle   current_style;
  PangoWeight  current_weight;
  PangoStretch current_stretch;

  PangoStyle   req_style;
  PangoWeight  req_weight;
  PangoStretch req_stretch;

  current_desc   = pango_context_get_font_description (label->context);
  current_family = pango_font_description_get_family  (current_desc);

  if (!current_family)
    current_family = "";

  current_size    = pango_font_description_get_size    (current_desc);
  current_size    = current_size / PANGO_SCALE;
  current_style   = pango_font_description_get_style   (current_desc);
  current_weight  = pango_font_description_get_weight  (current_desc);
  current_stretch = pango_font_description_get_stretch (current_desc);

  switch (desc->style)
  {
    case C_FONT_STYLE_NORMAL:
      req_style = PANGO_STYLE_NORMAL;
      break;
    case C_FONT_STYLE_OBLIQUE:
      req_style = PANGO_STYLE_OBLIQUE;
      break;
    case C_FONT_STYLE_ITALIC:
      req_style = PANGO_STYLE_ITALIC;
      break;
    default:
      req_style = PANGO_STYLE_NORMAL;
  }

  switch (desc->weight)
  {
    case C_FONT_WEIGHT_ULTRA_LIGHT:
      req_weight = PANGO_WEIGHT_THIN;
      break;
    case C_FONT_WEIGHT_EXTRA_LIGHT:
      req_weight = PANGO_WEIGHT_ULTRALIGHT;
      break;
    case C_FONT_WEIGHT_LIGHT:
      req_weight = PANGO_WEIGHT_LIGHT;
      break;
    case C_FONT_WEIGHT_SEMI_LIGHT:
    case C_FONT_WEIGHT_NORMAL:
      req_weight = PANGO_WEIGHT_NORMAL;
      break;
    case C_FONT_WEIGHT_MEDIUM:
      req_weight = PANGO_WEIGHT_MEDIUM;
      break;
    case C_FONT_WEIGHT_SEMI_BOLD:
      req_weight = PANGO_WEIGHT_SEMIBOLD;
      break;
    case C_FONT_WEIGHT_BOLD:
      req_weight = PANGO_WEIGHT_BOLD;
      break;
    case C_FONT_WEIGHT_EXTRA_BOLD:
      req_weight = PANGO_WEIGHT_ULTRABOLD;
      break;
    case C_FONT_WEIGHT_ULTRA_BOLD:
      req_weight = PANGO_WEIGHT_HEAVY;
      break;
    default:
      req_weight = PANGO_WEIGHT_MEDIUM;
  }

  switch (desc->stretch)
  {
    case C_FONT_STRETCH_ULTRA_CONDENSED:
      req_stretch = PANGO_STRETCH_ULTRA_CONDENSED;
      break;
    case C_FONT_STRETCH_EXTRA_CONDENSED:
      req_stretch = PANGO_STRETCH_EXTRA_CONDENSED;
      break;
    case C_FONT_STRETCH_CONDENSED:
      req_stretch = PANGO_STRETCH_CONDENSED;
      break;
    case C_FONT_STRETCH_SEMI_CONDENSED:
      req_stretch = PANGO_STRETCH_SEMI_CONDENSED;
      break;
    case C_FONT_STRETCH_MEDIUM:
      req_stretch = PANGO_STRETCH_NORMAL;
      break;
    case C_FONT_STRETCH_SEMI_EXPANDED:
      req_stretch = PANGO_STRETCH_SEMI_EXPANDED;
      break;
    case C_FONT_STRETCH_EXPANDED:
      req_stretch = PANGO_STRETCH_EXPANDED;
      break;
    case C_FONT_STRETCH_EXTRA_EXPANDED:
      req_stretch = PANGO_STRETCH_EXTRA_EXPANDED;
      break;
    case C_FONT_STRETCH_ULTRA_EXPANDED:
      req_stretch = PANGO_STRETCH_ULTRA_EXPANDED;
      break;
    default:
      req_stretch = PANGO_STRETCH_NORMAL;
  }

  if ((strcmp (desc->family, current_family)) ||
      (desc->size != current_size) ||
      (req_style != current_style) ||
      (req_weight != current_weight) ||
      (req_stretch != current_stretch))
  {
    PangoFontDescription *new_desc;

    new_desc = pango_font_description_new ();
    pango_font_description_set_family  (new_desc, desc->family);
    pango_font_description_set_size    (new_desc, desc->size * PANGO_SCALE);
    pango_font_description_set_style   (new_desc, req_style);
    pango_font_description_set_weight  (new_desc, req_weight);
    pango_font_description_set_stretch (new_desc, req_stretch);
    pango_context_set_font_description (label->context, new_desc);

    pango_font_description_free (new_desc);
  }
}

void c_label_set_font_family (CLabel *label, const char *family)
{
  PangoFontDescription *desc;

  desc = pango_font_description_new ();

  pango_font_description_set_family (desc, family);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

void c_label_set_font_size (CLabel *label, int size) /* in points */
{
  PangoFontDescription *desc;

  desc = pango_font_description_new ();

  pango_font_description_set_size (desc, size * PANGO_SCALE);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

void c_label_set_font_style (CLabel *label, CFontStyle style)
{
  PangoFontDescription *desc;
  PangoStyle            pango_style;

  desc = pango_font_description_new ();

  switch (style)
  {
    case C_FONT_STYLE_NORMAL:
      pango_style = PANGO_STYLE_NORMAL;
      break;
    case C_FONT_STYLE_OBLIQUE:
      pango_style = PANGO_STYLE_OBLIQUE;
      break;
    case C_FONT_STYLE_ITALIC:
      pango_style = PANGO_STYLE_ITALIC;
      break;
    default:
      pango_style = PANGO_STYLE_NORMAL;
  }

  pango_font_description_set_style (desc, pango_style);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

void c_label_set_font_weight (CLabel *label, CFontWeight weight)
{
  PangoFontDescription *desc;
  PangoWeight           pango_weight;

  desc = pango_font_description_new ();

  switch (weight)
  {
    case C_FONT_WEIGHT_ULTRA_LIGHT:
      pango_weight = PANGO_WEIGHT_THIN;
      break;
    case C_FONT_WEIGHT_EXTRA_LIGHT:
      pango_weight = PANGO_WEIGHT_ULTRALIGHT;
      break;
    case C_FONT_WEIGHT_LIGHT:
      pango_weight = PANGO_WEIGHT_LIGHT;
      break;
    case C_FONT_WEIGHT_SEMI_LIGHT:
    case C_FONT_WEIGHT_NORMAL:
      pango_weight = PANGO_WEIGHT_NORMAL;
      break;
    case C_FONT_WEIGHT_MEDIUM:
      pango_weight = PANGO_WEIGHT_MEDIUM;
      break;
    case C_FONT_WEIGHT_SEMI_BOLD:
      pango_weight = PANGO_WEIGHT_SEMIBOLD;
      break;
    case C_FONT_WEIGHT_BOLD:
      pango_weight = PANGO_WEIGHT_BOLD;
      break;
    case C_FONT_WEIGHT_EXTRA_BOLD:
      pango_weight = PANGO_WEIGHT_ULTRABOLD;
      break;
    case C_FONT_WEIGHT_ULTRA_BOLD:
      pango_weight = PANGO_WEIGHT_HEAVY;
      break;
    default:
      pango_weight = PANGO_WEIGHT_MEDIUM;
  }

  pango_font_description_set_weight (desc, pango_weight);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

void c_label_set_font_stretch (CLabel *label, CFontStretch stretch)
{
  PangoFontDescription *desc;
  PangoStretch          pango_stretch;

  desc = pango_font_description_new ();

  switch (stretch)
  {
    case C_FONT_STRETCH_ULTRA_CONDENSED:
      pango_stretch = PANGO_STRETCH_ULTRA_CONDENSED;
      break;
    case C_FONT_STRETCH_EXTRA_CONDENSED:
      pango_stretch = PANGO_STRETCH_EXTRA_CONDENSED;
      break;
    case C_FONT_STRETCH_CONDENSED:
      pango_stretch = PANGO_STRETCH_CONDENSED;
      break;
    case C_FONT_STRETCH_SEMI_CONDENSED:
      pango_stretch = PANGO_STRETCH_SEMI_CONDENSED;
      break;
    case C_FONT_STRETCH_MEDIUM:
      pango_stretch = PANGO_STRETCH_NORMAL;
      break;
    case C_FONT_STRETCH_SEMI_EXPANDED:
      pango_stretch = PANGO_STRETCH_SEMI_EXPANDED;
      break;
    case C_FONT_STRETCH_EXPANDED:
      pango_stretch = PANGO_STRETCH_EXPANDED;
      break;
    case C_FONT_STRETCH_EXTRA_EXPANDED:
      pango_stretch = PANGO_STRETCH_EXTRA_EXPANDED;
      break;
    case C_FONT_STRETCH_ULTRA_EXPANDED:
      pango_stretch = PANGO_STRETCH_ULTRA_EXPANDED;
      break;
    default:
      pango_stretch = PANGO_STRETCH_NORMAL;
  }

  pango_font_description_set_stretch (desc, pango_stretch);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

CLabel *c_label_new (const char *text)
{
  CLabel *label;

  label = c_calloc (1, sizeof (CLabel));
  label->fontmap = pango_cairo_font_map_new ();
  label->context = pango_font_map_create_context (label->fontmap);
  label->layout  = pango_layout_new (label->context);
  label->visual  = DefaultVisual (c_gui_display, DefaultScreen (c_gui_display));

  if (text)
    c_label_set_text (label, text);

  label->widget.get_size  = (CWidgetGetSizeFunc) c_label_get_size;
  label->widget.free_func = (CWidgetFreeFunc)    c_label_free;
  label->widget.expose    = on_label_expose;

  return label;
}
