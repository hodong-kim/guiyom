-- ============================================================================
-- tests-clipboard.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Clipboard;
with Guiyom.Display;
with Guiyom.Display.Reference_Provider;
with Guiyom.Events;
with Guiyom.Protocol.Clipboard;
with Guiyom.Session;
with Guiyom.Session.Clipboard_Bridge;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Interfaces;
with System;
with System.Storage_Elements;
with System.Address_To_Access_Conversions;

package body Tests.Clipboard is

  use type Guiyom.Clipboard.Request_Id;
  use type Guiyom.Protocol.Clipboard.Completion_Result;
  use type Guiyom.Protocol.Clipboard.Request_Id;
  use type Guiyom.Protocol.Clipboard.Submission_Result;
  use type System.Storage_Elements.Integer_Address;

  subtype Probe_Id is Positive range 1 .. 2;
  type Count_Array is array (Probe_Id) of Natural;
  type Result_Array is array (Probe_Id) of
    Guiyom.Protocol.Clipboard.Completion_Result;
  type Text_Array is array (Probe_Id) of Ada.Strings.Unbounded.Unbounded_String;

  package Session_Conversions is new System.Address_To_Access_Conversions
    (Guiyom.Session.Context);

  protected Probe is
    procedure reset;
    procedure note_completion
      (id     : Probe_Id;
       result : Guiyom.Protocol.Clipboard.Completion_Result;
       text   : String);
    procedure note_changed (id : Probe_Id);
    procedure note_reentry
      (result : Guiyom.Protocol.Clipboard.Submission_Result);
    function completion_count (id : Probe_Id) return Natural;
    function changed_count (id : Probe_Id) return Natural;
    function completion_result (id : Probe_Id)
    return Guiyom.Protocol.Clipboard.Completion_Result;
    function text_equals (id : Probe_Id; text : String) return Boolean;
    function reentry_result return Guiyom.Protocol.Clipboard.Submission_Result;
  private
    completions : Count_Array := [others => 0];
    changes     : Count_Array := [others => 0];
    results     : Result_Array :=
      [others => Guiyom.Protocol.Clipboard.Completion_External_Failure];
    texts       : Text_Array;
    last_reentry : Guiyom.Protocol.Clipboard.Submission_Result :=
      Guiyom.Protocol.Clipboard.Submission_Closed;
  end Probe;

  protected body Probe is
    procedure reset is
    begin
      completions := [others => 0];
      changes     := [others => 0];
      results     :=
        [others => Guiyom.Protocol.Clipboard.Completion_External_Failure];
      for id in Probe_Id loop
        texts(id) := Ada.Strings.Unbounded.Null_Unbounded_String;
      end loop;
      last_reentry := Guiyom.Protocol.Clipboard.Submission_Closed;
    end reset;

    procedure note_completion
      (id     : Probe_Id;
       result : Guiyom.Protocol.Clipboard.Completion_Result;
       text   : String) is
    begin
      completions(id) := completions(id) + 1;
      results(id)     := result;
      texts(id)       := Ada.Strings.Unbounded.To_Unbounded_String (text);
    end note_completion;

    procedure note_changed (id : Probe_Id) is
    begin
      changes(id) := changes(id) + 1;
    end note_changed;

    procedure note_reentry
      (result : Guiyom.Protocol.Clipboard.Submission_Result) is
    begin
      last_reentry := result;
    end note_reentry;

    function completion_count (id : Probe_Id) return Natural is
    begin
      return completions(id);
    end completion_count;

    function changed_count (id : Probe_Id) return Natural is
    begin
      return changes(id);
    end changed_count;

    function completion_result (id : Probe_Id)
    return Guiyom.Protocol.Clipboard.Completion_Result is
    begin
      return results(id);
    end completion_result;

    function text_equals (id : Probe_Id; text : String) return Boolean is
    begin
      return Ada.Strings.Unbounded.To_String (texts(id)) = text;
    end text_equals;

    function reentry_result return Guiyom.Protocol.Clipboard.Submission_Result is
    begin
      return last_reentry;
    end reentry_result;
  end Probe;

  function probe_address (id : Probe_Id) return System.Address is
  begin
    return System.Storage_Elements.To_Address
      (System.Storage_Elements.Integer_Address(id));
  end probe_address;

  function decode_probe_id (data : System.Address) return Probe_Id is
    value : constant System.Storage_Elements.Integer_Address :=
      System.Storage_Elements.To_Integer (data);
  begin
    if value = 2 then
      return 2;
    end if;
    return 1;
  end decode_probe_id;

  procedure on_completion
    (result    : Guiyom.Protocol.Clipboard.Completion_Result;
     text      : String;
     user_data : System.Address) is
  begin
    Probe.note_completion (decode_probe_id (user_data), result, text);
  end on_completion;

  procedure on_completion_reentrant
    (result    : Guiyom.Protocol.Clipboard.Completion_Result;
     text      : String;
     user_data : System.Address)
  is
    session : constant Session_Conversions.Object_Pointer :=
      Session_Conversions.To_Pointer (user_data);
    submission : Guiyom.Protocol.Clipboard.Submission_Result;
  begin
    Probe.note_completion (1, result, text);
    Guiyom.Session.Clipboard_Bridge.set_text
      (session.all, "from-callback", submission);
    Probe.note_reentry (submission);
  end on_completion_reentrant;

  procedure on_changed (user_data : System.Address) is
  begin
    Probe.note_changed (decode_probe_id (user_data));
  end on_changed;

  procedure drive_until_completion
    (session : in out Guiyom.Session.Context;
     id      : Probe_Id;
     target  : Natural := 1) is
  begin
    for attempt in 1 .. 500 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when Probe.completion_count (id) >= target;
      delay 0.001;
    end loop;
  end drive_until_completion;

  procedure drive_until_changed
    (session : in out Guiyom.Session.Context;
     id      : Probe_Id;
     target  : Natural := 1) is
  begin
    for attempt in 1 .. 500 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when Probe.changed_count (id) >= target;
      delay 0.001;
    end loop;
  end drive_until_changed;

  procedure test_text_roundtrip_and_clear
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : Guiyom.Session.Context;
    initialized : Boolean := False;
    result      : Guiyom.Protocol.Clipboard.Submission_Result;
    request     : Guiyom.Protocol.Clipboard.Request_Id;
    caps        : Guiyom.Protocol.Clipboard.Capabilities;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;

    caps := Guiyom.Session.Clipboard_Bridge.capabilities (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       caps.text_read and then caps.text_write and then caps.clear and then
       caps.change_notifications and then
       caps.max_text_bytes = Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES,
       "Session Clipboard bridge must retain the reference capability set.");

    Guiyom.Session.Clipboard_Bridge.set_changed_callback
      (session, on_changed'access, probe_address (1), result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "Changed callback registration must be accepted.");

    Guiyom.Session.Clipboard_Bridge.set_text (session, "alpha", result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "set_text must synchronously accept bounded Session-owned work.");
    drive_until_changed (session, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.changed_count (1) = 1,
       "Native set_text must return one changed observation through Session.");

    Guiyom.Session.Clipboard_Bridge.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted and then
       request /= Guiyom.Protocol.Clipboard.NO_REQUEST_ID,
       "request_text must publish one explicit accepted request identity.");
    drive_until_completion (session, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 1 and then
       Probe.completion_result (1) =
         Guiyom.Protocol.Clipboard.Completion_Text and then
       Probe.text_equals (1, "alpha"),
       "Accepted text read must complete once with the exact retained text.");

    Guiyom.Session.Clipboard_Bridge.clear (session, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "clear must be accepted independently of empty text.");
    drive_until_changed (session, 1, 2);

    Guiyom.Session.Clipboard_Bridge.request_text
      (session, on_completion'access, probe_address (1), request, result);
    drive_until_completion (session, 1, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted and then
       Probe.completion_count (1) = 2 and then
       Probe.completion_result (1) =
         Guiyom.Protocol.Clipboard.Completion_No_Text,
       "Cleared Clipboard must complete a later read as No_Text.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_text_roundtrip_and_clear;

  procedure test_changed_coalescing_and_callback_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : Guiyom.Session.Context;
    initialized : Boolean := False;
    result      : Guiyom.Protocol.Clipboard.Submission_Result;
    request     : Guiyom.Protocol.Clipboard.Request_Id;
    display     : access Guiyom.Display.Context'class;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);

    Guiyom.Session.Clipboard_Bridge.set_changed_callback
      (session, on_changed'access, probe_address (1), result);
    Guiyom.Display.Reference_Provider.replace_clipboard_from_external
      (display.all, "first");
    Guiyom.Display.Reference_Provider.replace_clipboard_from_external
      (display.all, "second");

    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.changed_count (1) = 0,
       "Display execution must not invoke application changed callbacks directly.");
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.changed_count (1) = 1,
       "Multiple native changes before Session processing must coalesce.");

    Guiyom.Session.Clipboard_Bridge.request_text
      (session, on_completion'access, probe_address (1), request, result);
    delay 0.010;
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 0,
       "Display-side read completion must remain pending until Session processing.");
    drive_until_completion (session, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_result (1) =
         Guiyom.Protocol.Clipboard.Completion_Text and then
       Probe.text_equals (1, "second"),
       "External-owner text must cross the reverse boundary without stale data.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_changed_coalescing_and_callback_boundary;

  procedure test_busy_cancel_and_teardown_terminalization
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : Guiyom.Session.Context;
    initialized : Boolean := False;
    result      : Guiyom.Protocol.Clipboard.Submission_Result;
    second      : Guiyom.Protocol.Clipboard.Submission_Result;
    request     : Guiyom.Protocol.Clipboard.Request_Id;
    other       : Guiyom.Protocol.Clipboard.Request_Id;
    display     : access Guiyom.Display.Context'class;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Display.Reference_Provider.pause_clipboard_processing (display.all);

    Guiyom.Session.Clipboard_Bridge.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Guiyom.Session.Clipboard_Bridge.request_text
      (session, on_completion'access, probe_address (1), other, second);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted and then
       second = Guiyom.Protocol.Clipboard.Submission_Busy and then
       other = Guiyom.Protocol.Clipboard.NO_REQUEST_ID,
       "The minimum slice must bound each Session to one outstanding read.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Clipboard_Bridge.cancel_request (session, request),
       "A still-pending request must accept cancellation.");
    drive_until_completion (session, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 1 and then
       Probe.completion_result (1) =
         Guiyom.Protocol.Clipboard.Completion_Cancelled,
       "Pending cancellation must produce exactly one terminal callback.");

    Guiyom.Display.Reference_Provider.resume_clipboard_processing (display.all);
    Guiyom.Display.Reference_Provider.pause_clipboard_processing (display.all);
    Guiyom.Session.Clipboard_Bridge.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "A completed cancellation must release request admission.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 2 and then
       Probe.completion_result (1) =
         Guiyom.Protocol.Clipboard.Completion_Cancelled,
       "Session teardown must terminalize an accepted pending read exactly once.");

    Guiyom.Session.Clipboard_Bridge.request_text
      (session, on_completion'access, probe_address (1), other, second);
    Clair.Test.Assertions.assert_true
      (reporter,
       second = Guiyom.Protocol.Clipboard.Submission_Closed and then
       other = Guiyom.Protocol.Clipboard.NO_REQUEST_ID and then
       Probe.completion_count (1) = 2,
       "A closed Session must reject stale Clipboard request admission without a callback.");

    Guiyom.Session.Clipboard_Bridge.set_text (session, "stale", second);
    Clair.Test.Assertions.assert_true
      (reporter,
       second = Guiyom.Protocol.Clipboard.Submission_Closed,
       "A closed Session must reject stale Clipboard writes.");
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_busy_cancel_and_teardown_terminalization;

  procedure test_multi_session_isolation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    a, b : Guiyom.Session.Context;
    a_initialized : Boolean := False;
    b_initialized : Boolean := False;
    result  : Guiyom.Protocol.Clipboard.Submission_Result;
    request : Guiyom.Protocol.Clipboard.Request_Id;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (a);
    a_initialized := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (b);
    b_initialized := True;

    Guiyom.Session.Clipboard_Bridge.set_text (a, "session-a", result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "Session A Clipboard write must be independently admitted.");
    Guiyom.Session.Clipboard_Bridge.set_text (b, "session-b", result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "Session B Clipboard write must be independently admitted.");

    Guiyom.Session.Clipboard_Bridge.request_text
      (a, on_completion'access, probe_address (1), request, result);
    Guiyom.Session.Clipboard_Bridge.request_text
      (b, on_completion'access, probe_address (2), request, result);

    for attempt in 1 .. 500 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (a);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (b);
      exit when Probe.completion_count (1) = 1 and then
                Probe.completion_count (2) = 1;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 1 and then
       Probe.completion_count (2) = 1 and then
       Probe.text_equals (1, "session-a") and then
       Probe.text_equals (2, "session-b"),
       "Independent Sessions must not cross Clipboard callbacks or retained text.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (b);
    b_initialized := False;
    Guiyom.Session.Reference_Runtime_Fixture.finalize (a);
    a_initialized := False;
  exception
    when others =>
      if b_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (b);
      end if;
      if a_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (a);
      end if;
      raise;
  end test_multi_session_isolation;

  procedure test_callback_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    result      : Guiyom.Protocol.Clipboard.Submission_Result;
    request     : Guiyom.Protocol.Clipboard.Request_Id;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;

    Guiyom.Session.Clipboard_Bridge.set_text (session, "before-callback", result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "Callback reentry setup write must be accepted.");

    Guiyom.Session.Clipboard_Bridge.request_text
      (session,
       on_completion_reentrant'access,
       session'address,
       request,
       result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "Callback reentry setup read must be accepted.");
    drive_until_completion (session, 1);

    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 1 and then
       Probe.text_equals (1, "before-callback") and then
       Probe.reentry_result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "Completion callback must reenter Clipboard after Session state is released.");

    Guiyom.Session.Clipboard_Bridge.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "A reentrant write must not retain read-request admission.");
    drive_until_completion (session, 1, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 2 and then
       Probe.completion_result (1) =
         Guiyom.Protocol.Clipboard.Completion_Text and then
       Probe.text_equals (1, "from-callback"),
       "Reentrant write must become the next observed Clipboard text.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_callback_reentry;

  procedure test_text_resource_limit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Local_String_Access is access String;
    procedure free_string is new Ada.Unchecked_Deallocation
      (Object => String,
       Name   => Local_String_Access);

    session     : Guiyom.Session.Context;
    initialized : Boolean := False;
    oversized   : Local_String_Access := null;
    result      : Guiyom.Protocol.Clipboard.Submission_Result;
    request     : Guiyom.Protocol.Clipboard.Request_Id;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;

    oversized := new String'
      (1 .. Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES + 1 => 'x');
    Guiyom.Session.Clipboard_Bridge.set_text (session, oversized.all, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Resource_Limit,
       "Text beyond the internal Clipboard budget must fail before admission.");
    free_string (oversized);

    Guiyom.Session.Clipboard_Bridge.set_text (session, "after-limit", result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Protocol.Clipboard.Submission_Accepted,
       "Resource-limit rejection must not corrupt later Clipboard admission.");
    Guiyom.Session.Clipboard_Bridge.request_text
      (session, on_completion'access, probe_address (1), request, result);
    drive_until_completion (session, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 1 and then
       Probe.completion_result (1) =
         Guiyom.Protocol.Clipboard.Completion_Text and then
       Probe.text_equals (1, "after-limit"),
       "Resource-limit rejection must leave no partially committed text.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if oversized /= null then
        free_string (oversized);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_text_resource_limit;

  procedure test_public_request_identity_exhaustion
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : Guiyom.Session.Context;
    initialized : Boolean := False;
    result      : Guiyom.Clipboard.Submission_Result;
    request     : Guiyom.Clipboard.Request_Id;
    exhausted   : Guiyom.Clipboard.Request_Id;
    display     : access Guiyom.Display.Context'class;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Display.Reference_Provider.pause_clipboard_processing (display.all);
    Guiyom.Session.Tester.set_clipboard_next_request_for_test
      (session, Interfaces.Unsigned_64'last);

    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       request /= Guiyom.Clipboard.NO_REQUEST_ID and then
       Guiyom.Clipboard.cancel_request (session, request),
       "The last nonzero Clipboard request identity must remain usable.");
    drive_until_completion (session, 1);

    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), exhausted, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Resource_Limit and then
       exhausted = Guiyom.Clipboard.NO_REQUEST_ID and then
       Probe.completion_count (1) = 1,
       "Clipboard request identity exhaustion must reject admission rather " &
       "than wrapping to a stale-authoritative sequence.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_public_request_identity_exhaustion;

  procedure test_public_request_token_is_stale_after_reinitialize
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : Guiyom.Session.Context;
    initialized : Boolean := False;
    result      : Guiyom.Clipboard.Submission_Result;
    old_request : Guiyom.Clipboard.Request_Id;
    new_request : Guiyom.Clipboard.Request_Id;
    display     : access Guiyom.Display.Context'class;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Display.Reference_Provider.pause_clipboard_processing (display.all);

    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), old_request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       old_request /= Guiyom.Clipboard.NO_REQUEST_ID and then
       Guiyom.Clipboard.cancel_request (session, old_request),
       "The first Session generation must publish and cancel its own request token.");
    drive_until_completion (session, 1);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;

    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Display.Reference_Provider.pause_clipboard_processing (display.all);
    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), new_request, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       new_request /= Guiyom.Clipboard.NO_REQUEST_ID and then
       new_request /= old_request,
       "A reinitialized Session must publish a distinct request token generation.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Clipboard.cancel_request (session, old_request),
       "A request token from the previous Session generation must be stale.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Clipboard.cancel_request (session, new_request),
       "The current Session generation must still accept its own request token.");
    drive_until_completion (session, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 1 and then
       Probe.completion_result (1) = Guiyom.Clipboard.Completion_Cancelled,
       "Current-generation cancellation must terminalize exactly once after reinitialize.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_public_request_token_is_stale_after_reinitialize;

  procedure test_public_request_owner_isolation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session_a : Guiyom.Session.Context;
    session_b : Guiyom.Session.Context;
    a_initialized : Boolean := False;
    b_initialized : Boolean := False;
    result_a : Guiyom.Clipboard.Submission_Result;
    result_b : Guiyom.Clipboard.Submission_Result;
    request_a : Guiyom.Clipboard.Request_Id;
    request_b : Guiyom.Clipboard.Request_Id;
    display_a : access Guiyom.Display.Context'class;
    display_b : access Guiyom.Display.Context'class;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session_a);
    a_initialized := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session_b);
    b_initialized := True;
    display_a := Guiyom.Session.Tester.get_display_for_test (session_a);
    display_b := Guiyom.Session.Tester.get_display_for_test (session_b);
    Guiyom.Display.Reference_Provider.pause_clipboard_processing (display_a.all);
    Guiyom.Display.Reference_Provider.pause_clipboard_processing (display_b.all);

    Guiyom.Clipboard.request_text
      (session_a, on_completion'access, probe_address (1), request_a, result_a);
    Guiyom.Clipboard.request_text
      (session_b, on_completion'access, probe_address (2), request_b, result_b);
    Clair.Test.Assertions.assert_true
      (reporter,
       result_a = Guiyom.Clipboard.Submission_Accepted and then
       result_b = Guiyom.Clipboard.Submission_Accepted and then
       request_a /= Guiyom.Clipboard.NO_REQUEST_ID and then
       request_b /= Guiyom.Clipboard.NO_REQUEST_ID and then
       request_a /= request_b,
       "Concurrent Sessions must publish distinct owner-bound Clipboard request tokens.");

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Clipboard.cancel_request (session_b, request_a) and then
       not Guiyom.Clipboard.cancel_request (session_a, request_b),
       "A Clipboard request token from another Session must not cancel current work.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Clipboard.cancel_request (session_a, request_a) and then
       Guiyom.Clipboard.cancel_request (session_b, request_b),
       "Each Session must still accept cancellation through its own request token.");
    drive_until_completion (session_a, 1);
    drive_until_completion (session_b, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 1 and then
       Probe.completion_count (2) = 1 and then
       Probe.completion_result (1) = Guiyom.Clipboard.Completion_Cancelled and then
       Probe.completion_result (2) = Guiyom.Clipboard.Completion_Cancelled,
       "Owner-correct cancellation must terminalize both independent requests exactly once.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session_b);
    b_initialized := False;
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session_a);
    a_initialized := False;
  exception
    when others =>
      if b_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session_b);
      end if;
      if a_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session_a);
      end if;
      raise;
  end test_public_request_owner_isolation;

  procedure test_public_callbacks_survive_event_queue_saturation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    filler : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    session     : Guiyom.Session.Context;
    initialized : Boolean := False;
    result      : Guiyom.Clipboard.Submission_Result;
    request     : Guiyom.Clipboard.Request_Id;
    display     : access Guiyom.Display.Context'class;
    saturated   : Boolean := False;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);

    Guiyom.Clipboard.set_changed_callback
      (session, on_changed'access, probe_address (1), result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Guiyom.Clipboard.Submission_Accepted,
       "Clipboard saturation fixture must register its public change callback.");

    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, filler, saturated);
    Clair.Test.Assertions.assert_true
      (reporter, saturated,
       "Clipboard saturation fixture must fill ordinary Session event admission.");
    Guiyom.Display.Reference_Provider.replace_clipboard_from_external
      (display.all, "saturated-change");
    Clair.Test.Assertions.assert_true
      (reporter, Probe.changed_count (1) = 0,
       "A saturated Session must retain change state instead of invoking the " &
       "application callback on the Display execution path.");
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter, Probe.changed_count (1) = 1,
       "The next existing Session opportunity must recover a Clipboard change " &
       "callback retained during queue saturation.");

    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, filler, saturated);
    -- Fix the internal identity before public admission so readiness can name
    -- this request without exposing the public opaque token representation.
    Guiyom.Session.Tester.set_clipboard_next_request_for_test (session, 41);
    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       saturated and then result = Guiyom.Clipboard.Submission_Accepted and then
       request /= Guiyom.Clipboard.NO_REQUEST_ID,
       "Clipboard read admission must remain independent of Session FIFO capacity.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.wait_for_clipboard_completion_for_test
         (session, 41),
       "The accepted exact Clipboard request must reach retained completion " &
       "within the bounded producer deadline while Session delivery stays saturated.");
    Clair.Test.Assertions.assert_true
      (reporter, Probe.completion_count (1) = 0,
       "A saturated Session must retain completion state without invoking the " &
       "application callback on the Display execution path.");
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count (1) = 1 and then
       Probe.completion_result (1) = Guiyom.Clipboard.Completion_Text and then
       Probe.text_equals (1, "saturated-change"),
       "The next existing Session opportunity must recover the exact Clipboard " &
       "completion retained during queue saturation.");

    Guiyom.Clipboard.clear_changed_callback (session);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then
        Guiyom.Clipboard.clear_changed_callback (session);
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_public_callbacks_survive_event_queue_saturation;

  procedure test_public_read_survives_display_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session      : Guiyom.Session.Context;
    initialized  : Boolean := False;
    result       : Guiyom.Clipboard.Submission_Result;
    request      : Guiyom.Clipboard.Request_Id;
    old_display  : access Guiyom.Display.Context'class;
    new_display  : access Guiyom.Display.Context'class;
    old_identity : Natural;
    new_identity : Natural;
    is_new       : Boolean := False;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    old_display := Guiyom.Session.Tester.get_display_for_test (session);
    old_identity :=
      Guiyom.Display.Reference_Provider.instance_identity (old_display.all);
    Guiyom.Display.Reference_Provider.pause_clipboard_processing
      (old_display.all);

    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       request /= Guiyom.Clipboard.NO_REQUEST_ID,
       "Public Clipboard read must be accepted before Display recovery.");

    Guiyom.Display.record_terminal_failure
      (old_display.all, Integer(Clair.Status.INTERNAL_ERROR), is_new);
    Clair.Test.Assertions.assert_true
      (reporter, is_new,
       "Clipboard recovery fixture must publish a fresh Display failure.");

    for attempt in 1 .. 1_500 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when Probe.completion_count (1) = 1;
      delay 0.002;
    end loop;

    new_display := Guiyom.Session.Tester.get_display_for_test (session);
    new_identity :=
      Guiyom.Display.Reference_Provider.instance_identity (new_display.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       new_identity /= old_identity and then
       Probe.completion_count (1) = 1 and then
       Probe.completion_result (1) = Guiyom.Clipboard.Completion_No_Text,
       "An accepted Clipboard read must survive Display replacement and " &
       "terminalize exactly once on the replacement generation.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_public_read_survives_display_recovery;

  procedure test_public_utf8_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    invalid_text : constant String :=
      String'(1 => Character'Val (16#C3#), 2 => '(');
    session     : Guiyom.Session.Context;
    initialized : Boolean := False;
    result      : Guiyom.Clipboard.Submission_Result;
    request     : Guiyom.Clipboard.Request_Id;
    display     : access Guiyom.Display.Context'class;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);

    Guiyom.Clipboard.set_text (session, invalid_text, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Invalid_Text,
       "Public Clipboard set_text must reject malformed UTF-8 before admission.");

    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), request, result);
    drive_until_completion (session, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       Probe.completion_result (1) = Guiyom.Clipboard.Completion_No_Text,
       "Rejected malformed UTF-8 must not partially commit Clipboard content.");

    Guiyom.Display.Reference_Provider.replace_clipboard_from_external
      (display.all, invalid_text);
    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), request, result);
    drive_until_completion (session, 1, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       Probe.completion_result (1) =
         Guiyom.Clipboard.Completion_External_Failure and then
       Probe.text_equals (1, ""),
       "Malformed UTF-8 from an external Clipboard owner must terminate as " &
       "external failure without exposing invalid text to the application.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_public_utf8_boundary;

  procedure test_public_surface
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : Guiyom.Session.Context;
    initialized : Boolean := False;
    result      : Guiyom.Clipboard.Submission_Result;
    request     : Guiyom.Clipboard.Request_Id;
    display     : access Guiyom.Display.Context'class;
  begin
    Probe.reset;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);

    Guiyom.Clipboard.set_changed_callback
      (session, on_changed'access, probe_address (1), result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted,
       "Public Clipboard change registration must be admitted.");

    Guiyom.Clipboard.set_text (session, "public-surface", result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted,
       "Public Clipboard set_text must admit copied Session-owned text.");
    drive_until_changed (session, 1);

    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       request /= Guiyom.Clipboard.NO_REQUEST_ID,
       "Public Clipboard request_text must return an explicit request identity.");
    drive_until_completion (session, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_result (1) = Guiyom.Clipboard.Completion_Text and then
       Probe.text_equals (1, "public-surface"),
       "Public Clipboard read must preserve exact text completion semantics.");

    Guiyom.Clipboard.clear_changed_callback (session);
    Guiyom.Clipboard.clear (session, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted,
       "Public Clipboard clear must remain distinct from empty text.");

    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), request, result);
    drive_until_completion (session, 1, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       Probe.completion_result (1) = Guiyom.Clipboard.Completion_No_Text,
       "Public Clipboard clear must become observable as no text.");

    Guiyom.Display.Reference_Provider.pause_clipboard_processing (display.all);
    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       Guiyom.Clipboard.cancel_request (session, request),
       "Public Clipboard cancellation must target the accepted request id.");
    drive_until_completion (session, 1, 3);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_result (1) = Guiyom.Clipboard.Completion_Cancelled,
       "Public Clipboard cancellation must terminalize through its callback.");
    Guiyom.Display.Reference_Provider.resume_clipboard_processing (display.all);

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;

    Guiyom.Clipboard.set_text (session, "closed", result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Closed,
       "Public Clipboard calls must reject a closed owning Session.");

    Guiyom.Clipboard.request_text
      (session, on_completion'access, probe_address (1), request, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Closed and then
       request = Guiyom.Clipboard.NO_REQUEST_ID and then
       Probe.completion_count (1) = 3,
       "Rejected public Clipboard reads must not schedule stale callbacks.");
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_public_surface;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard text roundtrip and clear",
       test_text_roundtrip_and_clear'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard changed coalescing and callback boundary",
       test_changed_coalescing_and_callback_boundary'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard bounded request cancellation and teardown",
       test_busy_cancel_and_teardown_terminalization'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard multi-Session isolation",
       test_multi_session_isolation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard completion callback reentry",
       test_callback_reentry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard text resource limit",
       test_text_resource_limit'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard public request identity exhaustion",
       test_public_request_identity_exhaustion'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard public request token stale after reinitialize",
       test_public_request_token_is_stale_after_reinitialize'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard public request owner isolation",
       test_public_request_owner_isolation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard public callbacks survive event queue saturation",
       test_public_callbacks_survive_event_queue_saturation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard public read survives Display recovery",
       test_public_read_survives_display_recovery'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard public UTF-8 boundary",
       test_public_utf8_boundary'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clipboard public Session-bound surface",
       test_public_surface'access);
  end run;

end Tests.Clipboard;
