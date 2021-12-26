/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * clair-gui.h
 * Copyright (C) 2021 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */

#ifndef __CLAIR_GUI_H__
#define __CLAIR_GUI_H__

#include "c-widget.h"
#include "c-window.h"
#include "c-label.h"

void c_gui_init ();
void c_gui_fini ();
void c_gui_loop ();

#endif /* __CLAIR_GUI_H__ */
