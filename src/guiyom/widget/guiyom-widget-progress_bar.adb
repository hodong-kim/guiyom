-- ============================================================================
-- guiyom-widget-progress_bar.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Widget.Progress_Bar is

  use type Interfaces.Unsigned_64;

  function scaled_extent
    (completed : Amount;
     total     : Amount;
     extent    : Guiyom.Extent)
  return Guiyom.Extent
  is
    subtype U64 is Interfaces.Unsigned_64;

    type Divided_Value is record
      quotient  : U64 := 0;
      remainder : U64 := 0;
    end record;

    divisor : constant U64 := U64(total);
    limit   : constant U64 := U64(Guiyom.Extent'last);

    function add
      (left  : Divided_Value;
       right : Divided_Value) return Divided_Value
    is
      result : Divided_Value;
      carry  : U64 := 0;
    begin
      if left.remainder >= divisor - right.remainder then
        result.remainder := left.remainder -
          (divisor - right.remainder);
        carry := 1;
      else
        result.remainder := left.remainder + right.remainder;
      end if;

      if right.quotient > limit - carry or else
         left.quotient > limit - carry - right.quotient
      then
        raise Constraint_Error with
          "Guiyom.Progress_Bar: proportional result overflow";
      end if;

      result.quotient := left.quotient + right.quotient + carry;
      return result;
    end add;

    factor : U64;
    result : Divided_Value;
    term   : Divided_Value;
  begin
    if total = 0 or else completed > total then
      raise Program_Error with
        "Guiyom.Progress_Bar: invalid committed progress state";
    elsif completed = 0 or else extent = 0 then
      return 0;
    elsif completed = total then
      return extent;
    elsif U64(completed) <= U64'last / U64(extent) then
      return Guiyom.Extent
        ((U64(completed) * U64(extent)) / divisor);
    end if;

    factor := U64(completed);
    term   :=
      (quotient  => U64(extent) / divisor,
       remainder => U64(extent) mod divisor);

    while factor /= 0 loop
      if (factor and 1) /= 0 then
        result := add (result, term);
      end if;

      factor := Interfaces.Shift_Right (factor, 1);
      exit when factor = 0;
      term := add (term, term);
    end loop;

    return Guiyom.Extent(result.quotient);
  end scaled_extent;

  procedure validate_progress (value : Progress) is
  begin
    if value.total = 0 then
      raise Constraint_Error with
        "Guiyom.Progress_Bar: total must be greater than zero";
    elsif value.completed > value.total then
      raise Constraint_Error with
        "Guiyom.Progress_Bar: completed exceeds total";
    end if;
  end validate_progress;

  function create return Progress_Bar_Access is
    self : constant Progress_Bar_Access := new Object;
  begin
    self.set_focusable (False);
    self.set_hit_test_enabled (False);
    self.set_visible (True);
    return self;
  end create;

  procedure set_progress
    (self  : in out Object;
     value : Progress)
  is
    changed : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
  begin
    validate_progress (value);

    self.acquire (token);
    begin
      if self.state /= value then
        self.state := value;
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;
  end set_progress;

  function get_progress (self : in out Object) return Progress
  is
    result : Progress;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.state;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end get_progress;

  function intrinsic_measurement (thickness : Guiyom.Extent)
  return Guiyom.Measure_Result is
  begin
    return
      (minimum =>
         (width => Guiyom.Widget.saturating_multiply (thickness, 2),
          height => thickness),
       preferred =>
         (width => Guiyom.Widget.saturating_multiply (thickness, 8),
          height => thickness));
  end intrinsic_measurement;

  overriding function on_measure
    (self : in out Object; constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma Unreferenced (constraints);
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    return intrinsic_measurement (self.get_theme.metrics.indicator_extent);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (allocated_rect);
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    width      : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_width);
    allocation_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_height);
    bar_height : constant Guiyom.Extent :=
      Guiyom.Extent'min (metrics.indicator_extent, allocation_height);
    radius_limit : constant Guiyom.Extent :=
      Guiyom.Extent'min (width, bar_height) / 2;
    radius : constant Guiyom.Extent :=
      Guiyom.Extent'min (metrics.control_corner_radius, radius_limit);
    border_width : constant Guiyom.Extent :=
      Guiyom.Extent'min (Guiyom.Widget.resolve_border_width
           (self.border_policy, metrics.control_border_width), radius_limit);
    fill_width : constant Guiyom.Extent :=
      scaled_extent
        (self.state.completed, self.state.total, width);
    fill_radius : constant Guiyom.Extent :=
      Guiyom.Extent'min (radius, fill_width / 2);
    y : constant Guiyom.Coord :=
      Guiyom.Coord((allocation_height - bar_height) / 2);
    track_color : constant Guiyom.Color_RGBA :=

        (palette.control_bg(Guiyom.Theme.Normal));
    fill_color : constant Guiyom.Color_RGBA :=

        (palette.primary_bg(Guiyom.Theme.Normal));
    border_color : constant Guiyom.Color_RGBA :=
      Guiyom.Widget.resolve_border_color
      (self.border_policy, palette.border);
  begin
    if not self.is_visible or else width = 0 or else bar_height = 0 then
      return;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action          => Guiyom.Render_Commands.Round_Rect,
          rrx             => 0,
          rry             => y,
          rrw             => Guiyom.Coord(width),
          rrh             => Guiyom.Coord(bar_height),
          rr_radius       => Guiyom.Coord(radius),
          rr_fill_color   => track_color,
          rr_border_color => Guiyom.COLOR_TRANSPARENT,
          rr_border_width => 0));

    if fill_width > 0 then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action          => Guiyom.Render_Commands.Round_Rect,
            rrx             => 0,
            rry             => y,
            rrw             => Guiyom.Coord(fill_width),
            rrh             => Guiyom.Coord(bar_height),
            rr_radius       => Guiyom.Coord(fill_radius),
            rr_fill_color   => fill_color,
            rr_border_color => Guiyom.COLOR_TRANSPARENT,
            rr_border_width => 0));
    end if;

    if border_width > 0 then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action          => Guiyom.Render_Commands.Inset_Round_Rect,
            rrx             => 0,
            rry             => y,
            rrw             => Guiyom.Coord(width),
            rrh             => Guiyom.Coord(bar_height),
            rr_radius       => Guiyom.Coord(radius),
            rr_fill_color   => Guiyom.COLOR_TRANSPARENT,
            rr_border_color => border_color,
            rr_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width (self.border_policy,
                                              border_width))));
    end if;
  end on_draw;

end Guiyom.Widget.Progress_Bar;
