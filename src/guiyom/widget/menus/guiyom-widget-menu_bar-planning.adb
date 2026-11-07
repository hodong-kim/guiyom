-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Menu_Bar.Planning is
  function resolve
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set;
     border : Guiyom.Widget.Border_Policy) return Parameters
  is
  begin
    return (border_width => Guiyom.Widget.to_physical_extent
      (Guiyom.Widget.resolve_border_width
        (border, Guiyom.Extent'min
          (definition.metrics.control_border_width, 1)),
       scales.display_scale));
  end resolve;

  function row_constraints
    (parameters : Planning.Parameters;
     constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints
  is
    inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (parameters.border_width, 2);
  begin
    return Guiyom.Widget.loose_constraints (constraints, inset, inset);
  end row_constraints;

  function measure
    (parameters : Planning.Parameters;
     constraints : Guiyom.Measure_Constraints;
     child : Guiyom.Measure_Result) return Guiyom.Measure_Result
  is
    inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (parameters.border_width, 2);
    minimum : constant Guiyom.Size :=
      (width => Guiyom.Widget.saturating_add
         (child.minimum.width, inset),
       height => Guiyom.Widget.saturating_add
         (child.minimum.height, inset));
    preferred : Guiyom.Size :=
      (width => Guiyom.Widget.saturating_add
         (child.preferred.width, inset),
       height => Guiyom.Widget.saturating_add
         (child.preferred.height, inset));
  begin
    preferred.width := Guiyom.Widget.maximum_or
      (constraints.horizontal, preferred.width);
    preferred.width := Guiyom.Extent'max
      (minimum.width, preferred.width);
    preferred.height := Guiyom.Extent'max
      (minimum.height, preferred.height);
    return (minimum => minimum, preferred => preferred);
  end measure;

  function row_rectangle
    (parameters : Planning.Parameters;
     allocation : Guiyom.Rect;
     child : Guiyom.Measure_Result) return Guiyom.Rect
  is
    border_width : constant Guiyom.Extent := parameters.border_width;
    border_inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (border_width, 2);
    allocated_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.width);
    allocated_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.height);
    inner_x : constant Guiyom.Extent :=
      Guiyom.Extent'min (border_width, allocated_width);
    inner_y : constant Guiyom.Extent :=
      Guiyom.Extent'min (border_width, allocated_height);
    inner_width : constant Guiyom.Extent := allocated_width -
      Guiyom.Extent'min (border_inset, allocated_width);
    inner_height : constant Guiyom.Extent := allocated_height -
      Guiyom.Extent'min (border_inset, allocated_height);
    row_height : constant Guiyom.Extent := Guiyom.Extent'min
      (child.preferred.height, inner_height);
  begin
    return
      (x => Guiyom.Coord(inner_x), y => Guiyom.Coord(inner_y),
       width => Guiyom.Coord(inner_width), height => Guiyom.Coord(row_height));
  end row_rectangle;
end Guiyom.Widget.Menu_Bar.Planning;
