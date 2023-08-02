/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * guiyom.h
 * Copyright (C) 2021-2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __GUIYOM_H__
#define __GUIYOM_H__

#include "c-hash-map.h"

extern Display*  g_display;
extern CHashMap* g_windows;

void g_init ();
void g_fini ();

#endif /* __GUIYOM_H__ */
