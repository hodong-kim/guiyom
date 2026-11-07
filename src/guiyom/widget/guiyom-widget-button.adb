-- ============================================================================
-- guiyom-widget-button.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
package body Guiyom.Widget.Button is

   function create (text : String) return Button_Access
   is
      self : Button_Access := null;
   begin
      self             := new Object;
      self.inner_label := Guiyom.Widget.Label.create (text);
      -- Keep the label passive so the Button owns pointer interaction.
      self.inner_label.set_hit_test_enabled (False);
      self.inner_label.set_visible (True);
      self.set_focusable (True);
      self.set_visible (True);
      self.add_child (Guiyom.Widget.Widget_Access(self.inner_label));
      return self;
   exception
     when failure : others =>
       if self = null then
         Ada.Exceptions.reraise_occurrence (failure);
       end if;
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

  procedure set_click_handler
    (self      : in out Object;
     handler   : Click_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.activation_handler := handler;
      self.click_data          := user_data;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_click_handler;

  overriding procedure on_clicked (self : in out Object)
  is
    handler   : Click_Handler;
    user_data : System.Address;
    token     : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      handler   := self.activation_handler;
      user_data := self.click_data;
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

  procedure destroy (self : in out Button_Access)
  is
    widget : Guiyom.Widget.Widget_Access
           := Guiyom.Widget.Widget_Access(self);
  begin
    Guiyom.Widget.destroy (widget);
    self := Button_Access(widget);
  end destroy;

   procedure set_text
     (self : in out Object;
      text  : String) is
   begin
      self.inner_label.set_text (text);
   end set_text;

  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Layout_Parameters
  is
    padding_x : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (definition.metrics.control_padding_horizontal, scales.display_scale);
    padding_y : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (definition.metrics.control_padding_vertical, scales.display_scale);
    relief : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (definition.metrics.control_relief_extent, scales.display_scale);
  begin
    return
      (horizontal_inset => Guiyom.Widget.saturating_multiply (padding_x, 2),
       vertical_inset => Guiyom.Widget.saturating_add
         (Guiyom.Widget.saturating_multiply (padding_y, 2), relief),
       relief_extent => relief);
  end resolve_layout_parameters;

  function intrinsic_measurement
    (parameters : Layout_Parameters;
     label_result : Guiyom.Measure_Result) return Guiyom.Measure_Result is
  begin
    return
      (minimum =>
         (width => Guiyom.Widget.saturating_add
            (label_result.minimum.width, parameters.horizontal_inset),
          height => Guiyom.Widget.saturating_add
            (label_result.minimum.height, parameters.vertical_inset)),
       preferred =>
         (width => Guiyom.Widget.saturating_add
            (label_result.preferred.width, parameters.horizontal_inset),
          height => Guiyom.Widget.saturating_add
            (label_result.preferred.height, parameters.vertical_inset)));
  end intrinsic_measurement;

  function label_allocation
    (parameters : Layout_Parameters;
     allocation : Guiyom.Rect;
     label_size : Guiyom.Size) return Guiyom.Rect
  is
    allocated_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.width);
    allocated_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.height);
    relief_extent : constant Guiyom.Extent :=
      Guiyom.Extent'min (parameters.relief_extent, allocated_height / 2);
    visual_height : constant Guiyom.Extent := allocated_height - relief_extent;
  begin
    return
      (x => (Guiyom.Coord(allocated_width) - Guiyom.Coord(label_size.width)) / 2,
       y => (Guiyom.Coord(visual_height) - Guiyom.Coord(label_size.height)) / 2,
       width => Guiyom.Coord(label_size.width),
       height => Guiyom.Coord(label_size.height));
  end label_allocation;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    parameters : constant Layout_Parameters :=
      resolve_layout_parameters (self.get_theme, self.get_scales);
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    self.inner_label.measure
      (Guiyom.Widget.loose_constraints
         (constraints, parameters.horizontal_inset, parameters.vertical_inset));
    return intrinsic_measurement
      (parameters, self.inner_label.get_measure_result);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    parameters : constant Layout_Parameters :=
      resolve_layout_parameters (self.get_theme, self.get_scales);
  begin
    self.inner_label.arrange
      (label_allocation
         (parameters, allocated_rect,
          self.inner_label.get_measure_result.preferred));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    state      : constant Guiyom.Widget.Button_Chrome_State :=
      (enabled => self.is_enabled,
       hovered => self.is_hovered,
       pressed => self.is_pressed,
       focus_visible => self.is_focus_visible);
    body_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_width);
    body_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_height);
    requested_relief_extent : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_relief_extent, scale.display_scale);
    relief_limit : constant Guiyom.Extent := body_height / 2;
    relief_extent : constant Guiyom.Extent :=
      Guiyom.Extent'min (requested_relief_extent, relief_limit);
    painted_relief_extent : constant Guiyom.Extent :=
      (if state.enabled then relief_extent else 0);
    visual_width : constant Guiyom.Extent := body_width;
    visual_height : constant Guiyom.Extent :=
      body_height - painted_relief_extent;
    visual_half_minor : constant Guiyom.Extent :=
      Guiyom.Extent'min (visual_width, visual_height) / 2;
    requested_body_border_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Widget.resolve_border_width
           (Guiyom.Widget.Object(self).border_policy,
            metrics.control_border_width), scale.display_scale);
    body_border_width : constant Guiyom.Extent :=
      Guiyom.Extent'min (requested_body_border_width, visual_half_minor);
    requested_body_radius : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_corner_radius, scale.display_scale);
    body_radius : constant Guiyom.Extent :=
      Guiyom.Extent'min (requested_body_radius, visual_half_minor);
    press_offset : constant Guiyom.Extent :=
      Guiyom.Widget.button_press_offset (state, relief_extent, scale);
    visible_depth : constant Guiyom.Extent :=
      (if state.enabled then relief_extent - press_offset else 0);
    content_offset_y : constant Guiyom.Coord :=
      Guiyom.Widget.button_content_offset_y (state, relief_extent, scale);
    geometry : constant Guiyom.Widget.Button_Chrome_Geometry :=
      (front_rect =>
         (x      => 0,
          y      => Guiyom.Coord(press_offset),
          width  => Guiyom.Coord(visual_width),
          height => Guiyom.Coord(visual_height)),
       front_radius => body_radius,
       border_width => body_border_width,
       relief_rect =>
         (if visible_depth > 0 then
            (x      => 0,
             y      => Guiyom.Coord(relief_extent),
             width  => Guiyom.Coord(visual_width),
             height => Guiyom.Coord(visual_height))
          else (0, 0, 0, 0)),
       relief_radius => body_radius,
       focus_rect =>
         (x      => 0,
          y      => 0,
          width  => Guiyom.Coord(visual_width),
          height => Guiyom.Coord(body_height - relief_extent)),
       focus_radius => Float(Guiyom.Extent'min
         (requested_body_radius,
          Guiyom.Extent'min (visual_width, body_height - relief_extent) / 2)),
       focus_relief => relief_extent);
  begin
    if not self.is_visible then
      return;
    end if;

    Guiyom.Widget.append_button_chrome
      (batch      => batch,
       definition => definition,
       scale      => scale,
       state      => state,
       geometry   => geometry,
       border     => Guiyom.Widget.Object(self).border_policy);

    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action => Guiyom.Render_Commands.Clip_Rect,
          cx     => geometry.front_rect.x,
          cy     => geometry.front_rect.y,
          cw     => geometry.front_rect.width,
          ch     => geometry.front_rect.height));

    if content_offset_y > 0 then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Translate,
            tx     => 0,
            ty     => content_offset_y));
    end if;

    self.draw_visible_children (batch);

    if not state.enabled then
      declare
        label_geometry : constant Guiyom.Rect := self.inner_label.get_geometry;
      begin
        if label_geometry.width > 0 and then label_geometry.height > 0 then
          batch.commands.append
            (Guiyom.Render_Commands.Command'
               (action         => Guiyom.Render_Commands.Rect,
                rx             => label_geometry.x,
                ry             => label_geometry.y,
                rw             => label_geometry.width,
                rh             => label_geometry.height,
                r_fill_color   =>
                  Guiyom.Widget.button_disabled_content_mask (definition),
                r_border_color => Guiyom.COLOR_TRANSPARENT,
                r_border_width => 0));
        end if;
      end;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
  end on_draw;

end Guiyom.Widget.Button;
