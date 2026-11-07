-- ============================================================================
-- tests-xcb_clipboard.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Ada.Unchecked_Conversion;
with Ada.Unchecked_Deallocation;
with Clair.Test.Assertions;
with Guiyom.Clipboard;
with Guiyom.Bindings.XCB;
with Guiyom.Protocol.Clipboard;
with Guiyom.Session;
with Guiyom.Session.Clipboard_Bridge;
with Guiyom.Session.Tester;
with Guiyom.Session.XCB_Runtime_Fixture;
with Interfaces.C;
with Interfaces.C.Strings;
with System;
with System.Address_To_Access_Conversions;

package body Tests.XCB_Clipboard is

  package XCB_API renames Guiyom.Bindings.XCB;
  package US renames Ada.Strings.Unbounded;

  use type Guiyom.Clipboard.Completion_Result;
  use type Guiyom.Clipboard.Request_Id;
  use type Guiyom.Clipboard.Submission_Result;
  use type Interfaces.C.int;
  use type Interfaces.C.unsigned;
  use type Interfaces.C.unsigned_char;
  use type Interfaces.C.Strings.chars_ptr;
  use type System.Address;
    use type XCB_API.Generic_Error_Access;
  use type XCB_API.Get_Selection_Owner_Reply_Access;
  use type XCB_API.Intern_Atom_Reply_Access;
  use type XCB_API.Screen_Access;
  use type XCB_API.Setup_Access;

  protected Probe is
    procedure reset;
    procedure note_completion
      (result : Guiyom.Clipboard.Completion_Result;
       text   : String);
    procedure note_changed;
    function completion_count return Natural;
    function changed_count return Natural;
    function completion_result
    return Guiyom.Clipboard.Completion_Result;
    function text_equals (text : String) return Boolean;
  private
    completions : Natural := 0;
    changes     : Natural := 0;
    result      : Guiyom.Clipboard.Completion_Result :=
      Guiyom.Clipboard.Completion_External_Failure;
    text_value  : US.Unbounded_String;
  end Probe;

  protected body Probe is
    procedure reset is
    begin
      completions := 0;
      changes     := 0;
      result      := Guiyom.Clipboard.Completion_External_Failure;
      text_value  := US.Null_Unbounded_String;
    end reset;

    procedure note_completion
      (result : Guiyom.Clipboard.Completion_Result;
       text   : String) is
    begin
      completions := completions + 1;
      Probe.result := result;
      text_value := US.To_Unbounded_String (text);
    end note_completion;

    procedure note_changed is
    begin
      changes := changes + 1;
    end note_changed;

    function completion_count return Natural is
    begin
      return completions;
    end completion_count;

    function changed_count return Natural is
    begin
      return changes;
    end changed_count;

    function completion_result
    return Guiyom.Clipboard.Completion_Result is
    begin
      return result;
    end completion_result;

    function text_equals (text : String) return Boolean is
    begin
      return US.To_String (text_value) = text;
    end text_equals;
  end Probe;

  procedure on_completion
    (result    : Guiyom.Clipboard.Completion_Result;
     text      : String;
     user_data : System.Address)
  is
    pragma unreferenced (user_data);
  begin
    Probe.note_completion (result, text);
  end on_completion;

  procedure on_changed (user_data : System.Address) is
    pragma unreferenced (user_data);
  begin
    Probe.note_changed;
  end on_changed;

  procedure drive_until_completion
    (session : in out Guiyom.Session.Context;
     target  : Natural := 1) is
  begin
    for attempt in 1 .. 1_000 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when Probe.completion_count >= target;
      delay 0.001;
    end loop;
  end drive_until_completion;

  procedure drive_until_changed
    (session : in out Guiyom.Session.Context;
     target  : Natural := 1) is
  begin
    for attempt in 1 .. 1_000 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when Probe.changed_count >= target;
      delay 0.001;
    end loop;
  end drive_until_changed;

  type External_Peer is record
    conn           : XCB_API.Connection := XCB_API.NULL_CONNECTION;
    window         : Interfaces.C.unsigned := 0;
    clipboard_atom       : Interfaces.C.unsigned := 0;
    utf8_atom            : Interfaces.C.unsigned := 0;
    targets_atom         : Interfaces.C.unsigned := 0;
    incr_atom            : Interfaces.C.unsigned := 0;
    property_atom        : Interfaces.C.unsigned := 0;
    guiyom_property_atom : Interfaces.C.unsigned := 0;
  end record;

  function to_address is new Ada.Unchecked_Conversion
    (Source => XCB_API.Intern_Atom_Reply_Access,
     Target => System.Address);

  function to_chars_ptr is new Ada.Unchecked_Conversion
    (Source => System.Address,
     Target => Interfaces.C.Strings.chars_ptr);

  function intern_atom
    (conn : XCB_API.Connection;
     name : String) return Interfaces.C.unsigned
  is
    cookie : XCB_API.Intern_Atom_Cookie_T;
    reply  : XCB_API.Intern_Atom_Reply_Access := null;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    result : Interfaces.C.unsigned;
  begin
    cookie := XCB_API.xcb_intern_atom
      (conn, 0, Interfaces.C.unsigned_short(name'length),
       name (name'first)'address);
    reply := XCB_API.xcb_intern_atom_reply
      (conn, cookie, error_address'address);
    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      if reply /= null then
        XCB_API.free (to_address (reply));
      end if;
      raise Program_Error with "XCB Clipboard test: atom request failed";
    elsif reply = null then
      raise Program_Error with "XCB Clipboard test: missing atom reply";
    end if;

    result := reply.atom;
    XCB_API.free (to_address (reply));
    return result;
  end intern_atom;

  procedure require_cookie
    (conn    : XCB_API.Connection;
     cookie  : XCB_API.Void_Cookie_T;
     message : String)
  is
    error : constant XCB_API.Generic_Error_Access :=
      XCB_API.xcb_request_check (conn, cookie);
  begin
    if error /= null then
      XCB_API.free (error.all'address);
      raise Program_Error with message;
    end if;
  end require_cookie;

  procedure close_peer (peer : in out External_Peer) is
  begin
    if peer.conn /= XCB_API.NULL_CONNECTION then
      XCB_API.xcb_disconnect (peer.conn);
    end if;
    peer := (others => <>);
  end close_peer;

  procedure open_peer (peer : in out External_Peer) is
    screen_number : aliased Interfaces.C.int := 0;
    setup         : XCB_API.Setup_Access;
    iterator      : XCB_API.screen_iterator_t;
  begin
    close_peer (peer);
    peer.conn := XCB_API.xcb_connect
      (Interfaces.C.Strings.Null_Ptr, screen_number'access);
    if peer.conn = XCB_API.NULL_CONNECTION or else
       XCB_API.xcb_connection_has_error (peer.conn) /= 0
    then
      close_peer (peer);
      raise Program_Error with "XCB Clipboard test: peer connection failed";
    end if;

    setup := XCB_API.xcb_get_setup (peer.conn);
    if setup = null then
      close_peer (peer);
      raise Program_Error with "XCB Clipboard test: missing setup";
    end if;

    iterator := XCB_API.xcb_setup_roots_iterator (setup);
    for index in 1 .. Integer(screen_number) loop
      pragma unreferenced (index);
      XCB_API.xcb_screen_next (iterator);
    end loop;
    if iterator.data = null or else iterator.data.root = 0 then
      close_peer (peer);
      raise Program_Error with "XCB Clipboard test: missing screen";
    end if;

    peer.window := XCB_API.xcb_generate_id (peer.conn);
    require_cookie
      (peer.conn,
       XCB_API.xcb_create_window_checked
         (conn         => peer.conn,
          depth        => 0,
          wid          => peer.window,
          parent       => iterator.data.root,
          x            => 0,
          y            => 0,
          width        => 1,
          height       => 1,
          border_width => 0,
          class_type   => XCB_API.XCB_WINDOW_CLASS_INPUT_ONLY,
          visual       => 0,
          value_mask   => 0,
          value_list   => System.NULL_ADDRESS),
       "XCB Clipboard test: peer window creation failed");

    peer.clipboard_atom       := intern_atom (peer.conn, "CLIPBOARD");
    peer.utf8_atom            := intern_atom (peer.conn, "UTF8_STRING");
    peer.targets_atom         := intern_atom (peer.conn, "TARGETS");
    peer.incr_atom            := intern_atom (peer.conn, "INCR");
    peer.property_atom        := intern_atom (peer.conn, "_GUIYOM_TEST_CLIPBOARD");
    peer.guiyom_property_atom := intern_atom (peer.conn, "_GUIYOM_CLIPBOARD");
    if XCB_API.xcb_flush (peer.conn) <= 0 then
      close_peer (peer);
      raise Program_Error with "XCB Clipboard test: peer setup flush failed";
    end if;
  exception
    when others =>
      close_peer (peer);
      raise;
  end open_peer;

  procedure own_clipboard (peer : in out External_Peer) is
    owner_cookie : XCB_API.Get_Selection_Owner_Cookie_T;
    owner_reply  : XCB_API.Get_Selection_Owner_Reply_Access := null;
    error_address : aliased System.Address := System.NULL_ADDRESS;
  begin
    require_cookie
      (peer.conn,
       XCB_API.xcb_set_selection_owner_checked
         (peer.conn, peer.window, peer.clipboard_atom,
          XCB_API.XCB_TIME_CURRENT_TIME),
       "XCB Clipboard test: peer ownership request failed");
    if XCB_API.xcb_flush (peer.conn) <= 0 then
      raise Program_Error with "XCB Clipboard test: peer ownership flush failed";
    end if;

    owner_cookie := XCB_API.xcb_get_selection_owner
      (peer.conn, peer.clipboard_atom);
    owner_reply := XCB_API.xcb_get_selection_owner_reply
      (peer.conn, owner_cookie, error_address'address);
    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
      if owner_reply /= null then
        XCB_API.free (owner_reply.all'address);
        owner_reply := null;
      end if;
      raise Program_Error with "XCB Clipboard test: peer owner query failed";
    elsif owner_reply = null or else owner_reply.owner /= peer.window then
      if owner_reply /= null then
        XCB_API.free (owner_reply.all'address);
      end if;
      raise Program_Error with "XCB Clipboard test: peer ownership not retained";
    end if;
    XCB_API.free (owner_reply.all'address);
  end own_clipboard;

  function event_code (event : System.Address)
  return Interfaces.C.unsigned_char
  is
    header : XCB_API.generic_event_t;
    for header'address use event;
    pragma import (ada, header);
  begin
    return header.response_type and 16#7F#;
  end event_code;

  procedure send_selection_notify
    (peer     : External_Peer;
     request  : XCB_API.Selection_Request_Event_T;
     property : Interfaces.C.unsigned)
  is
    event : aliased XCB_API.Selection_Notify_Event_T :=
      (response_type => XCB_API.XCB_SELECTION_NOTIFY,
       pad0          => 0,
       sequence      => 0,
       time          => request.time,
       requestor     => request.requestor,
       selection     => request.selection,
       target        => request.target,
       property      => property);
  begin
    require_cookie
      (peer.conn,
       XCB_API.xcb_send_event_checked
         (peer.conn, 0, request.requestor, 0, event'address),
       "XCB Clipboard test: SelectionNotify send failed");
    if XCB_API.xcb_flush (peer.conn) <= 0 then
      raise Program_Error with "XCB Clipboard test: response flush failed";
    end if;
  end send_selection_notify;

  procedure respond_utf8
    (peer    : External_Peer;
     request : XCB_API.Selection_Request_Event_T;
     text    : String)
  is
    property : constant Interfaces.C.unsigned :=
      (if request.property = XCB_API.XCB_ATOM_NONE then request.target
       else request.property);
    data : constant System.Address :=
      (if text'length = 0 then System.NULL_ADDRESS
       else text (text'first)'address);
  begin
    require_cookie
      (peer.conn,
       XCB_API.xcb_change_property_checked
         (peer.conn, XCB_API.XCB_PROP_MODE_REPLACE,
          request.requestor, property, peer.utf8_atom, 8,
          Interfaces.C.unsigned(text'length), data),
       "XCB Clipboard test: UTF-8 response property failed");
    send_selection_notify (peer, request, property);
  end respond_utf8;

  procedure respond_targets
    (peer    : External_Peer;
     request : XCB_API.Selection_Request_Event_T)
  is
    property : constant Interfaces.C.unsigned :=
      (if request.property = XCB_API.XCB_ATOM_NONE then request.target
       else request.property);
    type Atom_List is array (Positive range <>) of aliased Interfaces.C.unsigned
      with convention => c;
    targets : aliased Atom_List := [peer.targets_atom, peer.utf8_atom];
  begin
    require_cookie
      (peer.conn,
       XCB_API.xcb_change_property_checked
         (peer.conn, XCB_API.XCB_PROP_MODE_REPLACE,
          request.requestor, property, XCB_API.XCB_ATOM_ATOM, 32,
          Interfaces.C.unsigned(targets'length), targets'address),
       "XCB Clipboard test: TARGETS response property failed");
    send_selection_notify (peer, request, property);
  end respond_targets;

  procedure respond_background_request
    (peer    : External_Peer;
     request : XCB_API.Selection_Request_Event_T) is
  begin
    if request.selection /= peer.clipboard_atom then
      send_selection_notify (peer, request, XCB_API.XCB_ATOM_NONE);
    elsif request.target = peer.targets_atom then
      respond_targets (peer, request);
    elsif request.target = peer.utf8_atom then
      respond_utf8 (peer, request, "external-peer-text");
    else
      send_selection_notify (peer, request, XCB_API.XCB_ATOM_NONE);
    end if;
  end respond_background_request;

  function wait_guiyom_selection_request (peer : External_Peer)
  return XCB_API.Selection_Request_Event_T
  is
    event_ptr : System.Address;
  begin
    for attempt in 1 .. 1_000 loop
      event_ptr := XCB_API.xcb_poll_for_event (peer.conn);
      if event_ptr /= System.NULL_ADDRESS then
        if event_code (event_ptr) = XCB_API.XCB_SELECTION_REQUEST then
          declare
            event : XCB_API.Selection_Request_Event_T;
            for event'address use event_ptr;
            pragma import (ada, event);
            result : constant XCB_API.Selection_Request_Event_T := event;
          begin
            XCB_API.free (event_ptr);
            event_ptr := System.NULL_ADDRESS;
            if result.selection = peer.clipboard_atom and then
               result.target = peer.utf8_atom and then
               result.property = peer.guiyom_property_atom
            then
              return result;
            end if;

            -- A real Wayland desktop may have an XWayland clipboard bridge
            -- asking this synthetic owner for data concurrently. Service those
            -- requests like an ordinary owner instead of mistaking the first
            -- SelectionRequest for Guiyom's own ConvertSelection transaction.
            respond_background_request (peer, result);
          end;
        else
          XCB_API.free (event_ptr);
          event_ptr := System.NULL_ADDRESS;
        end if;
      end if;
      delay 0.001;
    end loop;

    raise Program_Error with
      "XCB Clipboard test: Guiyom SelectionRequest timeout";
  end wait_guiyom_selection_request;

  procedure respond_malformed_type
    (peer    : External_Peer;
     request : XCB_API.Selection_Request_Event_T)
  is
    property : constant Interfaces.C.unsigned :=
      (if request.property = XCB_API.XCB_ATOM_NONE then request.target
       else request.property);
    data : aliased constant String := "bad";
  begin
    require_cookie
      (peer.conn,
       XCB_API.xcb_change_property_checked
         (peer.conn, XCB_API.XCB_PROP_MODE_REPLACE,
          request.requestor, property, XCB_API.XCB_ATOM_STRING, 8,
          Interfaces.C.unsigned(data'length), data (data'first)'address),
       "XCB Clipboard test: malformed response property failed");
    send_selection_notify (peer, request, property);
  end respond_malformed_type;

  procedure respond_incr
    (peer    : External_Peer;
     request : XCB_API.Selection_Request_Event_T)
  is
    property : constant Interfaces.C.unsigned :=
      (if request.property = XCB_API.XCB_ATOM_NONE then request.target
       else request.property);
    announced_bytes : aliased Interfaces.C.unsigned :=
      Interfaces.C.unsigned(Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES + 1);
  begin
    require_cookie
      (peer.conn,
       XCB_API.xcb_change_property_checked
         (peer.conn, XCB_API.XCB_PROP_MODE_REPLACE,
          request.requestor, property, peer.incr_atom, 32, 1,
          announced_bytes'address),
       "XCB Clipboard test: INCR response property failed");
    send_selection_notify (peer, request, property);
  end respond_incr;

  procedure request_peer_text
    (peer     : External_Peer;
     has_text : out Boolean;
     text     : out US.Unbounded_String)
  is
    event_ptr     : System.Address := System.NULL_ADDRESS;
    cookie        : XCB_API.Get_Property_Cookie_T;
    reply_address : System.Address := System.NULL_ADDRESS;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    value_address : System.Address;
    value_length  : Interfaces.C.int;
    notify        : XCB_API.Selection_Notify_Event_T :=
      (response_type => 0,
       pad0          => 0,
       sequence      => 0,
       time          => 0,
       requestor     => 0,
       selection     => 0,
       target        => 0,
       property      => 0);
    found_notify  : Boolean := False;
    package Reply_Conversions is new System.Address_To_Access_Conversions
      (XCB_API.Get_Property_Reply_T);
  begin
    has_text := False;
    text     := US.Null_Unbounded_String;
    ignore_delete : declare
      delete_cookie : constant XCB_API.Void_Cookie_T :=
        XCB_API.xcb_delete_property
          (peer.conn, peer.window, peer.property_atom);
      pragma unreferenced (delete_cookie);
    begin
      null;
    end ignore_delete;

    declare
      convert_cookie : constant XCB_API.Void_Cookie_T :=
        XCB_API.xcb_convert_selection
          (peer.conn, peer.window, peer.clipboard_atom, peer.utf8_atom,
           peer.property_atom, XCB_API.XCB_TIME_CURRENT_TIME);
      pragma unreferenced (convert_cookie);
    begin
      null;
    end;
    if XCB_API.xcb_flush (peer.conn) <= 0 then
      raise Program_Error with "XCB Clipboard test: peer read flush failed";
    end if;

    for attempt in 1 .. 1_000 loop
      event_ptr := XCB_API.xcb_poll_for_event (peer.conn);
      if event_ptr /= System.NULL_ADDRESS then
        if event_code (event_ptr) = XCB_API.XCB_SELECTION_NOTIFY then
          declare
            event : XCB_API.Selection_Notify_Event_T;
            for event'address use event_ptr;
            pragma import (ada, event);
          begin
            if event.requestor = peer.window and then
               event.selection = peer.clipboard_atom and then
               event.target = peer.utf8_atom
            then
              notify := event;
              found_notify := True;
              XCB_API.free (event_ptr);
              event_ptr := System.NULL_ADDRESS;
              exit;
            end if;
          end;
        end if;
        XCB_API.free (event_ptr);
        event_ptr := System.NULL_ADDRESS;
      end if;
      delay 0.001;
    end loop;

    if not found_notify then
      raise Program_Error with "XCB Clipboard test: SelectionNotify timeout";
    elsif notify.property = XCB_API.XCB_ATOM_NONE then
      return;
    elsif notify.property /= peer.property_atom then
      raise Program_Error with "XCB Clipboard test: unexpected reply property";
    end if;

    cookie := XCB_API.xcb_get_property
      (peer.conn, 0, peer.window, peer.property_atom, XCB_API.XCB_ATOM_NONE,
       0, Interfaces.C.unsigned
         ((Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES + 3) / 4));
    reply_address := XCB_API.xcb_get_property_reply
      (peer.conn, cookie, error_address'address);
    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
        reply_address := System.NULL_ADDRESS;
      end if;
      raise Program_Error with "XCB Clipboard test: property read failed";
    elsif reply_address = System.NULL_ADDRESS then
      raise Program_Error with "XCB Clipboard test: missing property reply";
    end if;

    declare
      reply : constant Reply_Conversions.Object_Pointer :=
        Reply_Conversions.to_pointer (reply_address);
    begin
      if reply.all.property_type /= peer.utf8_atom or else
         reply.all.format /= 8 or else reply.all.bytes_after /= 0
      then
        raise Program_Error with "XCB Clipboard test: malformed UTF-8 property";
      end if;
    end;

    value_length := XCB_API.xcb_get_property_value_length (reply_address);
    if value_length < 0 or else
       value_length > Interfaces.C.int(Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES)
    then
      raise Program_Error with "XCB Clipboard test: invalid UTF-8 length";
    end if;

    if value_length = 0 then
      text := US.Null_Unbounded_String;
    else
      value_address := XCB_API.xcb_get_property_value (reply_address);
      if value_address = System.NULL_ADDRESS then
        raise Program_Error with "XCB Clipboard test: missing UTF-8 value";
      end if;
      text := US.To_Unbounded_String
        (Interfaces.C.Strings.Value
           (to_chars_ptr (value_address), Interfaces.C.size_t(value_length)));
    end if;
    has_text := True;
    XCB_API.free (reply_address);
    reply_address := System.NULL_ADDRESS;
  exception
    when others =>
      if event_ptr /= System.NULL_ADDRESS then
        XCB_API.free (event_ptr);
      end if;
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      raise;
  end request_peer_text;

  procedure test_native_ownership_serving_and_clear
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : Guiyom.Session.Context;
    peer        : External_Peer;
    initialized : Boolean := False;
    result      : Guiyom.Clipboard.Submission_Result;
    has_text    : Boolean;
    observed    : US.Unbounded_String;
  begin
    Probe.reset;
    open_peer (peer);
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;

    Guiyom.Clipboard.set_changed_callback
      (session, on_changed'access, System.NULL_ADDRESS, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted,
       "XCB Clipboard change observation must be available under XFixes.");

    declare
      transient_text : constant String := "owned-after-caller-return";
    begin
      Guiyom.Clipboard.set_text
        (session, transient_text, result);
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted,
       "XCB set_text must accept a bounded Guiyom-owned copy.");
    drive_until_changed (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.changed_count = 1,
       "XFixes must report the completed XCB ownership transition.");

    request_peer_text (peer, has_text, observed);
    Clair.Test.Assertions.assert_true
      (reporter,
       has_text and then
       US.To_String (observed) = "owned-after-caller-return",
       "An external XCB peer must receive retained UTF8_STRING after set_text returns.");

    Guiyom.Clipboard.clear (session, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted,
       "XCB clear must admit release of Guiyom-owned CLIPBOARD.");
    drive_until_changed (session, 2);
    request_peer_text (peer, has_text, observed);
    Clair.Test.Assertions.assert_true
      (reporter,
       not has_text,
       "XCB clear must leave the ordinary CLIPBOARD without Guiyom ownership.");

    Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
    initialized := False;
    close_peer (peer);
  exception
    when others =>
      close_peer (peer);
      if initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_native_ownership_serving_and_clear;

  procedure test_external_read_owner_change_and_peer_exit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : Guiyom.Session.Context;
    peer        : External_Peer;
    initialized : Boolean := False;
    result      : Guiyom.Clipboard.Submission_Result;
    request_id  : Guiyom.Clipboard.Request_Id;
    request     : XCB_API.Selection_Request_Event_T;
  begin
    Probe.reset;
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;
    Guiyom.Clipboard.set_changed_callback
      (session, on_changed'access, System.NULL_ADDRESS, result);
    open_peer (peer);
    own_clipboard (peer);
    drive_until_changed (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.changed_count = 1,
       "External XCB ownership must publish one Session-side changed observation.");

    Guiyom.Clipboard.clear (session, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted,
       "XCB clear may be submitted while another process owns CLIPBOARD.");

    Guiyom.Clipboard.request_text
      (session, on_completion'access, System.NULL_ADDRESS, request_id, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       request_id /= Guiyom.Clipboard.NO_REQUEST_ID,
       "External XCB text read must be admitted asynchronously.");
    request := wait_guiyom_selection_request (peer);
    respond_utf8 (peer, request, "external-peer-text");
    drive_until_completion (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count = 1 and then
       Probe.completion_result = Guiyom.Clipboard.Completion_Text and then
       Probe.text_equals ("external-peer-text"),
       "External owner must survive Guiyom clear and its UTF8_STRING must cross exactly once.");

    Guiyom.Clipboard.request_text
      (session, on_completion'access, System.NULL_ADDRESS, request_id, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted,
       "A completed native read must release the bounded request slot.");
    request := wait_guiyom_selection_request (peer);
    pragma unreferenced (request);
    close_peer (peer);
    drive_until_completion (session, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count = 2 and then
       Probe.completion_result =
         Guiyom.Clipboard.Completion_External_Failure,
       "XFixes owner loss must terminalize an in-flight peer read exactly once.");

    Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      close_peer (peer);
      if initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_external_read_owner_change_and_peer_exit;

  procedure test_malformed_and_incr_are_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : Guiyom.Session.Context;
    peer        : External_Peer;
    initialized : Boolean := False;
    result      : Guiyom.Clipboard.Submission_Result;
    request_id  : Guiyom.Clipboard.Request_Id;
    request     : XCB_API.Selection_Request_Event_T;
  begin
    Probe.reset;
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;
    open_peer (peer);
    own_clipboard (peer);

    Guiyom.Clipboard.request_text
      (session, on_completion'access, System.NULL_ADDRESS, request_id, result);
    request := wait_guiyom_selection_request (peer);
    respond_malformed_type (peer, request);
    drive_until_completion (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       Probe.completion_count = 1 and then
       Probe.completion_result =
         Guiyom.Clipboard.Completion_External_Failure,
       "Malformed XCB text type must terminate without retaining native transfer state.");

    Guiyom.Clipboard.request_text
      (session, on_completion'access, System.NULL_ADDRESS, request_id, result);
    request := wait_guiyom_selection_request (peer);
    respond_incr (peer, request);
    drive_until_completion (session, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted and then
       Probe.completion_count = 2 and then
       Probe.completion_result =
         Guiyom.Clipboard.Completion_Resource_Limit,
       "INCR transfer must fail explicitly at the bounded minimum-slice resource limit.");

    Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
    initialized := False;
    close_peer (peer);
  exception
    when others =>
      close_peer (peer);
      if initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_malformed_and_incr_are_bounded;

  procedure test_teardown_native_bound_and_repeated_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Local_String_Access is access String;
    procedure free_string is new Ada.Unchecked_Deallocation
      (Object => String,
       Name   => Local_String_Access);

    session     : Guiyom.Session.Context;
    peer        : External_Peer;
    initialized : Boolean := False;
    result      : Guiyom.Clipboard.Submission_Result;
    request_id  : Guiyom.Clipboard.Request_Id;
    request     : XCB_API.Selection_Request_Event_T;
    caps        : Guiyom.Protocol.Clipboard.Capabilities;
    too_large   : Local_String_Access := null;
  begin
    Probe.reset;
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;
    caps := Guiyom.Session.Clipboard_Bridge.capabilities (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       caps.text_read and then caps.text_write and then caps.clear and then
       caps.change_notifications and then caps.max_text_bytes > 0 and then
       caps.max_text_bytes <= Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES,
       "XCB Clipboard capabilities must expose only its bounded native text contract.");

    if caps.max_text_bytes < Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES then
      too_large := new String'(1 .. caps.max_text_bytes + 1 => 'x');
      Guiyom.Clipboard.set_text
        (session, too_large.all, result);
      Clair.Test.Assertions.assert_true
        (reporter,
         result = Guiyom.Clipboard.Submission_Resource_Limit,
         "Text beyond the X server direct ChangeProperty bound must fail before native ownership.");
      free_string (too_large);
    else
      Clair.Test.Assertions.assert_true
        (reporter, True,
         "X server direct request bound covers the internal Clipboard text budget.");
    end if;

    open_peer (peer);
    own_clipboard (peer);
    Guiyom.Clipboard.request_text
      (session, on_completion'access, System.NULL_ADDRESS, request_id, result);
    request := wait_guiyom_selection_request (peer);
    pragma unreferenced (request);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Clipboard.Submission_Accepted,
       "Teardown race requires one accepted in-flight native read.");

    Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
    initialized := False;
    Clair.Test.Assertions.assert_true
      (reporter,
       Probe.completion_count = 1 and then
       Probe.completion_result = Guiyom.Clipboard.Completion_Cancelled,
       "Session teardown must terminalize the accepted native XCB read exactly once.");
    close_peer (peer);

    for cycle in 1 .. 3 loop
      Probe.reset;
      Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
      initialized := True;
      caps := Guiyom.Session.Clipboard_Bridge.capabilities (session);
      Clair.Test.Assertions.assert_true
        (reporter,
         caps.text_write and then caps.max_text_bytes > 0,
         "Repeated XCB lifecycle must recreate Clipboard backend capability.");
      Guiyom.Clipboard.set_changed_callback
        (session, on_changed'access, System.NULL_ADDRESS, result);
      Guiyom.Clipboard.set_text
        (session, "cycle" & Integer'image (cycle), result);
      drive_until_changed (session);
      Clair.Test.Assertions.assert_true
        (reporter,
         result = Guiyom.Clipboard.Submission_Accepted and then
         Probe.changed_count = 1,
         "Repeated XCB lifecycle must reacquire and observe CLIPBOARD ownership.");
      Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
      initialized := False;
    end loop;
  exception
    when others =>
      if too_large /= null then
        free_string (too_large);
      end if;
      close_peer (peer);
      if initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_teardown_native_bound_and_repeated_lifecycle;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB Clipboard ownership survives caller and serves external peer",
       test_native_ownership_serving_and_clear'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB Clipboard reads external owner and detects peer exit",
       test_external_read_owner_change_and_peer_exit'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB Clipboard rejects malformed and INCR transfer boundedly",
       test_malformed_and_incr_are_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB Clipboard teardown, native bound, and repeated lifecycle",
       test_teardown_native_bound_and_repeated_lifecycle'access);
  end run;

end Tests.XCB_Clipboard;
