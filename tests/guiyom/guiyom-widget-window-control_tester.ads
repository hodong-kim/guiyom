-- ============================================================================
-- guiyom-widget-window-control_tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Protocol.Window_Control;

package Guiyom.Widget.Window.Control_Tester is

  type Control_State_Snapshot is record
    lifecycle       : Guiyom.Protocol.Widget_Lifecycle.State;
    handle          : Guiyom.Window_Handle;
    revision        : Guiyom.Protocol.Window_Control.Control_Revision;
    visible         : Boolean;
    modal           : Boolean;
    parent_handle   : Guiyom.Window_Handle;
    activation_mode : Guiyom.Activation_Mode;
    active_refs     : Natural;
    reclaim_pending : Boolean;
  end record;

  -- Captures a live Window through its generational Handle lease.
  procedure capture_control_state
    (self     : Handle;
     snapshot : out Control_State_Snapshot);

  -- The caller must own one live-reference retain for the exact Window object.
  -- This overload remains valid after logical destruction because the retain
  -- protects physical storage.
  procedure capture_control_state
    (retained_window : Guiyom.Widget.Widget_Access;
     snapshot : out Control_State_Snapshot);

end Guiyom.Widget.Window.Control_Tester;
