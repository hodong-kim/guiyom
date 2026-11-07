-- ============================================================================
-- drm_acceptance_state.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Clair.Event_Loop;
with Clair.Status;
with Guiyom.Widget.Label;
with System;

package DRM_Acceptance_State is

  FRAME_INTERVAL_MS : constant Clair.Event_Loop.Milliseconds := 50;
  FRAME_TARGET      : constant Positive := 120;

  type Context is limited private;

  procedure initialize
    (self       : in out Context;
     event_loop : not null Clair.Event_Loop.Context_Access;
     label      : not null Guiyom.Widget.Label.Label_Access);

  function redraw_callback
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  with Convention => C;

  function update_count (self : Context) return Natural;
  function callback_failed (self : Context) return Boolean;

private

  type Context is limited record
    event_loop      : Clair.Event_Loop.Context_Access := null;
    label           : Guiyom.Widget.Label.Label_Access := null;
    updates         : Natural := 0;
    failed          : Boolean := False;
  end record;

end DRM_Acceptance_State;
