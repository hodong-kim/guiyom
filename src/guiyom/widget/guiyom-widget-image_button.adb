-- ============================================================================
-- guiyom-widget-image_button.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Render_Resources;
with Guiyom.Widget.Image.Internal;

package body Guiyom.Widget.Image_Button is

  use type Guiyom.Widget.Image.Image_Access;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Render_Resources.Image_Color_Mode;

  function ceil_ten_sevenths (value : Guiyom.Extent) return Guiyom.Extent
  is
    scaled : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (value, 10);
  begin
    if scaled = Guiyom.Extent'last then
      return Guiyom.Extent'last;
    end if;

    return scaled / 7 + (if scaled mod 7 = 0 then 0 else 1);
  end ceil_ten_sevenths;

  function safe_square_extent (diameter : Guiyom.Extent) return Guiyom.Extent is
  begin
    -- Decomposition preserves the bound even at Extent'Last.
    return (diameter / 10) * 7 + ((diameter mod 10) * 7) / 10;
  end safe_square_extent;

  procedure draw_inner_image
    (self       : in out Object;
     batch      : in out Guiyom.Render_Commands.Batch;
     foreground : Guiyom.Color_RGBA;
     color_mode : out Guiyom.Render_Resources.Image_Color_Mode)
  is
    child    : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(self.inner_image);
    retained : Boolean := False;
  begin
    color_mode := Guiyom.Render_Resources.Original_Colors;

    if child = null then
      raise Program_Error with
        "Guiyom.Widget.Image_Button: inner image is missing";
    end if;

    retained := Guiyom.Widget.retain_live (child);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Image_Button: inner image is not live during draw";
    end if;

    begin
      if self.inner_image.is_visible then
        batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action => Guiyom.Render_Commands.Save));

        declare
          geometry : constant Guiyom.Rect := self.inner_image.get_geometry;
        begin
          batch.commands.append
            (Guiyom.Render_Commands.Command'
               (action => Guiyom.Render_Commands.Translate,
                tx     => geometry.x,
                ty     => geometry.y));
        end;

        Guiyom.Widget.Image.Internal.draw_with_foreground
          (self.inner_image.all, batch, foreground, color_mode);

        batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action => Guiyom.Render_Commands.Restore));
      end if;
    exception
      when others =>
        Guiyom.Widget.release_live (child);
        raise;
    end;

    Guiyom.Widget.release_live (child);
  end draw_inner_image;

  type Content_Source_Kind is (File_Source, Icon_Name_Source);

  function create_internal
    (source_kind    : Content_Source_Kind;
     source_text    : String;
     content_extent : Guiyom.Extent;
     factory        : Guiyom.Image_Resource_Factory.Factory_Access)
  return Image_Button_Access
  is
    self         : Image_Button_Access := null;
    self_widget  : Guiyom.Widget.Widget_Access := null;
    image_widget : Guiyom.Widget.Widget_Access := null;
  begin
    if content_extent = 0 or else content_extent > MAX_CONTENT_EXTENT then
      raise Constraint_Error with
        "Guiyom.Widget.Image_Button: content extent is outside 1 .. 512";
    end if;

    self                := new Object;
    self.content_extent := content_extent;
    if factory /= null then
      Guiyom.Widget.bind_image_resource_factory (self.all, factory);
    end if;

    -- The parent is the structural factory authority. Keep the child initially
    -- unbound so add_child performs exactly one ordinary pre-stage against the
    -- parent factory instead of loading and then immediately rebinding it.
    case source_kind is
      when File_Source =>
        self.inner_image := Guiyom.Widget.Image.create (source_text);
      when Icon_Name_Source =>
        self.inner_image :=
          Guiyom.Widget.Image.Internal.create_from_icon_name
            (source_text, content_extent);
    end case;

    self.inner_image.set_scaling_mode (Guiyom.Widget.Image.Aspect_Fit);
    self.inner_image.set_hit_test_enabled (False);
    self.inner_image.set_visible (True);
    self.set_focusable (True);
    self.set_visible (True);
    self.add_child (Guiyom.Widget.Widget_Access(self.inner_image));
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
          if self.inner_image /= null and then self.inner_image.get_parent = null then
            image_widget := Guiyom.Widget.Widget_Access(self.inner_image);
            begin
              Guiyom.Widget.destroy (image_widget);
            exception
              when error : others => remember_cleanup (error);
            end;
            self.inner_image := Guiyom.Widget.Image.Image_Access(image_widget);
          end if;

          self_widget := Guiyom.Widget.Widget_Access(self);
          begin
            Guiyom.Widget.destroy (self_widget);
          exception
            when error : others => remember_cleanup (error);
          end;
          self := Image_Button_Access(self_widget);
        end if;

        if cleanup_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "Image_Button construction cleanup failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
        end if;
        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end create_internal;

  function create
    (path           : String;
     content_extent : Guiyom.Extent;
     factory        : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Button_Access is
  begin
    return create_internal
      (File_Source, path, content_extent, factory);
  end create;

  function create_from_icon_name
    (icon_name      : String;
     content_extent : Guiyom.Extent;
     factory        : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Button_Access is
  begin
    if not Guiyom.Image_Resource_Factory.is_valid_icon_name (icon_name) then
      raise Constraint_Error with
        "Guiyom.Widget.Image_Button: invalid bounded icon name";
    end if;

    return create_internal
      (Icon_Name_Source, icon_name, content_extent, factory);
  end create_from_icon_name;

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

  procedure destroy (self : in out Image_Button_Access)
  is
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
  begin
    Guiyom.Widget.destroy (widget);
    self := Image_Button_Access(widget);
  end destroy;

  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set;
     content_extent : Guiyom.Extent) return Layout_Parameters is
  begin
    return
      (content_extent => content_extent,
       padding => Guiyom.Widget.to_physical_extent
         (definition.metrics.image_button_padding, scales.display_scale),
       minimum_diameter => Guiyom.Widget.to_physical_extent
         (definition.metrics.image_button_minimum_diameter, scales.display_scale),
       relief => Guiyom.Widget.to_physical_extent
         (definition.metrics.control_relief_extent, scales.display_scale));
  end resolve_layout_parameters;

  function intrinsic_measurement (parameters : Layout_Parameters)
  return Guiyom.Measure_Result is
    inner_span : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_add
        (parameters.content_extent,
         Guiyom.Widget.saturating_multiply (parameters.padding, 2));
    diameter   : Guiyom.Extent :=
      Guiyom.Extent'max
        (parameters.minimum_diameter,
         Guiyom.Extent'max
           (inner_span, ceil_ten_sevenths (parameters.content_extent)));
  begin
    -- Padding and opaque-content containment are independent bounds. Integer
    -- centering may move the content center by half a unit on both axes.
    if safe_square_extent (diameter) = parameters.content_extent and then
       (diameter - parameters.content_extent) mod 2 /= 0
    then
      diameter := Guiyom.Widget.saturating_add (diameter, 1);
    end if;

    declare
      size : constant Guiyom.Size :=
        (width  => diameter,
         height => Guiyom.Widget.saturating_add (diameter, parameters.relief));
    begin
      return (minimum => size, preferred => size);
    end;
  end intrinsic_measurement;

  function image_allocation
    (parameters : Layout_Parameters;
     allocated_rect : Guiyom.Rect) return Guiyom.Rect is
    width      : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.width);
    height     : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.height);
    relief : constant Guiyom.Extent :=
      Guiyom.Extent'min (parameters.relief, height / 2);
    front_area_h : constant Guiyom.Extent := height - relief;
    diameter     : constant Guiyom.Extent := Guiyom.Extent'min (width, front_area_h);
    face_x       : constant Guiyom.Extent := (width - diameter) / 2;
    face_y       : constant Guiyom.Extent := (front_area_h - diameter) / 2;
    safe_span    : constant Guiyom.Extent := safe_square_extent (diameter);
    padding_span : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (parameters.padding, 2);
    available    : constant Guiyom.Extent :=
      (if diameter > padding_span then diameter - padding_span else 0);
    image_extent : Guiyom.Extent :=
      Guiyom.Extent'min
        (parameters.content_extent, Guiyom.Extent'min (available, safe_span));
  begin
    -- The furthest corner uses image_extent + parity(diameter-image_extent)
    -- as its doubled distance on each axis. Empty viewports stay empty.
    if image_extent > 0 and then image_extent = safe_span and then
       (diameter - image_extent) mod 2 /= 0
    then
      image_extent := image_extent - 1;
    end if;

    declare
      image_x : constant Guiyom.Extent :=
        face_x + (diameter - image_extent) / 2;
      image_y : constant Guiyom.Extent :=
        face_y + (diameter - image_extent) / 2;
    begin
      return (x      => Guiyom.Coord(image_x),
          y      => Guiyom.Coord(image_y),
          width  => Guiyom.Coord(image_extent),
          height => Guiyom.Coord(image_extent));
    end;
  end image_allocation;

  overriding function on_measure
    (self : in out Object; constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result is
    pragma unreferenced (constraints);
  begin
    self.prepared_cache_valid := False;
    return intrinsic_measurement
      (resolve_layout_parameters
         (self.get_theme, self.get_scales, self.content_extent));
  end on_measure;

  overriding procedure on_arrange
    (self : in out Object; allocated_rect : Guiyom.Rect) is
  begin
    self.prepared_cache_valid := False;
    self.inner_image.arrange
      (image_allocation
         (resolve_layout_parameters
            (self.get_theme, self.get_scales, self.content_extent),
          allocated_rect));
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
    visual_state : constant Guiyom.Theme.Visual_State :=
      Guiyom.Widget.button_visual_state (state);
    foreground : constant Guiyom.Color_RGBA :=
      definition.palette.control_fg(visual_state);
    content_color_mode : Guiyom.Render_Resources.Image_Color_Mode :=
      Guiyom.Render_Resources.Original_Colors;
    width  : constant Guiyom.Extent := Guiyom.Widget.to_extent (self.get_width);
    height : constant Guiyom.Extent := Guiyom.Widget.to_extent (self.get_height);
    requested_relief : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_relief_extent, scale.display_scale);
    relief : constant Guiyom.Extent :=
      Guiyom.Extent'min (requested_relief, height / 2);
    front_area_h : constant Guiyom.Extent := height - relief;
    diameter     : constant Guiyom.Extent := Guiyom.Extent'min (width, front_area_h);
    face_x       : constant Guiyom.Extent := (width - diameter) / 2;
    face_y       : constant Guiyom.Extent := (front_area_h - diameter) / 2;
    press_offset : constant Guiyom.Extent :=
      Guiyom.Widget.button_press_offset (state, relief, scale);
    content_offset_y : constant Guiyom.Coord :=
      Guiyom.Widget.button_content_offset_y (state, relief, scale);
    visible_depth : constant Guiyom.Extent :=
      (if state.enabled then relief - press_offset else 0);
    border_width : constant Guiyom.Extent :=
      Guiyom.Extent'min
        (Guiyom.Widget.to_physical_extent
           (Guiyom.Widget.resolve_border_width
           (Guiyom.Widget.Object(self).border_policy,
            metrics.control_border_width), scale.display_scale),
         diameter / 2);
    geometry : constant Guiyom.Widget.Button_Chrome_Geometry :=
      (front_rect =>
         (x      => Guiyom.Coord(face_x),
          y      => Guiyom.Coord(face_y) + content_offset_y,
          width  => Guiyom.Coord(diameter),
          height => Guiyom.Coord(diameter)),
       front_radius => diameter / 2,
       border_width => border_width,
       relief_rect =>
         (if visible_depth > 0 then
            (x      => Guiyom.Coord(face_x),
             y      => Guiyom.Coord(face_y + relief),
             width  => Guiyom.Coord(diameter),
             height => Guiyom.Coord(diameter))
          else (0, 0, 0, 0)),
       relief_radius => diameter / 2,
       focus_rect =>
         (x      => Guiyom.Coord(face_x),
          y      => Guiyom.Coord(face_y),
          width  => Guiyom.Coord(diameter),
          height => Guiyom.Coord(diameter)),
       focus_radius => Float(diameter) / 2.0,
       focus_relief => relief);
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
    if content_offset_y > 0 then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Translate,
            tx     => 0,
            ty     => content_offset_y));
    end if;

    draw_inner_image
      (self, batch, foreground, content_color_mode);

    if not state.enabled and then
       content_color_mode = Guiyom.Render_Resources.Original_Colors
    then
      declare
        image_geometry : constant Guiyom.Rect := self.inner_image.get_geometry;
      begin
        if image_geometry.width > 0 and then image_geometry.height > 0 then
          batch.commands.append
            (Guiyom.Render_Commands.Command'
               (action         => Guiyom.Render_Commands.Rect,
                rx             => image_geometry.x,
                ry             => image_geometry.y,
                rw             => image_geometry.width,
                rh             => image_geometry.height,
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

end Guiyom.Widget.Image_Button;
