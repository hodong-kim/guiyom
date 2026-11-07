-- ============================================================================
-- guiyom_drm_acceptance.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with GNAT.OS_Lib;
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;
with Clair.Event_Loop;
with Clair.Status;
with DRM_Acceptance_State;
with Guiyom;
with Guiyom.Diagnostics;
with Guiyom.Display.DRM;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Runtime.Default_Generic;
with Guiyom.Session;
with Guiyom.Session.Event_Source;
with Guiyom.Widget;
with Guiyom.Widget.Label;
with Guiyom.Widget.Window;

procedure Guiyom_DRM_Acceptance is

  package DRM_Runtime is new Guiyom.Runtime.Default_Generic
    (Backend_Provider_Owner => Guiyom.Display.DRM.Provider_Owner,
     create_provider        => Guiyom.Display.DRM.create_provider,
     get_provider           => Guiyom.Display.DRM.get_provider,
     destroy_provider       => Guiyom.Display.DRM.destroy_provider,
     Rendering_Profile_Owner     => Guiyom.Rendering_Profile.Skia.Owner,
     create_rendering_profile    => Guiyom.Rendering_Profile.Skia.create_profile,
     get_rendering_profile       => Guiyom.Rendering_Profile.Skia.get_profile,
     destroy_rendering_profile   => Guiyom.Rendering_Profile.Skia.destroy_profile,
     rendering_profile_is_empty  => Guiyom.Rendering_Profile.Skia.is_empty);

  package TIO renames Ada.Text_IO;

  use type Clair.Status.Code;
  use type Guiyom.Diagnostics.Counter;
  use type Guiyom.Widget.Label.Label_Access;
  use type DRM_Runtime.Runtime_Access;

  package Acceptance_State renames DRM_Acceptance_State;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message & ": " & status'image;
    end if;
  end require_ok;

  event_loop        : aliased Clair.Event_Loop.Context;
  event_source      : Guiyom.Session.Event_Source.Context;
  timer_source      : Clair.Event_Loop.Source_Handle :=
    Clair.Event_Loop.NULL_SOURCE;
  runtime_owner     : DRM_Runtime.Owner;
  runtime           : DRM_Runtime.Runtime_Access := null;
  session           : aliased Guiyom.Session.Context;
  window            : Guiyom.Widget.Window.Handle :=
    Guiyom.Widget.Window.NULL_HANDLE;
  label             : Guiyom.Widget.Label.Label_Access := null;
  app               : aliased Acceptance_State.Context;
  event_loop_live   : Boolean := False;
  runtime_live      : Boolean := False;
  session_live      : Boolean := False;
  event_source_live : Boolean := False;
  timer_live        : Boolean := False;

  procedure cleanup is
  begin
    if timer_live and then event_loop_live then
      begin
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.remove (event_loop, timer_source);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others => null;
      end;
      timer_live := False;
    end if;

    if event_source_live then
      begin
        require_ok (Guiyom.Session.Event_Source.unregister (event_source),
          "Session Event Source removal failed");
      exception
        when cleanup_error : others =>
          -- No downstream teardown or stack unwind with a retained source.
          begin
            TIO.Put_Line (TIO.Standard_Error,
              "SESSION_EVENT_SOURCE_CLEANUP_FAIL_STOP: " &
              Ada.Exceptions.Exception_Information (cleanup_error));
            TIO.Flush (TIO.Standard_Error);
          exception when others => null; end;
          GNAT.OS_Lib.OS_Exit (1);
      end;
      event_source_live := False;
    end if;

    if not window.is_null then
      begin
        window.destroy;
      exception
        when others => null;
      end;
    end if;

    if session_live then
      begin
        Guiyom.Session.finalize (session);
      exception
        when others => null;
      end;
      session_live := False;
    end if;

    if runtime_live then
      begin
        declare
          ignored : constant Clair.Status.Code :=
            DRM_Runtime.finalize (runtime_owner);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others => null;
      end;
      runtime_live := False;
    end if;

    if event_loop_live then
      begin
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (event_loop);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others => null;
      end;
      event_loop_live := False;
    end if;
  end cleanup;

begin
  TIO.Put_Line ("=== Guiyom native DRM raster acceptance ===");
  TIO.Put_Line
    ("The selected DRM device will be modeset for approximately six seconds.");
  TIO.Put_Line
    ("Checks: two scanout buffers, repeated presentation, cleanup, CRTC restore.");

  require_ok
    (Clair.Event_Loop.initialize (event_loop),
     "DRM acceptance Event Loop initialization failed");
  event_loop_live := True;

  require_ok
    (DRM_Runtime.initialize (runtime_owner),
     "DRM Runtime initialization failed");
  runtime_live := True;

  runtime := DRM_Runtime.get_runtime (runtime_owner);
  if runtime = null then
    raise Program_Error with "DRM Runtime owner returned null Runtime";
  end if;

  Guiyom.Session.initialize (session, runtime.all);
  session_live := True;

  window := Guiyom.Widget.Window.create
    (context             => session'unchecked_access,
     initial_client_size => (width => 640, height => 480),
     title               => "Guiyom DRM Raster Acceptance");

  label := Guiyom.Widget.Label.create ("DRM raster acceptance starting");
  window.add_child (Guiyom.Widget.Widget_Access (label));
  window.set_visible (True);

  event_source_live := True; -- Cleanup obligation includes failed registration.
  require_ok
    (Guiyom.Session.Event_Source.register
       (self       => event_source,
        event_loop => event_loop'unchecked_access,
        session    => session'unchecked_access),
     "DRM acceptance Session Event Source registration failed");

  Acceptance_State.initialize
    (app, event_loop'unchecked_access, label);

  require_ok
    (Clair.Event_Loop.add_timer
       (self             => event_loop,
        interval         => Acceptance_State.FRAME_INTERVAL_MS,
        callback         => Acceptance_State.redraw_callback'access,
        callback_context => app'address,
        source           => timer_source),
     "DRM acceptance redraw timer registration failed");
  timer_live := True;

  require_ok
    (Clair.Event_Loop.run (event_loop),
     "DRM acceptance Event Loop failed");

  if Acceptance_State.callback_failed (app) or else
     Acceptance_State.update_count (app) /= Acceptance_State.FRAME_TARGET
  then
    raise Program_Error with
      "DRM redraw cadence did not complete the bounded frame target";
  end if;

  require_ok
    (Clair.Event_Loop.remove (event_loop, timer_source),
     "DRM acceptance redraw timer removal failed");
  timer_live := False;

  require_ok
    (Guiyom.Session.Event_Source.unregister (event_source),
     "DRM acceptance Session Event Source unregister failed");
  event_source_live := False;

  window.destroy;

  Guiyom.Session.finalize (session);
  session_live := False;

  declare
    diagnostics : constant Guiyom.Diagnostics.Snapshot :=
      session.get_diagnostics_snapshot;
  begin
    if diagnostics.display_backend_crash_count /= 0 or else
       diagnostics.display_callback_failure_count /= 0 or else
       diagnostics.display_notification_failure_count /= 0
    then
      raise Program_Error with
        "DRM acceptance observed backend callback/task diagnostics";
    end if;

    if not diagnostics.display_teardown.valid or else
       diagnostics.display_teardown.capture_failed or else
       not diagnostics.display_teardown.teardown_completed or else
       diagnostics.display_teardown.teardown_had_failure or else
       diagnostics.display_teardown.native_cleanup_code /= 0 or else
       diagnostics.display_teardown.flip_drain_result /= 0 or else
       not diagnostics.display_teardown.restore_attempted or else
       not diagnostics.display_teardown.restore_succeeded or else
       diagnostics.display_teardown.restore_result /= 0 or else
       diagnostics.display_teardown.unreleased_present
    then
      raise Program_Error with
        "DRM acceptance teardown or CRTC restoration diagnostics failed";
    end if;
  end;

  require_ok
    (DRM_Runtime.finalize (runtime_owner),
     "DRM Runtime finalization failed");
  runtime_live := False;

  if not DRM_Runtime.is_empty (runtime_owner) then
    raise Program_Error with "DRM Runtime retained ownership after finalization";
  end if;

  require_ok
    (Clair.Event_Loop.finalize (event_loop),
     "DRM acceptance Event Loop finalization failed");

  -- No cleanup operation follows successful Event Loop finalization. Keep the
  -- final operator message from turning an output-device failure into a second
  -- finalization attempt through the outer exception handler.
  begin
    TIO.Put_Line
      ("[PASS] DRM startup, " & Natural'image (Acceptance_State.update_count (app)) &
       " redraw opportunities, shutdown, and CRTC restoration completed.");
  exception
    when others => null;
  end;
exception
  when error : others =>
    begin
      TIO.Put_Line
        (TIO.Standard_Error,
       "[FAIL] " & Ada.Exceptions.Exception_Information (error));
    exception when others => null; end;
    cleanup;
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Guiyom_DRM_Acceptance;
