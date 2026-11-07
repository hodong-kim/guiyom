-- ============================================================================
-- wayland_clipboard_acceptance.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with Clair.Status;
with Guiyom.Clipboard;
with Guiyom.Diagnostics;
with Guiyom.Events;
with Guiyom.Display.Wayland;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Runtime.Default_Generic;
with Guiyom.Session;
with Guiyom.Session.Wayland_Clipboard_Acceptance;
with Guiyom.Widget;
with Guiyom.Widget.Label;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Wayland_Clipboard_Acceptance;
with Interfaces.C;
with System;
with Wayland_Clipboard_Acceptance_State;

procedure Wayland_Clipboard_Acceptance is

  package Wayland_Runtime is new Guiyom.Runtime.Default_Generic
    (Backend_Provider_Owner => Guiyom.Display.Wayland.Provider_Owner,
     create_provider        => Guiyom.Display.Wayland.create_provider,
     get_provider           => Guiyom.Display.Wayland.get_provider,
     destroy_provider       => Guiyom.Display.Wayland.destroy_provider,
     Rendering_Profile_Owner     => Guiyom.Rendering_Profile.Skia.Owner,
     create_rendering_profile    => Guiyom.Rendering_Profile.Skia.create_profile,
     get_rendering_profile       => Guiyom.Rendering_Profile.Skia.get_profile,
     destroy_rendering_profile   => Guiyom.Rendering_Profile.Skia.destroy_profile,
     rendering_profile_is_empty  => Guiyom.Rendering_Profile.Skia.is_empty);

  package Acceptance_State renames Wayland_Clipboard_Acceptance_State;
  package TIO renames Ada.Text_IO;
  package Window_Acceptance renames
    Guiyom.Widget.Window.Wayland_Clipboard_Acceptance;

  use type Ada.Real_Time.Time;
  use type Ada.Real_Time.Time_Span;
  use type Clair.Status.Code;
  use type Guiyom.Diagnostics.Counter;
  use type Guiyom.Clipboard.Completion_Result;
  use type Guiyom.Clipboard.Submission_Result;
  use type Interfaces.C.int;
  use type Interfaces.C.size_t;
  use type Interfaces.C.unsigned;
  use type System.Address;
  use type Wayland_Runtime.Runtime_Access;

  PEER_PROGRESS_PENDING  : constant Interfaces.C.int := 0;
  PEER_PROGRESS_COMPLETE : constant Interfaces.C.int := 1;

  probe : aliased Acceptance_State.Probe;

  function peer_create return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_acceptance_peer_create";

  procedure peer_destroy (peer : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_acceptance_peer_destroy";

  function peer_pump
    (peer       : System.Address;
     timeout_ms : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_acceptance_peer_pump";

  function peer_is_closed (peer : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_acceptance_peer_is_closed";

  function peer_has_keyboard_focus (peer : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_acceptance_peer_has_keyboard_focus";

  function peer_selection_change_count (peer : System.Address)
  return Interfaces.C.unsigned
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_selection_change_count";

  function peer_offer_count (peer : System.Address) return Interfaces.C.unsigned
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_offer_count";

  function peer_selection_offer_sequence (peer : System.Address)
  return Interfaces.C.unsigned
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_selection_offer_sequence";

  function peer_receive_offer_sequence (peer : System.Address)
  return Interfaces.C.unsigned
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_receive_offer_sequence";

  function peer_receive_selection_change_count (peer : System.Address)
  return Interfaces.C.unsigned
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_receive_selection_change_count";

  function peer_receive_mime_rank (peer : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_receive_mime_rank";

  function peer_arm_selection
    (peer   : System.Address;
     text   : System.Address;
     length : Interfaces.C.size_t) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_arm_selection";

  function peer_selection_applied (peer : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_selection_applied";

  function peer_source_cancelled (peer : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_source_cancelled";

  function peer_begin_receive (peer : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_begin_receive";

  function peer_receive_progress (peer : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_receive_progress";

  function peer_receive_data (peer : System.Address) return System.Address
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_receive_data";

  function peer_receive_length (peer : System.Address) return Interfaces.C.size_t
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_receive_length";

  procedure peer_receive_release (peer : System.Address)
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_receive_release";

  function peer_receive_and_close (peer : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_receive_and_close";

  function peer_begin_stalled_receive (peer : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_acceptance_peer_begin_stalled_receive";

  procedure fail (message : String) is
  begin
    raise Program_Error with message;
  end fail;

  procedure require_submission
    (result  : Guiyom.Clipboard.Submission_Result;
     context : String) is
  begin
    if result /= Guiyom.Clipboard.Submission_Accepted then
      fail (context & ": " & result'image);
    end if;
  end require_submission;

  procedure process_once
    (session : in out Guiyom.Session.Context;
     peer    : System.Address;
     delay_ms : Interfaces.C.int := 5) is
  begin
    Guiyom.Session.Wayland_Clipboard_Acceptance.process_opportunity (session);
    if peer /= System.NULL_ADDRESS then
      if peer_pump (peer, delay_ms) /= 0 then
        fail ("external Wayland peer dispatch failed");
      end if;
      if peer_is_closed (peer) /= 0 then
        fail ("external Wayland peer window was closed before acceptance completed");
      end if;
    end if;
  end process_once;

  procedure process_for
    (session : in out Guiyom.Session.Context;
     peer    : System.Address;
     span    : Duration)
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (span);
  begin
    while Ada.Real_Time.Clock < deadline loop
      process_once (session, peer);
    end loop;
  end process_for;

  procedure wait_for_peer_focus
    (session : in out Guiyom.Session.Context;
     peer    : System.Address;
     message : String)
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (60.0);
  begin
    while peer_has_keyboard_focus (peer) = 0 and then Ada.Real_Time.Clock < deadline loop
      process_once (session, peer);
    end loop;
    if peer_has_keyboard_focus (peer) = 0 then
      fail (message);
    end if;
  end wait_for_peer_focus;

  procedure wait_for_guiyom_focus
    (session : in out Guiyom.Session.Context;
     peer    : System.Address;
     window  : Guiyom.Widget.Window.Handle;
     message : String)
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (60.0);
  begin
    while not Window_Acceptance.is_focused (window) and then
          Ada.Real_Time.Clock < deadline
    loop
      process_once (session, peer);
    end loop;
    if not Window_Acceptance.is_focused (window) then
      fail (message);
    end if;
  end wait_for_guiyom_focus;

  procedure wait_client_press
    (session : in out Guiyom.Session.Context;
     peer    : System.Address;
     target  : Natural;
     message : String)
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (60.0);
  begin
    while probe.client_press_count < target and then
          Ada.Real_Time.Clock < deadline
    loop
      process_once (session, peer);
    end loop;
    if probe.client_press_count < target then
      fail (message);
    end if;
  end wait_client_press;

  procedure wait_changed
    (session : in out Guiyom.Session.Context;
     peer    : System.Address;
     target  : Natural;
     message : String)
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (60.0);
  begin
    while probe.changed_count < target and then Ada.Real_Time.Clock < deadline loop
      process_once (session, peer);
    end loop;
    if probe.changed_count < target then
      fail (message);
    end if;
  end wait_changed;

  procedure wait_peer_selection_change
    (session  : in out Guiyom.Session.Context;
     peer     : System.Address;
     baseline : Interfaces.C.unsigned;
     message  : String)
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (60.0);
  begin
    while peer_selection_change_count (peer) <= baseline and then
          Ada.Real_Time.Clock < deadline
    loop
      process_once (session, peer);
    end loop;
    if peer_selection_change_count (peer) <= baseline then
      fail (message);
    end if;
  end wait_peer_selection_change;

  procedure wait_peer_selection_applied
    (session : in out Guiyom.Session.Context;
     peer    : System.Address)
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (60.0);
  begin
    while peer_selection_applied (peer) = 0 and then
          Ada.Real_Time.Clock < deadline
    loop
      process_once (session, peer);
    end loop;
    if peer_selection_applied (peer) = 0 then
      fail ("external peer did not receive an input serial for set_selection");
    end if;
  end wait_peer_selection_applied;

  procedure request_and_require_text
    (session : in out Guiyom.Session.Context;
     peer    : System.Address;
     expected : String)
  is
    request  : Guiyom.Clipboard.Request_Id;
    result   : Guiyom.Clipboard.Submission_Result;
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
    unavailable_retries : Natural := 0;
    MAX_UNAVAILABLE_RETRIES : constant := 4;
  begin
    loop
      declare
        completion_baseline : constant Natural := probe.completion_count;
        changed_baseline    : constant Natural := probe.changed_count;
      begin
        Guiyom.Clipboard.request_text
          (session, Acceptance_State.on_completion'access, probe'address, request, result);
        require_submission (result, "Guiyom request_text admission failed");
        while probe.completion_count = completion_baseline and then
              Ada.Real_Time.Clock < deadline
        loop
          process_once (session, peer);
        end loop;
        if probe.completion_count = completion_baseline then
          fail ("Guiyom request_text did not complete within 5 seconds");
        end if;

        exit when probe.completion_result /=
          Guiyom.Clipboard.Completion_Unavailable;

        unavailable_retries := unavailable_retries + 1;
        if unavailable_retries > MAX_UNAVAILABLE_RETRIES then
          fail ("Guiyom clipboard remained unavailable across focus updates");
        end if;

        -- Wayland selection visibility is focus-scoped.  The owner-loss
        -- notification for the previous source may reach the Session before
        -- the selection offer sent immediately before keyboard focus.  A
        -- terminal Unavailable result is therefore retried only after a newer
        -- changed notification proves native selection state advanced.
        while probe.changed_count = changed_baseline and then
              Ada.Real_Time.Clock < deadline
        loop
          process_once (session, peer);
        end loop;
        if probe.changed_count = changed_baseline then
          fail ("Guiyom clipboard stayed unavailable without a newer selection change");
        end if;
      end;
    end loop;

    if probe.completion_result /= Guiyom.Clipboard.Completion_Text or else
       not probe.text_equals (expected)
    then
      TIO.Put_Line
        ("  diagnostic: completion=" & probe.completion_result'Image &
         " expected_length=" & Natural'Image (expected'length) &
         " received_length=" & Natural'Image (probe.completion_text_length) &
         " matches_guiyom_sentinel=" &
           Boolean'Image (probe.text_equals ("guiyom-native-roundtrip")));
      TIO.Flush;
      fail ("Guiyom did not receive the expected external clipboard text");
    end if;
  end request_and_require_text;

  procedure peer_receive_and_require
    (session            : in out Guiyom.Session.Context;
     peer               : System.Address;
     expected           : String;
     selection_baseline : Interfaces.C.unsigned;
     offer_baseline     : Interfaces.C.unsigned)
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
    progress : Interfaces.C.int := PEER_PROGRESS_PENDING;

    function mime_name (rank : Interfaces.C.int) return String is
    begin
      case rank is
        when 2 => return "text/plain;charset=utf-8";
        when 1 => return "text/plain";
        when others => return "<unknown>";
      end case;
    end mime_name;

    procedure report_receive_diagnostic
      (context           : String;
       received          : Interfaces.C.size_t;
       selected_mime     : String;
       receive_selection : Interfaces.C.unsigned;
       current_selection : Interfaces.C.unsigned;
       receive_offer     : Interfaces.C.unsigned;
       current_offer     : Interfaces.C.unsigned;
       offers_seen       : Interfaces.C.unsigned)
    is
    begin
      TIO.Put_Line
        ("  diagnostic: " & context &
         " expected=" & Natural'Image (expected'length) &
         " received=" & Interfaces.C.size_t'Image (received) &
         " mime=" & selected_mime);
      TIO.Put_Line
        ("  diagnostic: selection baseline=" &
         Interfaces.C.unsigned'Image (selection_baseline) &
         " at_receive=" & Interfaces.C.unsigned'Image (receive_selection) &
         " now=" & Interfaces.C.unsigned'Image (current_selection));
      TIO.Put_Line
        ("  diagnostic: offer baseline=" &
         Interfaces.C.unsigned'Image (offer_baseline) &
         " receive=" & Interfaces.C.unsigned'Image (receive_offer) &
         " current=" & Interfaces.C.unsigned'Image (current_offer) &
         " seen=" & Interfaces.C.unsigned'Image (offers_seen));
      TIO.Flush;
    end report_receive_diagnostic;
  begin
    if peer_begin_receive (peer) /= 0 then
      fail
        ("external peer could not request the Guiyom clipboard offer:" &
         " selection_baseline=" & Interfaces.C.unsigned'Image (selection_baseline) &
         " selection_now=" &
           Interfaces.C.unsigned'Image (peer_selection_change_count (peer)) &
         " offer_baseline=" & Interfaces.C.unsigned'Image (offer_baseline) &
         " current_offer=" &
           Interfaces.C.unsigned'Image (peer_selection_offer_sequence (peer)) &
         " offers_seen=" & Interfaces.C.unsigned'Image (peer_offer_count (peer)));
    end if;
    while progress = PEER_PROGRESS_PENDING and then Ada.Real_Time.Clock < deadline loop
      process_once (session, peer);
      progress := peer_receive_progress (peer);
    end loop;
    if progress /= PEER_PROGRESS_COMPLETE then
      declare
        received      : constant Interfaces.C.size_t := peer_receive_length (peer);
        selected_mime : constant String := mime_name (peer_receive_mime_rank (peer));
        receive_offer : constant Interfaces.C.unsigned :=
          peer_receive_offer_sequence (peer);
        receive_selection : constant Interfaces.C.unsigned :=
          peer_receive_selection_change_count (peer);
      begin
        report_receive_diagnostic
          (context           =>
             "receive incomplete progress=" & Interfaces.C.int'Image (progress),
           received          => received,
           selected_mime     => selected_mime,
           receive_selection => receive_selection,
           current_selection => peer_selection_change_count (peer),
           receive_offer     => receive_offer,
           current_offer     => peer_selection_offer_sequence (peer),
           offers_seen       => peer_offer_count (peer));
        peer_receive_release (peer);
        fail ("external peer did not complete Guiyom clipboard receive");
      end;
    end if;
    declare
      length             : constant Interfaces.C.size_t := peer_receive_length (peer);
      data               : constant System.Address := peer_receive_data (peer);
      receive_offer      : constant Interfaces.C.unsigned :=
        peer_receive_offer_sequence (peer);
      current_offer      : constant Interfaces.C.unsigned :=
        peer_selection_offer_sequence (peer);
      receive_selection  : constant Interfaces.C.unsigned :=
        peer_receive_selection_change_count (peer);
      current_selection  : constant Interfaces.C.unsigned :=
        peer_selection_change_count (peer);
      offers_seen        : constant Interfaces.C.unsigned := peer_offer_count (peer);
      selected_mime      : constant String := mime_name (peer_receive_mime_rank (peer));
    begin
      if length /= Interfaces.C.size_t (expected'length) or else
         (length > 0 and then data = System.NULL_ADDRESS)
      then
        report_receive_diagnostic
          (context           => "length mismatch",
           received          => length,
           selected_mime     => selected_mime,
           receive_selection => receive_selection,
           current_selection => current_selection,
           receive_offer     => receive_offer,
           current_offer     => current_offer,
           offers_seen       => offers_seen);
        peer_receive_release (peer);
        fail ("external peer received an unexpected clipboard length");
      end if;
      if length > 0 then
        declare
          subtype Raw_Text is String (1 .. Natural (length));
          value : Raw_Text;
          for value'address use data;
          pragma import (ada, value);
        begin
          if value /= expected then
            report_receive_diagnostic
              (context           => "byte mismatch",
               received          => length,
               selected_mime     => selected_mime,
               receive_selection => receive_selection,
               current_selection => current_selection,
               receive_offer     => receive_offer,
               current_offer     => current_offer,
               offers_seen       => offers_seen);
            peer_receive_release (peer);
            fail ("external peer received unexpected Guiyom clipboard bytes");
          end if;
        end;
      end if;
    end;
    peer_receive_release (peer);
  end peer_receive_and_require;

  procedure initialize_session
    (owner   : in out Wayland_Runtime.Owner;
     session : in out Guiyom.Session.Context)
  is
    status : Clair.Status.Code;
    runtime : Wayland_Runtime.Runtime_Access;
  begin
    status := Wayland_Runtime.initialize (owner);
    if status /= Clair.Status.OK then
      fail ("Wayland Runtime initialization failed: " & status'image);
    end if;
    runtime := Wayland_Runtime.get_runtime (owner);
    if runtime = null then
      fail ("Wayland Runtime owner returned null Runtime");
    end if;
    Guiyom.Session.initialize (session, runtime.all);
  end initialize_session;

  procedure finalize_session
    (owner   : in out Wayland_Runtime.Owner;
     session : in out Guiyom.Session.Context)
  is
    status : Clair.Status.Code;
  begin
    Guiyom.Session.finalize (session);
    status := Wayland_Runtime.finalize (owner);
    if status /= Clair.Status.OK or else not Wayland_Runtime.is_empty (owner) then
      fail ("Wayland Runtime finalization failed: " & status'image);
    end if;
  end finalize_session;

  procedure repeated_lifecycle is
  begin
    for iteration in 1 .. 3 loop
      declare
        owner   : Wayland_Runtime.Owner;
        session : Guiyom.Session.Context;
      begin
        initialize_session (owner, session);
        for opportunity in 1 .. 10 loop
          Guiyom.Session.Wayland_Clipboard_Acceptance.process_opportunity (session);
          delay 0.005;
        end loop;
        declare
          diagnostics : constant Guiyom.Diagnostics.Snapshot :=
            session.get_diagnostics_snapshot;
        begin
          if diagnostics.display_backend_crash_count /= 0 or else
             diagnostics.display_callback_failure_count /= 0
          then
            fail ("Wayland repeated lifecycle reported backend diagnostics");
          end if;
        end;
        finalize_session (owner, session);
      end;
      TIO.Put_Line ("  repeated lifecycle" & iteration'image & ": PASS");
    end loop;
  end repeated_lifecycle;

  owner               : Wayland_Runtime.Owner;
  session             : aliased Guiyom.Session.Context;
  window              : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  instruction         : Guiyom.Widget.Label.Label_Access := null;
  peer                : System.Address := System.NULL_ADDRESS;
  runtime_initialized : Boolean := False;
  session_initialized : Boolean := False;
  callback_installed  : Boolean := False;

  procedure cleanup is
  begin
    if callback_installed and then session_initialized then
      begin
        Guiyom.Clipboard.clear_changed_callback (session);
      exception
        when others => null;
      end;
      callback_installed := False;
    end if;
    if not window.is_null then
      begin
        window.destroy;
      exception
        when others => null;
      end;
    end if;
    if session_initialized then
      begin
        Guiyom.Session.finalize (session);
      exception
        when others => null;
      end;
      session_initialized := False;
    end if;
    if runtime_initialized then
      begin
        declare
          ignored : constant Clair.Status.Code := Wayland_Runtime.finalize (owner);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others => null;
      end;
      runtime_initialized := False;
    end if;
    if peer /= System.NULL_ADDRESS then
      peer_destroy (peer);
      peer := System.NULL_ADDRESS;
    end if;
  end cleanup;

begin
  TIO.Put_Line ("=== Guiyom native Wayland Clipboard acceptance ===");
  TIO.Put_Line ("Two windows will appear: Guiyom and Wayland Clipboard Peer.");
  TIO.Put_Line
    ("The raw peer has a dark in-window frame labelled WAYLAND CLIPBOARD PEER.");
  TIO.Put_Line
    ("A wrong-window click is ignored; click the requested window to continue.");

  declare
    status : constant Clair.Status.Code := Wayland_Runtime.initialize (owner);
    runtime : Wayland_Runtime.Runtime_Access;
  begin
    if status /= Clair.Status.OK then
      fail ("Wayland Runtime initialization failed: " & status'image);
    end if;
    runtime_initialized := True;
    runtime := Wayland_Runtime.get_runtime (owner);
    if runtime = null then
      fail ("Wayland Runtime owner returned null Runtime");
    end if;
    Guiyom.Session.initialize (session, runtime.all);
    session_initialized := True;
  end;

  window := Guiyom.Widget.Window.create
              (context             => session'unchecked_access,
               initial_client_size =>
                 (width  => Guiyom.Extent(520),
                  height => Guiyom.Extent(260)),
               title               => "Guiyom Wayland Clipboard Acceptance");
  instruction := Guiyom.Widget.Label.create
    ("GUIYOM TEST WINDOW - preparing native clipboard acceptance...");
  window.add_child (Guiyom.Widget.Widget_Access (instruction));
  window.set_visible (True);

  peer := peer_create;
  if peer = System.NULL_ADDRESS then
    fail ("unable to create independent native Wayland clipboard peer");
  end if;

  process_for (session, peer, 0.5);

  probe.reset;
  declare
    result      : Guiyom.Clipboard.Submission_Result;
    caller_text : String := "guiyom-native-roundtrip";
  begin
    Guiyom.Clipboard.set_changed_callback
      (session, Acceptance_State.on_changed'access, probe'address, result);
    require_submission (result, "changed callback registration failed");
    callback_installed := True;

    -- Drain any compositor selection notification that raced initial focus
    -- before using the changed count as evidence for serial-gated realization.
    process_for (session, peer, 0.25);
    probe.reset;

    Guiyom.Clipboard.set_text (session, caller_text, result);
    require_submission (result, "Guiyom set_text admission failed");

    -- Prove native ownership does not borrow caller storage: mutate the local
    -- buffer immediately and leave its scope before the external peer pastes.
    caller_text := [others => '#'];
    if caller_text (caller_text'first) /= '#' then
      fail ("caller text mutation did not take effect");
    end if;
  end;

  process_for (session, peer, 0.25);
  if probe.changed_count /= 0 then
    fail ("Wayland set_text realized before an input serial; rerun without early clicks");
  end if;

  instruction.add_listener
    (Guiyom.Events.Mouse_Button_Press, Acceptance_State.on_client_press'access,
     probe'address);
  instruction.set_text ("GUIYOM TEST WINDOW - Stage 1: click inside the white client area");
  TIO.Put_Line
    ("[1/6] Click inside the Guiyom client area once (not the titlebar/chrome).");
  wait_client_press
    (session, peer, 1,
     "Guiyom client area did not receive the requested native press");
  TIO.Put_Line ("  client-area input serial supplied: PASS");

  declare
    selection_baseline : constant Interfaces.C.unsigned :=
      peer_selection_change_count (peer);
    offer_baseline : constant Interfaces.C.unsigned := peer_offer_count (peer);
  begin
    instruction.set_text ("GUIYOM TEST WINDOW - Stage 2: click the peer window");
    TIO.Put_Line ("[2/6] Click the Wayland Clipboard Peer window.");
    wait_for_peer_focus
      (session, peer,
       "operator did not focus the Wayland Clipboard Peer within 60 seconds");
    wait_peer_selection_change
      (session, peer, selection_baseline,
       "external peer did not observe the Guiyom selection after focus transfer");
    peer_receive_and_require
      (session, peer, "guiyom-native-roundtrip",
       selection_baseline, offer_baseline);
  end;
  TIO.Put_Line ("  external native paste from Guiyom: PASS");

  declare
    external_text : aliased constant String := "external-wayland-owner";
  begin
    if peer_arm_selection
         (peer, external_text (external_text'first)'address,
          Interfaces.C.size_t (external_text'length)) /= 0
    then
      fail ("external peer could not arm its clipboard source");
    end if;
  end;
  instruction.set_text ("GUIYOM TEST WINDOW - Stage 3: click the peer window again");
  TIO.Put_Line ("[3/6] Click the Wayland Clipboard Peer window once more to set its clipboard.");
  wait_peer_selection_applied (session, peer);

  declare
    baseline : constant Natural := probe.changed_count;
  begin
    instruction.set_text ("GUIYOM TEST WINDOW - Stage 4: click this window");
    TIO.Put_Line ("[4/6] Click the Guiyom window to return clipboard focus.");
    wait_for_guiyom_focus
      (session, peer, window,
       "operator did not focus the Guiyom test window within 60 seconds");
    wait_changed
      (session, peer, baseline + 1,
       "Guiyom did not observe the external Wayland selection change");
  end;
  request_and_require_text (session, peer, "external-wayland-owner");
  TIO.Put_Line ("  external set/change/read: PASS");

  declare
    result : Guiyom.Clipboard.Submission_Result;
  begin
    Guiyom.Clipboard.clear (session, result);
    require_submission (result, "conditional clear admission failed");
  end;
  process_for (session, peer, 0.25);
  if peer_source_cancelled (peer) /= 0 then
    fail ("Guiyom clear cancelled an external Wayland owner");
  end if;
  request_and_require_text (session, peer, "external-wayland-owner");
  TIO.Put_Line ("  conditional clear preserves external owner: PASS");

  declare
    large_text : constant String (1 .. 2 * 1024 * 1024) := [others => 'G'];
    result     : Guiyom.Clipboard.Submission_Result;
    baseline   : constant Natural := probe.changed_count;
  begin
    Guiyom.Clipboard.set_text (session, large_text, result);
    require_submission (result, "large Guiyom set_text admission failed");
    wait_changed
      (session, peer, baseline + 1,
       "large Guiyom selection did not realize with current input serial");
  end;

  declare
    baseline : constant Interfaces.C.unsigned := peer_selection_change_count (peer);
  begin
    instruction.set_text ("GUIYOM TEST WINDOW - Stage 5: click the peer window");
    TIO.Put_Line ("[5/6] Click the Wayland Clipboard Peer window for peer-close testing.");
    wait_for_peer_focus
      (session, peer,
       "operator did not focus the Wayland Clipboard Peer within 60 seconds");
    wait_peer_selection_change
      (session, peer, baseline,
       "external peer did not observe the large Guiyom selection");
  end;
  if peer_receive_and_close (peer) /= 0 then
    fail ("external peer could not request-and-close the Guiyom clipboard pipe");
  end if;
  process_for (session, peer, 0.5);
  declare
    diagnostics : constant Guiyom.Diagnostics.Snapshot :=
      session.get_diagnostics_snapshot;
  begin
    if diagnostics.display_backend_crash_count /= 0 or else
       diagnostics.display_callback_failure_count /= 0
    then
      fail ("peer-close transfer produced Wayland backend diagnostics");
    end if;
  end;
  TIO.Put_Line ("  paste peer close is bounded and non-fatal: PASS");

  if peer_begin_stalled_receive (peer) /= 0 then
    fail ("external peer could not start the stalled clipboard receive");
  end if;
  process_for (session, peer, 0.1);
  instruction.set_text ("GUIYOM TEST WINDOW - teardown during stalled transfer");
  TIO.Put_Line ("[6/6] Stalled transfer established; tearing Guiyom down now.");

  Guiyom.Clipboard.clear_changed_callback (session);
  callback_installed := False;
  window.destroy;
  declare
    started : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
    status  : Clair.Status.Code;
  begin
    Guiyom.Session.finalize (session);
    session_initialized := False;
    status := Wayland_Runtime.finalize (owner);
    runtime_initialized := False;
    if status /= Clair.Status.OK or else not Wayland_Runtime.is_empty (owner) then
      fail ("Wayland Runtime teardown failed during stalled transfer");
    end if;
    if Ada.Real_Time.Clock - started > Ada.Real_Time.To_Time_Span (5.0) then
      fail ("Wayland stalled-transfer teardown exceeded 5 seconds");
    end if;
  end;
  TIO.Put_Line ("  teardown during stalled transfer: PASS");

  peer_destroy (peer);
  peer := System.NULL_ADDRESS;

  repeated_lifecycle;
  TIO.Put_Line ("Result: [SUCCESS] Native Wayland Clipboard acceptance passed.");
exception
  when error : others =>
    TIO.Put_Line (TIO.Standard_Error, "Result: [FAILURE] " &
                  Ada.Exceptions.Exception_Information (error));
    cleanup;
    raise;
end Wayland_Clipboard_Acceptance;
