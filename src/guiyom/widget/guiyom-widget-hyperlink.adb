-- ============================================================================
-- guiyom-widget-hyperlink.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;

package body Guiyom.Widget.Hyperlink is

  use type Guiyom.Widget.Label.Label_Access;

  MINIMUM_TARGET_EXTENT : constant Guiyom.Extent := 24;

  procedure initialize_composition
    (self : in out Object'class;
     text : String)
  is
    widget   : Guiyom.Widget.Widget_Access := null;
    attached : Boolean := False;
  begin
    if self.inner_label /= null then
      raise Program_Error with
        "Guiyom.Widget.Hyperlink: Hyperlink is already initialized";
    end if;

    self.inner_label := Guiyom.Widget.Label.create (text);
    self.inner_label.set_hit_test_enabled (False);
    self.inner_label.set_underline (True);
    self.inner_label.set_visible (True);

    self.set_focusable (True);
    self.set_visible (True);

    widget := Guiyom.Widget.Widget_Access(self.inner_label);
    self.add_child (widget);
    attached := True;
  exception
    when failure : others =>
      declare
        primary_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
      begin
        Ada.Exceptions.save_occurrence (primary_error, failure);

        if not attached and then self.inner_label /= null and then
           self.inner_label.get_parent = null
        then
          widget := Guiyom.Widget.Widget_Access(self.inner_label);
          begin
            Guiyom.Widget.destroy (widget);
            self.inner_label := Guiyom.Widget.Label.Label_Access(widget);
          exception
            when error : others =>
              Ada.Exceptions.save_occurrence (cleanup_error, error);
              cleanup_failed := True;
          end;
        end if;

        if cleanup_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "Hyperlink initialization cleanup failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
        end if;

        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end initialize_composition;

  function create (text : String) return Hyperlink_Access
  is
    self         : Hyperlink_Access := null;
    self_widget  : Guiyom.Widget.Widget_Access := null;
    label_widget : Guiyom.Widget.Widget_Access := null;
  begin
    self := new Object;
    initialize_composition (self.all, text);
    return self;
  exception
    when failure : others =>
      declare
        primary_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;

        procedure remember_cleanup
          (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.save_occurrence (cleanup_error, error);
            cleanup_failed := True;
          end if;
        end remember_cleanup;
      begin
        Ada.Exceptions.save_occurrence (primary_error, failure);

        if self /= null then
          if self.inner_label /= null and then
             self.inner_label.get_parent = null
          then
            label_widget := Guiyom.Widget.Widget_Access(self.inner_label);
            begin
              Guiyom.Widget.destroy (label_widget);
            exception
              when error : others =>
                remember_cleanup (error);
            end;
            self.inner_label := Guiyom.Widget.Label.Label_Access(label_widget);
          end if;

          self_widget := Guiyom.Widget.Widget_Access(self);
          begin
            Guiyom.Widget.destroy (self_widget);
          exception
            when error : others =>
              remember_cleanup (error);
          end;
          self := Hyperlink_Access(self_widget);
        end if;

        if cleanup_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "Hyperlink construction cleanup failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
        end if;

        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end create;

  procedure set_activation_handler
    (self      : in out Object;
     handler   : Activation_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.activation_callback := handler;
      self.activation_data    := user_data;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_activation_handler;

  overriding procedure on_clicked (self : in out Object)
  is
    handler   : Activation_Handler;
    user_data : System.Address;
    token     : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      handler   := self.activation_callback;
      user_data := self.activation_data;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if self.is_enabled and then handler /= null then
      handler (self'unchecked_access, user_data);
    end if;
  end on_clicked;

  procedure set_text
    (self : in out Object;
     text : String) is
  begin
    self.inner_label.set_text (text);
  end set_text;

  function link_state_locked
    (self : in out Object) return Guiyom.Theme.Visual_State is
  begin
    return (if not self.is_enabled then Guiyom.Theme.Disabled
            elsif self.is_pressed then Guiyom.Theme.Pressed
            elsif self.is_hovered then Guiyom.Theme.Hovered
            else Guiyom.Theme.Normal);
  end link_state_locked;

  function resolve_layout_parameters
    (scales : Guiyom.Scale_Set) return Layout_Parameters is
  begin
    return (minimum_target => Guiyom.Widget.to_physical_extent
      (MINIMUM_TARGET_EXTENT, scales.display_scale));
  end resolve_layout_parameters;

  function intrinsic_measurement
    (parameters : Layout_Parameters;
     label_result : Guiyom.Measure_Result) return Guiyom.Measure_Result is
  begin
    return
      (minimum =>
         (width => Guiyom.Extent'max
            (parameters.minimum_target, label_result.minimum.width),
          height => Guiyom.Extent'max
            (parameters.minimum_target, label_result.minimum.height)),
       preferred =>
         (width => Guiyom.Extent'max
            (parameters.minimum_target, label_result.preferred.width),
          height => Guiyom.Extent'max
            (parameters.minimum_target, label_result.preferred.height)));
  end intrinsic_measurement;

  function label_allocation
    (allocation : Guiyom.Rect;
     label_size : Guiyom.Size) return Guiyom.Rect
  is
    allocated_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.width);
    allocated_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.height);
    child_width : constant Guiyom.Extent :=
      Guiyom.Extent'min (allocated_width, label_size.width);
    child_height : constant Guiyom.Extent :=
      Guiyom.Extent'min (allocated_height, label_size.height);
  begin
    return
      (x => Guiyom.Coord((allocated_width - child_width) / 2),
       y => Guiyom.Coord((allocated_height - child_height) / 2),
       width => Guiyom.Coord(child_width),
       height => Guiyom.Coord(child_height));
  end label_allocation;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    parameters : constant Layout_Parameters :=
      resolve_layout_parameters (self.get_scales);
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    self.inner_label.measure (constraints);
    return intrinsic_measurement
      (parameters, self.inner_label.get_measure_result);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect) is
  begin
    self.inner_label.arrange
      (label_allocation
         (allocated_rect, self.inner_label.get_measure_result.preferred));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    enabled    : constant Boolean := self.is_enabled;
    state      : constant Guiyom.Theme.Visual_State :=
      link_state_locked (self);
    width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_width);
    height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_height);
    focus_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_width, scale.display_scale);
    focus_offset : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_offset, scale.display_scale);
    requested_radius : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_corner_radius, scale.display_scale);
  begin
    if not self.is_visible then
      return;
    end if;

    if self.prepared_cache_valid then
      if self.prepared_color /= palette.link_fg(state) then
        raise Program_Error with
          "Guiyom.Hyperlink: stale prepared color cannot be drawn";
      end if;
    else
      self.inner_label.set_text_color (palette.link_fg(state));
    end if;

    if enabled and then self.is_focus_visible and then
       width > 0 and then
       height > 0 and then
       focus_width > 0
    then
      declare
        ring : constant Guiyom.Rect := Guiyom.Widget.expand_focus_rectangle
          ((0, 0, width, height), focus_offset);
        half_minor : constant Guiyom.Extent :=
          Guiyom.Extent'min (ring.width, ring.height) / 2;
        ring_radius : constant Guiyom.Extent :=
          Guiyom.Extent'min
          (requested_radius, Guiyom.Extent'min (width, height) / 2) +
          focus_offset;
        ring_stroke : constant Guiyom.Extent :=
          Guiyom.Extent'min (focus_width, half_minor);
      begin
        if ring_stroke > 0 then
          batch.commands.append
            (Guiyom.Render_Commands.Command'
               (action          => Guiyom.Render_Commands.Round_Rect,
                rrx             => ring.x,
                rry             => ring.y,
                rrw             => ring.width,
                rrh             => ring.height,
                rr_radius       => Guiyom.Coord(ring_radius),
                rr_fill_color   => Guiyom.COLOR_TRANSPARENT,
                rr_border_color => palette.focus_ring,
                rr_border_width => Guiyom.Coord(ring_stroke)));
        end if;
      end;
    end if;

    self.draw_visible_children (batch);
  end on_draw;

end Guiyom.Widget.Hyperlink;
