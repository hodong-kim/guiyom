-- ============================================================================
-- guiyom-session_internals.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Window_Control;
with Guiyom.Display_Channels;
with System;
with Guiyom.Events;
with Guiyom.Display;
with Guiyom.Text_Input;
with Guiyom.Widget;
with Guiyom.Protocol.Window_Control;
with Guiyom.Protocol.Window_Lifecycle;
with Guiyom.Snapshot;

-- Repository-internal cross-unit contracts and value types shared by Session
-- and Widget. This unit is implementation support, not part of the installed
-- Ada SDK.
package Guiyom.Session_Internals is

  -- Ownership-controlled unit of potentially blocking internal work. A
  -- successful Session submission owns the heap object until all callback
  -- access and cleanup settle; the later pool completion is pointer-empty.
  -- Worker invocation begins
  -- without Widget/LCBS authority, and potentially blocking work must remain
  -- outside it. A concrete item may carry an explicit lifetime hold and may
  -- reacquire its validated subsystem boundary only to publish a bounded result;
  -- the hold itself never authorizes borrowed mutable GUI-state access.
  type Blocking_Work_Item is limited interface;
  type Blocking_Work_Item_Access is access all Blocking_Work_Item'Class;

  procedure run_blocking (self : in out Blocking_Work_Item) is abstract;

  -- A resumable item performs one bounded quantum per invocation. True retains
  -- its original admission and allocation for FIFO tail continuation; it does
  -- not submit another independently admitted item. These callbacks execute
  -- outside Session locks. After terminal completion the item must own no
  -- external resources. Cancellation must retire any retained continuation
  -- resources when shutdown or a failed quantum prevents another invocation.
  -- Cancellation is permitted after an already-cleaned failed quantum. It must
  -- leave the item empty on success. A raised cancellation retains the item in
  -- bounded Session quarantine; no automatic cleanup retry or free is allowed.
  -- The caller supplies False; the default null implementation preserves it.
  procedure query_blocking_continuation
    (self : Blocking_Work_Item;
     pending : in out Boolean) is null;

  procedure cancel_blocking_continuation
    (self : in out Blocking_Work_Item) is null;

  type Window_Call_Lease;

  type Window_Dispatch_Callback is access procedure
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Window_Call_Lease;
     ev_id  : Guiyom.Events.Event_Type;
     ev     : access constant Guiyom.Events.Event);

  type Window_Temporal_Callback is access procedure
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Window_Call_Lease);

  type Window_Visual_Callback is access procedure
    (object : Guiyom.Widget.Widget_Access;
     lease : in out Window_Call_Lease;
     credit : not null access Boolean; blocking_closed : Boolean);

  type Window_Snapshot_Callback is access procedure
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Window_Call_Lease;
     item   : out Guiyom.Snapshot.Window_Snapshot);

  type Window_Text_Commit_Callback is access function
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Window_Call_Lease;
     text   : String) return Boolean;

  type Window_Text_Target_Capture_Callback is access function
    (object            : Guiyom.Widget.Widget_Access;
     lease             : in out Window_Call_Lease;
     target_generation : out Guiyom.Display.Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status;

  type Window_Text_Transaction_Callback is access function
    (object            : Guiyom.Widget.Widget_Access;
     lease             : in out Window_Call_Lease;
     target_generation : Guiyom.Display.Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status;

  type Window_Clear_Binding_Callback is access procedure
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Window_Call_Lease);

  type Window_Cleanup_Callback is access procedure
    (object   : Guiyom.Widget.Widget_Access;
     phase    : in out Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase;
     result   : out Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result;
     identity : out Guiyom.Protocol.Window_Control.Command_Identity;
     waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter);

  type Window_Reclaim_Callback is access procedure
    (object : Guiyom.Widget.Widget_Access;
     result : out Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result);

  -- By-reference settlement survives a callback exception after logical commit.
  -- The Registry owns Z while the Window callback owns its exact LCBS.
  type Window_Visibility_Commit is limited record
    ordinary : Boolean := False;
    ordinary_control : Guiyom.Display_Channels.Ordinary_Presentation_Access := null;
    ordinary_key : Guiyom.Display_Channels.Presentation_Key;
    ordinary_reserved : Boolean := False;
    expected_attempt : Guiyom.Display_Channels.Presentation_Key;
    check_attempt : Boolean := False;
    selection_origin : Boolean := False;
    -- Optional anchored placement mutation shares the existing visibility
    -- commit boundary and Session Z/modal ownership.
    anchor_change : Boolean := False;
    anchor : Guiyom.Desktop_Anchor;
    anchor_invalidated : Boolean := False;
    -- Optional exact logical root/focus guards for semantic controls.
    -- Borrowed only during this synchronous LCBS transaction.
    expected_root : Guiyom.Widget.Widget_Access := null;
    expected_focus : Guiyom.Widget.Widget_Access := null;
    expected_pane : Guiyom.Widget.Widget_Access := null;
    check_popup : Boolean := False;
    -- Optional exact owner-layout guards for strict pane retirement.
    strict_snapshot : Boolean := False;
    require_content_ready : Boolean := False;
    expected_layout : Interfaces.Unsigned_64 := 0;
    expected_theme : Interfaces.Unsigned_64 := 0;
    expected_configuration : Interfaces.Unsigned_64 := 0;
    expected_popup : Interfaces.Unsigned_64 := 0;
    retire_popup_chain : Boolean := False;
    conditional : Boolean := False;
    expected_revision : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    committed : Boolean := False;
    changed : Boolean := False;
    snapshot : Guiyom.Protocol.Window_Control.Visibility_Snapshot;
    position_control : Guiyom.Protocol.Window_Control.Position_Control_Snapshot;
    content_readiness : Guiyom.Window_Control.Content_Readiness;
  end record;

  -- retire_input is a trusted synchronous preparation closure, never stored.
  -- It uses the supplied Window boundary only for mandatory local retirement;
  -- no application callback, native work, or off-lock settlement is permitted.
  -- The caller owns partial receipts and settles them after Registry Z unlock,
  -- including when the commit callback raises.
  type Window_Commit_Visibility_Callback is access procedure
    (object : Guiyom.Widget.Widget_Access;
     visible : Boolean;
     modal_available : Boolean;
     result : in out Window_Visibility_Commit;
     retire_input : access procedure (token : Guiyom.Widget.Lock_Token) := null);

  type Window_Commit_Modal_Callback is access procedure
    (object        : Guiyom.Widget.Widget_Access;
     modal         : Boolean;
     active        : out Boolean);

  type Window_Cancel_Presentation_Callback is access procedure
    (object : Guiyom.Widget.Widget_Access;
     lease : in out Window_Call_Lease;
     key : Guiyom.Display_Channels.Presentation_Key);

  type Window_Callbacks is record
    cancel_presentation : Window_Cancel_Presentation_Callback := null;
    dispatch_event         : Window_Dispatch_Callback := null;
    dispatch_temporal      : Window_Temporal_Callback := null;
    dispatch_visual        : Window_Visual_Callback := null;
    commit_text            : Window_Text_Commit_Callback := null;
    capture_text_target    : Window_Text_Target_Capture_Callback := null;
    apply_text_transaction : Window_Text_Transaction_Callback := null;
    capture_snapshot       : Window_Snapshot_Callback := null;
    clear_binding          : Window_Clear_Binding_Callback := null;
    cleanup_step           : Window_Cleanup_Callback := null;
    request_reclaim        : Window_Reclaim_Callback := null;
    commit_modal_state     : Window_Commit_Modal_Callback := null;
    commit_visibility      : Window_Commit_Visibility_Callback := null;
  end record;

  type Window_Call_Lease_State is
    (Lease_Active,
     Lease_Releasing,
     Lease_Released,
     Lease_Unknown_Release);

  type Window_Call_Lease is limited record
    owner     : System.Address := System.NULL_ADDRESS;
    identity  : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    object    : Guiyom.Widget.Widget_Access := null;
    callbacks : Window_Callbacks;
    state     : Window_Call_Lease_State := Lease_Released;
  end record;

end Guiyom.Session_Internals;
