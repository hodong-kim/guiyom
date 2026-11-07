-- ============================================================================
-- guiyom-widget-scroll_bar.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Guiyom.Widget.Scroll.Prepared;
with Ada.Exceptions;

package body Guiyom.Widget.Scroll_Bar is

  use type Guiyom.Events.Mouse_Button_Kind;
  use type Guiyom.Widget.Scroll.Context_Access;
  use type Interfaces.Unsigned_64;
  use type Ada.Real_Time.Time;
  use type Guiyom.Theme.Metrics;

  type Bar_Geometry is record
    major_extent       : Guiyom.Extent := 0;
    minor_start        : Guiyom.Extent := 0;
    minor_extent       : Guiyom.Extent := 0;
    button_major_extent : Guiyom.Extent := 0;
    inner_track_start  : Guiyom.Extent := 0;
    inner_track_extent : Guiyom.Extent := 0;
    thumb_extent       : Guiyom.Extent := 0;
    travel_extent      : Guiyom.Extent := 0;
    thumb_position     : Guiyom.Extent := 0;
  end record;

  function multiply_divide_floor
    (value       : Guiyom.Extent;
     numerator   : Guiyom.Extent;
     denominator : Guiyom.Extent)
  return Guiyom.Extent
  is
    subtype U64 is Interfaces.Unsigned_64;

    type Divided_Value is record
      quotient  : U64 := 0;
      remainder : U64 := 0;
    end record;

    divisor : constant U64 := U64(denominator);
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
          "Guiyom.Scroll_Bar: proportional result overflow";
      end if;

      result.quotient := left.quotient + right.quotient + carry;
      return result;
    end add;

    factor : U64;
    result : Divided_Value;
    term   : Divided_Value;
  begin
    if denominator = 0 then
      raise Constraint_Error with
        "Guiyom.Scroll_Bar: zero proportional denominator";
    elsif value > denominator then
      raise Constraint_Error with
        "Guiyom.Scroll_Bar: proportional value exceeds denominator";
    elsif value = 0 or else numerator = 0 then
      return 0;
    elsif numerator <= Guiyom.Extent'last / value then
      return (value * numerator) / denominator;
    end if;

    factor := U64(value);
    term   :=
      (quotient  => U64(numerator) / divisor,
       remainder => U64(numerator) mod divisor);

    while factor /= 0 loop
      if (factor and 1) /= 0 then
        result := add (result, term);
      end if;

      factor := Interfaces.Shift_Right (factor, 1);
      exit when factor = 0;
      term := add (term, term);
    end loop;

    return Guiyom.Extent(result.quotient);
  end multiply_divide_floor;

  function compute_bar_geometry
    (major_extent         : Guiyom.Extent;
     allocated_minor      : Guiyom.Extent;
     requested_thickness  : Guiyom.Extent;
     viewport_extent      : Guiyom.Extent;
     content_extent       : Guiyom.Extent;
     offset               : Guiyom.Extent;
     minimum_thumb_extent : Guiyom.Extent)
  return Bar_Geometry
  is
    result : Bar_Geometry := (major_extent => major_extent, others => 0);
    scroll_range   : Guiyom.Extent;
    ratio_extent   : Guiyom.Extent;
    clamped_offset : Guiyom.Extent;
  begin
    result.minor_extent :=
      Guiyom.Extent'min (requested_thickness, allocated_minor);
    result.minor_start := (allocated_minor - result.minor_extent) / 2;
    result.button_major_extent :=
      Guiyom.Extent'min
        (result.minor_extent, major_extent / 2);
    result.inner_track_start := result.button_major_extent;
    result.inner_track_extent :=
      major_extent -
        Guiyom.Widget.saturating_multiply (result.button_major_extent, 2);

    if result.inner_track_extent = 0 or else content_extent = 0 or else
       viewport_extent >= content_extent
    then
      return result;
    end if;

    scroll_range := content_extent - viewport_extent;
    ratio_extent := multiply_divide_floor
      (viewport_extent, result.inner_track_extent, content_extent);
    result.thumb_extent := Guiyom.Extent'min
      (result.inner_track_extent,
       Guiyom.Extent'max (ratio_extent, minimum_thumb_extent));
    result.travel_extent := result.inner_track_extent - result.thumb_extent;

    if result.travel_extent /= 0 and then scroll_range /= 0 then
      clamped_offset := Guiyom.Extent'min (offset, scroll_range);
      result.thumb_position := multiply_divide_floor
        (clamped_offset, result.travel_extent, scroll_range);
    end if;

    result.thumb_position :=
      Guiyom.Widget.saturating_add
        (result.inner_track_start, result.thumb_position);
    return result;
  end compute_bar_geometry;

  function classify_region
    (geometry      : Bar_Geometry;
     pointer_major : Guiyom.Coord;
     pointer_minor : Guiyom.Coord) return Interaction_Region
  is
    position       : Guiyom.Extent;
    minor_position : Guiyom.Extent;
  begin
    if pointer_major < 0 or else pointer_minor < 0 then
      return No_Region;
    end if;

    position       := Guiyom.Extent(pointer_major);
    minor_position := Guiyom.Extent(pointer_minor);
    if position >= geometry.major_extent or else
       geometry.minor_extent = 0 or else
       minor_position < geometry.minor_start or else
       minor_position - geometry.minor_start >= geometry.minor_extent
    then
      return No_Region;
    elsif position < geometry.button_major_extent then
      return Leading_Arrow;
    elsif position >= geometry.major_extent - geometry.button_major_extent then
      return Trailing_Arrow;
    elsif geometry.thumb_extent = 0 then
      return No_Region;
    elsif position < geometry.thumb_position then
      return Leading_Track;
    elsif position - geometry.thumb_position < geometry.thumb_extent then
      return Thumb;
    end if;

    return Trailing_Track;
  end classify_region;

  function is_arrow_region (region : Interaction_Region) return Boolean is
    (region in Leading_Arrow | Trailing_Arrow);

  function is_repeat_region (region : Interaction_Region) return Boolean is
    (region in Leading_Arrow | Leading_Track |
               Trailing_Track | Trailing_Arrow);

  function region_can_move
    (state  : Guiyom.Widget.Scroll.Snapshot;
     region : Interaction_Region) return Boolean
  is
    maximum : Guiyom.Extent := 0;
  begin
    if state.content_extent > state.viewport_extent then
      maximum := state.content_extent - state.viewport_extent;
    end if;

    case region is
      when Leading_Arrow | Leading_Track =>
        return state.offset /= 0;
      when Trailing_Track | Trailing_Arrow =>
        return state.offset < maximum;
      when Thumb | No_Region =>
        return False;
    end case;
  end region_can_move;

  function has_hover_feedback (region : Interaction_Region) return Boolean is
    (is_arrow_region (region) or else region = Thumb);

  function arrow_region
    (leading : Boolean) return Interaction_Region is
    (if leading then Leading_Arrow else Trailing_Arrow);

  procedure clear_repeat_locked (self : in out Object) is
  begin
    self.repeat_active        := False;
    self.repeat_pointer_valid := False;
    self.repeat_pointer_major := 0;
    self.repeat_pointer_minor := 0;
    self.repeat_next_at       := Ada.Real_Time.Time_First;
  end clear_repeat_locked;

  function region_target
    (state : Guiyom.Widget.Scroll.Snapshot; region : Interaction_Region)
    return Guiyom.Coord
  is
    maximum : constant Guiyom.Extent := state.content_extent -
      Guiyom.Extent'min(state.content_extent, state.viewport_extent);
    step : constant Guiyom.Extent :=
      (if is_arrow_region(region) then state.line_step else state.viewport_extent);
    target : Guiyom.Extent := state.offset;
  begin
    case region is
      when Leading_Arrow | Leading_Track =>
        target := state.offset - Guiyom.Extent'min(state.offset, step);
      when Trailing_Arrow | Trailing_Track =>
        target := state.offset + Guiyom.Extent'min(maximum - state.offset, step);
      when Thumb | No_Region => null;
    end case;
    return Guiyom.Coord(target);
  end region_target;

  procedure reraise_manual_failure
    (primary, secondary : Ada.Exceptions.Exception_Occurrence) with No_Return;
  procedure reraise_manual_failure
    (primary, secondary : Ada.Exceptions.Exception_Occurrence)
  is
    message : String(1 .. 1_024);
    last : Natural := 0;
    procedure append (value : String; maximum : Natural) is
      count : constant Natural :=
        Natural'min(maximum, Natural'min(value'Length, message'Length - last));
    begin
      if count > 0 then
        message(last + 1 .. last + count) := value(value'First .. value'First + count - 1);
        last := last + count;
      end if;
    end append;
  begin
    begin
      append(Ada.Exceptions.Exception_Message(primary), 512);
      append("; manual-scroll cleanup: ", 32);
      append(Ada.Exceptions.Exception_Name(secondary), 128);
      append(": ", 2);
      append(Ada.Exceptions.Exception_Message(secondary), 256);
    exception
      when others => Ada.Exceptions.Reraise_Occurrence(primary);
    end;
    Ada.Exceptions.Raise_Exception
      (Ada.Exceptions.Exception_Identity(primary), message(1 .. last));
  end reraise_manual_failure;

  -- The Widget claim and its geometry remain current until the exact Scroll
  -- revision commits. The state mutex never invokes observers; notification
  -- follows both locks and uses its own retained lease through reentry.
  function commit_pointer_offset
    (self : in out Object; context : Guiyom.Widget.Pointer_Context;
     expected : Guiyom.Widget.Scroll.Snapshot;
     expected_revision : Interfaces.Unsigned_64;
     allocation : Guiyom.Rect; metrics : Guiyom.Theme.Metrics;
     scales : Guiyom.Scale_Set; value : Guiyom.Coord;
     region : Interaction_Region; dragging : Boolean;
     start_v, start_p : Guiyom.Coord := 0;
     repeating : Boolean := False;
     major, minor : Guiyom.Coord := 0) return Boolean
  is
    token : Guiyom.Widget.Lock_Token;
    current, changed : Boolean := False;
    accepted : Boolean := False;
    locked, settled : Boolean := False;
    lease : Guiyom.Widget.Scroll.Context_Lease;

    procedure settle is
      failure : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          Ada.Exceptions.Save_Occurrence(failure, error);
          failed := True;
        end if;
      end remember;
    begin
      if settled then return; end if;
      settled := True;
      if locked then
        locked := False;
        begin Guiyom.Widget.release(token);
        exception when e : others => remember(e); end;
      end if;
      if not failed and then changed then
        begin Guiyom.Widget.Scroll.Prepared.notify_offset_change(lease);
        exception when e : others => remember(e); end;
      end if;
      begin Guiyom.Widget.Scroll.release(lease);
      exception when e : others => remember(e); end;
      if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
    end settle;
  begin
    Guiyom.Widget.acquire_pointer_context(self, context, token, current);
    if not current then return False; end if;
    locked := True;
    if token.target.lock_count /= 1 then
      raise Program_Error with "Guiyom.Scroll_Bar: scalar commit requires off-LCBS caller";
    end if;
    if self.get_geometry = allocation and then self.get_theme.metrics = metrics and then
       self.get_scales = scales and then self.pressed_region = region and then
       self.is_dragging = dragging and then
       (not repeating or else
        (self.repeat_active and then self.repeat_pointer_valid and then
         self.repeat_pointer_major = major and then self.repeat_pointer_minor = minor)) and then
       (not dragging or else
        (self.drag_start_v = start_v and then self.drag_start_p = start_p)) and then
       (self.manual_commit = null or else
        self.manual_commit(Guiyom.Widget.Widget_Access'(self'unchecked_access), False))
    then
      Guiyom.Widget.Scroll.acquire(self.scroll_lease, lease);
      accepted := Guiyom.Widget.Scroll.Prepared.try_set_offset
        (lease, (value => expected, revision => expected_revision), value, changed);
      if accepted and then changed and then self.manual_commit /= null then
        if not self.manual_commit
          (Guiyom.Widget.Widget_Access'(self'unchecked_access), True)
        then
          raise Program_Error with "Manual scroll publication rejected after commit";
        end if;
      end if;
    end if;
    settle;
    return accepted;
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        begin
          settle;
        exception
          when cleanup : others => reraise_manual_failure(primary, cleanup);
        end;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end commit_pointer_offset;

  function current_scroll_snapshot
    (self : in out Object; context : Guiyom.Widget.Pointer_Context;
     allocation : Guiyom.Rect; metrics : Guiyom.Theme.Metrics;
     scales : Guiyom.Scale_Set; current : out Boolean)
    return Guiyom.Widget.Scroll.Snapshot
  is
    token : Guiyom.Widget.Lock_Token;
    state : Guiyom.Widget.Scroll.Snapshot;
  begin
    Guiyom.Widget.acquire_pointer_context(self, context, token, current);
    if not current then return state; end if;
    begin
      current := self.get_geometry = allocation and then
        self.get_theme.metrics = metrics and then self.get_scales = scales;
      if current then state := Guiyom.Widget.Scroll.Prepared.observe(self.scroll_lease).value; end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return state;
  end current_scroll_snapshot;

  function clamped_pointer_delta
    (current : Guiyom.Coord;
     start   : Guiyom.Coord;
     limit   : Guiyom.Extent)
  return Guiyom.Coord
  is
    signed_limit : constant Guiyom.Coord := Guiyom.Coord(limit);
  begin
    if current = start or else limit = 0 then
      return 0;
    elsif current > start then
      if start > Guiyom.Coord'last - signed_limit then
        return current - start;
      elsif current >= start + signed_limit then
        return signed_limit;
      else
        return current - start;
      end if;
    else
      if start < Guiyom.Coord'first + signed_limit then
        return current - start;
      elsif current <= start - signed_limit then
        return -signed_limit;
      else
        return current - start;
      end if;
    end if;
  end clamped_pointer_delta;

  function create
    (orientation : Orientation_Kind;
     context     : Guiyom.Widget.Scroll.Context_Access;
     track_side_rails : Track_Side_Rail_Policy := Both_Side_Rails)
  return Scroll_Bar_Access
  is
    self : Scroll_Bar_Access := null;
  begin
    if not track_side_rails'valid then
      raise Constraint_Error with "Guiyom.Scroll_Bar: invalid track side rails";
    end if;
    if context = null then
      raise Constraint_Error with
        "Guiyom.Scroll_Bar: Context must not be null";
    end if;

    self := new Object;
    Guiyom.Widget.Scroll.acquire (context.all, self.scroll_lease);
    Guiyom.Widget.Scroll.attach
      (self.scroll_lease, Guiyom.Widget.Widget_Access(self));
    self.orientation := orientation;
    self.track_side_rails := track_side_rails;
    self.set_focusable (False);
    self.set_visible (True);
    return self;
  exception
    when others =>
      if self /= null then
        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(self);
        begin
          Guiyom.Widget.destroy (widget);
          self := null;
        end;
      end if;
      raise;
  end create;

  function intrinsic_measurement
    (orientation : Orientation_Kind; thickness, minimum_thumb : Guiyom.Extent)
  return Guiyom.Measure_Result
  is
    min_len : constant Guiyom.Extent := Guiyom.Widget.saturating_add
      (Guiyom.Widget.saturating_multiply (thickness, 2), minimum_thumb);
    size : Guiyom.Size;
  begin
    if orientation = Vertical then
      size := (width => thickness, height => min_len);
    else
      size := (width => min_len, height => thickness);
    end if;
    return (minimum => size, preferred => size);
  end intrinsic_measurement;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma Unreferenced (constraints);
    metrics : constant Guiyom.Theme.Metrics := self.get_theme.metrics;
    scale : constant Guiyom.Scale_Set := self.get_scales;
  begin
    return intrinsic_measurement
      (self.orientation,
       Guiyom.Widget.to_physical_extent
         (metrics.scroll_bar_extent, scale.display_scale),
       Guiyom.Widget.to_physical_extent
         (metrics.scroll_bar_minimum_thumb_extent, scale.display_scale));
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (self, allocated_rect);
  begin
    null;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    use Guiyom.Render_Commands;

    state : constant Guiyom.Widget.Scroll.Snapshot :=
      Guiyom.Widget.Scroll.get_snapshot (self.scroll_lease);

    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    scale      : constant Guiyom.Scale_Set := self.get_scales;

    enabled : constant Boolean := self.is_enabled;
    minor_margin : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent (1, scale.display_scale);
    requested_thickness : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.scroll_bar_extent, scale.display_scale);
    minimum_thumb : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.scroll_bar_minimum_thumb_extent, scale.display_scale);
    border_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Widget.resolve_border_width
           (self.border_policy, metrics.control_border_width),
         scale.display_scale);
    major_extent : constant Guiyom.Extent := Guiyom.Widget.to_extent
      (if self.orientation = Vertical then self.height else self.width);
    allocated_minor : constant Guiyom.Extent := Guiyom.Widget.to_extent
      (if self.orientation = Vertical then self.width else self.height);
    geometry : constant Bar_Geometry := compute_bar_geometry
      (major_extent,
       allocated_minor,
       requested_thickness,
       state.viewport_extent,
       state.content_extent,
       state.offset,
       minimum_thumb);

    track_border_width : constant Guiyom.Extent :=
      (if geometry.button_major_extent = 0 and then
          self.track_side_rails /= Frame_Shared_Trailing_Contour
       then border_width else 0);
    track_color : constant Guiyom.Color_RGBA :=
      palette.Scroll_Bar_Track
        (if enabled then Guiyom.Theme.Normal else Guiyom.Theme.Disabled);

    minor_inset : constant Guiyom.Extent :=
      Guiyom.Extent'min
         (Guiyom.Extent'max (minor_margin, border_width), geometry.minor_extent / 2);
    drawn_minor_extent : constant Guiyom.Extent :=
      (if border_width >= geometry.minor_extent or else
          border_width >= geometry.minor_extent - border_width
       then 0
       else geometry.minor_extent -
         Guiyom.Widget.saturating_multiply (minor_inset, 2));
    drawn_minor_position : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_add (geometry.minor_start, minor_inset);
    -- Separators now belong wholly to the end buttons. The thumb meets the
    -- unchanged track endpoints without overlap or a half-stroke gap.
    major_inset : constant Guiyom.Extent :=
      (if geometry.button_major_extent = 0 then
         Guiyom.Extent'min (border_width, geometry.thumb_extent / 2)
       else 0);
    drawn_major_extent : constant Float :=
      (if geometry.button_major_extent = 0 and then
          (border_width >= geometry.thumb_extent or else
           border_width >= geometry.thumb_extent - border_width)
       then 0.0
       else Float(geometry.thumb_extent - 2 * major_inset));
    drawn_major_position : constant Float :=
      Float(geometry.thumb_position) + Float(major_inset);
    thumb_state : constant Guiyom.Theme.Visual_State :=
      (if not enabled then Guiyom.Theme.Disabled
       elsif self.is_dragging or else self.pressed_region = Thumb
       then Guiyom.Theme.Pressed
       elsif self.hover_region = Thumb
       then Guiyom.Theme.Hovered
       else Guiyom.Theme.Normal);
    thumb_color : constant Guiyom.Color_RGBA :=
      palette.Scroll_Bar_Thumb(thumb_state);

    function max_offset return Guiyom.Extent is
    begin
      if state.content_extent <= state.viewport_extent then
        return 0;
      end if;
      return state.content_extent - state.viewport_extent;
    end max_offset;

    function arrow_enabled (leading : Boolean) return Boolean is
      limit : constant Guiyom.Extent := max_offset;
    begin
      return enabled and then limit /= 0 and then
        (if leading then state.offset /= 0 else state.offset < limit);
    end arrow_enabled;

    procedure append_rail
      (minor_start, width : Guiyom.Extent)
    is
    begin
      if width = 0 then return; end if;
      batch.commands.append (Command'
        (action => Guiyom.Render_Commands.Rect,
         rx => Guiyom.Coord
           (if self.orientation = Vertical then minor_start
            else geometry.inner_track_start),
         ry => Guiyom.Coord
           (if self.orientation = Vertical then geometry.inner_track_start
            else minor_start),
         rw => Guiyom.Coord
           (if self.orientation = Vertical then width
            else geometry.inner_track_extent),
         rh => Guiyom.Coord
           (if self.orientation = Vertical then geometry.inner_track_extent
            else width),
         r_fill_color => Guiyom.Widget.resolve_border_color
           (self.border_policy, palette.Border),
         r_border_color => Guiyom.COLOR_TRANSPARENT, r_border_width => 0));
    end append_rail;

    procedure append_cap (cap : Command; leading : Boolean) is
      painted : Command := cap;
      leading_width : constant Guiyom.Extent := geometry.minor_extent / 2;
      trailing_ring : constant Guiyom.Extent :=
        Guiyom.Extent'min (border_width, geometry.minor_extent);
      separator_end : constant Guiyom.Extent :=
        geometry.minor_extent - trailing_ring;
      separator_depth : constant Guiyom.Extent :=
        Guiyom.Extent'min (border_width, geometry.button_major_extent);
      -- Keep the clip edge inside the cap, away from the separator's own
      -- antialias edge. The added band must remain in its square extension;
      -- it must never admit the outer curved trailing contour owned by Frame.
      cap_radius_ceiling : constant Guiyom.Extent :=
        Guiyom.Extent'min
          (geometry.minor_extent / 2 + geometry.minor_extent mod 2,
           geometry.button_major_extent);
      square_extension : constant Guiyom.Extent :=
        geometry.button_major_extent - cap_radius_ceiling;
      separator_clip_depth : constant Guiyom.Extent :=
        (if separator_depth < square_extension then separator_depth + 1
         else separator_depth);
      major_start : constant Guiyom.Extent :=
        (if leading then 0 else major_extent - geometry.button_major_extent);

      procedure stroke_clip
        (minor_position, minor_size, major_position, major_size : Guiyom.Extent)
      is
      begin
        if minor_size = 0 or else major_size = 0 then return; end if;
        batch.commands.append (Command'(action => Save));
        batch.commands.append (Command'
          (action => Clip_Rect,
           cx => (if self.orientation = Vertical then minor_position
                  else major_position),
           cy => (if self.orientation = Vertical then major_position
                  else minor_position),
           cw => (if self.orientation = Vertical then minor_size else major_size),
           ch => (if self.orientation = Vertical then major_size else minor_size)));
        batch.commands.append (painted);
        batch.commands.append (Command'(action => Restore));
      end stroke_clip;
    begin
      if self.track_side_rails /= Frame_Shared_Trailing_Contour then
        batch.commands.append (cap);
        return;
      end if;
      -- The renderer fills the full outer rounded shape, not the inset. Keep
      -- exactly one such fill; transparent stroke is not a fill exclusion.
      painted.rrc_border_width := 0;
      batch.commands.append (painted);
      if cap.rrc_border_width = 0 then return; end if;
      painted := cap;
      painted.rrc_fill_color := Guiyom.COLOR_TRANSPARENT;
      -- Disjoint integer clip domains avoid painting the same separator twice.
      stroke_clip (geometry.minor_start, leading_width,
                   major_start, geometry.button_major_extent);
      if separator_end > leading_width then
        stroke_clip
          (geometry.minor_start + leading_width,
           separator_end - leading_width,
           (if leading then geometry.button_major_extent - separator_clip_depth
            else major_start), separator_clip_depth);
      end if;
    end append_cap;

    procedure draw_arrow (leading : Boolean)
    is
      active : constant Boolean := arrow_enabled (leading);
      visual_state : constant Guiyom.Theme.Visual_State :=
        (if not active then Guiyom.Theme.Disabled
         elsif self.pressed_region = arrow_region (leading) and then
               self.hover_region = arrow_region (leading)
         then Guiyom.Theme.Pressed
         elsif self.hover_region = arrow_region (leading)
         then Guiyom.Theme.Hovered
         else Guiyom.Theme.Normal);
      fill : constant Guiyom.Color_RGBA :=
        palette.Control_Bg(visual_state);
      foreground : constant Guiyom.Color_RGBA :=
        palette.Control_Fg(visual_state);
      button_major_start : constant Guiyom.Extent :=
        (if leading then 0 else major_extent - geometry.button_major_extent);
      cap_radius : constant Float :=
        Float'min
          (Float(geometry.minor_extent) / 2.0,
           Float(geometry.button_major_extent));
      glyph_extent : constant Guiyom.Extent :=
        Guiyom.Extent'min (geometry.button_major_extent, geometry.minor_extent);
      button_radii : Guiyom.Render_Commands.Corner_Radii;
    begin
      if geometry.button_major_extent = 0 or else geometry.minor_extent = 0 then
        return;
      end if;

      if self.orientation = Vertical then
        -- The outer semicircle continues into a full-width rectangle. Its
        -- track-facing corners stay square to preserve the straight extension.
        button_radii :=
          (if leading then
             (top_left     => cap_radius,
              top_right    => cap_radius,
              bottom_right => 0.0,
              bottom_left  => 0.0)
           else
             (top_left     => 0.0,
              top_right    => 0.0,
              bottom_right => cap_radius,
              bottom_left  => cap_radius));

        append_cap
          (Command'
             (action           => Guiyom.Render_Commands.Inset_Round_Rect_Corners,
              rrcx             => Guiyom.Coord(geometry.minor_start),
              rrcy             => Guiyom.Coord(button_major_start),
              rrcw             => Guiyom.Coord(geometry.minor_extent),
              rrch             => Guiyom.Coord(geometry.button_major_extent),
              rrc_radii        => button_radii,
              rrc_fill_color   => fill,
              rrc_border_color => Guiyom.Widget.resolve_border_color
            (self.border_policy, palette.Border),
              rrc_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width (self.border_policy,
                                              border_width))), leading);
      else
        button_radii :=
          (if leading then
             (top_left     => cap_radius,
              top_right    => 0.0,
              bottom_right => 0.0,
              bottom_left  => cap_radius)
           else
             (top_left     => 0.0,
              top_right    => cap_radius,
              bottom_right => cap_radius,
              bottom_left  => 0.0));

        append_cap
          (Command'
             (action           => Guiyom.Render_Commands.Inset_Round_Rect_Corners,
              rrcx             => Guiyom.Coord(button_major_start),
              rrcy             => Guiyom.Coord(geometry.minor_start),
              rrcw             => Guiyom.Coord(geometry.button_major_extent),
              rrch             => Guiyom.Coord(geometry.minor_extent),
              rrc_radii        => button_radii,
              rrc_fill_color   => fill,
              rrc_border_color => Guiyom.Widget.resolve_border_color
            (self.border_policy, palette.Border),
              rrc_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width (self.border_policy,
                                              border_width))), leading);
      end if;

      -- Tiny buttons keep their bounded shape but omit an unreadable mark.
      if glyph_extent < 4 then
        return;
      end if;
      append_direction_triangle
        (batch,
         bounds =>
           (x => (if self.orientation = Vertical then geometry.minor_start
                  else button_major_start),
            y => (if self.orientation = Vertical then button_major_start
                  else geometry.minor_start),
            width => (if self.orientation = Vertical then geometry.minor_extent
                      else geometry.button_major_extent),
            height => (if self.orientation = Vertical then geometry.button_major_extent
                       else geometry.minor_extent)),
         maximum_extent => glyph_extent / 2,
         facing => (if self.orientation = Vertical then
                      (if leading then Up else Down)
                    else (if leading then Left else Right)),
         color => foreground);
    end draw_arrow;
  begin
    if major_extent = 0 or else allocated_minor = 0 or else
       geometry.minor_extent = 0
    then
      return;
    end if;

    if geometry.inner_track_extent > 0 then
      if self.orientation = Vertical then
        batch.commands.append
          (Command'
             (action          => Guiyom.Render_Commands.Inset_Round_Rect,
              rrx             => Guiyom.Coord(geometry.minor_start),
              rry             => Guiyom.Coord(geometry.inner_track_start),
              rrw             => Guiyom.Coord(geometry.minor_extent),
              rrh             => Guiyom.Coord(geometry.inner_track_extent),
              rr_radius       => 0,
              rr_fill_color   => track_color,
              rr_border_color => Guiyom.Widget.resolve_border_color
            (self.border_policy, palette.Border),
              rr_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width (self.border_policy,
                                              track_border_width))));
      else
        batch.commands.append
          (Command'
             (action          => Guiyom.Render_Commands.Inset_Round_Rect,
              rrx             => Guiyom.Coord(geometry.inner_track_start),
              rry             => Guiyom.Coord(geometry.minor_start),
              rrw             => Guiyom.Coord(geometry.inner_track_extent),
              rrh             => Guiyom.Coord(geometry.minor_extent),
              rr_radius       => 0,
              rr_fill_color   => track_color,
              rr_border_color => Guiyom.Widget.resolve_border_color
            (self.border_policy, palette.Border),
              rr_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width (self.border_policy,
                                              track_border_width))));
      end if;

      -- The buttons own the shared end borders. Draw only the track's two
      -- side rails so no coincident track stroke darkens either junction.
      -- A composed bar may leave its trailing side to the surrounding Frame.
      -- With no buttons a nonempty bar has major extent one: its unchanged
      -- end borders exhaust the track, so the rectangle remains authoritative
      -- for the original policies. Shared-contour mode keeps only its leading
      -- half rail; the containing Frame supplies the exhausted outer contour.
      if (geometry.button_major_extent > 0 or else
          self.track_side_rails = Frame_Shared_Trailing_Contour) and then
         Guiyom.Widget.border_paint_width (self.border_policy, border_width) > 0
      then
        if self.track_side_rails = Frame_Shared_Trailing_Contour then
          append_rail (geometry.minor_start,
            Guiyom.Extent'min (border_width, geometry.minor_extent / 2));
        elsif self.track_side_rails = Leading_Side_Rail then
          append_rail (geometry.minor_start,
            Guiyom.Extent'min (border_width, geometry.minor_extent));
        elsif border_width >= geometry.minor_extent or else
           border_width >= geometry.minor_extent - border_width
        then
          -- A single fill avoids double alpha when both rails exhaust the width.
          append_rail (geometry.minor_start, geometry.minor_extent);
        else
          append_rail (geometry.minor_start, border_width);
          append_rail
            (geometry.minor_start + geometry.minor_extent - border_width,
             border_width);
        end if;
      end if;
    end if;

    draw_arrow (True);
    draw_arrow (False);

    if drawn_major_extent = 0.0 or else drawn_minor_extent = 0 then
      return;
    end if;

    if self.orientation = Vertical then
      batch.commands.append
        (Command'
           (action        => Guiyom.Render_Commands.Rect_As_Float,
            rx_f          => Float(drawn_minor_position),
            ry_f          => drawn_major_position,
            rw_f          => Float(drawn_minor_extent),
            rh_f          => drawn_major_extent,
            rf_fill_color => thumb_color));
    else
      batch.commands.append
        (Command'
           (action        => Guiyom.Render_Commands.Rect_As_Float,
            rx_f          => drawn_major_position,
            ry_f          => Float(drawn_minor_position),
            rw_f          => drawn_major_extent,
            rh_f          => Float(drawn_minor_extent),
            rf_fill_color => thumb_color));
    end if;
  end on_draw;

  procedure move_manual_wheel
    (self : in out Object; ev : access constant Guiyom.Events.Event)
  is
    package Scroll renames Guiyom.Widget.Scroll;
    package Prepared renames Guiyom.Widget.Scroll.Prepared;
    use type Guiyom.Protocol.Widget_Lifecycle.State;
    source : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    hold : Guiyom.Widget.Live_Hold;
    token : Guiyom.Widget.Lock_Token;
    lease : Scroll.Context_Lease;
    observation : Prepared.Observation;
    locked, settled, changed : Boolean := False;
    movement, value : Guiyom.Coord;
    procedure settle is
      failure : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          Ada.Exceptions.Save_Occurrence(failure, error);
          failed := True;
        end if;
      end remember;
    begin
      if settled then return; end if;
      settled := True;
      if locked then
        locked := False;
        begin Guiyom.Widget.release(token);
        exception when e : others => remember(e); end;
      end if;
      if not failed then
        if changed then
          begin Prepared.notify(lease);
          exception when e : others => remember(e); end;
        end if;
      end if;
      begin Scroll.release(lease);
      exception when e : others => remember(e); end;
      begin Guiyom.Widget.release_live_hold(hold);
      exception when e : others => remember(e); end;
      if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
    end settle;
  begin
    if not Guiyom.Widget.retain_live(source) then return; end if;
    hold.widget := source;
    self.acquire(token);
    locked := True;
    if token.target = null or else token.target.lock_count /= 1 then
      raise Program_Error with "Manual wheel requires off-LCBS caller";
    end if;
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       not self.is_visible or else not self.is_enabled or else self.is_dragging or else
       self.width <= 0 or else self.height <= 0
    then
      settle;
      return;
    end if;
    movement := (if self.orientation = Vertical then ev.wheel.delta_y
      elsif ev.wheel.delta_x /= 0 then ev.wheel.delta_x else ev.wheel.delta_y);
    if movement = 0 then settle; return; end if;
    if self.manual_commit = null or else not self.manual_commit(source, False) then
      settle;
      return;
    end if;
    Scroll.acquire(self.scroll_lease, lease);
    observation := Prepared.observe(lease);
    declare
      definition : constant Guiyom.Theme.Definition := self.get_theme;
      geometry : constant Bar_Geometry := compute_bar_geometry
        (Guiyom.Widget.to_extent
           (if self.orientation = Vertical then self.height else self.width),
         Guiyom.Widget.to_extent
           (if self.orientation = Vertical then self.width else self.height),
         definition.metrics.scroll_bar_extent,
         observation.value.viewport_extent, observation.value.content_extent,
         observation.value.offset, definition.metrics.scroll_bar_minimum_thumb_extent);
      region : constant Interaction_Region := classify_region
        (geometry,
         (if self.orientation = Vertical then ev.wheel.y else ev.wheel.x),
         (if self.orientation = Vertical then ev.wheel.x else ev.wheel.y));
    begin
      if region = No_Region then settle; return; end if;
    end;
    case ev.wheel.unit is
      when Guiyom.Events.Scroll_Lines =>
        value := Prepared.line_offset(observation.value, movement);
      when Guiyom.Events.Logical_Distance =>
        value := Prepared.distance_offset(observation.value, movement);
    end case;
    if Prepared.try_set_offset(lease, observation, value, changed) and then
       changed and then self.manual_commit /= null
    then
      if not self.manual_commit(source, True) then
        raise Program_Error with "Manual scroll publication rejected after commit";
      end if;
    end if;
    settle;
  exception
    when e : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence(primary, e);
        begin
          settle;
        exception
          when cleanup : others => reraise_manual_failure(primary, cleanup);
        end;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end move_manual_wheel;

  overriding procedure on_mouse_wheel
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    token       : Guiyom.Widget.Lock_Token;
    orientation : Orientation_Kind;
    track_len   : Guiyom.Coord;
    cross_len   : Guiyom.Coord;
    dragging    : Boolean;
    movement    : Guiyom.Coord;
  begin
    if self.manual_commit /= null then
      move_manual_wheel(self, ev);
      return;
    end if;
    if not self.is_enabled then
      return;
    end if;

    self.acquire (token);
    begin
      orientation := self.orientation;
      track_len :=
        (if orientation = Vertical then self.height else self.width);
      cross_len :=
        (if orientation = Vertical then self.width else self.height);
      dragging := self.is_dragging;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    -- A drag owns its offset origin until release/reset. A wheel event must
    -- not move that origin underneath the next absolute drag mapping.
    if dragging then
      return;
    end if;

    movement :=
      (if orientation = Vertical then ev.wheel.delta_y
       elsif ev.wheel.delta_x /= 0 then ev.wheel.delta_x
       else ev.wheel.delta_y);
    if movement = 0 then
      return;
    end if;

    declare
      state : constant Guiyom.Widget.Scroll.Snapshot :=
        Guiyom.Widget.Scroll.get_snapshot (self.scroll_lease);
      definition : constant Guiyom.Theme.Definition := self.get_theme;
      geometry : constant Bar_Geometry := compute_bar_geometry
        (Guiyom.Widget.to_extent (track_len),
         Guiyom.Widget.to_extent (cross_len),
         definition.metrics.scroll_bar_extent,
         state.viewport_extent,
         state.content_extent,
         state.offset,
         definition.metrics.scroll_bar_minimum_thumb_extent);
      region : constant Interaction_Region := classify_region
        (geometry,
         (if orientation = Vertical then ev.wheel.y else ev.wheel.x),
         (if orientation = Vertical then ev.wheel.x else ev.wheel.y));
    begin
      if region = No_Region then
        return;
      end if;
    end;

    -- Scroll commits and observer callbacks run without holding Widget LCBS.
    -- Keep native line counts and logical distances in their original units.
    case ev.wheel.unit is
      when Guiyom.Events.Scroll_Lines =>
        Guiyom.Widget.Scroll.move_lines (self.scroll_lease, movement);
      when Guiyom.Events.Logical_Distance =>
        Guiyom.Widget.Scroll.move_distance (self.scroll_lease, movement);
    end case;
  end on_mouse_wheel;

  overriding procedure on_button_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    state          : Guiyom.Widget.Scroll.Snapshot;
    observed : Guiyom.Widget.Scroll.Prepared.Observation;
    allocation : Guiyom.Rect;
    unchanged : Boolean;
    definition     : Guiyom.Theme.Definition;
    scale          : Guiyom.Scale_Set;
    orientation    : Orientation_Kind;
    track_len      : Guiyom.Coord;
    cross_len      : Guiyom.Coord;
    pointer_major  : Guiyom.Coord;
    pointer_minor  : Guiyom.Coord;
    geometry       : Bar_Geometry;
    region         : Interaction_Region := No_Region;
    already_active    : Boolean := False;
    repeat_requested  : Boolean := False;
    repeat_deadline   : Ada.Real_Time.Time := Ada.Real_Time.Time_Last;
    repaint_needed    : Boolean := False;
    token             : Guiyom.Widget.Lock_Token;

    procedure clear_press_after_failure is
      cleanup_token : Guiyom.Widget.Lock_Token;
    begin
      Guiyom.Widget.acquire_pointer_context (self, pointer_context, cleanup_token, pointer_current);
      if not pointer_current then return; end if;
      begin
        self.hover_region   := No_Region;
        self.pressed_region := No_Region;
        self.is_dragging    := False;
        self.drag_start_v   := 0;
        self.drag_start_p   := 0;
        clear_repeat_locked (self);
      exception
        when others =>
          Guiyom.Widget.release (cleanup_token);
          raise;
      end;
      Guiyom.Widget.release (cleanup_token);
    end clear_press_after_failure;

    procedure retire_repeat_after_admission_failure is
      cleanup_token : Guiyom.Widget.Lock_Token;
    begin
      Guiyom.Widget.acquire_pointer_context (self, pointer_context, cleanup_token, pointer_current);
      if not pointer_current then return; end if;
      begin
        clear_repeat_locked (self);
      exception
        when others =>
          Guiyom.Widget.release (cleanup_token);
          raise;
      end;
      Guiyom.Widget.release (cleanup_token);
    end retire_repeat_after_admission_failure;
  begin
    if ev.button.which /= Guiyom.Events.Left or else not self.is_enabled then
      return;
    end if;

    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      allocation := self.get_geometry;
      definition := self.get_theme;
      scale := self.get_scales;
      observed := Guiyom.Widget.Scroll.Prepared.observe(self.scroll_lease);
      state := observed.value;
      already_active := self.is_dragging or else self.pressed_region /= No_Region;
      orientation := self.orientation;
      track_len :=
        (if orientation = Vertical then self.height else self.width);
      cross_len :=
        (if orientation = Vertical then self.width else self.height);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    if already_active then
      return;
    end if;

    geometry := compute_bar_geometry
      (Guiyom.Widget.to_extent (track_len),
       Guiyom.Widget.to_extent (cross_len),
       Guiyom.Widget.to_physical_extent
         (definition.metrics.scroll_bar_extent, scale.display_scale),
       state.viewport_extent,
       state.content_extent,
       state.offset,
       Guiyom.Widget.to_physical_extent
         (definition.metrics.scroll_bar_minimum_thumb_extent,
          scale.display_scale));
    pointer_major :=
      (if orientation = Vertical then ev.button.y else ev.button.x);
    pointer_minor :=
      (if orientation = Vertical then ev.button.x else ev.button.y);
    region := classify_region (geometry, pointer_major, pointer_minor);
    if region = No_Region then
      return;
    end if;

    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      if self.get_geometry = allocation and then self.get_theme.metrics = definition.metrics and then
         self.get_scales = scale and then
         Guiyom.Widget.Scroll.Prepared.try_set_offset
           (self.scroll_lease, observed, Guiyom.Coord(state.offset), unchanged) and then
         not self.is_dragging and then self.pressed_region = No_Region
      then
        self.pressed_region := region;
        self.hover_region   := region;
        if region = Thumb then
          self.is_dragging  := True;
          self.drag_start_v := Guiyom.Coord(state.offset);
          self.drag_start_p := pointer_major;
          repaint_needed := True;
        elsif is_repeat_region (region) then
          if region_can_move (state, region) then
            self.repeat_active        := True;
            self.repeat_pointer_valid := True;
            self.repeat_pointer_major := pointer_major;
            self.repeat_pointer_minor := pointer_minor;
            self.repeat_next_at :=
              Ada.Real_Time.Clock +
                Ada.Real_Time.To_Time_Span (INITIAL_REPEAT_DELAY);
            repeat_requested := True;
          end if;
          repaint_needed := is_arrow_region (region);
        end if;
      else
        region := No_Region;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if region = No_Region then
      return;
    end if;

    begin
      if not commit_pointer_offset
        (self, pointer_context, observed.value, observed.revision, allocation, definition.metrics, scale,
         region_target(state, region), region, region = Thumb,
         (if region = Thumb then Guiyom.Coord(state.offset) else 0),
         (if region = Thumb then pointer_major else 0))
      then
        clear_press_after_failure;
        return;
      end if;

      if repeat_requested then
        declare
          next_state_current : Boolean;
          next_state : constant Guiyom.Widget.Scroll.Snapshot := current_scroll_snapshot
            (self, pointer_context, allocation, definition.metrics, scale, next_state_current);
          next_geometry : constant Bar_Geometry := compute_bar_geometry
            (Guiyom.Widget.to_extent (track_len),
             Guiyom.Widget.to_extent (cross_len),
             Guiyom.Widget.to_physical_extent
               (definition.metrics.scroll_bar_extent, scale.display_scale),
             next_state.viewport_extent,
             next_state.content_extent,
             next_state.offset,
             Guiyom.Widget.to_physical_extent
               (definition.metrics.scroll_bar_minimum_thumb_extent,
                scale.display_scale));
          next_region : constant Interaction_Region :=
            classify_region (next_geometry, pointer_major, pointer_minor);
          still_eligible : constant Boolean :=
            next_region = region and then region_can_move (next_state, region);
        begin
          if not next_state_current then return; end if;
          -- Do not keep a 400 ms deadline armed if the immediate action already
          -- reached an endpoint or moved the thumb under the held track point.
          -- Revalidate the local press ownership after releasing Scroll state
          -- so a concurrent release/reset cannot re-arm stale temporal work.
          Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
          begin
            repeat_requested :=
              still_eligible and then
              self.repeat_active and then
              self.pressed_region = region;
            if repeat_requested then
              repeat_deadline := self.repeat_next_at;
            elsif self.repeat_active and then
                  self.pressed_region = region and then
                  not still_eligible
            then
              self.repeat_pointer_valid := False;
            end if;
          exception
            when others =>
              Guiyom.Widget.release (token);
              raise;
          end;
          Guiyom.Widget.release (token);
        end;
      end if;

      if repeat_requested and then
         not self.request_temporal_deadline (repeat_deadline)
      then
        -- Scheduling rejection is recoverable: keep the immediate action and
        -- ordinary pressed ownership, but do not leave a repeat obligation
        -- that can never receive its semantic deadline.
        retire_repeat_after_admission_failure;
      end if;

      if repaint_needed then
        self.repaint;
      end if;
    exception
      when others =>
        -- Keep the movement/repaint/scheduling failure primary. Interaction
        -- cleanup is bounded and best-effort; a secondary LCBS cleanup failure
        -- must not replace the first causative error.
        begin
          clear_press_after_failure;
        exception
          when others => null;
        end;
        raise;
    end;
  end on_button_press;

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    repaint_needed : Boolean := False;
    token          : Guiyom.Widget.Lock_Token;
  begin
    if ev.button.which /= Guiyom.Events.Left then
      return;
    end if;

    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      repaint_needed := self.is_dragging or else
        is_arrow_region (self.pressed_region);
      self.pressed_region := No_Region;
      self.is_dragging    := False;
      self.drag_start_v   := 0;
      self.drag_start_p   := 0;
      clear_repeat_locked (self);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if repaint_needed then
      self.repaint;
    end if;
  end on_button_release;

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean)
  is
  begin
    if scope in Guiyom.Widget.Pointer_Input | Guiyom.Widget.All_Input then
      repaint_needed := repaint_needed or self.is_dragging or self.pressed_region /= No_Region or self.hover_region /= No_Region;
      self.hover_region := No_Region;
      self.pressed_region := No_Region;
      self.is_dragging := False;
      self.drag_start_v := 0;
      self.drag_start_p := 0;
      clear_repeat_locked (self);
    end if;
  end on_input_retired_locked;

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    pragma unreferenced (ev);
    repaint_needed : Boolean := False;
    token          : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      repaint_needed := has_hover_feedback (self.hover_region);
      self.hover_region := No_Region;
      if self.repeat_active then
        self.repeat_pointer_valid := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if repaint_needed then
      self.repaint;
    end if;
  end on_mouse_leave;

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    allocation : Guiyom.Rect;
    captured_definition : Guiyom.Theme.Definition;
    captured_scale : Guiyom.Scale_Set;
    captured_scroll : Guiyom.Widget.Scroll.Prepared.Observation;
    orientation   : Orientation_Kind;
    drag_start_p  : Guiyom.Coord;
    drag_start_v  : Guiyom.Coord;
    track_len     : Guiyom.Coord;
    cross_len     : Guiyom.Coord;
    dragging        : Boolean;
    repeating       : Boolean;
    resume_repeat   : Boolean := False;
    repeat_deadline : Ada.Real_Time.Time := Ada.Real_Time.Time_Last;
    token           : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      allocation := self.get_geometry;
      captured_definition := self.get_theme;
      captured_scale := self.get_scales;
      captured_scroll := Guiyom.Widget.Scroll.Prepared.observe(self.scroll_lease);
      dragging    := self.is_dragging;
      repeating   := self.repeat_active;
      orientation := self.orientation;
      drag_start_p := self.drag_start_p;
      drag_start_v := self.drag_start_v;
      track_len :=
        (if orientation = Vertical then self.height else self.width);
      cross_len :=
        (if orientation = Vertical then self.width else self.height);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not dragging then
      declare
        state : constant Guiyom.Widget.Scroll.Snapshot := captured_scroll.value;
        definition : constant Guiyom.Theme.Definition := captured_definition;
        scale : constant Guiyom.Scale_Set := captured_scale;
        geometry : constant Bar_Geometry := compute_bar_geometry
          (Guiyom.Widget.to_extent (track_len),
           Guiyom.Widget.to_extent (cross_len),
           Guiyom.Widget.to_physical_extent
             (definition.metrics.scroll_bar_extent, scale.display_scale),
           state.viewport_extent,
           state.content_extent,
           state.offset,
           Guiyom.Widget.to_physical_extent
             (definition.metrics.scroll_bar_minimum_thumb_extent,
              scale.display_scale));
        pointer_major : constant Guiyom.Coord :=
          (if orientation = Vertical then ev.motion.y else ev.motion.x);
        pointer_minor : constant Guiyom.Coord :=
          (if orientation = Vertical then ev.motion.x else ev.motion.y);
        region : constant Interaction_Region :=
          classify_region (geometry, pointer_major, pointer_minor);
        previous : Interaction_Region;
        was_pointer_valid : Boolean := False;
        repaint_needed : Boolean := False;
        unchanged : Boolean;
          begin
        Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
        begin
          if self.get_geometry /= allocation or else
             self.get_theme.metrics /= captured_definition.metrics or else
             self.get_scales /= captured_scale or else
             not Guiyom.Widget.Scroll.Prepared.try_set_offset
               (self.scroll_lease, captured_scroll,
                Guiyom.Coord(captured_scroll.value.offset), unchanged)
          then
            Guiyom.Widget.release(token);
            return;
          end if;
          previous := self.hover_region;
          self.hover_region := region;
          if repeating and then self.repeat_active then
            was_pointer_valid := self.repeat_pointer_valid;
            self.repeat_pointer_valid :=
              region = self.pressed_region and then
              is_repeat_region (region) and then
              region_can_move (state, region);
            self.repeat_pointer_major := pointer_major;
            self.repeat_pointer_minor := pointer_minor;
            resume_repeat :=
              self.repeat_pointer_valid and then not was_pointer_valid;
            if resume_repeat then
              repeat_deadline := self.repeat_next_at;
            end if;
          end if;
          repaint_needed := previous /= region and then
            (has_hover_feedback (previous) or else
             has_hover_feedback (region));
        exception
          when others =>
            Guiyom.Widget.release (token);
            raise;
        end;
        Guiyom.Widget.release (token);

        if resume_repeat and then
           not self.request_temporal_deadline (repeat_deadline)
        then
          Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
          begin
            clear_repeat_locked (self);
          exception
            when others =>
              Guiyom.Widget.release (token);
              raise;
          end;
          Guiyom.Widget.release (token);
        end if;

        if repaint_needed then
          self.repaint;
        end if;
      end;
      return;
    end if;

    -- Use the copied immutable observation for calculation. The final conditional
    -- commit uses the established root-before-Scroll order; notifications
    -- run only after both owners have been released.
    begin
      declare
        observed : constant Guiyom.Widget.Scroll.Prepared.Observation := captured_scroll;
        state : constant Guiyom.Widget.Scroll.Snapshot := observed.value;
        definition : constant Guiyom.Theme.Definition := captured_definition;
        metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
        scale      : constant Guiyom.Scale_Set := captured_scale;
        minimum_thumb : constant Guiyom.Extent :=
          Guiyom.Widget.to_physical_extent
            (metrics.scroll_bar_minimum_thumb_extent, scale.display_scale);
        requested_thickness : constant Guiyom.Extent :=
          Guiyom.Widget.to_physical_extent
            (metrics.scroll_bar_extent, scale.display_scale);
        track_extent : constant Guiyom.Extent :=
          Guiyom.Widget.to_extent (track_len);
        cross_extent : constant Guiyom.Extent :=
          Guiyom.Widget.to_extent (cross_len);
        geometry : constant Bar_Geometry := compute_bar_geometry
          (track_extent,
           cross_extent,
           requested_thickness,
           state.viewport_extent,
           state.content_extent,
           Guiyom.Extent(drag_start_v),
           minimum_thumb);
        curr_p : constant Guiyom.Coord :=
          (if orientation = Vertical then ev.motion.y else ev.motion.x);
        delta_p      : Guiyom.Coord;
        magnitude    : Guiyom.Extent;
        scroll_range : Guiyom.Extent;
        start_offset : Guiyom.Extent;
        mapped_delta : Guiyom.Extent;
        target_offset : Guiyom.Extent;
      begin
        if state.content_extent > state.viewport_extent and then
           geometry.travel_extent /= 0
        then
          scroll_range := state.content_extent - state.viewport_extent;
          delta_p := clamped_pointer_delta
            (curr_p, drag_start_p, geometry.travel_extent);
          magnitude :=
            (if delta_p < 0 then Guiyom.Extent(-delta_p)
             else Guiyom.Extent(delta_p));
          mapped_delta := multiply_divide_floor
            (magnitude, scroll_range, geometry.travel_extent);

          if drag_start_v <= 0 then
            start_offset := 0;
          else
            start_offset := Guiyom.Extent'min
              (Guiyom.Extent(drag_start_v), scroll_range);
          end if;

          if delta_p < 0 then
            if mapped_delta >= start_offset then
              target_offset := 0;
            else
              target_offset := start_offset - mapped_delta;
            end if;
          elsif mapped_delta >= scroll_range - start_offset then
            target_offset := scroll_range;
          else
            target_offset := start_offset + mapped_delta;
          end if;

          declare
            accepted : constant Boolean := commit_pointer_offset
              (self, pointer_context, observed.value, observed.revision, allocation, metrics, scale,
               Guiyom.Coord(target_offset), Thumb, True, drag_start_v, drag_start_p);
            pragma Unreferenced(accepted);
          begin null; end;
        end if;
      end;

    end;
  end on_mouse_motion;

  overriding procedure on_pointer_repeat_tick
    (self : in out Object; context : Guiyom.Widget.Pointer_Context)
  is
    now            : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
    due            : Boolean := False;
    pointer_valid  : Boolean := False;
    enabled        : Boolean := False;
    still_active    : Boolean := False;
    renew_repeat    : Boolean := False;
    repeat_deadline : Ada.Real_Time.Time := Ada.Real_Time.Time_Last;
    rearm_early     : Boolean := False;
    orientation     : Orientation_Kind := Vertical;
    pressed_region : Interaction_Region := No_Region;
    pointer_major  : Guiyom.Coord := 0;
    pointer_minor  : Guiyom.Coord := 0;
    track_len      : Guiyom.Coord := 0;
    cross_len      : Guiyom.Coord := 0;
    token          : Guiyom.Widget.Lock_Token;
    pointer_current : Boolean;
    allocation : Guiyom.Rect := (others => 0);
    captured_definition : Guiyom.Theme.Definition;
    captured_scale : Guiyom.Scale_Set;
    captured_scroll : Guiyom.Widget.Scroll.Prepared.Observation;

    procedure retire_repeat_after_failure is
      cleanup_token : Guiyom.Widget.Lock_Token;
    begin
      Guiyom.Widget.acquire_pointer_context
        (self, context, cleanup_token, pointer_current);
      if not pointer_current then
        return;
      end if;
      begin
        clear_repeat_locked (self);
      exception
        when others =>
          Guiyom.Widget.release (cleanup_token);
          raise;
      end;
      Guiyom.Widget.release (cleanup_token);
    end retire_repeat_after_failure;
  begin
    -- Snapshot and advance the deadline under LCBS. Scalar offset admission
    -- later reacquires root before the Scroll owner, without notification. Normal frame jitter stays on the 50 ms cadence;
    -- a tick late by a full interval or more coalesces missed periods to one.
    Guiyom.Widget.acquire_pointer_context
      (self, context, token, pointer_current);
    if not pointer_current then
      return;
    end if;
    begin
      allocation := self.get_geometry;
      captured_definition := self.get_theme;
      captured_scale := self.get_scales;
      captured_scroll := Guiyom.Widget.Scroll.Prepared.observe(self.scroll_lease);
      enabled        := self.enabled;
      pressed_region := self.pressed_region;
      if enabled and then self.repeat_active and then
         is_repeat_region (pressed_region)
      then
        pointer_valid   := self.repeat_pointer_valid;
        repeat_deadline := self.repeat_next_at;

        if pointer_valid and then now < self.repeat_next_at then
          -- A Window-local temporal callback may eventually be shared by
          -- multiple purposes. Preserve this control's later deadline if an
          -- earlier purpose woke the Window first.
          rearm_early := True;
        elsif now >= self.repeat_next_at then
          due            := True;
          orientation    := self.orientation;
          pointer_major  := self.repeat_pointer_major;
          pointer_minor  := self.repeat_pointer_minor;
          track_len :=
            (if orientation = Vertical then self.height else self.width);
          cross_len :=
            (if orientation = Vertical then self.width else self.height);
          declare
            cadence_deadline : constant Ada.Real_Time.Time :=
              self.repeat_next_at +
                Ada.Real_Time.To_Time_Span (REPEAT_INTERVAL);
          begin
            -- Preserve the 50 ms cadence across ordinary wakeup jitter. If the
            -- Window opportunity is late by a full interval or more, coalesce
            -- missed periods instead of replaying a catch-up burst.
            self.repeat_next_at :=
              (if cadence_deadline <= now
               then now + Ada.Real_Time.To_Time_Span (REPEAT_INTERVAL)
               else cadence_deadline);
            repeat_deadline := self.repeat_next_at;
          end;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not due then
      if rearm_early and then
         not self.request_temporal_deadline (repeat_deadline)
      then
        retire_repeat_after_failure;
      end if;
      return;
    end if;

    begin
      if pointer_valid then
        declare
          observed : constant Guiyom.Widget.Scroll.Prepared.Observation := captured_scroll;
          state : constant Guiyom.Widget.Scroll.Snapshot := observed.value;
          definition : constant Guiyom.Theme.Definition := captured_definition;
          scale : constant Guiyom.Scale_Set := captured_scale;
          geometry : constant Bar_Geometry := compute_bar_geometry
            (Guiyom.Widget.to_extent (track_len),
             Guiyom.Widget.to_extent (cross_len),
             Guiyom.Widget.to_physical_extent
               (definition.metrics.scroll_bar_extent, scale.display_scale),
             state.viewport_extent,
             state.content_extent,
             state.offset,
             Guiyom.Widget.to_physical_extent
               (definition.metrics.scroll_bar_minimum_thumb_extent,
                scale.display_scale));
          current_region : constant Interaction_Region :=
            classify_region (geometry, pointer_major, pointer_minor);
        begin
          if current_region = pressed_region and then
             region_can_move (state, pressed_region)
          then
            if commit_pointer_offset
              (self, context, observed.value, observed.revision, allocation, definition.metrics, scale,
               region_target(state, pressed_region), pressed_region, False,
               repeating => True, major => pointer_major, minor => pointer_minor)
            then
            declare
              next_state_current : Boolean;
              next_state : constant Guiyom.Widget.Scroll.Snapshot := current_scroll_snapshot
                (self, context, allocation, definition.metrics, scale, next_state_current);
              next_geometry : constant Bar_Geometry := compute_bar_geometry
                (Guiyom.Widget.to_extent (track_len),
                 Guiyom.Widget.to_extent (cross_len),
                 Guiyom.Widget.to_physical_extent
                   (definition.metrics.scroll_bar_extent, scale.display_scale),
                 next_state.viewport_extent,
                 next_state.content_extent,
                 next_state.offset,
                 Guiyom.Widget.to_physical_extent
                   (definition.metrics.scroll_bar_minimum_thumb_extent,
                    scale.display_scale));
              next_region : constant Interaction_Region :=
                classify_region
                  (next_geometry, pointer_major, pointer_minor);
            begin
              if not next_state_current then return; end if;
              renew_repeat :=
                next_region = pressed_region and then
                region_can_move (next_state, pressed_region);
            end;
            else
              -- A competing offset/range mutation superseded this observation.
              -- Preserve one ordinary future opportunity, never replay this one.
              renew_repeat := True;
            end if;
          end if;
        end;
      end if;

      -- Revalidate ownership before renewing the absolute Window deadline. A
      -- release/reset that ran earlier in this same UI sequence wins.
      Guiyom.Widget.acquire_pointer_context
        (self, context, token, pointer_current);
      if not pointer_current then
        return;
      end if;
      begin
        still_active :=
          self.enabled and then
          self.repeat_active and then
          self.pressed_region = pressed_region;

        if still_active and then not renew_repeat and then
           self.repeat_pointer_major = pointer_major and then
           self.repeat_pointer_minor = pointer_minor
        then
          -- No repeat deadline is renewed while the pointer is outside,
          -- the thumb has reached a held track position, or the range endpoint
          -- has been reached. A later pointer motion can re-admit the bounded
          -- deadline without discarding capture ownership.
          self.repeat_pointer_valid := False;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      if still_active and then renew_repeat and then
         not self.request_temporal_deadline (repeat_deadline)
      then
        retire_repeat_after_failure;
      end if;
    exception
      when others =>
        -- A repeat-time failure must not leave a hidden temporal obligation.
        -- Preserve the primary failure and retire only the local repeat state.
        begin
          retire_repeat_after_failure;
        exception
          when others => null;
        end;
        raise;
    end;
  end on_pointer_repeat_tick;

  overriding procedure on_temporal_detached_locked (self : in out Object) is
  begin
    self.hover_region   := No_Region;
    self.pressed_region := No_Region;
    self.is_dragging    := False;
    self.drag_start_v   := 0;
    self.drag_start_p   := 0;
    clear_repeat_locked (self);
  end on_temporal_detached_locked;

  overriding procedure on_destroying (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.hover_region   := No_Region;
      self.pressed_region := No_Region;
      self.is_dragging    := False;
      self.drag_start_v   := 0;
      self.drag_start_p   := 0;
      clear_repeat_locked (self);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    Guiyom.Widget.Scroll.detach
      (self.scroll_lease,
       Guiyom.Widget.Widget_Access'(self'unchecked_access));
  end on_destroying;

  overriding function owned_resources_ready_for_finalize
    (self : in out Object) return Boolean is
  begin
    return Guiyom.Widget.Scroll.observer_detached
      (self.scroll_lease, Guiyom.Widget.Widget_Access'(self'unchecked_access));
  end owned_resources_ready_for_finalize;

end Guiyom.Widget.Scroll_Bar;
