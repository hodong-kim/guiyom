-- ============================================================================
-- guiyom-widget.ads
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Ada.Exceptions;
limited private with Guiyom.Session;
with Guiyom.Render_Commands;
with System;
private with Ada.Real_Time;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Text_Input;
private with Guiyom.Text_Input.Composition_Storage;
with Ada.Containers.Vectors;
with Guiyom.DnD;
with Guiyom.Events;
with Guiyom.Image_Resource_Factory;
with Ada.Task_Identification;
with Guiyom.Theme;
private with Guiyom.Protocol.Widget_Lifecycle;
private with Guiyom.Protocol.Pointer_Capture;
private with Guiyom.Protocol.Window_Lifecycle;
private with Guiyom.Protocol.Locking;
with Guiyom.Text_Layout_Factory;
with Interfaces;
with Interfaces.C;

package Guiyom.Widget is

  -- Abstract base type for all UI widget components.
  type Object is abstract tagged limited private;
  type Widget_Access is access all Object'class;
  type Boundary_Lease is limited private;
  subtype Lock_Token is Boundary_Lease;

  -- Request intent is distinct from effective focus-visible paint state.
  -- Preserve inherits Focus.Context's retained intent within the same LCBS
  -- transition, not the current Widget's active/native-focus mirror.
  type Focus_Indicator_Policy is
    (Show_Indicator, Hide_Indicator, Preserve_Current_Indicator);

  type Focus_Context is private;
  type Focus_Effects is limited private;
  type Focus_Transition is limited private;

  type Focus_Failure_Phase is
    (Focus_Effects_Cleanup, Focus_Notification, Focus_Hold_Release,
     Focus_Completion);
  type Focus_Failure_Phases is array (Focus_Failure_Phase) of Boolean;
  type Focus_Failure_Category is
    (No_Focus_Failure, Focus_Constraint_Error, Focus_Program_Error,
     Focus_Storage_Error, Focus_Tasking_Error, Focus_Other_Error);
  type Focus_Failure_Summary is record
    count          : Interfaces.Unsigned_32 := 0;
    saturated      : Boolean := False;
    phases         : Focus_Failure_Phases := [others => False];
    first_category : Focus_Failure_Category := No_Focus_Failure;
  end record;

  -- Caller-owned bounded secondary diagnostics survive ownership settlement.
  -- No persistent history or ownership of exception strings is implied.
  function get_focus_failure_summary (transition : Focus_Transition)
  return Focus_Failure_Summary;

  -- Complete only after releasing every caller-owned LCBS lease. The carrier
  -- owns exact participants/root and survives topology changes and reentry.
  procedure complete_focus_transition
    (transition       : in out Focus_Transition;
     suppress_failure : Boolean := False);
  type Pointer_Context is private;
  type Input_Retirement_Cleanup is private;
  type Input_Retirement_Scope is (Pointer_Input, Keyboard_Input, All_Input);

  -- Owner-specific preflight must not mutate state. Commit performs only
  -- preflighted bounded logical changes; it may move exact ownership into
  -- effects, but may not allocate, invoke callbacks or release resources.
  function preflight_focus_state_locked
    (self    : in out Object;
     focused : Boolean)
  return Boolean is (True);
  procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Focus_Effects) is null;
  procedure settle_focus_effects
    (self    : in out Object;
     effects : in out Focus_Effects);
  procedure acquire_focus_context
    (self    : in out Object'class;
     context : Focus_Context;
     lease   : out Lock_Token;
     current : out Boolean);

  -- Stateful pointer hooks use this instead of acquiring an unqualified lock.
  -- A False result returns no held lease and authorizes no local mutation.
  procedure acquire_pointer_context
    (self : in out Object'class; context : Pointer_Context;
     lease : out Lock_Token; current : out Boolean);

  -- Internal retirement extension seam. Capture only immutable cleanup data
  -- under LCBS; settlement runs off-lock against that exact capability even
  -- when input observation authority is exhausted or stale.
  procedure capture_input_cleanup_locked
    (self : in out Object; cleanup : in out Input_Retirement_Cleanup) is null;
  procedure settle_input_cleanup
    (self : in out Object; cleanup : Input_Retirement_Cleanup) is null;

  -- Bounded local logical clearing only: no allocation, callbacks, external
  -- models, provider operations or resource release while LCBS is held.
  procedure on_input_retired_locked
    (self : in out Object; scope : Input_Retirement_Scope;
     repaint_needed : in out Boolean) is null;


  type Listener_Id is new Interfaces.Unsigned_64;
  NULL_LISTENER_ID : constant Listener_Id := 0;

  -- Event handler signature. Returns True if the event is consumed.
  type Event_Handler is access function (
    sender    : access Object'class;
    ev        : access constant Guiyom.Events.Event;
    user_data : System.Address) return Boolean;

  -- Compatibility entry point for C ABI listeners.
  -- The exact C function pointer is retained for the listener registration
  -- lifetime; it is never transmuted through an object/data address.
  type C_Event_Handler is access function
    (sender    : System.Address;
     ev        : System.Address;
     user_data : System.Address) return Interfaces.C.C_bool
    with convention => c;

  -- Attaches a child widget to the hierarchical tree.
  procedure add_child
    (self  : in out Object'class;
     child : Widget_Access);

  -- Binds the Runtime-selected text layout factory to one widget sub-tree.
  -- A null factory removes the binding and releases factory-owned layouts.
  procedure bind_text_layout_factory
    (self    : in out Object'class;
     factory : Guiyom.Text_Layout_Factory.Factory_Access);

  -- Returns the cached sub-tree text layout factory without provider lookup.
  function get_text_layout_factory (self : in out Object'class)
  return Guiyom.Text_Layout_Factory.Factory_Access;

  -- Binds the Runtime-selected image factory to one widget sub-tree.
  procedure bind_image_resource_factory
    (self    : in out Object'class;
     factory : Guiyom.Image_Resource_Factory.Factory_Access);

  function get_image_resource_factory (self : in out Object'class)
  return Guiyom.Image_Resource_Factory.Factory_Access;

  -- Detaches a child widget from the hierarchical tree without destroying it.
  procedure remove_child
    (self  : in out Object'class;
     child : Widget_Access);

  -- Public logical finalization entry point.
  --
  -- Finalize owns lifecycle orchestration and is intentionally class-wide so
  -- derived Widgets cannot replace the admission boundary.  It performs
  -- logical teardown and resource cleanup without reclaiming object storage or
  -- clearing caller-owned access values.
  procedure finalize (self : in out Object'class);

  -- Derived lifecycle hooks.  Guiyom calls these only after Alive admission
  -- has closed.  on_destroying runs before owned child finalization so a
  -- derived Widget can detach cross-references or retiring interactions.
  -- on_finalize_owned_resources runs after children are logically finalized
  -- and before the Widget commits Destroyed.  A hook may be retried if it
  -- raises; it must restore every still-owned resource before propagating a
  -- failure.  Applications shall not invoke these hooks directly.
  procedure on_destroying (self : in out Object) is null;
  procedure on_finalize_owned_resources (self : in out Object) is null;

  -- Ownership-aware heap destruction entry point.
  --
  -- Finalizes a heap-owned widget sub-tree when needed, reclaims object storage
  -- when allowed, and clears the caller's access value.
  -- On exception, a raw access value does not report whether reclamation
  -- consumed ownership. Its remaining value alone never authorizes retry.
  procedure destroy (self : in out Widget_Access);

  -- Retains a live widget for lock-free callback, traversal, or snapshot use.
  --
  -- This is not ownership reference counting.  It is a short-lived physical
  -- reclamation barrier: tree/session ownership still decides destruction,
  -- while retain_live/release_live prevents storage from being freed while a
  -- caller consumes a snapshot outside the tree lock.
  function retain_live (widget : Widget_Access) return Boolean;

  -- Releases a retain_live barrier. As with destroy, an exception is not a
  -- consumption receipt and does not by itself authorize another release.
  procedure release_live (widget : Widget_Access);

  -- Internal primitive used by Guiyom.Session widget GC only.
  --
  -- Normal callers must use destroy.  This entry point only performs the
  -- final physical storage reclamation check for a widget that has already
  -- been placed in a session-owned reclamation queue.
  -- The stable receipt belongs to the Session's current work slot. It is
  -- consumed at queue transfer or hold consumption, before any fallible tail.
  -- An exceptional raw destroy/release pointer is not such a receipt.
  procedure reclaim_storage_from_session_gc
    (widget : Widget_Access; consumed : not null access Boolean);

  -- Hierarchical sub-tree lock delegation uses Boundary_Lease so every
  -- acquisition carries an exact target-generation pin.
  procedure acquire
    (self  : in out Object'class;
     lease : in out Boundary_Lease);

  procedure release (lease : in out Boundary_Lease);

  -- Unified event dispatcher routing to specific handlers or user callbacks.
  procedure dispatch_event
    (self  : in out Object'class;
     ev_id : Guiyom.Events.Event_Type;
     ev    : access constant Guiyom.Events.Event);

  -- Non-virtual interface entry points.  These acquire the widget lock before
  -- dispatching to the corresponding polymorphic hook.
  procedure measure
    (self        : in out Object'class;
     constraints : Guiyom.Measure_Constraints);

  procedure arrange
    (self           : in out Object'class;
     allocated_rect : Guiyom.Rect);
  procedure draw
    (self  : in out Object'class;
     batch : in out Guiyom.Render_Commands.Batch);

  -- Polymorphic event hooks for specific widget implementations.
  function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints) return Guiyom.Measure_Result;
  procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect) is null;
  procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch) is null;
  procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access) is null;

  procedure on_image_resource_factory_changed
    (self     : in out Object;
     previous : Guiyom.Image_Resource_Factory.Factory_Access;
     current  : Guiyom.Image_Resource_Factory.Factory_Access) is null;

  -- Non-virtual admission entry. Derived hooks receive the reserved context.
  procedure on_button_press
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event);

  procedure on_button_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     context : Pointer_Context);

  -- Non-virtual admission entry. Derived hooks receive the reserved context.
  procedure on_button_release
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event);

  procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     context : Pointer_Context);

  -- Non-virtual admission entry. Derived hooks receive the reserved context.
  procedure on_mouse_motion
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event);

  procedure on_mouse_motion
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     context : Pointer_Context);

  procedure on_mouse_wheel
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  -- Non-virtual admission entry. Derived hooks receive the reserved context.
  procedure on_mouse_enter
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event);

  procedure on_mouse_enter
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     context : Pointer_Context) is null;

  -- Non-virtual admission entry. Derived hooks receive the reserved context.
  procedure on_mouse_leave
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event);

  procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     context : Pointer_Context) is null;

  -- Backend-neutral internal drag-and-drop semantic hooks.  DND-01 keeps no
  -- per-Widget DnD registration/state: ordinary Widgets pay only dispatch-table
  -- surface, while a concrete derived Widget opts in by overriding these hooks.
  -- Window routing invokes them only after obtaining an Alive retain and never
  -- while Window/Widget LCBS authority is held.
  function on_drag_start (self : in out Object) return Guiyom.DnD.Offer is
    (Guiyom.DnD.EMPTY_OFFER);

  function on_drag_accept
    (self  : in out Object;
     offer : Guiyom.DnD.Offer) return Boolean is (False);

  -- Presentation transition hooks are emitted only when the accepted target
  -- changes.  Unchanged motion over the same target invokes neither hook.
  procedure on_drag_enter (self : in out Object) is null;

  procedure on_drag_leave (self : in out Object) is null;

  function on_drag_drop
    (self  : in out Object;
     offer : Guiyom.DnD.Offer) return Boolean is (False);

  procedure on_drag_finished
    (self   : in out Object;
     result : Guiyom.DnD.Terminal_Result) is null;

  -- Called for Mouse_Cancel, Key_Cancel, and Input_Reset after the event has
  -- entered the non-virtual dispatch boundary. Local state was already cleared
  -- by on_input_retired_locked. Qualified derived hooks deliver only outside
  -- effects and cannot replace mandatory retirement or listener/event routing.
  -- Non-virtual admission entry. Derived hooks receive the reserved context.
  procedure on_input_reset
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event);

  procedure on_input_reset
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     context : Pointer_Context);

  procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event) is null;

  procedure on_key_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event) is null;

  procedure on_focus_in
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event);
  procedure on_focus_out
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event);

  -- Logical preparation is mandatory and precedes these outside notifications.
  procedure on_focus_in
    (self    : in out Object;
     ev      : access constant Guiyom.Events.Event;
     context : Focus_Context) is null;
  procedure on_focus_out
    (self    : in out Object;
     ev      : access constant Guiyom.Events.Event;
     context : Focus_Context) is null;

  -- Registers a listener without returning its listener identifier.
  procedure add_listener
    (self      : in out Object'class;
     event     : Guiyom.Events.Event_Type;
     handler   : Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS);

  -- Registers a listener and returns its listener identifier.
  function add_listener
    (self      : in out Object'class;
     event     : Guiyom.Events.Event_Type;
     handler   : Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
  return Listener_Id;

  function add_c_listener
    (self      : in out Object'class;
     event     : Guiyom.Events.Event_Type;
     handler   : C_Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
  return Listener_Id;

  -- Removes a listener by generational handle.
  procedure remove_listener
    (self  : in out Object'class;
     event : Guiyom.Events.Event_Type;
     id    : Listener_Id);

  -- Triggers a global repaint by invalidating the entire widget geometry.
  procedure repaint (self : in out Object'class);

  -- Bubbles up a dirty region invalidation request to the root window.
  procedure invalidate
    (self       : in out Object'class;
     dirty_area : Guiyom.Rect);

  -- Bubbles up a layout invalidation request to the root window.
  procedure invalidate_layout (self : in out Object'class);

  -- Accessors
  function get_width  (self : in out Object'class) return Guiyom.Coord;
  function get_height (self : in out Object'class) return Guiyom.Coord;
  function get_x      (self : in out Object'class) return Guiyom.Coord;
  function get_y      (self : in out Object'class) return Guiyom.Coord;
  function get_parent (self : in out Object'class) return Widget_Access;
  function get_parent_retained (self : in out Object'class) return Widget_Access;

  function is_visible   (self : in out Object'class) return Boolean;

  -- Controls this Widget's own interactive admission. Disabled Widgets remain
  -- visible, arranged, and pointer-opaque, but cannot accept new pointer/key
  -- interaction or keyboard focus. This state does not recursively mutate
  -- descendants.
  function is_enabled (self : in out Object'class) return Boolean;
  procedure set_enabled
    (self  : in out Object'class;
     state : Boolean);

  -- Associates bounded UTF-8 explanatory text with this Widget. Empty text
  -- removes the Tooltip semantic value. Non-empty text must be well-formed
  -- UTF-8 and at most 1,024 bytes; invalid input raises Constraint_Error before
  -- mutation. Presentation is owned separately by the hosting Window.
  procedure set_tooltip_text
    (self : in out Object'class;
     text : String);

  function get_handle   (self : in out Object'class) return Guiyom.Window_Handle;
  function get_geometry (self : in out Object'class) return Guiyom.Rect;
  function get_measure_result (self : in out Object'class)
  return Guiyom.Measure_Result;

  --! Replaces the persistent logical size policy atomically and invalidates
  --! layout only when the complete policy value changes.
  procedure set_size_policy
    (self   : in out Object'class;
     policy : Guiyom.Size_Policy);

  --! Returns one coherent snapshot of the complete policy value.
  function get_size_policy (self : in out Object'class) return Guiyom.Size_Policy;

  --! Restore the fully unspecified default policy.
  procedure clear_size_policy (self : in out Object'class);

  type Border_Display is (Border_Visible, Border_Hidden, Border_None);
  type Border_Source is (Theme_Border, Explicit_Border);

  type Border_Width (source : Border_Source := Theme_Border) is record
    case source is
      when Theme_Border => null;
      when Explicit_Border => value : Guiyom.Extent := 0;
    end case;
  end record;

  type Border_Color (source : Border_Source := Theme_Border) is record
    case source is
      when Theme_Border => null;
      when Explicit_Border => value : Guiyom.Color_RGBA;
    end case;
  end record;

  type Border_Policy is record
    display : Border_Display := Border_Visible;
    width   : Border_Width;
    color   : Border_Color;
  end record;
  --! Returns an owned default value without shared data-symbol ownership.
  function default_border_policy return Border_Policy;

  type Border_Surface_Kind is
    (No_Border_Surface, Painted_Border_Surface, Inset_Border_Surface);

  --! The concrete Widget's declared border surface, not a generic rectangle.
  --! Painted surfaces may use width for internal paint geometry. Only Inset
  --! surfaces contribute border width to measure/arrange. This immutable type
  --! capability reads no logical state. No inheritance of policy from parents.
  function border_surface (self : Object) return Border_Surface_Kind
  is (No_Border_Surface);

  --! Atomically replace local border intent. Hidden suppresses only border
  --! paint and preserves its geometry; None removes its contribution, never
  --! independent padding, focus, selection, fills or descendant decoration.
  --! Nondefault policies on No_Border_Surface are rejected. Set/get/reset
  --! require a live Widget; invalid representations fail before publication.
  procedure set_border_policy
    (self   : in out Object'class;
     policy : Border_Policy);
  function get_border_policy (self : in out Object'class) return Border_Policy;
  procedure reset_border_policy (self : in out Object'class);
  procedure validate (policy : Border_Policy);

  -- Computes widget coordinates relative to the root window.
  procedure get_absolute_position
    (self : in out Object'class;
     x    : out Guiyom.Coord;
     y    : out Guiyom.Coord);

  function is_focusable  (self : in out Object'class) return Boolean;
  procedure set_focusable
    (self  : in out Object'class;
     state : Boolean);
  function is_focused    (self : in out Object'class) return Boolean;
  function is_focus_visible (self : in out Object'class) return Boolean;

  -- Controls whether this widget participates in pointer hit testing.
  function is_hit_test_enabled (self : in out Object'class) return Boolean;
  procedure set_hit_test_enabled
    (self  : in out Object'class;
     state : Boolean);

  -- Captures one coherent value snapshot from the cached LCBS boundary.  An
  -- unattached live Widget observes the canonical default Definition at
  -- INITIAL_REVISION.
  procedure capture_theme
    (self       : in out Object'class;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision);

  -- Convenience value projection for current Theme consumers.
  function get_theme (self : in out Object'class)
  return Guiyom.Theme.Definition;

  -- Mutators
  procedure set_visible
    (self  : in out Object'class;
     state : Boolean);

  -- Hit testing for spatial event routing.
  function find_child_at
    (self : access Object'class;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Widget_Access;

  -- Propagates a control command upwards until a Window boundary is met.
  function get_window_handle (self : in out Object'class) return Guiyom.Window_Handle;

  -- Retrieves the Surface scale captured for renderer or native-boundary work.
  function get_scales (self : in out Object'class) return Guiyom.Scale_Set;

private

  -- Internal retain using the caller's already validated current LCBS lease.
  -- Acquires no lock; permits a bounded owner handoff under an innermost mutex.
  -- Ordinary retain requires Alive. Only parent-detach cleanup may also pin
  -- an attached Destroying parent; it grants storage lifetime, not admission.
  function retain_live_locked
    (widget : not null Widget_Access;
     boundary : Boundary_Lease;
     allow_destroying_parent : Boolean := False) return Boolean;

  -- Exact internal observer ownership. Limited tokens publish consumption
  -- before any boundary/reclamation tail can raise.
  type Live_Hold is limited record
    widget : Widget_Access := null;
  end record;

  procedure acquire_live_hold_locked
    (widget : not null Widget_Access;
     boundary : Boundary_Lease;
     hold : in out Live_Hold);
  procedure release_live_hold (hold : in out Live_Hold);

  MAX_TOOLTIP_TEXT_BYTES : constant Positive := 1_024;

  -- Called only while the concrete Widget's effective LCBS boundary is held.
  -- Resolve theme/default before geometry-specific bounds, then suppress paint
  -- separately so Hidden cannot change content or focus geometry.
  function resolve_border_width
    (policy        : Border_Policy;
     default_width : Guiyom.Extent) return Guiyom.Extent;
  function resolve_border_color
    (policy        : Border_Policy;
     default_color : Guiyom.Color_RGBA) return Guiyom.Color_RGBA;
  function border_paint_width
    (policy : Border_Policy;
     width  : Guiyom.Extent) return Guiyom.Extent;

  -- Exact external focus expansion, without layout/hit-test mutation.
  -- Nonnegative extents are required; an empty target returns an empty Rect.
  -- Unrepresentable origins, extents or endpoints raise Constraint_Error.
  -- Callers gate inactive/zero-stroke focus before invoking this value helper.
  function expand_focus_rectangle
    (target : Guiyom.Rect;
     offset : Guiyom.Extent) return Guiyom.Rect;

  type Item_Surface_Geometry is record
    bounds : Guiyom.Rect;
    radius : Guiyom.Extent;
  end record;

  function resolve_item_surface
    (width, height : Guiyom.Extent; metrics : Guiyom.Theme.Metrics)
  return Item_Surface_Geometry;

  type Button_Chrome_State is record
    enabled       : Boolean := True;
    hovered       : Boolean := False;
    pressed       : Boolean := False;
    focus_visible : Boolean := False;
  end record;

  type Button_Chrome_Geometry is record
    front_rect    : Guiyom.Rect := (0, 0, 0, 0);
    front_radius  : Guiyom.Extent := 0;
    border_width  : Guiyom.Extent := 0;
    relief_rect   : Guiyom.Rect := (0, 0, 0, 0);
    relief_radius : Guiyom.Extent := 0;
    focus_rect    : Guiyom.Rect := (0, 0, 0, 0);
    -- Normal (unpressed) front anchor; relief is a uniform focus allowance.
    focus_radius  : Float := 0.0;
    focus_relief  : Guiyom.Extent := 0;
  end record;

  function button_press_offset
    (state         : Button_Chrome_State;
     relief_extent : Guiyom.Extent;
     scale         : Guiyom.Scale_Set) return Guiyom.Extent;

  function button_content_offset_y
    (state         : Button_Chrome_State;
     relief_extent : Guiyom.Extent;
     scale         : Guiyom.Scale_Set) return Guiyom.Coord;

  function button_visual_state
    (state : Button_Chrome_State) return Guiyom.Theme.Visual_State;

  function button_disabled_content_mask
    (definition : Guiyom.Theme.Definition) return Guiyom.Color_RGBA;

  procedure append_button_chrome
    (batch      : in out Guiyom.Render_Commands.Batch;
     definition : Guiyom.Theme.Definition;
     scale      : Guiyom.Scale_Set;
     state      : Button_Chrome_State;
     geometry   : Button_Chrome_Geometry;
     border     : Border_Policy := default_border_policy);

  type Tooltip_Text_Access is access String;

  type Tooltip_Text_Revision is new Interfaces.Unsigned_64;
  INITIAL_TOOLTIP_TEXT_REVISION : constant Tooltip_Text_Revision := 0;

  type Tooltip_Text_Snapshot is record
    length : Natural range 0 .. MAX_TOOLTIP_TEXT_BYTES := 0;
    bytes  : String (1 .. MAX_TOOLTIP_TEXT_BYTES);
  end record;

  -- Internal bounded semantic snapshot used by Window routing. It copies only
  -- owned text and never exposes the Widget's storage.
  procedure capture_tooltip_text
    (self     : in out Object'class;
     snapshot : out Tooltip_Text_Snapshot);

  -- Shared implementation plus a narrow deterministic allocation-failure seam
  -- for Guiyom.Widget.Tester. Normal production callers always pass False.
  procedure set_tooltip_text_internal
    (self                      : in out Object'class;
     text                      : String;
     inject_allocation_failure : Boolean);

  -- Private role implemented only by the Window root object. Public Widget
  -- entrypoints remain non-virtual; root-specific native/session work is reached
  -- only after those entrypoints identify the actual root endpoint.
  type Root_Endpoint is limited interface;

  -- Current default-font line metric, or zero while unavailable. Called under
  -- exact LCBS; the root only records demand here, never shapes text.
  procedure root_default_line_height
    (self : in out Root_Endpoint; height : in out Guiyom.Coord) is null;

  function default_line_height_locked (self : in out Object'class)
    return Guiyom.Coord;


  procedure root_set_visible
    (self  : in out Root_Endpoint;
     state : Boolean) is abstract;

  procedure root_invalidate
    (self       : in out Root_Endpoint;
     dirty_area : Guiyom.Rect) is abstract;

  procedure root_invalidate_layout (self : in out Root_Endpoint) is abstract;
  -- Internal offset notification only. Unknown roots retain full invalidation.
  procedure root_invalidate_scroll_arrangement
    (self : in out Root_Endpoint; handled : in out Boolean) is null;
  -- The caller initializes handled False; only successful specialized
  -- invalidation sets it True. An unhandled root uses full invalidation.
  -- Scalar-only hook under the caller's existing root LCBS: nonraising,
  -- allocation-free, lock-free and callback-free. Never calls out.
  procedure root_note_geometry_change (self : in out Root_Endpoint) is null;
  procedure invalidate_scroll_arrangement (self : in out Object'Class);

  function root_request_animation_frames
    (self : in out Root_Endpoint;
     span : Duration) return Boolean is abstract;

  function root_request_temporal_deadline
    (self     : in out Root_Endpoint;
     deadline : Ada.Real_Time.Time) return Boolean is abstract;

  function root_get_scales (self : in out Root_Endpoint)
  return Guiyom.Scale_Set is abstract;

  -- Internal focus operations for composite controls. The caller already holds
  -- the exact root LCBS boundary, so inspection and redirection are atomic with
  -- the structural/visibility transition that requires them.
  procedure root_request_widget_focus
    (self           : in out Root_Endpoint;
     target         : Widget_Access;
     transition     : in out Focus_Transition;
     indicator_policy : Focus_Indicator_Policy := Show_Indicator;
     only_if_current : Boolean := False) is abstract;

  -- Exact mode retires only the addressed target, never a focused descendant.
  procedure root_redirect_focus_if_within
    (self              : in out Root_Endpoint;
     subtree           : Widget_Access;
     fallback          : Widget_Access;
     transition        : in out Focus_Transition;
     exact_target_only : Boolean := False) is abstract;

  procedure root_deliver_focus_transition
    (self       : in out Root_Endpoint;
     transition : in out Focus_Transition) is abstract;

  -- Reconciles the Window-owned external text-focus projection. This hook is
  -- entered only after the caller has released its structural LCBS authority.
  procedure root_reconcile_text_input_focus
    (self : in out Root_Endpoint) is abstract;

  -- Composite controls call these only while already holding their exact LCBS
  -- boundary. They resolve the existing root owner without a second Window
  -- handle/registry admission or a parallel focus authority.
  procedure request_widget_focus_locked
    (self           : in out Object'class;
     target         : Widget_Access;
     transition     : in out Focus_Transition;
     indicator_policy : Focus_Indicator_Policy := Show_Indicator;
     only_if_current : Boolean := False);

  procedure redirect_focus_if_within_locked
    (self              : in out Object'class;
     subtree           : Widget_Access;
     fallback          : Widget_Access;
     transition        : in out Focus_Transition;
     exact_target_only : Boolean := False);

  -- Resolves and retains the exact root under LCBS, releases that boundary, and
  -- then reconciles any pending external text-focus side effect.
  procedure reconcile_text_input_focus (self : in out Object'class);

  -- Internal motion scheduling. Concrete Widgets may request a bounded series
  -- of Session visual opportunities; the Window remains the layout/paint owner.
  -- The frame hook runs under the existing LCBS boundary and must do bounded,
  -- allocation-free logical work only. It returns True while more frames are
  -- required.
  function request_animation_frames
    (self : in out Object'class;
     span : Duration) return Boolean;

  function on_animation_frame (self : in out Object) return Boolean is (False);

  -- Called under the owning LCBS hierarchy only when an admitted animation can
  -- no longer obtain its next scheduling opportunity. Concrete animated
  -- Widgets settle presentation to semantic state; unrelated captured-control
  -- state is not touched.
  procedure on_animation_schedule_failure_locked
    (self : in out Object) is null;

  procedure settle_animation_subtree_locked (self : in out Object'class);

  -- Internal non-animation temporal scheduling. A discrete captured-control
  -- action publishes one absolute monotonic deadline to its Window root. The
  -- scheduler owns only identity/deadline values; logical mutation remains LCBS.
  function request_temporal_deadline
    (self     : in out Object'class;
     deadline : Ada.Real_Time.Time) return Boolean;

  function advance_animation_subtree
    (self : in out Object'class) return Boolean;

  -- One captured-pointer temporal opportunity. Window follows the existing
  -- retained capture chain and invokes only the captured leaf outside all
  -- owner locks. Concrete controls may then snapshot LCBS state and touch a
  -- separately owned model without recreating nested Widget/model ownership.
  procedure dispatch_captured_pointer_repeat_tick
    (self : in out Object'class);

  procedure on_pointer_repeat_tick (self : in out Object'class);
  procedure on_pointer_repeat_tick
    (self : in out Object; context : Pointer_Context) is null;

  -- A topology change cancels temporal presentation owned by a detached
  -- subtree. The hook runs under the old LCBS boundary before parent publication
  -- changes.
  procedure on_temporal_detached_locked (self : in out Object) is null;

  procedure cancel_temporal_subtree_locked (self : in out Object'class);

  -- Internal Window paint-processing hook. Normal Widgets render through
  -- on_draw; only the private Window implementation owns root paint execution.
  procedure on_paint (self : in out Object) is null;

  -- Internal write-once capability installed by concrete editor Widgets before
  -- publication.  It is intentionally not a public Widget virtual surface.
  -- The caller retains the target; the handler must revalidate editor/focus
  -- authority under that target's LCBS boundary before committing text.
  type Generated_Text_Callback is access function
    (target : Widget_Access;
     text   : String) return Boolean;

  type Text_Snapshot_Callback is access procedure
    (target   : Widget_Access;
     snapshot : out Guiyom.Text_Input.Snapshot;
     status   : out Guiyom.Text_Input.Status);

  type Text_Transaction_Callback is access procedure
    (target      : Widget_Access;
     transaction : Guiyom.Text_Input.Transaction;
     status      : out Guiyom.Text_Input.Status);

  type Text_Input_Focus_Action is
    (Reserve_Provider_Focus, Activate_Provider_Focus, Retire_Provider_Focus);
  -- Reserved owns an epoch without an outstanding focus effect, including
  -- after successful Focus_Out. Entered conservatively includes a failed call.
  type Text_Input_Provider_State is
    (Provider_Unreserved, Provider_Reserved, Provider_Entered);

  -- The Window serializes this derived projection outside LCBS. Reservation
  -- validates its captured boundary and pins the logical epoch before any
  -- foreign call. The Window owns the returned epoch and target retain before
  -- activation; failed activation must retire before retry. Retirement uses
  -- that exact epoch even after structural detachment changes the boundary.
  type Text_Input_Focus_Callback is access function
    (target              : Widget_Access;
     owner_boundary      : Widget_Access;
     action              : Text_Input_Focus_Action;
     expected_activation : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch;

  package Widget_Vectors is new Ada.Containers.Vectors
      (index_type => Positive, element_type => Widget_Access);

  type Listener_Kind is (Ada_Listener, C_Listener);

  type Listener_Entry (kind : Listener_Kind := Ada_Listener) is record
    id           : Listener_Id := NULL_LISTENER_ID;
    generation   : Interfaces.Unsigned_32 := 1;
    active       : Boolean := False;
    next_free    : Natural := 0;
    in_free_list : Boolean := False;
    user_data    : System.Address := System.NULL_ADDRESS;

    case kind is
      when Ada_Listener =>
        ada_handler : Event_Handler := null;

      when C_Listener =>
        c_handler : C_Event_Handler := null;
    end case;
  end record;

  package Listener_Vectors is new Ada.Containers.Vectors
      (Index_Type => Positive, Element_Type => Listener_Entry);

  type Listener_List is record
    slots     : Listener_Vectors.Vector;
    free_head : Natural := 0;
  end record;

  type Listener_Array is
    array (Guiyom.Events.Event_Type) of Listener_List;

  -- Bounds synchronous callback-driven reentry and therefore per-dispatch
  -- stack/snapshot work. This is not a limit on registered listeners.
  MAX_LISTENER_DISPATCH_DEPTH : constant Positive := 64;

  type Boundary_Lease is limited record
    target     : Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    state      : Guiyom.Protocol.Locking.Lease_State
               := Guiyom.Protocol.Locking.Inactive;
  end record;

  procedure begin_boundary_acquire
    (self  : in out Object'class;
     lease : in out Boundary_Lease);

  procedure try_acquire
    (self     : in out Object'class;
     lease    : in out Boundary_Lease;
     acquired : out Boolean);

  -- One bounded attempt; never acquires or pins a different boundary.
  procedure try_acquire_on_boundary
    (self     : in out Object'class;
     expected : not null Widget_Access;
     lease    : in out Boundary_Lease;
     acquired : out Boolean);

  procedure try_complete_boundary_acquire
    (self           : in out Object'class;
     lease          : in out Boundary_Lease;
     committed      : out Boolean;
     commit_allowed : Boolean := True);

  procedure abort_boundary_acquire (lease : in out Boundary_Lease);

  function to_extent (value : Guiyom.Coord) return Guiyom.Extent;

  -- Transitional compatibility for Widget metric call sites.  Widget geometry
  -- is logical, so this validates scale but deliberately preserves the logical
  -- extent.  The wrapper is removed with the remaining legacy scale paths.
  function to_physical_extent
    (logical : Guiyom.Extent;
     scale   : Guiyom.Rational_Scale)
  return Guiyom.Extent;

  function saturating_add
    (left  : Guiyom.Extent;
     right : Guiyom.Extent) return Guiyom.Extent;

  function saturating_multiply
    (value : Guiyom.Extent;
     count : Natural) return Guiyom.Extent;

  function maximum_or
    (axis     : Guiyom.Axis_Constraints;
     fallback : Guiyom.Extent) return Guiyom.Extent;

  function loose_constraints
    (constraints       : Guiyom.Measure_Constraints;
     horizontal_inset  : Guiyom.Extent := 0;
     vertical_inset    : Guiyom.Extent := 0)
     return Guiyom.Measure_Constraints;

  -- Internal post-retain measurement phase.  The caller already owns one
  -- retain_live barrier; this phase owns exact-LCBS lifecycle admission,
  -- intrinsic composition, and coherent Measure_Result commit.
  procedure measure_retained
    (self        : in out Object'class;
     constraints : Guiyom.Measure_Constraints);

  -- Internal Theme observation primitive.  The caller must already hold the
  -- exact effective boundary stored in its Lock_Token.  Implementations copy
  -- values only and must not acquire another boundary or traverse parents.
  procedure capture_theme_locked
    (self       : in out Object;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision);

  -- Internal Scale observation primitive. The caller already holds the exact
  -- effective LCBS boundary. No parent traversal or second lock acquisition is
  -- permitted here.
  procedure capture_scales_locked
    (self   : in out Object;
     scales : out Guiyom.Scale_Set);


  -- Structural boundary changes invalidate only Theme-sensitive derived types.
  -- The effective Widget boundary is already held by the caller.
  procedure invalidate_theme_cache_locked (self : in out Object) is null;

  -- Updates visibility without scheduling invalidation.  The caller already
  -- owns the exact effective LCBS boundary and decides how to coalesce follow-up
  -- layout work.
  procedure set_visible_locked
    (self    : in out Object;
     state   : Boolean;
     changed : out Boolean);

  -- Internal layout-derived visibility, never a Root_Endpoint operation.
  -- Caller holds expected_boundary and owns this child in the layout currently
  -- being committed. The visibility must not be an ancestor measure input.
  -- Preserves local revision/input retirement and hidden-route settlement;
  -- schedules paint rather than recursively requesting another layout.
  procedure publish_layout_visibility
    (self : in out Object'Class; state : Boolean;
     expected_boundary : not null Widget_Access);

  -- Commits all fields while the effective Widget boundary is held.
  procedure commit_geometry
    (self     : in out Object;
     geometry : Guiyom.Rect);

  type Destroy_Phase_State is
    (Destroy_Not_Started,
     Destroy_Common_Pending,
     Destroy_Pre_Child_Pending,
     Destroy_Children_Pending,
     Destroy_Resources_Pending,
     Destroy_Commit_Pending,
     Destroy_Complete);

  -- Non-owning exact popup capability. Its caller-retained Widget and Session
  -- lifetime cover settlement; this is cleanup data, never input authority.
  type Input_Retirement_Cleanup is record
    session : access Guiyom.Session.Context := null;
    window : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    revision : Interfaces.Unsigned_64 := 0;
  end record;
  NO_INPUT_CLEANUP : constant Input_Retirement_Cleanup := (others => <>);

  procedure settle_pending_input_cleanup (self : in out Object'class);

  -- Last is a terminal-invalid receipt, reserved for unconditional retirement.
  -- This is local notification provenance, not another logical focus owner.
  type Focus_Context is record
    target   : Widget_Access := null;
    revision : Interfaces.Unsigned_64 := 0;
    focused  : Boolean := False;
  end record;
  NO_FOCUS_CONTEXT : constant Focus_Context := (others => <>);

  type Focus_Effects is limited record
    failures       : Focus_Failure_Summary;
    context        : Focus_Context;
    was_focused    : Boolean := False;
    composition    : Guiyom.Text_Input.Composition_Storage.State_Access := null;
    popup          : Input_Retirement_Cleanup := NO_INPUT_CLEANUP;
    repaint        : Boolean := False;
    refresh_text   : Boolean := False;
    refresh_cursor : Boolean := False;
  end record;

  type Focus_Transition is limited record
    failures          : Focus_Failure_Summary;
    failures_reported : Boolean := False;
    root              : Widget_Access := null;
    old_focus         : Widget_Access := null;
    destination       : Widget_Access := null;
    candidate         : Widget_Access := null;
    generation        : Interfaces.Unsigned_64 := 0;
    committed         : Boolean := False;
    -- A bounded value copy preserves native metadata without borrowing its
    -- producer frame. None denotes a logical Context replacement.
    native_event      : Guiyom.Events.Event
                      := (kind => Guiyom.Events.None, others => <>);
    old_effects       : aliased Focus_Effects;
    new_effects       : aliased Focus_Effects;
  end record;

  -- Common settlement never needs the mutable root Context. A Closing root
  -- whose retain was rejected is never stored or dereferenced by this carrier.
  procedure settle_focus_transition (transition : in out Focus_Transition);

  procedure note_focus_failure
    (summary : in out Focus_Failure_Summary;
     phase   : Focus_Failure_Phase;
     failure : Ada.Exceptions.Exception_Occurrence);
  procedure merge_focus_failures
    (target : in out Focus_Failure_Summary;
     source : in out Focus_Failure_Summary);
  procedure report_focus_failures (summary : Focus_Failure_Summary);
  procedure report_focus_failures (transition : in out Focus_Transition);

  function preflight_focus_change_locked
    (self    : in out Object'class;
     focused : Boolean)
  return Boolean;
  procedure commit_focus_change_locked
    (self           : in out Object'class;
     focused        : Boolean;
     show_indicator : Boolean;
     effects        : in out Focus_Effects);
  function focus_context_current_locked
    (self    : Object'class;
     context : Focus_Context)
  return Boolean;

  type Pointer_Dispatch_Mode is
    (Unadmitted, Press_Action, Release_Action, Held_Motion, Passive_Observation,
     Retirement_Notification, Observer_Only, Completed_Release, Exhausted_Observation);

  package Pointer_Context_References is
    -- A tagged component makes the enclosing copyable record by-reference
    -- (Ada RM 6.2). Clearing a cleanup cookie therefore survives an exception
    -- in a called effect; copy-back cannot resurrect already settled ownership.
    type Marker is tagged null record;
  end Pointer_Context_References;

  type Pointer_Context is record
    reference_semantics : Pointer_Context_References.Marker;
    target : Widget_Access := null;
    claim : Guiyom.Protocol.Pointer_Capture.Claim := Guiyom.Protocol.Pointer_Capture.NO_CLAIM;
    observation : Guiyom.Protocol.Pointer_Capture.Observation := Guiyom.Protocol.Pointer_Capture.NO_OBSERVATION;
    mode : Pointer_Dispatch_Mode := Unadmitted;
    scope : Input_Retirement_Scope := Pointer_Input;
    repaint_needed : Boolean := False;
    cleanup : Input_Retirement_Cleanup := NO_INPUT_CLEANUP;
    -- Borrowed only during synchronous dispatch. The dispatcher owns the hold.
    had_captured_route : Boolean := False;
    routed_child : Widget_Access := null;
    routed_claim : Guiyom.Protocol.Pointer_Capture.Claim :=
      Guiyom.Protocol.Pointer_Capture.NO_CLAIM;
  end record;

  NO_POINTER_CONTEXT : constant Pointer_Context := (others => <>);

  function has_child_locked
    (self  : Object'class;
     child : Widget_Access) return Boolean;

  function pointer_context_current_locked
    (self : Object'class; context : Pointer_Context) return Boolean;
  -- Native Input_Reset prepares focused and captured logical state before
  -- either owner's callbacks. Tickets borrow the caller-retained owner.
  procedure prepare_input_reset_locked
    (self : in out Object'class; scope : Input_Retirement_Scope;
     context : out Pointer_Context);
  procedure deliver_prepared_input_reset
    (self : in out Object'class; ev : access constant Guiyom.Events.Event;
     expected : Pointer_Context);

  procedure capture_pointer_observation_locked
    (self : in out Object'class; context : out Pointer_Context);
  -- Synchronous borrowed guard from the existing Focus owner. That owner
  -- remains serialized for this call; the closure is never retained.
  procedure dispatch_qualified_focus_event
    (self           : in out Object'class;
     ev_id          : Guiyom.Events.Event_Type;
     ev             : access constant Guiyom.Events.Event;
     current        : not null access function return Boolean;
     prepared       : access Focus_Effects := null;
     focus_boundary : Widget_Access := null);

  procedure dispatch_event_with_context
    (self : in out Object'class; ev_id : Guiyom.Events.Event_Type;
     ev : access constant Guiyom.Events.Event; context : out Pointer_Context;
     expected : Pointer_Context := NO_POINTER_CONTEXT;
     consumed : access Boolean := null);

  procedure invalidate_pointer_subtree_locked
    (self : in out Object'class; scope : Input_Retirement_Scope := Pointer_Input);

  type Retired_Pointer_Route is limited record
    child : Widget_Access := null;
    child_claim : Guiyom.Protocol.Pointer_Capture.Claim := Guiyom.Protocol.Pointer_Capture.NO_CLAIM;
  end record;

  type Object is abstract tagged limited record
    lifecycle_state : Guiyom.Protocol.Widget_Lifecycle.State
                    := Guiyom.Protocol.Widget_Lifecycle.Alive;
    destroy_phase    : Destroy_Phase_State := Destroy_Not_Started;
    finalizer_active : Boolean := False;
    destroy_waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;
    destroy_registered_waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;

    generated_text_handler : Generated_Text_Callback := null;
    text_snapshot_handler : Text_Snapshot_Callback := null;
    text_transaction_handler : Text_Transaction_Callback := null;
    text_input_focus_handler : Text_Input_Focus_Callback := null;

    handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    x      : Guiyom.Coord := 0;
    y      : Guiyom.Coord := 0;
    width  : Guiyom.Coord := 0;
    height : Guiyom.Coord := 0;

    -- Child widgets are visible and enabled by default.
    is_visible       : Boolean := True;
    enabled          : Boolean := True;
    hit_test_enabled : Boolean := True;

    is_focusable : Boolean := False;
    is_focused   : Boolean := False;
    focus_revision : Interfaces.Unsigned_64 := 1;
    focus_visible : Boolean := False;

    -- Optional semantic Tooltip text. Null is the allocation-free default.
    -- The revision advances only when the semantic value changes, allowing
    -- Window routing to recognize unchanged active content without copying it.
    tooltip_text     : Tooltip_Text_Access := null;
    tooltip_revision : Tooltip_Text_Revision :=
      INITIAL_TOOLTIP_TEXT_REVISION;

    border_policy : Guiyom.Widget.Border_Policy := default_border_policy;
    -- Monotonic input authority; Last permanently closes prepared admission.
    layout_input_revision : Interfaces.Unsigned_64 := 1;
    size_policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    measure_result : Guiyom.Measure_Result :=
      (minimum   => (width => 0, height => 0),
       preferred => (width => 0, height => 0));

    parent                   : Widget_Access := null;
    pragma atomic (parent);
    children                 : Widget_Vectors.Vector;
    -- Physical hold for the one child currently owned by resumable teardown.
    -- It survives an interrupted child finalization so storage cannot be
    -- reclaimed while the parent keeps retry ownership.
    destroy_child_hold       : Widget_Access := null;
    listeners                : Listener_Array;
    dispatch_depth           : Natural := 0;
    pending_listener_reclaim : Boolean := False;
    pending_object_reclaim   : Boolean := False;
    active_refs              : Natural := 0;
    reclaim_requested        : Boolean := False;
    reclaim_queued           : Boolean := False;
    gc_owner                 : System.Address := System.NULL_ADDRESS;

    is_lock_boundary : Boolean := False;

    -- The cached target and generation form one owned publication.  The
    -- publication mutex protects observation-to-pin conversion and replacement.
    boundary_publication_mutex : Guiyom.Mutex;
    cached_lock_target          : Widget_Access := null;
    cached_lock_generation      : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    boundary_lifetime           : Guiyom.Boundary_Lifetime.Control;

    captured_widget : Widget_Access := null;
    captured_pointer_claim : Guiyom.Protocol.Pointer_Capture.Claim := Guiyom.Protocol.Pointer_Capture.NO_CLAIM;
    captured_owner_claim : Guiyom.Protocol.Pointer_Capture.Claim := Guiyom.Protocol.Pointer_Capture.NO_CLAIM;
    pointer_authority : Guiyom.Protocol.Pointer_Capture.State;
    retired_pointer_claim : Guiyom.Protocol.Pointer_Capture.Claim :=
      Guiyom.Protocol.Pointer_Capture.NO_CLAIM;
    retired_pointer_context : Pointer_Context;



    -- Private scheduling hint. True only on paths that currently contain
    -- temporal Widget work, so animation ticks need not scan unrelated trees.
    animation_subtree_requested : Boolean := False;

    text_layout_factory :
      Guiyom.Text_Layout_Factory.Factory_Access := null;

    image_resource_factory :
      Guiyom.Image_Resource_Factory.Factory_Access := null;

    -- Thread-safe synchronization primitives for hierarchical locking.
    sync_mutex : Guiyom.Mutex;
    lock_owner : Ada.Task_Identification.Task_Id
               := Ada.Task_Identification.Null_Task_Id;
    pragma atomic (lock_owner);
    lock_count : Natural := 0;
  end record;

  -- Runs only after structural Widget LCBS has been released. Concrete image
  -- consumers may perform provider/file/native resource work here, then
  -- re-enter LCBS only for revision-checked publication.
  procedure on_image_resource_factory_refresh (self : in out Object) is null;

  -- Pointer/revision propagation only. This helper is safe to call from an
  -- existing structural LCBS transaction and never performs external resource
  -- staging.
  procedure bind_image_resource_factory_state
    (self    : in out Object'class;
     factory : Guiyom.Image_Resource_Factory.Factory_Access);

  -- Retained, backend-neutral post-LCBS traversal used after a binding state
  -- transition or structural attachment/detachment.
  procedure refresh_image_resource_factory_resources
    (self : in out Object'class);

  -- Prepares one child sub-tree for structural attachment without holding the
  -- parent/child structural LCBS. `previous` supports exact rollback if the later
  -- topology publication fails.
  procedure prepare_child_image_resource_binding
    (parent   : in out Object'class;
     child    : not null Widget_Access;
     previous : out Guiyom.Image_Resource_Factory.Factory_Access);

  -- Private dispatch hook used only by deterministic storage-reclaim tests.
  procedure on_storage_reclaim_for_test (self : in out Object) is null;
  function listener_dispatch_allowed (self : in out Object)
  return Boolean is (True);

  -- Returns the stable child-vector index while the effective boundary is held.
  function child_index_locked
    (self  : Object'class;
     child : Widget_Access) return Natural;

  -- Structural attach primitive for specialized containers that must commit
  -- relationship metadata in the same LCBS transaction.  The caller already
  -- holds the receiving container's exact effective boundary.
  procedure advance_layout_revision_locked
    (self : in out Object'Class; geometry_changed : Boolean := True);
  -- False is reserved for an actual offset-only root invalidation. All local
  -- intent/metric setters retain True, before their later root forwarding.
  function compose_measure_result
    (intrinsic   : Guiyom.Measure_Result;
     policy      : Guiyom.Size_Policy;
     constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;

  procedure attach_child_locked
    (self  : in out Object'class;
     child : Widget_Access);

  -- Structural detach primitive for specialized containers that must commit
  -- relationship metadata and selection state in the same LCBS transaction.
  -- The caller already holds the receiving container's exact effective
  -- boundary. Parent links outside the base child vector use only the parent
  -- transition; their specialized owner retains its own cleanup obligation.
  procedure detach_child_locked
    (self                : in out Object'class;
     child               : Widget_Access;
     captured_to_release : out Widget_Access;
     focus_transition    : in out Guiyom.Widget.Focus_Transition;
     focus_fallback      : Widget_Access := null);

  -- Private structural admission hook. It runs before a child is detached
  -- from any existing parent, then again at final attachment publication under
  -- the receiving container's exact boundary. Preparation may reenter between
  -- these checks. The hook must not mutate topology, invoke external callbacks,
  -- or perform resource cleanup.
  procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Widget_Access) is null;

  -- Private structural hooks run under the same boundary as children mutation.
  procedure on_child_attached_locked
    (self  : in out Object;
     child : Widget_Access;
     index : Positive) is null;

  -- Runs before factory/boundary transition while the old relationship is
  -- intact. Fallible cleanup and input retirement belong here; page/selection
  -- metadata and ownership remain unchanged if preparation or transition fails.
  procedure prepare_child_detachment_locked
    (self  : in out Object;
     child : Widget_Access;
     index : Positive) is null;

  -- Commits relationship metadata after successful transition preparation,
  -- while both old/new authorities remain held and children still has its old
  -- order. No fallible resource cleanup or input callbacks belong in this hook.
  -- Attach rollback also calls it for its uncommitted metadata append.
  procedure on_child_detached_locked
    (self  : in out Object;
     child : Widget_Access;
     index : Positive) is null;

  -- Prepares local input retirement without changing visibility. Structural
  -- owners may then commit a visibility scalar with their relationship state.
  procedure invalidate_pointer_local_locked
    (self                     : in out Object'class;
     scope                    : Input_Retirement_Scope;
     invalidate_focus_receipt : Boolean := True);

  -- Private dispatch point.  Ordinary Widgets use the base implementation;
  -- Window overrides this to preserve its staged retirement protocol.
  procedure finalize_impl (self : in out Object);

  -- Internal split lifecycle operations used by the finalization NVI.
  -- The object-local phase makes interruption retryable without replaying
  -- phases that already completed.
  function claim_finalizer (self : in out Object) return Boolean;
  procedure release_finalizer (self : in out Object);
  function current_destroy_phase (self : in out Object)
  return Destroy_Phase_State;
  procedure advance_destroy_phase
    (self  : in out Object;
     phase : Destroy_Phase_State);
  procedure start_destroy_for_finalizer (self : in out Object);
  procedure prepare_common_destroy (self : in out Object);
  procedure begin_destroy_for_window (self : in out Object);
  procedure detach_parent_for_window_destroy (self : in out Object);
  procedure clear_transient_for_window_destroy
    (self                : in out Object;
     captured_to_release : out Widget_Access);
  type Child_Destroy_Result is (Children_Done, Child_Completed, Child_Pending, Child_Waiting);
  function destroy_child_step
    (self : in out Object;
     waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter :=
       Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER) return Child_Destroy_Result;
  function owned_resources_ready_for_finalize (self : in out Object) return Boolean is (True);
  procedure commit_window_destroy_without_children (self : in out Object);

  procedure set_parent_reference
    (self   : in out Object;
     parent : Widget_Access);

  -- One private budget authority for Window whole-tree Prepared admission.
  -- Direct-root revision storage and local owner arity have separate bounds.
  MAX_PREPARED_TREE_NODES : constant Positive := 512;

  -- Current descendant visibility within the expected boundary, excluding
  -- that boundary's own local flag (the existing Prepared contract). Caller
  -- must own the exact expected boundary LCBS and both lifetimes continuously;
  -- self has already been admitted/acquired on that exact boundary. This is
  -- not a retain, an admission walk, or a replacement for the original Window
  -- input-revision preflight. Every intermediate ancestor must share the same
  -- live target/generation before its logical fields are read. Missing,
  -- foreign, retired, cyclic or over-budget chains return False; visible is
  -- meaningful only on True. No recursive LCBS acquisition or virtual work.
  function prepared_visibility_locked
    (self : Object'Class;
     boundary : not null Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation;
     maximum_ancestors : Natural;
     visible : out Boolean) return Boolean;

  -- Recursively propagates the effective lock target through the
  -- sub-tree.  This performs an O(N) update so lock acquisition can
  -- resolve its synchronization boundary in O(1) time.
  procedure update_lock_target
    (self       : in out Object;
     target     : Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation);

  procedure initialize_lock_boundary (self : in out Object);

  -- Sets the Session-owned physical reclamation queue for this receiver and
  -- its ordinary descendants. Explicit child boundaries retain their own GC
  -- owner, as on direct attachment. Root construction sets the receiver before
  -- initializing its boundary. Detachment preserves the existing GC owner.
  procedure set_gc_owner
    (self  : in out Object;
     owner : System.Address);

  -- Draws visible children in their local coordinate systems.
  -- A uniform-row owner may confine content to each allocated child rectangle;
  -- ordinary containers preserve their existing unclipped child presentation.
  procedure draw_visible_children
    (self  : in out Object'class;
     batch : in out Guiyom.Render_Commands.Batch;
     clip_to_allocation : Boolean := False);

  -- Hit testing variant for internal dispatch paths.  A non-null result is
  -- retained and must be released with release_live by the caller.
  function find_child_at_retained
    (self : access Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord) return Widget_Access;

end Guiyom.Widget;
