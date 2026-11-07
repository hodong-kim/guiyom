-- ============================================================================
-- guiyom-widget-expander-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Label;

package Guiyom.Widget.Expander.Tester is

  procedure capture_children_for_test
    (self          : in out Object'class;
     header_height : out Guiyom.Coord;
     title_label   : out Guiyom.Widget.Label.Label_Access;
     content       : out Guiyom.Widget.Widget_Access);

  procedure set_animation_elapsed_for_test
    (self    : in out Object'class;
     elapsed : Duration);

  procedure capture_animation_for_test
    (self   : in out Object'class;
     active : out Boolean;
     value  : out Natural);

  function animation_origin_for_test
    (self : in out Object'class) return Natural;

end Guiyom.Widget.Expander.Tester;
