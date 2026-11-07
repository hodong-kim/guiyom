-- ============================================================================
-- guiyom-renderer.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Resources;
with Guiyom.Render_Commands;
with System;
with Ada.Finalization;
with Ada.Synchronous_Task_Control;
with Guiyom.Provider_Identity;
with Guiyom.Window_Control;
with Interfaces;

package Guiyom.Renderer is

  type Render_Target_Generation is new Interfaces.Unsigned_64;
  INITIAL_RENDER_TARGET_GENERATION : constant Render_Target_Generation := 0;

  type Render_Job is limited record
    target_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    target_width  : Integer := 0;
    target_height : Integer := 0;
    configuration_revision :
      Guiyom.Window_Control.Configuration_Revision :=
        Guiyom.Window_Control.INITIAL_CONFIGURATION_REVISION;
    batch         : aliased Guiyom.Render_Commands.Batch;
  end record;

  -- Abstract interface defining operations for native rendering engines.
  --
  -- Limited_Controlled is used only as a fallback cleanup boundary for native
  -- renderer-owned objects such as surfaces, pixmaps, paints, and typography
  -- handles.  It must not start renderer worker tasks, acquire display/backend
  -- connections, or silently convert external startup failures into object
  -- construction side effects.
  --
  -- The renderer worker lifecycle is explicit and is owned by Context through
  -- start_loop and stop_loop.
  type Object is abstract new Ada.Finalization.Limited_Controlled with private;
  type Renderer_Access is access all Object'class;

  type Render_Callback is access procedure
    (user_data     : System.Address;
     handle        : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Window_Control.Configuration_Revision;
     batch         : access constant Guiyom.Render_Commands.Batch;
     idx           : Guiyom.Frame_Index);

  type Handoff_Available_Callback is access procedure
    (user_data     : System.Address;
     target_handle : Guiyom.Window_Handle);

  type Display_Delegate is record
    user_data    : System.Address := System.NULL_ADDRESS;
    render       : Render_Callback := null;
  end record;

  type Context is limited private;

  procedure start_loop
    (self              : aliased in out Context;
     delegate          : Display_Delegate;
     handoff_available : Handoff_Available_Callback := null);

  procedure stop_loop
    (self            : in out Context;
     deferred_target : out Guiyom.Window_Handle);
  procedure stop_loop  (self : in out Context);
  procedure reset      (self : in out Context);

  function get_write_index (self : Context) return Guiyom.Frame_Index;

  procedure try_submit_write
    (self              : in out Context;
     submitted         : out Boolean;
     retry_immediately : out Boolean);

  procedure submit_write (self : in out Context);

  procedure cancel_deferred_target
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     canceled : out Boolean);

  procedure wait_new_frame
    (self             : in out Context;
     idx              : out Guiyom.Frame_Index;
     is_killed        : out Boolean;
     handoff_released : out Boolean;
     handoff_target   : out Guiyom.Window_Handle);

  procedure wait_new_frame
    (self             : in out Context;
     idx              : out Guiyom.Frame_Index;
     is_killed        : out Boolean;
     handoff_released : out Boolean);

  procedure wait_new_frame
    (self      : in out Context;
     idx       : out Guiyom.Frame_Index;
     is_killed : out Boolean);

  procedure draw_batch
    (self  : in out Object'class;
     batch : Guiyom.Render_Commands.Batch;
     idx   : Guiyom.Frame_Index);

  function get_pixels
    (self : in out Object;
     idx  : Guiyom.Frame_Index) return System.Address is abstract;

  procedure initialize
    (self   : in out Object;
     width  : Integer;
     height : Integer) is abstract;

  -- A successful resize changes the current target but shall not reclaim a
  -- completed frame slot until that slot is next entered through begin_frame.
  -- Display may still be presenting another slot from the previous generation.
  -- Raster accounting therefore retains the larger per-slot reservation until
  -- successful slot reuse proves the previous storage retired.
  procedure resize
    (self   : in out Object;
     width  : Integer;
     height : Integer) is abstract;

  procedure resize_target_if_needed
    (self   : in out Object'class;
     width  : Integer;
     height : Integer);

  function current_target_generation (self : Object'class)
  return Render_Target_Generation;

  function frame_target_generation
    (self : Object'class;
     idx  : Guiyom.Frame_Index) return Render_Target_Generation;

  -- When replacing raster storage for one frame slot, the implementation must
  -- retire the previous slot storage before acquiring replacement storage that
  -- would exceed the greater of the old and current target byte extents. On
  -- successful return get_buffer_width/get_buffer_height describe the concrete
  -- storage now owned by that slot.
  procedure begin_frame
    (self : in out Object;
     idx  : Guiyom.Frame_Index) is abstract;

  procedure end_frame (self : in out Object) is abstract;

  procedure clear
    (self  : in out Object;
     color : Guiyom.Color_RGBA) is abstract;

  procedure save       (self : in out Object) is abstract;
  procedure restore    (self : in out Object) is abstract;

  -- Interrogates the underlying rendering engine for the current state stack
  -- depth.
  function get_save_count
    (self : Object;
     idx  : Guiyom.Frame_Index)
  return Integer is abstract;

  -- Reverts the rendering engine's state stack to a specific depth.
  procedure restore_to_count
    (self  : in out Object;
     idx   : Guiyom.Frame_Index;
     count : Integer) is abstract;

  procedure set_scale
    (self   : in out Object;
     scales : Guiyom.Scale_Set) is abstract;

  procedure translate
    (self : in out Object;
     dx   : Guiyom.Coord;
     dy   : Guiyom.Coord) is abstract;
  procedure clip_rect
    (self : in out Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord;
     w    : Guiyom.Coord;
     h    : Guiyom.Coord) is abstract;

  procedure set_color
    (self  : in out Object;
     color : Guiyom.Color_RGBA) is abstract;

  procedure fill_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord) is abstract;

  -- A single inside contour. Batch preflight checks positive extents,
  -- representable endpoints and nonnegative width. Zero width paints nothing;
  -- an exhausted inner axis paints the complete outer rectangle.
  procedure fill_inset_rect_border
    (self         : in out Object;
     rect         : Guiyom.Rect;
     border_width : Guiyom.Coord) is abstract;

  -- One rounded outer-minus-inner coverage operation, not four edge fills.
  -- Preserves the outer radii; exhausted inner axes paint the whole shape.
  -- The command preflight owns endpoint/radius validation.
  procedure fill_inset_r_rect_border
    (self         : in out Object;
     rect         : Guiyom.Rect;
     radii        : Guiyom.Render_Commands.Corner_Radii;
     border_width : Guiyom.Coord) is abstract;

  -- Centered outline with the exact logical stroke width carried by Rect.
  -- Zero suppresses paint. Batch preflight rejects negative dimensions/width
  -- and unrepresentable endpoints before native frame entry.
  procedure draw_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     stroke_width : Guiyom.Coord) is abstract;

  procedure fill_rect_as_float
    (self          : in out Object;
     x : Float;
     y : Float;
     width  : Float;
     height : Float) is abstract;

  procedure fill_triangle
    (self   : in out Object;
     x, y   : Guiyom.Coord;
     points : Guiyom.Render_Commands.Triangle_Points) is abstract;

  procedure fill_r_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord) is abstract;

  procedure draw_r_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord) is abstract;

  procedure fill_r_rect_corners
    (self          : in out Object;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii) is abstract;

  procedure draw_r_rect_corners
    (self          : in out Object;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii;
     stroke_width : Guiyom.Coord) is abstract;

  procedure draw_dashed_r_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord) is abstract;

  procedure draw_line
    (self         : in out Object;
     x1           : Guiyom.Coord;
     y1           : Guiyom.Coord;
     x2           : Guiyom.Coord;
     y2           : Guiyom.Coord;
     stroke_width : Guiyom.Coord) is abstract;

  function get_provider_identity (self : Object)
  return Guiyom.Provider_Identity.Provider_Id is abstract;

  function accepts_image_resource_family
    (self   : Object;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is abstract;

  --! summary: Reports whether this renderer accepts one text-resource family.
  --! notes: This check is a renderer execution-boundary guard.  Rendering
  --! profiles still reject incompatible provider combinations before Runtime
  --! acquisition.
  function accepts_text_resource_family
    (self   : Object;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is abstract;

  -- Raw backend execution hooks. A caller sharing a Guiyom-owned paragraph
  -- must hold its Render_Resources.Paragraph_Execution_Guard through the call.
  -- Framework batch execution supplies that guard. The backend must not enter
  -- LCBS, build layouts, or recursively paint the same paragraph while guarded.
  procedure draw_paragraph
    (self   : in out Object;
     handle : System.Address;
     x : Guiyom.Coord;
     y : Guiyom.Coord) is abstract;

  procedure draw_selected_paragraph
    (self : in out Object;
     handle : System.Address;
     x, y : Guiyom.Coord;
     rectangles : Guiyom.Render_Commands.Rectangle_Vectors.Vector;
     background, foreground : Guiyom.Color_RGBA) is abstract;

  procedure draw_image
    (self   : in out Object;
     handle : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA) is abstract;

  procedure draw_svg
    (self   : in out Object;
     handle : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA) is abstract;

  function get_width  (self : Object) return Integer is abstract;
  function get_height (self : Object) return Integer is abstract;

  function get_buffer_width
    (self : Object;
     idx  : Guiyom.Frame_Index) return Integer is abstract;

  function get_buffer_height
    (self : Object;
     idx  : Guiyom.Frame_Index) return Integer is abstract;

  procedure free (self : in out Renderer_Access);

private

  type Lifecycle_Diagnostics is record
    worker_start_count : Natural := 0;
    worker_stop_count  : Natural := 0;
  end record;

  type Buffer_Array is array (Guiyom.Frame_Index)
    of aliased Render_Job;

  type Atomic_Index is mod 256;
  pragma atomic (Atomic_Index);

  -- Resource management context representing the swap chain state.
  type Context is limited record
    buffers      : Buffer_Array;
    delegate     : Display_Delegate;
    handoff_available : Handoff_Available_Callback := null;

    -- This narrow boundary protects only Renderer slot-role transitions and
    -- one exact generated-Surface fairness priority.  It is never held while
    -- executing a renderer or Session callback.
    handoff_mutex : Guiyom.Mutex;
    deferred_target : Guiyom.Window_Handle :=
      Guiyom.NULL_WINDOW_HANDLE;
    handoff_notification_pending : Boolean := False;

    write_idx    : Atomic_Index := 0;
    read_idx     : Atomic_Index := 1;
    ready_slot   : aliased Atomic_Index := 2;
    is_sleeping  : aliased Atomic_Index := 0;
    is_shutdown  : aliased Atomic_Index := 0;
    wakeup_event : Ada.Synchronous_Task_Control.Suspension_Object;
    worker_task  : System.Address := System.NULL_ADDRESS;
    lifecycle     : Lifecycle_Diagnostics;
  end record;

  pragma warnings (off, "no component clause given for ""wakeup_event""");
  pragma warnings (off, "no component clause given for ""buffers""");
  pragma warnings (off, "no component clause given for ""worker_task""");
  pragma warnings (off, "no component clause given for ""lifecycle""");
  pragma warnings
    (off, "no component clause given for ""handoff_available""");
  pragma warnings (off, "no component clause given for ""handoff_mutex""");
  pragma warnings
    (off, "no component clause given for ""deferred_target""");
  pragma warnings
    (off,
     "no component clause given for ""handoff_notification_pending""");
  for Context use record
    write_idx    at   0 range 0 .. 7;
    read_idx     at  64 range 0 .. 7;
    ready_slot   at 128 range 0 .. 7;
    is_sleeping  at 192 range 0 .. 7;
    is_shutdown  at 193 range 0 .. 7;
  end record;
  pragma warnings (on, "no component clause given for ""wakeup_event""");
  pragma warnings (on, "no component clause given for ""buffers""");
  pragma warnings (on, "no component clause given for ""worker_task""");
  pragma warnings (on, "no component clause given for ""lifecycle""");
  pragma warnings
    (on, "no component clause given for ""handoff_available""");
  pragma warnings (on, "no component clause given for ""handoff_mutex""");
  pragma warnings
    (on, "no component clause given for ""deferred_target""");
  pragma warnings
    (on,
     "no component clause given for ""handoff_notification_pending""");

  type Frame_Target_Generation_Array is array (Guiyom.Frame_Index)
    of Render_Target_Generation;

  type Object is abstract new Ada.Finalization.Limited_Controlled with record
    target_generation : Render_Target_Generation :=
      INITIAL_RENDER_TARGET_GENERATION;
    frame_target_generations : Frame_Target_Generation_Array :=
      [others => INITIAL_RENDER_TARGET_GENERATION];
  end record;

  procedure establish_initial_target_generation (self : in out Object'class);

  procedure advance_target_generation (self : in out Object'class);

  procedure invalidate_target_generation (self : in out Object'class);

  -- Base renderer objects do not own worker lifecycle resources.  Concrete
  -- renderer implementations may override Finalize only to release native
  -- resources owned by the renderer object itself.
  overriding procedure finalize (self : in out Object) is null;

end Guiyom.Renderer;
