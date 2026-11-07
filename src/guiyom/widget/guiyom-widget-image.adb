-- ============================================================================
-- guiyom-widget-image.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Status;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Provider_Identity;

package body Guiyom.Widget.Image is

  use Ada.Strings.Unbounded;
  use type Clair.Status.Code;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Image_Resource_Factory.Named_Icon_Factory_Access;
  use type Guiyom.Image_Resource_Factory.Load_Result;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Render_Resources.Image_Kind;
  use type Guiyom.Render_Resources.Image_Color_Mode;
  use type Interfaces.Unsigned_64;

  procedure stage_resource
    (factory          : not null Guiyom.Image_Resource_Factory.Factory_Access;
     source_kind      : Image_Source_Kind;
     source_text      : String;
     requested_extent : Guiyom.Extent;
     resource         : in out Guiyom.Render_Resources.Image_Reference;
     width       : out Float;
     height      : out Float)
  is
    status : Guiyom.Image_Resource_Factory.Load_Result;
    kind   : Guiyom.Render_Resources.Image_Kind :=
      Guiyom.Render_Resources.Raster_Image;
    view   : Guiyom.Render_Resources.Image_Resource_View;
  begin
    if not Guiyom.Render_Resources.is_null (resource) then
      raise Program_Error with
        "Guiyom.Widget.Image: staging target is not empty";
    end if;

    case source_kind is
      when File_Path_Source =>
        status := factory.create_from_file
          (path     => source_text,
           resource => resource,
           width    => width,
           height   => height,
           kind     => kind);
      when Icon_Name_Source =>
        declare
          named_factory : constant
            Guiyom.Image_Resource_Factory.Named_Icon_Factory_Access :=
              Guiyom.Image_Resource_Factory.as_named_icon_factory (factory);
        begin
          if named_factory = null then
            status := Guiyom.Image_Resource_Factory.Asset_Unavailable;
          else
            status := named_factory.create_from_icon_name
              (name             => source_text,
               requested_extent => requested_extent,
               resource         => resource,
               width    => width,
               height   => height,
               kind     => kind);
          end if;
        end;
    end case;

    case status is
      when Guiyom.Image_Resource_Factory.Load_Success =>
        if Guiyom.Render_Resources.is_null (resource) then
          raise Program_Error with
            "Guiyom.Widget.Image: factory published success without a resource";
        end if;
      when Guiyom.Image_Resource_Factory.Load_Out_Of_Memory =>
        raise Storage_Error with
          "Guiyom.Widget.Image: image resource allocation failed";
      when Guiyom.Image_Resource_Factory.Asset_Unavailable |
           Guiyom.Image_Resource_Factory.Asset_Invalid |
           Guiyom.Image_Resource_Factory.Budget_Exceeded |
           Guiyom.Image_Resource_Factory.Provider_Failure =>
        raise Image_Load_Error with
          "Guiyom.Widget.Image: external image load failed: " &
          Guiyom.Image_Resource_Factory.Load_Result'Image (status);
      when Guiyom.Image_Resource_Factory.Contract_Violation =>
        raise Program_Error with
          "Guiyom.Widget.Image: image factory contract violation";
    end case;

    view := Guiyom.Render_Resources.snapshot (resource);
    if view.provider /= factory.get_provider_identity or else
       view.resource_family /= factory.get_resource_family or else
       view.kind /= kind or else
       (source_kind = File_Path_Source and then
        view.color_mode /= Guiyom.Render_Resources.Original_Colors)
    then
      raise Program_Error with
        "Guiyom.Widget.Image: image resource factory identity mismatch";
    end if;
  end stage_resource;

  function create_source
    (source_kind      : Image_Source_Kind;
     source_text      : String;
     requested_extent : Guiyom.Extent;
     factory          : Guiyom.Image_Resource_Factory.Factory_Access)
  return Image_Access
  is
    self   : constant Image_Access := new Object;
    widget : Guiyom.Widget.Widget_Access;
  begin
    self.source_kind := source_kind;
    self.source_text := to_unbounded_string (source_text);
    self.icon_extent := requested_extent;
    self.set_focusable (False);
    self.set_visible (True);

    if factory /= null then
      Guiyom.Widget.bind_image_resource_factory
        (Guiyom.Widget.Object'class(self.all), factory);
    end if;

    return self;
  exception
    when others =>
      widget := Guiyom.Widget.Widget_Access(self);
      Guiyom.Widget.destroy (widget);
      raise;
  end create_source;

  function create
    (path    : String;
     factory : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Access
  is
  begin
    if path'length = 0 then
      raise Constraint_Error with
        "Guiyom.Widget.Image: image path must not be empty";
    elsif path'length > Guiyom.Image_Resource_Factory.MAX_PATH_BYTES then
      raise Image_Load_Error with
        "Guiyom.Widget.Image: image path exceeds the bounded admission limit";
    end if;

    return create_source (File_Path_Source, path, 0, factory);
  end create;

  function create_from_icon_name_internal
    (icon_name        : String;
     requested_extent : Guiyom.Extent;
     factory          : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Access
  is
  begin
    if not Guiyom.Image_Resource_Factory.is_valid_icon_name (icon_name) or else
       requested_extent = 0
    then
      raise Constraint_Error with
        "Guiyom.Widget.Image: invalid icon name or requested extent";
    end if;

    return create_source
      (Icon_Name_Source, icon_name, requested_extent, factory);
  end create_from_icon_name_internal;

  procedure set_scaling_mode
    (self : in out Object;
     mode : Scaling_Mode)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.mode := mode;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    self.repaint;
  end set_scaling_mode;

  function intrinsic_measurement
    (binding_revision, resource_revision : Interfaces.Unsigned_64;
     orig_w, orig_h : Float) return Guiyom.Measure_Result
  is
    logical_w : Guiyom.Coord :=
      (if resource_revision = binding_revision
       then Guiyom.Coord(orig_w) else 0);
    logical_h : Guiyom.Coord :=
      (if resource_revision = binding_revision
       then Guiyom.Coord(orig_h) else 0);
  begin
    if logical_w <= 0 then
      logical_w := 100;
    end if;
    if logical_h <= 0 then
      logical_h := 100;
    end if;

    declare
      size : constant Guiyom.Size :=
        (width  => Guiyom.Widget.to_extent (logical_w),
         height => Guiyom.Widget.to_extent (logical_h));
    begin
      return (minimum => size, preferred => size);
    end;
  end intrinsic_measurement;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma Unreferenced (constraints);
  begin
    -- Legacy measurement can replace the result without changing inputs.
    self.prepared_cache_valid := False;
    return intrinsic_measurement
      (self.binding_revision, self.resource_revision, self.orig_w, self.orig_h);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    pragma Unreferenced (allocated_rect);
  begin
    -- Prepared publication uses callback-free commit_geometry instead.
    self.prepared_cache_valid := False;
  end on_arrange;

  procedure draw_with_foreground_internal
    (self       : in out Object'class;
     batch      : in out Guiyom.Render_Commands.Batch;
     foreground : Guiyom.Color_RGBA;
     color_mode : out Guiyom.Render_Resources.Image_Color_Mode)
  is
    target_w : constant Float := Float(self.width);
    target_h : constant Float := Float(self.height);
    draw_w   : Float := 0.0;
    draw_h   : Float := 0.0;
    draw_x   : Float := 0.0;
    draw_y   : Float := 0.0;
    scale_x  : Float;
    scale_y  : Float;
    final_scale : Float;
    resource : Guiyom.Render_Resources.Image_Reference;
    view     : Guiyom.Render_Resources.Image_Resource_View;
  begin
    color_mode := Guiyom.Render_Resources.Original_Colors;

    if not self.is_visible or else
       self.resource_revision /= self.binding_revision or else
       self.orig_w <= 0.0 or else
       self.orig_h <= 0.0 or else
       Guiyom.Render_Resources.is_null (self.resource)
    then
      return;
    end if;

    if self.mode = Stretch then
      draw_w := target_w;
      draw_h := target_h;
    else
      scale_x := target_w / self.orig_w;
      scale_y := target_h / self.orig_h;

      if self.mode = Aspect_Fit then
        final_scale := Float'min (scale_x, scale_y);
      else
        final_scale := Float'max (scale_x, scale_y);
      end if;

      draw_w := self.orig_w * final_scale;
      draw_h := self.orig_h * final_scale;
      draw_x := (target_w - draw_w) / 2.0;
      draw_y := (target_h - draw_h) / 2.0;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));

    if self.mode = Aspect_Fill then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action          => Guiyom.Render_Commands.Clip_Rect,
            cx              => 0,
            cy              => 0,
            cw              => self.width,
            ch              => self.height));
    end if;

    Guiyom.Render_Resources.acquire (self.resource, resource);
    view := Guiyom.Render_Resources.snapshot (resource);
    color_mode := view.color_mode;
    begin
      case view.kind is
        when Guiyom.Render_Resources.Raster_Image =>
          Guiyom.Render_Commands.append_draw_image
            (batch, resource, draw_x, draw_y, draw_w, draw_h,
             foreground);
        when Guiyom.Render_Resources.SVG_Image =>
          Guiyom.Render_Commands.append_draw_svg
            (batch, resource, draw_x, draw_y, draw_w, draw_h,
             foreground);
      end case;
    exception
      when others =>
        Guiyom.Render_Resources.clear (resource);
        raise;
    end;

    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
  end draw_with_foreground_internal;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    ignored : Guiyom.Render_Resources.Image_Color_Mode;
  begin
    draw_with_foreground_internal
      (self, batch, Guiyom.COLOR_TRANSPARENT, ignored);
  end on_draw;

  overriding procedure on_image_resource_factory_changed
    (self     : in out Object;
     previous : Guiyom.Image_Resource_Factory.Factory_Access;
     current  : Guiyom.Image_Resource_Factory.Factory_Access)
  is
    pragma unreferenced (previous, current);
  begin
    if self.binding_revision = Interfaces.Unsigned_64'last then
      raise Program_Error with
        "Guiyom.Widget.Image: image binding revision exhausted";
    end if;
    self.binding_revision := self.binding_revision + 1;
  end on_image_resource_factory_changed;

  overriding procedure on_image_resource_factory_refresh (self : in out Object)
  is
    candidate          : Guiyom.Render_Resources.Image_Reference;
    factory            : Guiyom.Image_Resource_Factory.Factory_Access := null;
    source_kind_snapshot : Image_Source_Kind := File_Path_Source;
    source_text_snapshot : Unbounded_String;
    icon_extent_snapshot : Guiyom.Extent := 0;
    revision             : Interfaces.Unsigned_64 := 0;
    candidate_w        : Float := 0.0;
    candidate_h        : Float := 0.0;
    provider_pinned    : Boolean := False;
    transition_locked  : Boolean := False;
    token              : Guiyom.Widget.Lock_Token;
    committed          : Boolean := False;
    first_failure      : Ada.Exceptions.Exception_Occurrence;
    cleanup_failure    : Ada.Exceptions.Exception_Occurrence;
    cleanup_failed     : Boolean := False;

    procedure note_cleanup_failure
      (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not cleanup_failed then
        Ada.Exceptions.save_occurrence (cleanup_failure, error);
        cleanup_failed := True;
      end if;
    end note_cleanup_failure;

    procedure release_provider_pin is
      status : Clair.Status.Code;
    begin
      if not provider_pinned or else factory = null then
        return;
      end if;

      begin
        status := Guiyom.Image_Resource_Factory.release_provider (factory);
      exception
        when others =>
          self.failed_provider_pin := factory;
          provider_pinned := False;
          raise;
      end;

      if status /= Clair.Status.OK then
        self.failed_provider_pin := factory;
        provider_pinned := False;
        raise Program_Error with
          "Guiyom.Widget.Image: staging provider release failed";
      end if;
      provider_pinned := False;
    end release_provider_pin;
  begin
    self.resource_transition.lock;
    transition_locked := True;

    if self.failed_provider_pin /= null then
      raise Program_Error with
        "Guiyom.Widget.Image: unresolved staging provider ownership";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        Guiyom.Widget.release (token);
        self.resource_transition.unlock;
        transition_locked := False;
        return;
      end if;

      revision := self.binding_revision;
      factory  := self.image_resource_factory;
      if self.resource_revision = revision then
        Guiyom.Widget.release (token);
        self.resource_transition.unlock;
        transition_locked := False;
        return;
      elsif not Guiyom.Render_Resources.is_null (self.resource) and then
            self.resource_factory = factory
      then
        -- A failed rebind may roll the logical factory back to the exact
        -- Provider object that produced the still-active resource. Revalidate
        -- that resource against the new binding revision instead of performing
        -- another external load merely to reconstruct identical ownership.
        self.resource_revision := revision;
        Guiyom.Widget.release (token);
        self.resource_transition.unlock;
        transition_locked := False;
        return;
      end if;

      source_kind_snapshot := self.source_kind;
      source_text_snapshot := self.source_text;
      icon_extent_snapshot := self.icon_extent;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if factory /= null then
      declare
        status : constant Clair.Status.Code :=
          Guiyom.Image_Resource_Factory.acquire_provider (factory);
      begin
        if status = Clair.Status.OUT_OF_MEMORY then
          raise Storage_Error with
            "Guiyom.Widget.Image: staging provider acquire failed";
        elsif status /= Clair.Status.OK then
          raise Program_Error with
            "Guiyom.Widget.Image: staging provider acquire failed";
        end if;
      end;
      provider_pinned := True;

      stage_resource
        (factory     => factory,
         source_kind      => source_kind_snapshot,
         source_text      => to_string (source_text_snapshot),
         requested_extent => icon_extent_snapshot,
         resource         => candidate,
         width       => candidate_w,
         height      => candidate_h);

      release_provider_pin;
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
         self.binding_revision = revision and then
         self.image_resource_factory = factory
      then
        Guiyom.Render_Resources.swap (self.resource, candidate);
        self.resource_factory  := factory;
        self.orig_w            := (if factory = null then 0.0 else candidate_w);
        self.orig_h            := (if factory = null then 0.0 else candidate_h);
        self.resource_revision := revision;
        committed              := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    -- After a successful swap candidate owns the previous resource; after a
    -- stale transition it owns the unpublished new resource. Both are detached
    -- outside LCBS through the same explicit token cleanup path.
    Guiyom.Render_Resources.clear (candidate);

    self.resource_transition.unlock;
    transition_locked := False;

    if committed then
      self.invalidate_layout;
    end if;
  exception
    when failure : others =>
      Ada.Exceptions.save_occurrence (first_failure, failure);

      if provider_pinned then
        begin
          release_provider_pin;
        exception
          when cleanup_error : others =>
            note_cleanup_failure (cleanup_error);
        end;
      end if;

      begin
        Guiyom.Render_Resources.clear (candidate);
      exception
        when cleanup_error : others =>
          note_cleanup_failure (cleanup_error);
      end;

      if transition_locked then
        self.resource_transition.unlock;
      end if;

      if cleanup_failed then
        Ada.Exceptions.raise_exception
          (Ada.Exceptions.exception_identity (first_failure),
           "Guiyom.Widget.Image: resource transition cleanup failed; primary=" &
           Ada.Exceptions.exception_name (first_failure) &
           ", cleanup=" & Ada.Exceptions.exception_name (cleanup_failure));
      end if;
      Ada.Exceptions.reraise_occurrence (first_failure);
  end on_image_resource_factory_refresh;

  overriding procedure on_finalize_owned_resources (self : in out Object)
  is
    first_failure  : Ada.Exceptions.Exception_Occurrence;
    cleanup_failed : Boolean := False;
  begin
    self.resource_transition.lock;
    begin
      begin
        Guiyom.Render_Resources.clear (self.resource);
      exception
        when failure : others =>
          Ada.Exceptions.save_occurrence (first_failure, failure);
          cleanup_failed := True;
      end;

      self.resource_factory := null;
      self.orig_w := 0.0;
      self.orig_h := 0.0;

      if self.failed_provider_pin /= null and then not cleanup_failed then
        raise Program_Error with
          "Guiyom.Widget.Image: finalization blocked by unresolved staging provider ownership";
      end if;
    exception
      when others =>
        self.resource_transition.unlock;
        raise;
    end;
    self.resource_transition.unlock;

    if cleanup_failed then
      Ada.Exceptions.reraise_occurrence (first_failure);
    end if;
  end on_finalize_owned_resources;

end Guiyom.Widget.Image;
