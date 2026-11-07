-- ============================================================================
-- guiyom-widget-check_box.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
package body Guiyom.Widget.Check_Box is

  function create (text : String) return Check_Box_Access
  is
    self : constant Check_Box_Access := new Object;
  begin
    self.inner_label := Guiyom.Widget.Label.create (text);
    self.inner_label.set_hit_test_enabled (False);
    self.set_focusable (True);
    self.set_visible (True);
    self.add_child (Guiyom.Widget.Widget_Access(self.inner_label));
    return self;
  exception
    when failure : others =>
      declare
        label_owner : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(self.inner_label);
        owner : Guiyom.Widget.Widget_Access;
        label_settled : Boolean := True;
      begin
        -- add_child can fail after attachment. Destroy the Label first:
        -- Widget.destroy detaches it before consuming its owning token.
        -- Never infer transfer solely from add_child returning normally.
        if label_owner /= null then
          begin
            Guiyom.Widget.destroy (label_owner);
          exception
            when others =>
              label_settled := False;
          end;
          label_settled := label_settled and then label_owner = null;
        end if;

        if label_settled then
          self.inner_label := null;
          owner := Guiyom.Widget.Widget_Access(self);
          begin
            Guiyom.Widget.destroy (owner);
          exception
            when others => null;
          end;
        end if;
        -- If Label teardown raised or retained its token, do not retry it
        -- indirectly through owner teardown. Cleanup uncertainty can retain
        -- this unpublished allocation; the original failure still wins.
        -- A failed or unconsumed owner teardown is likewise not retried.
        Ada.Exceptions.reraise_occurrence (failure);
      end;
  end create;

  overriding function on_measure
    (self : in out Object;
     constraints : Guiyom.Measure_Constraints) return Guiyom.Measure_Result
  is
    parameters : constant Guiyom.Widget.Check_Radio_Layout.Layout_Parameters :=
      Guiyom.Widget.Check_Radio_Layout.resolve_layout_parameters
        (self.get_theme, self.get_scales);
  begin
    self.inner_label.measure
      (Guiyom.Widget.loose_constraints
         (constraints, parameters.horizontal_inset, parameters.vertical_inset));
    return Guiyom.Widget.Check_Radio_Layout.intrinsic_measurement
      (parameters, self.inner_label.get_measure_result);
  end on_measure;

  overriding procedure on_arrange
    (self : in out Object; allocated_rect : Guiyom.Rect)
  is
    parameters : constant Guiyom.Widget.Check_Radio_Layout.Layout_Parameters :=
      Guiyom.Widget.Check_Radio_Layout.resolve_layout_parameters
        (self.get_theme, self.get_scales);
  begin
    self.inner_label.arrange
      (Guiyom.Widget.Check_Radio_Layout.label_allocation
         (parameters, allocated_rect, self.inner_label.get_measure_result.preferred));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    theme      : constant Guiyom.Theme.Palette := definition.palette;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    indicator  : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.indicator_extent, scale.display_scale);
    padding_x : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_horizontal, scale.display_scale);
    border_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Widget.resolve_border_width
           (Guiyom.Widget.Object(self).border_policy,
            metrics.control_border_width), scale.display_scale);
    corner_radius : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_corner_radius, scale.display_scale);
    focus_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_width, scale.display_scale);
    focus_offset : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_offset, scale.display_scale);
    box_x : constant Guiyom.Coord := Guiyom.Coord(padding_x);
    box_y : constant Guiyom.Coord :=
      (self.get_height - Guiyom.Coord(indicator)) / 2;
    radius : constant Guiyom.Extent := Guiyom.Extent'min
      (corner_radius, indicator / 4);
    enabled : constant Boolean := self.is_enabled;
    state : constant Guiyom.Theme.Visual_State :=
      (if not enabled then Guiyom.Theme.Disabled
       elsif self.is_pressed then Guiyom.Theme.Pressed
       elsif self.is_hovered then Guiyom.Theme.Hovered
       else Guiyom.Theme.Normal);
    bg_color     : Guiyom.Color_RGBA;
    border_color : Guiyom.Color_RGBA;
  begin
    if not self.is_visible then
      return;
    end if;

    bg_color :=  (theme.Control_Bg(state));
    border_color := Guiyom.Widget.resolve_border_color
      (Guiyom.Widget.Object(self).border_policy, theme.Border);

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action          => Guiyom.Render_Commands.Inset_Round_Rect,
          rrx             => box_x,
          rry             => box_y,
          rrw             => Guiyom.Coord(indicator),
          rrh             => Guiyom.Coord(indicator),
          rr_radius       => Guiyom.Coord(radius),
          rr_fill_color   => bg_color,
          rr_border_color => border_color,
          rr_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width
               (Guiyom.Widget.Object(self).border_policy, border_width))));

    if self.is_checked and then indicator > 0 then
      declare
        mark_width : constant Guiyom.Extent :=
          Guiyom.Extent'max
            (1,
             Guiyom.Extent'min
               (Guiyom.Extent'max (1, indicator / 8),
                Guiyom.Widget.to_physical_extent (2, scale.display_scale)));
        mark_color : constant Guiyom.Color_RGBA :=
          theme.Control_Fg(state);
        left_x : constant Guiyom.Coord :=
          box_x + Guiyom.Coord
            (Guiyom.Widget.saturating_multiply (indicator, 3) / 16);
        left_y : constant Guiyom.Coord :=
          box_y + Guiyom.Coord
            (Guiyom.Widget.saturating_multiply (indicator, 8) / 16);
        joint_x : constant Guiyom.Coord :=
          box_x + Guiyom.Coord
            (Guiyom.Widget.saturating_multiply (indicator, 7) / 16);
        joint_y : constant Guiyom.Coord :=
          box_y + Guiyom.Coord
            (Guiyom.Widget.saturating_multiply (indicator, 12) / 16);
        right_x : constant Guiyom.Coord :=
          box_x + Guiyom.Coord
            (Guiyom.Widget.saturating_multiply (indicator, 13) / 16);
        right_y : constant Guiyom.Coord :=
          box_y + Guiyom.Coord
            (Guiyom.Widget.saturating_multiply (indicator, 5) / 16);
      begin
        batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action     => Guiyom.Render_Commands.Line,
              line_x1    => left_x,
              line_y1    => left_y,
              line_x2    => joint_x,
              line_y2    => joint_y,
              line_color => mark_color,
              line_width => Guiyom.Coord(mark_width)));

        batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action     => Guiyom.Render_Commands.Line,
              line_x1    => joint_x,
              line_y1    => joint_y,
              line_x2    => right_x,
              line_y2    => right_y,
              line_color => mark_color,
              line_width => Guiyom.Coord(mark_width)));
      end;
    end if;

    if enabled and then self.is_focus_visible and then
       indicator > 0 and then
       focus_width > 0
    then
      declare
        ring : constant Guiyom.Rect := Guiyom.Widget.expand_focus_rectangle
          ((box_x, box_y, indicator, indicator), focus_offset);
        half_minor : constant Guiyom.Extent :=
          Guiyom.Extent'min (ring.width, ring.height) / 2;
        ring_radius : constant Guiyom.Extent :=
          radius + focus_offset;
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
                rr_border_color => theme.Focus_Ring,
                rr_border_width => Guiyom.Coord(ring_stroke)));
        end if;
      end;
    end if;

    self.draw_visible_children (batch);
  end on_draw;

  function prepared_owned_label (self : not null Check_Box_Access)
  return Guiyom.Widget.Label.Label_Access is (self.inner_label);

  function read_prepared_cache (self : not null Check_Box_Access)
  return Guiyom.Widget.Check_Radio_Layout.Cache_Stamp is (self.prepared_cache);

  procedure write_prepared_cache
    (self : not null Check_Box_Access; value : Guiyom.Widget.Check_Radio_Layout.Cache_Stamp) is
  begin
    self.prepared_cache := value;
  end write_prepared_cache;

end Guiyom.Widget.Check_Box;
