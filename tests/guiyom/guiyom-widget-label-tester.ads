-- ============================================================================
-- guiyom-widget-label-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Interfaces;
with Guiyom.Theme;

package Guiyom.Widget.Label.Tester is

  procedure capture_theme_cache_for_test
    (self     : in out Object;
     valid    : out Boolean;
     revision : out Guiyom.Theme.Revision);

  procedure capture_layout_state_for_test
    (self          : in out Object;
     text_color    : out Guiyom.Color_RGBA;
     font          : out Guiyom.Fonts.Description;
     layout_ready  : out Boolean);

  procedure capture_presentation_state_for_test
    (self           : in out Object;
     request        : out Guiyom.Fonts.Size_Request;
     weight_present : out Boolean;
     weight          : out Guiyom.Fonts.Weight;
     alignment       : out Horizontal_Alignment);

  procedure capture_text_presentation_state_for_test
    (self          : in out Object;
     color_present : out Boolean;
     color         : out Guiyom.Color_RGBA;
     underline     : out Boolean);

  procedure capture_layout_underline_for_test
    (self         : in out Object;
     underline    : out Boolean;
     layout_ready : out Boolean);

  function layout_width_for_test (self : in out Object) return Guiyom.Coord;

  function layout_factory_for_test (self : in out Object)
  return Guiyom.Text_Layout_Factory.Factory_Access;

  -- Publishes correlated fixture state under one exact root boundary.
  -- This is not an atomic transaction exposed by the public setters.
  procedure set_correlated_size_theme_for_test
    (self    : in out Object;
     root    : Guiyom.Widget.Widget_Access;
     theme   : Guiyom.Theme.Definition;
     request : Guiyom.Fonts.Size_Request);

  -- Only the reference fixture's predestructive failures may be settled.
  procedure settle_reference_cleanup_failure_for_test
    (self : in out Object);

  -- The local partial-create fixture supplies its exact proven-live candidate.
  -- This settles only that matched pending slot, never active ownership.
  procedure settle_known_pending_cleanup_for_test
    (self              : in out Object;
     factory           : Guiyom.Text_Layout_Factory.Factory_Access;
     known_live_layout : Guiyom.Text_Layout.Layout_Access);

  procedure capture_measurement_revision_for_test
    (self : in out Object; raw, measurement : out Interfaces.Unsigned_64);

end Guiyom.Widget.Label.Tester;
