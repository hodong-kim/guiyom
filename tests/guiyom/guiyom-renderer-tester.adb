-- ============================================================================
-- guiyom-renderer-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Synchronous_Task_Control;
with Guiyom.Provider_Identity;
with System;

package body Guiyom.Renderer.Tester is

  use type System.Address;

  function capacity_probe_worker_is_quiet_for_test
    (self : in out Context) return Boolean
  is
    -- Renderer body-local NEW_FLAG uses bit 7; keep this test-only mask local.
    ready_new_mask : constant Atomic_Index := 128;
    quiet : Boolean;
  begin
    self.handoff_mutex.lock;
    begin
      quiet := self.worker_task /= System.Null_Address and then
        self.is_shutdown = 0 and then self.is_sleeping = 1 and then
        (self.ready_slot and ready_new_mask) = 0 and then
        self.deferred_target = Guiyom.NULL_WINDOW_HANDLE and then
        not self.handoff_notification_pending;
    exception
      when others => self.handoff_mutex.unlock; raise;
    end;
    self.handoff_mutex.unlock;
    -- The worker publishes sleeping only after its previous handoff callback
    -- and render delegate have returned. A producer's post-unlock wake tail
    -- is excluded by the fixture's completed-submit premise, not this query.
    return quiet;
  end capacity_probe_worker_is_quiet_for_test;

  type Fault_Dimension_Array is array (Guiyom.Frame_Index) of Integer;

  type Fault_Renderer is new Guiyom.Renderer.Object with record
    owner          : Fault_Factory_Access := null;
    width          : Integer := 0;
    height         : Integer := 0;
    buffer_widths  : Fault_Dimension_Array := [others => 0];
    buffer_heights : Fault_Dimension_Array := [others => 0];
    save_count     : Integer := 1;
  end record;

  overriding procedure initialize
    (self   : in out Fault_Renderer;
     width  : Integer;
     height : Integer);

  overriding procedure resize
    (self   : in out Fault_Renderer;
     width  : Integer;
     height : Integer);

  overriding procedure begin_frame
    (self : in out Fault_Renderer;
     idx  : Guiyom.Frame_Index);

  overriding procedure end_frame (self : in out Fault_Renderer);

  overriding procedure clear
    (self  : in out Fault_Renderer;
     color : Guiyom.Color_RGBA);

  overriding procedure save (self : in out Fault_Renderer);
  overriding procedure restore (self : in out Fault_Renderer);

  overriding function get_save_count
    (self : Fault_Renderer;
     idx  : Guiyom.Frame_Index) return Integer;

  overriding procedure restore_to_count
    (self  : in out Fault_Renderer;
     idx   : Guiyom.Frame_Index;
     count : Integer);

  overriding procedure set_scale
    (self   : in out Fault_Renderer;
     scales : Guiyom.Scale_Set);

  overriding procedure translate
    (self   : in out Fault_Renderer;
     dx : Guiyom.Coord;
     dy : Guiyom.Coord);

  overriding procedure clip_rect
    (self       : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     w : Guiyom.Coord;
     h : Guiyom.Coord);

  overriding procedure set_color
    (self  : in out Fault_Renderer;
     color : Guiyom.Color_RGBA);

  overriding procedure fill_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord);

  overriding procedure fill_inset_rect_border
    (self         : in out Fault_Renderer;
     rect         : Guiyom.Rect;
     border_width : Guiyom.Coord);

  overriding procedure fill_inset_r_rect_border
    (self : in out Fault_Renderer;
     rect : Guiyom.Rect;
     radii : Guiyom.Render_Commands.Corner_Radii;
     border_width : Guiyom.Coord);

  overriding procedure draw_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     stroke_width : Guiyom.Coord);

  overriding procedure fill_rect_as_float
    (self          : in out Fault_Renderer;
     x : Float;
     y : Float;
     width  : Float;
     height : Float);

  overriding procedure fill_triangle
    (self   : in out Fault_Renderer;
     x, y   : Guiyom.Coord;
     points : Guiyom.Render_Commands.Triangle_Points);

  overriding procedure fill_r_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord);

  overriding procedure draw_r_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord);

  overriding procedure fill_r_rect_corners
    (self          : in out Fault_Renderer;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii);

  overriding procedure draw_r_rect_corners
    (self          : in out Fault_Renderer;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii;
     stroke_width : Guiyom.Coord);

  overriding procedure draw_dashed_r_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord);

  overriding procedure draw_line
    (self         : in out Fault_Renderer;
     x1           : Guiyom.Coord;
     y1           : Guiyom.Coord;
     x2           : Guiyom.Coord;
     y2           : Guiyom.Coord;
     stroke_width : Guiyom.Coord);

  overriding function get_provider_identity (self : Fault_Renderer)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function accepts_image_resource_family
    (self   : Fault_Renderer;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function accepts_text_resource_family
    (self   : Fault_Renderer;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
     return Boolean;

  overriding procedure draw_paragraph
    (self   : in out Fault_Renderer;
     handle : System.Address;
     x : Guiyom.Coord;
     y : Guiyom.Coord);

  overriding procedure draw_selected_paragraph
    (self : in out Fault_Renderer;
     handle : System.Address;
     x, y : Guiyom.Coord;
     rectangles : Guiyom.Render_Commands.Rectangle_Vectors.Vector;
     background, foreground : Guiyom.Color_RGBA);

  overriding procedure draw_image
    (self       : in out Fault_Renderer;
     handle     : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA);

  overriding procedure draw_svg
    (self       : in out Fault_Renderer;
     handle     : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA);

  overriding function get_width (self : Fault_Renderer) return Integer;

  overriding function get_height (self : Fault_Renderer) return Integer;

  overriding function get_buffer_width
    (self : Fault_Renderer;
     idx  : Guiyom.Frame_Index) return Integer;

  overriding function get_buffer_height
    (self : Fault_Renderer;
     idx  : Guiyom.Frame_Index) return Integer;

  overriding function get_pixels
    (self : in out Fault_Renderer;
     idx  : Guiyom.Frame_Index) return System.Address;

  procedure require_owner (self : Fault_Renderer) is
  begin
    if self.owner = null then
      raise Program_Error with "fault renderer has no owning factory";
    end if;
  end require_owner;

  overriding procedure initialize
    (self   : in out Fault_Renderer;
     width  : Integer;
     height : Integer) is
  begin
    if width <= 0 or else height <= 0 then
      raise Program_Error with "fault renderer dimensions must be positive";
    end if;

    self.width          := width;
    self.height         := height;
    self.buffer_widths  := [others => 0];
    self.buffer_heights := [others => 0];
    self.save_count     := 1;
  end initialize;

  overriding procedure resize
    (self   : in out Fault_Renderer;
     width  : Integer;
     height : Integer) is
  begin
    require_owner (self);
    self.owner.resize_attempt_count :=
      self.owner.resize_attempt_count + 1;
    self.owner.last_resize_width  := width;
    self.owner.last_resize_height := height;

    -- Publish partial concrete state before the injected failure so recovery
    -- cannot rely on the old renderer object remaining usable.
    self.width  := width;
    self.height := height;
    if self.owner.resize_failure_pending then
      self.owner.resize_failure_pending := False;
      raise Storage_Error with "injected target resize allocation failure";
    end if;
  end resize;

  overriding procedure begin_frame
    (self : in out Fault_Renderer;
     idx  : Guiyom.Frame_Index) is
  begin
    require_owner (self);
    self.owner.begin_frame_count := self.owner.begin_frame_count + 1;
    if self.owner.begin_frame_failure_pending then
      self.owner.begin_frame_failure_pending := False;
      raise Storage_Error with "injected frame allocation failure";
    end if;

    self.buffer_widths(idx)  := self.width;
    self.buffer_heights(idx) := self.height;
    self.save_count          := 1;
  end begin_frame;

  overriding procedure end_frame (self : in out Fault_Renderer)
  is
    pragma unreferenced (self);
  begin
    null;
  end end_frame;

  overriding procedure clear
    (self  : in out Fault_Renderer;
     color : Guiyom.Color_RGBA)
  is
    pragma unreferenced (self, color);
  begin
    null;
  end clear;

  overriding procedure save (self : in out Fault_Renderer) is
  begin
    if self.save_count = Integer'last then
      raise Program_Error with "fault renderer save depth exhausted";
    end if;
    self.save_count := self.save_count + 1;
  end save;

  overriding procedure restore (self : in out Fault_Renderer) is
  begin
    if self.save_count <= 1 then
      raise Program_Error with "fault renderer save depth underflow";
    end if;
    self.save_count := self.save_count - 1;
  end restore;

  overriding function get_save_count
    (self : Fault_Renderer;
     idx  : Guiyom.Frame_Index) return Integer
  is
    pragma unreferenced (idx);
  begin
    return self.save_count;
  end get_save_count;

  overriding procedure restore_to_count
    (self  : in out Fault_Renderer;
     idx   : Guiyom.Frame_Index;
     count : Integer)
  is
    pragma unreferenced (idx);
  begin
    if count < 1 or else count > self.save_count then
      raise Program_Error with "invalid fault renderer restore depth";
    end if;
    self.save_count := count;
  end restore_to_count;

  overriding procedure set_scale
    (self   : in out Fault_Renderer;
     scales : Guiyom.Scale_Set)
  is
    pragma unreferenced (self);
  begin
    Guiyom.validate (scales.display_scale);
  end set_scale;

  overriding procedure translate
    (self   : in out Fault_Renderer;
     dx : Guiyom.Coord;
     dy : Guiyom.Coord)
  is
    pragma unreferenced (self, dx, dy);
  begin
    null;
  end translate;

  overriding procedure clip_rect
    (self       : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     w : Guiyom.Coord;
     h : Guiyom.Coord)
  is
    pragma unreferenced (self, x, y, w, h);
  begin
    null;
  end clip_rect;

  overriding procedure set_color
    (self  : in out Fault_Renderer;
     color : Guiyom.Color_RGBA)
  is
    pragma unreferenced (self, color);
  begin
    null;
  end set_color;

  overriding procedure fill_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord)
  is
    pragma unreferenced (self, x, y, width, height);
  begin
    null;
  end fill_rect;

  overriding procedure fill_inset_rect_border
    (self         : in out Fault_Renderer;
     rect         : Guiyom.Rect;
     border_width : Guiyom.Coord)
  is
    pragma unreferenced (self, rect, border_width);
  begin
    null;
  end fill_inset_rect_border;

  overriding procedure fill_inset_r_rect_border
    (self : in out Fault_Renderer;
     rect : Guiyom.Rect;
     radii : Guiyom.Render_Commands.Corner_Radii;
     border_width : Guiyom.Coord)
  is
    pragma Unreferenced (self, rect, radii, border_width);
  begin
    null;
  end fill_inset_r_rect_border;

  overriding procedure draw_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     stroke_width : Guiyom.Coord)
  is
    pragma unreferenced (self, x, y, width, height, stroke_width);
  begin
    null;
  end draw_rect;

  overriding procedure fill_rect_as_float
    (self          : in out Fault_Renderer;
     x : Float;
     y : Float;
     width  : Float;
     height : Float)
  is
    pragma unreferenced (self, x, y, width, height);
  begin
    null;
  end fill_rect_as_float;

  overriding procedure fill_triangle
    (self   : in out Fault_Renderer;
     x, y   : Guiyom.Coord;
     points : Guiyom.Render_Commands.Triangle_Points)
  is
    pragma Unreferenced (self, x, y, points);
  begin
    null;
  end fill_triangle;

  overriding procedure fill_r_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord)
  is
    pragma unreferenced (self, x, y, width, height, radius);
  begin
    null;
  end fill_r_rect;

  overriding procedure draw_r_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord)
  is
    pragma unreferenced
      (self, x, y, width, height, radius, stroke_width);
  begin
    null;
  end draw_r_rect;

  overriding procedure fill_r_rect_corners
    (self          : in out Fault_Renderer;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii)
  is
    pragma unreferenced (self, x, y, width, height, radii);
  begin
    null;
  end fill_r_rect_corners;

  overriding procedure draw_r_rect_corners
    (self          : in out Fault_Renderer;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii;
     stroke_width : Guiyom.Coord)
  is
    pragma unreferenced (self, x, y, width, height, radii, stroke_width);
  begin
    null;
  end draw_r_rect_corners;

  overriding procedure draw_dashed_r_rect
    (self          : in out Fault_Renderer;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord)
  is
    pragma unreferenced
      (self, x, y, width, height, radius, stroke_width);
  begin
    null;
  end draw_dashed_r_rect;

  overriding procedure draw_line
    (self         : in out Fault_Renderer;
     x1           : Guiyom.Coord;
     y1           : Guiyom.Coord;
     x2           : Guiyom.Coord;
     y2           : Guiyom.Coord;
     stroke_width : Guiyom.Coord)
  is
    pragma unreferenced (self, x1, y1, x2, y2, stroke_width);
  begin
    null;
  end draw_line;

  overriding function get_provider_identity (self : Fault_Renderer)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.NULL_PROVIDER_ID;
  end get_provider_identity;

  overriding function accepts_image_resource_family
    (self   : Fault_Renderer;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self, family);
  begin
    return False;
  end accepts_image_resource_family;

  overriding function accepts_text_resource_family
    (self   : Fault_Renderer;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
     return Boolean
  is
  begin
    return self.owner.paragraph_drawing_enabled and then
      not Guiyom.Provider_Identity.is_null (family);
  end accepts_text_resource_family;

  overriding procedure draw_paragraph
    (self   : in out Fault_Renderer;
     handle : System.Address;
     x : Guiyom.Coord;
     y : Guiyom.Coord)
  is
    pragma unreferenced (handle, x, y);
  begin
    if self.owner.paragraph_draw_failure_pending then
      self.owner.paragraph_draw_failure_pending := False;
      raise Storage_Error with "injected paragraph draw failure";
    end if;
  end draw_paragraph;

  overriding procedure draw_selected_paragraph
    (self : in out Fault_Renderer;
     handle : System.Address;
     x, y : Guiyom.Coord;
     rectangles : Guiyom.Render_Commands.Rectangle_Vectors.Vector;
     background, foreground : Guiyom.Color_RGBA) is
    pragma Unreferenced (handle, x, y, rectangles, background, foreground);
  begin
    if self.owner.paragraph_draw_failure_pending then
      self.owner.paragraph_draw_failure_pending := False;
      raise Storage_Error with "injected paragraph draw failure";
    end if;
  end draw_selected_paragraph;

  overriding procedure draw_image
    (self       : in out Fault_Renderer;
     handle     : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA)
  is
    pragma unreferenced (self, handle, x, y, w, h, color_mode, foreground);
  begin
    null;
  end draw_image;

  overriding procedure draw_svg
    (self       : in out Fault_Renderer;
     handle     : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA)
  is
    pragma unreferenced (self, handle, x, y, w, h, color_mode, foreground);
  begin
    null;
  end draw_svg;

  overriding function get_width (self : Fault_Renderer) return Integer is
  begin
    return self.width;
  end get_width;

  overriding function get_height (self : Fault_Renderer) return Integer is
  begin
    return self.height;
  end get_height;

  overriding function get_buffer_width
    (self : Fault_Renderer;
     idx  : Guiyom.Frame_Index) return Integer is
  begin
    return self.buffer_widths(idx);
  end get_buffer_width;

  overriding function get_buffer_height
    (self : Fault_Renderer;
     idx  : Guiyom.Frame_Index) return Integer is
  begin
    return self.buffer_heights(idx);
  end get_buffer_height;

  overriding function get_pixels
    (self : in out Fault_Renderer;
     idx  : Guiyom.Frame_Index) return System.Address is
  begin
    if self.buffer_widths(idx) <= 0 or else
       self.buffer_heights(idx) <= 0
    then
      return System.NULL_ADDRESS;
    end if;
    return System'to_address (16#BEEF#);
  end get_pixels;

  overriding function create_renderer
    (self     : in out Fault_Factory;
     width    : Integer;
     height   : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
     return Clair.Status.Code
  is
    candidate : Guiyom.Renderer.Renderer_Access := null;
  begin
    renderer                  := null;
    self.create_attempt_count := self.create_attempt_count + 1;
    self.last_create_width    := width;
    self.last_create_height   := height;

    if self.create_failure_pending then
      self.create_failure_pending := False;
      return Clair.Status.OUT_OF_MEMORY;
    elsif width <= 0 or else height <= 0 then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    begin
      candidate := new Fault_Renderer;
      declare
        concrete : Fault_Renderer renames Fault_Renderer(candidate.all);
      begin
        concrete.owner := self'unchecked_access;
        concrete.initialize (width, height);
        Guiyom.Renderer.establish_initial_target_generation (concrete);
      end;
    exception
      when Storage_Error =>
        if candidate /= null then
          Guiyom.Renderer.free (candidate);
        end if;
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        if candidate /= null then
          Guiyom.Renderer.free (candidate);
        end if;
        return Clair.Status.INTERNAL_ERROR;
    end;

    renderer                 := candidate;
    self.live_renderer_count := self.live_renderer_count + 1;
    if self.partial_create_failure_pending then
      self.partial_create_failure_pending := False;
      return Clair.Status.OUT_OF_MEMORY;
    end if;

    return Clair.Status.OK;
  end create_renderer;

  overriding function destroy_renderer
    (self     : in out Fault_Factory;
     renderer : in out Guiyom.Renderer.Renderer_Access)
     return Clair.Status.Code is
  begin
    if renderer = null or else
       not (renderer.all in Fault_Renderer'class)
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    declare
      concrete : Fault_Renderer renames Fault_Renderer(renderer.all);
    begin
      if concrete.owner = null or else
         concrete.owner.all'address /= self'address
      then
        return Clair.Status.INVALID_ARGUMENT;
      end if;
    end;

    self.destroy_attempt_count := self.destroy_attempt_count + 1;
    if self.destroy_failure_pending then
      if self.destroy_successes_before_failure = 0 then
        self.destroy_failure_pending := False;
        return Clair.Status.INTERNAL_ERROR;
      end if;
      self.destroy_successes_before_failure :=
        self.destroy_successes_before_failure - 1;
    end if;

    begin
      Guiyom.Renderer.free (renderer);
    exception
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;

    if renderer /= null or else self.live_renderer_count = 0 then
      return Clair.Status.INTERNAL_ERROR;
    end if;

    self.live_renderer_count := self.live_renderer_count - 1;
    self.destroy_count       := self.destroy_count + 1;
    return Clair.Status.OK;
  end destroy_renderer;

  procedure trigger_shutdown (self : in out Context) is
  begin
    -- Direct mutation of the private synchronization state to simulate
    -- thread termination during concurrency stress tests.
    self.is_shutdown := 1;
    Ada.Synchronous_Task_Control.set_true (self.wakeup_event);
  end trigger_shutdown;

  function has_worker (self : Context) return Boolean is
  begin
    return self.worker_task /= System.NULL_ADDRESS;
  end has_worker;

  function worker_start_count (self : Context) return Natural is
  begin
    return self.lifecycle.worker_start_count;
  end worker_start_count;

  function worker_stop_count (self : Context) return Natural is
  begin
    return self.lifecycle.worker_stop_count;
  end worker_stop_count;

  procedure advance_target_generation_for_test (self : in out Object'class) is
  begin
    Guiyom.Renderer.advance_target_generation (self);
  end advance_target_generation_for_test;

  procedure invalidate_target_generation_for_test (self : in out Object'class)
  is
  begin
    Guiyom.Renderer.invalidate_target_generation (self);
  end invalidate_target_generation_for_test;

  function factory_access (self : aliased in out Fault_Factory)
     return Guiyom.Renderer_Factory.Factory_Access is
  begin
    return self'unchecked_access;
  end factory_access;

  procedure fail_next_create (self : in out Fault_Factory) is
  begin
    self.create_failure_pending := True;
  end fail_next_create;

  procedure fail_next_partial_create (self : in out Fault_Factory) is
  begin
    self.partial_create_failure_pending := True;
  end fail_next_partial_create;

  procedure fail_next_destroy (self : in out Fault_Factory) is
  begin
    fail_destroy_after (self, 0);
  end fail_next_destroy;

  procedure fail_destroy_after
    (self : in out Fault_Factory; successful_attempts : Natural) is
  begin
    self.destroy_failure_pending := True;
    self.destroy_successes_before_failure := successful_attempts;
  end fail_destroy_after;

  procedure fail_next_resize (self : in out Fault_Factory) is
  begin
    self.resize_failure_pending := True;
  end fail_next_resize;

  procedure fail_next_paragraph_draw (self : in out Fault_Factory) is
  begin
    self.paragraph_drawing_enabled := True;
    self.paragraph_draw_failure_pending := True;
  end fail_next_paragraph_draw;

  procedure fail_next_begin_frame (self : in out Fault_Factory) is
  begin
    self.begin_frame_failure_pending := True;
  end fail_next_begin_frame;

  function capture_fault_snapshot (self : Fault_Factory)
  return Fault_Snapshot is
  begin
    return
      (create_attempt_count  => self.create_attempt_count,
       destroy_attempt_count => self.destroy_attempt_count,
       destroy_count         => self.destroy_count,
       live_renderer_count   => self.live_renderer_count,
       resize_attempt_count  => self.resize_attempt_count,
       begin_frame_count     => self.begin_frame_count,
       last_create_width    => self.last_create_width,
       last_create_height   => self.last_create_height,
       last_resize_width    => self.last_resize_width,
       last_resize_height   => self.last_resize_height);
  end capture_fault_snapshot;

end Guiyom.Renderer.Tester;
