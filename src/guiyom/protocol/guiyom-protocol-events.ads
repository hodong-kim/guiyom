-- ============================================================================
-- guiyom-protocol-events.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Events;

package Guiyom.Protocol.Events is

  function passes_widget_event_protocol_guard (event : Guiyom.Events.Event)
  return Boolean;

  function make_native_crossing_event
    (kind   : Guiyom.Events.Event_Type;
     handle : Guiyom.Window_Handle) return Guiyom.Events.Event;

end Guiyom.Protocol.Events;
