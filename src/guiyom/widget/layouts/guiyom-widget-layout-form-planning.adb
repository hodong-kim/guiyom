-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Layout.Form.Planning is
  procedure include_natural
    (item : in out Columns; role : Cell_Role;
     measured : Guiyom.Measure_Result) is
  begin
    item.present(role) := True;
    item.width(role) := Guiyom.Extent'max
      (item.width(role), measured.preferred.width);
  end include_natural;

  function resolve_columns
    (natural : Columns; available : Guiyom.Axis_Constraints;
     policy : Guiyom.Axis_Size_Policy; padding : Insets;
     spacing : Guiyom.Extent; use_policy : Boolean) return Columns
  is
    result : Columns := natural;
    remaining, requested, maximum : Guiyom.Extent;
  begin
    if result.present(Label_Cell) and then result.present(Value_Cell) then
      result.gap := spacing;
    end if;
    requested := Guiyom.Widget.saturating_add
      (Guiyom.Widget.saturating_add
        (Guiyom.Widget.saturating_add (result.width(Label_Cell), result.gap),
         result.width(Value_Cell)),
       inset_total (padding.left, padding.right));
    if available.maximum.kind = Guiyom.Finite then
      requested := available.maximum.value;
    end if;
    if use_policy then
      if policy.preferred.kind = Guiyom.Finite_Extent then
        requested := policy.preferred.value;
      end if;
      if policy.maximum.kind = Guiyom.Finite_Maximum then
        requested := Guiyom.Extent'min (requested, policy.maximum.value);
      end if;
      if policy.minimum.kind = Guiyom.Finite_Extent then
        requested := Guiyom.Extent'max (requested, policy.minimum.value);
      end if;
    end if;
    requested := Guiyom.Extent'max (requested, available.minimum);
    if available.maximum.kind = Guiyom.Finite then
      requested := Guiyom.Extent'min (requested, available.maximum.value);
    end if;
    maximum := resolve_inner_axis
      (requested, padding.left, padding.right).extent;
    remaining := maximum;
    -- Subtract before comparing: a saturated sum cannot prove that columns
    -- fit at Extent'Last.
    if result.width(Label_Cell) > remaining then
      result.stacked := True;
    else
      remaining := remaining - result.width(Label_Cell);
      if result.gap > remaining then
        result.stacked := True;
      else
        remaining := remaining - result.gap;
        result.stacked := result.width(Value_Cell) > remaining;
      end if;
    end if;
    if result.stacked then
      result.width := [others => maximum];
      result.gap := 0;
    elsif result.present(Value_Cell) then
      result.width(Value_Cell) := remaining;
    end if;
    return result;
  end resolve_columns;

  procedure include_row
    (item : in out Measure_Accumulator; row : Row_Measures;
     present : Column_Presence; column_plan : Columns;
     spacing : Guiyom.Extent)
  is
    row_min, row_pref : Guiyom.Extent := 0;
    has_cell : Boolean := False;
  begin
    for role in Cell_Role loop
      if present(role) then
        item.minimum_width(role) := Guiyom.Extent'max
          (item.minimum_width(role), row(role).minimum.width);
        if column_plan.stacked then
          if has_cell then
            row_min := Guiyom.Widget.saturating_add (row_min, spacing);
            row_pref := Guiyom.Widget.saturating_add (row_pref, spacing);
          end if;
          row_min := Guiyom.Widget.saturating_add
            (row_min, row(role).minimum.height);
          row_pref := Guiyom.Widget.saturating_add
            (row_pref, row(role).preferred.height);
        else
          row_min := Guiyom.Extent'max (row_min, row(role).minimum.height);
          row_pref := Guiyom.Extent'max (row_pref, row(role).preferred.height);
        end if;
        has_cell := True;
      end if;
    end loop;
    if has_cell then
      if item.has_row then
        item.minimum_height := Guiyom.Widget.saturating_add
          (item.minimum_height, spacing);
        item.preferred_height := Guiyom.Widget.saturating_add
          (item.preferred_height, spacing);
      end if;
      item.minimum_height := Guiyom.Widget.saturating_add
        (item.minimum_height, row_min);
      item.preferred_height := Guiyom.Widget.saturating_add
        (item.preferred_height, row_pref);
      item.has_row := True;
    end if;
  end include_row;

  function finish_measure
    (item : Measure_Accumulator; column_plan : Columns; padding : Insets)
    return Guiyom.Measure_Result
  is
    hp : constant Guiyom.Extent := inset_total (padding.left, padding.right);
    vp : constant Guiyom.Extent := inset_total (padding.top, padding.bottom);
    result : Guiyom.Measure_Result;
  begin
    if column_plan.stacked then
      result.minimum.width := Guiyom.Extent'max (item.minimum_width(Label_Cell),
        item.minimum_width(Value_Cell));
    else
      result.minimum.width := Guiyom.Widget.saturating_add
        (Guiyom.Widget.saturating_add (item.minimum_width(Label_Cell),
          column_plan.gap), item.minimum_width(Value_Cell));
    end if;
    -- Height was measured at these column allocations. Request that same
    -- width, even if a child's own policy reports a smaller preferred width.
    -- Otherwise granting this Form its preferred size could already force
    -- fresh wrapping and lose its advertised content height.
    if column_plan.stacked then
      result.preferred.width := column_plan.width(Label_Cell);
    else
      result.preferred.width := Guiyom.Widget.saturating_add
        (Guiyom.Widget.saturating_add
          (column_plan.width(Label_Cell), column_plan.gap),
         column_plan.width(Value_Cell));
    end if;
    result.minimum.width
      := Guiyom.Widget.saturating_add (result.minimum.width, hp);
    result.preferred.width
      := Guiyom.Widget.saturating_add (result.preferred.width, hp);
    result.minimum.height := Guiyom.Widget.saturating_add
      (item.minimum_height, vp);
    result.preferred.height := Guiyom.Widget.saturating_add
      (item.preferred_height, vp);
    return result;
  end finish_measure;

  function initialize
    (allocation : Guiyom.Rect; padding : Insets) return Arrangement_Cursor is
  begin
    return
      (x => resolve_inner_axis
         (Guiyom.Extent(allocation.width), padding.left, padding.right),
       y => resolve_inner_axis
         (Guiyom.Extent(allocation.height), padding.top, padding.bottom),
       used => 0, has_row => False);
  end initialize;

  procedure begin_row
    (item : in out Arrangement_Cursor; spacing : Guiyom.Extent) is
  begin
    if item.has_row then advance (item, spacing); end if;
  end begin_row;
  procedure end_row (item : in out Arrangement_Cursor) is
  begin
    item.has_row := True;
  end end_row;
  procedure advance
    (item : in out Arrangement_Cursor; amount : Guiyom.Extent) is
  begin
    item.used := item.used +
      Guiyom.Extent'min (amount, item.y.extent - item.used);
  end advance;
  function cell_rectangle
    (item : Arrangement_Cursor; column_plan : Columns;
     role : Cell_Role; row_height : Guiyom.Extent) return Guiyom.Rect
  is
    dx : constant Guiyom.Extent :=
      (if role = Value_Cell and then not column_plan.stacked
       then column_plan.width(Label_Cell) + column_plan.gap else 0);
  begin
    return
      (x => Guiyom.Coord(item.x.offset + dx),
       y => Guiyom.Coord(item.y.offset + item.used),
       width => Guiyom.Coord(column_plan.width(role)),
       height => Guiyom.Coord(Guiyom.Extent'min
         (row_height, item.y.extent - item.used)));
  end cell_rectangle;

  function arrange_row
    (item : in out Arrangement_Cursor; row : Row_Measures;
     present : Column_Presence; column_plan : Columns;
     spacing : Guiyom.Extent) return Cell_Rectangles
  is
    result : Cell_Rectangles := [others =>
      (x => 0, y => 0, width => 0, height => 0)];
  begin
    if present(Label_Cell) or else present(Value_Cell) then
      begin_row (item, spacing);
      if column_plan.stacked then
        if present(Label_Cell) then
          result(Label_Cell) := cell_rectangle
            (item, column_plan, Label_Cell, row(Label_Cell).preferred.height);
          advance (item, row(Label_Cell).preferred.height);
          if present(Value_Cell) then advance (item, spacing); end if;
        end if;
        if present(Value_Cell) then
          result(Value_Cell) := cell_rectangle
            (item, column_plan, Value_Cell, row(Value_Cell).preferred.height);
          advance (item, row(Value_Cell).preferred.height);
        end if;
      else
        declare
          height : Guiyom.Extent := 0;
        begin
          for role in Cell_Role loop
            if present(role) then
              height := Guiyom.Extent'max (height, row(role).preferred.height);
            end if;
          end loop;
          for role in Cell_Role loop
            if present(role) then
              result(role) := cell_rectangle (item, column_plan, role, height);
            end if;
          end loop;
          advance (item, height);
        end;
      end if;
      end_row (item);
    end if;
    return result;
  end arrange_row;
end Guiyom.Widget.Layout.Form.Planning;
