-- ============================================================================
-- guiyom-widget-frame.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Frame is

  function create (full_bounds_child : Boolean := False) return Frame_Access is
    result : constant Frame_Access := new Object;
  begin
    result.full_bounds_child := full_bounds_child;
    return result;
  end create;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access)
  is
    pragma unreferenced (child);
  begin
    if not self.children.is_empty then
      raise Program_Error with "Guiyom.Frame: only one child is permitted";
    end if;
  end validate_child_attachment_locked;

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced (self, child);
  begin
    -- Recheck after staging: another attachment may have won the boundary
    -- since preflight. The base operation rolls back this uncommitted append.
    if index /= 1 then
      raise Program_Error with "Guiyom.Frame: only one child is permitted";
    end if;
  end on_child_attached_locked;

  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     policy : Guiyom.Widget.Border_Policy;
     full_bounds_child : Boolean) return Layout_Parameters
  is
    border : constant Guiyom.Extent :=
      (if full_bounds_child then 0 else Guiyom.Widget.resolve_border_width
         (policy, definition.metrics.control_border_width));
  begin
    return (border => border,
            inset => Guiyom.Widget.saturating_multiply (border, 2));
  end resolve_layout_parameters;

  function intrinsic_measurement
    (parameters : Layout_Parameters;
     child_result : Guiyom.Measure_Result) return Guiyom.Measure_Result
  is
    result : Guiyom.Measure_Result := child_result;
  begin
    result.minimum.width := Guiyom.Widget.saturating_add
      (result.minimum.width, parameters.inset);
    result.minimum.height := Guiyom.Widget.saturating_add
      (result.minimum.height, parameters.inset);
    result.preferred.width := Guiyom.Widget.saturating_add
      (result.preferred.width, parameters.inset);
    result.preferred.height := Guiyom.Widget.saturating_add
      (result.preferred.height, parameters.inset);
    return result;
  end intrinsic_measurement;

  function child_allocation
    (parameters : Layout_Parameters;
     allocation : Guiyom.Rect) return Guiyom.Rect
  is
    left : constant Guiyom.Extent :=
      Guiyom.Extent'min (parameters.border, allocation.width);
    top : constant Guiyom.Extent :=
      Guiyom.Extent'min (parameters.border, allocation.height);
    right : constant Guiyom.Extent :=
      Guiyom.Extent'min (parameters.border, allocation.width - left);
    bottom : constant Guiyom.Extent :=
      Guiyom.Extent'min (parameters.border, allocation.height - top);
  begin
    return (x => left, y => top,
            width => allocation.width - left - right,
            height => allocation.height - top - bottom);
  end child_allocation;

  overriding function on_measure
    (self : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    parameters : constant Layout_Parameters := resolve_layout_parameters
      (self.get_theme, self.border_policy, self.full_bounds_child);
    result : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
  begin
    -- Legacy layout can replace committed scalars without input revisions.
    self.prepared_cache_valid := False;
    for child of self.children loop
      if child.is_visible then
        child.measure (Guiyom.Widget.loose_constraints
          (constraints, parameters.inset, parameters.inset));
        result := child.get_measure_result;
      end if;
    end loop;
    return intrinsic_measurement (parameters, result);
  end on_measure;

  overriding procedure on_arrange
    (self : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    parameters : constant Layout_Parameters := resolve_layout_parameters
      (self.get_theme, self.border_policy, self.full_bounds_child);
    inner_rect : constant Guiyom.Rect :=
      child_allocation (parameters, allocated_rect);
  begin
    -- Legacy layout can replace committed scalars without input revisions.
    self.prepared_cache_valid := False;
    for child of self.children loop
      if child.is_visible then
        child.arrange (inner_rect);
      end if;
    end loop;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    border : constant Guiyom.Extent := Guiyom.Widget.resolve_border_width
      (self.border_policy, definition.metrics.control_border_width);
    paint_after_children : constant Boolean := self.full_bounds_child;
    paint_border : constant Boolean :=
      Guiyom.Widget.border_paint_width (self.border_policy, border) > 0
      and then self.width > 0 and then self.height > 0;
    decoration : Guiyom.Render_Commands.Command;
  begin
    -- Capture the scalar decoration before virtual child drawing. No receiver
    -- state is read after it returns, even when the contour paints last.
    if paint_border then
      decoration :=
           (action => Guiyom.Render_Commands.Inset_Round_Rect,
            rrx => 0, rry => 0, rrw => self.width, rrh => self.height,
            rr_radius => Guiyom.Coord(Guiyom.Extent'min
              (definition.metrics.control_corner_radius,
               Guiyom.Extent'min
                 (Guiyom.Widget.to_extent (self.width),
                  Guiyom.Widget.to_extent (self.height)) / 2)),
            rr_fill_color => Guiyom.COLOR_TRANSPARENT,
            rr_border_width => Guiyom.Coord(border),
            rr_border_color => Guiyom.Widget.resolve_border_color
              (self.border_policy, definition.palette.border));
    end if;
    if paint_border and then not paint_after_children then
      batch.commands.append (decoration);
    end if;
    -- Decoration is not a viewport; ordinary child paint overflow survives.
    self.draw_visible_children (batch);
    if paint_border and then paint_after_children then
      batch.commands.append (decoration);
    end if;
  end on_draw;

end Guiyom.Widget.Frame;
