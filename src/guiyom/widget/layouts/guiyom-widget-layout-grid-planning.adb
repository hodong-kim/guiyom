-- ============================================================================
-- guiyom-widget-layout-grid-planning.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Layout.Grid.Planning is

  use type U64;

  function capture_weights_locked
    (self : Object; max_index : Positive; is_row : Boolean)
     return Track_Weights
  is
  begin
    if max_index > MAX_TRACKS_PER_AXIS then
      raise Constraint_Error with
        "Guiyom.Grid: track index exceeds MAX_TRACKS_PER_AXIS";
    end if;
    return result : Track_Weights (1 .. max_index) do
      for index in result'Range loop
        result(index) :=
          (if is_row then
             (if index <= Natural(self.row_defs.length)
              then self.row_defs.element(index).weight else 1)
           else
             (if index <= Natural(self.col_defs.length)
              then self.col_defs.element(index).weight else 1));
      end loop;
    end return;
  end capture_weights_locked;

  procedure fill_weight_prefix
    (weights : Track_Weights;
     prefix  : in out Endpoints;
     total   : out Wide_Weight)
  is
    max_index : constant Natural := weights'Length;
  begin
    if weights'First /= 1 or else max_index = 0 then
      raise Program_Error with "Guiyom.Grid: invalid track weight extent";
    end if;
    if max_index > MAX_TRACKS_PER_AXIS then
      raise Constraint_Error with
        "Guiyom.Grid: track index exceeds MAX_TRACKS_PER_AXIS";
    end if;
    if prefix'first /= 0 or else prefix'last < max_index then
      raise Program_Error with
        "Guiyom.Grid: weight prefix storage is too small";
    end if;

    total     := 0;
    prefix(0) := 0;
    for index in 1 .. max_index loop
      declare
        weight : constant Natural := weights(index);
        wide_weight : constant U64 := U64(weight);
      begin
        if wide_weight > U64(Guiyom.Coord'last) or else
           total > U64(Guiyom.Coord'last) - wide_weight
        then
          raise Constraint_Error with
            "Guiyom.Grid: cumulative track weight exceeds layout range";
        end if;
        total := total + wide_weight;
        prefix(index) := Guiyom.Coord(total);
      end;
    end loop;
  end fill_weight_prefix;

  function prefix_span_weight
    (preceding : Guiyom.Coord;
     last      : Guiyom.Coord) return Wide_Weight is
  begin
    if preceding < 0 or else last < preceding then
      raise Program_Error with "Guiyom.Grid: invalid track span lookup";
    end if;
    return U64(last - preceding);
  end prefix_span_weight;

  function content_track_extent
    (required : Guiyom.Extent;
     gap      : Guiyom.Extent;
     span     : Positive) return Guiyom.Extent
  is
    internal_gaps : constant Guiyom.Extent :=
      (if span > 1
       then Guiyom.Widget.saturating_multiply (gap, span - 1)
       else 0);
  begin
    if required <= internal_gaps then
      return 0;
    end if;
    return required - internal_gaps;
  end content_track_extent;

  function required_axis_track_space
    (required_track_extent : Guiyom.Extent;
     total_weight          : Wide_Weight;
     span_weight           : Wide_Weight;
     track_count           : Positive;
     span_count            : Positive) return Guiyom.Extent is
  begin
    if required_track_extent = 0 then
      return 0;
    end if;

    if total_weight = 0 then
      return saturating_multiply_divide_ceil
        (required_track_extent, U64(track_count), U64(span_count));
    elsif span_weight = 0 then
      -- A zero-weight span receives no proportional track space when another
      -- track on the axis has nonzero weight. Its content may therefore clip.
      return 0;
    end if;

    return saturating_multiply_divide_ceil
      (required_track_extent, total_weight, span_weight);
  end required_axis_track_space;

  procedure include_measurement
    (requirements     : in out Guiyom.Measure_Result;
     child            : Guiyom.Measure_Result;
     row_count        : Positive;
     col_count        : Positive;
     row_span         : Positive;
     col_span         : Positive;
     row_total_weight : Wide_Weight;
     col_total_weight : Wide_Weight;
     row_span_weight  : Wide_Weight;
     col_span_weight  : Wide_Weight;
     gap              : Guiyom.Extent)
  is
    min_width : constant Guiyom.Extent :=
      required_axis_track_space
        (content_track_extent (child.minimum.width, gap, col_span),
         col_total_weight, col_span_weight, col_count, col_span);
    pref_width : constant Guiyom.Extent :=
      required_axis_track_space
        (content_track_extent (child.preferred.width, gap, col_span),
         col_total_weight, col_span_weight, col_count, col_span);
    min_height : constant Guiyom.Extent :=
      required_axis_track_space
        (content_track_extent (child.minimum.height, gap, row_span),
         row_total_weight, row_span_weight, row_count, row_span);
    pref_height : constant Guiyom.Extent :=
      required_axis_track_space
        (content_track_extent (child.preferred.height, gap, row_span),
         row_total_weight, row_span_weight, row_count, row_span);
  begin
    requirements.minimum.width :=
      Guiyom.Extent'max (requirements.minimum.width, min_width);
    requirements.preferred.width :=
      Guiyom.Extent'max (requirements.preferred.width, pref_width);
    requirements.minimum.height :=
      Guiyom.Extent'max (requirements.minimum.height, min_height);
    requirements.preferred.height :=
      Guiyom.Extent'max (requirements.preferred.height, pref_height);
  end include_measurement;

  function finish_measurement
    (requirements : Guiyom.Measure_Result;
     row_count    : Positive;
     col_count    : Positive;
     gap          : Guiyom.Extent;
     padding      : Insets) return Guiyom.Measure_Result
  is
    col_gaps : constant Guiyom.Extent :=
      (if col_count > 1
       then Guiyom.Widget.saturating_multiply (gap, col_count - 1) else 0);
    row_gaps : constant Guiyom.Extent :=
      (if row_count > 1
       then Guiyom.Widget.saturating_multiply (gap, row_count - 1) else 0);
    horizontal_padding : constant Guiyom.Extent :=
      inset_total (padding.left, padding.right);
    vertical_padding : constant Guiyom.Extent :=
      inset_total (padding.top, padding.bottom);
  begin
    return
      (minimum =>
         (width => Guiyom.Widget.saturating_add
            (Guiyom.Widget.saturating_add
               (requirements.minimum.width, col_gaps), horizontal_padding),
          height => Guiyom.Widget.saturating_add
            (Guiyom.Widget.saturating_add
               (requirements.minimum.height, row_gaps), vertical_padding)),
       preferred =>
         (width => Guiyom.Widget.saturating_add
            (Guiyom.Widget.saturating_add
               (requirements.preferred.width, col_gaps), horizontal_padding),
          height => Guiyom.Widget.saturating_add
            (Guiyom.Widget.saturating_add
               (requirements.preferred.height, row_gaps), vertical_padding)));
  end finish_measurement;

  procedure distribute_axis
    (weights         : Track_Weights;
     total_available : Guiyom.Extent;
     gap             : Guiyom.Extent;
     ends            : in out Endpoints)
  is
    max_index : constant Positive := weights'Length;
    total_weight : U64 := 0;
    total_gaps : constant Guiyom.Extent :=
      (if max_index > 1
       then Guiyom.Widget.saturating_multiply (gap, max_index - 1)
       else 0);
    track_space : constant Guiyom.Extent :=
      (if total_gaps >= total_available
       then 0 else total_available - total_gaps);
  begin
    fill_weight_prefix (weights, ends, total_weight);

    for index in 1 .. max_index loop
      declare
        cumulative : constant U64 :=
          (if total_weight = 0 then U64(index) else U64(ends(index)));
        divisor : constant U64 :=
          (if total_weight = 0 then U64(max_index) else total_weight);
        cumulative_track_extent : constant Guiyom.Extent :=
          multiply_divide_floor
            (track_space, to_wide (cumulative), to_wide (divisor));
        preceding_gaps : constant Guiyom.Extent :=
          (if index > 1
           then Guiyom.Widget.saturating_multiply (gap, index - 1)
           else 0);
        endpoint : constant Guiyom.Extent :=
          Guiyom.Widget.saturating_add
            (cumulative_track_extent, preceding_gaps);
      begin
        ends(index) := Guiyom.Coord(endpoint);
      end;
    end loop;
  end distribute_axis;

  function cell_measure_constraints
    (whole : Guiyom.Measure_Constraints;
     prior_column, final_column : Guiyom.Coord;
     first_column : Boolean;
     gap : Guiyom.Extent) return Guiyom.Measure_Constraints
  is
    result : Guiyom.Measure_Constraints := whole;
    start : Guiyom.Extent;
    finish : Guiyom.Extent;
  begin
    if whole.horizontal.maximum.kind = Guiyom.Finite then
      start := (if first_column then 0 else
        Guiyom.Widget.saturating_add (Guiyom.Extent(prior_column), gap));
      finish := Guiyom.Extent(final_column);
      result.horizontal.maximum := Guiyom.finite_limit
        ((if finish <= start then 0 else finish - start));
    end if;
    return result;
  end cell_measure_constraints;

  function cell_rectangle
    (prior_row   : Guiyom.Coord;
     final_row   : Guiyom.Coord;
     prior_col   : Guiyom.Coord;
     final_col   : Guiyom.Coord;
     first_row   : Boolean;
     first_col   : Boolean;
     allocation  : Guiyom.Rect;
     padding     : Insets;
     gap         : Guiyom.Extent) return Guiyom.Rect
  is
    horizontal_axis : constant Inner_Axis := resolve_inner_axis
      (Guiyom.Extent(allocation.width), padding.left, padding.right);
    vertical_axis : constant Inner_Axis := resolve_inner_axis
      (Guiyom.Extent(allocation.height), padding.top, padding.bottom);
    relative_x : constant Guiyom.Extent :=
      (if first_col then 0
       else Guiyom.Widget.saturating_add (Guiyom.Extent(prior_col), gap));
    relative_y : constant Guiyom.Extent :=
      (if first_row then 0
       else Guiyom.Widget.saturating_add (Guiyom.Extent(prior_row), gap));
    end_x : constant Guiyom.Extent := Guiyom.Extent(final_col);
    end_y : constant Guiyom.Extent := Guiyom.Extent(final_row);
    width : constant Guiyom.Extent :=
      (if end_x <= relative_x then 0 else end_x - relative_x);
    height : constant Guiyom.Extent :=
      (if end_y <= relative_y then 0 else end_y - relative_y);
    start_x : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_add (horizontal_axis.offset, relative_x);
    start_y : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_add (vertical_axis.offset, relative_y);
  begin
    return
      (x      => Guiyom.Coord(start_x),
       y      => Guiyom.Coord(start_y),
       width  => Guiyom.Coord(width),
       height => Guiyom.Coord(height));
  end cell_rectangle;

end Guiyom.Widget.Layout.Grid.Planning;
