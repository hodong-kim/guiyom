-- ============================================================================
-- guiyom-widget-layout-box-planning.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Layout.Box.Planning is
  function capture_parameters_locked
    (self : Object; orientation : Orientation_Kind) return Parameters is
  begin
    return (orientation => orientation, padding => self.padding,
            spacing => self.spacing);
  end capture_parameters_locked;

  function capture_grow_locked
    (self : Object; index : Positive) return Natural is
  begin
    validate_child_options_locked (self);
    return self.child_options.element (index).grow;
  end capture_grow_locked;

  function child_constraints
    (parameters : Planning.Parameters;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Constraints is
  begin
    return Guiyom.Widget.loose_constraints
      (constraints,
       inset_total (parameters.padding.left, parameters.padding.right),
       inset_total (parameters.padding.top, parameters.padding.bottom));
  end child_constraints;

  procedure include_measurement
    (state : in out Measurement_State; input : Child_Input) is
  begin
    if input.visible then
      if state.visible_count = Natural'last then
        raise Constraint_Error with
          "Guiyom.Box: visible child count overflow";
      end if;
      state.visible_count := state.visible_count + 1;

      declare
        result : constant Guiyom.Measure_Result :=
          input.measurement;
      begin
        state.sum_min_w := Guiyom.Widget.saturating_add
          (state.sum_min_w, result.minimum.width);
        state.sum_min_h := Guiyom.Widget.saturating_add
          (state.sum_min_h, result.minimum.height);
        state.sum_pref_w := Guiyom.Widget.saturating_add
          (state.sum_pref_w, result.preferred.width);
        state.sum_pref_h := Guiyom.Widget.saturating_add
          (state.sum_pref_h, result.preferred.height);
        state.max_min_w := Guiyom.Extent'max
          (state.max_min_w, result.minimum.width);
        state.max_min_h  :=
          Guiyom.Extent'max (state.max_min_h, result.minimum.height);
        state.max_pref_w := Guiyom.Extent'max
          (state.max_pref_w, result.preferred.width);
        state.max_pref_h := Guiyom.Extent'max
          (state.max_pref_h, result.preferred.height);
      end;
    end if;
  end include_measurement;

  function finish_measurement
    (state : Measurement_State; parameters : Planning.Parameters)
  return Guiyom.Measure_Result
  is
    orientation : constant Orientation_Kind := parameters.orientation;
    horizontal_padding : constant Guiyom.Extent :=
      inset_total (parameters.padding.left, parameters.padding.right);
    vertical_padding : constant Guiyom.Extent :=
      inset_total (parameters.padding.top, parameters.padding.bottom);
  begin
    declare
      spacing : constant Guiyom.Extent := parameters.spacing;
      total_spacing : constant Guiyom.Extent :=
        (if state.visible_count > 1
         then Guiyom.Widget.saturating_multiply
           (spacing, state.visible_count - 1)
         else 0);
      content_min : Guiyom.Size;
      content_preferred : Guiyom.Size;
    begin
      if orientation = Vertical then
        content_min :=
          (width  => state.max_min_w,
           height => Guiyom.Widget.saturating_add
             (state.sum_min_h, total_spacing));
        content_preferred :=
          (width  => state.max_pref_w,
           height => Guiyom.Widget.saturating_add
             (state.sum_pref_h, total_spacing));
      else
        content_min :=
          (width => Guiyom.Widget.saturating_add
             (state.sum_min_w, total_spacing),
           height => state.max_min_h);
        content_preferred :=
          (width => Guiyom.Widget.saturating_add
             (state.sum_pref_w, total_spacing),
           height => state.max_pref_h);
      end if;

      return
        (minimum =>
           (width => Guiyom.Widget.saturating_add
              (content_min.width, horizontal_padding),
            height => Guiyom.Widget.saturating_add
              (content_min.height, vertical_padding)),
         preferred =>
           (width => Guiyom.Widget.saturating_add
              (content_preferred.width, horizontal_padding),
            height => Guiyom.Widget.saturating_add
              (content_preferred.height, vertical_padding)));
    end;
  end finish_measurement;

  function measure
    (parameters : Planning.Parameters; inputs : Child_Inputs)
  return Guiyom.Measure_Result
  is
    state : Measurement_State;
  begin
    for input of inputs loop
      include_measurement (state, input);
    end loop;
    return finish_measurement (state, parameters);
  end measure;

  function empty_allocation
    (parameters : Planning.Parameters; allocation : Guiyom.Rect)
  return Allocation_State
  is
    state : Allocation_State;
  begin
    state.orientation := parameters.orientation;
    state.spacing := parameters.spacing;
    state.horizontal_axis := resolve_inner_axis
      (Guiyom.Extent(allocation.width),
       parameters.padding.left, parameters.padding.right);
    state.vertical_axis := resolve_inner_axis
      (Guiyom.Extent(allocation.height),
       parameters.padding.top, parameters.padding.bottom);
    state.cursor :=
      (if state.orientation = Vertical
       then state.vertical_axis.offset else state.horizontal_axis.offset);
    return state;
  end empty_allocation;

  procedure include_allocation
    (state : in out Allocation_State; input : Child_Input) is
  begin
    if input.visible then
      if state.visible_count = Natural'last then
        raise Constraint_Error with
          "Guiyom.Box: visible child count overflow";
      end if;
      state.visible_count := state.visible_count + 1;
      declare
        result : constant Guiyom.Measure_Result := input.measurement;
        minimum : constant Guiyom.Extent :=
          (if state.orientation = Vertical
           then result.minimum.height else result.minimum.width);
        preferred : constant Guiyom.Extent :=
          (if state.orientation = Vertical
           then result.preferred.height else result.preferred.width);
      begin
        state.sum_min := add_wide (state.sum_min, to_wide (U64(minimum)));
        state.sum_preferred := add_wide
          (state.sum_preferred, to_wide (U64(preferred)));
        state.total_reducible := add_wide
          (state.total_reducible, to_wide (U64(preferred - minimum)));
        state.total_grow := add_wide
          (state.total_grow, to_wide (U64(input.grow)));
      end;
    end if;
  end include_allocation;

  procedure finish_allocation (state : in out Allocation_State) is
    main_extent : constant Guiyom.Extent :=
      (if state.orientation = Vertical
       then state.vertical_axis.extent else state.horizontal_axis.extent);
    total_spacing : Guiyom.Extent;
    available : Guiyom.Extent;
  begin
    if state.visible_count = 0 then
      return;
    end if;
    total_spacing :=
      (if state.visible_count > 1
       then Guiyom.Widget.saturating_multiply
         (state.spacing, state.visible_count - 1)
       else 0);
    available :=
      (if total_spacing >= main_extent then 0
       else main_extent - total_spacing);
    if not less_than (to_wide (U64(available)), state.sum_preferred) then
      state.mode := Positive_Surplus;
      state.distributable := available - Guiyom.Extent(state.sum_preferred.low);
    elsif not less_than (to_wide (U64(available)), state.sum_min) then
      state.mode := Between_Minimum_And_Preferred;
      state.distributable := available - Guiyom.Extent(state.sum_min.low);
    else
      state.mode := Forced_Compression;
      state.distributable := available;
    end if;
  end finish_allocation;

  function start
    (parameters : Planning.Parameters; inputs : Child_Inputs;
     allocation : Guiyom.Rect) return Allocation_State
  is
    state : Allocation_State := empty_allocation (parameters, allocation);
  begin
    for input of inputs loop
      include_allocation (state, input);
    end loop;
    finish_allocation (state);
    return state;
  end start;

  function next_rectangle
    (state : in out Allocation_State; input : Child_Input) return Guiyom.Rect
  is
    result : constant Guiyom.Measure_Result := input.measurement;
    minimum : constant Guiyom.Extent :=
      (if state.orientation = Vertical
       then result.minimum.height else result.minimum.width);
    preferred : constant Guiyom.Extent :=
      (if state.orientation = Vertical
       then result.preferred.height else result.preferred.width);
    grow : constant Natural := input.grow;
    cumulative : Guiyom.Extent := state.previous_total;
    child_rect : Guiyom.Rect;
  begin
    case state.mode is
      when Positive_Surplus =>
        state.child_main := preferred;
        if grow > 0 and then not is_zero (state.total_grow) then
          state.prefix     := add_wide (state.prefix, to_wide (U64(grow)));
          cumulative := multiply_divide_floor
            (state.distributable, state.prefix, state.total_grow);
          state.child_main := state.child_main +
            (cumulative - state.previous_total);
          state.previous_total := cumulative;
        end if;

      when Between_Minimum_And_Preferred =>
        state.prefix     :=
          add_wide (state.prefix, to_wide (U64(preferred - minimum)));
        cumulative := multiply_divide_floor
          (state.distributable, state.prefix, state.total_reducible);
        state.child_main := minimum +
          (cumulative - state.previous_total);
        state.previous_total := cumulative;

      when Forced_Compression =>
        state.prefix     := add_wide (state.prefix, to_wide (U64(minimum)));
        cumulative := multiply_divide_floor
          (state.distributable, state.prefix, state.sum_min);
        state.child_main     := cumulative - state.previous_total;
        state.previous_total := cumulative;
    end case;

    if state.orientation = Vertical then
      child_rect :=
        (x      => Guiyom.Coord(state.horizontal_axis.offset),
         y      => Guiyom.Coord(state.cursor),
         width  => Guiyom.Coord(state.horizontal_axis.extent),
         height => Guiyom.Coord(state.child_main));
    else
      child_rect :=
        (x      => Guiyom.Coord(state.cursor),
         y      => Guiyom.Coord(state.vertical_axis.offset),
         width  => Guiyom.Coord(state.child_main),
         height => Guiyom.Coord(state.vertical_axis.extent));
    end if;

    return child_rect;
  end next_rectangle;

  procedure advance (state : in out Allocation_State) is
  begin
    state.arranged_count := state.arranged_count + 1;

    if state.child_main > Guiyom.Extent'last - state.cursor then
      raise Constraint_Error with
        "Guiyom.Box: child position overflow";
    end if;
    state.cursor := state.cursor + state.child_main;

    if state.arranged_count < state.visible_count then
      if state.spacing > Guiyom.Extent'last - state.cursor then
        raise Constraint_Error with
          "Guiyom.Box: spacing position overflow";
      end if;
      state.cursor := state.cursor + state.spacing;
    end if;
  end advance;

  function arrange
    (parameters : Planning.Parameters; inputs : Child_Inputs;
     allocation : Guiyom.Rect) return Rectangles
  is
    state : Allocation_State := start (parameters, inputs, allocation);
    result : Rectangles (inputs'range) :=
      [others => (x => 0, y => 0, width => 0, height => 0)];
  begin
    for index in inputs'range loop
      if inputs (index).visible then
        result (index) := next_rectangle (state, inputs (index));
        advance (state);
      end if;
    end loop;
    return result;
  end arrange;
end Guiyom.Widget.Layout.Box.Planning;
