-- ============================================================================
-- guiyom-protocol-events.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Events is

  use type Guiyom.Events.Event_Source;

  function passes_widget_event_protocol_guard (event : Guiyom.Events.Event)
  return Boolean is
  begin
    if event.source = Guiyom.Events.Native_Input and then
       event.kind in Guiyom.Events.Mouse_Enter |
                     Guiyom.Events.Mouse_Leave and then
       event.window_id = Guiyom.NULL_WINDOW_HANDLE
    then
      return False;
    end if;

    return event.kind not in Guiyom.Events.Recovery_Tick |
                             Guiyom.Events.System_Error;
  end passes_widget_event_protocol_guard;

  function make_native_crossing_event
    (kind   : Guiyom.Events.Event_Type;
     handle : Guiyom.Window_Handle) return Guiyom.Events.Event is
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE then
      raise Program_Error with
        "Guiyom.Protocol.Events: native crossing event requires window_id.";
    end if;

    case kind is
      when Guiyom.Events.Mouse_Enter =>
        return
          (kind        => Guiyom.Events.Mouse_Enter,
           source      => Guiyom.Events.Native_Input,
           window_id   => handle,
           timestamp   => 0,
           presentation_revision => 0,
           sequence_id => 0,
           others      => <>);

      when Guiyom.Events.Mouse_Leave =>
        return
          (kind        => Guiyom.Events.Mouse_Leave,
           source      => Guiyom.Events.Native_Input,
           window_id   => handle,
           timestamp   => 0,
           presentation_revision => 0,
           sequence_id => 0,
           others      => <>);

      when others =>
        raise Program_Error with
          "Guiyom.Protocol.Events: invalid native crossing event kind.";
    end case;
  end make_native_crossing_event;

end Guiyom.Protocol.Events;
