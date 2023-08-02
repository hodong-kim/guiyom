/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-label.c
 * Copyright (C) 2021-2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */

#include "g-label.h"
#include <cairo-xlib.h>
#include "guiyom.h"
#include "c-log.h"

void g_label_free (GLabel *label)
{
  if (label->cr)
    cairo_destroy (label->cr);

  if (label->surface)
    cairo_surface_destroy (label->surface);

  g_object_unref (label->layout);
  g_object_unref (label->context);
  g_object_unref (label->fontmap);
  free (label);
  g_fini ();
}

/* width, height can be NULL. */
void g_label_get_size (GLabel *label, int *width, int *height)
{
  pango_layout_get_pixel_size (label->layout, width, height);
}

int g_label_get_baseline (GLabel *label)
{
  return pango_layout_get_baseline (label->layout) / PANGO_SCALE;
}

void on_label_expose (GWidget *widget, XEvent *event)
{
  c_log_info ("on_label_expose");
  Display *display = event->xany.display;
  Window   window  = event->xany.window;
  GLabel  *label   = (GLabel*) widget;

  int width, height;

  g_label_get_size (label, &width, &height);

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

void g_label_set_text (GLabel *label, const char *text)
{
  GWidget *widget = (GWidget *) label;
  pango_layout_set_text (label->layout, text, -1);

  if (widget->window)
  {
    int width, height;
    g_label_get_size (label, &width, &height);
    XResizeWindow (g_display, widget->window, width, height);
    XExposeEvent event  = { 0 };
    event.type    = Expose;
    event.display = g_display;
    event.window  = widget->window;
    XSendEvent (g_display, widget->window, True,
                ExposureMask, (XEvent *) &event);
  }
}

PangoStyle translate_cstyle_to_pstyle (CFontStyle cstyle)
{
  PangoStyle pstyle;

  switch (cstyle)
  {
    case C_FONT_STYLE_NORMAL:
      pstyle = PANGO_STYLE_NORMAL;
      break;
    case C_FONT_STYLE_OBLIQUE:
      pstyle = PANGO_STYLE_OBLIQUE;
      break;
    case C_FONT_STYLE_ITALIC:
      pstyle = PANGO_STYLE_ITALIC;
      break;
    default:
      pstyle = PANGO_STYLE_NORMAL;
  }

  return pstyle;
}

PangoWeight translate_cweight_to_pweight (CFontWeight cweight)
{
  PangoWeight pweight;

  switch (cweight)
  {
    case C_FONT_WEIGHT_ULTRA_LIGHT:
      pweight = PANGO_WEIGHT_THIN;
      break;
    case C_FONT_WEIGHT_EXTRA_LIGHT:
      pweight = PANGO_WEIGHT_ULTRALIGHT;
      break;
    case C_FONT_WEIGHT_LIGHT:
      pweight = PANGO_WEIGHT_LIGHT;
      break;
    case C_FONT_WEIGHT_SEMI_LIGHT:
    case C_FONT_WEIGHT_NORMAL:
      pweight = PANGO_WEIGHT_NORMAL;
      break;
    case C_FONT_WEIGHT_MEDIUM:
      pweight = PANGO_WEIGHT_MEDIUM;
      break;
    case C_FONT_WEIGHT_SEMI_BOLD:
      pweight = PANGO_WEIGHT_SEMIBOLD;
      break;
    case C_FONT_WEIGHT_BOLD:
      pweight = PANGO_WEIGHT_BOLD;
      break;
    case C_FONT_WEIGHT_EXTRA_BOLD:
      pweight = PANGO_WEIGHT_ULTRABOLD;
      break;
    case C_FONT_WEIGHT_ULTRA_BOLD:
      pweight = PANGO_WEIGHT_HEAVY;
      break;
    default:
      pweight = PANGO_WEIGHT_MEDIUM;
  }

  return pweight;
}

PangoStretch translate_cstretch_to_pstretch (CFontStretch cstretch)
{
  PangoStretch pstretch;

  switch (cstretch)
  {
    case C_FONT_STRETCH_ULTRA_CONDENSED:
      pstretch = PANGO_STRETCH_ULTRA_CONDENSED;
      break;
    case C_FONT_STRETCH_EXTRA_CONDENSED:
      pstretch = PANGO_STRETCH_EXTRA_CONDENSED;
      break;
    case C_FONT_STRETCH_CONDENSED:
      pstretch = PANGO_STRETCH_CONDENSED;
      break;
    case C_FONT_STRETCH_SEMI_CONDENSED:
      pstretch = PANGO_STRETCH_SEMI_CONDENSED;
      break;
    case C_FONT_STRETCH_MEDIUM:
      pstretch = PANGO_STRETCH_NORMAL;
      break;
    case C_FONT_STRETCH_SEMI_EXPANDED:
      pstretch = PANGO_STRETCH_SEMI_EXPANDED;
      break;
    case C_FONT_STRETCH_EXPANDED:
      pstretch = PANGO_STRETCH_EXPANDED;
      break;
    case C_FONT_STRETCH_EXTRA_EXPANDED:
      pstretch = PANGO_STRETCH_EXTRA_EXPANDED;
      break;
    case C_FONT_STRETCH_ULTRA_EXPANDED:
      pstretch = PANGO_STRETCH_ULTRA_EXPANDED;
      break;
    default:
      pstretch = PANGO_STRETCH_NORMAL;
  }

  return pstretch;
}

void g_label_set_font_desc (GLabel *label, const CFontDesc *desc)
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

  req_style   = translate_cstyle_to_pstyle     (desc->style);
  req_weight  = translate_cweight_to_pweight   (desc->weight);
  req_stretch = translate_cstretch_to_pstretch (desc->stretch);

  if (!c_str_equal (desc->family, current_family) ||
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

void g_label_set_font_family (GLabel *label, const char *family)
{
  PangoFontDescription *desc;

  desc = pango_font_description_new ();

  pango_font_description_set_family (desc, family);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

void g_label_set_font_size (GLabel *label, int size) /* in points */
{
  PangoFontDescription *desc;

  desc = pango_font_description_new ();

  pango_font_description_set_size (desc, size * PANGO_SCALE);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

void g_label_set_font_style (GLabel *label, CFontStyle style)
{
  PangoFontDescription *desc;
  PangoStyle            pango_style;

  desc = pango_font_description_new ();

  pango_style = translate_cstyle_to_pstyle (style);
  pango_font_description_set_style (desc, pango_style);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

void g_label_set_font_weight (GLabel *label, CFontWeight weight)
{
  PangoFontDescription *desc;
  PangoWeight           pango_weight;

  desc = pango_font_description_new ();

  pango_weight = translate_cweight_to_pweight (weight);
  pango_font_description_set_weight (desc, pango_weight);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

void g_label_set_font_stretch (GLabel *label, CFontStretch stretch)
{
  PangoFontDescription *desc;
  PangoStretch          pango_stretch;

  desc = pango_font_description_new ();

  pango_stretch = translate_cstretch_to_pstretch (stretch);
  pango_font_description_set_stretch (desc, pango_stretch);
  pango_context_set_font_description (label->context, desc);

  pango_font_description_free (desc);
}

GLabel* g_label_new (const char *text)
{
  g_init ();
  c_log_info ("g_label_new");
  GLabel *label;

  label = c_calloc (1, sizeof (GLabel));
  label->fontmap = pango_cairo_font_map_new ();
  c_log_info ("4");
  label->context = pango_font_map_create_context (label->fontmap);
  c_log_info ("5");
  label->layout  = pango_layout_new (label->context);
  c_log_info ("6");
  label->visual  = DefaultVisual (g_display, DefaultScreen (g_display));
  c_log_info ("3");
  if (text)
    g_label_set_text (label, text);
  c_log_info ("2");
  label->widget.expose = on_label_expose;
  c_log_info ("1");
  return label;
}

