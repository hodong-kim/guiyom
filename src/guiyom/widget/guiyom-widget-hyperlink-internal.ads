-- ============================================================================
-- guiyom-widget-hyperlink-internal.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package Guiyom.Widget.Hyperlink.Internal is

  -- Implementation-only constructor seam for toolkit-owned derived Hyperlinks.
  -- It establishes exactly the same passive Label/focus composition as create.
  procedure initialize
    (self : in out Guiyom.Widget.Hyperlink.Object'class;
     text : String);

end Guiyom.Widget.Hyperlink.Internal;
