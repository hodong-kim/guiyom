-- ============================================================================
-- main.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with run_standalone;
with Ada.Exceptions;
with Ada.Environment_Variables;
with Ada.Real_Time;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Clair.Event_Loop;
with Clair.Log;
with Clair.Status;
with Guiyom.Actions;
with Guiyom.Default_Runtime;
with Guiyom.Menus;
with Guiyom.Session;
with Guiyom.Session.Event_Source;
with Guiyom.Systray;
with Guiyom.Widget.Context_Menu;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Window;
with Guiyom_Demo;
with Guiyom_Demo_Native_Path;
with Guiyom.Widget;
with Guiyom.Widget.Demo_Tree_Audit;
with Ada.Command_Line;

procedure main
is
  procedure run_application is
    use type Clair.Status.Code;
    use type Guiyom.Default_Runtime.Runtime_Access;

    reference_requested : Boolean := False;
    reference_text_probe : Boolean := False;
    dense_reference_requested : Boolean := False;
    reference_mode : Guiyom_Demo.Reference_Basic_Mode := Guiyom_Demo.Raw_Basic;

    observation_mode : Guiyom.Widget.Demo_Tree_Audit.Observation_Mode :=
      Guiyom.Widget.Demo_Tree_Audit.Functional_Only;
    status                       : Clair.Status.Code;
    event_source                 : Guiyom.Session.Event_Source.Context;
    main_loop_initialized        : Boolean := False;
    runtime_initialized          : Boolean := False;
    session_initialized          : Boolean := False;
    event_source_registered      : Boolean := False;
    file_dialog_shutdown_started : Boolean := False;
    active_dialog_to_destroy     : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    cleanup_completed            : Boolean := False;

    procedure require_ok
      (result  : Clair.Status.Code;
       message : String) is
    begin
      if result /= Clair.Status.OK then
        raise Program_Error with message & ": " & result'image;
      end if;
    end require_ok;

    procedure observe_reference_text is
      use type Ada.Real_Time.Time;
      use type Guiyom.Scale_Set;
      use type Guiyom.Size;

      function trimmed (value : String) return String is
        (Ada.Strings.Fixed.Trim (value, Ada.Strings.Both));
    begin
      for phase in 1 .. 2 loop
        declare
          dpi : constant Positive := (if phase = 1 then 96 else 192);
          target : constant Guiyom.Scale_Set :=
            (display_scale => (1, 1),
             text_scale_factor => (if phase = 1 then (1, 1) else (2, 1)),
             font_scale => (if phase = 1 then (1, 1) else (2, 1)));
          deadline : constant Ada.Real_Time.Time :=
            Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10);
          observed : Guiyom.Optional_Client_Size;
          scales : Guiyom.Scale_Set;
          dispatched : Boolean;
          iteration_status : Clair.Status.Code;
        begin
          loop
            if Guiyom_Demo.app.close_requested then
              return;
            end if;
            if Ada.Real_Time.Clock >= deadline then
              raise Program_Error with
                "Reference text probe native observation timeout";
            end if;
            -- Public getters return copied values and release their leases.
            observed := Guiyom_Demo.app.win.get_observed_client_size;
            scales := Guiyom_Demo.app.win.get_scales;
            if Guiyom_Demo.app.close_requested then
              return;
            end if;
            if observed.present and then
               observed.value = (width => 800, height => 600) and then
               scales = target
            then
              -- This witnesses delivered native state, not completed paint.
              Ada.Text_IO.Put_Line
                ("DD03_REFERENCE_TEXT|" & trimmed (dpi'Image) &
                 "|" & trimmed (observed.value.width'Image) &
                 "|" & trimmed (observed.value.height'Image) &
                 "|" & trimmed (scales.display_scale.numerator'Image) &
                 "|" & trimmed (scales.display_scale.denominator'Image) &
                 "|" & trimmed (scales.text_scale_factor.numerator'Image) &
                 "|" & trimmed (scales.text_scale_factor.denominator'Image) &
                 "|" & trimmed (scales.font_scale.numerator'Image) &
                 "|" & trimmed (scales.font_scale.denominator'Image));
              Ada.Text_IO.Flush;
              exit;
            end if;
            -- Ten milliseconds bounds the native wait, not arbitrary callback
            -- execution. The owned supervisor supplies the process watchdog.
            iteration_status := Clair.Event_Loop.iterate
              (Guiyom_Demo.app.main_loop, timeout => 10,
               dispatched => dispatched);
            require_ok (iteration_status,
              "Reference text probe native event failure");
            if Guiyom_Demo.app.close_requested then
              return;
            end if;
          end loop;
        end;
      end loop;
    end observe_reference_text;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      -- Systray callbacks can reference demo state.  Do not release any target
      -- storage until callback admission has been closed successfully.
      if Guiyom_Demo.app.systray_ready then
        declare
          tray_status : constant Clair.Status.Code :=
            Guiyom.Systray.finalize (Guiyom_Demo.app.systray);
        begin
          if tray_status /= Clair.Status.OK then
            Clair.Log.error ("Guiyom demo systray finalization failed");
            raise Program_Error with
              "Guiyom demo cannot release systray callback targets";
          end if;
          Guiyom_Demo.app.systray_ready := False;
        end;
      end if;

      -- begin_shutdown transfers the active non-owning dialog Handle exactly
      -- once.  Keep that Handle in cleanup state so an interrupted destroy does
      -- not lose the only application-side retry reference.
      if not file_dialog_shutdown_started then
        Guiyom_Demo.app.file_dialog_activity.begin_shutdown
          (active_dialog_to_destroy);
        file_dialog_shutdown_started := True;
      end if;

      if not active_dialog_to_destroy.is_null then
        begin
          Guiyom.Widget.Window.destroy (active_dialog_to_destroy);
        exception
          when others =>
            Guiyom_Demo.app.file_dialog_activity.wait_for_callbacks;
            raise;
        end;
      end if;
      Guiyom_Demo.app.file_dialog_activity.wait_for_callbacks;

      -- Event_Source borrows both Session and Event Loop until unregister.
      -- A failed unregister is therefore a hard stop for this cleanup attempt.
      if event_source_registered then
        declare
          remove_status : Clair.Status.Code;
        begin
          remove_status := Guiyom.Session.Event_Source.unregister (event_source);
          if remove_status /= Clair.Status.OK then
            Clair.Log.error ("Guiyom demo event source removal failed");
            raise Program_Error with
              "Guiyom demo cannot release Session Event Source";
          end if;
          event_source_registered := False;
        exception
          when error : others =>
            begin
              Clair.Log.error ("Guiyom demo retained Event Source: " &
                Ada.Exceptions.Exception_Information (error));
            exception when others => null; end;
            GNAT.OS_Lib.OS_Exit (1);
        end;
      end if;

      declare
        use type Guiyom.Widget.Scroll.Close_Result;
        result : Guiyom.Widget.Scroll.Close_Result;
      begin
        Guiyom_Demo.app.manual_scroll.close_observers (result);
        if result /= Guiyom.Widget.Scroll.Completed then
          raise Program_Error with "Guiyom demo Scroll observers are still active";
        end if;
      end;

      Guiyom.Widget.Context_Menu.detach (Guiyom_Demo.app.ctx_menu_attachment);

      if not Guiyom_Demo.app.win.is_null then
        Guiyom.Widget.Window.destroy (Guiyom_Demo.app.win);
      end if;

      Guiyom.Menus.destroy (Guiyom_Demo.app.preview_menu);
      Guiyom.Menus.destroy (Guiyom_Demo.app.ctx_menu);
      Guiyom.Menus.destroy (Guiyom_Demo.app.top_model);
      Guiyom.Actions.release (Guiyom_Demo.app.demo_action);

      if session_initialized then
        Guiyom.Session.finalize (Guiyom_Demo.app.session);
        session_initialized := False;
      end if;

      if runtime_initialized then
        declare
          runtime_status : constant Clair.Status.Code :=
            Guiyom.Default_Runtime.finalize (Guiyom_Demo.app.runtime_owner);
        begin
          if runtime_status /= Clair.Status.OK then
            Clair.Log.error ("Guiyom demo Runtime finalization failed");
            raise Program_Error with
              "Guiyom demo Runtime finalization failed";
          end if;
          Guiyom_Demo.app.runtime := null;
          runtime_initialized := False;
        end;
      end if;

      if main_loop_initialized then
        declare
          finalize_status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (Guiyom_Demo.app.main_loop);
        begin
          if finalize_status /= Clair.Status.OK then
            Clair.Log.error ("Guiyom demo event loop finalization failed");
            raise Program_Error with
              "Guiyom demo Event Loop finalization failed";
          end if;
          main_loop_initialized := False;
        end;
      end if;

      cleanup_completed := True;
    end cleanup;
  begin
    for index in 1 .. Ada.Command_Line.Argument_Count loop
      if Ada.Command_Line.Argument(index) = "--dd03-reference-basic-raw" or else
         Ada.Command_Line.Argument(index) = "--dd03-reference-basic-idiomatic"
      then
        if Ada.Command_Line.Argument_Count /= 1 then
          raise Program_Error with "A BASIC reference mode must be used alone";
        end if;
        reference_requested := True;
        if Ada.Command_Line.Argument(index) = "--dd03-reference-basic-idiomatic" then
          reference_mode := Guiyom_Demo.Idiomatic_Basic;
        end if;
      elsif Ada.Command_Line.Argument(index) = "--dd03-reference-dense-raw" or else
            Ada.Command_Line.Argument(index) = "--dd03-reference-dense-idiomatic"
      then
        if Ada.Command_Line.Argument_Count /= 1 then
          raise Program_Error with "A DENSE reference mode must be used alone";
        end if;
        reference_requested := True;
        dense_reference_requested := True;
        if Ada.Command_Line.Argument(index) = "--dd03-reference-dense-idiomatic" then
          reference_mode := Guiyom_Demo.Idiomatic_Basic;
        end if;
      end if;
    end loop;
    if Ada.Environment_Variables.Exists ("GUIYOM_DD03_REFERENCE_TEXT_PROBE") then
      if Ada.Environment_Variables.Value ("GUIYOM_DD03_REFERENCE_TEXT_PROBE") /=
           "200" or else not reference_requested
      then
        raise Program_Error with
          "Reference text probe requires value 200 and one reference flag";
      end if;
      reference_text_probe := True;
    end if;
    Guiyom_Demo.app.asset_directory :=
      Guiyom_Demo_Native_Path.asset_directory;
    status := Clair.Event_Loop.initialize (Guiyom_Demo.app.main_loop);
    require_ok (status, "Guiyom demo Event Loop initialization failed");
    main_loop_initialized := True;

    status := Guiyom.Default_Runtime.initialize (Guiyom_Demo.app.runtime_owner);
    require_ok (status, "Guiyom demo Runtime initialization failed");
    runtime_initialized := True;
    Guiyom_Demo.app.runtime :=
      Guiyom.Default_Runtime.get_runtime (Guiyom_Demo.app.runtime_owner);
    if Guiyom_Demo.app.runtime = null then
      raise Program_Error with "Guiyom demo Runtime owner returned null";
    end if;

    Guiyom.Session.initialize
      (Guiyom_Demo.app.session, Guiyom_Demo.app.runtime.all);
    session_initialized := True;

    if reference_requested then
      if dense_reference_requested then
        Guiyom_Demo.build_reference_dense (reference_mode);
      else
        Guiyom_Demo.build_reference_basic (reference_mode);
      end if;
    else
      Guiyom_Demo.build_window;
    end if;

    -- Explicit Demo-only inventory mode: capture the live constructed tree,
    -- settle the ordinary owners and do not start the GUI event loop.
    if Ada.Command_Line.Argument_Count = 1 and then
      Ada.Command_Line.Argument(1) = "--dd08-tree-audit"
    then
      Guiyom.Widget.Demo_Tree_Audit.print
        (Guiyom.Widget.Widget_Access(Guiyom_Demo.app.main_layout),
         Guiyom_Demo.app.pages);
      cleanup;
      return;
    end if;

    if Ada.Command_Line.Argument_Count = 1 and then
      (Ada.Command_Line.Argument(1) = "--dd08-admission-probe" or else
       Ada.Command_Line.Argument(1) = "--dd08-demo-cpu-probe" or else
       Ada.Command_Line.Argument(1) = "--dd08-demo-retained-probe" or else
       Ada.Command_Line.Argument(1) = "--dd08-demo-transition-probe" or else
       Ada.Command_Line.Argument(1) = "--dd08-demo-transition-campaign" or else
       Ada.Command_Line.Argument(1) = "--dd08-demo-transition-cpu-probe" or else
       Ada.Command_Line.Argument(1) = "--dd08-demo-transition-retained-probe")
    then
      if Ada.Command_Line.Argument(1) = "--dd08-demo-cpu-probe" then
        observation_mode := Guiyom.Widget.Demo_Tree_Audit.Caller_CPU;
      elsif Ada.Command_Line.Argument(1) = "--dd08-demo-retained-probe" then
        observation_mode := Guiyom.Widget.Demo_Tree_Audit.Requested_Live;
      elsif Ada.Command_Line.Argument(1) = "--dd08-demo-transition-probe" then
        observation_mode := Guiyom.Widget.Demo_Tree_Audit.Native_Transitions;
      elsif Ada.Command_Line.Argument(1) = "--dd08-demo-transition-campaign" then
        observation_mode := Guiyom.Widget.Demo_Tree_Audit.Native_Campaign;
      elsif Ada.Command_Line.Argument(1) = "--dd08-demo-transition-cpu-probe" then
        observation_mode := Guiyom.Widget.Demo_Tree_Audit.Transition_CPU;
      elsif Ada.Command_Line.Argument(1) = "--dd08-demo-transition-retained-probe" then
        observation_mode := Guiyom.Widget.Demo_Tree_Audit.Transition_Retained;
      end if;
      -- Registration failure can retain a source; ordinary cleanup owns it.
      event_source_registered := True;
      status := Guiyom.Session.Event_Source.register
        (self       => event_source,
         event_loop => Guiyom_Demo.app.main_loop'unchecked_access,
         session    => Guiyom_Demo.app.session'unchecked_access);
      require_ok(status, "Demo admission probe Event Source registration failed");
      Guiyom.Widget.Demo_Tree_Audit.probe_admission(observation_mode);
      cleanup;
      Guiyom.Widget.Demo_Tree_Audit.observations_closed(observation_mode);
      return;
    end if;

    event_source_registered := True; -- Cleanup obligation includes failed registration.
    status := Guiyom.Session.Event_Source.register
      (self       => event_source,
       event_loop => Guiyom_Demo.app.main_loop'unchecked_access,
       session    => Guiyom_Demo.app.session'unchecked_access);
    require_ok (status, "Guiyom demo Event Source registration failed");

    if reference_text_probe then
      observe_reference_text;
      if Guiyom_Demo.app.close_requested then
        -- Preserve a real close received by iterate before run starts.
        -- Missing observation markers make this a cancelled qualification.
        cleanup;
        return;
      end if;
    end if;
    status := Clair.Event_Loop.run (Guiyom_Demo.app.main_loop);
    cleanup;
    require_ok (status, "Guiyom demo Event Loop run failed");
  exception
    when failure : others =>
      begin
        Clair.Log.error ("Guiyom demo failed: " &
          Ada.Exceptions.Exception_Information (failure));
      exception when others => null; end;
      begin
        cleanup;
      exception
        when cleanup_failure : others =>
          begin
            Clair.Log.error
              ("Guiyom demo cleanup failed: " &
               Ada.Exceptions.Exception_Information (cleanup_failure));
          exception when others => null; end;
          if event_source_registered then
            GNAT.OS_Lib.OS_Exit (1);
          end if;
      end;
      raise;
  end run_application;
begin
  run_standalone (run_application'access);
end main;
