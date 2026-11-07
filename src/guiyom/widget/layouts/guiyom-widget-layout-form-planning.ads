-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private package Guiyom.Widget.Layout.Form.Planning is
  -- Owned scalar inputs only. No widget, provider, or virtual calls.
  type Column_Extents is array (Cell_Role) of Guiyom.Extent;
  type Column_Presence is array (Cell_Role) of Boolean;
  type Columns is record
    width : Column_Extents := [others => 0];
    present : Column_Presence := [others => False];
    gap : Guiyom.Extent := 0;
    stacked : Boolean := False;
  end record;
  type Row_Measures is array (Cell_Role) of Guiyom.Measure_Result;
  type Cell_Rectangles is array (Cell_Role) of Guiyom.Rect;

  procedure include_natural
    (item : in out Columns; role : Cell_Role;
     measured : Guiyom.Measure_Result);
  function resolve_columns
    (natural : Columns; available : Guiyom.Axis_Constraints;
     policy : Guiyom.Axis_Size_Policy; padding : Insets;
     spacing : Guiyom.Extent; use_policy : Boolean) return Columns;

  type Measure_Accumulator is private;
  procedure include_row
    (item : in out Measure_Accumulator; row : Row_Measures;
     present : Column_Presence; column_plan : Columns;
     spacing : Guiyom.Extent);
  function finish_measure
    (item : Measure_Accumulator; column_plan : Columns; padding : Insets)
    return Guiyom.Measure_Result;

  type Arrangement_Cursor is private;
  function initialize
    (allocation : Guiyom.Rect; padding : Insets) return Arrangement_Cursor;
  procedure begin_row
    (item : in out Arrangement_Cursor; spacing : Guiyom.Extent);
  procedure end_row (item : in out Arrangement_Cursor);
  procedure advance
    (item : in out Arrangement_Cursor; amount : Guiyom.Extent);
  function cell_rectangle
    (item : Arrangement_Cursor; column_plan : Columns;
     role : Cell_Role; row_height : Guiyom.Extent) return Guiyom.Rect;
  function arrange_row
    (item : in out Arrangement_Cursor; row : Row_Measures;
     present : Column_Presence; column_plan : Columns;
     spacing : Guiyom.Extent) return Cell_Rectangles;
private
  type Measure_Accumulator is record
    minimum_width : Column_Extents := [others => 0];
    minimum_height : Guiyom.Extent := 0;
    preferred_height : Guiyom.Extent := 0;
    has_row : Boolean := False;
  end record;
  type Arrangement_Cursor is record
    x, y : Inner_Axis;
    used : Guiyom.Extent := 0;
    has_row : Boolean := False;
  end record;
end Guiyom.Widget.Layout.Form.Planning;
