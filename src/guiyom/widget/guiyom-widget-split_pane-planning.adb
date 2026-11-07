-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Layout.Proportional;

package body Guiyom.Widget.Split_Pane.Planning is
  type Axis_Span is record
    offset : Guiyom.Extent := 0;
    extent : Guiyom.Extent := 0;
  end record;

  function centered_hit_span
    (center, total, requested : Guiyom.Extent) return Axis_Span
  is
    extent : constant Guiyom.Extent := Guiyom.Extent'min (requested, total);
    before : constant Guiyom.Extent := extent / 2;
    after  : constant Guiyom.Extent := extent - before;
    offset : Guiyom.Extent := 0;
  begin
    if extent = 0 then
      return (0, 0);
    elsif center <= before then
      offset := 0;
    elsif center >= total - after then
      offset := total - extent;
    else
      offset := center - before;
    end if;
    return (offset, extent);
  end centered_hit_span;

  function effective_split
    (preferred, minimum, maximum : Guiyom.Extent) return Guiyom.Extent
  is
  begin
    return Guiyom.Extent'max
      (minimum, Guiyom.Extent'min (preferred, maximum));
  end effective_split;

  function measure_two
    (orientation : Orientation_Kind;
     preferred_split, divider : Guiyom.Extent;
     leading, trailing : Guiyom.Measure_Result) return Guiyom.Measure_Result
  is
    leading_min : constant Guiyom.Extent :=
      (if orientation = Horizontal then leading.minimum.width
       else leading.minimum.height);
    trailing_min : constant Guiyom.Extent :=
      (if orientation = Horizontal then trailing.minimum.width
       else trailing.minimum.height);
    trailing_preferred : constant Guiyom.Extent :=
      (if orientation = Horizontal then trailing.preferred.width
       else trailing.preferred.height);
    main_min : constant Guiyom.Extent := Guiyom.Widget.saturating_add
      (Guiyom.Widget.saturating_add (leading_min, divider), trailing_min);
    requested_leading : constant Guiyom.Extent :=
      Guiyom.Extent'max (preferred_split, leading_min);
    requested_main_preferred : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_add
        (Guiyom.Widget.saturating_add (requested_leading, divider),
         trailing_preferred);
    main_preferred : constant Guiyom.Extent :=
      Guiyom.Extent'max (main_min, requested_main_preferred);
    cross_min : constant Guiyom.Extent :=
      (if orientation = Horizontal
       then Guiyom.Extent'max (leading.minimum.height, trailing.minimum.height)
       else Guiyom.Extent'max (leading.minimum.width, trailing.minimum.width));
    cross_preferred : constant Guiyom.Extent :=
      (if orientation = Horizontal
       then Guiyom.Extent'max (leading.preferred.height, trailing.preferred.height)
       else Guiyom.Extent'max (leading.preferred.width, trailing.preferred.width));
  begin
    if orientation = Horizontal then
      return
        (minimum   => (width => main_min, height => cross_min),
         preferred => (width => main_preferred, height => cross_preferred));
    end if;
    return
      (minimum   => (width => cross_min, height => main_min),
       preferred => (width => cross_preferred, height => main_preferred));
  end measure_two;

  function arrange_two
    (orientation : Orientation_Kind;
     preferred_split : Guiyom.Extent;
     scales : Guiyom.Scale_Set;
     allocation : Guiyom.Rect;
     leading, trailing : Guiyom.Measure_Result) return Allocation_Result
  is
    result : Allocation_Result;
    main_extent : constant Guiyom.Extent := Guiyom.Widget.to_extent
      (if orientation = Horizontal then allocation.width else allocation.height);
    cross_extent : constant Guiyom.Extent := Guiyom.Widget.to_extent
      (if orientation = Horizontal then allocation.height else allocation.width);
    requested_divider : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (DIVIDER_EXTENT, scales.display_scale);
    requested_hit : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (DIVIDER_HIT_EXTENT, scales.display_scale);
    divider : constant Guiyom.Extent :=
      Guiyom.Extent'min (requested_divider, main_extent);
    available : constant Guiyom.Extent := main_extent - divider;
    leading_min : constant Guiyom.Extent :=
      (if orientation = Horizontal then leading.minimum.width
       else leading.minimum.height);
    trailing_min : constant Guiyom.Extent :=
      (if orientation = Horizontal then trailing.minimum.width
       else trailing.minimum.height);
    trailing_extent : Guiyom.Extent;
  begin
    if leading_min <= available and then
      trailing_min <= available - leading_min
    then
      result.minimum := leading_min;
      result.maximum := available - trailing_min;
      result.actual :=
        effective_split (preferred_split, result.minimum, result.maximum);
    else
      result.actual := Guiyom.Widget.Layout.Proportional.two_part_floor
        (available, leading_min, trailing_min);
      result.minimum := result.actual;
      result.maximum := result.actual;
    end if;
    trailing_extent := available - result.actual;
    if orientation = Horizontal then
      result.divider :=
        (x => Guiyom.Coord(result.actual), y => 0,
         width => Guiyom.Coord(divider), height => Guiyom.Coord(cross_extent));
      result.leading :=
        (x => 0, y => 0, width => Guiyom.Coord(result.actual),
         height => Guiyom.Coord(cross_extent));
      result.trailing :=
        (x => Guiyom.Coord(result.actual + divider), y => 0,
         width => Guiyom.Coord(trailing_extent),
         height => Guiyom.Coord(cross_extent));
    else
      result.divider :=
        (x => 0, y => Guiyom.Coord(result.actual),
         width => Guiyom.Coord(cross_extent), height => Guiyom.Coord(divider));
      result.leading :=
        (x => 0, y => 0, width => Guiyom.Coord(cross_extent),
         height => Guiyom.Coord(result.actual));
      result.trailing :=
        (x => 0, y => Guiyom.Coord(result.actual + divider),
         width => Guiyom.Coord(cross_extent),
         height => Guiyom.Coord(trailing_extent));
    end if;
    result.active := divider > 0 and then cross_extent > 0;
    if result.active then
      declare
        center : constant Guiyom.Extent := result.actual + divider / 2;
        hit : constant Axis_Span :=
          centered_hit_span (center, main_extent, requested_hit);
      begin
        if orientation = Horizontal then
          result.hit :=
            (x => Guiyom.Coord(hit.offset), y => 0,
             width => Guiyom.Coord(hit.extent),
             height => Guiyom.Coord(cross_extent));
        else
          result.hit :=
            (x => 0, y => Guiyom.Coord(hit.offset),
             width => Guiyom.Coord(cross_extent),
             height => Guiyom.Coord(hit.extent));
        end if;
      end;
    end if;
    return result;
  end arrange_two;
end Guiyom.Widget.Split_Pane.Planning;
