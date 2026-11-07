-- ============================================================================
-- guiyom-protocol-event_staging.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;

package body Guiyom.Protocol.Event_Staging is
  use type Clair.Status.Code;

  procedure enqueue_event
    (queue   : in out Guiyom.Events.Queue.Context;
     event   : Guiyom.Events.Event;
     success : out Boolean)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.enqueue (queue, event, success);
    if status /= Clair.Status.OK then
      success := False;
    end if;
  end enqueue_event;

  procedure stage_motion
    (self  : in out State;
     event : Guiyom.Events.Event) is
  begin
    self.pending_motion     := event;
    self.has_pending_motion := True;
  end stage_motion;

  procedure stage_resize
    (self  : in out State;
     event : Guiyom.Events.Event) is
  begin
    self.pending_resize     := event;
    self.has_pending_resize := True;
  end stage_resize;

  procedure stage_expose
    (self  : in out State;
     event : Guiyom.Events.Event) is
  begin
    self.pending_expose     := event;
    self.has_pending_expose := True;
  end stage_expose;

  procedure flush_slot
    (queue           : in out Guiyom.Events.Queue.Context;
     event           : Guiyom.Events.Event;
     pending         : in out Boolean;
     clear_on_failed : Boolean;
     blocked         : out Boolean)
  is
    success : Boolean;
  begin
    blocked := False;
    if not pending then
      return;
    end if;

    enqueue_event (queue, event, success);
    if success or else clear_on_failed then
      pending := False;
    else
      blocked := True;
    end if;
  end flush_slot;

  procedure flush
    (self            : in out State;
     queue           : in out Guiyom.Events.Queue.Context;
     clear_on_failed : Boolean)
  is
    blocked : Boolean;
  begin
    flush_slot
      (queue, self.pending_motion, self.has_pending_motion,
       clear_on_failed, blocked);
    if blocked then
      return;
    end if;

    flush_slot
      (queue, self.pending_resize, self.has_pending_resize,
       clear_on_failed, blocked);
    if blocked then
      return;
    end if;

    flush_slot
      (queue, self.pending_expose, self.has_pending_expose,
       clear_on_failed, blocked);
    if blocked then
      return;
    end if;

    flush_slot
      (queue, self.pending_discrete, self.has_pending_discrete,
       clear_on_failed, blocked);
  end flush;

  function has_pending_coalesced (self : State) return Boolean is
  begin
    return self.has_pending_motion or else
      self.has_pending_resize or else self.has_pending_expose;
  end has_pending_coalesced;

  procedure process_discrete_event
    (self    : in out State;
     queue   : in out Guiyom.Events.Queue.Context;
     event   : Guiyom.Events.Event;
     success : out Boolean)
  is
  begin
    if self.has_pending_discrete then
      raise Program_Error with
        "Guiyom.Event_Staging: discrete ingress advanced while blocked";
    end if;

    flush (self, queue, clear_on_failed => False);
    if has_pending_coalesced (self) then
      self.pending_discrete     := event;
      self.has_pending_discrete := True;
      success                   := False;
      return;
    end if;

    enqueue_event (queue, event, success);
    if not success then
      self.pending_discrete     := event;
      self.has_pending_discrete := True;
    end if;
  end process_discrete_event;

  function discrete_delivery_blocked (self : State) return Boolean is
  begin
    return self.has_pending_discrete;
  end discrete_delivery_blocked;

  function delivery_pending (self : State) return Boolean is
  begin
    return has_pending_coalesced (self) or else self.has_pending_discrete;
  end delivery_pending;

end Guiyom.Protocol.Event_Staging;
