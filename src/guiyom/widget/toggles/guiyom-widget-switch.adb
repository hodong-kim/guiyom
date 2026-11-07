-- ============================================================================
-- guiyom-widget-switch.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
package body Guiyom.Widget.Switch is

  function create (text : String := "") return Switch_Access
  is
    self : constant Switch_Access := new Object;
  begin
    self.inner_label := Guiyom.Widget.Label.create (text);
    self.inner_label.set_hit_test_enabled (False);
    self.inner_label.set_visible (True);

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

  procedure set_text
    (self : in out Object;
     text  : String) is
  begin
    self.inner_label.set_text (text);
    self.repaint;
  end set_text;

  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Guiyom.Widget.Check_Radio_Layout.Layout_Parameters
  is
    track_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (definition.metrics.indicator_extent, scales.display_scale);
    -- Keep the established logical track width: twice the indicator extent.
    track_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Widget.saturating_multiply
           (definition.metrics.indicator_extent, 2), scales.display_scale);
    spacing : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (definition.metrics.control_spacing, scales.display_scale);
    padding_x : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (definition.metrics.control_padding_horizontal, scales.display_scale);
    padding_y : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (definition.metrics.control_padding_vertical, scales.display_scale);
  begin
    return
      (horizontal_inset => Guiyom.Widget.saturating_add
         (Guiyom.Widget.saturating_add
            (Guiyom.Widget.saturating_multiply (padding_x, 2), track_width),
          spacing),
       vertical_inset => Guiyom.Widget.saturating_multiply (padding_y, 2),
       indicator => track_height,
       label_x => Guiyom.Widget.saturating_add
         (Guiyom.Widget.saturating_add (padding_x, track_width), spacing));
  end resolve_layout_parameters;

  overriding function on_measure
    (self : in out Object;
     constraints : Guiyom.Measure_Constraints) return Guiyom.Measure_Result
  is
    parameters : constant Guiyom.Widget.Check_Radio_Layout.Layout_Parameters :=
      resolve_layout_parameters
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
      resolve_layout_parameters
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
    track_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.indicator_extent, scale.display_scale);
    logical_track_width : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (metrics.indicator_extent, 2);
    track_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (logical_track_width, scale.display_scale);
    padding_x : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_horizontal, scale.display_scale);
    border_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Widget.resolve_border_width
           (Guiyom.Widget.Object(self).border_policy,
            metrics.control_border_width), scale.display_scale);
    focus_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_width, scale.display_scale);
    focus_offset : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_offset, scale.display_scale);
    track_x : constant Guiyom.Coord := Guiyom.Coord(padding_x);
    track_y : constant Guiyom.Coord :=
      (self.get_height - Guiyom.Coord(track_height)) / 2;
    radius : constant Guiyom.Extent := track_height / 2;
    thumb_margin : constant Guiyom.Extent :=
      Guiyom.Extent'min (border_width, track_height / 2);
    double_margin : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (thumb_margin, 2);
    thumb_size : constant Guiyom.Extent :=
      (if double_margin >= track_height
       then 0
       else track_height - double_margin);
    thumb_offset : Guiyom.Extent;
    track_color : Guiyom.Color_RGBA;
    enabled : constant Boolean := self.is_enabled;
    state : constant Guiyom.Theme.Visual_State :=
      (if not enabled then Guiyom.Theme.Disabled
       elsif self.is_pressed then Guiyom.Theme.Pressed
       elsif self.is_hovered then Guiyom.Theme.Hovered
       else Guiyom.Theme.Normal);
    thumb_color : constant Guiyom.Color_RGBA :=

        (if self.is_checked
         then theme.Primary_Fg(state)
         else theme.Control_Fg(state));
  begin
    if not self.is_visible then
      return;
    end if;

    track_color :=
      (if self.is_checked
       then theme.Primary_Bg(state)
       else theme.Control_Bg(state));

    if self.is_checked then
      thumb_offset := track_width - thumb_size - thumb_margin;
    else
      thumb_offset := thumb_margin;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action          => Guiyom.Render_Commands.Inset_Round_Rect,
          rrx             => track_x,
          rry             => track_y,
          rrw             => Guiyom.Coord(track_width),
          rrh             => Guiyom.Coord(track_height),
          rr_radius       => Guiyom.Coord(radius),
          rr_fill_color   => track_color,
          rr_border_color => Guiyom.Widget.resolve_border_color
            (Guiyom.Widget.Object(self).border_policy, theme.Border),
          rr_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width
               (Guiyom.Widget.Object(self).border_policy, border_width))));

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action          => Guiyom.Render_Commands.Round_Rect,
          rrx             => Guiyom.Coord
            (Guiyom.Widget.saturating_add (padding_x, thumb_offset)),
          rry             => track_y + Guiyom.Coord(thumb_margin),
          rrw             => Guiyom.Coord(thumb_size),
          rrh             => Guiyom.Coord(thumb_size),
          rr_radius       => Guiyom.Coord(thumb_size / 2),
          rr_fill_color   => thumb_color,
          rr_border_color => Guiyom.COLOR_TRANSPARENT,
          rr_border_width => 0));

    if enabled and then self.is_focus_visible and then
       track_width > 0 and then
       track_height > 0 and then
       focus_width > 0
    then
      declare
        ring : constant Guiyom.Rect := Guiyom.Widget.expand_focus_rectangle
          ((track_x, track_y, track_width, track_height), focus_offset);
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

  function prepared_owned_label (self : not null Switch_Access)
  return Guiyom.Widget.Label.Label_Access is (self.inner_label);

  function read_prepared_cache (self : not null Switch_Access)
  return Guiyom.Widget.Check_Radio_Layout.Cache_Stamp is (self.prepared_cache);

  procedure write_prepared_cache
    (self : not null Switch_Access; value : Guiyom.Widget.Check_Radio_Layout.Cache_Stamp) is
  begin
    self.prepared_cache := value;
  end write_prepared_cache;

end Guiyom.Widget.Switch;
