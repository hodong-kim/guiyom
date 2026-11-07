-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Scalar incremental Flow planning; no Widget or Provider ownership.
package body Guiyom.Widget.Layout.Flow.Planning is

  procedure finish_row
    (state   : in out Pack_State;
     spacing : Guiyom.Extent)
  is
  begin
    if state.row_items = 0 then
      return;
    end if;

    state.max_width := Guiyom.Extent'max (state.max_width, state.row_width);
    if state.has_row then
      state.total_height := Guiyom.Widget.saturating_add
        (state.total_height, spacing);
    end if;
    state.total_height := Guiyom.Widget.saturating_add
      (state.total_height, state.row_height);
    state.has_row := True;
    state.row_width  := 0;
    state.row_height := 0;
    state.row_items  := 0;
  end finish_row;

  procedure add_to_pack
    (state      : in out Pack_State;
     size       : Guiyom.Size;
     spacing    : Guiyom.Extent;
     width_limit : Guiyom.Extent_Limit)
  is
    child_width : Guiyom.Extent := size.width;
    candidate   : Guiyom.Extent;
    wrap        : Boolean := False;
  begin
    if width_limit.kind = Guiyom.Finite then
      child_width := Guiyom.Extent'min (child_width, width_limit.value);
      if state.row_items > 0 then
        candidate := Guiyom.Widget.saturating_add
          (Guiyom.Widget.saturating_add (state.row_width, spacing),
           child_width);
        wrap := width_limit.value = 0 or else candidate > width_limit.value;
      end if;
    end if;

    if wrap then
      finish_row (state, spacing);
    end if;

    if state.row_items = 0 then
      state.row_width := child_width;
    else
      state.row_width := Guiyom.Widget.saturating_add
        (Guiyom.Widget.saturating_add (state.row_width, spacing), child_width);
    end if;
    state.row_height := Guiyom.Extent'max (state.row_height, size.height);

    if state.row_items = Natural'last then
      raise Constraint_Error with "Guiyom.Flow: row child count overflow";
    end if;
    state.row_items := state.row_items + 1;
  end add_to_pack;

  procedure next_rectangle
    (state : in out Allocation_State;
     preferred : Guiyom.Size;
     horizontal_offset, horizontal_extent : Guiyom.Extent;
     vertical_offset, vertical_extent : Guiyom.Extent;
     spacing : Guiyom.Extent;
     step : out Allocation_Step;
     rectangle : out Guiyom.Rect)
  is
    child_width : constant Guiyom.Extent :=
      Guiyom.Extent'min (preferred.width, horizontal_extent);
    candidate : Guiyom.Extent := child_width;
    wrap : Boolean := False;
  begin
    if state.row_items > 0 then
      candidate := Guiyom.Widget.saturating_add
        (Guiyom.Widget.saturating_add (state.row_width, spacing), child_width);
      wrap := horizontal_extent = 0 or else
        candidate > horizontal_extent;
    end if;
    if wrap then
      state.y_offset := Guiyom.Widget.saturating_add
        (state.y_offset, state.row_height);
      state.y_offset := Guiyom.Widget.saturating_add (state.y_offset, spacing);
      state.row_width := 0;
      state.row_height := 0;
      state.row_items := 0;
    end if;
    declare
      x_offset : constant Guiyom.Extent :=
        (if state.row_items = 0 then 0
         else Guiyom.Widget.saturating_add (state.row_width, spacing));
      remaining_height : constant Guiyom.Extent :=
        (if state.y_offset >= vertical_extent then 0
         else vertical_extent - state.y_offset);
      child_height : constant Guiyom.Extent :=
        Guiyom.Extent'min (preferred.height, remaining_height);
    begin
      rectangle :=
        (x => Guiyom.Coord
           (Guiyom.Widget.saturating_add (horizontal_offset, x_offset)),
         y => Guiyom.Coord
           (Guiyom.Widget.saturating_add (vertical_offset, state.y_offset)),
         width => Guiyom.Coord(child_width),
         height => Guiyom.Coord(child_height));
      step := (x_offset, child_width, child_height);
    end;
  end next_rectangle;

  procedure advance_allocation
    (state : in out Allocation_State; step : Allocation_Step)
  is
  begin
    state.row_width := Guiyom.Widget.saturating_add
      (step.x_offset, step.child_width);
    state.row_height := Guiyom.Extent'max (state.row_height, step.child_height);
    if state.row_items = Natural'last then
      raise Constraint_Error with "Guiyom.Flow: row child count overflow";
    end if;
    state.row_items := state.row_items + 1;
  end advance_allocation;

end Guiyom.Widget.Layout.Flow.Planning;
