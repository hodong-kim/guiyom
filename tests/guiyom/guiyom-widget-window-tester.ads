-- ============================================================================
-- guiyom-widget-window-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Window.Presentation;
with System;
with Guiyom.Events;
with Guiyom.Snapshot;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Protocol.Window_Control;
with Guiyom.Theme;

package Guiyom.Widget.Window.Tester is

  -- Caller independently retains both raw objects. Observe only while the
  -- constructor is exclusive or its quarantine is frozen, without concurrent
  -- owner writes. This neither acquires admission nor consumes either hold.
  function initial_child_quarantine_matches_for_test
    (owner, child : not null Guiyom.Widget.Widget_Access) return Boolean;

  type Ordinary_Selection_Test_Hook is access procedure;
  procedure configure_ordinary_visibility_test
    (self : Handle; before_selection : Ordinary_Selection_Test_Hook := null;
     fail_show_allocation : Boolean := False;
     fail_hide_allocation : Boolean := False;
     compact_failures : access Natural := null);

  function is_realized (self : Handle) return Boolean;

  procedure set_realized_for_test
    (self  : Handle;
     state : Boolean);

  function identity_for_test (self : Handle) return Guiyom.Window_Identity;

  type Active_Call is limited private;

  procedure acquire_call_for_test
    (self : Handle;
     call : out Active_Call);

  procedure release_call_for_test (call : in out Active_Call);

  -- Forward real strict-root admission through the caller-owned Registry lease.
  function configure_strict_root_for_test
    (call : in out Active_Call; root : not null Guiyom.Widget.Widget_Access;
     extent : Guiyom.Size) return Boolean;

  procedure set_theme_with_call_for_test
    (call       : in out Active_Call;
     definition : Guiyom.Theme.Definition);

  procedure capture_theme_with_call_for_test
    (call       : in out Active_Call;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision);

  function lifecycle_state_with_call_for_test (call : in out Active_Call)
     return Guiyom.Protocol.Widget_Lifecycle.State;

  function is_layout_pending_with_call_for_test (call : in out Active_Call)
  return Boolean;

  function is_paint_pending_with_call_for_test (call : in out Active_Call)
  return Boolean;

  -- Returns one explicit live-reference retain.  The caller must release it
  -- with Guiyom.Widget.release_live on every path.
  function retain_widget_for_test (self : Handle)
  return Guiyom.Widget.Widget_Access;

  procedure measure_for_test
    (self        : Handle;
     constraints : Guiyom.Measure_Constraints);
  procedure arrange_for_test
    (self           : Handle;
     allocated_rect : Guiyom.Rect);
  function geometry_for_test (self : Handle) return Guiyom.Rect;
  function measure_result_for_test (self : Handle) return Guiyom.Measure_Result;

  procedure capture_recovery_snapshot_for_test
    (self : Handle;
     item : out Guiyom.Snapshot.Window_Snapshot);

  procedure dispatch_event_for_test
    (self  : Handle;
     ev_id : Guiyom.Events.Event_Type;
     ev    : access constant Guiyom.Events.Event);
  function is_layout_pending (self : Handle) return Boolean;
  function is_paint_pending (self : Handle) return Boolean;
  function prepared_layout_quarantined_for_test (self : Handle) return Boolean;
  procedure arm_prepared_root_commit_failure_for_test (self : Handle);
  procedure paint_stale_prepared_layout_for_test (self : Handle);

  procedure cache_label_batch_for_test (self : Handle);
  function cached_batch_command_count_for_test (self : Handle) return Natural;

  procedure prepare_label_root_layout_for_test
    (self : Handle; prepared, deferred : out Boolean);

  procedure dispatch_visual_for_test (self : Handle);
  procedure begin_paint_attempt_for_test (self : Handle);
  function complete_submitted_paint_for_test (self : Handle) return Boolean;
  procedure clear_pending_work_for_test (self : in out Handle);
  function has_native_size (self : Handle) return Boolean;
  procedure resolve_pending_layout_for_test
    (self : Handle; size : Guiyom.Size);

  procedure capture_render_target_for_test
    (self      : Handle;
     available : out Boolean;
     size      : out Guiyom.Physical_Size);

  procedure capture_surface_configuration_for_test
    (self          : Handle;
     configuration : out
       Guiyom.Protocol.Window_Control.Surface_Configuration);

  function popup_overlay_id_for_test (self : Handle) return Guiyom.Widget.Window.Presentation.Overlay_Id;
  -- Includes the overlay entry origin used for rendering and hit routing.
  function popup_geometry_for_test (self : Handle) return Guiyom.Rect;
  function popup_owner_for_test (self : Handle)
  return Guiyom.Widget.Widget_Access;
  function popup_chain_depth_for_test (self : Handle) return Natural;
  function popup_overlay_id_at_depth_for_test
    (self  : Handle;
     depth : Positive) return Guiyom.Widget.Window.Presentation.Overlay_Id;
  function overlay_count_for_test (self : Handle) return Natural;
  function active_overlay_count_for_test (self : Handle) return Natural;
  function tooltip_active_for_test (self : Handle) return Boolean;
  function tooltip_pointer_trigger_for_test (self : Handle) return Boolean;
  function tooltip_source_address_for_test (self : Handle) return System.Address;
  function tooltip_view_address_for_test (self : Handle) return System.Address;
  function tooltip_text_for_test (self : Handle) return String;
  procedure capture_tooltip_geometry_for_test
    (self   : Handle;
     active : out Boolean;
     rect   : out Guiyom.Rect);
  procedure reconcile_tooltip_for_test (self : Handle);
  procedure fail_next_tooltip_construction_for_test (self : Handle);
  procedure set_next_overlay_id_for_test
    (self  : Handle;
     value : Guiyom.Widget.Window.Presentation.Overlay_Id);
  function lifecycle_state_for_test (self : Handle)
  return Guiyom.Protocol.Widget_Lifecycle.State;
  function control_revision_for_test (self : Handle)
  return Guiyom.Protocol.Window_Control.Control_Revision;

  procedure capture_size_control_for_test
    (self     : Handle;
     snapshot : out Guiyom.Protocol.Window_Control.Size_Control_Snapshot);

  procedure capture_theme_for_test
    (self       : Handle;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision);

  procedure set_theme_revision_for_test
    (self     : Handle;
     revision : Guiyom.Theme.Revision);

  function capture_visible_revision_for_test
    (call : in out Active_Call; root : Guiyom.Widget.Widget_Access)
    return Guiyom.Protocol.Window_Control.Control_Revision;
  function hide_at_revision_for_test
    (call : in out Active_Call;
     expected : Guiyom.Protocol.Window_Control.Control_Revision;
     root, focused : Guiyom.Widget.Widget_Access) return Boolean;


  -- Capture returns an independent retained pane; the caller releases it.
  procedure capture_menu_scope_for_test
    (call : in out Active_Call; root : Guiyom.Widget.Widget_Access;
     pane : out Guiyom.Widget.Widget_Access;
     control : out Guiyom.Protocol.Window_Control.Control_Revision;
     publication : out Guiyom.Widget.Window.Presentation.Popup_Publication_Revision);
  -- Caller already holds the exact Window root LCBS. No extra lock is taken.
  function menu_scope_is_current_locked_for_test
    (call : in out Active_Call; root, pane : Guiyom.Widget.Widget_Access;
     control : Guiyom.Protocol.Window_Control.Control_Revision;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
     return Boolean;

  -- Caller holds this active call's exact root LCBS. Scalar-only observation:
  -- True means valid empty current Focus, never a failed target retain.
  function empty_menu_focus_locked_for_test
    (call : Active_Call; pane : not null Guiyom.Widget.Widget_Access;
     generation : out Interfaces.Unsigned_64) return Boolean;

private

  type Active_Call is limited record
    object : Guiyom.Widget.Widget_Access := null;
    lease  : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  end record;


end Guiyom.Widget.Window.Tester;
