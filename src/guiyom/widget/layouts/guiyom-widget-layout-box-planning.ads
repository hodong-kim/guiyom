-- ============================================================================
-- guiyom-widget-layout-box-planning.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Repository-internal shared scalar solver; excluded from the Ada SDK.
package Guiyom.Widget.Layout.Box.Planning is

  -- Owned scalar inputs only: no Widget callbacks or provider access.
  type Parameters is record
    orientation : Orientation_Kind := Horizontal;
    padding     : Insets := ZERO_INSETS;
    spacing     : Guiyom.Extent := 0;
  end record;

  type Child_Input is record
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    grow        : Natural := 0;
    visible     : Boolean := False;
  end record;
  type Child_Inputs is array (Positive range <>) of Child_Input;
  type Rectangles is array (Positive range <>) of Guiyom.Rect;

  -- Caller owns the Box LCBS; orientation is supplied by an exact type owner.
  function capture_parameters_locked
    (self : Object; orientation : Orientation_Kind) return Parameters;
  function capture_grow_locked
    (self : Object; index : Positive) return Natural;

  function child_constraints
    (parameters : Planning.Parameters;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Constraints;
  function measure
    (parameters : Planning.Parameters; inputs : Child_Inputs)
  return Guiyom.Measure_Result;
  function arrange
    (parameters : Planning.Parameters; inputs : Child_Inputs;
     allocation : Guiyom.Rect) return Rectangles;

  type Measurement_State is private;
  procedure include_measurement
    (state : in out Measurement_State; input : Child_Input);
  function finish_measurement
    (state : Measurement_State; parameters : Planning.Parameters)
  return Guiyom.Measure_Result;

  -- Legacy Arrange consumes the same cursor one child at a time. Advance is
  -- deliberately after the callback, preserving partial-publication timing.
  type Allocation_State is private;
  function empty_allocation
    (parameters : Planning.Parameters; allocation : Guiyom.Rect)
  return Allocation_State;
  procedure include_allocation
    (state : in out Allocation_State; input : Child_Input);
  procedure finish_allocation (state : in out Allocation_State);
  function start
    (parameters : Planning.Parameters; inputs : Child_Inputs;
     allocation : Guiyom.Rect) return Allocation_State;
  function next_rectangle
    (state : in out Allocation_State; input : Child_Input) return Guiyom.Rect;
  procedure advance (state : in out Allocation_State);

private
  type Measurement_State is record
    sum_min_w     : Guiyom.Extent := 0;
    sum_min_h     : Guiyom.Extent := 0;
    sum_pref_w    : Guiyom.Extent := 0;
    sum_pref_h    : Guiyom.Extent := 0;
    max_min_w     : Guiyom.Extent := 0;
    max_min_h     : Guiyom.Extent := 0;
    max_pref_w    : Guiyom.Extent := 0;
    max_pref_h    : Guiyom.Extent := 0;
    visible_count : Natural := 0;
  end record;
  type Allocation_Mode is
    (Positive_Surplus, Between_Minimum_And_Preferred, Forced_Compression);
  type Allocation_State is record
    orientation     : Orientation_Kind := Horizontal;
    spacing         : Guiyom.Extent := 0;
    horizontal_axis : Inner_Axis;
    vertical_axis   : Inner_Axis;
    sum_min         : Wide_Unsigned := ZERO_WIDE;
    sum_preferred   : Wide_Unsigned := ZERO_WIDE;
    total_reducible : Wide_Unsigned := ZERO_WIDE;
    total_grow      : Wide_Unsigned := ZERO_WIDE;
    visible_count   : Natural := 0;
    mode            : Allocation_Mode := Positive_Surplus;
    distributable   : Guiyom.Extent := 0;
    prefix          : Wide_Unsigned := ZERO_WIDE;
    previous_total  : Guiyom.Extent := 0;
    cursor          : Guiyom.Extent := 0;
    arranged_count  : Natural := 0;
    child_main      : Guiyom.Extent := 0;
  end record;
end Guiyom.Widget.Layout.Box.Planning;
