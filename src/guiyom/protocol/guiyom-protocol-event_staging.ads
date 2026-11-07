-- ============================================================================
-- guiyom-protocol-event_staging.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Events;

package Guiyom.Protocol.Event_Staging is

  type State is record
    pending_motion     : Guiyom.Events.Event;
    has_pending_motion : Boolean := False;

    pending_resize     : Guiyom.Events.Event;
    has_pending_resize : Boolean := False;

    pending_expose     : Guiyom.Events.Event;
    has_pending_expose : Boolean := False;

    pending_discrete : Guiyom.Events.Event :=
      (kind => Guiyom.Events.None, others => <>);
    has_pending_discrete : Boolean := False;
  end record;

  procedure stage_motion
    (self  : in out State;
     event : Guiyom.Events.Event);

  procedure stage_resize
    (self  : in out State;
     event : Guiyom.Events.Event);

  procedure stage_expose
    (self  : in out State;
     event : Guiyom.Events.Event);

  procedure flush
    (self            : in out State;
     queue           : in out Guiyom.Events.Queue.Context;
     clear_on_failed : Boolean);

  procedure process_discrete_event
    (self    : in out State;
     queue   : in out Guiyom.Events.Queue.Context;
     event   : Guiyom.Events.Event;
     success : out Boolean);

  function discrete_delivery_blocked (self : State) return Boolean;

  function delivery_pending (self : State) return Boolean;

end Guiyom.Protocol.Event_Staging;
