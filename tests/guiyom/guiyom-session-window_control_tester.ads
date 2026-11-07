-- ============================================================================
-- guiyom-session-window_control_tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Commands;
with Guiyom.Events;

package Guiyom.Session.Window_Control_Tester is

  procedure enqueue_with_receipt
    (self : in out Context; event : Guiyom.Events.Event;
     delivery : out Guiyom.Events.Queue.Delivery_Id);
  function delivery_completed
    (self : in out Context; delivery : Guiyom.Events.Queue.Delivery_Id)
     return Boolean;

  -- Admission-only fixture value; never claims native capture support.
  function anchor_for_admission_test
    (self : in out Context; stale_generation : Boolean := False)
     return Guiyom.Desktop_Anchor;

  -- Pauses command ingress after a Window has released its snapshot boundary.
  -- Its owner must also unlock it during exception cleanup.
  procedure lock_control_ingress (self : in out Context);

  procedure unlock_control_ingress (self : in out Context);

  -- The race suite owns the unpublished staging buffer while this operation
  -- runs under control_mutex.
  function staged_command_count (self : in out Context) return Natural;

  procedure take_staged_command
    (self    : in out Context;
     command : out Guiyom.Display_Commands.Command_Access;
     found   : out Boolean);

end Guiyom.Session.Window_Control_Tester;
