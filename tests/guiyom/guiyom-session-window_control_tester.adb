-- ============================================================================
-- guiyom-session-window_control_tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Commands.Channel.Window_Control_Tester;

package body Guiyom.Session.Window_Control_Tester is

  procedure enqueue_with_receipt
    (self : in out Context; event : Guiyom.Events.Event;
     delivery : out Guiyom.Events.Queue.Delivery_Id)
  is
    use type Clair.Status.Code;
    accepted : Boolean;
    status : constant Clair.Status.Code :=
      Guiyom.Events.Queue.enqueue(self.q_event, event, accepted, delivery);
  begin
    if status /= Clair.Status.OK or else not accepted then
      raise Program_Error with "anchor fixture FIFO admission failed";
    end if;
  end enqueue_with_receipt;

  function delivery_completed
    (self : in out Context; delivery : Guiyom.Events.Queue.Delivery_Id)
     return Boolean is
    (Guiyom.Events.Queue.delivery_completed(self.q_event, delivery));


  function anchor_for_admission_test
    (self : in out Context; stale_generation : Boolean := False)
     return Guiyom.Desktop_Anchor
  is
    use type Interfaces.Unsigned_64;
    result : Guiyom.Desktop_Anchor;
  begin
    self.display_recovery_mutex.lock;
    begin
      result := (space => Guiyom.X11_Root_Pixels,
        source_session => self'Address,
        source_generation => Interfaces.Unsigned_64(self.display_lifetime_generation),
        native_root => 1, rectangle => (x => 10, y => 20, width => 0, height => 10));
      if stale_generation then
        result.source_generation := result.source_generation + 1;
      end if;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
    return result;
  end anchor_for_admission_test;

  procedure lock_control_ingress (self : in out Context) is
  begin
    self.control_mutex.lock;
  end lock_control_ingress;

  procedure unlock_control_ingress (self : in out Context) is
  begin
    self.control_mutex.unlock;
  end unlock_control_ingress;

  function staged_command_count (self : in out Context) return Natural
  is
    result : Natural;
  begin
    self.control_mutex.lock;
    begin
      result :=
        Guiyom.Display_Commands.Channel.Window_Control_Tester
          .staged_command_count (self.control_producer);
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;

    return result;
  end staged_command_count;

  procedure take_staged_command
    (self    : in out Context;
     command : out Guiyom.Display_Commands.Command_Access;
     found   : out Boolean) is
  begin
    self.control_mutex.lock;
    begin
      Guiyom.Display_Commands.Channel.Window_Control_Tester
        .take_staged_command (self.control_producer, command, found);
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;
  end take_staged_command;

end Guiyom.Session.Window_Control_Tester;
