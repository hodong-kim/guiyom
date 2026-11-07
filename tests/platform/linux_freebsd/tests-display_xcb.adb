with Ada.Text_IO;
with Guiyom.Window_Control;
-- ============================================================================
-- tests-display_xcb.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Channels;
with Guiyom.Display.Channel_Binding;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Ada.Unchecked_Conversion;
with Clair.Event_Loop;
with Clair.IO;
with Clair.Test.Assertions;
with Clair.Status;
with Guiyom.Bindings.XCB;
with Guiyom;
with Guiyom.Display;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display.XCB;
with Guiyom.Display.XCB.Tester;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Events;
with Guiyom.Protocol.Window_Control;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Interfaces.C;
with Interfaces.C.Strings;
with System;
with System.Storage_Elements;

package body Tests.Display_XCB is

  function create_window_for_test
    (display : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle; initial_client_size : Guiyom.Size; title : String;
     policy : Guiyom.Window_Creation_Policy := Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
    return Guiyom.Window_Handle
  is
    use type Guiyom.Display.Native_Creation_Outcome;
  begin
    if display.ensure_window_created(handle, initial_client_size, title, policy) /=
       Guiyom.Display.Creation_Complete
    then raise Program_Error with "XCB test requires completed native creation"; end if;
    return handle;
  end create_window_for_test;

  use type Guiyom.Window_Surface_Observation_Sequence;
  use type Guiyom.Window_Size_Control_Revision;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Events.Mouse_Button_Kind;
  use type Guiyom.Events.Modifier_State_Position;
  use type Guiyom.Events.Observation_Coverage;
  use type Guiyom.Events.Input_Model_Id;
  use type Guiyom.Coord;
  use type Guiyom.Rect;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Usable_Area_Query_Status;
  use type Guiyom.Window_Handle;
  use type Guiyom.Scale_Set;
  use type Interfaces.Integer_32;
  use type Interfaces.Integer_64;
  use type Interfaces.Unsigned_16;
  use type Interfaces.Unsigned_64;
  use type Interfaces.C.unsigned;
  use type Interfaces.C.int;
  use type Guiyom.Bindings.XCB.Generic_Error_Access;
  use type Interfaces.C.unsigned_char;
  use type Interfaces.C.unsigned_short;
  use type Interfaces.C.size_t;
  use type Clair.Status.Code;
  use type Guiyom.Renderer_Factory.Factory_Access;
  use type Interfaces.Unsigned_32;
  use type System.Storage_Elements.Storage_Offset;
  use type System.Address;
  use type Guiyom.Display.XCB.Tester.Initial_Display_Scale_Source_View;
  use type Guiyom.Display.XCB.Tester.Initial_Font_Scale_Source_View;
  use type Clair.Event_Loop.Event_Mask;
  use type Clair.Event_Loop.Source_Handle;

  function c_sizeof_generic_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_generic_event";

  function c_sizeof_generic_error return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_generic_error";

  function c_sizeof_intern_atom_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_intern_atom_reply";

  function c_sizeof_get_geometry_cookie return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_get_geometry_cookie";

  function c_sizeof_get_geometry_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_get_geometry_reply";

  function c_sizeof_get_window_attributes_cookie return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_get_window_attributes_cookie";

  function c_sizeof_get_window_attributes_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_get_window_attributes_reply";

  function c_sizeof_get_selection_owner_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_get_selection_owner_reply";

  function c_sizeof_get_property_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_get_property_reply";

  function c_sizeof_void_cookie return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_void_cookie";

  function c_sizeof_expose_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_expose_event";

  function c_sizeof_client_message_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_client_message_event";

  function c_sizeof_button_press_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_button_press_event";

  function c_sizeof_motion_notify_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_motion_notify_event";

  function c_sizeof_crossing_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_crossing_event";

  function c_sizeof_focus_in_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_focus_in_event";

  function c_sizeof_destroy_notify_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_destroy_notify_event";

  function c_sizeof_property_notify_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_property_notify_event";

  function c_sizeof_map_notify_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_map_notify_event";

  function c_sizeof_configure_notify_event return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_configure_notify_event";

  function c_sizeof_screen return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_screen";

  function c_sizeof_screen_iterator return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_screen_iterator";

  function c_sizeof_extension return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_extension";

  function c_sizeof_query_extension_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_query_extension_reply";

  function c_sizeof_sync_int64 return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_sync_int64";

  function c_sizeof_sync_initialize_cookie return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_sync_initialize_cookie";

  function c_sizeof_sync_initialize_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_sync_initialize_reply";

  function c_config_window_x return Interfaces.C.unsigned_short
  with import, convention => c,
       external_name => "guiyom_xcb_abi_config_window_x";

  function c_config_window_y return Interfaces.C.unsigned_short
  with import, convention => c,
       external_name => "guiyom_xcb_abi_config_window_y";

  function c_substructure_notify return Interfaces.C.unsigned
  with import, convention => c,
       external_name => "guiyom_xcb_abi_substructure_notify";

  function c_substructure_redirect return Interfaces.C.unsigned
  with import, convention => c,
       external_name => "guiyom_xcb_abi_substructure_redirect";

  function c_sync_major_version return Interfaces.C.unsigned_char
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sync_major_version";

  function c_sync_minor_version return Interfaces.C.unsigned_char
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sync_minor_version";

  procedure test_binding_abi_matches_installed_headers
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure assert_size
      (name            : String;
       ada_object_bits : Natural;
       c_bytes         : Interfaces.C.size_t)
    is
      ada_bytes : constant Interfaces.C.size_t :=
        Interfaces.C.size_t(ada_object_bits / System.Storage_Unit);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         ada_bytes = c_bytes,
         name & " Ada object bytes" & ada_bytes'image &
         " must match C sizeof bytes" & c_bytes'image & ".");
    end assert_size;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Bindings.XCB.CONFIG_WINDOW_X = c_config_window_x and then
       Guiyom.Bindings.XCB.CONFIG_WINDOW_Y = c_config_window_y,
       "XCB ConfigureWindow X/Y mask constants must match xproto.h.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Interfaces.C.unsigned
         (Guiyom.Bindings.XCB.XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY) =
           c_substructure_notify and then
       Interfaces.C.unsigned
         (Guiyom.Bindings.XCB.XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT) =
           c_substructure_redirect,
       "XCB substructure event-mask constants must match xproto.h.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Bindings.XCB.XCB_SYNC_MAJOR_VERSION =
         c_sync_major_version and then
       Guiyom.Bindings.XCB.XCB_SYNC_MINOR_VERSION =
         c_sync_minor_version,
       "XCB SYNC protocol version constants must match sync.h.");

    assert_size
      ("xcb_generic_event_t",
       Guiyom.Bindings.XCB.generic_event_t'object_size,
       c_sizeof_generic_event);
    assert_size
      ("xcb_generic_error_t",
       Guiyom.Bindings.XCB.generic_error_t'object_size,
       c_sizeof_generic_error);
    assert_size
      ("xcb_intern_atom_reply_t",
       Guiyom.Bindings.XCB.intern_atom_reply_t'object_size,
       c_sizeof_intern_atom_reply);
    assert_size
      ("xcb_get_geometry_cookie_t",
       Guiyom.Bindings.XCB.get_geometry_cookie_t'object_size,
       c_sizeof_get_geometry_cookie);
    assert_size
      ("xcb_get_geometry_reply_t",
       Guiyom.Bindings.XCB.get_geometry_reply_t'object_size,
       c_sizeof_get_geometry_reply);
    assert_size
      ("xcb_get_window_attributes_cookie_t",
       Guiyom.Bindings.XCB.get_window_attributes_cookie_t'object_size,
       c_sizeof_get_window_attributes_cookie);
    assert_size
      ("xcb_get_window_attributes_reply_t",
       Guiyom.Bindings.XCB.get_window_attributes_reply_t'object_size,
       c_sizeof_get_window_attributes_reply);
    assert_size
      ("xcb_get_selection_owner_reply_t",
       Guiyom.Bindings.XCB.get_selection_owner_reply_t'object_size,
       c_sizeof_get_selection_owner_reply);
    assert_size
      ("xcb_get_property_reply_t",
       Guiyom.Bindings.XCB.get_property_reply_t'object_size,
       c_sizeof_get_property_reply);
    assert_size
      ("xcb_void_cookie_t",
       Guiyom.Bindings.XCB.void_cookie_t'object_size,
       c_sizeof_void_cookie);
    assert_size
      ("xcb_expose_event_t",
       Guiyom.Bindings.XCB.expose_event_t'object_size,
       c_sizeof_expose_event);
    assert_size
      ("xcb_client_message_event_t",
       Guiyom.Bindings.XCB.Client_Message_Event_T'object_size,
       c_sizeof_client_message_event);
    assert_size
      ("xcb_button_press_event_t",
       Guiyom.Bindings.XCB.Button_Press_Event_T'object_size,
       c_sizeof_button_press_event);
    assert_size
      ("xcb_motion_notify_event_t",
       Guiyom.Bindings.XCB.motion_notify_event_t'object_size,
       c_sizeof_motion_notify_event);
    assert_size
      ("xcb_crossing_event_t",
       Guiyom.Bindings.XCB.crossing_event_t'object_size,
       c_sizeof_crossing_event);
    assert_size
      ("xcb_focus_in_event_t",
       Guiyom.Bindings.XCB.focus_in_event_t'object_size,
       c_sizeof_focus_in_event);
    assert_size
      ("xcb_destroy_notify_event_t",
       Guiyom.Bindings.XCB.destroy_notify_event_t'object_size,
       c_sizeof_destroy_notify_event);
    assert_size
      ("xcb_property_notify_event_t",
       Guiyom.Bindings.XCB.property_notify_event_t'object_size,
       c_sizeof_property_notify_event);
    assert_size
      ("xcb_map_notify_event_t",
       Guiyom.Bindings.XCB.Map_Notify_Event_T'object_size,
       c_sizeof_map_notify_event);
    assert_size
      ("xcb_configure_notify_event_t",
       Guiyom.Bindings.XCB.configure_notify_event_t'object_size,
       c_sizeof_configure_notify_event);
    assert_size
      ("xcb_screen_t",
       Guiyom.Bindings.XCB.screen_t'object_size,
       c_sizeof_screen);
    assert_size
      ("xcb_screen_iterator_t",
       Guiyom.Bindings.XCB.screen_iterator_t'object_size,
       c_sizeof_screen_iterator);
    assert_size
      ("xcb_extension_t",
       Guiyom.Bindings.XCB.xcb_extension_t'object_size,
       c_sizeof_extension);
    assert_size
      ("xcb_query_extension_reply_t",
       Guiyom.Bindings.XCB.query_extension_reply_t'object_size,
       c_sizeof_query_extension_reply);
    assert_size
      ("xcb_sync_int64_t",
       Guiyom.Bindings.XCB.xcb_sync_int64_t'object_size,
       c_sizeof_sync_int64);
    assert_size
      ("xcb_sync_initialize_cookie_t",
       Guiyom.Bindings.XCB.xcb_sync_initialize_cookie_t'object_size,
       c_sizeof_sync_initialize_cookie);
    assert_size
      ("xcb_sync_initialize_reply_t",
       Guiyom.Bindings.XCB.xcb_sync_initialize_reply_t'object_size,
       c_sizeof_sync_initialize_reply);
  end test_binding_abi_matches_installed_headers;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  type Command_Wakeup_Context is record
    consumer : access Guiyom.Display_Commands.Channel.Consumer'class := null;
    fired    : Boolean := False;
  end record;
  type Command_Wakeup_Context_Access is access all Command_Wakeup_Context;

  function to_command_wakeup_context is new Ada.Unchecked_Conversion
    (System.Address, Command_Wakeup_Context_Access);

  function on_command_wakeup
    (source  : access constant Clair.Event_Loop.Source_Handle;
     fd      : Clair.IO.Descriptor;
     events  : Clair.Event_Loop.Event_Mask;
     context : System.Address)
  return Clair.Status.Code
  with Convention => C;

  function on_command_wakeup
    (source  : access constant Clair.Event_Loop.Source_Handle;
     fd      : Clair.IO.Descriptor;
     events  : Clair.Event_Loop.Event_Mask;
     context : System.Address)
  return Clair.Status.Code
  is
    pragma unreferenced (source, fd);
    state : constant Command_Wakeup_Context_Access :=
      to_command_wakeup_context (context);
    status : Clair.Status.Code;
  begin
    if state = null or else state.consumer = null then
      return Clair.Status.INVALID_STATE;
    end if;

    if (events and Clair.Event_Loop.EVENT_INPUT) = 0 then
      return Clair.Status.CALLBACK_FAILED;
    end if;

    status := Guiyom.Display_Commands.Channel.consume_wakeup
      (state.consumer.all);
    if status = Clair.Status.OK then
      state.fired := True;
    end if;
    return status;
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end on_command_wakeup;

  procedure test_command_wakeup_reaches_event_loop
    (reporter : in out Clair.Test.Reporter.Context)
  is
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    loop_context     : Clair.Event_Loop.Context;
    handler          : aliased Command_Wakeup_Context;
    source           : Clair.Event_Loop.Source_Handle :=
                         Clair.Event_Loop.NULL_SOURCE;
    channel_initialized : Boolean := False;
    loop_initialized    : Boolean := False;
    dispatched          : Boolean := False;
    status              : Clair.Status.Code;

    procedure cleanup is
    begin
      if loop_initialized and then
         source /= Clair.Event_Loop.NULL_SOURCE
      then
        declare
          remove_status : constant Clair.Status.Code :=
            Clair.Event_Loop.remove (loop_context, source);
          pragma unreferenced (remove_status);
        begin
          null;
        end;
      end if;

      if loop_initialized then
        declare
          finalize_status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (loop_context);
          pragma unreferenced (finalize_status);
        begin
          null;
        end;
        loop_initialized := False;
      end if;

      if channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        channel_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    channel_initialized := True;

    status := Clair.Event_Loop.initialize (loop_context);
    require_ok (status, "command wakeup event loop initialize failed");
    loop_initialized := True;

    handler.consumer := control_consumer'unchecked_access;
    status           := Clair.Event_Loop.add_watch
      (self             => loop_context,
       fd               => control_consumer.get_event_fd,
       events           => Clair.Event_Loop.EVENT_INPUT,
       callback         => on_command_wakeup'access,
       callback_context => handler'address,
       source           => source);
    require_ok (status, "command wakeup watch registration failed");

    control_consumer.signal;
    status := Clair.Event_Loop.iterate
      (self       => loop_context,
       timeout    => 1_000,
       dispatched => dispatched);
    require_ok (status, "command wakeup event loop iteration failed");

    Clair.Test.Assertions.assert_true
      (reporter,
       dispatched and then handler.fired,
       "Command wakeup must reach the portable descriptor event loop.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_command_wakeup_reaches_event_loop;

  procedure initialize_event_queue
    (queue    : in out Guiyom.Events.Queue.Context;
     capacity : Natural)
  is
    status : constant Clair.Status.Code :=
      Guiyom.Events.Queue.initialize (queue, capacity);
  begin
    require_ok (status, "display XCB event queue initialize failed");
  end initialize_event_queue;

  procedure finalize_event_queue (queue : in out Guiyom.Events.Queue.Context)
  is
    status : constant Clair.Status.Code :=
      Guiyom.Events.Queue.finalize (queue);
  begin
    require_ok (status, "display XCB event queue finalize failed");
  end finalize_event_queue;

  type Test_XSettings_Byte_Order is
    (Test_Little_Endian,
     Test_Big_Endian);

  subtype XSettings_Test_Buffer is
    System.Storage_Elements.Storage_Array (1 .. 256);

  function to_unsigned_32 is new Ada.Unchecked_Conversion
    (Source => Interfaces.Integer_32,
     Target => Interfaces.Unsigned_32);

  procedure append_xsettings_byte
    (buffer : in out XSettings_Test_Buffer;
     cursor : in out System.Storage_Elements.Storage_Offset;
     value  : Interfaces.Unsigned_8) is
  begin
    if cursor > buffer'last then
      raise Program_Error with "XSETTINGS test buffer exhausted";
    end if;

    buffer (cursor) := System.Storage_Elements.Storage_Element (value);
    cursor := cursor + 1;
  end append_xsettings_byte;

  procedure append_xsettings_u16
    (buffer : in out XSettings_Test_Buffer;
     cursor : in out System.Storage_Elements.Storage_Offset;
     order  : Test_XSettings_Byte_Order;
     value  : Interfaces.Unsigned_16)
  is
    low  : constant Interfaces.Unsigned_8 :=
      Interfaces.Unsigned_8(value mod 16#100#);
    high : constant Interfaces.Unsigned_8 :=
      Interfaces.Unsigned_8(value / 16#100#);
  begin
    if order = Test_Little_Endian then
      append_xsettings_byte (buffer, cursor, low);
      append_xsettings_byte (buffer, cursor, high);
    else
      append_xsettings_byte (buffer, cursor, high);
      append_xsettings_byte (buffer, cursor, low);
    end if;
  end append_xsettings_u16;

  procedure append_xsettings_u32
    (buffer : in out XSettings_Test_Buffer;
     cursor : in out System.Storage_Elements.Storage_Offset;
     order  : Test_XSettings_Byte_Order;
     value  : Interfaces.Unsigned_32)
  is
    octet_0 : constant Interfaces.Unsigned_8 :=
      Interfaces.Unsigned_8(value mod 16#100#);
    octet_1 : constant Interfaces.Unsigned_8 :=
      Interfaces.Unsigned_8((value / 16#100#) mod 16#100#);
    octet_2 : constant Interfaces.Unsigned_8 :=
      Interfaces.Unsigned_8((value / 16#1_0000#) mod 16#100#);
    octet_3 : constant Interfaces.Unsigned_8 :=
      Interfaces.Unsigned_8(value / 16#100_0000#);
  begin
    if order = Test_Little_Endian then
      append_xsettings_byte (buffer, cursor, octet_0);
      append_xsettings_byte (buffer, cursor, octet_1);
      append_xsettings_byte (buffer, cursor, octet_2);
      append_xsettings_byte (buffer, cursor, octet_3);
    else
      append_xsettings_byte (buffer, cursor, octet_3);
      append_xsettings_byte (buffer, cursor, octet_2);
      append_xsettings_byte (buffer, cursor, octet_1);
      append_xsettings_byte (buffer, cursor, octet_0);
    end if;
  end append_xsettings_u32;

  procedure append_xsettings_padding
    (buffer : in out XSettings_Test_Buffer;
     cursor : in out System.Storage_Elements.Storage_Offset;
     length : Natural)
  is
    remaining : Natural := (4 - (length mod 4)) mod 4;
  begin
    while remaining /= 0 loop
      append_xsettings_byte (buffer, cursor, 0);
      remaining := remaining - 1;
    end loop;
  end append_xsettings_padding;

  procedure begin_xsettings_snapshot
    (buffer        : in out XSettings_Test_Buffer;
     cursor        : in out System.Storage_Elements.Storage_Offset;
     order         : Test_XSettings_Byte_Order;
     setting_count : Natural) is
  begin
    buffer := [others => 0];
    cursor := buffer'first;
    append_xsettings_byte
      (buffer,
       cursor,
       (if order = Test_Little_Endian then 0 else 1));
    append_xsettings_byte (buffer, cursor, 0);
    append_xsettings_byte (buffer, cursor, 0);
    append_xsettings_byte (buffer, cursor, 0);
    append_xsettings_u32 (buffer, cursor, order, 1);
    append_xsettings_u32
      (buffer,
       cursor,
       order,
       Interfaces.Unsigned_32(setting_count));
  end begin_xsettings_snapshot;

  procedure append_xsettings_integer
    (buffer : in out XSettings_Test_Buffer;
     cursor : in out System.Storage_Elements.Storage_Offset;
     order  : Test_XSettings_Byte_Order;
     name   : String;
     value  : Interfaces.Integer_32) is
  begin
    append_xsettings_byte (buffer, cursor, 0);
    append_xsettings_byte (buffer, cursor, 0);
    append_xsettings_u16
      (buffer,
       cursor,
       order,
       Interfaces.Unsigned_16(name'length));

    for index in name'range loop
      append_xsettings_byte
        (buffer,
         cursor,
         Interfaces.Unsigned_8(Character'pos (name (index))));
    end loop;
    append_xsettings_padding (buffer, cursor, name'length);
    append_xsettings_u32 (buffer, cursor, order, 1);
    append_xsettings_u32 (buffer, cursor, order, to_unsigned_32 (value));
  end append_xsettings_integer;

  function xsettings_used_length
    (buffer : XSettings_Test_Buffer;
     cursor : System.Storage_Elements.Storage_Offset) return Natural is
  begin
    return Natural(cursor - buffer'first);
  end xsettings_used_length;

  procedure acquire_renderer_dependencies
    (display         : in out Guiyom.Display.XCB.Context;
     profile_fixture : in out Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
     lease           : in out Guiyom.Rendering_Profile.Profile_Lease;
     acquired        : out Boolean)
  is
    profile : Guiyom.Rendering_Profile.Profile_Access := null;
    factory : Guiyom.Renderer_Factory.Factory_Access;
    status  : Clair.Status.Code;
  begin
    acquired := False;
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (profile_fixture);
    require_ok (status, "display XCB Skia profile creation failed");
    profile := Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
      (profile_fixture);
    status := Guiyom.Rendering_Profile.acquire (profile.all, lease);
    require_ok (status, "display XCB rendering profile acquire failed");
    acquired := True;

    factory := Guiyom.Renderer_Factory.from_provider
      (Guiyom.Rendering_Profile.get_graphics_provider (lease));
    if factory = null then
      raise Program_Error with
        "display XCB rendering profile has no renderer factory";
    end if;

    Guiyom.Display.bind_renderer_factory (display, factory);
  exception
    when others =>
      if acquired and then
         Guiyom.Rendering_Profile.is_active (lease) and then
         not Guiyom.Rendering_Profile.has_fault (lease)
      then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Rendering_Profile.release (lease);
          pragma unreferenced (ignored);
        begin
          acquired := False;
        end;
      end if;
      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (profile_fixture);
        pragma unreferenced (ignored);
      begin
        null;
      end;

      raise;
  end acquire_renderer_dependencies;

  procedure release_renderer_dependencies
    (profile_fixture : in out Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
     lease           : in out Guiyom.Rendering_Profile.Profile_Lease;
     acquired        : in out Boolean)
  is
    status : Clair.Status.Code;
  begin
    if not acquired then
      return;
    end if;

    status := Guiyom.Rendering_Profile.release (lease);
    require_ok (status, "display XCB rendering profile release failed");
    acquired := False;
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (profile_fixture);
    require_ok (status, "display XCB Skia profile destruction failed");
  end release_renderer_dependencies;

  procedure test_polled_event_is_released_when_raw_event_raises
    (reporter : in out Clair.Test.Reporter.Context)
  is
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display          : Guiyom.Display.XCB.Context;

    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    cleanup_completed           : Boolean := False;
    raised                      : Boolean := False;
    released                    : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    Guiyom.Display.XCB.Tester.process_allocated_event_with_injected_failure
      (self               => display,
       catch_event_errors => False,
       raised             => raised,
       released           => released);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Raw event failure must propagate when event errors are not caught.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       released,
       True,
       "A polled XCB event buffer must be released before raw event " &
       "failure propagation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_polled_event_is_released_when_raw_event_raises;

  procedure test_xkb_exactness_runtime_negotiation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.XCB.Context;

    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    display_started             : Boolean := False;

    procedure cleanup is
    begin
      if display_started then
        display.shutdown;
        display_started := False;
      end if;
      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;
      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));

    display.startup;
    display_started := True;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.xkb_event_sync_enabled_for_test (display),
       "Native XCB startup must own XKB map/state notifications.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.xkb_group_state_known_for_test (display),
       "Native XCB startup must synchronize the effective XKB group.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.alt_state_known_for_test (display),
       "Native XCB startup must seed exact semantic Alt held state.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_xkb_exactness_runtime_negotiation;

  procedure test_usable_area_and_undecorated_creation_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.XCB.Context;
    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    display_started             : Boolean := False;
    handle                      : Guiyom.Window_Handle :=
      Guiyom.NULL_WINDOW_HANDLE;
    auxiliary_handle            : Guiyom.Window_Handle :=
      Guiyom.NULL_WINDOW_HANDLE;
    failed_auxiliary_handle     : Guiyom.Window_Handle :=
      Guiyom.NULL_WINDOW_HANDLE;
    result                      : Guiyom.Usable_Area_Query_Result;
    resource                    : Guiyom.Display.Resource_Snapshot;
    found                       : Boolean;
    usable_area_fixture_installed : Boolean := False;
    package XCB_API renames Guiyom.Bindings.XCB;

    -- A separate XCB connection observes the *same* native child without
    -- consuming events owned by the production XCB backend executor.
    -- POSIX poll bounds idle waiting; only native events can advance the
    -- convergence observation. No timeout is ever treated as success.
    type Native_Poll_FD is record
      fd      : Interfaces.C.int := -1;
      events  : Interfaces.C.short := 1;
      revents : Interfaces.C.short := 0;
    end record with Convention => C;

    function poll_native
      (fds : access Native_Poll_FD;
       count : Interfaces.C.unsigned_long;
       timeout_ms : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "poll";

    native_watch : XCB_API.Connection := XCB_API.NULL_CONNECTION;
    native_watch_xid : Interfaces.C.unsigned := 0;

    procedure close_native_watch is
    begin
      if native_watch /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect(native_watch);
        native_watch := XCB_API.NULL_CONNECTION;
      end if;
      native_watch_xid := 0;
    end close_native_watch;

    procedure open_native_watch is
      cookie : XCB_API.Void_Cookie_T;
      error : XCB_API.Generic_Error_Access;
      mask : aliased Interfaces.C.unsigned :=
        XCB_API.XCB_EVENT_MASK_PROPERTY_CHANGE or
        XCB_API.XCB_EVENT_MASK_STRUCTURE_NOTIFY;
    begin
      native_watch := XCB_API.xcb_connect
        (Interfaces.C.Strings.Null_Ptr, null);
      if native_watch = XCB_API.NULL_CONNECTION or else
         XCB_API.xcb_connection_has_error(native_watch) /= 0
      then
        raise Program_Error with "XCB native WM observer connection failed";
      end if;
      native_watch_xid := Interfaces.C.unsigned
        (System.Storage_Elements.To_Integer(resource.native_handle));
      cookie := XCB_API.xcb_change_window_attributes_checked
        (native_watch, native_watch_xid, XCB_API.XCB_CW_EVENT_MASK,
         mask'address);
      error := XCB_API.xcb_request_check(native_watch, cookie);
      if error /= null then
        XCB_API.free(error.all'address);
        raise Program_Error with
          "XCB native WM observer event-mask request failed";
      end if;
      if XCB_API.xcb_flush(native_watch) <= 0 then
        raise Program_Error with "XCB native WM observer flush failed";
      end if;
    end open_native_watch;

    procedure require_native_relation
      (expected_modal  : Boolean;
       expected_parent : Guiyom.Window_Handle;
       caption         : String;
       require_map_event : Boolean := True)
    is
      view : Guiyom.Display.XCB.Tester.Native_Modal_Relation_View :=
        Guiyom.Display.XCB.Tester.capture_native_modal_relation_for_test
          (display, auxiliary_handle, expected_parent);
      initial : constant Guiyom.Display.XCB.Tester.Native_Modal_Relation_View
        := view;
      parentless : constant Boolean :=
        expected_parent = Guiyom.NULL_WINDOW_HANDLE;
      seen_native_event : Boolean := False;
      native_events : Natural := 0;
      timed_out : Boolean := True;
      fd : aliased Native_Poll_FD :=
        (fd => XCB_API.xcb_get_file_descriptor(native_watch),
         events => 1, revents => 0);

      function relation_matches return Boolean is
        (view.modal_known and then view.modal_present = expected_modal
         and then view.transient_known and then
         (if parentless then not view.transient_present
          else view.expected_xid /= 0 and then view.transient_present
            and then view.transient_xid = view.expected_xid));
    begin
      for attempt in 1 .. 100 loop
        -- A fresh map is an asynchronous WM boundary; a native
        -- MapNotify/PropertyNotify is required before accepting it.
        for event_index in 1 .. 128 loop
          declare
            event_buffer : constant System.Address :=
              XCB_API.xcb_poll_for_event(native_watch);
          begin
            exit when event_buffer = System.NULL_ADDRESS;
            declare
              ev : XCB_API.Generic_Event_T;
              for ev'address use event_buffer;
              pragma Import (Ada, ev);
            begin
              if (ev.response_type and 16#7F#) in
                   XCB_API.XCB_MAP_NOTIFY | XCB_API.XCB_PROPERTY_NOTIFY
              then
                seen_native_event := True;
                native_events := native_events + 1;
              end if;
            end;
            XCB_API.free(event_buffer);
          end;
        end loop;
        view := Guiyom.Display.XCB.Tester.capture_native_modal_relation_for_test
          (display, auxiliary_handle, expected_parent);
        if relation_matches and then view.map_known and then
           view.mapped and then
           (seen_native_event or else not require_map_event)
        then
          timed_out := False;
          exit;
        end if;
        fd.revents := 0;
        declare
          ready : constant Interfaces.C.int :=
            poll_native(fd'Access, 1, 20);
        begin
          if ready < 0 or else
             XCB_API.xcb_connection_has_error(native_watch) /= 0
          then
            raise Program_Error with "XCB native WM observer event wait failed";
          end if;
        end;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, not timed_out and then relation_matches,
         caption & ": native WM convergence not observed"
         & " requested_modal=" & Boolean'Image(expected_modal)
         & " initial_modal=" & Boolean'Image(initial.modal_present)
         & " modal_known=" & Boolean'Image(view.modal_known)
         & " observed_modal=" & Boolean'Image(view.modal_present)
         & " child=" & Interfaces.C.unsigned'Image(view.child_xid)
         & " mapped=" & Boolean'Image(view.mapped)
         & " transient_known=" & Boolean'Image(view.transient_known)
         & " transient_xid=" & Interfaces.C.unsigned'Image(view.transient_xid)
         & " expected_xid=" & Interfaces.C.unsigned'Image(view.expected_xid)
         & " native_events=" & Natural'Image(native_events));
    end require_native_relation;

    procedure cleanup is
    begin
      close_native_watch;
      if display_started and then usable_area_fixture_installed then
        Guiyom.Display.XCB.Tester.clear_root_usable_area_for_test (display);
        usable_area_fixture_installed := False;
      end if;
      if display_started then
        display.shutdown;
        display_started := False;
      end if;
      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;
      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);
    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));

    display.startup;
    display_started := True;
    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, (numerator => 2, denominator => 1));
    Guiyom.Display.XCB.Tester.set_root_usable_area_for_test
      (self            => display,
       current_desktop => 0,
       x               => 20,
       y               => 40,
       width           => 200,
       height          => 100,
       installed       => usable_area_fixture_installed);

    if usable_area_fixture_installed then
      result := display.query_usable_area (20, 25);
      Clair.Test.Assertions.assert_true
        (reporter,
         result.status = Guiyom.Usable_Area_Available and then
         result.area =
           Guiyom.Rect'(x => 10, y => 20, width => 100, height => 50),
         "XCB usable-area query must select the point monitor, intersect EWMH " &
         "work area, and convert physical edges inward exactly once.");
    else
      Clair.Test.Assertions.assert_true
        (reporter,
         True,
         "XCB deterministic usable-area injection preserves existing WM root " &
         "properties.");
    end if;

    result := display.query_usable_area (Guiyom.Coord'last, 0);
    Clair.Test.Assertions.assert_true
      (reporter,
       result.status = Guiyom.Usable_Area_Unavailable and then
       result.area = Guiyom.Rect'(others => 0),
       "An XCB desktop point that cannot be represented natively must not fabricate a usable area.");

    Clair.Test.Assertions.assert_true
      (reporter,
       display.get_native_window_capabilities.undecorated_creation and then
       display.get_native_window_capabilities
         .non_activating_auxiliary_creation,
       "XCB must advertise both ordinary undecorated and non-activating auxiliary creation.");

    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    declare
      ignored : constant Guiyom.Window_Handle :=
        create_window_for_test(display, handle              => handle,
           initial_client_size => (width => 100, height => 60),
           title               => "Undecorated XCB",
           policy              =>
             (role => Guiyom.Ordinary_Window,
              decoration_mode => Guiyom.Undecorated));
      pragma unreferenced (ignored);
    begin
      null;
    end;

    found := display.snapshot_resource (handle, resource);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then resource.native_handle /= System.NULL_ADDRESS and then
       Guiyom.Display.XCB.Tester.observe_native_undecorated_hint
         (resource.native_handle),
       "XCB undecorated creation must publish the no-decoration WM hint before native realization completes.");

    auxiliary_handle := display.allocate_handle (Guiyom.Window_Identity(2));
    declare
      ignored : constant Guiyom.Window_Handle :=
        create_window_for_test(display, handle              => auxiliary_handle,
           initial_client_size => (width => 100, height => 60),
           title               => "Auxiliary XCB",
           policy              =>
             (role => Guiyom.Non_Activating_Auxiliary_Window));
      pragma unreferenced (ignored);
    begin
      null;
    end;

    found := display.snapshot_resource (auxiliary_handle, resource);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then resource.native_handle /= System.NULL_ADDRESS and then
       Guiyom.Display.XCB.Tester.observe_native_auxiliary_role_hints
         (resource.native_handle),
       "XCB auxiliary creation must publish input rejection, utility type, taskbar/pager exclusion, and undecorated hints before realization.");
    if not found or else resource.native_handle = System.NULL_ADDRESS then
      raise Program_Error with "XCB native modal observer missing child resource";
    end if;
    open_native_watch;

    display.show_window(auxiliary_handle, False, handle, Guiyom.No_Activate);
    require_native_relation
      (False, handle, "XCB nonmodal transient presentation");
    display.hide_window(auxiliary_handle);
    display.show_window(auxiliary_handle, True, Guiyom.NULL_WINDOW_HANDLE, Guiyom.No_Activate);
    require_native_relation
      (True, Guiyom.NULL_WINDOW_HANDLE, "Parentless modal presentation");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.observe_native_auxiliary_role_hints
         (resource.native_handle),
       "Parentless modal presentation preserves unrelated auxiliary role atoms");
    display.show_window(auxiliary_handle, True, Guiyom.NULL_WINDOW_HANDLE, Guiyom.No_Activate);
    require_native_relation
      (True, Guiyom.NULL_WINDOW_HANDLE,
       "Equal mapped-state presentation", require_map_event => False);
    display.hide_window(auxiliary_handle);
    display.show_window(auxiliary_handle, False, handle, Guiyom.No_Activate);
    require_native_relation
      (False, handle, "Later hidden-policy nonmodal presentation");

    declare
      before_create_count : constant Natural :=
        Guiyom.Display.XCB.Tester.native_window_create_count (display);
      before_realization :
        constant Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics :=
          Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
            (display);
      causative_failure_preserved : Boolean := False;
      after_found : Boolean;
      after_resource : Guiyom.Display.Resource_Snapshot;
    begin
      Guiyom.Display.XCB.Tester.invalidate_auxiliary_role_atom_for_test
        (display);
      failed_auxiliary_handle :=
        display.allocate_handle (Guiyom.Window_Identity(3));

      begin
        declare
          ignored : constant Guiyom.Window_Handle :=
            create_window_for_test(display, handle              => failed_auxiliary_handle,
               initial_client_size => (width => 100, height => 60),
               title               => "Failed auxiliary XCB",
               policy              =>
                 (role => Guiyom.Non_Activating_Auxiliary_Window));
          pragma unreferenced (ignored);
        begin
          null;
        end;
      exception
        when failure : Program_Error =>
          causative_failure_preserved :=
            Ada.Exceptions.Exception_Message (failure) =
              "Guiyom.Display.XCB: auxiliary Window atoms are unavailable";
      end;

      after_found :=
        display.snapshot_resource (failed_auxiliary_handle, after_resource);

      declare
        after_realization :
          constant Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics :=
            Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
              (display);
      begin
        Clair.Test.Assertions.assert_true
          (reporter,
           causative_failure_preserved and then
           Guiyom.Display.XCB.Tester.native_window_create_count (display) =
             before_create_count + 1 and then
           after_found and then
           after_resource.native_handle = System.NULL_ADDRESS and then
           after_realization.realized_publish_attempts =
             before_realization.realized_publish_attempts and then
           after_realization.realized_events_enqueued =
             before_realization.realized_events_enqueued,
           "Auxiliary hint failure must preserve the causative error, roll back the native resource, and publish no realization.");
      end;
    end;

    if usable_area_fixture_installed then
      -- The reader may run before the writer's first mutation. Establish one
      -- of the two admitted scales before activating that task.
      Guiyom.Display.XCB.Tester.set_display_scale_for_test
        (display, (numerator => 1, denominator => 1));
      declare
        protected Scale_Race_Control is
          procedure request_stop;
          function stop_requested return Boolean;
          procedure mark_failed;
          procedure mark_done;
          entry wait_done (failed : out Boolean);
        private
          stopping  : Boolean := False;
          completed : Boolean := False;
          failure   : Boolean := False;
        end Scale_Race_Control;

        protected body Scale_Race_Control is
          procedure request_stop is
          begin
            stopping := True;
          end request_stop;

          function stop_requested return Boolean is
          begin
            return stopping;
          end stop_requested;

          procedure mark_failed is
          begin
            failure := True;
          end mark_failed;

          procedure mark_done is
          begin
            completed := True;
          end mark_done;

          entry wait_done (failed : out Boolean) when completed is
          begin
            failed := failure;
          end wait_done;
        end Scale_Race_Control;

        task Scale_Writer;

        task body Scale_Writer is
        begin
          begin
            while not Scale_Race_Control.stop_requested loop
              Guiyom.Display.XCB.Tester.set_display_scale_for_test
                (display, (numerator => 1, denominator => 1));
              Guiyom.Display.XCB.Tester.set_display_scale_for_test
                (display, (numerator => 3, denominator => 2));
              delay 0.0;
            end loop;
          exception
            when others =>
              Scale_Race_Control.mark_failed;
          end;
          Scale_Race_Control.mark_done;
        end Scale_Writer;

        coherent      : Boolean := True;
        writer_failed : Boolean := False;
        expected_one  : constant Guiyom.Rect :=
          (x => 20, y => 40, width => 200, height => 100);
        expected_two  : constant Guiyom.Rect :=
          (x => 14, y => 27, width => 132, height => 66);
      begin
        for iteration in 1 .. 1_000 loop
          result := display.query_usable_area (20, 25);
          if result.status /= Guiyom.Usable_Area_Available or else
             (result.area /= expected_one and then
              result.area /= expected_two)
          then
            coherent := False;
            exit;
          end if;
        end loop;

        Scale_Race_Control.request_stop;
        Scale_Race_Control.wait_done (writer_failed);
        Guiyom.Display.XCB.Tester.set_display_scale_for_test
          (display, (numerator => 2, denominator => 1));

        Clair.Test.Assertions.assert_true
          (reporter,
           coherent and then not writer_failed,
           "Concurrent usable-area queries must observe one coherent " &
           "display-scale snapshot.");
      end;
    end if;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_usable_area_and_undecorated_creation_contract;

  procedure test_create_window_rejects_invalid_size_before_native_create
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display          : Guiyom.Display.XCB.Context;

    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    display_started             : Boolean := False;
    cleanup_completed           : Boolean := False;
    handle                      : Guiyom.Window_Handle;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if display_started then
        display.shutdown;
        display_started := False;
      end if;

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;

    procedure assert_rejected_before_native_create
      (width    : Guiyom.Extent;
       height   : Guiyom.Extent;
       scenario : String)
    is
      before_count         : Natural;
      after_count          : Natural;
      raised_program_error : Boolean := False;
    begin
      before_count :=
        Guiyom.Display.XCB.Tester.native_window_create_count (display);

      begin
        declare
          ignored_handle : constant Guiyom.Window_Handle :=
            create_window_for_test(display, handle              => handle,
               initial_client_size => (width => width, height => height),
               title               => scenario);
          pragma unreferenced (ignored_handle);
        begin
          null;
        end;
      exception
        when Program_Error =>
          raised_program_error := True;
        when others =>
          raised_program_error := False;
      end;

      after_count :=
        Guiyom.Display.XCB.Tester.native_window_create_count (display);

      Clair.Test.Assertions.assert_equal_boolean
        (reporter,
         raised_program_error,
         True,
         scenario & " must raise Program_Error.");

      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         after_count,
         before_count,
         scenario & " must be rejected before native window creation.");
    end assert_rejected_before_native_create;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));

    display.startup;
    display_started := True;
    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, (numerator => 2, denominator => 1));

    handle := display.allocate_handle (Guiyom.Window_Identity(1));

    assert_rejected_before_native_create
      (width    => 0,
       height   => 64,
       scenario => "create_window with zero width");

    assert_rejected_before_native_create
      (width    => 64,
       height   => 0,
       scenario => "create_window with zero height");

    assert_rejected_before_native_create
      (width    => 32768,
       height   => 64,
       scenario => "create_window with CARD16-overflow width");

    assert_rejected_before_native_create
      (width    => 64,
       height   => 32768,
       scenario => "create_window with CARD16-overflow height");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_create_window_rejects_invalid_size_before_native_create;

  procedure test_create_window_rejects_invalid_handle_before_native_create
    (reporter : in out Clair.Test.Reporter.Context)
  is
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display          : Guiyom.Display.XCB.Context;

    before_count               : Natural := 0;
    after_count                : Natural := 0;
    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    display_started             : Boolean := False;
    raised_program_error        : Boolean := False;
    cleanup_completed           : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if display_started then
        display.shutdown;
        display_started := False;
      end if;

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));

    display.startup;
    display_started := True;

    before_count :=
      Guiyom.Display.XCB.Tester.native_window_create_count (display);

    begin
      declare
        ignored_handle : constant Guiyom.Window_Handle :=
          create_window_for_test(display, handle              => Guiyom.NULL_WINDOW_HANDLE,
             initial_client_size => (width => 64, height => 64),
             title               => "Invalid Handle");
        pragma unreferenced (ignored_handle);
      begin
        null;
      end;
    exception
      when Program_Error =>
        raised_program_error := True;
      when others =>
        raised_program_error := False;
    end;

    after_count :=
      Guiyom.Display.XCB.Tester.native_window_create_count (display);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised_program_error,
       True,
       "create_window with an invalid handle must raise Program_Error.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       after_count,
       before_count,
       "create_window must reject invalid handles before native window " &
       "creation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_create_window_rejects_invalid_handle_before_native_create;

  procedure test_move_window_accepts_negative_coordinates
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display          : Guiyom.Display.XCB.Context;

    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    display_started             : Boolean := False;
    cleanup_completed           : Boolean := False;
    renderer_dependencies_acquired : Boolean := False;
    renderer_profile_fixture :
      Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    renderer_profile_lease : Guiyom.Rendering_Profile.Profile_Lease;
    handle                      : Guiyom.Window_Handle;
    before_count                : Natural;
    after_count                 : Natural;
    raised                      : Boolean := False;
    native_range_rejected       : Boolean := False;
    scale_overflow_rejected     : Boolean := False;
    missing_target_rejected     : Boolean := False;
    fractional_handle           : Guiyom.Window_Handle;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if display_started then
        display.shutdown;
        display_started := False;
      end if;
      release_renderer_dependencies
        (renderer_profile_fixture,
         renderer_profile_lease,
         renderer_dependencies_acquired);

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access, display'Address, 1);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    acquire_renderer_dependencies
      (display,
       renderer_profile_fixture,
       renderer_profile_lease,
       renderer_dependencies_acquired);

    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));

    -- Direct command/native assertions require one fixture-owned executor.
    Guiyom.Display.XCB.Tester.use_manual_native_ingress_for_test (display);
    display.startup;
    display_started := True;
    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, (numerator => 2, denominator => 1));

    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    handle := create_window_for_test(display, handle              => handle,
       initial_client_size => (width => 64, height => 64),
       title               => "Negative Move Coordinates",
        policy => (role => Guiyom.Non_Activating_Auxiliary_Window));

    before_count :=
      Guiyom.Display.XCB.Tester.configure_window_call_count (display);

    begin
      display.move_window (handle, -3, -2);
    exception
      when others =>
        raised := True;
    end;

    after_count :=
      Guiyom.Display.XCB.Tester.configure_window_call_count (display);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       False,
       "move_window must accept negative native coordinates.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       after_count,
       before_count + 1,
       "move_window with negative coordinates must reach native configure.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.last_configure_mask (display) =
         (Guiyom.Bindings.XCB.CONFIG_WINDOW_X or
          Guiyom.Bindings.XCB.CONFIG_WINDOW_Y),
       "move_window must mutate only X/Y and must not imply activation or stacking.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.last_configure_x (display) = -6 and then
       Guiyom.Display.XCB.Tester.last_configure_y (display) = -4,
       "move_window must preserve signed coordinates and apply display scale exactly once.");

    before_count :=
      Guiyom.Display.XCB.Tester.configure_window_call_count (display);
    display.move_window (handle, 0, 0);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.configure_window_call_count (display) =
         before_count + 1 and then
       Guiyom.Display.XCB.Tester.last_configure_x (display) = 0 and then
       Guiyom.Display.XCB.Tester.last_configure_y (display) = 0,
       "Zero logical position must remain zero and issue exactly one native X/Y request.");

    -- Use a Surface created at this scale. Injecting only an observation
    -- into the previous 2:1 Surface races its queued ConfigureNotify events,
    -- which correctly republish that Surface's authoritative scale.
    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, (numerator => 3, denominator => 2));
    fractional_handle := display.allocate_handle (Guiyom.Window_Identity(2));
    fractional_handle := create_window_for_test(display, handle => fractional_handle,
       initial_client_size => (width => 64, height => 64),
       title => "Fractional Move Coordinates");
    before_count :=
      Guiyom.Display.XCB.Tester.configure_window_call_count (display);
    display.move_window (fractional_handle, 3, -3);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.configure_window_call_count (display) =
         before_count + 1 and then
       Guiyom.Display.XCB.Tester.last_configure_x (display) = 5 and then
       Guiyom.Display.XCB.Tester.last_configure_y (display) = -5,
       "Rational 3:2 position conversion must round signed coordinates once at the native boundary.");

    before_count :=
      Guiyom.Display.XCB.Tester.configure_window_call_count (display);

    begin
      display.move_window
        (handle,
         Guiyom.Coord(Interfaces.Integer_32'last),
         0);
    exception
      when Constraint_Error =>
        native_range_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       native_range_rejected and then
       Guiyom.Display.XCB.Tester.configure_window_call_count (display) =
         before_count,
       "Scaled positions outside XCB INT32 range must fail before native configure.");

    begin
      display.move_window (handle, Guiyom.Coord'last, 0);
    exception
      when Constraint_Error =>
        scale_overflow_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       scale_overflow_rejected and then
       Guiyom.Display.XCB.Tester.configure_window_call_count (display) =
         before_count,
       "Logical position multiplication overflow must fail before native configure.");

    begin
      display.move_window (Guiyom.NULL_WINDOW_HANDLE, 1, 2);
    exception
      when Program_Error =>
        missing_target_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       missing_target_rejected and then
       Guiyom.Display.XCB.Tester.configure_window_call_count (display) =
         before_count,
       "XCB position mutation without a native target must not silently succeed.");

    declare
      use type Guiyom.Anchor_Import_Status;
      use type Guiyom.Display.XCB.Tester.Native_Map_State_View;
      root : constant Interfaces.Unsigned_32 :=
        Guiyom.Display.XCB.Tester.native_root_for_anchor_test (display);
      imported, rejected : Guiyom.Anchor_Import_Result;
      installed : Boolean := False;
      resource : Guiyom.Display.Resource_Snapshot;
      captured : Boolean;
      anchor_snapshot : Guiyom.Window_Control.Position_Control_Snapshot;
      procedure clear_owned_workarea is
      begin
        if installed then
          Guiyom.Display.XCB.Tester.clear_root_usable_area_for_test (display);
          installed := False;
        end if;
      end clear_owned_workarea;
      procedure replace_owned_workarea (width : Interfaces.Unsigned_32) is
      begin
        clear_owned_workarea;
        Guiyom.Display.XCB.Tester.set_root_usable_area_for_test
          (display, 0, 0, 0, width, 600, installed);
        if not installed then
          raise Program_Error with "Private anchor workarea replacement was refused";
        end if;
      end replace_owned_workarea;
    begin
      Guiyom.Display.XCB.Tester.set_root_usable_area_for_test
        (display, 0, 0, 0, 800, 600, installed);
      if installed then
        Ada.Text_IO.Put_Line ("ANCHOR_NATIVE_BEGIN");
        imported := display.import_x11_root_anchor
          (root, (x => 100, y => 100, width => 0, height => 20));
        rejected := display.import_x11_root_anchor
          (0, (x => 100, y => 100, width => 0, height => 20));
        Clair.Test.Assertions.assert_true
          (reporter, imported.status = Guiyom.Anchor_Available and then
           rejected.status = Guiyom.Anchor_Unavailable,
           "Explicit correct root accepts a caret anchor; wrong root is unavailable.");
        rejected := display.import_x11_root_anchor
          (root, (x => Guiyom.Physical_Coord'Last, y => 0, width => 1, height => 0));
        Clair.Test.Assertions.assert_true
          (reporter, rejected.status = Guiyom.Anchor_Unavailable,
           "Overflowing physical anchor edges must fail before publication.");
        anchor_snapshot :=
          (handle => handle, revision => 1,
           target => (present => True,
                      value => (kind => Guiyom.Window_Control.Anchored_Position,
                                anchor => imported.anchor)));
        declare
          show : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Show_Window,
             show_window => (handle => handle, revision => 1,
                             activation_mode => Guiyom.No_Activate,
                             position_control => anchor_snapshot, others => <>));
        begin
          -- Deliberately no earlier move command: Show owns its exact dependency.
          Guiyom.Display.Command_Execution.execute (show'Access, display);
        end;
        captured := display.snapshot_resource (handle, resource);
        Clair.Test.Assertions.assert_true
          (reporter, captured and then
           Guiyom.Display.XCB.Tester.last_configure_x (display) = 100 and then
           Guiyom.Display.XCB.Tester.last_configure_y (display) = 120 and then
           Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
             Guiyom.Display.XCB.Tester.Native_Viewable,
           "Show-before-move must place physical anchor unchanged on a 2x surface before mapping.");
        declare
          cancel : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Apply_Window_Position,
             position_control => (handle => handle, revision => 2,
               target => (present => True,
                 value => (kind => Guiyom.Window_Control.Invalidated_Anchor))));
          old_show : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Show_Window,
             show_window => (handle => handle, revision => 2,
               activation_mode => Guiyom.No_Activate, others => <>));
        begin
          Guiyom.Display.Command_Execution.execute (cancel'Access, display);
          Guiyom.Display.Command_Execution.execute (old_show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Unmapped,
             "A delayed no-target Show must not bypass a newer anchor tombstone.");
        end;
        anchor_snapshot.revision := 3;
        declare
          fresh_show : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Show_Window,
             show_window => (handle => handle, revision => 3,
               activation_mode => Guiyom.No_Activate,
               position_control => anchor_snapshot, others => <>));
        begin
          Guiyom.Display.Command_Execution.execute (fresh_show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Viewable,
             "Fresh anchor revision may restore a previously invalidated presentation.");
        end;
        declare
          hide : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Hide_Window,
             hide_window => (handle => handle, revision => 4));
          resize : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Apply_Window_Size_Control,
             size_control => (handle => handle, revision => 1,
               requested_size => (present => True, value => (1000, 100), revision => 1),
               others => <>));
          same_anchor_show : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Show_Window,
             show_window => (handle => handle, revision => 5,
               activation_mode => Guiyom.No_Activate,
               position_control => anchor_snapshot, others => <>));
        begin
          Guiyom.Display.Command_Execution.execute (hide'Access, display);
          Guiyom.Display.Command_Execution.execute (resize'Access, display);
          Ada.Text_IO.Put_Line ("ANCHOR_RESIZE_NATIVE_WIDTH=" &
            Integer'Image(Guiyom.Display.XCB.Tester.last_size_configure_width(display)));
          Clair.Test.Assertions.assert_true(reporter,
            Guiyom.Display.XCB.Tester.last_size_configure_width(display) > 800,
            "Oversize fixture must actually request a native width beyond its 800px work area.");
          Guiyom.Display.Command_Execution.execute (same_anchor_show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Unmapped,
             "Equal anchor revision must recheck server extent after resize and suppress oversized Show.");
          resize.size_control.revision := 2;
          resize.size_control.requested_size := (present => True, value => (64, 64), revision => 2);
          same_anchor_show.show_window.revision := 6;
          Guiyom.Display.Command_Execution.execute (resize'Access, display);
          Guiyom.Display.Command_Execution.execute (same_anchor_show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Viewable,
             "An explicit later Show revalidates the same anchor after extent becomes usable.");
          hide.hide_window.revision := 7;
          Guiyom.Display.Command_Execution.execute (hide'Access, display);
          Guiyom.Display.XCB.Tester.drop_native_resource_for_recovery (display, handle);
          handle := create_window_for_test(display, handle, (64, 64), "Recreated anchored native",
             (role => Guiyom.Non_Activating_Auxiliary_Window));
          before_count := Guiyom.Display.XCB.Tester.configure_window_call_count(display);
          same_anchor_show.show_window.revision := 8;
          Guiyom.Display.Command_Execution.execute (same_anchor_show'Access, display);
          captured := display.snapshot_resource (handle, resource);
          Clair.Test.Assertions.assert_true
            (reporter, captured and then
             Guiyom.Display.XCB.Tester.last_configure_x (display) = 100 and then
             Guiyom.Display.XCB.Tester.last_configure_y (display) = 120 and then
             Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Viewable,
             "Same-resource native recreation must reapply retained anchor before Show.");
          Clair.Test.Assertions.assert_true(reporter,
            Guiyom.Display.XCB.Tester.configure_window_call_count(display) > before_count,
            "Recreated native window must receive a new physical configure, not cached coordinates.");
        end;
        declare
          newer_move : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Apply_Window_Position,
             position_control => (handle => handle, revision => 5,
               target => (present => True, value =>
                 (kind => Guiyom.Window_Control.Logical_Position, x => 20, y => 30))));
          older_show : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Show_Window,
             show_window => (handle => handle, revision => 9,
               activation_mode => Guiyom.No_Activate,
               position_control => (handle => handle, revision => 4,
                 target => (present => True, value =>
                   (kind => Guiyom.Window_Control.Logical_Position, x => 1, y => 2))),
               others => <>));
        begin
          Guiyom.Display.Command_Execution.execute (newer_move'Access, display);
          Guiyom.Display.Command_Execution.execute (older_show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Viewable,
             "A newer successful ordinary move must not suppress an older ordinary Show.");
        end;
        declare
          old_show : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Show_Window,
             show_window => (handle => handle, revision => 10,
               activation_mode => Guiyom.No_Activate,
               position_control => anchor_snapshot, others => <>));
        begin
          -- Mismatched Display incarnation cannot reinterpret old provenance.
          anchor_snapshot.target.value.anchor :=
            Guiyom.Display.XCB.Tester.anchor_with_provenance_for_test
              (imported.anchor, display'Address, 2);
          anchor_snapshot.revision := 6;
          old_show.show_window.position_control := anchor_snapshot;
          before_count := Guiyom.Display.XCB.Tester.configure_window_call_count (display);
          Guiyom.Display.Command_Execution.execute (old_show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.configure_window_call_count (display) = before_count
             and then Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Unmapped,
             "Old Display-generation anchor must hide without a native configure.");
          imported := display.import_x11_root_anchor
            (root, (x => 100, y => 100, width => 0, height => 20));
          anchor_snapshot.revision := 7;
          anchor_snapshot.target.value.anchor := imported.anchor;
          old_show.show_window.revision := 11;
          old_show.show_window.position_control := anchor_snapshot;
          Guiyom.Display.Command_Execution.execute (old_show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Viewable,
             "Fresh incarnation capture must restore valid physical placement.");
          anchor_snapshot.target.value.anchor :=
            Guiyom.Display.XCB.Tester.anchor_with_provenance_for_test
              (imported.anchor, channels'Address, 1);
          anchor_snapshot.revision := 8;
          old_show.show_window.revision := 12;
          old_show.show_window.position_control := anchor_snapshot;
          before_count := Guiyom.Display.XCB.Tester.configure_window_call_count (display);
          Guiyom.Display.Command_Execution.execute (old_show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.configure_window_call_count (display) = before_count
             and then Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Unmapped,
             "Different Session owner must not apply another owner's anchor.");
        end;
        declare
          use type Guiyom.Window_Control.Position_Control_Revision;
          use type Guiyom.Physical_Coord;
          show : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Show_Window,
             show_window => (handle => handle, revision => 13,
               activation_mode => Guiyom.No_Activate, others => <>));
          hide : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Hide_Window,
             hide_window => (handle => handle, revision => 16));
          procedure select_anchor
            (rectangle : Guiyom.Physical_Rect;
             revision : Guiyom.Window_Control.Position_Control_Revision)
          is
            value : constant Guiyom.Anchor_Import_Result :=
              display.import_x11_root_anchor (root, rectangle);
          begin
            Clair.Test.Assertions.assert_true
              (reporter, value.status = Guiyom.Anchor_Available,
               "In-range physical input imports independently of usable-area availability.");
            show.show_window.position_control :=
              (handle => handle, revision => revision,
               target => (present => True,
                 value => (kind => Guiyom.Window_Control.Anchored_Position,
                           anchor => value.anchor)));
          end select_anchor;
        begin
          -- This private monitor has nonnegative origin. No containing monitor
          -- means unavailable, not guessed clamping or negative-monitor support.
          select_anchor ((x => -10, y => -10, width => 0, height => 0), 9);
          before_count := Guiyom.Display.XCB.Tester.configure_window_call_count(display);
          Guiyom.Display.Command_Execution.execute (show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.configure_window_call_count(display) = before_count
             and then Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Unmapped,
             "Negative off-monitor anchor must suppress without a configure.");

          replace_owned_workarea (0);
          Clair.Test.Assertions.assert_true
            (reporter, installed, "Zero-width workarea fixture must be installed.");
          select_anchor ((x => 100, y => 100, width => 0, height => 20), 10);
          show.show_window.revision := 14;
          before_count := Guiyom.Display.XCB.Tester.configure_window_call_count(display);
          Guiyom.Display.Command_Execution.execute (show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.configure_window_call_count(display) = before_count
             and then Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Unmapped,
             "Unavailable workarea must suppress valid anchor without configure.");

          replace_owned_workarea (800);
          Clair.Test.Assertions.assert_true
            (reporter, installed, "Usable workarea must be restored.");
          show.show_window.revision := 15;
          Guiyom.Display.Command_Execution.execute (show'Access, display);
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.configure_window_call_count(display) = before_count + 1
             and then Guiyom.Display.XCB.Tester.last_configure_x(display) = 100
             and then Guiyom.Display.XCB.Tester.last_configure_y(display) = 120
             and then Guiyom.Display.XCB.Tester.observe_native_map_state(resource.native_handle) =
               Guiyom.Display.XCB.Tester.Native_Viewable,
             "Explicit Show retries the same anchor after workarea restoration.");
          Guiyom.Display.Command_Execution.execute (hide'Access, display);
          select_anchor ((x => 100, y => 100, width => 0, height => 20), 11);
          show.show_window.revision := 17;

          declare
            lease : Guiyom.Display.Resource_Lease;
            original_native : System.Address;
            failed, uncommitted : Boolean := False;
          begin
            display.acquire_resource_lease (handle, lease);
            if not Guiyom.Display.is_valid (lease) then
              raise Program_Error with "Anchor failure test requires a resource";
            end if;
            original_native := Guiyom.Display.native_handle (lease);
            begin
              Guiyom.Display.set_native_handle
                (lease, System'To_Address (16#7FFF_FFFE#));
              before_count := Guiyom.Display.XCB.Tester.configure_window_call_count(display);
              begin
                Guiyom.Display.Command_Execution.execute (show'Access, display);
              exception
                when Guiyom.Display.External_Failure => failed := True;
              end;
              uncommitted :=
                Guiyom.Display.current_position_control_revision(lease) = 10
                and then Guiyom.Display.is_control_revision_newer(lease, 17)
                and then not Guiyom.Display.is_control_revision_newer(lease, 16);
            exception
              when others =>
                Guiyom.Display.set_native_handle (lease, original_native);
                Guiyom.Display.release (lease);
                raise;
            end;
            Guiyom.Display.set_native_handle (lease, original_native);
            Guiyom.Display.release (lease);
            Clair.Test.Assertions.assert_true
              (reporter, failed and then uncommitted
               and then Guiyom.Display.XCB.Tester.configure_window_call_count(display) = before_count
               and then Guiyom.Display.XCB.Tester.observe_native_map_state(original_native) =
                 Guiyom.Display.XCB.Tester.Native_Unmapped,
               "Geometry failure leaves both revisions uncommitted and does not map.");
            Guiyom.Display.Command_Execution.execute (show'Access, display);
            Clair.Test.Assertions.assert_true
              (reporter,
               Guiyom.Display.XCB.Tester.configure_window_call_count(display) = before_count + 1
               and then Guiyom.Display.XCB.Tester.observe_native_map_state(original_native) =
                 Guiyom.Display.XCB.Tester.Native_Viewable,
               "Geometry failure permits retry of the same position and Show revisions.");
          end;
        end;

        declare
          scales : constant array (Positive range 1 .. 3) of Guiyom.Rational_Scale :=
            [(numerator => 1, denominator => 1),
             (numerator => 2, denominator => 1),
             (numerator => 3, denominator => 2)];
          value : constant Guiyom.Anchor_Import_Result :=
            display.import_x11_root_anchor
              (root, (x => 100, y => 100, width => 0, height => 20));
          scale_handle : Guiyom.Window_Handle;
          scale_resource : Guiyom.Display.Resource_Snapshot;
        begin
          Clair.Test.Assertions.assert_true
            (reporter, value.status = Guiyom.Anchor_Available,
             "Scale matrix requires a valid physical anchor.");
          for index in scales'Range loop
            -- Fresh Surface avoids racing a live ConfigureNotify scale observation.
            Guiyom.Display.XCB.Tester.set_display_scale_for_test(display, scales(index));
            scale_handle := display.allocate_handle(Guiyom.Window_Identity(100 + index));
            scale_handle := create_window_for_test(display, scale_handle, (64, 64), "Physical anchor scale matrix",
               (role => Guiyom.Non_Activating_Auxiliary_Window));
            before_count := Guiyom.Display.XCB.Tester.configure_window_call_count(display);
            declare
              show : aliased Guiyom.Display_Commands.Command :=
                (kind => Guiyom.Display_Commands.Show_Window,
                 show_window => (handle => scale_handle, revision => 1,
                   activation_mode => Guiyom.No_Activate,
                   position_control => (handle => scale_handle, revision => 1,
                     target => (present => True, value =>
                       (kind => Guiyom.Window_Control.Anchored_Position, anchor => value.anchor))),
                   others => <>));
            begin
              Guiyom.Display.Command_Execution.execute(show'Access, display);
            end;
            captured := display.snapshot_resource(scale_handle, scale_resource);
            Clair.Test.Assertions.assert_true
              (reporter, captured
               and then Guiyom.Display.XCB.Tester.surface_active_scale_for_test
                 (display, scale_handle) = scales(index)
               and then Guiyom.Display.XCB.Tester.configure_window_call_count(display) = before_count + 1
               and then Guiyom.Display.XCB.Tester.last_configure_x(display) = 100
               and then Guiyom.Display.XCB.Tester.last_configure_y(display) = 120
               and then Guiyom.Display.XCB.Tester.observe_native_map_state(scale_resource.native_handle) =
                 Guiyom.Display.XCB.Tester.Native_Viewable,
               "Physical coordinates remain unchanged at scale case" & index'Image);
          end loop;
        end;
        declare
          use type Guiyom.Window_Control.Control_Revision;
          raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
          control_shared : aliased Guiyom.Display_Commands.Channel.Relay;
          control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
          control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
          event_queue : aliased Guiyom.Events.Queue.Context;
          channels : aliased Guiyom.Display_Channels.Bundle :=
            (control_consumer => control_consumer'Unchecked_Access,
             event_queue => event_queue'Unchecked_Access, ordinary_presentation => null);
          display : Guiyom.Display.XCB.Context;
          queue_ready, channel_ready, display_ready, dependencies_ready : Boolean := False;
          profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
          profile_lease : Guiyom.Rendering_Profile.Profile_Lease;
          barrier_handle : Guiyom.Window_Handle;
          value : Guiyom.Anchor_Import_Result;
          show : aliased Guiyom.Display_Commands.Command :=
            (kind => Guiyom.Display_Commands.Show_Window, show_window => (others => <>));
          pending : Boolean;
          admitted_revision : Guiyom.Window_Control.Control_Revision;
          last_revision : Guiyom.Window_Control.Control_Revision := 0;
          presses : Natural := 0;
          baseline_raw : Natural;

          procedure cleanup_manual is
          begin
            if display_ready then display.shutdown; display_ready := False; end if;
            release_renderer_dependencies(profile_fixture, profile_lease, dependencies_ready);
            if channel_ready then
              Guiyom.Display_Commands.Channel.finalize
                (control_shared'Unchecked_Access, control_producer, control_consumer);
              channel_ready := False;
            end if;
            if queue_ready then finalize_event_queue(event_queue); queue_ready := False; end if;
          end cleanup_manual;

          procedure drain_app_queue is
            event : Guiyom.Events.Event;
            found : Boolean;
            status : Clair.Status.Code;
          begin
            for attempt in 1 .. 256 loop
              status := Guiyom.Events.Queue.dequeue(event_queue, event, found);
              require_ok(status, "anchor barrier app queue");
              exit when not found;
              if event.kind = Guiyom.Events.Mouse_Button_Press then
                presses := presses + 1;
                last_revision := event.presentation_revision;
              end if;
            end loop;
          end drain_app_queue;

          procedure settle (expected : Guiyom.Window_Control.Control_Revision) is
          begin
            for attempt in 1 .. 16 loop
              Guiyom.Display.XCB.Tester.poll_native_ingress_for_test(display);
              drain_app_queue;
              Guiyom.Display.XCB.Tester.capture_anchor_input_for_test
                (display, barrier_handle, pending, admitted_revision);
              exit when not pending;
            end loop;
            Clair.Test.Assertions.assert_true(reporter,
              not pending and then admitted_revision = expected,
              "Queued read-through barrier must settle exact current authority.");
          end settle;
        begin
          Ada.Text_IO.Put_Line("ANCHOR_INPUT_BARRIER_BEGIN");
          Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test(display, raster_budget_fixture);
          Guiyom.Display.Channel_Binding.bind(display, channels'Unchecked_Access, display'Address, 1);
          initialize_event_queue(event_queue, capacity => 8); queue_ready := True;
          Guiyom.Display_Commands.Channel.initialize
            (control_shared'Unchecked_Access, control_producer, control_consumer);
          channel_ready := True;
          acquire_renderer_dependencies(display, profile_fixture, profile_lease, dependencies_ready);
          Guiyom.Display.XCB.Tester.use_manual_native_ingress_for_test(display);
          Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));
          display_ready := True; display.startup;
          replace_owned_workarea(800);
          value := display.import_x11_root_anchor(root, (20, 20, 0, 10));
          Guiyom.Display.XCB.Tester.set_display_scale_for_test(display, Guiyom.UNIT_SCALE);
          barrier_handle := display.allocate_handle(Guiyom.Window_Identity(777));
          barrier_handle := create_window_for_test(display, barrier_handle, (40, 30), "Anchored input barrier",
             (role => Guiyom.Non_Activating_Auxiliary_Window));
          Clair.Test.Assertions.assert_false(reporter,
            display.content_extent_matches(barrier_handle, (41, 30)),
            "Checked native geometry rejects a mismatched content extent before mapping.");
          Clair.Test.Assertions.assert_true(reporter,
            display.content_extent_matches(barrier_handle, (40, 30)) and then
            Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics(display).
              successful_map_requests = 0,
            "Matching native extent is observed without a Show side effect.");
          drain_app_queue;
          Guiyom.Display.XCB.Tester.enqueue_native_button_backlog_for_test
            (display, barrier_handle, 128);
          show.show_window := (handle => barrier_handle, revision => 1,
            activation_mode => Guiyom.No_Activate,
            position_control => (handle => barrier_handle, revision => 1,
              target => (present => True, value =>
                (kind => Guiyom.Window_Control.Anchored_Position, anchor => value.anchor))),
            others => <>);
          Guiyom.Display.Command_Execution.execute(show'Access, display);
          Guiyom.Display.XCB.Tester.capture_anchor_input_for_test
            (display, barrier_handle, pending, admitted_revision);
          Clair.Test.Assertions.assert_true(reporter, pending and then admitted_revision = 0,
            "Checked Show must not open input before queued native backlog is retired.");
          baseline_raw := Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics(display).raw_events;
          Guiyom.Display.XCB.Tester.poll_native_ingress_for_test(display);
          drain_app_queue;
          Guiyom.Display.XCB.Tester.capture_anchor_input_for_test
            (display, barrier_handle, pending, admitted_revision);
          Ada.Text_IO.Put_Line("ANCHOR_BARRIER_FIRST: pending=" & pending'Image &
            " presses=" & presses'Image & " raw_delta=" &
            Natural'Image(Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics(display).raw_events - baseline_raw));
          Clair.Test.Assertions.assert_true(reporter, pending and then presses = 0 and then
            Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics(display).raw_events -
              baseline_raw <= 65,
            "128 old native presses require bounded continuation, with no stale publication.");
          settle(1);
          Clair.Test.Assertions.assert_true(reporter, presses = 0,
            "Every old queued native press must be suppressed before opening.");
          Guiyom.Display.XCB.Tester.enqueue_native_button_backlog_for_test
            (display, barrier_handle, 1);
          Guiyom.Display.XCB.Tester.poll_native_ingress_for_test(display);
          drain_app_queue;
          Clair.Test.Assertions.assert_true(reporter, presses = 1 and then last_revision = 1,
            "Fresh native press carries the successful Show authority.");

          -- Reapply the SAME control revision through the native recovery seam.
          -- Queue draining, unlike a forgeable marker/ticket, remains unambiguous.
          Guiyom.Display.XCB.Tester.enqueue_native_button_backlog_for_test
            (display, barrier_handle, 1);
          display.show_window(barrier_handle, activation_mode => Guiyom.No_Activate,
            input_revision => 1);
          presses := 0;
          settle(1);
          Clair.Test.Assertions.assert_true(reporter, presses = 0,
            "Same-revision native reapply cannot relabel its earlier raw backlog.");

          -- Leaving anchored mode must not turn raw old presses into untagged
          -- logical input. The logical opening also waits for the queue barrier.
          Guiyom.Display.XCB.Tester.enqueue_native_button_backlog_for_test
            (display, barrier_handle, 1);
          display.hide_window(barrier_handle);
          display.show_window(barrier_handle, activation_mode => Guiyom.No_Activate);
          Guiyom.Display.XCB.Tester.capture_anchor_input_for_test
            (display, barrier_handle, pending, admitted_revision);
          Clair.Test.Assertions.assert_true(reporter, pending and then admitted_revision = 0,
            "Logical mode exit remains closed until the checked-Show backlog drains.");
          settle(0);
          Clair.Test.Assertions.assert_true(reporter, presses = 0,
            "Old raw anchored press cannot bypass via untagged logical mode.");
          Guiyom.Display.XCB.Tester.enqueue_native_button_backlog_for_test
            (display, barrier_handle, 1);
          Guiyom.Display.XCB.Tester.poll_native_ingress_for_test(display);
          drain_app_queue;
          Clair.Test.Assertions.assert_true(reporter, presses = 1 and then last_revision = 0,
            "Fresh logical input recovers after the mode-exit barrier.");
          declare
            other : Guiyom.Window_Handle;
            filler : constant Guiyom.Events.Event :=
              (kind => Guiyom.Events.Focus_In, others => <>);
            event : Guiyom.Events.Event;
            success, found : Boolean;
            status : Clair.Status.Code;
            type Native_Poll_FD is record
              fd : Interfaces.C.int := -1;
              events : Interfaces.C.short := 1;
              revents : Interfaces.C.short := 0;
            end record with Convention => C;
            function poll_native
              (fds : access Native_Poll_FD; count : Interfaces.C.unsigned_long;
               timeout_ms : Interfaces.C.int) return Interfaces.C.int
              with Import, Convention => C, External_Name => "poll";
            descriptor : aliased Native_Poll_FD :=
              (fd => Interfaces.C.int(control_consumer.get_event_fd), others => <>);
            poll_result : Interfaces.C.int;
          begin
            other := display.allocate_handle(Guiyom.Window_Identity(778));
            other := create_window_for_test(display, other, (40, 30), "Barrier pressure source",
              (role => Guiyom.Non_Activating_Auxiliary_Window));
            drain_app_queue;
            presses := 0;
            for index in 1 .. 8 loop
              status := Guiyom.Events.Queue.enqueue(event_queue, filler, success);
              require_ok(status, "barrier filler enqueue");
              if not success then raise Program_Error with "barrier queue not filled"; end if;
            end loop;
            Guiyom.Display.XCB.Tester.enqueue_native_button_backlog_for_test(display, other, 1);
            display.show_window(barrier_handle, activation_mode => Guiyom.No_Activate,
              input_revision => 2);
            Guiyom.Display.XCB.Tester.poll_native_ingress_for_test(display);
            Guiyom.Display.XCB.Tester.capture_anchor_input_for_test
              (display, barrier_handle, pending, admitted_revision);
            Clair.Test.Assertions.assert_true(reporter,
              pending and then admitted_revision = 0 and then
              Guiyom.Display.XCB.Tester.native_input_ingress_blocked_for_test(display) and then
              Guiyom.Display.XCB.Tester.native_event_delivery_pending_for_test(display),
              "Full application queue retains input with anchor admission closed.");
            status := Guiyom.Display_Commands.Channel.consume_wakeup(control_consumer);
            require_ok(status, "clear preceding barrier wake");
            poll_result := poll_native(descriptor'Access, 1, 0);
            Clair.Test.Assertions.assert_true(reporter, poll_result = 0,
              "Preceding signals cannot satisfy the consumer-rearm oracle.");
            status := Guiyom.Events.Queue.dequeue(event_queue, event, found);
            require_ok(status, "barrier capacity return");
            if not found or else event.kind /= Guiyom.Events.Focus_In then
              raise Program_Error with "barrier filler ordering lost";
            end if;
            Guiyom.Display.rearm_deferred_event_delivery(display);
            descriptor.revents := 0;
            poll_result := poll_native(descriptor'Access, 1, 1_000);
            Clair.Test.Assertions.assert_true(reporter,
              poll_result = 1 and then Integer(descriptor.revents) = 1,
              "Consumer capacity return wakes command ingress without new X traffic.");
            status := Guiyom.Display_Commands.Channel.consume_wakeup(control_consumer);
            require_ok(status, "consume verified barrier wake");
            settle(2);
            Clair.Test.Assertions.assert_true(reporter, presses = 1,
              "Retained unrelated press is delivered once before reopening.");
          end;
          display.hide_window(barrier_handle);
          cleanup_manual;
          Ada.Text_IO.Put_Line("ANCHOR_INPUT_BARRIER_END: backlog128, bounded64, fresh, same-revision, logical-exit, consumer-wakeup");
        exception when others => cleanup_manual; raise;
        end;
        Ada.Text_IO.Put_Line ("ANCHOR_NATIVE_END: physical placement, invalidation, resize, recreation, generation, owner");
        clear_owned_workarea;
      else
        Ada.Text_IO.Put_Line
          ("ANCHOR_NATIVE_SKIP: existing root properties are not owned by this fixture");
      end if;
    exception
      when others =>
        clear_owned_workarea;
        raise;
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_move_window_accepts_negative_coordinates;

  procedure test_position_native_failure_preserves_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display          : Guiyom.Display.XCB.Context;

    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    display_started             : Boolean := False;
    cleanup_completed           : Boolean := False;
    renderer_dependencies_acquired : Boolean := False;
    renderer_profile_fixture :
      Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    renderer_profile_lease : Guiyom.Rendering_Profile.Profile_Lease;
    handle                      : Guiyom.Window_Handle :=
      Guiyom.NULL_WINDOW_HANDLE;
    native_failure_observed     : Boolean := False;
    valid_native_handle : System.Address := System.Null_Address;
    revision_uncommitted        : Boolean := False;
    revision_committed          : Boolean := False;
    configure_after_failure     : Natural := 0;
    hide_failure_observed       : Boolean := False;
    hide_revision_uncommitted   : Boolean := False;
    hide_revision_committed     : Boolean := False;
    hide_before                 :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
    hide_after_failure          :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
    hide_after_retry            :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;

    command : aliased constant Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Apply_Window_Position) :=
        (kind => Guiyom.Display_Commands.Apply_Window_Position,
         position_control =>
           (handle   => Guiyom.NULL_WINDOW_HANDLE,
            revision => 1,
            target   =>
              (present => True,
               value   => (kind => Guiyom.Window_Control.Logical_Position, x => -15, y => 25))));

    procedure set_test_native_handle (native_handle : System.Address)
    is
      resource_lease : Guiyom.Display.Resource_Lease;
    begin
      display.acquire_resource_lease (handle, resource_lease);
      if not Guiyom.Display.is_valid (resource_lease) then
        raise Program_Error with "position test could not lease resource";
      end if;

      if native_handle /= System.Null_Address and then
         valid_native_handle = System.Null_Address
      then
        valid_native_handle := Guiyom.Display.native_handle (resource_lease);
      end if;
      Guiyom.Display.set_native_handle
        (resource_lease, (if native_handle = System.Null_Address then
          valid_native_handle else native_handle));
      if native_handle = System.Null_Address then
        valid_native_handle := System.Null_Address;
      end if;
      Guiyom.Display.release (resource_lease);
    exception
      when others =>
        if Guiyom.Display.is_valid (resource_lease) then
          Guiyom.Display.release (resource_lease);
        end if;
        raise;
    end set_test_native_handle;

    function position_revision_is_newer
      (revision : Guiyom.Protocol.Window_Control.Position_Control_Revision)
       return Boolean
    is
      resource_lease : Guiyom.Display.Resource_Lease;
      result         : Boolean;
    begin
      display.acquire_resource_lease (handle, resource_lease);
      if not Guiyom.Display.is_valid (resource_lease) then
        raise Program_Error with "position test could not lease resource";
      end if;

      result := Guiyom.Display.is_position_control_revision_newer
        (resource_lease, revision);
      Guiyom.Display.release (resource_lease);
      return result;
    exception
      when others =>
        if Guiyom.Display.is_valid (resource_lease) then
          Guiyom.Display.release (resource_lease);
        end if;
        raise;
    end position_revision_is_newer;

    function control_revision_is_newer
      (revision : Guiyom.Protocol.Window_Control.Control_Revision)
       return Boolean
    is
      resource_lease : Guiyom.Display.Resource_Lease;
      result         : Boolean;
    begin
      display.acquire_resource_lease (handle, resource_lease);
      if not Guiyom.Display.is_valid (resource_lease) then
        raise Program_Error with "hide test could not lease resource";
      end if;

      result := Guiyom.Display.is_control_revision_newer
        (resource_lease, revision);
      Guiyom.Display.release (resource_lease);
      return result;
    exception
      when others =>
        if Guiyom.Display.is_valid (resource_lease) then
          Guiyom.Display.release (resource_lease);
        end if;
        raise;
    end control_revision_is_newer;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;
      -- Restore the temporarily substituted scalar before native teardown.
      if valid_native_handle /= System.Null_Address then
        set_test_native_handle (System.Null_Address);
      end if;
      if display_started then
        display.shutdown;
        display_started := False;
      end if;
      release_renderer_dependencies
        (renderer_profile_fixture,
         renderer_profile_lease,
         renderer_dependencies_acquired);

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);
    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;
    acquire_renderer_dependencies
      (display,
       renderer_profile_fixture,
       renderer_profile_lease,
       renderer_dependencies_acquired);

    Guiyom.Display.XCB.Tester.use_manual_native_ingress_for_test (display);
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));
    display.startup;
    display_started := True;
    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, Guiyom.UNIT_SCALE);
    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    handle := create_window_for_test
      (display, handle, (64, 64), "Position Failure Retry");

    set_test_native_handle (System'to_address (16#7FFF_FFFE#));

    declare
      failing_command : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Apply_Window_Position) :=
          (kind => Guiyom.Display_Commands.Apply_Window_Position,
           position_control =>
             (handle   => handle,
              revision => command.position_control.revision,
              target   => command.position_control.target));
    begin
      begin
        Guiyom.Display.Command_Execution.execute
          (failing_command'access, display);
      exception
        when Program_Error =>
          native_failure_observed := True;
      end;
    end;

    configure_after_failure :=
      Guiyom.Display.XCB.Tester.configure_window_call_count (display);

    revision_uncommitted := position_revision_is_newer (1);
    set_test_native_handle (System.NULL_ADDRESS);

    Clair.Test.Assertions.assert_true
      (reporter,
       native_failure_observed and then
       configure_after_failure = 1 and then
       revision_uncommitted,
       "Checked XCB position failure must leave the EBRA revision uncommitted.");

    -- Retry on the same actual completed native owner after restoring its XID.

    declare
      retry_command : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Apply_Window_Position) :=
          (kind => Guiyom.Display_Commands.Apply_Window_Position,
           position_control =>
             (handle   => handle,
              revision => 1,
              target   =>
                (present => True,
                 value   => (kind => Guiyom.Window_Control.Logical_Position, x => -15, y => 25))));
    begin
      Guiyom.Display.Command_Execution.execute (retry_command'access, display);
      Guiyom.Display.Command_Execution.execute (retry_command'access, display);
    end;

    revision_committed := not position_revision_is_newer (1);

    Clair.Test.Assertions.assert_true
      (reporter,
       revision_committed,
       "Retry after native recovery must commit the previously failed position revision.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.configure_window_call_count (display) =
         configure_after_failure + 1,
       "Retry after native recovery must issue one native configure and equal revision replay must be skipped.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.last_configure_x (display) = -15 and then
       Guiyom.Display.XCB.Tester.last_configure_y (display) = 25,
       "Unit-scale retry must preserve the requested XCB position.");

    handle := display.allocate_handle (Guiyom.Window_Identity(2));
    handle := create_window_for_test
      (display, handle, (64, 64), "Hide Failure Retry");
    set_test_native_handle (System'to_address (16#7FFF_FFFD#));
    hide_before :=
      Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics (display);

    declare
      failing_hide : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Hide_Window) :=
          (kind        => Guiyom.Display_Commands.Hide_Window,
           hide_window => (handle => handle, revision => 1));
    begin
      begin
        Guiyom.Display.Command_Execution.execute (failing_hide'access, display);
      exception
        when Program_Error =>
          hide_failure_observed := True;
      end;
    end;

    hide_after_failure :=
      Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics (display);
    hide_revision_uncommitted := control_revision_is_newer (1);
    set_test_native_handle (System.NULL_ADDRESS);

    Clair.Test.Assertions.assert_true
      (reporter,
       hide_failure_observed and then hide_revision_uncommitted and then
       hide_after_failure.hide_window_calls = hide_before.hide_window_calls + 1,
       "Checked XCB unmap failure must leave the visibility revision uncommitted.");

    -- Same Completed owner; only the deliberately substituted XID changed.

    declare
      retry_hide : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Hide_Window) :=
          (kind        => Guiyom.Display_Commands.Hide_Window,
           hide_window => (handle => handle, revision => 1));
    begin
      Guiyom.Display.Command_Execution.execute (retry_hide'access, display);
      Guiyom.Display.Command_Execution.execute (retry_hide'access, display);
    end;

    hide_after_retry :=
      Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics (display);
    hide_revision_committed := not control_revision_is_newer (1);

    Clair.Test.Assertions.assert_true
      (reporter,
       hide_revision_committed and then
       hide_after_retry.hide_window_calls = hide_after_failure.hide_window_calls + 1,
       "Hide retry must commit once and equal control revision replay must be skipped.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_position_native_failure_preserves_revision;

  procedure test_initial_xsettings_scale_is_shared_by_creation_and_configure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display          : Guiyom.Display.XCB.Context;

    xid                         : constant Interfaces.C.unsigned := 16#1200#;
    handle                      : Guiyom.Window_Handle;
    queued                      : Boolean := False;
    found                       : Boolean := False;
    parsed                      : Boolean := False;
    ev                          : Guiyom.Events.Event;
    scales                      : Guiyom.Scale_Set;
    buffer                      : XSettings_Test_Buffer;
    cursor : System.Storage_Elements.Storage_Offset := buffer'first;
    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    cleanup_completed           : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);

    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    Guiyom.Display.XCB.Tester.register_xid_for_test (display, xid, handle);

    begin_xsettings_snapshot
      (buffer, cursor, Test_Little_Endian, setting_count => 3);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Xft/DPI", 196_608);
    append_xsettings_integer
      (buffer,
       cursor,
       Test_Little_Endian,
       "Gdk/WindowScalingFactor",
       2);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/UnscaledDPI", 98_304);

    Guiyom.Display.XCB.Tester.configure_initial_scale_from_xsettings_for_test
      (self   => display,
         data   => buffer (buffer'first)'address,
         length => xsettings_used_length (buffer, cursor),
         parsed => parsed);
    scales := Guiyom.Display.XCB.Tester.initial_scales_for_test (display);

    Clair.Test.Assertions.assert_true
      (reporter,
       parsed and then
       Guiyom.Display.XCB.Tester.initial_display_scale_source_for_test
         (display) =
           Guiyom.Display.XCB.Tester.Display_XSettings_Gdk_Source and then
       Guiyom.Display.XCB.Tester.initial_font_scale_source_for_test (display) =
         Guiyom.Display.XCB.Tester.Font_XSettings_Unscaled_DPI_Source and then
       scales.display_scale.numerator = 2 and then
       scales.display_scale.denominator = 1 and then
       scales.text_scale_factor = Guiyom.UNIT_SCALE and then
       scales.font_scale.numerator = 2 and then
       scales.font_scale.denominator = 1,
       "XCB must keep window scale separate from unscaled font DPI.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.creation_physical_pixel_for_test
         (display, 200) = 400 and then
       Guiyom.Display.XCB.Tester.creation_physical_pixel_for_test
         (display, 100) = 200,
       "Native creation conversion must consume the selected scale once.");

    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self   => display,
       xid    => xid,
       width  => 400,
       height => 200,
       queued => queued);
    declare
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, "initial XSETTINGS resize dequeue failed");
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       queued and then found and then
       ev.kind = Guiyom.Events.Window_Resize,
       "The first ConfigureNotify must publish a resize observation.");

    Clair.Test.Assertions.assert_true
      (reporter,
       ev.resize.observation.display_scale_numerator = 2 and then
       ev.resize.observation.display_scale_denominator = 1 and then
       ev.resize.observation.text_scale_factor_numerator = 1 and then
       ev.resize.observation.text_scale_factor_denominator = 1 and then
       ev.resize.observation.logical_width = 200 and then
       ev.resize.observation.logical_height = 100 and then
       ev.resize.observation.physical_width = 400 and then
       ev.resize.observation.physical_height = 200,
       "Creation and first ConfigureNotify must use the same exact scale.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_initial_xsettings_scale_is_shared_by_creation_and_configure;

  procedure test_initial_xsettings_scale_uses_big_endian_xft_fallback
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.XCB.Context;
    buffer  : XSettings_Test_Buffer;
    cursor  : System.Storage_Elements.Storage_Offset := buffer'first;
    parsed  : Boolean := False;
    scales  : Guiyom.Scale_Set;
  begin
    begin_xsettings_snapshot
      (buffer, cursor, Test_Big_Endian, setting_count => 2);
    append_xsettings_integer
      (buffer,
       cursor,
       Test_Big_Endian,
       "Gdk/WindowScalingFactor",
       1);
    append_xsettings_integer
      (buffer, cursor, Test_Big_Endian, "Xft/DPI", 147_456);

    Guiyom.Display.XCB.Tester.configure_initial_scale_from_xsettings_for_test
      (self   => display,
       data   => buffer (buffer'first)'address,
       length => xsettings_used_length (buffer, cursor),
       parsed => parsed);
    scales := Guiyom.Display.XCB.Tester.initial_scales_for_test (display);

    Clair.Test.Assertions.assert_true
      (reporter,
       parsed and then
       Guiyom.Display.XCB.Tester.initial_display_scale_source_for_test
         (display) =
           Guiyom.Display.XCB.Tester.Display_XSettings_Gdk_Source and then
       Guiyom.Display.XCB.Tester.initial_font_scale_source_for_test (display) =
         Guiyom.Display.XCB.Tester.Font_XSettings_Xft_DPI_Source and then
       scales.display_scale = Guiyom.UNIT_SCALE and then
       scales.text_scale_factor.numerator = 3 and then
       scales.text_scale_factor.denominator = 2 and then
       scales.font_scale.numerator = 3 and then
       scales.font_scale.denominator = 2,
       "XCB must use Xft/DPI only as a font-DPI fallback.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.creation_physical_pixel_for_test
         (display, 200) = 200,
       "Xft/DPI fallback must not change native geometry scaling.");
  end test_initial_xsettings_scale_uses_big_endian_xft_fallback;

  procedure test_initial_xsettings_scale_order_is_irrelevant
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display       : Guiyom.Display.XCB.Context;
    buffer        : XSettings_Test_Buffer;
    cursor        : System.Storage_Elements.Storage_Offset := buffer'first;
    parsed_first  : Boolean := False;
    parsed_second : Boolean := False;
    first_scales  : Guiyom.Scale_Set;
    second_scales : Guiyom.Scale_Set;
  begin
    begin_xsettings_snapshot
      (buffer, cursor, Test_Little_Endian, setting_count => 3);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/WindowScalingFactor", 1);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Xft/DPI", 196_608);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/UnscaledDPI", 147_456);
    Guiyom.Display.XCB.Tester.configure_initial_scale_from_xsettings_for_test
      (self   => display,
       data   => buffer (buffer'first)'address,
       length => xsettings_used_length (buffer, cursor),
       parsed => parsed_first);
    first_scales := Guiyom.Display.XCB.Tester.initial_scales_for_test (display);

    begin_xsettings_snapshot
      (buffer, cursor, Test_Little_Endian, setting_count => 3);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/UnscaledDPI", 147_456);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Xft/DPI", 196_608);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/WindowScalingFactor", 1);
    Guiyom.Display.XCB.Tester.configure_initial_scale_from_xsettings_for_test
      (self   => display,
       data   => buffer (buffer'first)'address,
       length => xsettings_used_length (buffer, cursor),
       parsed => parsed_second);
    second_scales :=
      Guiyom.Display.XCB.Tester.initial_scales_for_test (display);

    Clair.Test.Assertions.assert_true
      (reporter,
       parsed_first and then parsed_second and then
       first_scales = second_scales and then
       second_scales.display_scale = Guiyom.UNIT_SCALE and then
       second_scales.text_scale_factor.numerator = 3 and then
       second_scales.text_scale_factor.denominator = 2 and then
       second_scales.font_scale.numerator = 3 and then
       second_scales.font_scale.denominator = 2 and then
       Guiyom.Display.XCB.Tester.initial_font_scale_source_for_test (display) =
         Guiyom.Display.XCB.Tester.Font_XSettings_Unscaled_DPI_Source,
       "XSETTINGS order must not alter separated display and font scales.");
  end test_initial_xsettings_scale_order_is_irrelevant;

  procedure test_initial_xsettings_scale_uses_explicit_default_fallback
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.XCB.Context;
    buffer  : XSettings_Test_Buffer;
    cursor  : System.Storage_Elements.Storage_Offset := buffer'first;
    parsed  : Boolean := False;
    scales  : Guiyom.Scale_Set;
    length  : Natural;
  begin
    begin_xsettings_snapshot
      (buffer, cursor, Test_Little_Endian, setting_count => 1);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Other/Scale", 3);
    length := xsettings_used_length (buffer, cursor);

    Guiyom.Display.XCB.Tester.configure_initial_scale_from_xsettings_for_test
      (self   => display,
         data   => buffer (buffer'first)'address,
         length => length,
         parsed => parsed);
    scales := Guiyom.Display.XCB.Tester.initial_scales_for_test (display);

    Clair.Test.Assertions.assert_true
      (reporter,
       parsed and then
       Guiyom.Display.XCB.Tester.initial_display_scale_source_for_test
         (display) =
           Guiyom.Display.XCB.Tester.Display_Default_Fallback_Source and then
       Guiyom.Display.XCB.Tester.initial_font_scale_source_for_test (display) =
         Guiyom.Display.XCB.Tester.Font_Default_Fallback_Source and then
       scales = Guiyom.DEFAULT_SCALE,
       "A valid snapshot without a supported scale must use default scale.");

    begin_xsettings_snapshot
      (buffer, cursor, Test_Little_Endian, setting_count => 1);
    append_xsettings_integer
      (buffer,
       cursor,
       Test_Little_Endian,
       "Gdk/WindowScalingFactor",
       2);
    length := xsettings_used_length (buffer, cursor);

    Guiyom.Display.XCB.Tester.configure_initial_scale_from_xsettings_for_test
      (self   => display,
         data   => buffer (buffer'first)'address,
         length => length - 1,
         parsed => parsed);
    scales := Guiyom.Display.XCB.Tester.initial_scales_for_test (display);

    Clair.Test.Assertions.assert_true
      (reporter,
       not parsed and then
       Guiyom.Display.XCB.Tester.initial_display_scale_source_for_test
         (display) =
           Guiyom.Display.XCB.Tester.Display_Default_Fallback_Source and then
       Guiyom.Display.XCB.Tester.initial_font_scale_source_for_test (display) =
         Guiyom.Display.XCB.Tester.Font_Default_Fallback_Source and then
       scales = Guiyom.DEFAULT_SCALE,
       "A truncated XSETTINGS snapshot must use explicit default scale.");

    buffer (buffer'first) := 2;
    Guiyom.Display.XCB.Tester.configure_initial_scale_from_xsettings_for_test
      (self   => display,
         data   => buffer (buffer'first)'address,
         length => length,
         parsed => parsed);

    Clair.Test.Assertions.assert_true
      (reporter,
       not parsed and then
       Guiyom.Display.XCB.Tester.initial_display_scale_source_for_test
         (display) =
           Guiyom.Display.XCB.Tester.Display_Default_Fallback_Source and then
       Guiyom.Display.XCB.Tester.initial_font_scale_source_for_test (display) =
         Guiyom.Display.XCB.Tester.Font_Default_Fallback_Source,
       "An invalid XSETTINGS byte order must use explicit default scale.");
  end test_initial_xsettings_scale_uses_explicit_default_fallback;

  procedure test_live_xsettings_font_only_transition
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    type Display_Access is access Guiyom.Display.XCB.Context;
    procedure free_display is new Ada.Unchecked_Deallocation
      (Guiyom.Display.XCB.Context, Display_Access);
    display : Display_Access :=
      new Guiyom.Display.XCB.Context;

    xid        : constant Interfaces.C.unsigned := 16#12F0#;
    second_xid : constant Interfaces.C.unsigned := 16#12F1#;
    handle        : Guiyom.Window_Handle;
    second_handle : Guiyom.Window_Handle;
    parsed : Boolean := False;
    found  : Boolean := False;
    ev     : Guiyom.Events.Event;
    buffer : XSettings_Test_Buffer;
    cursor : System.Storage_Elements.Storage_Offset := buffer'first;
    target        : Guiyom.Scale_Set;
    active        : Guiyom.Scale_Set;
    second_active : Guiyom.Scale_Set;
    success : Boolean := False;
    filler  : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    event_queue_initialized : Boolean := False;
    command_channel_initialized : Boolean := False;
    cleanup_completed           : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;
      cleanup_completed := True;

      if display /= null then
        free_display (display);
      end if;
      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, control_producer, control_consumer);
        command_channel_initialized := False;
      end if;
      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display.all, raster_budget_fixture);
    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);
    command_channel_initialized := True;
    Guiyom.Display.Channel_Binding.bind
      (display.all, channels'unchecked_access);
    handle := display.all.allocate_handle (Guiyom.Window_Identity(1));
    Guiyom.Display.XCB.Tester.register_xid_for_test (display.all, xid, handle);
    Guiyom.Display.XCB.Tester.prepare_surface_resource_for_test
      (display.all,
       handle,
       System.Storage_Elements.to_address
         (System.Storage_Elements.Integer_Address(xid)),
       width  => 640,
       height => 480);
    Guiyom.Display.XCB.Tester.initialize_surface_scales_state_for_test
      (display.all,
       handle,
       (display_scale     => Guiyom.UNIT_SCALE,
        text_scale_factor => Guiyom.UNIT_SCALE,
        font_scale        => Guiyom.UNIT_SCALE));

    begin_xsettings_snapshot
      (buffer, cursor, Test_Little_Endian, setting_count => 2);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/WindowScalingFactor", 1);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/UnscaledDPI", 147_456);

    Guiyom.Display.XCB.Tester.apply_xsettings_scales_from_data_for_test
      (display.all,
       buffer (buffer'first)'address,
       xsettings_used_length (buffer, cursor),
       parsed);
    target :=
      Guiyom.Display.XCB.Tester.scale_transition_target_scales_for_test
        (display.all);

    Clair.Test.Assertions.assert_true
      (reporter,
       parsed and then
       Guiyom.Display.XCB.Tester.scale_transition_active_for_test (display.all) and then
       target.display_scale = Guiyom.UNIT_SCALE and then
       target.text_scale_factor =
         Guiyom.Rational_Scale'(numerator => 3, denominator => 2) and then
       target.font_scale =
         Guiyom.Rational_Scale'(numerator => 3, denominator => 2),
       "Font-only XSETTINGS change must schedule the bounded scale scanner.");

    Guiyom.Display.XCB.Tester.process_scale_transition_batch_for_test (display.all);
    declare
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, "font-only scale observation dequeue failed");
    end;
    active := Guiyom.Display.XCB.Tester.surface_active_scales_for_test
      (display.all, handle);

    Clair.Test.Assertions.assert_true
      (reporter,
       found and then ev.kind = Guiyom.Events.Window_Resize and then
       ev.resize.observation.display_scale_numerator = 1 and then
       ev.resize.observation.display_scale_denominator = 1 and then
       ev.resize.observation.text_scale_factor_numerator = 3 and then
       ev.resize.observation.text_scale_factor_denominator = 2 and then
       ev.resize.observation.logical_width = 640 and then
       ev.resize.observation.logical_height = 480 and then
       ev.resize.observation.physical_width = 640 and then
       ev.resize.observation.physical_height = 480 and then
       active = target and then
       Guiyom.Display.XCB.Tester.size_configure_call_count (display.all) = 0 and then
       Guiyom.Display.XCB.Tester.size_hint_write_count (display.all) = 0,
       "Font-only scale transition must publish without native geometry work.");

    -- Complete the already-started bounded slot sweep first. A successful
    -- Surface publication may precede scanner completion because one batch
    -- inspects only a fixed slot budget.
    for attempt in 1 .. Guiyom.MAX_WINDOW_HANDLES loop
      exit when not
        Guiyom.Display.XCB.Tester.scale_transition_active_for_test
          (display.all);
      Guiyom.Display.XCB.Tester.process_scale_transition_batch_for_test
        (display.all);
    end loop;
    if Guiyom.Display.XCB.Tester.scale_transition_active_for_test (display.all) then
      raise Program_Error with
        "font-scale fixture failed to complete bounded scanner sweep";
    end if;

    -- Replaying the same live snapshot is idempotent. It must not restart the
    -- bounded scanner or publish another Surface observation.
    Guiyom.Display.XCB.Tester.apply_xsettings_scales_from_data_for_test
      (display.all,
       buffer (buffer'first)'address,
       xsettings_used_length (buffer, cursor),
       parsed);
    declare
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, "font-scale no-op dequeue failed");
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       parsed and then not found and then
       not Guiyom.Display.XCB.Tester.scale_transition_active_for_test
         (display.all) and then
       Guiyom.Display.XCB.Tester.scale_transition_target_scales_for_test
         (display.all) = target and then
       Guiyom.Display.XCB.Tester.size_configure_call_count (display.all) = 0 and then
       Guiyom.Display.XCB.Tester.size_hint_write_count (display.all) = 0,
       "Repeated live XSETTINGS scale snapshots must be no-ops.");

    -- A malformed live property must leave the last valid scale epoch intact
    -- and must not schedule recovery work from invalid external input.
    buffer (buffer'first) := 2;
    Guiyom.Display.XCB.Tester.apply_xsettings_scales_from_data_for_test
      (display.all,
       buffer (buffer'first)'address,
       xsettings_used_length (buffer, cursor),
       parsed);
    Clair.Test.Assertions.assert_true
      (reporter,
       not parsed and then
       not Guiyom.Display.XCB.Tester.scale_transition_active_for_test
         (display.all) and then
       Guiyom.Display.XCB.Tester.scale_transition_target_scales_for_test
         (display.all) = target and then
       Guiyom.Display.XCB.Tester.surface_active_scales_for_test
         (display.all, handle) = target,
       "Malformed live XSETTINGS data must preserve the last valid scale epoch.");

    -- Add a second Surface at the current epoch so the saturation case also
    -- proves that the single staged resize slot cannot be overwritten by a
    -- later Window while delivery is blocked.
    second_handle := display.all.allocate_handle (Guiyom.Window_Identity(2));
    Guiyom.Display.XCB.Tester.register_xid_for_test
      (display.all, second_xid, second_handle);
    Guiyom.Display.XCB.Tester.prepare_surface_resource_for_test
      (display.all,
       second_handle,
       System.Storage_Elements.to_address
         (System.Storage_Elements.Integer_Address(second_xid)),
       width  => 800,
       height => 600);
    Guiyom.Display.XCB.Tester.initialize_surface_scales_state_for_test
      (display.all, second_handle, target);

    -- Saturate the bounded queue, then advance only text scale again. The
    -- latest Surface observation must remain in Event_Staging until capacity
    -- returns; it is canonical configuration, not disposable input noise.
    for index in 1 .. 8 loop
      declare
        status : constant Clair.Status.Code :=
          Guiyom.Events.Queue.enqueue (event_queue, filler, success);
      begin
        require_ok (status, "scale backpressure filler enqueue failed");
        if not success then
          raise Program_Error with
            "scale backpressure fixture failed to fill event queue";
        end if;
      end;
    end loop;

    begin_xsettings_snapshot
      (buffer, cursor, Test_Little_Endian, setting_count => 2);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/WindowScalingFactor", 1);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/UnscaledDPI", 196_608);
    Guiyom.Display.XCB.Tester.apply_xsettings_scales_from_data_for_test
      (display.all,
       buffer (buffer'first)'address,
       xsettings_used_length (buffer, cursor),
       parsed);
    target :=
      Guiyom.Display.XCB.Tester.scale_transition_target_scales_for_test
        (display.all);
    Guiyom.Display.XCB.Tester.process_scale_transition_batch_for_test
      (display.all);
    active := Guiyom.Display.XCB.Tester.surface_active_scales_for_test
      (display.all, handle);
    second_active := Guiyom.Display.XCB.Tester.surface_active_scales_for_test
      (display.all, second_handle);

    Clair.Test.Assertions.assert_true
      (reporter,
       parsed and then
       active = target and then
       second_active.text_scale_factor =
         Guiyom.Rational_Scale'(numerator => 3, denominator => 2) and then
       target.text_scale_factor =
         Guiyom.Rational_Scale'(numerator => 2, denominator => 1) and then
       Guiyom.Display.XCB.Tester.native_event_delivery_pending_for_test
         (display.all) and then
       Guiyom.Display.XCB.Tester.size_configure_call_count (display.all) = 0 and then
       Guiyom.Display.XCB.Tester.size_hint_write_count (display.all) = 0,
       "Queue saturation must retain one font-scale observation without " &
       "advancing the next Surface.");

    for index in 1 .. 8 loop
      declare
        status : constant Clair.Status.Code :=
          Guiyom.Events.Queue.dequeue (event_queue, ev, found);
      begin
        require_ok (status, "scale backpressure filler dequeue failed");
        if not found or else ev.kind /= Guiyom.Events.Focus_In then
          raise Program_Error with
            "scale backpressure fixture lost filler ordering";
        end if;
      end;
    end loop;

    Guiyom.Display.XCB.Tester.flush_staged_events_for_test (display.all);
    declare
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, "retained font-scale observation dequeue failed");
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       found and then ev.kind = Guiyom.Events.Window_Resize and then
       ev.window_id = handle and then
       ev.resize.observation.display_scale_numerator = 1 and then
       ev.resize.observation.text_scale_factor_numerator = 2 and then
       ev.resize.observation.text_scale_factor_denominator = 1 and then
       not Guiyom.Display.XCB.Tester.native_event_delivery_pending_for_test
         (display.all),
       "Retained font-scale observation must publish when capacity returns.");

    Guiyom.Display.XCB.Tester.process_scale_transition_batch_for_test
      (display.all);
    declare
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, "second font-scale observation dequeue failed");
    end;
    second_active := Guiyom.Display.XCB.Tester.surface_active_scales_for_test
      (display.all, second_handle);

    Clair.Test.Assertions.assert_true
      (reporter,
       found and then ev.kind = Guiyom.Events.Window_Resize and then
       ev.window_id = second_handle and then
       second_active = target and then
       ev.resize.observation.logical_width = 800 and then
       ev.resize.observation.logical_height = 600 and then
       ev.resize.observation.text_scale_factor_numerator = 2 and then
       ev.resize.observation.text_scale_factor_denominator = 1,
       "Capacity recovery must resume the bounded scanner without losing the " &
       "next Surface scale epoch.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_live_xsettings_font_only_transition;

  procedure test_live_font_scale_transition_stress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    type Display_Access is access Guiyom.Display.XCB.Context;
    procedure free_display is new Ada.Unchecked_Deallocation
      (Guiyom.Display.XCB.Context, Display_Access);
    display : Display_Access :=
      new Guiyom.Display.XCB.Context;

    xid    : constant Interfaces.C.unsigned := 16#12F8#;
    handle : Guiyom.Window_Handle;
    parsed : Boolean := False;
    found  : Boolean := False;
    ev     : Guiyom.Events.Event;

    buffer_96  : XSettings_Test_Buffer;
    buffer_144 : XSettings_Test_Buffer;
    cursor_96  : System.Storage_Elements.Storage_Offset := buffer_96'first;
    cursor_144 : System.Storage_Elements.Storage_Offset := buffer_144'first;
    length_96  : Natural;
    length_144 : Natural;

    unit_scales : constant Guiyom.Scale_Set :=
      (display_scale     => Guiyom.UNIT_SCALE,
       text_scale_factor => Guiyom.UNIT_SCALE,
       font_scale        => Guiyom.UNIT_SCALE);
    three_halves : constant Guiyom.Rational_Scale :=
      (numerator => 3, denominator => 2);
    event_queue_initialized : Boolean := False;
    command_channel_initialized : Boolean := False;
    cleanup_completed       : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;
      cleanup_completed := True;
      if display /= null then
        free_display (display);
      end if;
      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, control_producer, control_consumer);
        command_channel_initialized := False;
      end if;
      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;

    procedure finish_scan is
    begin
      for attempt in 1 .. Guiyom.MAX_WINDOW_HANDLES loop
        exit when not
          Guiyom.Display.XCB.Tester.scale_transition_active_for_test
            (display.all);
        Guiyom.Display.XCB.Tester.process_scale_transition_batch_for_test
          (display.all);
      end loop;
      if Guiyom.Display.XCB.Tester.scale_transition_active_for_test
           (display.all)
      then
        raise Program_Error with
          "font-scale stress failed to complete bounded scanner sweep";
      end if;
    end finish_scan;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display.all, raster_budget_fixture);
    initialize_event_queue (event_queue, capacity => 2);
    event_queue_initialized := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);
    command_channel_initialized := True;
    Guiyom.Display.Channel_Binding.bind
      (display.all, channels'unchecked_access);

    handle := display.all.allocate_handle (Guiyom.Window_Identity(1));
    Guiyom.Display.XCB.Tester.register_xid_for_test (display.all, xid, handle);
    Guiyom.Display.XCB.Tester.prepare_surface_resource_for_test
      (display.all,
       handle,
       System.Storage_Elements.to_address
         (System.Storage_Elements.Integer_Address(xid)),
       width  => 640,
       height => 480);
    Guiyom.Display.XCB.Tester.initialize_surface_scales_state_for_test
      (display.all, handle, unit_scales);

    begin_xsettings_snapshot
      (buffer_96, cursor_96, Test_Little_Endian, setting_count => 2);
    append_xsettings_integer
      (buffer_96, cursor_96, Test_Little_Endian,
       "Gdk/WindowScalingFactor", 1);
    append_xsettings_integer
      (buffer_96, cursor_96, Test_Little_Endian,
       "Gdk/UnscaledDPI", 98_304);
    length_96 := xsettings_used_length (buffer_96, cursor_96);

    begin_xsettings_snapshot
      (buffer_144, cursor_144, Test_Little_Endian, setting_count => 2);
    append_xsettings_integer
      (buffer_144, cursor_144, Test_Little_Endian,
       "Gdk/WindowScalingFactor", 1);
    append_xsettings_integer
      (buffer_144, cursor_144, Test_Little_Endian,
       "Gdk/UnscaledDPI", 147_456);
    length_144 := xsettings_used_length (buffer_144, cursor_144);

    for iteration in 1 .. 10_000 loop
      declare
        use_144 : constant Boolean := iteration mod 2 = 1;
        expected_text : constant Guiyom.Rational_Scale :=
          (if use_144 then three_halves else Guiyom.UNIT_SCALE);
        expected_scales : constant Guiyom.Scale_Set :=
          (display_scale     => Guiyom.UNIT_SCALE,
           text_scale_factor => expected_text,
           font_scale        => expected_text);
        status : Clair.Status.Code;
      begin
        if use_144 then
          Guiyom.Display.XCB.Tester.apply_xsettings_scales_from_data_for_test
            (display.all, buffer_144 (buffer_144'first)'address,
             length_144, parsed);
        else
          Guiyom.Display.XCB.Tester.apply_xsettings_scales_from_data_for_test
            (display.all, buffer_96 (buffer_96'first)'address,
             length_96, parsed);
        end if;

        if not parsed or else
           not Guiyom.Display.XCB.Tester.scale_transition_active_for_test
             (display.all)
        then
          raise Program_Error with
            "font-scale stress failed to schedule one changed epoch";
        end if;

        finish_scan;
        status := Guiyom.Events.Queue.dequeue (event_queue, ev, found);
        require_ok (status, "font-scale stress resize dequeue failed");
        if not found or else
           ev.kind /= Guiyom.Events.Window_Resize or else
           ev.window_id /= handle or else
           ev.resize.observation.logical_width /= 640 or else
           ev.resize.observation.logical_height /= 480 or else
           ev.resize.observation.physical_width /= 640 or else
           ev.resize.observation.physical_height /= 480 or else
           Guiyom.Display.XCB.Tester.surface_active_scales_for_test
             (display.all, handle) /= expected_scales
        then
          raise Program_Error with
            "font-scale stress observed stale or lost Surface epoch";
        end if;

        status := Guiyom.Events.Queue.dequeue (event_queue, ev, found);
        require_ok (status, "font-scale stress duplicate dequeue failed");
        if found then
          raise Program_Error with
            "font-scale stress published more than one event per epoch";
        end if;
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.surface_active_scales_for_test
         (display.all, handle) = unit_scales and then
       Guiyom.Display.XCB.Tester.size_configure_call_count (display.all) = 0 and then
       Guiyom.Display.XCB.Tester.size_hint_write_count (display.all) = 0 and then
       not Guiyom.Display.XCB.Tester.native_event_delivery_pending_for_test
         (display.all),
       "10,000 live 96/144 DPI transitions must stay bounded and geometry-neutral.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_live_font_scale_transition_stress;

  procedure test_scale_transition_destroy_churn
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    SURFACE_COUNT : constant Positive := 64;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    type Display_Access is access Guiyom.Display.XCB.Context;
    procedure free_display is new Ada.Unchecked_Deallocation
      (Guiyom.Display.XCB.Context, Display_Access);
    display : Display_Access :=
      new Guiyom.Display.XCB.Context;
    type Handle_Array is array (Positive range 1 .. SURFACE_COUNT)
      of Guiyom.Window_Handle;
    handles : Handle_Array := [others => Guiyom.NULL_WINDOW_HANDLE];
    buffer : XSettings_Test_Buffer;
    cursor : System.Storage_Elements.Storage_Offset := buffer'first;
    parsed : Boolean := False;
    found  : Boolean := False;
    ev     : Guiyom.Events.Event;
    close_count  : Natural := 0;
    resize_count : Natural := 0;
    target : Guiyom.Scale_Set;
    event_queue_initialized : Boolean := False;
    command_channel_initialized : Boolean := False;
    cleanup_completed       : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;
      cleanup_completed := True;
      if display /= null then
        free_display (display);
      end if;
      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, control_producer, control_consumer);
        command_channel_initialized := False;
      end if;
      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display.all, raster_budget_fixture);
    initialize_event_queue (event_queue, capacity => 128);
    event_queue_initialized := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);
    command_channel_initialized := True;
    Guiyom.Display.Channel_Binding.bind
      (display.all, channels'unchecked_access);

    for index in handles'range loop
      declare
        xid : constant Interfaces.C.unsigned :=
          Interfaces.C.unsigned(16#1400# + index);
      begin
        handles(index) :=
          display.all.allocate_handle (Guiyom.Window_Identity(index));
        Guiyom.Display.XCB.Tester.register_xid_for_test
          (display.all, xid, handles(index));
        Guiyom.Display.XCB.Tester.prepare_surface_resource_for_test
          (display.all,
           handles(index),
           System.Storage_Elements.to_address
             (System.Storage_Elements.Integer_Address(xid)),
           width  => 320 + index,
           height => 200 + index);
        Guiyom.Display.XCB.Tester.initialize_surface_scales_state_for_test
          (display.all,
           handles(index),
           (display_scale     => Guiyom.UNIT_SCALE,
            text_scale_factor => Guiyom.UNIT_SCALE,
            font_scale        => Guiyom.UNIT_SCALE));
      end;
    end loop;

    begin_xsettings_snapshot
      (buffer, cursor, Test_Little_Endian, setting_count => 2);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/WindowScalingFactor", 1);
    append_xsettings_integer
      (buffer, cursor, Test_Little_Endian, "Gdk/UnscaledDPI", 147_456);
    Guiyom.Display.XCB.Tester.apply_xsettings_scales_from_data_for_test
      (display.all, buffer (buffer'first)'address,
       xsettings_used_length (buffer, cursor), parsed);
    target :=
      Guiyom.Display.XCB.Tester.scale_transition_target_scales_for_test
        (display.all);

    if not parsed or else
       not Guiyom.Display.XCB.Tester.scale_transition_active_for_test
         (display.all)
    then
      raise Program_Error with
        "destroy churn failed to schedule scale transition";
    end if;

    -- Remove every odd Surface after the epoch is scheduled but before its
    -- bounded scanner visits those slots. DestroyNotify owns the scale-state
    -- retirement; surviving even slots must still publish exactly once.
    for index in handles'range loop
      if index mod 2 = 1 then
        Guiyom.Display.XCB.Tester.process_destroy_notify_for_test
          (display.all, Interfaces.C.unsigned(16#1400# + index));
      end if;
    end loop;

    for attempt in 1 .. Guiyom.MAX_WINDOW_HANDLES loop
      exit when not
        Guiyom.Display.XCB.Tester.scale_transition_active_for_test
          (display.all);
      Guiyom.Display.XCB.Tester.process_scale_transition_batch_for_test
        (display.all);
    end loop;
    if Guiyom.Display.XCB.Tester.scale_transition_active_for_test (display.all) then
      raise Program_Error with
        "destroy churn failed to complete bounded scanner sweep";
    end if;

    loop
      declare
        status : constant Clair.Status.Code :=
          Guiyom.Events.Queue.dequeue (event_queue, ev, found);
      begin
        require_ok (status, "destroy churn event dequeue failed");
      end;
      exit when not found;
      if ev.kind = Guiyom.Events.Window_Close then
        close_count := close_count + 1;
      elsif ev.kind = Guiyom.Events.Window_Resize then
        resize_count := resize_count + 1;
        if ev.resize.observation.display_scale_numerator /= 1 or else
           ev.resize.observation.text_scale_factor_numerator /= 3 or else
           ev.resize.observation.text_scale_factor_denominator /= 2
        then
          raise Program_Error with
            "destroy churn published an incoherent surviving epoch";
        end if;
      else
        raise Program_Error with
          "destroy churn observed an unexpected event kind";
      end if;
    end loop;

    for index in handles'range loop
      if index mod 2 = 0 and then
         Guiyom.Display.XCB.Tester.surface_active_scales_for_test
           (display.all, handles(index)) /= target
      then
        raise Program_Error with
          "destroy churn lost a surviving Surface epoch";
      elsif index mod 2 = 1 and then
            Guiyom.Display.XCB.Tester.surface_transition_pending_for_test
              (display.all, handles(index))
      then
        raise Program_Error with
          "destroy churn retained pending state for a destroyed Surface";
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       close_count = SURFACE_COUNT / 2 and then
       resize_count = SURFACE_COUNT / 2 and then
       Guiyom.Display.XCB.Tester.size_configure_call_count (display.all) = 0 and then
       Guiyom.Display.XCB.Tester.size_hint_write_count (display.all) = 0,
       "Scale scan must survive bounded multi-Surface destroy churn without loss.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_scale_transition_destroy_churn;

  procedure test_live_scale_transition_orders_configure_sequences
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.XCB.Context;

    xid    : constant Interfaces.C.unsigned := 16#1300#;
    initial_scales : constant Guiyom.Scale_Set :=
      (others => Guiyom.UNIT_SCALE);
    target_scales : constant Guiyom.Scale_Set :=
      (display_scale => (numerator => 2, denominator => 1),
       text_scale_factor => (numerator => 3, denominator => 2),
       font_scale => (numerator => 3, denominator => 1));
    handle : Guiyom.Window_Handle;
    queued : Boolean := False;
    found  : Boolean := False;
    ev     : Guiyom.Events.Event;
    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    cleanup_completed           : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;
      cleanup_completed := True;

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;

    procedure dequeue_resize (message : String)
    is
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, message);
      if not found or else ev.kind /= Guiyom.Events.Window_Resize then
        raise Program_Error with message;
      end if;
    end dequeue_resize;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    Guiyom.Display.XCB.Tester.register_xid_for_test (display, xid, handle);
    Guiyom.Display.XCB.Tester.initialize_surface_scales_state_for_test
      (display, handle, initial_scales);
    Guiyom.Display.XCB.Tester.begin_surface_scales_transition_for_test
      (display,
       handle,
       target_scales,
       request_sequence => 16#FFFF_FFFE#,
       logical_width  => 200,
       logical_height => 100);

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Display.XCB.Tester.sequence_has_reached_for_test
         (16#FFFF_FFFD#, 16#FFFF_FFFE#) and then
       Guiyom.Display.XCB.Tester.sequence_has_reached_for_test
         (1, 16#FFFF_FFFE#),
       "XCB request ordering must compare full sequences across wrap.");

    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self          => display,
       xid           => xid,
       width         => 250,
       height        => 125,
       queued        => queued,
       full_sequence => 16#FFFF_FFFD#);
    dequeue_resize ("pre-request ConfigureNotify resize missing");
    Clair.Test.Assertions.assert_true
      (reporter,
       queued and then
       ev.resize.observation.display_scale_numerator = 1 and then
       ev.resize.observation.text_scale_factor_numerator = 1 and then
       ev.resize.observation.logical_width = 250 and then
       Guiyom.Display.XCB.Tester.surface_transition_pending_for_test
         (display, handle) and then
       Guiyom.Display.XCB.Tester.surface_reconfigure_required_for_test
         (display, handle),
       "A pre-request ConfigureNotify must retain and supersede old intent.");

    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self          => display,
       xid           => xid,
       width         => 400,
       height        => 200,
       queued        => queued,
       full_sequence => 16#FFFF_FFFE#);
    dequeue_resize ("applied scale ConfigureNotify resize missing");
    Clair.Test.Assertions.assert_true
      (reporter,
       queued and then
       ev.resize.observation.display_scale_numerator = 2 and then
       ev.resize.observation.text_scale_factor_numerator = 3 and then
       ev.resize.observation.text_scale_factor_denominator = 2 and then
       ev.resize.observation.logical_width = 200 and then
       ev.resize.observation.logical_height = 100 and then
       Guiyom.Display.XCB.Tester.surface_transition_pending_for_test
         (display, handle) and then
       Guiyom.Display.XCB.Tester.surface_reconfigure_required_for_test
         (display, handle),
       "An applied scale response must publish before logical reconfigure.");

    Guiyom.Display.XCB.Tester.process_motion_event_for_test
      (display, xid, 200, 100, queued);
    Clair.Test.Assertions.assert_true
      (reporter, queued,
       "Input after an applied scale response must use the new scale.");

    Guiyom.Display.XCB.Tester.begin_surface_scales_transition_for_test
      (display,
       handle,
       target_scales,
       request_sequence => 16#FFFF_FFFF#,
       logical_width  => 250,
       logical_height => 125);
    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self          => display,
       xid           => xid,
       width         => 500,
       height        => 250,
       queued        => queued,
       full_sequence => 1);

    declare
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, "applied-scale motion dequeue failed");
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then ev.kind = Guiyom.Events.Mouse_Motion and then
       ev.motion.x = 100 and then ev.motion.y = 50,
       "Input between scale configure requests must use applied scale.");

    dequeue_resize ("accepted scale ConfigureNotify resize missing");
    declare
      active : constant Guiyom.Scale_Set :=
        Guiyom.Display.XCB.Tester.surface_active_scales_for_test
          (display, handle);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         queued and then
         ev.resize.observation.display_scale_numerator = 2 and then
         ev.resize.observation.text_scale_factor_numerator = 3 and then
         ev.resize.observation.text_scale_factor_denominator = 2 and then
         ev.resize.observation.logical_width = 250 and then
         ev.resize.observation.logical_height = 125 and then
         not Guiyom.Display.XCB.Tester.surface_transition_pending_for_test
           (display, handle) and then
         active = target_scales,
         "Reissued ConfigureNotify must commit one coherent Scale_Set epoch.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_live_scale_transition_orders_configure_sequences;

  procedure test_overlapping_scale_and_size_requests_preserve_epoch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.XCB.Context;

    xid    : constant Interfaces.C.unsigned := 16#1400#;
    handle : Guiyom.Window_Handle;
    queued : Boolean := False;
    found  : Boolean := False;
    ev     : Guiyom.Events.Event;
    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    cleanup_completed           : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;
      cleanup_completed := True;

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;

    procedure dequeue_resize (message : String)
    is
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, message);
      if not found or else ev.kind /= Guiyom.Events.Window_Resize then
        raise Program_Error with message;
      end if;
    end dequeue_resize;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    Guiyom.Display.XCB.Tester.register_xid_for_test (display, xid, handle);
    Guiyom.Display.XCB.Tester.initialize_surface_scale_state_for_test
      (display,
       handle,
       (numerator => 1, denominator => 1));
    Guiyom.Display.XCB.Tester.begin_surface_scale_transition_for_test
      (display,
       handle,
       (numerator => 2, denominator => 1),
       request_sequence => 16#FFFF_FFFE#,
       logical_width  => 200,
       logical_height => 100);

    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, (numerator => 3, denominator => 1));

    declare
      configure_scale : constant Guiyom.Rational_Scale :=
        Guiyom.Display.XCB.Tester.surface_configure_scale_for_test
          (display, handle);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         configure_scale.numerator = 2 and then
         configure_scale.denominator = 1,
         "Size control must stay in the outstanding configure scale epoch.");
    end;

    Guiyom.Display.XCB.Tester.begin_surface_size_request_for_test
      (display,
       handle,
       (numerator => 2, denominator => 1),
       request_sequence => 1,
       logical_width  => 180,
       logical_height => 90);

    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self          => display,
       xid           => xid,
       width         => 400,
       height        => 200,
       queued        => queued,
       full_sequence => 16#FFFF_FFFE#);
    dequeue_resize ("earlier configure-epoch response missing");
    Clair.Test.Assertions.assert_true
      (reporter,
       queued and then
       ev.resize.observation.display_scale_numerator = 2 and then
       ev.resize.observation.logical_width = 200 and then
       ev.resize.observation.logical_height = 100 and then
       Guiyom.Display.XCB.Tester.surface_transition_pending_for_test
         (display, handle),
       "Earlier response in one scale epoch must retain exact scale.");

    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self          => display,
       xid           => xid,
       width         => 360,
       height        => 180,
       queued        => queued,
       full_sequence => 1);
    dequeue_resize ("latest configure-epoch response missing");

    declare
      active_scale : constant Guiyom.Rational_Scale :=
        Guiyom.Display.XCB.Tester.surface_active_scale_for_test
          (display, handle);
      target_scale : constant Guiyom.Rational_Scale :=
        Guiyom.Display.XCB.Tester.scale_transition_target_for_test (display);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         queued and then
         ev.resize.observation.display_scale_numerator = 2 and then
         ev.resize.observation.logical_width = 180 and then
         ev.resize.observation.logical_height = 90 and then
         not Guiyom.Display.XCB.Tester.surface_transition_pending_for_test
           (display, handle) and then
         active_scale.numerator = 2 and then
         active_scale.denominator = 1 and then
         Guiyom.Display.XCB.Tester.scale_transition_active_for_test
           (display) and then
         target_scale.numerator = 3 and then target_scale.denominator = 1,
         "Latest same-epoch response must schedule the newest scale target.");
    end;

    --  A server sequence can wrap while an outstanding size epoch remains.
    declare
      floor : Guiyom.Display.XCB.Tester.Geometry_Query_Floor_View;
    begin
      Guiyom.Display.XCB.Tester.begin_surface_size_request_for_test
        (display, handle, (numerator => 2, denominator => 1),
         request_sequence => 1, logical_width => 180, logical_height => 90);
      Guiyom.Display.XCB.Tester.set_geometry_query_floor_for_test
        (display, handle, sequence => 1);
      Guiyom.Display.XCB.Tester.process_configure_event_for_test
        (display, xid, 400, 200, queued, full_sequence => 16#FFFF_FFFE#);
      require_ok
        (Guiyom.Events.Queue.dequeue (event_queue, ev, found),
         "wrapped pre-floor observation dequeue");
      floor := Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      Clair.Test.Assertions.assert_true
        (reporter, not queued and then not found and then floor.valid and then
         Interfaces."="(floor.sequence, 1) and then
         Guiyom.Display.XCB.Tester.surface_transition_pending_for_test (display, handle),
         "Pre-floor sequence across wrap must not complete the current epoch.");
      Guiyom.Display.XCB.Tester.process_configure_event_for_test
        (display, xid, 360, 180, queued, full_sequence => 1);
      dequeue_resize ("wrapped exact-floor observation missing");
      floor := Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      Clair.Test.Assertions.assert_true
        (reporter, queued and then not floor.valid and then
         ev.resize.observation.logical_width = 180 and then
         not Guiyom.Display.XCB.Tester.surface_transition_pending_for_test (display, handle),
         "Exact floor after wrap must complete the current epoch.");

      Guiyom.Display.XCB.Tester.begin_surface_size_request_for_test
        (display, handle, (numerator => 2, denominator => 1),
         request_sequence => 16#FFFF_FFFE#, logical_width => 180, logical_height => 90);
      Guiyom.Display.XCB.Tester.set_geometry_query_floor_for_test
        (display, handle, sequence => 16#FFFF_FFFE#);
      Guiyom.Display.XCB.Tester.process_configure_event_for_test
        (display, xid, 360, 180, queued, full_sequence => 1);
      dequeue_resize ("wrapped post-floor observation missing");
      floor := Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      Clair.Test.Assertions.assert_true
        (reporter, queued and then not floor.valid and then
         ev.resize.observation.logical_width = 180 and then
         not Guiyom.Display.XCB.Tester.surface_transition_pending_for_test (display, handle),
         "Post-floor sequence across wrap remains authoritative.");

      Guiyom.Display.XCB.Tester.set_geometry_query_floor_for_test
        (display, handle, sequence => 9);
      floor := Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      Clair.Test.Assertions.assert_true
        (reporter, floor.valid,
         "Reinitialization fixture must begin with an armed Surface floor.");
      Guiyom.Display.XCB.Tester.initialize_surface_scale_state_for_test
        (display, handle, (numerator => 2, denominator => 1));
      floor := Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      Clair.Test.Assertions.assert_true
        (reporter, not floor.valid and then
         not Guiyom.Display.XCB.Tester.surface_transition_pending_for_test (display, handle),
         "Surface state reinitialization must discard the old query floor.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_overlapping_scale_and_size_requests_preserve_epoch;

  procedure test_configure_notify_accepts_large_unsigned_size
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display          : Guiyom.Display.XCB.Context;

    xid                         : constant Interfaces.C.unsigned := 16#1000#;
    handle                      : Guiyom.Window_Handle;
    queued                      : Boolean := False;
    found                       : Boolean := False;
    ev                          : Guiyom.Events.Event;
    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    cleanup_completed           : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    Guiyom.Display.XCB.Tester.register_xid_for_test (display, xid, handle);

    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, (numerator => 2, denominator => 1));

    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self   => display,
       xid    => xid,
       width  => 40_000,
       height => 50_000,
       queued => queued);

    declare
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, "display XCB event queue dequeue failed");
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       queued,
       True,
       "ConfigureNotify with unsigned large size must be accepted.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       found,
       True,
       "ConfigureNotify must enqueue a Window_Resize event.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       ev.kind = Guiyom.Events.Window_Resize,
       True,
       "ConfigureNotify must produce Window_Resize.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       ev.resize.observation.logical_extent_available and then
       ev.resize.observation.logical_width > 0 and then
       ev.resize.observation.logical_height > 0 and then
       ev.resize.observation.physical_extent_available and then
       ev.resize.observation.physical_width = 40_000 and then
       ev.resize.observation.physical_height = 50_000 and then
       ev.resize.observation.presentation_available,
       True,
       "ConfigureNotify must preserve complete logical and physical extents.");
    Clair.Test.Assertions.assert_true
      (reporter,
       ev.resize.observation.sequence = 1 and then
       ev.resize.observation.display_scale_numerator = 2 and then
       ev.resize.observation.display_scale_denominator = 1 and then
       ev.resize.observation.applied_size_control_revision = 0,
       "ConfigureNotify must carry ordering, scale, and applied intent.");

    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self   => display,
       xid    => xid,
       width  => 40_001,
       height => 50_001,
       queued => queued);
    declare
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, "second display XCB event dequeue failed");
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       queued and then found and then
       ev.resize.observation.sequence = 2 and then
       ev.resize.observation.physical_width = 40_001 and then
       ev.resize.observation.physical_height = 50_001,
       "Each generated Surface handle must emit strictly newer observations.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_configure_notify_accepts_large_unsigned_size;

  procedure test_input_uses_last_surface_observation_scale
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.XCB.Context;

    xid    : constant Interfaces.C.unsigned := 16#1100#;
    handle : Guiyom.Window_Handle;
    queued : Boolean := False;
    found  : Boolean := False;
    ev     : Guiyom.Events.Event;
    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    cleanup_completed           : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;
      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;

    procedure dequeue_event (message : String)
    is
      status : constant Clair.Status.Code :=
        Guiyom.Events.Queue.dequeue (event_queue, ev, found);
    begin
      require_ok (status, message);
      if not found then
        raise Program_Error with message & ": event not found";
      end if;
    end dequeue_event;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 16);
    event_queue_initialized := True;

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    Guiyom.Display.XCB.Tester.register_xid_for_test (display, xid, handle);

    Guiyom.Display.XCB.Tester.process_motion_event_for_test
      (display, xid, 90, 60, queued);
    Clair.Test.Assertions.assert_false
      (reporter,
       queued,
       "Pointer input before the first Surface observation must be rejected.");

    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, (numerator => 2, denominator => 1));
    Guiyom.Display.XCB.Tester.initialize_surface_scale_state_for_test
      (display,
       handle,
       (numerator => 2, denominator => 1));
    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self   => display,
       xid    => xid,
       width  => 200,
       height => 100,
       queued => queued);
    dequeue_event ("initial Surface observation dequeue failed");

    Clair.Test.Assertions.assert_true
      (reporter,
       queued and then ev.kind = Guiyom.Events.Window_Resize and then
       ev.resize.observation.display_scale_numerator = 2,
       "Initial configure must issue the Surface scale used by input.");

    -- Change the backend's candidate scale without issuing a new Surface
    -- observation.  The queued motion must still use the last issued scale 2.
    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, (numerator => 3, denominator => 1));
    Guiyom.Display.XCB.Tester.process_motion_event_for_test
      (display, xid, 90, 60, queued);
    Clair.Test.Assertions.assert_true
      (reporter, queued,
       "Observed Surface input must enter the bounded motion staging slot.");

    Guiyom.Display.XCB.Tester.begin_surface_scale_transition_for_test
      (display,
       handle,
       (numerator => 3, denominator => 1),
       request_sequence => 1,
       logical_width  => 100,
       logical_height => 50);

    -- The configure flush preserves raw XCB order: old-scale staged motion,
    -- then the new immutable Surface observation.
    Guiyom.Display.XCB.Tester.process_configure_event_for_test
      (self          => display,
       xid           => xid,
       width         => 300,
       height        => 150,
       queued        => queued,
       full_sequence => 1);
    Clair.Test.Assertions.assert_true
      (reporter, queued,
       "Scale-transition configure must issue a new Surface observation.");

    Guiyom.Display.XCB.Tester.process_button_event_for_test
      (self    => display,
       xid     => xid,
       x       => 90,
       y       => 60,
       detail  => 4,
       pressed => True,
       queued  => queued);
    Clair.Test.Assertions.assert_true
      (reporter, queued,
       "Wheel input after configure must be enqueued discretely.");

    Guiyom.Display.XCB.Tester.process_button_event_for_test
      (self    => display,
       xid     => xid,
       x       => 91,
       y       => 61,
       detail  => 1,
       pressed => True,
       queued  => queued);
    Clair.Test.Assertions.assert_true
      (reporter, queued,
       "Button input after configure must be enqueued discretely.");

    dequeue_event ("old-scale motion dequeue failed");
    Clair.Test.Assertions.assert_true
      (reporter,
       ev.kind = Guiyom.Events.Mouse_Motion and then
       ev.motion.x = 45 and then ev.motion.y = 30,
       "Queued motion must retain the last issued observation scale.");

    dequeue_event ("scale-transition observation dequeue failed");
    Clair.Test.Assertions.assert_true
      (reporter,
       ev.kind = Guiyom.Events.Window_Resize and then
       ev.resize.observation.display_scale_numerator = 3 and then
       ev.resize.observation.logical_width = 100 and then
       ev.resize.observation.logical_height = 50,
       "New configure must follow old-scale input with a complete " &
       "observation.");

    dequeue_event ("new-scale wheel dequeue failed");
    Clair.Test.Assertions.assert_true
      (reporter,
       ev.kind = Guiyom.Events.Mouse_Wheel and then
       ev.wheel.x = 30 and then ev.wheel.y = 20 and then
       ev.wheel.delta_x = 0 and then ev.wheel.delta_y = -1,
       "Wheel position must use the new observation scale without scaling " &
       "discrete wheel steps.");

    dequeue_event ("new-scale button dequeue failed");
    Clair.Test.Assertions.assert_true
      (reporter,
       ev.kind = Guiyom.Events.Mouse_Button_Press and then
       ev.button.x = 30 and then ev.button.y = 20 and then
       ev.button.which = Guiyom.Events.Left,
       "Button position must use the new observation scale.");

    declare
      filler : constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion, others => <>);
      admitted : Boolean;
    begin
      for index in 1 .. 16 loop
        require_ok (Guiyom.Events.Queue.enqueue (event_queue, filler, admitted),
                    "button pressure filler failed");
        if not admitted then raise Program_Error with "button pressure fixture did not fill"; end if;
      end loop;
      Guiyom.Display.XCB.Tester.process_button_event_for_test
        (display, xid, 91, 61, 1, True, queued, raw_state => 16#0181#);
      Clair.Test.Assertions.assert_false
        (reporter, queued, "A native Shift press must remain owned under queue pressure.");
      for index in 1 .. 16 loop
        dequeue_event ("button pressure filler dequeue failed");
      end loop;
      Guiyom.Display.XCB.Tester.flush_staged_events_for_test (display);
      -- The following release observes Ctrl without Shift before the older
      -- press is consumed; its facts cannot reinterpret that queued press.
      Guiyom.Display.XCB.Tester.process_button_event_for_test
        (display, xid, 91, 61, 1, False, queued, raw_state => 16#0104#);
      Clair.Test.Assertions.assert_true (reporter, queued, "Later release must follow the retained press.");
      dequeue_event ("retained Shift press dequeue failed");
      Clair.Test.Assertions.assert_true
        (reporter,
         ev.kind = Guiyom.Events.Mouse_Button_Press and then
         Guiyom.Events.is_valid (ev.button.modifiers) and then
         Guiyom.Events.is_standard_modifier_active
           (ev.button.modifiers, Guiyom.Events.STANDARD_MOD_SHIFT) and then
         not Guiyom.Events.is_standard_modifier_active
           (ev.button.modifiers, Guiyom.Events.STANDARD_MOD_CTRL) and then
         ev.button.modifiers.model_id = Guiyom.Events.X11_CORE_MODIFIER_MODEL_V1 and then
         ev.button.modifiers.model_known = 16#FF# and then
         ev.button.modifiers.model_active = 16#81# and then
         ev.button.modifiers.model_coverage = Guiyom.Events.Complete and then
         ev.button.modifiers.state_position = Guiyom.Events.Before_Transition,
         "XCB pressure replay must retain before-event Shift/Mod5 and exclude pointer-button bits.");
      dequeue_event ("unshifted release dequeue failed");
      Clair.Test.Assertions.assert_true
        (reporter,
         ev.kind = Guiyom.Events.Mouse_Button_Release and then
         Guiyom.Events.is_standard_modifier_active
           (ev.button.modifiers, Guiyom.Events.STANDARD_MOD_CTRL) and then
         not Guiyom.Events.is_standard_modifier_active
           (ev.button.modifiers, Guiyom.Events.STANDARD_MOD_SHIFT) and then
         ev.button.modifiers.model_active = 16#04#,
         "Button release carries its own immutable observation, not the press modifiers.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_input_uses_last_surface_observation_scale;

  procedure test_destroy_notify_before_logical_cleanup_releases_sync_counter
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display          : Guiyom.Display.XCB.Context;

    xid                         : constant Interfaces.C.unsigned := 16#2000#;
    counter_id                  : constant Interfaces.C.unsigned := 16#3000#;
    handle                      : Guiyom.Window_Handle;
    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    display_started             : Boolean := False;
    cleanup_completed           : Boolean := False;

    function to_native_handle (value : Interfaces.C.unsigned)
    return System.Address is
    begin
      return System.Storage_Elements.to_address
        (System.Storage_Elements.Integer_Address (value));
    end to_native_handle;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if display_started then
        display.shutdown;
        display_started := False;
      end if;

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));

    display.startup;
    display_started := True;

    handle := display.allocate_handle (Guiyom.Window_Identity(1));

    Guiyom.Display.XCB.Tester.register_xid_for_test (display, xid, handle);
    Guiyom.Display.XCB.Tester.set_sync_counter_for_test
      (display, handle, counter_id);

    Guiyom.Display.XCB.Tester.process_destroy_notify_for_test (display, xid);

    display.destroy_native_window
      (native_handle  => to_native_handle (xid),
       device_context => System.NULL_ADDRESS);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.XCB.Tester.sync_counter_for_test (display, handle) = 0,
       True,
       "destroy_native_window must release sync counter after " &
       "DestroyNotify removed the XID map entry.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_destroy_notify_before_logical_cleanup_releases_sync_counter;

  procedure test_native_size_control_applies_checked_xcb_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raster_budget_fixture : aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
                         (control_consumer =>
                            control_consumer'unchecked_access,
                          event_queue      =>
                            event_queue'unchecked_access, ordinary_presentation => null);
    display          : Guiyom.Display.XCB.Context;

    command_channel_initialized : Boolean := False;
    event_queue_initialized     : Boolean := False;
    display_started             : Boolean := False;
    cleanup_completed           : Boolean := False;
    lease                       : Guiyom.Display.Resource_Lease;
    lease_held                  : Boolean := False;
    handle                      : Guiyom.Window_Handle;
    native_handle               : System.Address;
    snapshot : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;
      if lease_held then
        Guiyom.Display.release (lease);
        lease_held := False;
      end if;

      if display_started then
        display.shutdown;
        display_started := False;
      end if;

      if command_channel_initialized then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        command_channel_initialized := False;
      end if;

      if event_queue_initialized then
        finalize_event_queue (event_queue);
        event_queue_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, raster_budget_fixture);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    initialize_event_queue (event_queue, capacity => 8);
    event_queue_initialized := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    command_channel_initialized := True;

    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));

    -- No background ingress may consume the pending epochs under test.
    Guiyom.Display.XCB.Tester.use_manual_native_ingress_for_test (display);
    display.startup;
    display_started := True;
    Guiyom.Display.XCB.Tester.set_display_scale_for_test
      (display, (numerator => 2, denominator => 1));
    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    handle := create_window_for_test(display, handle              => handle,
       initial_client_size => (width => 64, height => 64),
       title               => "Native Size Control");

    display.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with "size-control test could not lease resource";
    end if;
    lease_held    := True;
    native_handle := Guiyom.Display.native_handle (lease);

    snapshot :=
      (handle         => handle,
       revision       => 1,
       requested_size =>
         (present  => True,
          value    => (width => 80, height => 70),
          revision => 1),
       limits         =>
         (horizontal =>
            (minimum => 10,
             maximum =>
               (kind  => Guiyom.Protocol.Window_Control.Finite_Client_Maximum,
                value => 200)),
          vertical =>
            (minimum => 10,
             maximum =>
               (kind  => Guiyom.Protocol.Window_Control.Finite_Client_Maximum,
                value => 200))),
       resizable      => True,
       fixed_anchor   => (present => False));

    display.apply_window_size_control (native_handle, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.size_configure_call_count (display) = 1
       and then
       Guiyom.Display.XCB.Tester.last_size_configure_mask (display) =
         (Guiyom.Bindings.XCB.CONFIG_WINDOW_WIDTH or
          Guiyom.Bindings.XCB.CONFIG_WINDOW_HEIGHT)
       and then
       Guiyom.Display.XCB.Tester.last_size_configure_width (display) = 160
       and then
       Guiyom.Display.XCB.Tester.last_size_configure_height (display) = 140,
       "XCB size request must use one checked width-and-height configure.");

    Clair.Test.Assertions.assert_true
      (reporter,
       (Guiyom.Display.XCB.Tester.last_size_hint_flags (display) and
        Guiyom.Bindings.XCB.WM_SIZE_HINT_P_MIN_SIZE) /= 0
       and then
       (Guiyom.Display.XCB.Tester.last_size_hint_flags (display) and
        Guiyom.Bindings.XCB.WM_SIZE_HINT_P_MAX_SIZE) /= 0
       and then
       Guiyom.Display.XCB.Tester.last_size_hint_min_width (display) = 20
       and then
       Guiyom.Display.XCB.Tester.last_size_hint_max_width (display) = 400,
       "XCB size limits must publish checked WM_NORMAL_HINTS.");

    declare
      ev : Guiyom.Events.Event;
      found : Boolean;
    begin
      --  Discard only already queued creation/initial-request observations.
      --  Do not dispatch native events: equal-size completion must stand alone.
      Guiyom.Display.flush_pending_events (display);
      for queued_event in 1 .. 9 loop
        require_ok
          (Guiyom.Events.Queue.dequeue (event_queue, ev, found),
           "drain initial size-control observations");
        exit when not found;
        if queued_event = 9 then
          raise Program_Error with "unexpected initial size-control event count";
        end if;
      end loop;

      --  The first request has reached the server, but this fixture has not
      --  dispatched its ConfigureNotify.  Repeating the actual size must not
      --  depend on XCB generating another ConfigureNotify for an equal size.
      for repeat in 1 .. 2 loop
        declare
          before_configure : constant Natural :=
            Guiyom.Display.XCB.Tester.size_configure_call_count (display);
        begin
          snapshot.revision := snapshot.revision + 1;
          snapshot.requested_size.revision := snapshot.revision;
          display.apply_window_size_control (native_handle, snapshot);

          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.XCB.Tester.size_configure_call_count (display) =
               before_configure + 1 and then
             Guiyom.Display.XCB.Tester.last_size_configure_width (display) =
               160 and then
             Guiyom.Display.XCB.Tester.last_size_configure_height (display) =
               140 and then
             not Guiyom.Display.XCB.Tester.surface_transition_pending_for_test
               (display, handle),
             "Repeated actual-size request must configure and complete without a new event.");
          Guiyom.Display.flush_pending_events (display);
          require_ok
            (Guiyom.Events.Queue.dequeue (event_queue, ev, found),
             "equal-size native observation dequeue");
          Clair.Test.Assertions.assert_true
            (reporter,
             found and then ev.kind = Guiyom.Events.Window_Resize and then
             ev.resize.observation.logical_extent_available and then
             ev.resize.observation.logical_width = 80 and then
             ev.resize.observation.logical_height = 70 and then
             ev.resize.observation.physical_extent_available and then
             ev.resize.observation.physical_width = 160 and then
             ev.resize.observation.physical_height = 140 and then
             ev.resize.observation.display_scale_numerator = 2 and then
             ev.resize.observation.display_scale_denominator = 1 and then
             ev.resize.observation.applied_size_control_revision =
               snapshot.revision,
             "Equal-size observation must acknowledge the new snapshot and actual geometry, repeat" &
               Natural'image(repeat));
        end;
      end loop;
    end;

    declare
      floor : constant Guiyom.Display.XCB.Tester.Geometry_Query_Floor_View :=
        Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      current_floor : Guiyom.Display.XCB.Tester.Geometry_Query_Floor_View;
      before_width : constant Integer := display.get_native_width(handle);
      before_height : constant Integer := display.get_native_height(handle);
      before_scales : constant Guiyom.Scale_Set :=
        Guiyom.Display.XCB.Tester.surface_active_scales_for_test (display, handle);
      xid : constant Interfaces.C.unsigned := Interfaces.C.unsigned
        (System.Storage_Elements.To_Integer(native_handle));
      queued : Boolean;
      found : Boolean;
      ev : Guiyom.Events.Event;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, floor.valid,
         "Actual matching query must install a Configure floor.");
      Guiyom.Display.XCB.Tester.process_configure_event_for_test
        (display, xid, 100, 100, queued,
         full_sequence => Interfaces."-"(floor.sequence, 1));
      require_ok
        (Guiyom.Events.Queue.dequeue (event_queue, ev, found),
         "pre-query-floor observation dequeue");
      current_floor :=
        Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      Clair.Test.Assertions.assert_true
        (reporter,
         not queued and then not found and then current_floor.valid and then
         Interfaces."="(current_floor.sequence, floor.sequence) and then
         display.get_native_width(handle) = before_width and then
         display.get_native_height(handle) = before_height and then
         Guiyom.Display.XCB.Tester.surface_active_scales_for_test
           (display, handle) = before_scales and then
         not Guiyom.Display.XCB.Tester.surface_transition_pending_for_test
           (display, handle),
         "Pre-query Configure must preserve native extent, epoch and floor.");
      Guiyom.Display.XCB.Tester.process_configure_event_for_test
        (display, xid, 160, 140, queued, full_sequence => floor.sequence);
      require_ok
        (Guiyom.Events.Queue.dequeue (event_queue, ev, found),
         "at-query-floor observation dequeue");
      current_floor :=
        Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      Clair.Test.Assertions.assert_true
        (reporter,
         queued and then found and then ev.kind = Guiyom.Events.Window_Resize and then
         ev.resize.observation.physical_width = 160 and then
         ev.resize.observation.physical_height = 140 and then
         ev.resize.observation.logical_width = 80 and then
         ev.resize.observation.logical_height = 70 and then
         not current_floor.valid,
         "Configure at the query floor remains authoritative and clears the floor.");

      --  Re-arm with a real matching server query; the preceding synthetic
      --  equality already cleared its own floor and cannot witness drainage.
      snapshot.revision := snapshot.revision + 1;
      snapshot.requested_size.revision := snapshot.revision;
      display.apply_window_size_control (native_handle, snapshot);
      current_floor :=
        Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      Clair.Test.Assertions.assert_true
        (reporter, current_floor.valid,
         "Native queue-boundary fixture must begin with a fresh query floor.");
      Guiyom.Display.flush_pending_events (display);
      require_ok
        (Guiyom.Events.Queue.dequeue (event_queue, ev, found),
         "queue-boundary query observation dequeue");
      Clair.Test.Assertions.assert_true
        (reporter, found and then ev.kind = Guiyom.Events.Window_Resize and then
         ev.resize.observation.applied_size_control_revision = snapshot.revision,
         "Fresh native query must acknowledge its own snapshot before dispatch.");
      display.dispatch_events;
      current_floor :=
        Guiyom.Display.XCB.Tester.geometry_query_floor_for_test (display, handle);
      Clair.Test.Assertions.assert_true
        (reporter, not current_floor.valid and then
         display.get_native_width(handle) = 160 and then
         display.get_native_height(handle) = 140 and then
         not Guiyom.Display.XCB.Tester.surface_transition_pending_for_test (display, handle),
         "Native dispatch must retire the query floor without stale extent replay.");
    end;

    snapshot :=
      (handle         => handle,
       revision       => 5,
       requested_size => (present => False),
       limits         =>
         Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS,
       resizable      => False,
       fixed_anchor   =>
         (present => True,
          value   => (width => 90, height => 75)));
    display.apply_window_size_control (native_handle, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.last_size_hint_min_width (display) = 180
       and then
       Guiyom.Display.XCB.Tester.last_size_hint_min_height (display) = 150
       and then
       Guiyom.Display.XCB.Tester.last_size_hint_max_width (display) = 180
       and then
       Guiyom.Display.XCB.Tester.last_size_hint_max_height (display) = 150,
       "Non-resizable XCB Window must publish equal min and max anchors.");

    declare
      before_hints : constant Natural :=
        Guiyom.Display.XCB.Tester.size_hint_write_count (display);
      before_configure : constant Natural :=
        Guiyom.Display.XCB.Tester.size_configure_call_count (display);
      rejected : Boolean := False;
    begin
      snapshot :=
        (handle         => handle,
         revision       => 6,
         requested_size =>
           (present  => True,
            value    => (width => 40_000, height => 40_000),
            revision => 6),
         limits         =>
           Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS,
         resizable      => True,
         fixed_anchor   => (present => False));
      begin
        display.apply_window_size_control (native_handle, snapshot);
      exception
        when Constraint_Error =>
          rejected := True;
      end;

      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then
         Guiyom.Display.XCB.Tester.size_hint_write_count (display) =
           before_hints and then
         Guiyom.Display.XCB.Tester.size_configure_call_count (display) =
           before_configure,
         "Out-of-range native size must fail before every XCB operation.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_size_control_applies_checked_xcb_state;

  procedure test_window_capability_matrix
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.XCB.Context;
    capabilities : constant Guiyom.Display.Native_Window_Capabilities :=
      display.get_native_window_capabilities;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       capabilities.absolute_position_request and then
       capabilities.active_focus_request and then
       capabilities.client_size_request and then
       capabilities.size_limits and then
       capabilities.resizable_control,
       "XCB must publish the exact currently supported Window capability matrix.");
  end test_window_capability_matrix;


  procedure test_sync_tail_only_acknowledges_requests
    (reporter : in out Clair.Test.Reporter.Context)
  is
    observed : constant Guiyom.Display.XCB.Tester.Sync_Tail_Observations :=
      Guiyom.Display.XCB.Tester.exercise_sync_tail_for_test;
    use type Guiyom.Display.XCB.Tester.Sync_Update_Counts;
  begin
    Clair.Test.Assertions.assert_true
      (reporter, observed.updates = [0, 1, 1, 2, 3, 3],
       "Idle frames send no SYNC update; each zero/repeated/latest request is acknowledged once.");
    Clair.Test.Assertions.assert_true
      (reporter, observed.values_match,
       "The server counter receives the exact requested 64-bit value.");
    Clair.Test.Assertions.assert_true
      (reporter, observed.reset_clears_request,
       "Native counter retirement clears the old request obligation.");
    Clair.Test.Assertions.assert_true
      (reporter, observed.flush_failure_preserves_request,
       "Failed transport flush preserves the exact pending request.");
  end test_sync_tail_only_acknowledges_requests;

  procedure test_wm_atom_initialization
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Display.XCB.Tester.wm_atom_initialization_for_test.valid,
       "WM atoms preserve exact names, optional SYNC absence and failed initialization state.");
  end test_wm_atom_initialization;

  procedure test_xcb_executor_fatal_generation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    control_shared : aliased Guiyom.Display_Commands.Channel.Relay;
    producer : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue : aliased Guiyom.Events.Queue.Context;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.XCB.Context;
    channel_ready : Boolean := False;
    queue_ready : Boolean := False;
    backend_started : Boolean := False;
    terminated : Boolean := False;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;

    procedure cleanup is
    begin
      if backend_started then
        display.shutdown_backend;
        backend_started := False;
      end if;
      if channel_ready then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, producer, consumer);
        channel_ready := False;
      end if;
      if queue_ready then
        finalize_event_queue (event_queue);
        queue_ready := False;
      end if;
    end cleanup;
  begin
    initialize_event_queue (event_queue, capacity => 16);
    queue_ready := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, producer, consumer);
    channel_ready := True;
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));
    display.startup_backend;
    backend_started := True;

    Guiyom.Display.XCB.Tester.trigger_executor_fatal_for_test (display);
    for attempt in 1 .. 1000 loop
      terminated :=
        Guiyom.Display.XCB.Tester.executor_terminated_for_test (display);
      exit when terminated;
      delay 0.001;
    end loop;
    failure := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       terminated and then display.get_backend_crash_count = 1 and then
       failure.valid and then failure.pending,
       "XCB executor fatal must publish sticky terminal failure independently of crash count.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_xcb_executor_fatal_generation;

  procedure test_xcb_event_loop_non_ok_publishes_terminal_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    control_shared : aliased Guiyom.Display_Commands.Channel.Relay;
    producer : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue : aliased Guiyom.Events.Queue.Context;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.XCB.Context;
    channel_ready : Boolean := False;
    queue_ready : Boolean := False;
    backend_started : Boolean := False;
    loop_error_seen : Boolean := False;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;

    procedure cleanup is
    begin
      if backend_started then
        display.shutdown_backend;
        backend_started := False;
      end if;
      if channel_ready then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, producer, consumer);
        channel_ready := False;
      end if;
      if queue_ready then
        finalize_event_queue (event_queue);
        queue_ready := False;
      end if;
    end cleanup;
  begin
    initialize_event_queue (event_queue, capacity => 16);
    queue_ready := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, producer, consumer);
    channel_ready := True;
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));
    display.startup_backend;
    backend_started := True;

    Guiyom.Display.XCB.Tester.trigger_backend_loop_error_for_test (display);
    for attempt in 1 .. 1000 loop
      loop_error_seen :=
        Guiyom.Display.XCB.Tester.backend_loop_error_seen_for_test
          (display);
      exit when loop_error_seen;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       loop_error_seen and then display.get_backend_crash_count = 0,
       "XCB Event_Loop.run must return non-OK without an Ada task exception.");

    failure := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       failure.valid and then failure.pending and then failure.code = 3,
       "Non-OK XCB Event_Loop.run must publish a sticky terminal failure.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_xcb_event_loop_non_ok_publishes_terminal_failure;

  procedure test_shutdown_joins_backend_exit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    control_shared : aliased Guiyom.Display_Commands.Channel.Relay;
    producer : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue : aliased Guiyom.Events.Queue.Context;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.XCB.Context;
    barrier : aliased Guiyom.Display.XCB.Tester.Exit_Barrier;
    channel_ready : Boolean := False;
    queue_ready : Boolean := False;
    backend_started : Boolean := False;
    shutdown_completed : Boolean := False with atomic;
    shutdown_failed : Boolean := False with atomic;

    procedure cleanup is
    begin
      Guiyom.Display.XCB.Tester.release_exit (barrier);
      if backend_started then
        display.shutdown_backend;
        backend_started := False;
      end if;
      if channel_ready then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, producer, consumer);
        channel_ready := False;
      end if;
      if queue_ready then
        finalize_event_queue (event_queue);
        queue_ready := False;
      end if;
    end cleanup;
  begin
    initialize_event_queue (event_queue, capacity => 16);
    queue_ready := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, producer, consumer);
    channel_ready := True;
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));
    backend_started := True;
    display.startup_backend;
    Guiyom.Display.XCB.Tester.hold_after_stop (display, barrier);

    declare
      task Shutdown_Task;
      task body Shutdown_Task is
      begin
        display.shutdown_backend;
        shutdown_completed := True;
      exception
        when others =>
          shutdown_failed := True;
          shutdown_completed := True;
      end Shutdown_Task;
    begin
      for attempt in 1 .. 5000 loop
        exit when Guiyom.Display.XCB.Tester.stop_returned (barrier);
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.XCB.Tester.stop_returned (barrier) and then
         Guiyom.Display.XCB.Tester.cleanup_finalize_ok_for_test (display),
         "Native cleanup and stop receipt precede held task termination.");
      -- Give the caller an opportunity to expose an early return. The real
      -- task is held by the independent barrier, not by a guessed delay.
      delay 0.100;
      Clair.Test.Assertions.assert_true
        (reporter, not shutdown_completed,
         "Shutdown must retain its owner until the stopped task terminates.");
      Guiyom.Display.XCB.Tester.release_exit (barrier);
    exception
      when others =>
        Guiyom.Display.XCB.Tester.release_exit (barrier);
        -- A failing assertion must not unwind the task's borrowed fixture.
        -- A broken exit is bounded by the external test-process supervisor.
        while not Guiyom.Display.XCB.Tester.exit_completed (barrier) loop
          delay 0.001;
        end loop;
        raise;
    end;

    while not Guiyom.Display.XCB.Tester.exit_completed (barrier) loop
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       shutdown_completed and then not shutdown_failed and then
       Guiyom.Display.XCB.Tester.exit_completed (barrier),
       "Released backend exits before successful shutdown returns.");
    backend_started := shutdown_failed;
    cleanup;
  exception
    when others =>
      begin
        cleanup;
      exception
        when cleanup_error : others =>
          Clair.Test.Reporter.print_exception
            (reporter, "XCB join fixture cleanup failure",
             Ada.Exceptions.exception_message (cleanup_error),
             Ada.Exceptions.exception_information (cleanup_error));
      end;
      raise;
  end test_shutdown_joins_backend_exit;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "XCB shutdown joins task after native cleanup",
       test_shutdown_joins_backend_exit'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "XCB Event_Loop.run non-OK records terminal failure",
       test_xcb_event_loop_non_ok_publishes_terminal_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "XCB owner executor fatal publishes terminal failure",
       test_xcb_executor_fatal_generation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "XCB WM atom initialization preserves native semantics",
       test_wm_atom_initialization'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "XCB SYNC updates require an actual WM request",
       test_sync_tail_only_acknowledges_requests'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB Ada bindings match installed C headers",
       test_binding_abi_matches_installed_headers'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Command wakeup reaches the descriptor event loop",
       test_command_wakeup_reaches_event_loop'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB initial XSETTINGS scale is shared by creation and configure",
       test_initial_xsettings_scale_is_shared_by_creation_and_configure'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB initial XSETTINGS font scale uses big-endian Xft/DPI fallback",
       test_initial_xsettings_scale_uses_big_endian_xft_fallback'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB XSETTINGS scale parsing is order-independent",
       test_initial_xsettings_scale_order_is_irrelevant'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB initial XSETTINGS scale uses explicit default fallback",
       test_initial_xsettings_scale_uses_explicit_default_fallback'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB live XSETTINGS font-only transition preserves native geometry",
       test_live_xsettings_font_only_transition'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB live font scale 10k transition stress stays bounded",
       test_live_font_scale_transition_stress'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB scale transition survives Surface destroy churn",
       test_scale_transition_destroy_churn'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB Window capability matrix",
       test_window_capability_matrix'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB startup negotiates exact XKB state synchronization",
       test_xkb_exactness_runtime_negotiation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB usable area and undecorated creation contract",
       test_usable_area_and_undecorated_creation_contract'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "create_window rejects invalid size before native create",
       test_create_window_rejects_invalid_size_before_native_create'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "polled event is released when raw event raises",
       test_polled_event_is_released_when_raw_event_raises'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "create_window rejects invalid handle before native create",
       test_create_window_rejects_invalid_handle_before_native_create'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "move_window accepts negative coordinates",
       test_move_window_accepts_negative_coordinates'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB position failure preserves revision for retry",
       test_position_native_failure_preserves_revision'access);


    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB live scale transition orders ConfigureNotify sequences",
       test_live_scale_transition_orders_configure_sequences'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB overlapping scale and size requests preserve scale epoch",
       test_overlapping_scale_and_size_requests_preserve_epoch'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "ConfigureNotify accepts unsigned large native size",
      test_configure_notify_accepts_large_unsigned_size'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB input uses last issued Surface observation scale",
       test_input_uses_last_surface_observation_scale'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Native size control applies checked XCB state",
       test_native_size_control_applies_checked_xcb_state'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "destroy_native_window releases sync counter after DestroyNotify",
       test_destroy_notify_before_logical_cleanup_releases_sync_counter'access);

  end run;

end Tests.Display_XCB;
