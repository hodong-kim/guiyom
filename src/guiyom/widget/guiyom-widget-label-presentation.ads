-- ============================================================================
-- guiyom-widget-label-presentation.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Toolkit-internal projection for Labels exclusively owned by a control.
-- Excluded from the supported Ada SDK. Does not schedule layout or painting.
with Interfaces;
package Guiyom.Widget.Label.Presentation is
  -- One-time true-only opt-in while the live Label is still outside a Window.
  procedure configure_numeric_evidence (self : in out Object'Class);
  -- Caller holds exact LCBS and has proved the current measured row/theme/
  -- scales. This observes the exact owned Layout; never computes or dispatches.
  -- Missing/dirty evidence is -1; invalid/quarantined ownership remains an error.
  procedure query_numeric_bound_locked
    (self : Object; bound : out Guiyom.Coord;
     paragraph_extents : out Guiyom.Text_Layout.Extents;
     alignment : out Guiyom.Widget.Label.Horizontal_Alignment);

  -- Caller holds the live Label's exact LCBS and current ownership. This
  -- value qualifies only geometry reuse, never paragraph/resource freshness.
  -- Invalid/retired/quarantined ownership is rejected by the existing guards.
  -- Raw Last is always returned unchanged and remains cache-ineligible.
  function measurement_revision_locked (self : Object)
    return Interfaces.Unsigned_64;
  procedure set_owned_text_color
    (self : in out Object; color : Guiyom.Color_RGBA);
end Guiyom.Widget.Label.Presentation;
