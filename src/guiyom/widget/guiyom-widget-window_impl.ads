with Guiyom.Display.Resource_Pool;
with Guiyom.Session_Internals;
-- ============================================================================
-- guiyom-widget-window_impl.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Tags;
with Ada.Strings.Unbounded;
with System;
with Guiyom.Events;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Protocol.Window_Control;
with Guiyom.Protocol.Window_Lifecycle;
with Guiyom.Snapshot;
with Guiyom.Theme;
with Guiyom.Text_Layout;
with Guiyom.Widget.Label;
with Guiyom.Widget.Focus;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;

private package Guiyom.Widget.Window_Impl is
  type Ref is private;
  NULL_REF : constant Ref;

  function create
    (context             : not null Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy;
     transient_for       : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
     dismissal_policy    : Guiyom.Widget.Window.Dismissal_Policy :=
                             Guiyom.Widget.Window.Destroy_On_Close;
     compose_initial : access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) := null;
     transient_authority : access Guiyom.Session_Internals.Window_Call_Lease := null;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null;
     require_fixed_size : Boolean := True)
  return Guiyom.Window_Identity;

  function test_quarantined_transient_matches
    (self : Ref; context : Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity; object : Guiyom.Widget.Widget_Access)
  return Boolean;

  -- Exclusive unpublished initial-composition callback, on its invoking task.
  -- Validation only; grants no attachment or lifetime ownership by itself.
  procedure require_initial_composition (self : Ref);

  procedure quarantine_about_construction (self : Ref);
  -- Test-only scalar receipt observation. Both objects must be independently
  -- retained; constructor-exclusive or frozen quarantine access only, with no
  -- concurrent owner writes. Does not acquire admission or consume ownership.
  function test_initial_child_quarantine_matches
    (self : Ref; child : Guiyom.Widget.Widget_Access) return Boolean;

  -- Exclusive private-construction failure: scalar-transfer one retained child
  -- without reacquiring an uncertain boundary. Terminal owner, never retried.
  procedure quarantine_initial_child_hold
    (self : Ref; child : in out Guiyom.Widget.Widget_Access);

  -- Construction-only bounded typography values. This is not a
  -- rendered-root topology admission or an application-facing builder.
  type Initial_Measurement_Kind is (Initial_Label, Initial_Action, Initial_Website);
  type Initial_Measurement_Item is record
    kind : Initial_Measurement_Kind := Initial_Label;
    widget : Guiyom.Widget.Widget_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    expected_tag : Ada.Tags.Tag := Ada.Tags.No_Tag;
    constraints : Guiyom.Measure_Constraints;
    measurement : Guiyom.Measure_Result := (others => (others => 0));
    numeric_bound : Guiyom.Coord := -1;
    paragraph_extents : Guiyom.Text_Layout.Extents := (0, 0);
  end record;
  type Initial_Measurement_Items is array (Positive range <>) of Initial_Measurement_Item;
  procedure prepare_about_measurements
    (self : Ref;
     items : in out Initial_Measurement_Items;
     assemble : not null access function
       (values : Initial_Measurement_Items) return Guiyom.Size;
     size : out Guiyom.Size);

  -- Retained exact strict-root/focus observations, delivered off LCBS. This
  -- notification owns no layout scheduling, focus or application selection.
  type Strict_Root_After_Layout_Callback is access procedure
    (root, focused, boundary : Guiyom.Widget.Widget_Access;
     generation : Guiyom.Widget.Focus.Focus_Generation;
     current : not null access function return Boolean);

  -- Built-in strict composition only. Called under its Window LCBS; bounded
  -- logical retirement, no allocation, callbacks, native work or reentry.
  -- focused is a synchronous borrowed observation held by the Window caller;
  -- the composition must qualify exact membership before inspecting it.
  -- True means the content input was retired while independent controls retain
  -- their separately qualified capture; False requests the default full reset.
  type Strict_Root_Invalidate_Layout_Callback is access function
    (root : not null Guiyom.Widget.Widget_Access;
     focused : Guiyom.Widget.Widget_Access) return Boolean;

  -- Flat Menu adapter: at most MAX_DIRECT_CHILDREN Label candidates; root is
  -- the sole private child and is made strict only after successful validation.
  procedure prepare_menu_measurements
    (self : Ref; root, column : not null Guiyom.Widget.Widget_Access;
     expected_layout : Interfaces.Unsigned_64;
     expected_theme : Guiyom.Theme.Revision;
     expected_scales : Guiyom.Scale_Set;
     items : in out Initial_Measurement_Items;
     assemble : not null access function
       (values : Initial_Measurement_Items) return Guiyom.Size;
     size : out Guiyom.Size;
     after_layout : Strict_Root_After_Layout_Callback := null;
     invalidate_layout : Strict_Root_Invalidate_Layout_Callback := null;
     compact : Boolean := False);

  function from_widget (widget : Guiyom.Widget.Widget_Access) return Ref;
  function retain_live (self : Ref) return Boolean;
  procedure release_live (self : Ref);
  function object_address (self : Ref) return System.Address;
  function as_widget (self : Ref) return Guiyom.Widget.Widget_Access;

  function try_get_identity
    (widget : Guiyom.Widget.Widget_Access;
     context : out Guiyom.Session.Context_Access;
     identity : out Guiyom.Window_Identity) return Boolean;
  function find_owning_window_identity
    (widget : Guiyom.Widget.Widget_Access;
     context : out Guiyom.Session.Context_Access;
     identity : out Guiyom.Window_Identity) return Boolean;

  procedure append_selection_restage_locked
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     node : not null Guiyom.Widget.Window.Presentation.Selection_Restage_Node_Access;
     accepted : out Boolean);

  procedure set_selection_restage_ready_locked
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     node : not null Guiyom.Widget.Window.Presentation.Selection_Restage_Node_Access;
     ready : Boolean);

  procedure dispatch_event_internal
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     ev_id : Guiyom.Events.Event_Type;
     ev : access constant Guiyom.Events.Event);
  procedure capture_recovery_snapshot
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     item : out Guiyom.Snapshot.Window_Snapshot);
  procedure clear_typography_layout_binding
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  procedure commit_modal_state
    (self                    : Ref;
     requested_modal : Boolean; active : out Boolean);

  procedure add_child
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     child : Guiyom.Widget.Widget_Access);
  procedure remove_child
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     child : Guiyom.Widget.Widget_Access);
  procedure add_listener
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.Event_Handler;
     user_data : System.Address);
  function add_listener
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.Event_Handler;
     user_data : System.Address)
  return Guiyom.Widget.Listener_Id;
  function add_c_listener
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.C_Event_Handler;
     user_data : System.Address)
  return Guiyom.Widget.Listener_Id;
  procedure remove_listener
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     event : Guiyom.Events.Event_Type;
     id    : Guiyom.Widget.Listener_Id);

  function request_client_size
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     size  : Guiyom.Size) return Boolean;
  function request_position
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     x     : Guiyom.Coord;
     y     : Guiyom.Coord) return Boolean;
  function request_anchor
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     anchor : Guiyom.Desktop_Anchor) return Boolean;
  -- Internal semantic controls capture the current visible presentation, then
  -- conditionally retire only that presentation before invoking an Action.
  function capture_visible_revision
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root : Guiyom.Widget.Widget_Access := null)
    return Guiyom.Protocol.Window_Control.Control_Revision;
  procedure capture_menu_scope
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root : not null Guiyom.Widget.Widget_Access;
     scope : out Guiyom.Widget.Widget_Access;
     control : out Guiyom.Protocol.Window_Control.Control_Revision;
     publication : out Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
     allow_cancellation : Boolean := False);

  -- Internal synchronous scalar admission under this Window's exact LCBS.
  -- No acquisition, callback or allocation; current arranged geometry is used.
  function menu_scope_is_current_locked
    (self : Ref; lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root, pane : not null Guiyom.Widget.Widget_Access;
     control : Guiyom.Protocol.Window_Control.Control_Revision;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
     return Boolean;

  -- Internal synchronous borrow for the exact current flat root. Caller holds
  -- this Window LCBS and consumes target before returning/unlocking; no retain,
  -- callback, allocation or additional lock. False returns no observation.
  function observe_menu_focus_locked
    (boundary, pane : not null Guiyom.Widget.Widget_Access;
     target : out Guiyom.Widget.Widget_Access;
     generation : out Guiyom.Widget.Focus.Focus_Generation) return Boolean;

  function leave_menu_scope
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root, pane : not null Guiyom.Widget.Widget_Access;
     control : Guiyom.Protocol.Window_Control.Control_Revision;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
     return Boolean
;

  -- reveal_witness is a synchronous borrow of the retained scope's built-in
  -- presentation flag, never copied out or stored; clear only after admission.
  function advance_focus_at_revision
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     scope : not null Guiyom.Widget.Widget_Access;
     dir : Guiyom.Widget.Focus.Direction;
     expected : Guiyom.Protocol.Window_Control.Control_Revision;
     root : Guiyom.Widget.Widget_Access := null;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
     reveal_witness : access Boolean := null)
     return Boolean;
  -- Internal opt-in for an immutable finite root pane. No new Window owner.
  function configure_strict_root
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root : not null Guiyom.Widget.Widget_Access;
     extent : Guiyom.Size) return Boolean;

  type Ordinary_Selection_Test_Hook is access procedure;
  procedure configure_ordinary_visibility_test
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     before_selection : Ordinary_Selection_Test_Hook := null;
     fail_show_allocation : Boolean := False;
     fail_hide_allocation : Boolean := False;
     compact_failures : access Natural := null);

  function hide_at_revision
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     expected : Guiyom.Protocol.Window_Control.Control_Revision;
     root : Guiyom.Widget.Widget_Access := null;
     focused : Guiyom.Widget.Widget_Access := null;
     pane : Guiyom.Widget.Widget_Access := null;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
     selection_origin : Boolean := False)
     return Boolean;

  procedure invalidate_anchor
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);

  function set_size_limits
    (self   : Ref;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     limits : Guiyom.Protocol.Window_Control.Client_Size_Limits) return Boolean;
  function get_size_limits
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Protocol.Window_Control.Client_Size_Limits;
  function clear_size_limits
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) return Boolean;
  function set_resizable
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     resizable : Boolean) return Boolean;
  function is_resizable
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  function get_observed_client_size
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Protocol.Window_Control.Optional_Client_Size;
  procedure set_size_policy
    (self   : Ref;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     policy : Guiyom.Size_Policy);
  function get_size_policy
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Size_Policy;
  procedure clear_size_policy
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  procedure set_theme
    (self       : Ref;
     lease      : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     definition : Guiyom.Theme.Definition);
  procedure set_visible
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     state : Boolean);
  function is_visible
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  procedure set_modal
    (self         : Ref;
     lease        : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     state        : Boolean);
  function is_modal
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  function get_title
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Ada.Strings.Unbounded.Unbounded_String;
  function get_transient_for_handle
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Window_Handle;
  procedure set_activation_mode
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     mode  : Guiyom.Activation_Mode);
  function get_activation_mode
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Activation_Mode;
  function request_active_focus
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     timestamp : Long_Long_Integer) return Boolean;
  procedure request_widget_focus
    (self           : Ref;
     lease          : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     target         : Guiyom.Widget.Widget_Access;
     show_indicator : Boolean := True);
  procedure repaint
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  procedure invalidate
    (self       : Ref;
     lease      : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     dirty_area : Guiyom.Rect);
  procedure invalidate_layout
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  procedure measure
    (self        : Ref;
     lease       : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     constraints : Guiyom.Measure_Constraints);
  procedure arrange
    (self           : Ref;
     lease          : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     allocated_rect : Guiyom.Rect);
  procedure draw
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     batch : in out Guiyom.Render_Commands.Batch);
  function get_width
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Coord;
  function get_height
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Coord;
  function get_x
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Coord;
  function get_y
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Coord;
  function get_handle
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Window_Handle;
  function get_geometry
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Rect;
  function get_measure_result
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Measure_Result;
  function get_scales
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Scale_Set;
  function add_overlay
    (self                   : Ref;
     lease                  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     widget                 : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     owner                  : Guiyom.Widget.Widget_Access;
     close_on_outside_press : Boolean;
     consume_owner_press    : Boolean)
  return Guiyom.Widget.Window.Presentation.Overlay_Id;
  procedure remove_overlay
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     id    : Guiyom.Widget.Window.Presentation.Overlay_Id);
  procedure show_popup
    (self                   : Ref;
     lease                  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     popup                  : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     owner                  : Guiyom.Widget.Widget_Access;
     dismiss_on_owner_press : Boolean;
     trap_tab               : Boolean := False;
     restore_focus          : Boolean := False;
     focus_return_target    : Guiyom.Widget.Widget_Access := null;
     follow_owner_layout    : Boolean := False;
     after_layout           : Guiyom.Widget.Window.Presentation.Popup_After_Layout_Callback := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0);
  function popup_publication_is_current_locked
    (self     : Ref;
     lease    : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     popup    : not null Guiyom.Widget.Widget_Access;
     owner    : not null Guiyom.Widget.Widget_Access;
     id       : Guiyom.Widget.Window.Presentation.Overlay_Id;
     revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
    return Boolean;
  procedure capture_root_popup_width_locked
    (self        : Ref;
     lease       : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     boundary    : Guiyom.Widget.Boundary_Lease;
     popup       : not null Guiyom.Widget.Widget_Access;
     owner       : not null Guiyom.Widget.Widget_Access;
     id          : Guiyom.Widget.Window.Presentation.Overlay_Id;
     revision    : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
     constraints : out Guiyom.Axis_Constraints;
     current     : out Boolean);
  procedure show_child_popup
    (self         : Ref;
     lease        : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : not null Guiyom.Widget.Widget_Access;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     opening_row  : Guiyom.Widget.Widget_Access := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0);
  procedure retain_child_popup
    (self         : Ref;
     lease        : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : out Guiyom.Widget.Widget_Access);
  function popup_chain_depth_of
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     popup : not null Guiyom.Widget.Widget_Access) return Natural;
  procedure hide_child_popups
    (self         : Ref;
     lease        : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     parent_popup : not null Guiyom.Widget.Widget_Access);
  procedure advance_focus_within
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     scope : not null Guiyom.Widget.Widget_Access;
     dir   : Guiyom.Widget.Focus.Direction);
  function focus_is_within
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     scope : not null Guiyom.Widget.Widget_Access) return Boolean;
  procedure hide_popup
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  function get_popup_publication_state
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     owner : Guiyom.Widget.Widget_Access)
  return Guiyom.Widget.Window.Presentation.Popup_Publication_State;
  procedure retain_popup_if_owned_by
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     owner : Guiyom.Widget.Widget_Access;
     popup : out Guiyom.Widget.Widget_Access;
     state : out Guiyom.Widget.Window.Presentation.Popup_Publication_State);
  procedure hide_popup_if_owned_by
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     owner : Guiyom.Widget.Widget_Access);
  procedure hide_popup_if_owned_by
    (self                 : Ref;
     lease                : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     owner                : Guiyom.Widget.Widget_Access;
     publication_revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision);

  procedure request_widget_focus_by_identity
    (context : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity;
     target : Guiyom.Widget.Widget_Access);
  procedure show_popup_by_identity
    (context  : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity;
     popup    : Guiyom.Widget.Widget_Access;
     x        : Guiyom.Coord;
     y        : Guiyom.Coord;
     owner    : Guiyom.Widget.Widget_Access);
  procedure hide_popup_by_identity
    (context : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity);

  procedure cleanup_step
    (self : Ref;
     phase : in out Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase;
     result : out Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result;
     identity : out Guiyom.Protocol.Window_Control.Command_Identity;
     waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter);
  procedure request_storage_reclaim
    (self   : Ref;
     result : out Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result);
  function release_owned_theme_for_cleanup (self : Ref) return Boolean;

  -- Test-only forwarding operations are declared here so tester children do not
  -- expose Object.  They still require an active Registry lease.
  function test_is_realized
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  procedure test_set_realized
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     state : Boolean);
  function test_is_layout_pending
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  function test_is_paint_pending
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  procedure test_arm_prepared_root_commit_failure
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  function test_prepared_layout_quarantined
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  procedure test_paint_stale_prepared_layout
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  procedure test_cache_label_batch
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  function test_cached_batch_command_count
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Natural;
  procedure test_prepare_label_root_layout
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     prepared, deferred : out Boolean);
  procedure test_dispatch_visual
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  procedure test_begin_paint_attempt
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  function test_complete_submitted_paint
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) return Boolean;
  procedure test_clear_pending_work
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  function test_has_native_size
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  procedure test_resolve_pending_layout
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     size  : Guiyom.Size);
  procedure test_capture_render_target
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     available : out Boolean;
     size      : out Guiyom.Physical_Size);
  procedure test_capture_surface_configuration
    (self          : Ref;
     lease         : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     configuration : out Guiyom.Protocol.Window_Control.Surface_Configuration);
  function test_popup_overlay_id
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Widget.Window.Presentation.Overlay_Id;
  function test_popup_geometry
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Rect;
  function test_popup_owner
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Widget.Widget_Access;
  function test_popup_chain_depth
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Natural;
  function test_popup_overlay_id_at_depth
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     depth : Positive)
  return Guiyom.Widget.Window.Presentation.Overlay_Id;
  function test_overlay_count
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Natural;
  function test_active_overlay_count
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Natural;
  function test_tooltip_active
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  function test_tooltip_pointer_trigger
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean;
  function test_tooltip_source_address
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return System.Address;
  function test_tooltip_view_address
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return System.Address;
  function test_tooltip_text
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return String;
  procedure test_capture_tooltip_geometry
    (self   : Ref;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     active : out Boolean;
     rect   : out Guiyom.Rect);
  procedure test_reconcile_tooltip
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  procedure test_fail_next_tooltip_construction
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease);
  procedure test_set_next_overlay_id
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     value : Guiyom.Widget.Window.Presentation.Overlay_Id);
  function test_lifecycle_state
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Protocol.Widget_Lifecycle.State;
  function test_control_revision
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Protocol.Window_Control.Control_Revision;
  procedure test_capture_size_control
    (self     : Ref;
     lease    : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     snapshot : out Guiyom.Protocol.Window_Control.Size_Control_Snapshot);
  procedure test_capture_theme
    (self       : Ref;
     lease      : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision);
  procedure test_set_theme_revision
    (self     : Ref;
     lease    : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     revision : Guiyom.Theme.Revision);
  procedure test_capture_retained_control_state
    (self            : Ref;
     lifecycle       : out Guiyom.Protocol.Widget_Lifecycle.State;
     handle          : out Guiyom.Window_Handle;
     revision        : out Guiyom.Protocol.Window_Control.Control_Revision;
     visible         : out Boolean;
     modal           : out Boolean;
     parent_handle   : out Guiyom.Window_Handle;
     activation_mode : out Guiyom.Activation_Mode;
     active_refs     : out Natural;
     reclaim_pending : out Boolean);

private
  type Tooltip_Trigger_Kind is
    (No_Tooltip_Trigger, Pointer_Tooltip_Trigger, Focus_Tooltip_Trigger);

  type Tooltip_View is new Guiyom.Widget.Object with record
    inner_label : Guiyom.Widget.Label.Label_Access := null;
  end record;
  type Tooltip_View_Access is access all Tooltip_View;

  overriding function on_measure
    (self        : in out Tooltip_View;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Tooltip_View;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Tooltip_View;
     batch : in out Guiyom.Render_Commands.Batch);

  type Object;

  type Ref is access all Object;
  NULL_REF : constant Ref := null;
end Guiyom.Widget.Window_Impl;
