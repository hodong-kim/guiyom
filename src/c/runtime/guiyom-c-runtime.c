/*****************************************************************************
 * guiyom-c-runtime.c
 * Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * STRICTLY CONFIDENTIAL & PROPRIETARY
 *****************************************************************************/
#include "../../../include/guiyom.h"

void guiyominit (void);
void guiyomfinal (void);

void
guiyom_init (void)
{
  guiyominit ();
}

void
guiyom_finalize (void)
{
  guiyomfinal ();
}
