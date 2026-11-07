-- ============================================================================
-- guiyom-widget-window-presentation.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
with Guiyom.Widget.Focus;
with Guiyom.Session_Internals;
with Guiyom.Protocol.Window_Lifecycle;
with Guiyom.Protocol.Window_Control;

-- Repository-internal popup/overlay presentation authority. This child is not
-- part of the application-facing Ada SDK; public controls own these calls.
package Guiyom.Widget.Window.Presentation is

  -- One inline node per Editor. Links belong to its exact original Window;
  -- mutex is innermost after either that Window or the current Editor LCBS.
  -- Queued/Claimed owns exactly one Editor retain and one immutable seed.
  type Selection_Restage_State is (Empty, Queued, Claimed);
  type Selection_Restage_Node;
  type Selection_Restage_Node_Access is access all Selection_Restage_Node;
  type Selection_Restage_Node is limited record
    mutex : Guiyom.Mutex;
    state : Selection_Restage_State := Empty;
    editor : Guiyom.Widget.Widget_Access := null;
    window : Guiyom.Widget.Widget_Access := null;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    previous, next : Selection_Restage_Node_Access := null;
    session : Guiyom.Session.Context_Access := null;
    ready : Boolean := False;
    emitter_active : Boolean := False;
    emitter_failed : Boolean := False;
    fail_emitter_for_test : Boolean := False;
    emitter_waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;
  end record;

  function try_acquire_window
    (self : Handle;
     object : out Guiyom.Widget.Widget_Access;
     lease : out Guiyom.Session_Internals.Window_Call_Lease) return Boolean;

  -- Caller holds the exact Window LCBS through boundary and node.mutex.
  -- The active Registry lease spans publication and the outside-lock hint.
  procedure append_selection_restage_locked
    (lease : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     node : not null Selection_Restage_Node_Access;
     accepted : out Boolean);

  -- Same exact Window LCBS and innermost node mutex as append.
  procedure set_selection_restage_ready_locked
    (lease : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     node : not null Selection_Restage_Node_Access;
     ready : Boolean);

  -- Caller transferred one actual staging reservation (or terminal failure)
  -- and set emitter_active under Editor LCBS/node. The original Window list
  -- cannot unlink the node until this emitter has acquired a dispatch lease
  -- or settled its exact cleanup waiter. No caller access follows this call.
  procedure emit_selection_staging_ready
    (node : not null Selection_Restage_Node_Access;
     boundary_settled : not null access Boolean);


  type Overlay_Id is new Interfaces.Unsigned_64;
  NULL_OVERLAY_ID : constant Overlay_Id := 0;

  type Popup_Publication_Revision is new Interfaces.Unsigned_64;
  INITIAL_POPUP_PUBLICATION_REVISION : constant
    Popup_Publication_Revision := 0;

  -- Internal value snapshots only; these functions perform no Window admission.
  function capture_input_cleanup
    (self : Handle; revision : Popup_Publication_Revision)
    return Guiyom.Widget.Input_Retirement_Cleanup;
  function cleanup_window (cleanup : Guiyom.Widget.Input_Retirement_Cleanup)
    return Handle;

  -- The maximum number of simultaneously published popup nodes in one
  -- authoritative popup chain. This bounds transient Window state only; it
  -- does not limit Menu model/snapshot topology.
  MAX_POPUP_CHAIN_DEPTH : constant Positive := 16;

  type Popup_Publication_State is record
    revision : Popup_Publication_Revision :=
      INITIAL_POPUP_PUBLICATION_REVISION;
    is_current_owner : Boolean := False;
  end record;

  -- Borrowed callback arguments remain storage-pinned for this invocation.
  -- The callback runs only after a Window visual opportunity has returned
  -- from painting, outside LCBS, and must revalidate this publication before
  -- claiming work. It owns no transfer of these Widget references.
  type Popup_After_Layout_Callback is access procedure
    (context  : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity;
     popup    : not null Guiyom.Widget.Widget_Access;
     owner    : not null Guiyom.Widget.Widget_Access;
     id       : Overlay_Id;
     revision : Popup_Publication_Revision);

  -- Caller owns operand lifetime and an active exact Window Registry lease
  -- plus its current LCBS token. Invalid authority raises; stale publication
  -- returns False. No ownership transfer or foreign-boundary acquisition.
  function popup_publication_is_current_locked
    (lease    : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     popup    : not null Guiyom.Widget.Widget_Access;
     owner    : not null Guiyom.Widget.Widget_Access;
     id       : Overlay_Id;
     revision : Popup_Publication_Revision) return Boolean;

  -- Committed width inputs for off-layout preparation settlement only.
  -- During layout, the popup uses its incoming measurement constraints.
  -- Exact authority is required as above; a stale or non-opt-in root returns
  -- current = False and zero constraints, without acquiring another boundary.
  procedure capture_root_popup_width_locked
    (lease       : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary    : Guiyom.Widget.Boundary_Lease;
     popup       : not null Guiyom.Widget.Widget_Access;
     owner       : not null Guiyom.Widget.Widget_Access;
     id          : Overlay_Id;
     revision    : Popup_Publication_Revision;
     constraints : out Guiyom.Axis_Constraints;
     current     : out Boolean);

  -- Raised only after show_popup commits the candidate as the authoritative
  -- popup. The internal caller must therefore treat ownership as transferred.
  Popup_Published_Failure : exception;
  -- Internal finite-pane admission failed before ownership transfer.
  Popup_Not_Admitted : exception;

  function add_overlay
    (self                   : in out Handle;
     widget                 : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     owner                  : Guiyom.Widget.Widget_Access := null;
     close_on_outside_press : Boolean := False;
     consume_owner_press    : Boolean := True) return Overlay_Id;

  procedure remove_overlay
    (self : in out Handle;
     id   : Overlay_Id);

  -- Publishes one authoritative popup. By default a press inside its owner
  -- retires/consumes the popup through the existing owner-press policy.
  -- Setting dismiss_on_owner_press to False keeps that popup authoritative and
  -- lets ordinary Widget routing handle the owner-scope press; presses outside
  -- the popup and owner still dismiss normally. This is an internal
  -- presentation policy, not application-visible menu state.
  -- follow_owner_layout opts this root popup into remeasurement after ordinary
  -- Window children arrange, and selects the same policy at publication.
  -- Width uses the owner floor capped to the client; leading x clamps inside
  -- the client. Height fits below, then above, otherwise the roomier side
  -- (tie below), clipped on that side without crossing the owner anchor.
  -- Current layout is left-leading. A non-null same-Window owner is required.
  procedure show_popup
    (self                   : in out Handle;
     popup                  : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     owner                  : Guiyom.Widget.Widget_Access := null;
     dismiss_on_owner_press : Boolean := True;
     trap_tab               : Boolean := False;
     restore_focus          : Boolean := False;
     focus_return_target    : Guiyom.Widget.Widget_Access := null;
     follow_owner_layout    : Boolean := False;
     after_layout           : Popup_After_Layout_Callback := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0);

  -- Publishes one child popup beneath an already-authoritative popup node.
  -- The parent must be a live node in the current popup chain. On success
  -- ancestors through that node remain published while any previous child
  -- suffix is replaced. Exceeding MAX_POPUP_CHAIN_DEPTH is rejected before
  -- chain authority changes.
  procedure show_child_popup
    (self         : in out Handle;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : not null Guiyom.Widget.Widget_Access;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     opening_row  : Guiyom.Widget.Widget_Access := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0);

  -- Returns one independent live retain for the direct active child of
  -- parent_popup, or null when the parent has no active child. The caller
  -- releases a non-null result with Guiyom.Widget.release_live.
  procedure retain_child_popup
    (self         : in out Handle;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : out Guiyom.Widget.Widget_Access);

  -- Returns the 1-based active popup-chain depth for popup, or 0 when
  -- the retained Widget is not a node in the current chain.
  function popup_chain_depth_of
    (self  : in out Handle;
     popup : not null Guiyom.Widget.Widget_Access) return Natural;

  -- Retires only descendants of parent_popup. The parent and all of its
  -- ancestors remain authoritative. A parent with no child is a no-op.
  procedure hide_child_popups
    (self         : in out Handle;
     parent_popup : not null Guiyom.Widget.Widget_Access);

  -- Moves the existing Window keyboard focus within one retained Widget
  -- subtree. The scope must belong to this Window. No popup/menu focus state
  -- is stored here; this forwards to the Window-owned Focus.Context.
  procedure advance_focus_within
    (self  : in out Handle;
     scope : not null Guiyom.Widget.Widget_Access;
     dir   : Guiyom.Widget.Focus.Direction);

  -- Returns whether the current Window Focus.Context target is inside scope.
  -- The scope must belong to this Window; no focus state is stored here.
  function focus_is_within
    (self  : in out Handle;
     scope : not null Guiyom.Widget.Widget_Access) return Boolean;

  procedure hide_popup (self : in out Handle);

  function get_popup_publication_state
    (self  : in out Handle;
     owner : Guiyom.Widget.Widget_Access) return Popup_Publication_State;

  -- Returns one independent live retain for the current popup only when
  -- owner is its authoritative popup owner. The caller must release a
  -- non-null popup with Guiyom.Widget.release_live.
  procedure retain_popup_if_owned_by
    (self  : in out Handle;
     owner : Guiyom.Widget.Widget_Access;
     popup : out Guiyom.Widget.Widget_Access;
     state : out Popup_Publication_State);

  procedure try_get_popup_publication_state
    (self      : in out Handle;
     owner     : Guiyom.Widget.Widget_Access;
     state     : out Popup_Publication_State;
     available : out Boolean);

  procedure hide_popup_if_owned_by
    (self  : in out Handle;
     owner : Guiyom.Widget.Widget_Access);

  procedure hide_popup_if_owned_by
    (self                 : in out Handle;
     owner                : Guiyom.Widget.Widget_Access;
     publication_revision : Popup_Publication_Revision);

  procedure try_hide_popup_if_owned_by
    (self                 : in out Handle;
     owner                : Guiyom.Widget.Widget_Access;
     publication_revision : Popup_Publication_Revision);

end Guiyom.Widget.Window.Presentation;
