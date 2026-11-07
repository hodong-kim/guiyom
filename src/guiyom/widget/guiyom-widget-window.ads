private with Guiyom.Display.Resource_Pool;
private with Guiyom.Window_Construction_Support;
-- ============================================================================
-- guiyom-widget-window.ads
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with System;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Theme;

package Guiyom.Widget.Window is

  -- Public non-owning Window facade.  Session.finalize makes every identity
  -- stale.  Calling through a copied Handle after the Session Context storage
  -- itself has ended is outside the Window 2.1a contract.
  -- Unconsumed native or explicit close requests use this creation-time policy.
  -- Hide retains the logical Window and resources; explicit destroy always retires.
  type Dismissal_Policy is (Destroy_On_Close, Hide_On_Close);

  type Handle is tagged private;

  -- Limited non-owning view of one exact native construction opportunity.
  -- Only the native implementation can initialize its private constructor.
  -- Referenced owner storage must outlive the synchronous constructor call;
  -- no view is retained by the returned Window. A default view is invalid.
  type Creation_Qualification is tagged limited private;
  NULL_HANDLE : constant Handle;

  -- Raised when a requested creation-time Window policy is not implemented by
  -- the selected native backend.  No Window identity or native resource has
  -- been published when this exception is raised.
  Unsupported_Creation_Policy : exception;

  -- Transient ordinary-presentation refusal before visibility publication.
  -- One root presentation per Session may retain terminal/native retirement.
  Presentation_Unavailable : exception;

  function is_null (self : Handle) return Boolean;

  -- Retained ancestor traversal that returns only a generational facade.
  -- The traversal owns and releases every intermediate Widget retain.
  function find_owning_window (widget : Guiyom.Widget.Widget_Access)
  return Handle;

  -- Creates a top-level Window with an initial logical client size. Creation
  -- carries no application-selected absolute placement request; native initial
  -- placement remains backend/window-system policy. A Running Session whose
  -- Display was lost and could not reconnect raises
  -- Guiyom.Session.Display_Unavailable before Window admission.
  function create
    (context             : Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
     transient_for       : Handle'class := NULL_HANDLE;
     dismissal_policy    : Guiyom.Widget.Window.Dismissal_Policy := Destroy_On_Close)
  return Handle;

  procedure destroy (self : in out Handle);

  -- Runs close listeners first. True consumes/cancels the request. Otherwise
  -- the creation-time dismissal policy applies to the still-current request.
  -- Recursive requests coalesce. The non-owning facade is not cleared by close.
  procedure request_close (self : in out Handle);

  procedure add_child
    (self  : in out Handle;
     child : Guiyom.Widget.Widget_Access);

  procedure remove_child
    (self  : in out Handle;
     child : Guiyom.Widget.Widget_Access);

  procedure add_listener
    (self      : in out Handle;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS);

  function add_listener
    (self      : in out Handle;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
     return Guiyom.Widget.Listener_Id;

  function add_c_listener
    (self      : in out Handle;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.C_Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
     return Guiyom.Widget.Listener_Id;

  procedure remove_listener
    (self  : in out Handle;
     event : Guiyom.Events.Event_Type;
     id    : Guiyom.Widget.Listener_Id);

  -- Returns False only when the active Display cannot issue the requested
  -- native operation. Invalid input and stale/lifetime failures remain contract
  -- errors and are not converted to False.
  function request_client_size
    (self : in out Handle;
     size : Guiyom.Size) return Boolean;
  function request_position
    (self : in out Handle;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord) return Boolean;
  -- Anchored placement requires an auxiliary Window. A visible update preserves
  -- desired visibility; a hidden update does not show the Window.
  -- False rejects stale/wrong-Session provenance without changing the target.
  -- Native Show requires valid placement; input opens after its queue barrier.
  function request_anchor
    (self : in out Handle; anchor : Guiyom.Desktop_Anchor) return Boolean;
  -- Atomically invalidates the target and requests Hide, retiring held input.
  -- A queued/recovered older anchor cannot authorize a later Show.
  -- A fresh target followed by explicit Show is required to resume.
  procedure invalidate_anchor (self : in out Handle);

  function set_size_limits
    (self : in out Handle;
     limits : Guiyom.Client_Size_Limits) return Boolean;
  function get_size_limits (self : in out Handle)
     return Guiyom.Client_Size_Limits;
  function clear_size_limits (self : in out Handle) return Boolean;
  function set_resizable
    (self      : in out Handle;
     resizable : Boolean) return Boolean;
  function is_resizable (self : in out Handle) return Boolean;
  function get_observed_client_size (self : in out Handle)
     return Guiyom.Optional_Client_Size;

  procedure set_size_policy
    (self   : in out Handle;
     policy : Guiyom.Size_Policy);
  function get_size_policy (self : in out Handle) return Guiyom.Size_Policy;
  procedure clear_size_policy (self : in out Handle);

  procedure set_theme
    (self       : in out Handle;
     definition : Guiyom.Theme.Definition);
  procedure set_visible
    (self  : in out Handle;
     state : Boolean);
  function is_visible (self : in out Handle) return Boolean;
  -- Session-scoped input gating, independent of the immutable transient
  -- relationship supplied at creation. Changed policy requires a hidden Window.
  -- Hidden configuration does not reserve the Session input gate. Show admits
  -- the active gate; Hide releases it while preserving this configuration.
  -- An equal request is a no-op; this does not run a native modal event loop.
  procedure set_modal
    (self  : in out Handle;
     state : Boolean := True);
  function is_modal (self : in out Handle) return Boolean;
  function get_title (self : in out Handle)
  return Ada.Strings.Unbounded.Unbounded_String;
  function get_transient_for_handle (self : in out Handle) return Guiyom.Window_Handle;
  function get_session (self : Handle) return Guiyom.Session.Context_Access;
  -- Sets policy captured by a subsequent explicit Show. It does not
  -- retroactively activate, deactivate, or cancel an already-published Show.
  procedure set_activation_mode
    (self : in out Handle;
     mode : Guiyom.Activation_Mode);
  function get_activation_mode (self : in out Handle)
  return Guiyom.Activation_Mode;
  -- Returns False only when the active Display cannot issue an active-focus
  -- request. Stale/lifecycle failures remain contract errors.
  function request_active_focus
    (self      : in out Handle;
     timestamp : Long_Long_Integer := 0) return Boolean;
  procedure request_widget_focus
    (self           : in out Handle;
     target         : Guiyom.Widget.Widget_Access;
     show_indicator : Boolean := True);

  procedure repaint (self : in out Handle);
  procedure invalidate
    (self       : in out Handle;
     dirty_area : Guiyom.Rect);
  procedure invalidate_layout (self : in out Handle);
  function get_handle (self : in out Handle) return Guiyom.Window_Handle;
  function get_scales (self : in out Handle) return Guiyom.Scale_Set;


private
  type Creation_Qualification is tagged limited record
    constructor : Guiyom.Window_Construction_Support.Invoker := null;
    witness : Guiyom.Window_Construction_Support.Witness_Value := 0;
  end record;

  type Handle is tagged record
    context  : Guiyom.Session.Context_Access := null;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
  end record;

  function create_internal
    (context             : Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy := Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
     transient_for       : Handle'class := NULL_HANDLE;
     dismissal_policy    : Guiyom.Widget.Window.Dismissal_Policy := Destroy_On_Close;
     compose_initial : access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) := null;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null;
     require_fixed_size : Boolean := True)
  return Handle'Class;

  NULL_HANDLE : constant Handle :=
    (context => null, identity => Guiyom.NULL_WINDOW_IDENTITY);
end Guiyom.Widget.Window;
