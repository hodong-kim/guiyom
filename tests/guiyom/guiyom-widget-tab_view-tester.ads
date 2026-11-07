-- ============================================================================
-- guiyom-widget-tab_view-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;

package Guiyom.Widget.Tab_View.Tester is

  -- Passive existing-state observations; no ownership or publication authority.
  type Header_State is record
    layout : Guiyom.Text_Layout.Layout_Access;
    factory : Guiyom.Text_Layout_Factory.Factory_Access;
    failed : Boolean;
    width, height : Guiyom.Extent;
  end record;
  type Strip_State is record
    height, content_width, viewport_width, offset : Guiyom.Extent;
    first_index : Natural;
    first_start : Guiyom.Extent;
    selected, hovered, pressed : Natural;
  end record;
  procedure capture_header_state_for_test
    (self : in out Object'class; index : Positive; state : out Header_State);
  procedure capture_strip_state_for_test
    (self : in out Object'class; state : out Strip_State);


  -- Pure forwarding probes: no Widget, Provider or test-owned layout state.
  function header_size_for_test
    (extents : Guiyom.Text_Layout.Extents;
     pad_x, pad_y, minimum : Guiyom.Extent) return Guiyom.Size;
  function selected_page_constraints_for_test
    (constraints : Guiyom.Measure_Constraints;
     header_height : Guiyom.Extent) return Guiyom.Measure_Constraints;
  function compose_measurement_for_test
    (selected_header_width, header_height : Guiyom.Extent;
     selected_page : Guiyom.Measure_Result) return Guiyom.Measure_Result;
  function selected_page_allocation_for_test
    (allocation : Guiyom.Rect;
     header_height : Guiyom.Extent) return Guiyom.Rect;

  procedure capture_header_owner_for_test
    (self       : in out Object'class;
     index      : Positive;
     present    : out Boolean;
     failed     : out Boolean;
     factory    : out Guiyom.Text_Layout_Factory.Factory_Access);

  function admission_clear_for_test (self : in out Object'class) return Boolean;

  -- Only one proven reference predestructive or consumed-null fault settles.
  procedure settle_reference_header_failure_for_test
    (self  : in out Object'class;
     index : Positive);

  function create_boundary_failure_probe return Guiyom.Widget.Widget_Access;
  procedure fail_next_boundary_invalidation_for_test
    (self : in out Guiyom.Widget.Object'class);

end Guiyom.Widget.Tab_View.Tester;
