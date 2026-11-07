-- ============================================================================
-- guiyom-widget-window-control_tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Session.Widget_Bridge;
with Guiyom.Widget.Window_Impl;

package body Guiyom.Widget.Window.Control_Tester is

  procedure capture
    (window   : Guiyom.Widget.Window_Impl.Ref;
     snapshot : out Control_State_Snapshot) is
  begin
    Guiyom.Widget.Window_Impl.test_capture_retained_control_state
      (self            => window,
       lifecycle       => snapshot.lifecycle,
       handle          => snapshot.handle,
       revision        => snapshot.revision,
       visible         => snapshot.visible,
       modal           => snapshot.modal,
       parent_handle   => snapshot.parent_handle,
       activation_mode => snapshot.activation_mode,
       active_refs     => snapshot.active_refs,
       reclaim_pending => snapshot.reclaim_pending);
  end capture;

  procedure capture_control_state
    (self     : Handle;
     snapshot : out Control_State_Snapshot)
  is
    object : Guiyom.Widget.Widget_Access := null;
    window : Guiyom.Widget.Window_Impl.Ref :=
      Guiyom.Widget.Window_Impl.NULL_REF;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    if self.is_null then
      raise Program_Error with "Window Control Tester: null Handle";
    end if;

    Guiyom.Session.Widget_Bridge.acquire_window_call
      (self.context.all, self.identity, object, lease);
    window := Guiyom.Widget.Window_Impl.from_widget (object);
    capture (window, snapshot);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end capture_control_state;

  procedure capture_control_state
    (retained_window : Guiyom.Widget.Widget_Access;
     snapshot : out Control_State_Snapshot)
  is
    window : constant Guiyom.Widget.Window_Impl.Ref :=
      Guiyom.Widget.Window_Impl.from_widget (retained_window);
  begin
    capture (window, snapshot);
  end capture_control_state;

end Guiyom.Widget.Window.Control_Tester;
