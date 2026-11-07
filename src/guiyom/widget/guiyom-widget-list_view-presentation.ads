-- ============================================================================
-- guiyom-widget-list_view-presentation.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Theme;
-- Toolkit-internal read-only presentation of an actual containing List.
package Guiyom.Widget.List_View.Presentation is
  function item_colors
    (self : in out Object'class; index : Positive)
  return Guiyom.Theme.Item_Colors;
end Guiyom.Widget.List_View.Presentation;
