/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-button.h
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __G_BUTTON_H__
#define __G_BUTTON_H__

#include "c-macros.h"
#include "g-widget.h"
#include "g-graphics.h"

C_BEGIN_DECLS

typedef struct _GButton  GButton;
struct _GButton
{
  GWidget   widget;
  char*     text;
  GSurface* surface;
};

GButton* g_button_new  (const char* text);
void     g_button_free (GButton* button);

C_END_DECLS

#endif /* __G_BUTTON_H__ */
