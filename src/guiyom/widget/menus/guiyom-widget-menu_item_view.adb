-- ============================================================================
-- guiyom-widget-menu_item_view.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Widget.Label.Presentation;
with Guiyom.Widget.Menu_Item_View.Planning;

package body Guiyom.Widget.Menu_Item_View is
  use type Interfaces.Unsigned_64;

  function create
    (label              : String;
     activation_enabled : Boolean := True) return Menu_Item_View_Access
  is
    self : constant Menu_Item_View_Access := new Object;
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
  begin
    Planning.initialize(self.all, label, activation_enabled);
    return self;
  exception
    when primary : others =>
      begin
        Guiyom.Widget.destroy(owner);
        if owner /= null then
          raise Program_Error with "Menu_Item_View: failed root retirement did not complete";
        end if;
      exception when secondary : others =>
        declare
            message : String(1 .. 1_024);
            last : Natural := 0;
            procedure append (value : String; maximum : Natural) is
              count : constant Natural := Natural'Min
                (maximum, Natural'Min(value'Length, message'Length - last));
            begin
              if count > 0 then
                message(last + 1 .. last + count) :=
                  value(value'First .. value'First + count - 1);
                last := last + count;
              end if;
            end append;
          begin
            begin
              append(Ada.Exceptions.Exception_Message(primary), 512);
              append("; root cleanup: ", 32);
              append(Ada.Exceptions.Exception_Name(secondary), 128);
              append(": ", 2);
              append(Ada.Exceptions.Exception_Message(secondary), 256);
            exception
              when others => Ada.Exceptions.Reraise_Occurrence(primary);
            end;
            Ada.Exceptions.Raise_Exception
              (Ada.Exceptions.Exception_Identity(primary), message(1 .. last));
          end;
      end;
      raise;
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
    handler            : Activation_Handler;
    user_data          : System.Address;
    activation_enabled : Boolean;
    token              : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      handler            := self.activation_callback;
      user_data          := self.activation_data;
      activation_enabled := self.activation_enabled;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if activation_enabled and then self.is_enabled and then handler /= null then
      handler (self'unchecked_access, user_data);
    end if;
  end on_clicked;

  procedure set_open_state
    (self  : in out Object'class;
     state : Boolean)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    changed  : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Menu_Item_View: open-state target must be alive";
    end if;

    self.acquire (token);
    begin
      if self.open_state /= state then
        self.open_state := state;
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

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_open_state;

  function current_item_colors
    (self : in out Object; definition : Guiyom.Theme.Definition)
    return Guiyom.Theme.Item_Colors
  is
    enabled : constant Boolean := self.is_enabled and then self.activation_enabled;
    state : constant Guiyom.Theme.Visual_State :=
      (if not enabled then Guiyom.Theme.Disabled
       elsif self.is_pressed or else self.open_state then Guiyom.Theme.Pressed
       elsif self.is_hovered then Guiyom.Theme.Hovered
       else Guiyom.Theme.Normal);
  begin
    return Guiyom.Theme.resolve_item_colors(definition.palette, state);
  end current_item_colors;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    parameters : constant Planning.Parameters :=
      Planning.resolve (definition, self.get_scales);
    colors : constant Guiyom.Theme.Item_Colors := current_item_colors(self, definition);
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    -- Prepare the same owned foreground used by drawing before measuring the
    -- Label. A later first paint of an offscreen row must not introduce a new
    -- resource revision solely because that row has not been emitted before.
    Guiyom.Widget.Label.Presentation.set_owned_text_color
      (self.inner_label.all, colors.foreground);
    self.inner_label.measure
      (Planning.child_constraints (parameters, constraints));
    return Planning.measure
      (parameters, self.inner_label.get_measure_result);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    parameters : constant Planning.Parameters :=
      Planning.resolve (self.get_theme, self.get_scales);
  begin
    self.inner_label.arrange
      (Planning.label_rectangle
        (parameters, allocated_rect, self.inner_label.get_measure_result));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    geometry   : constant Guiyom.Rect := self.get_geometry;
    width      : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (geometry.width);
    height     : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (geometry.height);
    surface : constant Guiyom.Widget.Item_Surface_Geometry :=
      Guiyom.Widget.resolve_item_surface (width, height, metrics);
    hover_width : constant Guiyom.Extent :=
      Guiyom.Extent(surface.bounds.width);
    hover_x : constant Guiyom.Extent := Guiyom.Extent(surface.bounds.x);
    vertical_inset : constant Guiyom.Extent := Guiyom.Extent(surface.bounds.y);
    state_height : constant Guiyom.Extent := Guiyom.Extent(surface.bounds.height);
    radius : constant Guiyom.Extent := surface.radius;
    enabled : constant Boolean :=
      self.is_enabled and then self.activation_enabled;
    colors : constant Guiyom.Theme.Item_Colors := current_item_colors(self, definition);
  begin
    -- Called through Guiyom.Widget.draw, which already holds the widget lock
    -- token for the duration of this override.
    if not self.is_visible then return; end if;

    if self.prepared_measurement_only_valid then
      raise Program_Error with
        "Guiyom.Menu_Item_View: intrinsic presentation cannot be drawn";
    elsif self.prepared_cache_valid then
      if not self.prepared_participates or else
         Guiyom.Widget.Object(self).layout_input_revision /= self.prepared_input_revision or else
         self.prepared_color /= colors.foreground
      then
        raise Program_Error with
          "Guiyom.Menu_Item_View: stale or inactive prepared presentation";
      end if;
    else
      Guiyom.Widget.Label.Presentation.set_owned_text_color
        (self.inner_label.all, colors.foreground);
    end if;

    if hover_width > 0 and then state_height > 0 and then enabled and then
       (self.is_hovered or else self.is_pressed or else self.open_state)
    then
      batch.commands.append (Guiyom.Render_Commands.Command'(
         action          => Guiyom.Render_Commands.Round_Rect,
         rrx             => Guiyom.Coord(hover_x),
         rry             => Guiyom.Coord(vertical_inset),
         rrw             => Guiyom.Coord(hover_width),
         rrh             => Guiyom.Coord(state_height),
         rr_radius       => Guiyom.Coord(radius),
         rr_fill_color   => colors.background,
         rr_border_color => Guiyom.COLOR_TRANSPARENT,
         rr_border_width => 0));
    end if;

    self.draw_visible_children (batch);

    if enabled and then self.is_focus_visible then
      declare
        stroke : constant Guiyom.Extent := Guiyom.Extent'min
          (Guiyom.Widget.to_physical_extent
             (metrics.focus_ring_width, scale.display_scale),
           Guiyom.Extent'min (hover_width, state_height) / 2);
        inset : constant Guiyom.Extent := stroke / 2 + stroke mod 2;
        reduction : constant Guiyom.Extent := 2 * inset;
      begin
        -- Menus keep their keyboard cue within the existing rounded state
        -- surface. No external clearance or row allocation change is needed.
        if stroke > 0 and then hover_width > reduction and then
           state_height > reduction
        then
          declare
            focus_width : constant Guiyom.Extent := hover_width - reduction;
            focus_height : constant Guiyom.Extent := state_height - reduction;
            focus_radius : constant Guiyom.Extent := Guiyom.Extent'min
              ((if radius > inset then radius - inset else 0),
               Guiyom.Extent'min (focus_width, focus_height) / 2);
          begin
            batch.commands.append
              (Guiyom.Render_Commands.Command'
                 (action => Guiyom.Render_Commands.Round_Rect,
                  rrx => Guiyom.Coord(hover_x + inset),
                  rry => Guiyom.Coord(vertical_inset + inset),
                  rrw => Guiyom.Coord(focus_width),
                  rrh => Guiyom.Coord(focus_height),
                  rr_radius => Guiyom.Coord(focus_radius),
                  rr_fill_color => Guiyom.COLOR_TRANSPARENT,
                  rr_border_color => palette.focus_ring,
                  rr_border_width => Guiyom.Coord(stroke)));
          end;
        end if;
      end;
    end if;

  end on_draw;

end Guiyom.Widget.Menu_Item_View;
