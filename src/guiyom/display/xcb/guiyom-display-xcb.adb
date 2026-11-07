-- ============================================================================
-- guiyom-display-xcb.adb
-- Copyright (c) 2025, 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Ada.Unchecked_Conversion;
with System.Address_To_Access_Conversions;
with Interfaces.C.Strings;
with System.Storage_Elements;
with Ada.Text_IO;
with Ada.Real_Time;
with Ada.Unchecked_Deallocation;
with Clair.Event_Loop;
with Clair.Log;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display.Clipboard;
with Guiyom.Protocol.Events;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Provider_Identity.XCB;

package body Guiyom.Display.XCB is
  use type Guiyom.Events.Event_Source;
  use type Guiyom.Window_Control.Control_Revision;

  use type Guiyom.Bindings.XCB.Get_Window_Attributes_Reply_Access;

  protected body Pointer_Projection_Test_State is
    procedure reset is
    begin
      pending          := False;
      result_completed := False;
      result_admitted  := False;
      current_request  := (others => <>);
    end reset;

    procedure submit
      (request  : Pointer_Projection_Test_Request;
       accepted : out Boolean) is
    begin
      if pending then
        accepted := False;
        return;
      end if;

      current_request  := request;
      pending          := True;
      result_completed := False;
      result_admitted  := False;
      accepted         := True;
    end submit;

    procedure take
      (request : out Pointer_Projection_Test_Request;
       found   : out Boolean) is
    begin
      if pending then
        request := current_request;
        pending := False;
        found   := True;
      else
        request := (others => <>);
        found   := False;
      end if;
    end take;

    procedure complete (admitted : Boolean) is
    begin
      result_admitted  := admitted;
      result_completed := True;
    end complete;

    procedure capture
      (completed : out Boolean;
       admitted  : out Boolean) is
    begin
      completed := result_completed;
      admitted  := result_admitted;
    end capture;
  end Pointer_Projection_Test_State;

  use type Guiyom.Display_Channels.Bundle_Access;

  use type Interfaces.C.unsigned_short;
  use type Interfaces.C.unsigned_char;
  use type Interfaces.Unsigned_8;
  use type Interfaces.Unsigned_16;
  use type Interfaces.Integer_32;
  use type System.Address;
  use type Guiyom.Display_Factory.Instance_Access;
  use type System.Storage_Elements.Storage_Offset;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Events.Standard_Key;
  use type Clair.Status.Code;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;
  use type Interfaces.Integer_64;
  use type Guiyom.Protocol.Clipboard.Request_Id;
  use type Guiyom.Protocol.Clipboard.Text_Access;

  package XCB_API renames Guiyom.Bindings.XCB;

  function native_query_usable_area
    (connection           : XCB_API.Connection;
     root                 : Interfaces.C.unsigned;
     workarea_atom        : Interfaces.C.unsigned;
     current_desktop_atom : Interfaces.C.unsigned;
     point_x              : Interfaces.Integer_32;
     point_y              : Interfaces.Integer_32;
     area_x               : access Interfaces.Integer_32;
     area_y               : access Interfaces.Integer_32;
     area_width           : access Interfaces.Unsigned_32;
     area_height          : access Interfaces.Unsigned_32)
  return Interfaces.C.int
  with import,
       convention    => c,
       external_name => "guiyom_xcb_query_usable_area";

  function native_query_window_extent
    (connection : XCB_API.Connection;
     window, root : Interfaces.C.unsigned;
     width, height : access Interfaces.Unsigned_32) return Interfaces.C.int
    with Import, Convention => C,
         External_Name => "guiyom_xcb_query_window_extent";

  NATIVE_AREA_AVAILABLE   : constant Interfaces.C.int := 0;
  NATIVE_AREA_UNAVAILABLE : constant Interfaces.C.int := 1;
  NATIVE_AREA_UNSUPPORTED : constant Interfaces.C.int := 2;
  NATIVE_AREA_FAILED      : constant Interfaces.C.int := 3;

  use type XCB_API.Generic_Error_Access;
  use type XCB_API.Intern_Atom_Reply_Access;
  use type XCB_API.Get_Selection_Owner_Reply_Access;
  use type XCB_API.Query_Extension_Reply_Access;
  use type XCB_API.Setup_Access;
  use type XCB_API.Screen_Access;
  use type XCB_API.xcb_sync_initialize_reply_access;

  procedure free_display_instance is new Ada.Unchecked_Deallocation
    (object => Guiyom.Display.Context'class,
     name   => Guiyom.Display_Factory.Instance_Access);

  procedure free_provider is new Ada.Unchecked_Deallocation
    (object => Provider_Implementation,
     name   => Provider_Implementation_Access);

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code is
  begin
    if owner.provider /= null then
      return Clair.Status.INVALID_STATE;
    end if;

    begin
      owner.provider := new Provider_Implementation;
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;

    return Clair.Status.OK;
  end create_provider;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Display_Provider.Provider_Access is
  begin
    return Guiyom.Display_Provider.Provider_Access(owner.provider);
  end get_provider;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if owner.provider = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    owner.provider.lifecycle_state.begin_destroy (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      free_provider (owner.provider);
    exception
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;
    return Clair.Status.OK;
  end destroy_provider;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.XCB.DISPLAY_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Display_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return (supports_windowed_targets => True,
            supports_headless_targets => False,
            supports_remote_targets   => False);
  end get_capabilities;

  overriding function get_target_resource_family
    (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID;
  end get_target_resource_family;

  overriding function create_instance
    (self     : in out Provider_Implementation;
     instance : out Guiyom.Display_Factory.Instance_Access)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    instance := null;

    self.lifecycle_state.begin_instance_create (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      instance := new Context;
      Guiyom.Display.prepare_control_storage (instance.all);
      Context(instance.all).provider_owner_address := self'address;
    exception
      when Storage_Error =>
        free_display_instance (instance);
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        free_display_instance (instance);
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.INTERNAL_ERROR;
    end;

    self.lifecycle_state.complete_instance_create (True);
    return Clair.Status.OK;
  end create_instance;

  overriding function get_terminal_failure_policy
    (self : Provider_Implementation)
  return Guiyom.Display_Factory.Terminal_Failure_Policy
  is
    pragma Unreferenced (self);
  begin
    return Guiyom.Display_Factory.Reconnect;
  end get_terminal_failure_policy;

  overriding function prepare_instance_release
    (self        : in out Provider_Implementation;
     instance    : Guiyom.Display_Factory.Instance_Access;
     diagnostics : out Guiyom.Display.Release_Diagnostic_Snapshot;
     outcome     : out Guiyom.Display_Factory.Release_Preparation_Outcome)
  return Clair.Status.Code is
  begin
    diagnostics := (others => <>);
    outcome     := Guiyom.Display_Factory.Release_Outcome_Unknown;
    if not self.lifecycle_state.is_active then
      return Clair.Status.INVALID_STATE;
    end if;

    if instance = null or else
       not (instance.all in Context'class) or else
       Context(instance.all).provider_owner_address /= self'address
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    Guiyom.Display_Factory.shutdown_and_capture
      (instance, diagnostics, outcome);
    return Clair.Status.OK;
  end prepare_instance_release;

  overriding function release_instance_storage
    (self     : in out Provider_Implementation;
     instance : in out Guiyom.Display_Factory.Instance_Access;
     outcome  : out Guiyom.Display_Factory.Storage_Release_Outcome)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    outcome := Guiyom.Display_Factory.Storage_Retained;
    if instance = null or else
       not (instance.all in Context'class) or else
       Context(instance.all).provider_owner_address /= self'address
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    self.lifecycle_state.begin_instance_release (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      free_display_instance (instance);
    exception
      when others =>
        self.lifecycle_state.complete_instance_release (False);
        outcome := Guiyom.Display_Factory.Storage_Outcome_Unknown;
        return Clair.Status.INTERNAL_ERROR;
    end;

    self.lifecycle_state.complete_instance_release (True);
    outcome := Guiyom.Display_Factory.Storage_Consumed;
    return Clair.Status.OK;
  end release_instance_storage;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_first : Boolean;
    status   : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_acquire (is_first, status);

    if status /= Clair.Status.OK or else not is_first then
      return status;
    end if;

    -- XCB connections and XKB state are owned by per-session Context objects.
    self.lifecycle_state.complete_acquire (True);
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_last : Boolean;
    status  : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_release (is_last, status);

    if status /= Clair.Status.OK or else not is_last then
      return status;
    end if;

    self.lifecycle_state.complete_release (True);
    return Clair.Status.OK;
  end release;

  function diagnostic_provider_reference_count (owner : Provider_Owner)
  return Natural is
  begin
    if owner.provider = null then
      return 0;
    end if;
    return owner.provider.lifecycle_state.reference_total;
  end diagnostic_provider_reference_count;

  function diagnostic_provider_live_instance_count (owner : Provider_Owner)
  return Natural is
  begin
    if owner.provider = null then
      return 0;
    end if;
    return owner.provider.lifecycle_state.live_instance_total;
  end diagnostic_provider_live_instance_count;

  function diagnostic_provider_initialization_count (owner : Provider_Owner)
  return Natural is
  begin
    if owner.provider = null then
      return 0;
    end if;
    return owner.provider.lifecycle_state.initialization_total;
  end diagnostic_provider_initialization_count;

  function diagnostic_provider_finalization_count (owner : Provider_Owner)
  return Natural is
  begin
    if owner.provider = null then
      return 0;
    end if;
    return owner.provider.lifecycle_state.finalization_total;
  end diagnostic_provider_finalization_count;

  function diagnostic_provider_has_fault (owner : Provider_Owner)
  return Boolean is
  begin
    return owner.provider /= null and then
      owner.provider.lifecycle_state.has_fault;
  end diagnostic_provider_has_fault;

  procedure reset_provider_diagnostics_for_test (owner : in out Provider_Owner)
  is
  begin
    if owner.provider = null then
      raise Program_Error with "XCB Provider Owner is not initialized";
    end if;
    owner.provider.lifecycle_state.reset_diagnostics;
  end reset_provider_diagnostics_for_test;

  type Event_Loop_Source_Handle_Access is
    access all Clair.Event_Loop.Source_Handle;
  type Boolean_Access is access all Boolean;

  type Watch_Kind is
    (XCB_Event_Watch,
     Command_Watch);

  type Backend_IO_Handler is record
    kind      : Watch_Kind := XCB_Event_Watch;
    user_data : System.Address := System.NULL_ADDRESS;
  end record;
  type Backend_IO_Handler_Access is access all Backend_IO_Handler;

  type Task_Data_Record is record
    ctx             : Context_Access := null;
    task_loop       : access Clair.Event_Loop.Context := null;
    xcb_watch       : Event_Loop_Source_Handle_Access := null;
    xcb_watch_added : Boolean_Access := null;
    xcb_handler     : Backend_IO_Handler_Access := null;
  end record;
  type Task_Data_Access is access all Task_Data_Record;

  function to_backend_io_handler is new Ada.Unchecked_Conversion
    (System.Address, Backend_IO_Handler_Access);

  function on_io
    (source   : access constant Clair.Event_Loop.Source_Handle;
     fd       : Clair.IO.Descriptor;
     events   : Clair.Event_Loop.Event_Mask;
     context  : System.Address) return Clair.Status.Code
  with Convention => C;

  function suspend_xcb_watch
    (task_data : Task_Data_Access) return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if task_data = null or else task_data.task_loop = null or else
       task_data.xcb_watch = null or else
       task_data.xcb_watch_added = null or else
       not task_data.xcb_watch_added.all
    then
      return Clair.Status.OK;
    end if;

    status := Clair.Event_Loop.remove
      (task_data.task_loop.all, task_data.xcb_watch.all);
    if status = Clair.Status.OK then
      task_data.xcb_watch_added.all := False;
    end if;
    return status;
  end suspend_xcb_watch;

  function resume_xcb_watch
    (task_data : Task_Data_Access) return Clair.Status.Code
  is
    handler : Backend_IO_Handler_Access;
    status  : Clair.Status.Code;
  begin
    if task_data = null or else task_data.ctx = null or else
       task_data.task_loop = null or else task_data.xcb_watch = null or else
       task_data.xcb_watch_added = null or else
       task_data.xcb_watch_added.all
    then
      return Clair.Status.OK;
    end if;

    handler := task_data.xcb_handler;
    if handler = null then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Clair.Event_Loop.add_watch
      (self             => task_data.task_loop.all,
       fd               => Clair.IO.Descriptor
                             (XCB_API.xcb_get_file_descriptor
                                (task_data.ctx.conn)),
       events           => Clair.Event_Loop.EVENT_INPUT,
       callback         => on_io'access,
       callback_context => handler.all'address,
       source           => task_data.xcb_watch.all);
    if status = Clair.Status.OK then
      task_data.xcb_watch_added.all := True;
    end if;
    return status;
  end resume_xcb_watch;

  function synchronize_xcb_watch
    (task_data : Task_Data_Access) return Clair.Status.Code is
  begin
    if task_data = null or else task_data.ctx = null then
      return Clair.Status.INVALID_STATE;
    end if;

    if task_data.ctx.native_event_ingress_blocked then
      return suspend_xcb_watch (task_data);
    else
      return resume_xcb_watch (task_data);
    end if;
  end synchronize_xcb_watch;

  function to_c_int is new Ada.Unchecked_Conversion
    (Interfaces.C.unsigned, Interfaces.C.int);

  -----------------------------------------------------------------------------
  --  Forward Declarations
  -----------------------------------------------------------------------------
  function on_command_event
    (source    : System.Address;
     fd        : Clair.IO.Descriptor;
     events    : Interfaces.C.unsigned;
     user_data : System.Address) return Clair.Status.Code;
  pragma export (c, on_command_event, "on_command_event");

  function on_xcb_event
    (source    : System.Address;
     fd        : Clair.IO.Descriptor;
     events    : Interfaces.C.unsigned;
     user_data : System.Address) return Clair.Status.Code;
  pragma export (c, on_xcb_event, "on_xcb_event");

  -----------------------------------------------------------------------------
  --  Helper Functions
  -----------------------------------------------------------------------------
  function to_address (value : Interfaces.C.unsigned_long)
  return System.Address is
  begin
    return System.Storage_Elements.to_address
             (System.Storage_Elements.Integer_Address(value));
  end to_address;

  function to_unsigned_long (value : System.Address)
  return Interfaces.C.unsigned_long is
  begin
    return Interfaces.C.unsigned_long
             (System.Storage_Elements.to_integer(value));
  end to_unsigned_long;

  function to_ctx_ptr is new Ada.Unchecked_Conversion
    (System.Address, Context_Access);

  function to_raw_address is new Ada.Unchecked_Conversion
    (Source => XCB_API.Intern_Atom_Reply_Access,
     Target => System.Address);

  procedure ignore_void_cookie (cookie : XCB_API.Void_Cookie_T)
  is
    pragma unreferenced (cookie);
  begin
    null;
  end ignore_void_cookie;
  pragma inline (ignore_void_cookie);

  -----------------------------------------------------------------------------
  --  libxkbcommon-x11 Thin Bindings
  -----------------------------------------------------------------------------
  function xkb_context_new (flags : Interfaces.C.unsigned) return System.Address
    with import, convention => c, external_name => "xkb_context_new";
  procedure xkb_context_unref (context : System.Address)
    with import, convention => c, external_name => "xkb_context_unref";

  function xkb_x11_setup_xkb_extension
    (connection            : System.Address;
     major_xkb_version     : Interfaces.C.unsigned_short;
     minor_xkb_version     : Interfaces.C.unsigned_short;
     flags                 : Interfaces.C.unsigned;
     major_xkb_version_out : access Interfaces.C.unsigned_short;
     minor_xkb_version_out : access Interfaces.C.unsigned_short;
     base_event_out        : access Interfaces.C.unsigned_char;
     base_error_out        : access Interfaces.C.unsigned_char)
  return Interfaces.C.int
  with import,
       convention => c,
       external_name => "xkb_x11_setup_xkb_extension";

  function xkb_x11_get_core_keyboard_device_id (connection : System.Address)
  return Interfaces.C.int
  with import,
       convention => c,
       external_name => "xkb_x11_get_core_keyboard_device_id";

  function xkb_x11_keymap_new_from_device
    (context    : System.Address;
     connection : System.Address;
     device_id  : Interfaces.C.int;
     flags      : Interfaces.C.unsigned)
  return System.Address
  with import,
       convention => c,
       external_name => "xkb_x11_keymap_new_from_device";

  procedure xkb_keymap_unref (keymap : System.Address)
    with import, convention => c, external_name => "xkb_keymap_unref";

  function xkb_x11_state_new_from_device
    (keymap     : System.Address;
     connection : System.Address;
     device_id  : Interfaces.C.int)
  return System.Address
  with import,
       convention => c,
       external_name => "xkb_x11_state_new_from_device";

  procedure xkb_state_unref (state : System.Address)
    with import, convention => c, external_name => "xkb_state_unref";

  function xkb_state_update_mask
    (state            : System.Address;
     depressed_mods   : Interfaces.C.unsigned;
     latched_mods     : Interfaces.C.unsigned;
     locked_mods      : Interfaces.C.unsigned;
     depressed_layout : Interfaces.C.unsigned;
     latched_layout   : Interfaces.C.unsigned;
     locked_layout    : Interfaces.C.unsigned) return Interfaces.C.unsigned
    with import, convention => c, external_name => "xkb_state_update_mask";

  function xkb_state_key_get_one_sym
    (state   : System.Address;
     keycode : Interfaces.C.unsigned) return Interfaces.Unsigned_32
    with import, convention => c, external_name => "xkb_state_key_get_one_sym";

  XCB_XKB_USE_CORE_KBD : constant Interfaces.C.unsigned_short := 256;
  XCB_XKB_DETECTABLE_AUTO_REPEAT : constant Interfaces.C.unsigned := 1;
  XCB_XKB_EVENT_NEW_KEYBOARD : constant Interfaces.C.unsigned_short := 1;
  XCB_XKB_EVENT_MAP : constant Interfaces.C.unsigned_short := 2;
  XCB_XKB_EVENT_STATE : constant Interfaces.C.unsigned_short := 4;
  XCB_XKB_MAP_ALL : constant Interfaces.C.unsigned_short := 16#00FF#;

  type XKB_Per_Client_Flags_Cookie is record
    sequence : Interfaces.C.unsigned;
  end record
  with convention => c_pass_by_copy;

  type XKB_Pad_6 is array (Natural range 0 .. 5) of
    Interfaces.C.unsigned_char
  with convention => c;

  type XKB_Pad_8 is array (Natural range 0 .. 7) of
    Interfaces.C.unsigned_char
  with convention => c;

  type XKB_Per_Client_Flags_Reply is record
    response_type      : Interfaces.C.unsigned_char;
    device_id          : Interfaces.C.unsigned_char;
    sequence           : Interfaces.C.unsigned_short;
    length             : Interfaces.C.unsigned;
    supported          : Interfaces.C.unsigned;
    value              : Interfaces.C.unsigned;
    auto_ctrls         : Interfaces.C.unsigned;
    auto_ctrls_values  : Interfaces.C.unsigned;
    pad0               : XKB_Pad_8;
  end record
  with convention => c;

  function xcb_xkb_per_client_flags
    (connection         : XCB_API.Connection;
     device_spec        : Interfaces.C.unsigned_short;
     change             : Interfaces.C.unsigned;
     value              : Interfaces.C.unsigned;
     ctrls_to_change    : Interfaces.C.unsigned;
     auto_ctrls         : Interfaces.C.unsigned;
     auto_ctrls_values  : Interfaces.C.unsigned)
     return XKB_Per_Client_Flags_Cookie
  with import, convention => c,
       external_name => "xcb_xkb_per_client_flags";

  function xcb_xkb_per_client_flags_reply
    (connection : XCB_API.Connection;
     cookie     : XKB_Per_Client_Flags_Cookie;
     error      : access System.Address) return System.Address
  with import, convention => c,
       external_name => "xcb_xkb_per_client_flags_reply";

  function xcb_xkb_select_events_checked
    (connection       : XCB_API.Connection;
     device_spec      : Interfaces.C.unsigned_short;
     affect_which     : Interfaces.C.unsigned_short;
     clear            : Interfaces.C.unsigned_short;
     select_all       : Interfaces.C.unsigned_short;
     affect_map       : Interfaces.C.unsigned_short;
     map              : Interfaces.C.unsigned_short;
     details          : System.Address) return XCB_API.Void_Cookie_T
  with import, convention => c,
       external_name => "xcb_xkb_select_events_checked";

  function select_xkb_events (connection : XCB_API.Connection) return Boolean
  is
    selected_events : constant Interfaces.C.unsigned_short :=
      XCB_XKB_EVENT_NEW_KEYBOARD or XCB_XKB_EVENT_MAP or
      XCB_XKB_EVENT_STATE;
    cookie : XCB_API.Void_Cookie_T;
    error  : XCB_API.Generic_Error_Access;
  begin
    cookie := xcb_xkb_select_events_checked
      (connection   => connection,
       device_spec  => XCB_XKB_USE_CORE_KBD,
       affect_which => selected_events,
       clear        => 0,
       select_all   => selected_events,
       affect_map   => XCB_XKB_MAP_ALL,
       map          => XCB_XKB_MAP_ALL,
       details      => System.NULL_ADDRESS);
    error := XCB_API.xcb_request_check (connection, cookie);
    if error = null then
      return True;
    end if;

    XCB_API.free (error.all'address);
    return False;
  end select_xkb_events;

  function request_detectable_autorepeat
    (connection : XCB_API.Connection; enable : Boolean := True)
  return Boolean
  is
    cookie : constant XKB_Per_Client_Flags_Cookie :=
      xcb_xkb_per_client_flags
        (connection        => connection,
         device_spec       => XCB_XKB_USE_CORE_KBD,
         change            => XCB_XKB_DETECTABLE_AUTO_REPEAT,
         value             =>
           (if enable then XCB_XKB_DETECTABLE_AUTO_REPEAT else 0),
         ctrls_to_change   => 0,
         auto_ctrls        => 0,
         auto_ctrls_values => 0);
    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address := System.NULL_ADDRESS;
    enabled       : Boolean := False;
  begin
    reply_address := xcb_xkb_per_client_flags_reply
      (connection, cookie, error_address'access);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      return False;
    end if;

    if reply_address = System.NULL_ADDRESS then
      return False;
    end if;

    declare
      reply : XKB_Per_Client_Flags_Reply;
      for reply'address use reply_address;
      pragma import (ada, reply);
    begin
      enabled :=
        (reply.supported and XCB_XKB_DETECTABLE_AUTO_REPEAT) /= 0 and then
        ((reply.value and XCB_XKB_DETECTABLE_AUTO_REPEAT) /= 0) = enable;
    end;

    XCB_API.free (reply_address);
    return enabled;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      return False;
  end request_detectable_autorepeat;

  type XKB_Get_State_Cookie is record
    sequence : Interfaces.C.unsigned;
  end record
  with convention => c_pass_by_copy;

  type XKB_Get_State_Reply is record
    response_type      : Interfaces.C.unsigned_char;
    device_id          : Interfaces.C.unsigned_char;
    sequence           : Interfaces.C.unsigned_short;
    length             : Interfaces.C.unsigned;
    mods               : Interfaces.C.unsigned_char;
    base_mods          : Interfaces.C.unsigned_char;
    latched_mods       : Interfaces.C.unsigned_char;
    locked_mods        : Interfaces.C.unsigned_char;
    group              : Interfaces.C.unsigned_char;
    locked_group       : Interfaces.C.unsigned_char;
    base_group         : Interfaces.C.short;
    latched_group      : Interfaces.C.short;
    compat_state       : Interfaces.C.unsigned_char;
    grab_mods          : Interfaces.C.unsigned_char;
    compat_grab_mods   : Interfaces.C.unsigned_char;
    lookup_mods        : Interfaces.C.unsigned_char;
    compat_lookup_mods : Interfaces.C.unsigned_char;
    pad0               : Interfaces.C.unsigned_char;
    ptr_btn_state      : Interfaces.C.unsigned_short;
    pad1               : XKB_Pad_6;
  end record
  with convention => c;

  function xcb_xkb_get_state
    (connection  : XCB_API.Connection;
     device_spec : Interfaces.C.unsigned_short) return XKB_Get_State_Cookie
  with import, convention => c, external_name => "xcb_xkb_get_state";

  function xcb_xkb_get_state_reply
    (connection : XCB_API.Connection;
     cookie     : XKB_Get_State_Cookie;
     error      : access System.Address) return System.Address
  with import, convention => c, external_name => "xcb_xkb_get_state_reply";

  type XKB_State_Notify_Event is record
    response_type       : Interfaces.C.unsigned_char;
    xkb_type            : Interfaces.C.unsigned_char;
    sequence            : Interfaces.C.unsigned_short;
    time                : Interfaces.C.unsigned;
    device_id           : Interfaces.C.unsigned_char;
    mods                : Interfaces.C.unsigned_char;
    base_mods           : Interfaces.C.unsigned_char;
    latched_mods        : Interfaces.C.unsigned_char;
    locked_mods         : Interfaces.C.unsigned_char;
    group               : Interfaces.C.unsigned_char;
    base_group          : Interfaces.C.short;
    latched_group       : Interfaces.C.short;
    locked_group        : Interfaces.C.unsigned_char;
    compat_state        : Interfaces.C.unsigned_char;
    grab_mods           : Interfaces.C.unsigned_char;
    compat_grab_mods    : Interfaces.C.unsigned_char;
    lookup_mods         : Interfaces.C.unsigned_char;
    compat_lookup_mods  : Interfaces.C.unsigned_char;
    ptr_btn_state       : Interfaces.C.unsigned_short;
    changed             : Interfaces.C.unsigned_short;
    keycode             : Interfaces.C.unsigned_char;
    event_type          : Interfaces.C.unsigned_char;
    request_major       : Interfaces.C.unsigned_char;
    request_minor       : Interfaces.C.unsigned_char;
  end record
  with convention => c;

  type Query_Keymap_Cookie is record
    sequence : Interfaces.C.unsigned;
  end record
  with convention => c_pass_by_copy;

  type Query_Keymap_Bytes is array (Natural range 0 .. 31) of
    Interfaces.C.unsigned_char
  with convention => c;

  type Query_Keymap_Reply is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    length        : Interfaces.C.unsigned;
    keys          : Query_Keymap_Bytes;
  end record
  with convention => c;

  function xcb_query_keymap (connection : XCB_API.Connection)
  return Query_Keymap_Cookie
  with import, convention => c, external_name => "xcb_query_keymap";

  function xcb_query_keymap_reply
    (connection : XCB_API.Connection;
     cookie     : Query_Keymap_Cookie;
     error      : access System.Address) return System.Address
  with import, convention => c, external_name => "xcb_query_keymap_reply";

  function diagnostic_xkb_per_client_cookie_object_size return Natural is
  begin
    return XKB_Per_Client_Flags_Cookie'object_size;
  end diagnostic_xkb_per_client_cookie_object_size;

  function diagnostic_xkb_per_client_reply_object_size return Natural is
  begin
    return XKB_Per_Client_Flags_Reply'object_size;
  end diagnostic_xkb_per_client_reply_object_size;

  function diagnostic_xkb_get_state_cookie_object_size return Natural is
  begin
    return XKB_Get_State_Cookie'object_size;
  end diagnostic_xkb_get_state_cookie_object_size;

  function diagnostic_xkb_get_state_reply_object_size return Natural is
  begin
    return XKB_Get_State_Reply'object_size;
  end diagnostic_xkb_get_state_reply_object_size;

  function diagnostic_query_keymap_cookie_object_size return Natural is
  begin
    return Query_Keymap_Cookie'object_size;
  end diagnostic_query_keymap_cookie_object_size;

  function diagnostic_query_keymap_reply_object_size return Natural is
  begin
    return Query_Keymap_Reply'object_size;
  end diagnostic_query_keymap_reply_object_size;

  function diagnostic_xkb_state_notify_object_size return Natural is
  begin
    return XKB_State_Notify_Event'object_size;
  end diagnostic_xkb_state_notify_object_size;

  procedure set_held_key
    (bitmap  : in out Key_Held_Bitmap;
     keycode : Interfaces.C.unsigned_char;
     held    : Boolean)
  is
    index : constant Natural := Natural(keycode) / 64;
    bit   : constant Natural := Natural(keycode) mod 64;
    mask  : constant Interfaces.Unsigned_64 :=
      Interfaces.Shift_Left (Interfaces.Unsigned_64(1), bit);
  begin
    if held then
      bitmap(index) := bitmap(index) or mask;
    else
      bitmap(index) := bitmap(index) and not mask;
    end if;
  end set_held_key;

  function any_held_key (bitmap : Key_Held_Bitmap) return Boolean is
  begin
    for word of bitmap loop
      if word /= 0 then
        return True;
      end if;
    end loop;
    return False;
  end any_held_key;

  procedure refresh_xkb_group_state (ctx : Context_Access)
  is
    cookie : XKB_Get_State_Cookie;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address := System.NULL_ADDRESS;
  begin
    ctx.xkb_group_state_known := False;
    ctx.xkb_effective_group   := 0;

    if ctx.conn = XCB_API.NULL_CONNECTION then
      return;
    end if;

    cookie        := xcb_xkb_get_state (ctx.conn, XCB_XKB_USE_CORE_KBD);
    reply_address := xcb_xkb_get_state_reply
      (ctx.conn, cookie, error_address'access);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
    end if;

    if reply_address = System.NULL_ADDRESS then
      return;
    end if;

    declare
      reply : XKB_Get_State_Reply;
      for reply'address use reply_address;
      pragma import (ada, reply);
    begin
      ctx.xkb_effective_group   := reply.group;
      ctx.xkb_group_state_known := ctx.xkb_events_selected;
      if not ctx.xkb_group_state_known then
        ctx.xkb_effective_group := 0;
      end if;
    end;

    XCB_API.free (reply_address);
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      ctx.xkb_group_state_known := False;
      ctx.xkb_effective_group   := 0;
  end refresh_xkb_group_state;

  procedure invalidate_xkb_logical_state (ctx : Context_Access) is
  begin
    if ctx.xkb_st /= System.NULL_ADDRESS then
      xkb_state_unref (ctx.xkb_st);
      ctx.xkb_st := System.NULL_ADDRESS;
    end if;

    if ctx.xkb_map /= System.NULL_ADDRESS then
      xkb_keymap_unref (ctx.xkb_map);
      ctx.xkb_map := System.NULL_ADDRESS;
    end if;

    ctx.alt_state_known       := False;
    ctx.alt_held_keys         := [others => 0];
    ctx.xkb_group_state_known := False;
    ctx.xkb_effective_group   := 0;
  end invalidate_xkb_logical_state;

  procedure seed_alt_tracking (ctx : Context_Access)
  is
    cookie : Query_Keymap_Cookie;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address := System.NULL_ADDRESS;
  begin
    ctx.alt_state_known := False;
    ctx.alt_held_keys   := [others => 0];

    if ctx.conn = XCB_API.NULL_CONNECTION or else
       ctx.xkb_st = System.NULL_ADDRESS
    then
      return;
    end if;

    cookie        := xcb_query_keymap (ctx.conn);
    reply_address := xcb_query_keymap_reply
      (ctx.conn, cookie, error_address'access);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
    end if;

    if reply_address = System.NULL_ADDRESS then
      return;
    end if;

    declare
      reply : Query_Keymap_Reply;
      for reply'address use reply_address;
      pragma import (ada, reply);
    begin
      for byte_index in reply.keys'range loop
        declare
          byte_value : constant Interfaces.C.unsigned_char :=
            reply.keys(byte_index);
        begin
          for bit in 0 .. 7 loop
            if (byte_value and Interfaces.C.unsigned_char
                  (Interfaces.Shift_Left (Interfaces.Unsigned_8(1), bit))) /= 0
            then
              declare
                keycode : constant Interfaces.C.unsigned_char :=
                  Interfaces.C.unsigned_char(byte_index * 8 + bit);
                keysym : constant Interfaces.Unsigned_32 :=
                  xkb_state_key_get_one_sym
                    (ctx.xkb_st, Interfaces.C.unsigned(keycode));
              begin
                if keysym in 16#FFE9# | 16#FFEA# then
                  set_held_key (ctx.alt_held_keys, keycode, True);
                end if;
              end;
            end if;
          end loop;
        end;
      end loop;
    end;

    XCB_API.free (reply_address);
    ctx.alt_state_known := ctx.xkb_events_selected;
    if not ctx.alt_state_known then
      ctx.alt_held_keys := [others => 0];
    end if;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      ctx.alt_state_known := False;
      ctx.alt_held_keys   := [others => 0];
  end seed_alt_tracking;

  procedure reload_xkb_keymap_state (ctx : Context_Access)
  is
    new_map   : System.Address := System.NULL_ADDRESS;
    new_state : System.Address := System.NULL_ADDRESS;
  begin
    if ctx.xkb_ctx = System.NULL_ADDRESS or else ctx.xkb_device_id = -1 then
      invalidate_xkb_logical_state (ctx);
      return;
    end if;

    new_map := xkb_x11_keymap_new_from_device
      (ctx.xkb_ctx, ctx.conn, ctx.xkb_device_id, 0);
    if new_map = System.NULL_ADDRESS then
      invalidate_xkb_logical_state (ctx);
      return;
    end if;

    new_state := xkb_x11_state_new_from_device
      (new_map, ctx.conn, ctx.xkb_device_id);
    if new_state = System.NULL_ADDRESS then
      xkb_keymap_unref (new_map);
      invalidate_xkb_logical_state (ctx);
      return;
    end if;

    if ctx.xkb_st /= System.NULL_ADDRESS then
      xkb_state_unref (ctx.xkb_st);
    end if;
    if ctx.xkb_map /= System.NULL_ADDRESS then
      xkb_keymap_unref (ctx.xkb_map);
    end if;

    ctx.xkb_map := new_map;
    ctx.xkb_st  := new_state;
    refresh_xkb_group_state (ctx);
    seed_alt_tracking (ctx);
  end reload_xkb_keymap_state;

  function get_screen
    (conn       : XCB_API.Connection;
     screen_num : Interfaces.C.int) return XCB_API.Screen_Access
  is
    setup : XCB_API.Setup_Access;
    iter  : XCB_API.Screen_Iterator_T;
  begin
    if conn = XCB_API.NULL_CONNECTION or else screen_num < 0 then
      return null;
    end if;

    setup := XCB_API.xcb_get_setup (conn);
    if setup = null then
      return null;
    end if;

    iter  := XCB_API.xcb_setup_roots_iterator (setup);
    for index in 1 .. Integer(screen_num) loop
      if iter.remaining <= 0 then
        return null;
      end if;

      XCB_API.xcb_screen_next (iter);
    end loop;

    if iter.remaining <= 0 or else iter.data = null then
      return null;
    end if;

    return iter.data;
  end get_screen;

  XSETTINGS_BYTE_ORDER_LSB : constant Interfaces.Unsigned_8 := 0;
  XSETTINGS_BYTE_ORDER_MSB : constant Interfaces.Unsigned_8 := 1;
  XSETTINGS_TYPE_INTEGER   : constant Interfaces.Unsigned_8 := 0;
  XSETTINGS_TYPE_STRING    : constant Interfaces.Unsigned_8 := 1;
  XSETTINGS_TYPE_COLOR     : constant Interfaces.Unsigned_8 := 2;
  XSETTINGS_MAX_PROPERTY_BYTES : constant Natural := 64 * 1024;
  XFT_DPI_SCALE_DENOMINATOR : constant Interfaces.Integer_64 :=
    96 * 1024;
  SCALE_TRANSITION_SURFACE_BUDGET : constant Positive := 8;
  SCALE_TRANSITION_SLOT_BUDGET    : constant Positive := 64;
  SCALE_TRANSITION_MAX_RETRY_ROUNDS : constant Natural := 2;

  type XSettings_Reader is record
    data       : System.Address := System.NULL_ADDRESS;
    length     : Natural := 0;
    offset     : Natural := 0;
    byte_order : Interfaces.Unsigned_8 := XSETTINGS_BYTE_ORDER_LSB;
  end record;

  package Storage_Element_Conversions is new
    System.Address_To_Access_Conversions
      (System.Storage_Elements.Storage_Element);

  function xsettings_can_read
    (reader : XSettings_Reader;
     count  : Natural) return Boolean is
  begin
    return reader.offset <= reader.length and then
      count <= reader.length - reader.offset;
  end xsettings_can_read;

  function xsettings_byte_at
    (reader : XSettings_Reader;
     index  : Natural) return Interfaces.Unsigned_8
  is
    address : constant System.Address :=
      System.Storage_Elements."+"
        (reader.data,
         System.Storage_Elements.Storage_Offset (index));
  begin
    return Interfaces.Unsigned_8
      (Storage_Element_Conversions.to_pointer (address).all);
  end xsettings_byte_at;

  function xsettings_read_u8
    (reader : in out XSettings_Reader;
     value  : out Interfaces.Unsigned_8) return Boolean is
  begin
    value := 0;
    if not xsettings_can_read (reader, 1) then
      return False;
    end if;

    value         := xsettings_byte_at (reader, reader.offset);
    reader.offset := reader.offset + 1;
    return True;
  end xsettings_read_u8;

  function xsettings_read_u16
    (reader : in out XSettings_Reader;
     value  : out Interfaces.Unsigned_16) return Boolean
  is
    first  : Interfaces.Unsigned_8;
    second : Interfaces.Unsigned_8;
  begin
    value := 0;
    if not xsettings_read_u8 (reader, first) or else
       not xsettings_read_u8 (reader, second)
    then
      return False;
    end if;

    if reader.byte_order = XSETTINGS_BYTE_ORDER_LSB then
      value := Interfaces.Unsigned_16(first) +
        Interfaces.Unsigned_16(second) * 16#100#;
    else
      value := Interfaces.Unsigned_16(second) +
        Interfaces.Unsigned_16(first) * 16#100#;
    end if;
    return True;
  end xsettings_read_u16;

  function xsettings_read_u32
    (reader : in out XSettings_Reader;
     value  : out Interfaces.Unsigned_32) return Boolean
  is
    octet_0 : Interfaces.Unsigned_8;
    octet_1 : Interfaces.Unsigned_8;
    octet_2 : Interfaces.Unsigned_8;
    octet_3 : Interfaces.Unsigned_8;
  begin
    value := 0;
    if not xsettings_read_u8 (reader, octet_0) or else
       not xsettings_read_u8 (reader, octet_1) or else
       not xsettings_read_u8 (reader, octet_2) or else
       not xsettings_read_u8 (reader, octet_3)
    then
      return False;
    end if;

    if reader.byte_order = XSETTINGS_BYTE_ORDER_LSB then
      value := Interfaces.Unsigned_32(octet_0) +
        Interfaces.Unsigned_32(octet_1) * 16#100# +
        Interfaces.Unsigned_32(octet_2) * 16#1_0000# +
        Interfaces.Unsigned_32(octet_3) * 16#100_0000#;
    else
      value := Interfaces.Unsigned_32(octet_3) +
        Interfaces.Unsigned_32(octet_2) * 16#100# +
        Interfaces.Unsigned_32(octet_1) * 16#1_0000# +
        Interfaces.Unsigned_32(octet_0) * 16#100_0000#;
    end if;
    return True;
  end xsettings_read_u32;

  function to_signed_32 is new Ada.Unchecked_Conversion
    (Source => Interfaces.Unsigned_32,
     Target => Interfaces.Integer_32);

  function xsettings_read_i32
    (reader : in out XSettings_Reader;
     value  : out Interfaces.Integer_32) return Boolean
  is
    raw : Interfaces.Unsigned_32;
  begin
    value := 0;
    if not xsettings_read_u32 (reader, raw) then
      return False;
    end if;

    value := to_signed_32 (raw);
    return True;
  end xsettings_read_i32;

  function xsettings_skip
    (reader : in out XSettings_Reader;
     count  : Natural) return Boolean is
  begin
    if not xsettings_can_read (reader, count) then
      return False;
    end if;

    reader.offset := reader.offset + count;
    return True;
  end xsettings_skip;

  function xsettings_padded_length (length : Natural) return Natural is
  begin
    return ((length + 3) / 4) * 4;
  end xsettings_padded_length;

  function xsettings_name_matches
    (reader      : XSettings_Reader;
     name_offset : Natural;
     name_length : Natural;
     expected    : String) return Boolean is
  begin
    if name_length /= expected'length then
      return False;
    end if;

    for index in expected'range loop
      if xsettings_byte_at
           (reader,
            name_offset + Natural(index - expected'first)) /=
         Interfaces.Unsigned_8(Character'pos (expected (index)))
      then
        return False;
      end if;
    end loop;

    return True;
  end xsettings_name_matches;

  function greatest_common_divisor
    (left  : Interfaces.Integer_64;
     right : Interfaces.Integer_64) return Interfaces.Integer_64
  is
    a    : Interfaces.Integer_64 := left;
    b    : Interfaces.Integer_64 := right;
    rest : Interfaces.Integer_64;
  begin
    while b /= 0 loop
      rest := a rem b;
      a    := b;
      b    := rest;
    end loop;

    return a;
  end greatest_common_divisor;

  function xft_dpi_scale (value : Interfaces.Integer_32)
  return Guiyom.Rational_Scale
  is
    numerator : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(value);
    divisor : constant Interfaces.Integer_64 :=
      greatest_common_divisor (numerator, XFT_DPI_SCALE_DENOMINATOR);
    result : constant Guiyom.Rational_Scale :=
      (numerator => numerator / divisor,
       denominator =>
         Guiyom.Positive_64(XFT_DPI_SCALE_DENOMINATOR / divisor));
  begin
    Guiyom.validate (result);
    return result;
  end xft_dpi_scale;

  type XSettings_Scale_Snapshot is record
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    display_source : Initial_Display_Scale_Source_Kind :=
      Initial_Display_Scale_Default_Fallback;
    font_source : Initial_Font_Scale_Source_Kind :=
      Initial_Font_Scale_Default_Fallback;
  end record;

  function parse_xsettings_scales
    (data     : System.Address;
     length   : Natural;
     snapshot : out XSettings_Scale_Snapshot) return Boolean
  is
    reader : XSettings_Reader :=
      (data   => data,
       length => length,
       others => <>);
    byte_order          : Interfaces.Unsigned_8;
    setting_type        : Interfaces.Unsigned_8;
    name_length_raw     : Interfaces.Unsigned_16;
    setting_count       : Interfaces.Unsigned_32;
    string_length       : Interfaces.Unsigned_32;
    integer_value       : Interfaces.Integer_32;
    name_offset         : Natural;
    name_length         : Natural;
    padded_length       : Natural;
    is_gdk_scale        : Boolean;
    is_gdk_unscaled_dpi : Boolean;
    is_xft_dpi          : Boolean;
    gdk_scale_valid        : Boolean := False;
    gdk_unscaled_dpi_valid : Boolean := False;
    xft_dpi_valid          : Boolean := False;
    gdk_scale_value        : Interfaces.Integer_32 := 0;
    gdk_unscaled_dpi_value : Interfaces.Integer_32 := 0;
    xft_dpi_value          : Interfaces.Integer_32 := 0;
  begin
    snapshot := (others => <>);

    if data = System.NULL_ADDRESS or else
       length < 12 or else
       length > XSETTINGS_MAX_PROPERTY_BYTES or else
       not xsettings_read_u8 (reader, byte_order)
    then
      return False;
    end if;

    if byte_order /= XSETTINGS_BYTE_ORDER_LSB and then
       byte_order /= XSETTINGS_BYTE_ORDER_MSB
    then
      return False;
    end if;
    reader.byte_order := byte_order;

    if not xsettings_skip (reader, 3) or else
       not xsettings_skip (reader, 4) or else
       not xsettings_read_u32 (reader, setting_count)
    then
      return False;
    end if;

    if setting_count >
       Interfaces.Unsigned_32((reader.length - reader.offset) / 12)
    then
      return False;
    end if;

    while setting_count /= 0 loop
      if not xsettings_read_u8 (reader, setting_type) or else
         not xsettings_skip (reader, 1) or else
         not xsettings_read_u16 (reader, name_length_raw)
      then
        return False;
      end if;

      name_length := Natural(name_length_raw);
      if name_length = 0 then
        return False;
      end if;

      name_offset   := reader.offset;
      padded_length := xsettings_padded_length (name_length);
      if not xsettings_can_read (reader, padded_length) then
        return False;
      end if;

      is_gdk_scale := xsettings_name_matches
        (reader, name_offset, name_length, "Gdk/WindowScalingFactor");
      is_gdk_unscaled_dpi := xsettings_name_matches
        (reader, name_offset, name_length, "Gdk/UnscaledDPI");
      is_xft_dpi := xsettings_name_matches
        (reader, name_offset, name_length, "Xft/DPI");

      if is_gdk_scale then
        gdk_scale_valid := False;
      elsif is_gdk_unscaled_dpi then
        gdk_unscaled_dpi_valid := False;
      elsif is_xft_dpi then
        xft_dpi_valid := False;
      end if;

      if not xsettings_skip (reader, padded_length) or else
         not xsettings_skip (reader, 4)
      then
        return False;
      end if;

      case setting_type is
        when XSETTINGS_TYPE_INTEGER =>
          if not xsettings_read_i32 (reader, integer_value) then
            return False;
          end if;

          if is_gdk_scale then
            gdk_scale_value := integer_value;
            gdk_scale_valid := integer_value > 0;
          elsif is_gdk_unscaled_dpi then
            gdk_unscaled_dpi_value := integer_value;
            gdk_unscaled_dpi_valid := integer_value > 0;
          elsif is_xft_dpi then
            xft_dpi_value := integer_value;
            xft_dpi_valid := integer_value > 0;
          end if;

        when XSETTINGS_TYPE_STRING =>
          if not xsettings_read_u32 (reader, string_length) or else
             string_length >
               Interfaces.Unsigned_32(reader.length - reader.offset)
          then
            return False;
          end if;

          padded_length :=
            xsettings_padded_length (Natural(string_length));
          if not xsettings_skip (reader, padded_length) then
            return False;
          end if;

        when XSETTINGS_TYPE_COLOR =>
          if not xsettings_skip (reader, 8) then
            return False;
          end if;

        when others =>
          return False;
      end case;

      setting_count := setting_count - 1;
    end loop;

    if reader.offset /= reader.length then
      return False;
    end if;

    if gdk_scale_valid then
      snapshot.scales.display_scale :=
        (numerator => Interfaces.Integer_64(gdk_scale_value),
         denominator => 1);
      snapshot.display_source := Initial_Display_Scale_XSettings_Gdk;
    end if;

    if gdk_unscaled_dpi_valid then
      snapshot.scales.text_scale_factor :=
        xft_dpi_scale (gdk_unscaled_dpi_value);
      snapshot.font_source := Initial_Font_Scale_XSettings_Unscaled_DPI;
    elsif xft_dpi_valid then
      snapshot.scales.text_scale_factor := xft_dpi_scale (xft_dpi_value);
      snapshot.font_source := Initial_Font_Scale_XSettings_Xft_DPI;
    else
      snapshot.scales.text_scale_factor := Guiyom.UNIT_SCALE;
    end if;

    snapshot.scales :=
      Guiyom.Protocol.Window_Control.compose_scales
        (snapshot.scales.display_scale, snapshot.scales.text_scale_factor);
    Guiyom.validate (snapshot.scales.display_scale);
    Guiyom.validate (snapshot.scales.text_scale_factor);
    Guiyom.validate (snapshot.scales.font_scale);
    return True;
  end parse_xsettings_scales;

  procedure configure_initial_scale_from_xsettings_data
    (self   : in out Context;
     data   : System.Address;
     length : Natural;
     parsed : out Boolean)
  is
    snapshot : XSettings_Scale_Snapshot;
  begin
    parsed := parse_xsettings_scales (data, length, snapshot);

    self.pool_mutex.lock;
    begin
      if not parsed then
        self.scales := Guiyom.DEFAULT_SCALE;
        self.initial_display_scale_source :=
          Initial_Display_Scale_Default_Fallback;
        self.initial_font_scale_source := Initial_Font_Scale_Default_Fallback;
      else
        self.scales := snapshot.scales;
        self.initial_display_scale_source := snapshot.display_source;
        self.initial_font_scale_source := snapshot.font_source;
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end configure_initial_scale_from_xsettings_data;

  function surface_slot (handle : Guiyom.Window_Handle)
  return Guiyom.Display.Slot_Index
  is
    raw_slot : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#;
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE or else
       raw_slot = 0 or else
       raw_slot > Interfaces.Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
    then
      raise Program_Error with
        "Guiyom.Display.XCB: invalid Surface handle";
    end if;

    return Guiyom.Display.Slot_Index(raw_slot);
  end surface_slot;

  function sequence_has_reached
    (observed  : Interfaces.Unsigned_32;
     requested : Interfaces.Unsigned_32) return Boolean
  is
    distance : constant Interfaces.Unsigned_32 := observed - requested;
  begin
    return distance < 16#8000_0000#;
  end sequence_has_reached;

  function qualify_anchor_input
    (ctx : Context_Access; event : in out Guiyom.Events.Event) return Boolean
  is
    idx : Guiyom.Display.Slot_Index;
    state : Surface_Scale_State;
  begin
    if event.source /= Guiyom.Events.Native_Input or else
       event.kind not in Guiyom.Events.Key_Press | Guiyom.Events.Key_Release |
         Guiyom.Events.Mouse_Button_Press | Guiyom.Events.Mouse_Button_Release |
         Guiyom.Events.Mouse_Wheel | Guiyom.Events.Mouse_Motion |
         Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave
    then return True; end if;
    if event.window_id = Guiyom.NULL_WINDOW_HANDLE then return False; end if;
    idx := surface_slot (event.window_id);
    ctx.pool_mutex.lock;
    state := ctx.surface_scale_states(idx);
    ctx.pool_mutex.unlock;
    if state.handle /= event.window_id then return False; end if;
    if not state.anchor_input_gated then return True; end if;
    if state.anchor_input_revision = 0 then return False; end if;
    event.presentation_revision := state.anchor_input_revision;
    return True;
  end qualify_anchor_input;

  procedure close_anchor_input (self : in out Context; handle : Guiyom.Window_Handle)
  is
    idx : constant Guiyom.Display.Slot_Index := surface_slot (handle);
  begin
    self.pool_mutex.lock;
    if self.surface_scale_states(idx).handle = handle then
      self.surface_scale_states(idx).anchor_input_revision := 0;
      self.surface_scale_states(idx).anchor_input_pending_revision := 0;
      self.surface_scale_states(idx).anchor_input_pending := False;
    end if;
    self.pool_mutex.unlock;
  end close_anchor_input;

  procedure initialize_surface_scale_state
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     scales : Guiyom.Scale_Set)
  is
    idx : constant Guiyom.Display.Slot_Index := surface_slot (handle);
  begin
    Guiyom.validate (scales.display_scale);
    Guiyom.validate (scales.text_scale_factor);
    Guiyom.validate (scales.font_scale);
    self.pool_mutex.lock;
    begin
      self.surface_scale_states(idx) :=
        (handle        => handle,
         active_scales => scales,
         others        => <>);
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end initialize_surface_scale_state;

  procedure clear_surface_scale_state
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    idx : constant Guiyom.Display.Slot_Index := surface_slot (handle);
  begin
    self.pool_mutex.lock;
    begin
      if self.surface_scale_states(idx).handle = handle then
        self.surface_scale_states(idx) := (others => <>);
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end clear_surface_scale_state;

  function current_surface_scales
    (self   : in out Context;
     handle : Guiyom.Window_Handle) return Guiyom.Scale_Set
  is
    idx    : constant Guiyom.Display.Slot_Index := surface_slot (handle);
    result : Guiyom.Scale_Set := self.scales;
  begin
    self.pool_mutex.lock;
    begin
      if self.surface_scale_states(idx).handle = handle then
        result := self.surface_scale_states(idx).active_scales;
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    Guiyom.validate (result.display_scale);
    Guiyom.validate (result.text_scale_factor);
    Guiyom.validate (result.font_scale);
    return result;
  end current_surface_scales;

  function current_surface_scale
    (self   : in out Context;
     handle : Guiyom.Window_Handle) return Guiyom.Rational_Scale
  is
    idx    : constant Guiyom.Display.Slot_Index := surface_slot (handle);
    result : Guiyom.Rational_Scale;
  begin
    if self.capture_surface_observation_scale (handle, result) then
      Guiyom.validate (result);
      return result;
    end if;

    result := self.scales.display_scale;
    self.pool_mutex.lock;
    begin
      if self.surface_scale_states(idx).handle = handle then
        result := self.surface_scale_states(idx).active_scales.display_scale;
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    Guiyom.validate (result);
    return result;
  end current_surface_scale;

  procedure begin_surface_pending_configure
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     kind             : Pending_Configure_Kind;
     scales           : Guiyom.Scale_Set;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord)
  is
    idx : constant Guiyom.Display.Slot_Index := surface_slot (handle);
  begin
    Guiyom.validate (scales.display_scale);
    Guiyom.validate (scales.text_scale_factor);
    Guiyom.validate (scales.font_scale);
    if kind = No_Pending_Configure or else
       logical_width <= 0 or else logical_height <= 0
    then
      raise Program_Error with
        "Guiyom.Display.XCB: invalid pending native configuration";
    end if;

    self.pool_mutex.lock;
    begin
      if self.surface_scale_states(idx).handle = handle then
        if self.surface_scale_states(idx).pending_request_outstanding then
          if self.surface_scale_states(idx).pending_scales /= scales then
            raise Program_Error with
              "Guiyom.Display.XCB: overlapping configure scale epochs";
          end if;
        else
          self.surface_scale_states(idx).pending_scale_start_sequence :=
            request_sequence;
        end if;

        self.surface_scale_states(idx).pending_kind := kind;
        self.surface_scale_states(idx).pending_scales := scales;
        self.surface_scale_states(idx).pending_request_sequence :=
          request_sequence;
        self.surface_scale_states(idx).pending_request_outstanding := True;
        self.surface_scale_states(idx).desired_logical_width :=
          logical_width;
        self.surface_scale_states(idx).desired_logical_height :=
          logical_height;
        self.surface_scale_states(idx).reconfigure_required := False;
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end begin_surface_pending_configure;

  procedure begin_surface_scale_transition
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scales           : Guiyom.Scale_Set;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord) is
  begin
    begin_surface_pending_configure
      (self,
       handle,
       Pending_Scale_Transition,
       scales,
       request_sequence,
       logical_width,
       logical_height);
  end begin_surface_scale_transition;

  procedure begin_surface_size_request
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scales           : Guiyom.Scale_Set;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord) is
  begin
    begin_surface_pending_configure
      (self,
       handle,
       Pending_Size_Control,
       scales,
       request_sequence,
       logical_width,
       logical_height);
  end begin_surface_size_request;

  function surface_configure_scales
    (self   : in out Context;
     handle : Guiyom.Window_Handle) return Guiyom.Scale_Set
  is
    idx    : constant Guiyom.Display.Slot_Index := surface_slot (handle);
    result : Guiyom.Scale_Set := current_surface_scales (self, handle);
  begin
    self.pool_mutex.lock;
    begin
      if self.surface_scale_states(idx).handle = handle and then
         self.surface_scale_states(idx).pending_request_outstanding
      then
        result := self.surface_scale_states(idx).pending_scales;
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    Guiyom.validate (result.display_scale);
    Guiyom.validate (result.text_scale_factor);
    Guiyom.validate (result.font_scale);
    return result;
  end surface_configure_scales;

  procedure schedule_scale_transition_scan (self : in out Context) is
  begin
    if not self.scale_transition_active then
      self.scale_transition_retry_round  := 0;
      self.scale_transition_retry_needed := False;
    end if;
    self.scale_transition_target    := self.scales;
    self.scale_transition_next_slot := 1;
    self.scale_transition_active    := True;
    self.send_wake_up_signal;
  end schedule_scale_transition_scan;

  procedure resolve_surface_scale_for_configure
    (self               : in out Context;
     handle             : Guiyom.Window_Handle;
     full_sequence      : Interfaces.Unsigned_32;
     scales             : out Guiyom.Scale_Set;
     record_pre_request : out Boolean;
     rescan_required    : out Boolean)
  is
    idx : constant Guiyom.Display.Slot_Index := surface_slot (handle);
  begin
    scales             := current_surface_scales (self, handle);
    record_pre_request := False;
    rescan_required    := False;

    self.pool_mutex.lock;
    begin
      if self.surface_scale_states(idx).handle = handle and then
         self.surface_scale_states(idx).pending_kind /=
           No_Pending_Configure
      then
        if not self.surface_scale_states(idx).pending_request_outstanding then
          if self.surface_scale_states(idx).pending_kind =
               Pending_Scale_Transition
          then
            record_pre_request := True;
          end if;
        elsif not sequence_has_reached
          (full_sequence,
           self.surface_scale_states(idx).pending_scale_start_sequence)
        then
          if self.surface_scale_states(idx).pending_kind =
               Pending_Scale_Transition
          then
            record_pre_request := True;
          end if;
        else
          scales := self.surface_scale_states(idx).pending_scales;

          if sequence_has_reached
            (full_sequence,
             self.surface_scale_states(idx).pending_request_sequence)
          then
            self.surface_scale_states(idx).pending_request_outstanding :=
              False;
            self.surface_scale_states(idx).pending_scale_start_sequence := 0;
            self.surface_scale_states(idx).pending_request_sequence := 0;
            self.surface_scale_states(idx).active_scales := scales;

            if self.surface_scale_states(idx).pending_kind =
                 Pending_Scale_Transition and then
               self.surface_scale_states(idx).reconfigure_required
            then
              rescan_required := True;
            else
              self.surface_scale_states(idx).pending_kind :=
                No_Pending_Configure;
              self.surface_scale_states(idx).desired_logical_width := 0;
              self.surface_scale_states(idx).desired_logical_height := 0;
              self.surface_scale_states(idx).reconfigure_required := False;
            end if;
          end if;
        end if;
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end resolve_surface_scale_for_configure;

  procedure record_pre_request_logical_size
    (self           : in out Context;
     handle         : Guiyom.Window_Handle;
     logical_width  : Guiyom.Coord;
     logical_height : Guiyom.Coord)
  is
    idx     : constant Guiyom.Display.Slot_Index := surface_slot (handle);
    changed : Boolean := False;
  begin
    self.pool_mutex.lock;
    begin
      if self.surface_scale_states(idx).handle = handle and then
         self.surface_scale_states(idx).pending_kind =
           Pending_Scale_Transition
      then
        self.surface_scale_states(idx).desired_logical_width :=
          logical_width;
        self.surface_scale_states(idx).desired_logical_height :=
          logical_height;
        self.surface_scale_states(idx).reconfigure_required := True;
        changed := True;
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    if changed then
      schedule_scale_transition_scan (self);
    end if;
  end record_pre_request_logical_size;

  type XSettings_Read_Result is
    (XSettings_Snapshot_Valid,
     XSettings_Snapshot_Missing,
     XSettings_Snapshot_Failed,
     XSettings_Snapshot_Malformed);

  function try_select_xsettings_events
    (self       : Context;
     window     : Interfaces.C.unsigned;
     event_mask : Interfaces.C.unsigned) return Boolean
  is
    value  : aliased Interfaces.C.unsigned := event_mask;
    cookie : XCB_API.Void_Cookie_T;
    error  : XCB_API.Generic_Error_Access;
  begin
    cookie := XCB_API.xcb_change_window_attributes_checked
      (conn       => self.conn,
       window     => window,
       value_mask => XCB_API.XCB_CW_EVENT_MASK,
       value_list => value'address);
    error := XCB_API.xcb_request_check (self.conn, cookie);
    if error = null then
      return True;
    end if;

    XCB_API.free (error.all'address);
    return False;
  end try_select_xsettings_events;

  procedure apply_xsettings_scales
    (self     : in out Context;
     snapshot : XSettings_Scale_Snapshot;
     initial  : Boolean)
  is
    previous_scales : Guiyom.Scale_Set;
  begin
    Guiyom.validate (snapshot.scales.display_scale);
    Guiyom.validate (snapshot.scales.text_scale_factor);
    Guiyom.validate (snapshot.scales.font_scale);

    -- A synchronous usable-area observation may snapshot the current display
    -- scale from the application task. Keep the cross-thread read/write
    -- coherent without extending the mutex across native XCB work.
    self.pool_mutex.lock;
    begin
      previous_scales := self.scales;
      self.scales := snapshot.scales;
      self.initial_display_scale_source := snapshot.display_source;
      self.initial_font_scale_source    := snapshot.font_source;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    self.scale_transition_target     := snapshot.scales;
    if initial then
      self.scale_transition_active       := False;
      self.scale_transition_next_slot    := 1;
      self.scale_transition_retry_round  := 0;
      self.scale_transition_retry_needed := False;
      return;
    elsif previous_scales = snapshot.scales and then
          not self.scale_transition_retry_needed
    then
      return;
    end if;

    self.scale_transition_next_slot    := 1;
    self.scale_transition_retry_round  := 0;
    self.scale_transition_retry_needed := False;
    self.scale_transition_active       := True;
    self.send_wake_up_signal;
  end apply_xsettings_scales;

  procedure apply_xsettings_scales_from_data
    (self    : in out Context;
     data    : System.Address;
     length  : Natural;
     initial : Boolean;
     parsed  : out Boolean)
  is
    snapshot : XSettings_Scale_Snapshot;
  begin
    parsed := parse_xsettings_scales (data, length, snapshot);
    if parsed then
      apply_xsettings_scales (self, snapshot, initial);
    end if;
  end apply_xsettings_scales_from_data;

  procedure read_xsettings_scales
    (self     : Context;
     owner    : Interfaces.C.unsigned;
     snapshot : out XSettings_Scale_Snapshot;
     result   : out XSettings_Read_Result)
  is
    property_cookie : XCB_API.Get_Property_Cookie_T;
    property_reply  : System.Address := System.NULL_ADDRESS;
    error_address   : aliased System.Address := System.NULL_ADDRESS;
    value_address   : System.Address;
    value_length    : Interfaces.C.int;
    parsed          : Boolean;

    package Reply_Conversions is new
      System.Address_To_Access_Conversions
        (XCB_API.Get_Property_Reply_T);
  begin
    snapshot := (others => <>);
    result   := XSettings_Snapshot_Failed;

    property_cookie := XCB_API.xcb_get_property
      (conn        => self.conn,
       delete      => 0,
       window      => owner,
       property    => self.xsettings_settings_atom,
       data_type   => self.xsettings_settings_atom,
       long_offset => 0,
       long_length => Interfaces.C.unsigned
         (XSETTINGS_MAX_PROPERTY_BYTES / 4));
    property_reply := XCB_API.xcb_get_property_reply
      (self.conn, property_cookie, error_address'address);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
      if property_reply /= System.NULL_ADDRESS then
        XCB_API.free (property_reply);
        property_reply := System.NULL_ADDRESS;
      end if;
      return;
    elsif property_reply = System.NULL_ADDRESS then
      return;
    end if;

    declare
      reply : constant Reply_Conversions.Object_Pointer :=
        Reply_Conversions.to_pointer (property_reply);
    begin
      if reply.all.property_type = 0 then
        result := XSettings_Snapshot_Missing;
        XCB_API.free (property_reply);
        property_reply := System.NULL_ADDRESS;
        return;
      elsif reply.all.format /= 8 or else
            reply.all.property_type /= self.xsettings_settings_atom or else
            reply.all.bytes_after /= 0
      then
        result := XSettings_Snapshot_Malformed;
        XCB_API.free (property_reply);
        property_reply := System.NULL_ADDRESS;
        return;
      end if;
    end;

    value_length := XCB_API.xcb_get_property_value_length (property_reply);
    if value_length < 0 or else
       value_length > Interfaces.C.int(XSETTINGS_MAX_PROPERTY_BYTES)
    then
      result := XSettings_Snapshot_Malformed;
      XCB_API.free (property_reply);
      property_reply := System.NULL_ADDRESS;
      return;
    end if;

    value_address := XCB_API.xcb_get_property_value (property_reply);
    parsed := parse_xsettings_scales
      (value_address, Natural(value_length), snapshot);
    XCB_API.free (property_reply);
    property_reply := System.NULL_ADDRESS;

    if parsed then
      result := XSettings_Snapshot_Valid;
    else
      result := XSettings_Snapshot_Malformed;
    end if;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if property_reply /= System.NULL_ADDRESS then
        XCB_API.free (property_reply);
      end if;
      raise;
  end read_xsettings_scales;

  procedure reload_xsettings_scale
    (self    : in out Context;
     initial : Boolean)
  is
    snapshot : XSettings_Scale_Snapshot;
    fallback : constant XSettings_Scale_Snapshot := (others => <>);
    result   : XSettings_Read_Result;
  begin
    if self.xsettings_owner_window = 0 then
      apply_xsettings_scales (self, fallback, initial);
      return;
    end if;

    read_xsettings_scales
      (self, self.xsettings_owner_window, snapshot, result);
    case result is
      when XSettings_Snapshot_Valid =>
        apply_xsettings_scales (self, snapshot, initial);
        if snapshot.display_source =
             Initial_Display_Scale_Default_Fallback
        then
          Clair.Log.warning
            ("XCB Display: window scale unavailable; using default scale");
        end if;

      when XSettings_Snapshot_Missing =>
        apply_xsettings_scales (self, fallback, initial);
        Clair.Log.warning
          ("XCB Display: XSETTINGS property missing; using default scale");

      when XSettings_Snapshot_Failed =>
        if initial then
          apply_xsettings_scales (self, fallback, True);
        end if;
        Clair.Log.warning
          ("XCB Display: XSETTINGS read failed; retaining valid scale");

      when XSettings_Snapshot_Malformed =>
        if initial then
          apply_xsettings_scales (self, fallback, True);
        end if;
        Clair.Log.warning
          ("XCB Display: malformed XSETTINGS snapshot; retaining valid scale");
    end case;
  end reload_xsettings_scale;

  procedure refresh_xsettings_manager
    (self    : in out Context;
     initial : Boolean)
  is
    owner_cookie   : XCB_API.Get_Selection_Owner_Cookie_T;
    owner_reply    : XCB_API.Get_Selection_Owner_Reply_Access := null;
    error_address  : aliased System.Address := System.NULL_ADDRESS;
    owner          : Interfaces.C.unsigned := 0;
    previous_owner : constant Interfaces.C.unsigned :=
      self.xsettings_owner_window;
    server_grabbed : Boolean := False;
    query_ok       : Boolean := False;

    procedure ungrab_server is
    begin
      if server_grabbed then
        declare
          cookie : constant XCB_API.Void_Cookie_T :=
            XCB_API.xcb_ungrab_server (self.conn);
          pragma unreferenced (cookie);
        begin
          server_grabbed := False;
          if XCB_API.xcb_flush (self.conn) <= 0 then
            null;
          end if;
        end;
      end if;
    end ungrab_server;
  begin
    declare
      cookie : constant XCB_API.Void_Cookie_T :=
        XCB_API.xcb_grab_server (self.conn);
      pragma unreferenced (cookie);
    begin
      server_grabbed := True;
    end;

    owner_cookie := XCB_API.xcb_get_selection_owner
      (self.conn, self.xsettings_selection_atom);
    owner_reply := XCB_API.xcb_get_selection_owner_reply
      (self.conn, owner_cookie, error_address'address);

    if error_address = System.NULL_ADDRESS and then owner_reply /= null then
      owner    := owner_reply.owner;
      query_ok := True;
      if owner /= 0 and then
         not try_select_xsettings_events
           (self,
            owner,
            XCB_API.XCB_EVENT_MASK_STRUCTURE_NOTIFY or
            XCB_API.XCB_EVENT_MASK_PROPERTY_CHANGE)
      then
        Clair.Log.warning
          ("XCB Display: live XSETTINGS owner updates unavailable");
      end if;

      if previous_owner /= 0 and then previous_owner /= owner then
        if not try_select_xsettings_events (self, previous_owner, 0) then
          null;
        end if;
      end if;
    end if;

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
    end if;
    if owner_reply /= null then
      XCB_API.free (owner_reply.all'address);
      owner_reply := null;
    end if;
    ungrab_server;

    if not query_ok then
      if initial then
        apply_xsettings_scales
          (self, XSettings_Scale_Snapshot'(others => <>), True);
      end if;
      Clair.Log.warning ("XCB Display: XSETTINGS manager query failed");
      return;
    end if;

    self.xsettings_owner_window := owner;
    reload_xsettings_scale (self, initial);
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if owner_reply /= null then
        XCB_API.free (owner_reply.all'address);
      end if;
      ungrab_server;
      raise;
  end refresh_xsettings_manager;

  function receive_interned_atom
    (conn : XCB_API.Connection;
     cookie : XCB_API.Intern_Atom_Cookie_T;
     name : String) return Interfaces.C.unsigned
  is
    reply    : XCB_API.Intern_Atom_Reply_Access;
    err_ptr  : aliased System.Address := System.NULL_ADDRESS;
    atom_id  : Interfaces.C.unsigned;
  begin
    reply := XCB_API.xcb_intern_atom_reply (conn, cookie, err_ptr'address);

    if reply = null then
      declare
        err : XCB_API.generic_error_t;
        for err'address use err_ptr;
        pragma import (ada, err);

        msg : constant String
            := (if err_ptr /= System.NULL_ADDRESS then
                  "XCB Error (Intern_Atom): Code=" &
                  err.error_code'image &
                  ", Major=" & err.major_code'image &
                  ", Minor=" & err.minor_code'image
                else
                  "XCB IO Error: Connection lost or invalid reply");
      begin
        if err_ptr /= System.NULL_ADDRESS then
          XCB_API.free (err_ptr);
        end if;
        raise Guiyom.Display.External_Failure with
          msg & " [Atom: '" & name & "']";
      end;
    end if;

    atom_id := reply.atom;
    XCB_API.free (to_raw_address (reply));
    return atom_id;
  end receive_interned_atom;

  function intern_atom_sync
    (conn : XCB_API.Connection;
     name : String) return Interfaces.C.unsigned
  is
    cookie : constant XCB_API.Intern_Atom_Cookie_T :=
      XCB_API.xcb_intern_atom
        (conn, 0, Interfaces.C.unsigned_short(name'length),
         name(name'first)'address);
  begin
    return receive_interned_atom (conn, cookie, name);
  end intern_atom_sync;

  -----------------------------------------------------------------------------
  --  XCB Clipboard backend
  -----------------------------------------------------------------------------
  XFIXES_SELECTION_MASK : constant Interfaces.C.unsigned :=
    XCB_API.XCB_XFIXES_SELECTION_EVENT_MASK_SET_SELECTION_OWNER or
    XCB_API.XCB_XFIXES_SELECTION_EVENT_MASK_SELECTION_WINDOW_DESTROY or
    XCB_API.XCB_XFIXES_SELECTION_EVENT_MASK_SELECTION_CLIENT_CLOSE;

  XCB_CLIPBOARD_REQUEST_OVERHEAD_UNITS : constant Interfaces.Unsigned_64 := 16;

  function request_succeeded
    (self   : Context;
     cookie : XCB_API.Void_Cookie_T) return Boolean
  is
    error : constant XCB_API.Generic_Error_Access :=
      XCB_API.xcb_request_check (self.conn, cookie);
  begin
    if error = null then
      return True;
    end if;

    XCB_API.free (error.all'address);
    return False;
  end request_succeeded;

  function query_clipboard_owner
    (self    : Context;
     success : out Boolean) return Interfaces.C.unsigned
  is
    cookie        : XCB_API.Get_Selection_Owner_Cookie_T;
    reply         : XCB_API.Get_Selection_Owner_Reply_Access := null;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    owner         : Interfaces.C.unsigned := 0;
  begin
    success := False;
    if self.conn = XCB_API.NULL_CONNECTION or else self.clipboard_atom = 0 then
      return 0;
    end if;

    cookie := XCB_API.xcb_get_selection_owner (self.conn, self.clipboard_atom);
    reply := XCB_API.xcb_get_selection_owner_reply
      (self.conn, cookie, error_address'address);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
    elsif reply /= null then
      owner   := reply.owner;
      success := True;
    end if;

    if reply /= null then
      XCB_API.free (reply.all'address);
      reply := null;
    end if;
    return owner;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply /= null then
        XCB_API.free (reply.all'address);
      end if;
      raise;
  end query_clipboard_owner;

  procedure clear_clipboard_read_state (self : in out Context) is
  begin
    self.clipboard_read_pending    := False;
    self.clipboard_read_request_id := Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
    self.clipboard_read_owner      := 0;
  end clear_clipboard_read_state;

  function select_clipboard_change_events (self : in out Context)
  return Boolean
  is
    first_event : aliased Interfaces.C.unsigned_char := 0;
    result      : Interfaces.C.int;
  begin
    result := XCB_API.guiyom_xcb_xfixes_select_selection_input
      (conn        => self.conn,
       window      => self.internal_window,
       selection   => self.clipboard_atom,
       event_mask  => XFIXES_SELECTION_MASK,
       first_event => first_event'access);
    if result = 0 then
      self.clipboard_xfixes_event_base := 0;
      return False;
    end if;

    self.clipboard_xfixes_event_base := first_event;
    return True;
  end select_clipboard_change_events;

  procedure create_clipboard_requestor_window (self : in out Context) is
    cookie : XCB_API.Void_Cookie_T;
  begin
    if self.internal_window /= 0 then
      raise Program_Error with
        "XCB Clipboard: requestor window already exists";
    end if;

    self.internal_window := XCB_API.xcb_generate_id (self.conn);
    if self.internal_window = 0 then
      raise Guiyom.Display.External_Failure with
        "XCB Clipboard: failed to allocate requestor window id";
    end if;

    cookie := XCB_API.xcb_create_window_checked
      (conn         => self.conn,
       depth        => 0,
       wid          => self.internal_window,
       parent       => self.root_window,
       x            => 0,
       y            => 0,
       width        => 1,
       height       => 1,
       border_width => 0,
       class_type   => XCB_API.XCB_WINDOW_CLASS_INPUT_ONLY,
       visual       => 0,
       value_mask   => 0,
       value_list   => System.NULL_ADDRESS);
    if not request_succeeded (self, cookie) then
      self.internal_window := 0;
      raise Guiyom.Display.External_Failure with
        "XCB Clipboard: failed to create requestor window";
    end if;
  end create_clipboard_requestor_window;

  procedure reset_clipboard_requestor_window (self : in out Context) is
    old_window : constant Interfaces.C.unsigned := self.internal_window;
  begin
    if old_window /= 0 then
      ignore_void_cookie (XCB_API.xcb_destroy_window (self.conn, old_window));
      self.internal_window := 0;
    end if;

    create_clipboard_requestor_window (self);
    if self.clipboard_xfixes_supported and then
       not select_clipboard_change_events (self)
    then
      self.clipboard_xfixes_supported := False;
      Clair.Log.warning
        ("XCB Clipboard: XFixes observation lost after requestor reset");
    end if;

    if XCB_API.xcb_flush (self.conn) <= 0 then
      Clair.Log.warning ("XCB Clipboard: requestor reset flush failed");
    end if;
  end reset_clipboard_requestor_window;

  procedure initialize_clipboard (self : in out Context) is
    request_units : Interfaces.Unsigned_64;
    safe_bytes    : Interfaces.Unsigned_64 := 0;
  begin
    self.clipboard_atom          := intern_atom_sync (self.conn, "CLIPBOARD");
    self.clipboard_utf8_atom     := intern_atom_sync (self.conn, "UTF8_STRING");
    self.clipboard_targets_atom  := intern_atom_sync (self.conn, "TARGETS");
    self.clipboard_incr_atom     := intern_atom_sync (self.conn, "INCR");
    self.clipboard_property_atom :=
      intern_atom_sync (self.conn, "_GUIYOM_CLIPBOARD");

    create_clipboard_requestor_window (self);

    request_units := Interfaces.Unsigned_64
      (XCB_API.xcb_get_maximum_request_length (self.conn));
    if request_units > XCB_CLIPBOARD_REQUEST_OVERHEAD_UNITS then
      safe_bytes :=
        (request_units - XCB_CLIPBOARD_REQUEST_OVERHEAD_UNITS) * 4;
    end if;
    if safe_bytes > Interfaces.Unsigned_64
         (Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES)
    then
      safe_bytes := Interfaces.Unsigned_64
        (Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES);
    end if;
    self.clipboard_max_text_bytes := Natural(safe_bytes);

    self.clipboard_xfixes_supported := select_clipboard_change_events (self);
    if not self.clipboard_xfixes_supported then
      Clair.Log.warning
        ("XCB Clipboard: XFixes selection observation unavailable; " &
         "asynchronous external text reads are disabled");
    end if;

    if XCB_API.xcb_flush (self.conn) <= 0 then
      raise Guiyom.Display.External_Failure with
        "XCB Clipboard: initialization flush failed";
    end if;
  end initialize_clipboard;

  procedure finalize_clipboard (self : in out Context) is
  begin
    clear_clipboard_read_state (self);
    if self.conn /= XCB_API.NULL_CONNECTION and then self.internal_window /= 0 then
      ignore_void_cookie
        (XCB_API.xcb_destroy_window (self.conn, self.internal_window));
      if XCB_API.xcb_flush (self.conn) <= 0 then
        null;
      end if;
    end if;

    self.internal_window                := 0;
    self.clipboard_atom                 := 0;
    self.clipboard_utf8_atom            := 0;
    self.clipboard_targets_atom         := 0;
    self.clipboard_incr_atom            := 0;
    self.clipboard_property_atom        := 0;
    self.clipboard_xfixes_supported     := False;
    self.clipboard_xfixes_event_base    := 0;
    self.clipboard_max_text_bytes       := 0;
  end finalize_clipboard;

  procedure send_selection_notify
    (self             : in out Context;
     request          : XCB_API.Selection_Request_Event_T;
     result_property  : Interfaces.C.unsigned)
  is
    notification : aliased XCB_API.Selection_Notify_Event_T :=
      (response_type => XCB_API.XCB_SELECTION_NOTIFY,
       pad0          => 0,
       sequence      => 0,
       time          => request.time,
       requestor     => request.requestor,
       selection     => request.selection,
       target        => request.target,
       property      => result_property);
    cookie : XCB_API.Void_Cookie_T;
  begin
    cookie := XCB_API.xcb_send_event_checked
      (conn        => self.conn,
       propagate   => 0,
       destination => request.requestor,
       event_mask  => 0,
       event       => notification'address);
    if not request_succeeded (self, cookie) then
      return;
    end if;
    if XCB_API.xcb_flush (self.conn) <= 0 then
      null;
    end if;
  end send_selection_notify;

  procedure handle_clipboard_selection_request
    (self    : in out Context;
     evt_ptr : System.Address)
  is
    request : XCB_API.Selection_Request_Event_T;
    for request'address use evt_ptr;
    pragma import (ada, request);

    result_property : Interfaces.C.unsigned := XCB_API.XCB_ATOM_NONE;
    property_atom   : Interfaces.C.unsigned;
    cookie          : XCB_API.Void_Cookie_T;
    type Atom_List is array (Positive range <>) of aliased Interfaces.C.unsigned
      with convention => c;
    targets : aliased Atom_List :=
      [self.clipboard_targets_atom, self.clipboard_utf8_atom];
  begin
    if request.owner /= self.internal_window or else
       request.selection /= self.clipboard_atom
    then
      send_selection_notify (self, request, XCB_API.XCB_ATOM_NONE);
      return;
    end if;

    property_atom :=
      (if request.property = XCB_API.XCB_ATOM_NONE then request.target
       else request.property);

    if request.target = self.clipboard_targets_atom then
      cookie := XCB_API.xcb_change_property_checked
        (conn      => self.conn,
         mode      => XCB_API.XCB_PROP_MODE_REPLACE,
         window    => request.requestor,
         property  => property_atom,
         data_type => XCB_API.XCB_ATOM_ATOM,
         format    => 32,
         data_len  => Interfaces.C.unsigned(targets'length),
         data      => targets'address);
      if request_succeeded (self, cookie) then
        result_property := property_atom;
      end if;
    elsif request.target = self.clipboard_utf8_atom and then
          self.clipboard_owned_text /= null and then
          self.clipboard_owned_text.all'length <= self.clipboard_max_text_bytes
    then
      declare
        text_address : constant System.Address :=
          (if self.clipboard_owned_text.all'length = 0 then System.NULL_ADDRESS
           else self.clipboard_owned_text.all
             (self.clipboard_owned_text.all'first)'address);
      begin
        cookie := XCB_API.xcb_change_property_checked
          (conn      => self.conn,
           mode      => XCB_API.XCB_PROP_MODE_REPLACE,
           window    => request.requestor,
           property  => property_atom,
           data_type => self.clipboard_utf8_atom,
           format    => 8,
           data_len  => Interfaces.C.unsigned
             (self.clipboard_owned_text.all'length),
           data      => text_address);
        if request_succeeded (self, cookie) then
          result_property := property_atom;
        end if;
      end;
    end if;

    send_selection_notify (self, request, result_property);
  end handle_clipboard_selection_request;

  procedure complete_clipboard_read_failure
    (self   : in out Context;
     result : Guiyom.Protocol.Clipboard.Completion_Result;
     reset_requestor : Boolean := False)
  is
    request_id : constant Guiyom.Protocol.Clipboard.Request_Id :=
      self.clipboard_read_request_id;
  begin
    if not self.clipboard_read_pending then
      return;
    end if;

    clear_clipboard_read_state (self);
    Guiyom.Display.Clipboard.publish_failure (self, request_id, result);
    if reset_requestor then
      reset_clipboard_requestor_window (self);
    end if;
  end complete_clipboard_read_failure;

  procedure handle_clipboard_selection_notify
    (self    : in out Context;
     evt_ptr : System.Address)
  is
    event : XCB_API.Selection_Notify_Event_T;
    for event'address use evt_ptr;
    pragma import (ada, event);

    cookie        : XCB_API.Get_Property_Cookie_T;
    reply_address : System.Address := System.NULL_ADDRESS;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    value_address : System.Address;
    value_length  : Interfaces.C.int;
    request_id    : Guiyom.Protocol.Clipboard.Request_Id;
    package Reply_Conversions is new System.Address_To_Access_Conversions
      (XCB_API.Get_Property_Reply_T);
  begin
    if not self.clipboard_read_pending or else
       event.requestor /= self.internal_window or else
       event.selection /= self.clipboard_atom or else
       event.target /= self.clipboard_utf8_atom
    then
      return;
    end if;

    if event.property = XCB_API.XCB_ATOM_NONE then
      request_id := self.clipboard_read_request_id;
      clear_clipboard_read_state (self);
      Guiyom.Display.Clipboard.publish_no_text (self, request_id);
      return;
    elsif event.property /= self.clipboard_property_atom then
      complete_clipboard_read_failure
        (self, Guiyom.Protocol.Clipboard.Completion_External_Failure,
         reset_requestor => True);
      return;
    end if;

    cookie := XCB_API.xcb_get_property
      (conn        => self.conn,
       delete      => 0,
       window      => self.internal_window,
       property    => self.clipboard_property_atom,
       data_type   => XCB_API.XCB_ATOM_NONE,
       long_offset => 0,
       long_length => Interfaces.C.unsigned
         ((Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES + 3) / 4));
    reply_address := XCB_API.xcb_get_property_reply
      (self.conn, cookie, error_address'address);

    if error_address /= System.NULL_ADDRESS or else
       reply_address = System.NULL_ADDRESS
    then
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
        error_address := System.NULL_ADDRESS;
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
        reply_address := System.NULL_ADDRESS;
      end if;
      complete_clipboard_read_failure
        (self, Guiyom.Protocol.Clipboard.Completion_External_Failure,
         reset_requestor => True);
      return;
    end if;

    declare
      reply : constant Reply_Conversions.Object_Pointer :=
        Reply_Conversions.to_pointer (reply_address);
    begin
      if reply.all.property_type = self.clipboard_incr_atom then
        XCB_API.free (reply_address);
        reply_address := System.NULL_ADDRESS;
        complete_clipboard_read_failure
          (self, Guiyom.Protocol.Clipboard.Completion_Resource_Limit,
           reset_requestor => True);
        return;
      elsif reply.all.property_type /= self.clipboard_utf8_atom or else
            reply.all.format /= 8
      then
        XCB_API.free (reply_address);
        reply_address := System.NULL_ADDRESS;
        complete_clipboard_read_failure
          (self, Guiyom.Protocol.Clipboard.Completion_External_Failure,
           reset_requestor => True);
        return;
      elsif reply.all.bytes_after /= 0 then
        XCB_API.free (reply_address);
        reply_address := System.NULL_ADDRESS;
        complete_clipboard_read_failure
          (self, Guiyom.Protocol.Clipboard.Completion_Resource_Limit,
           reset_requestor => True);
        return;
      end if;
    end;

    value_length := XCB_API.xcb_get_property_value_length (reply_address);
    if value_length < 0 or else
       value_length > Interfaces.C.int(Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES)
    then
      XCB_API.free (reply_address);
      reply_address := System.NULL_ADDRESS;
      complete_clipboard_read_failure
        (self, Guiyom.Protocol.Clipboard.Completion_Resource_Limit,
         reset_requestor => True);
      return;
    end if;

    request_id := self.clipboard_read_request_id;
    clear_clipboard_read_state (self);
    if value_length = 0 then
      Guiyom.Display.Clipboard.publish_text (self, request_id, "");
    else
      value_address := XCB_API.xcb_get_property_value (reply_address);
      if value_address = System.NULL_ADDRESS then
        XCB_API.free (reply_address);
        reply_address := System.NULL_ADDRESS;
        Guiyom.Display.Clipboard.publish_failure
          (self, request_id,
           Guiyom.Protocol.Clipboard.Completion_External_Failure);
        reset_clipboard_requestor_window (self);
        return;
      end if;

      declare
        subtype Raw_Text is String (1 .. Natural(value_length));
        text : Raw_Text;
        for text'address use value_address;
        pragma import (ada, text);
      begin
        Guiyom.Display.Clipboard.publish_text (self, request_id, text);
      end;
    end if;

    XCB_API.free (reply_address);
    reply_address := System.NULL_ADDRESS;
    ignore_void_cookie
      (XCB_API.xcb_delete_property
         (self.conn, self.internal_window, self.clipboard_property_atom));
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      raise;
  end handle_clipboard_selection_notify;

  procedure handle_clipboard_xfixes_notify
    (self    : in out Context;
     evt_ptr : System.Address)
  is
    event : XCB_API.XFixes_Selection_Notify_Event_T;
    for event'address use evt_ptr;
    pragma import (ada, event);
    abort_read : constant Boolean :=
      self.clipboard_read_pending and then
      event.owner /= self.clipboard_read_owner;
  begin
    if event.window /= self.internal_window or else
       event.selection /= self.clipboard_atom
    then
      return;
    end if;

    Guiyom.Display.Clipboard.publish_changed (self);
    if abort_read then
      complete_clipboard_read_failure
        (self, Guiyom.Protocol.Clipboard.Completion_External_Failure,
         reset_requestor => True);
    end if;
  end handle_clipboard_xfixes_notify;

  overriding function capabilities (self : Context)
  return Guiyom.Protocol.Clipboard.Capabilities is
  begin
    return
      (text_read            => self.clipboard_xfixes_supported,
       text_write           => self.internal_window /= 0 and then
                               self.clipboard_max_text_bytes > 0,
       clear                => self.internal_window /= 0,
       change_notifications => self.clipboard_xfixes_supported,
       max_text_bytes       => self.clipboard_max_text_bytes);
  end capabilities;

  overriding procedure set_text
    (self : in out Context;
     text : String)
  is
    cookie  : XCB_API.Void_Cookie_T;
    owner   : Interfaces.C.unsigned;
    success : Boolean;
  begin
    if self.internal_window = 0 or else
       text'length > self.clipboard_max_text_bytes
    then
      raise Constraint_Error with
        "XCB Clipboard: text exceeds direct native selection bound";
    end if;

    cookie := XCB_API.xcb_set_selection_owner_checked
      (conn      => self.conn,
       owner     => self.internal_window,
       selection => self.clipboard_atom,
       time      => XCB_API.XCB_TIME_CURRENT_TIME);
    if not request_succeeded (self, cookie) then
      raise Program_Error with "XCB Clipboard: failed to acquire ownership";
    end if;

    owner := query_clipboard_owner (self, success);
    if not success or else owner /= self.internal_window then
      raise Program_Error with "XCB Clipboard: ownership acquisition rejected";
    end if;
  end set_text;

  overriding procedure clear (self : in out Context) is
    owner          : Interfaces.C.unsigned;
    success        : Boolean;
    cookie         : XCB_API.Void_Cookie_T;
    server_grabbed : Boolean := False;

    procedure ungrab_server is
    begin
      if server_grabbed then
        ignore_void_cookie (XCB_API.xcb_ungrab_server (self.conn));
        server_grabbed := False;
        if XCB_API.xcb_flush (self.conn) <= 0 then
          null;
        end if;
      end if;
    end ungrab_server;
  begin
    -- The owner query and conditional release are one X-server transaction.
    -- Without the server grab another client could acquire CLIPBOARD after the
    -- query and before SetSelectionOwner(None), allowing Guiyom to clear a
    -- clipboard it no longer owns. The grab is bounded to one reply and at
    -- most one checked owner change.
    ignore_void_cookie (XCB_API.xcb_grab_server (self.conn));
    server_grabbed := True;

    owner := query_clipboard_owner (self, success);
    if not success then
      ungrab_server;
      raise Program_Error with "XCB Clipboard: owner query failed during clear";
    end if;
    if owner = self.internal_window then
      cookie := XCB_API.xcb_set_selection_owner_checked
        (conn      => self.conn,
         owner     => XCB_API.XCB_ATOM_NONE,
         selection => self.clipboard_atom,
         time      => XCB_API.XCB_TIME_CURRENT_TIME);
      if not request_succeeded (self, cookie) then
        ungrab_server;
        raise Program_Error with "XCB Clipboard: failed to release ownership";
      end if;
    end if;

    ungrab_server;
  exception
    when others =>
      ungrab_server;
      raise;
  end clear;

  overriding procedure request_text
    (self       : in out Context;
     request_id : Guiyom.Protocol.Clipboard.Request_Id)
  is
    owner   : Interfaces.C.unsigned;
    success : Boolean;
  begin
    if request_id = Guiyom.Protocol.Clipboard.NO_REQUEST_ID then
      raise Program_Error with "XCB Clipboard: invalid read request id";
    elsif self.clipboard_read_pending then
      raise Program_Error with "XCB Clipboard: overlapping native read";
    end if;

    owner := query_clipboard_owner (self, success);
    if not success then
      Guiyom.Display.Clipboard.publish_failure
        (self, request_id,
         Guiyom.Protocol.Clipboard.Completion_External_Failure);
      return;
    elsif owner = XCB_API.XCB_ATOM_NONE then
      Guiyom.Display.Clipboard.publish_no_text (self, request_id);
      return;
    elsif owner = self.internal_window then
      if self.clipboard_owned_text = null then
        Guiyom.Display.Clipboard.publish_no_text (self, request_id);
      else
        Guiyom.Display.Clipboard.publish_text
          (self, request_id, self.clipboard_owned_text.all);
      end if;
      return;
    elsif not self.clipboard_xfixes_supported then
      Guiyom.Display.Clipboard.publish_failure
        (self, request_id, Guiyom.Protocol.Clipboard.Completion_Unsupported);
      return;
    end if;

    ignore_void_cookie
      (XCB_API.xcb_delete_property
         (self.conn, self.internal_window, self.clipboard_property_atom));
    self.clipboard_read_pending    := True;
    self.clipboard_read_request_id := request_id;
    self.clipboard_read_owner      := owner;
    ignore_void_cookie
      (XCB_API.xcb_convert_selection
         (conn      => self.conn,
          requestor => self.internal_window,
          selection => self.clipboard_atom,
          target    => self.clipboard_utf8_atom,
          property  => self.clipboard_property_atom,
          time      => XCB_API.XCB_TIME_CURRENT_TIME));
    if XCB_API.xcb_flush (self.conn) <= 0 then
      complete_clipboard_read_failure
        (self, Guiyom.Protocol.Clipboard.Completion_External_Failure,
         reset_requestor => True);
    end if;
  end request_text;

  overriding function request_processing (self : in out Context)
  return Clair.Status.Code is
  begin
    if self.channels = null or else self.channels.control_consumer = null then
      return Clair.Status.INVALID_STATE;
    end if;

    return Guiyom.Display_Commands.Channel.signal_checked
      (self.channels.control_consumer.all);
  end request_processing;

  -----------------------------------------------------------------------------
  --  Callbacks Implementation
  -----------------------------------------------------------------------------
  procedure process_discrete_event
     (ctx      : Context_Access;
      ev_data  : Guiyom.Events.Event;
      success  : out Boolean) is
    qualified : Guiyom.Events.Event := ev_data;
  begin
    if not qualify_anchor_input (ctx, qualified) then
      success := False;
      return;
    end if;
    Guiyom.Protocol.Event_Staging.process_discrete_event
      (self    => ctx.staged_events,
       queue   => ctx.channels.event_queue.all,
       event   => qualified,
       success => success);
    -- Test-only direct FIFO admission receipt, not raw decoding or staging.
    -- Deferred flushes are deliberately not counted by this narrow diagnostic.
    if ctx.ordinary_menu_enabled_for_test and then success and then
       qualified.source = Guiyom.Events.Native_Input and then
       qualified.kind = Guiyom.Events.Key_Release and then
       ctx.direct_key_release_enqueue_count_for_test < Natural'Last
    then
      ctx.direct_key_release_enqueue_count_for_test :=
        ctx.direct_key_release_enqueue_count_for_test + 1;
    end if;
    ctx.native_event_ingress_blocked :=
      Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
        (ctx.staged_events);
    ctx.native_event_delivery_pending :=
      Guiyom.Protocol.Event_Staging.delivery_pending (ctx.staged_events);
  end process_discrete_event;

  procedure publish_terminal_failure
    (ctx  : Context_Access;
     code : Integer)
  is
    is_new : Boolean;
    status : Clair.Status.Code;
  begin
    Guiyom.Display.record_terminal_failure
      (Guiyom.Display.Context'class(ctx.all), code, is_new);
    if not is_new then
      return;
    end if;

    status := Guiyom.Events.Queue.signal (ctx.channels.event_queue.all);
    if status /= Clair.Status.OK then
      Clair.Log.error
        ("XCB Display: terminal failure notification signal failed");
    end if;
  end publish_terminal_failure;

  procedure process_control_queue (ctx : Context_Access)
  is
    cmd              : Guiyom.Display_Commands.Command_Access;
    found            : Boolean;
    execution_failed : Boolean;
    execution_error  : Ada.Exceptions.Exception_Occurrence;
  begin
    loop
      Guiyom.Display_Commands.Channel.get
        (ctx.channels.control_consumer.all, cmd, found);
      exit when not found;
      if cmd /= null then
        if not ctx.shutdown_requested and then
           ctx.conn /= XCB_API.NULL_CONNECTION
        then
          Guiyom.Display.Command_Execution.execute_and_release
            (cmd, ctx.all, execution_failed, execution_error);
          if execution_failed then
            Clair.Log.error
              ("XCB Display: command execution failed - " &
               Ada.Exceptions.exception_information (execution_error));
            publish_terminal_failure (ctx, 1);
          end if;
        else
          Guiyom.Display_Commands.release (cmd);
        end if;
      end if;
    end loop;
  end process_control_queue;

  procedure flush_staged_xcb_events
    (ctx             : Context_Access;
     clear_on_failed : Boolean) is
  begin
    Guiyom.Protocol.Event_Staging.flush
      (self            => ctx.staged_events,
       queue           => ctx.channels.event_queue.all,
       clear_on_failed => clear_on_failed);
    ctx.native_event_delivery_pending :=
      Guiyom.Protocol.Event_Staging.delivery_pending (ctx.staged_events);
  end flush_staged_xcb_events;

  function xcb_event_code (evt_ptr : System.Address)
  return Interfaces.C.unsigned_char
  is
    ev : XCB_API.Generic_Event_T;
    for ev'address use evt_ptr;
    pragma import (ada, ev);
  begin
    return ev.response_type and 16#7F#;
  end xcb_event_code;

  function xcb_event_full_sequence (evt_ptr : System.Address)
  return Interfaces.Unsigned_32
  is
    ev : XCB_API.Generic_Event_T;
    for ev'address use evt_ptr;
    pragma import (ada, ev);
  begin
    return Interfaces.Unsigned_32(ev.full_sequence);
  end xcb_event_full_sequence;

  procedure raise_on_xcb_error
    (self : Context; cookie : XCB_API.Void_Cookie_T; message : String);

  function held_code
    (bitmap : Key_Held_Bitmap; detail : Interfaces.C.unsigned_char)
    return Boolean is
  begin
    return (bitmap (Natural (detail) / 64) and
      Interfaces.Shift_Left (Interfaces.Unsigned_64 (1), Natural (detail) mod 64)) /= 0;
  end held_code;

  function ordinary_semantics_open (ctx : Context_Access) return Boolean is
    use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
    state : Surface_Scale_State;
  begin
    if ctx.ordinary_owner.phase /= Active_Ordinary or else
       ctx.ordinary_owner.readthrough_pending or else
       ctx.channels = null or else ctx.channels.ordinary_presentation = null or else
       not ctx.channels.ordinary_presentation.permits_input (ctx.ordinary_owner.key)
    then return False; end if;
    ctx.pool_mutex.lock;
    state := ctx.surface_scale_states (surface_slot (ctx.ordinary_owner.key.handle));
    ctx.pool_mutex.unlock;
    return state.handle = ctx.ordinary_owner.key.handle and then
      state.anchor_input_gated and then
      state.anchor_input_revision = ctx.ordinary_owner.revision;
  end ordinary_semantics_open;

  procedure ordinary_cancel
    (ctx : Context_Access; reason : Guiyom.Display_Channels.Cancellation_Reason)
  is
    use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
    accepted : Boolean := False;
    status : Clair.Status.Code;
  begin
    if ctx.ordinary_owner.phase = No_Ordinary_Owner then return; end if;
    ctx.ordinary_owner.phase := Closing_Ordinary;
    ctx.ordinary_owner.eligible_buttons := [others => 0];
    ctx.ordinary_owner.eligible_keys := [others => 0];
    close_anchor_input (ctx.all, ctx.ordinary_owner.key.handle);
    if ctx.channels /= null and then ctx.channels.ordinary_presentation /= null then
      ctx.channels.ordinary_presentation.cancel_native
        (ctx.ordinary_owner.key, ctx.ordinary_owner.revision, reason, accepted);
      if accepted then
        status := Guiyom.Events.Queue.signal (ctx.channels.event_queue.all);
        if status /= Clair.Status.OK then
          raise Program_Error with "XCB ordinary cancellation notification failed";
        end if;
      end if;
    end if;
  end ordinary_cancel;

  procedure retire_ordinary_transport (ctx : in out Context) is
    use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
    key : constant Guiyom.Display_Channels.Presentation_Key := ctx.ordinary_owner.key;
  begin
    if ctx.ordinary_owner.phase = No_Ordinary_Owner then return; end if;
    ctx.ordinary_owner := (others => <>);
    if ctx.channels /= null and then ctx.channels.ordinary_presentation /= null then
      ctx.channels.ordinary_presentation.retire_native (key);
    end if;
  end retire_ordinary_transport;

  procedure service_ordinary_owner
    (ctx : Context_Access; at_ingress_boundary : Boolean := False)
  is
    use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
    snapshot : Guiyom.Display.Resource_Snapshot;
    failure : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
  begin
    if ctx.ordinary_owner.phase = No_Ordinary_Owner then return; end if;
    if ctx.conn = XCB_API.NULL_CONNECTION then
      retire_ordinary_transport (ctx.all);
      return;
    end if;
    if ctx.channels = null or else ctx.channels.ordinary_presentation = null or else
       not ctx.channels.ordinary_presentation.permits_input (ctx.ordinary_owner.key)
    then
      ctx.ordinary_owner.phase := Closing_Ordinary;
      ctx.ordinary_owner.eligible_buttons := [others => 0];
      ctx.ordinary_owner.eligible_keys := [others => 0];
      close_anchor_input (ctx.all, ctx.ordinary_owner.key.handle);
    end if;
    if ctx.ordinary_owner.phase /= Closing_Ordinary then return; end if;

    if not ctx.ordinary_owner.unmap_requested then
      -- Surface removal is independent of this Context-owned release debt.
      ctx.ordinary_owner.unmap_requested := True;
      if ctx.snapshot_resource (ctx.ordinary_owner.key.handle, snapshot) and then
         snapshot.native_handle /= System.NULL_ADDRESS and then
         Interfaces.C.unsigned (to_unsigned_long (snapshot.native_handle)) =
           ctx.ordinary_owner.xid
      then
        raise_on_xcb_error
          (ctx.all, XCB_API.xcb_unmap_window_checked
             (ctx.conn, ctx.ordinary_owner.xid),
           "XCB ordinary withdrawal failed");
        ctx.ordinary_owner.readthrough_pending := True;
        ctx.anchor_input_barrier_pending := True;
        ctx.send_wake_up_signal;
      end if;
    end if;

    -- Never retire inside a key publisher: another raw press may already have
    -- been read while that publisher flushes a delayed preceding release.
    if not at_ingress_boundary or else ctx.ordinary_owner.readthrough_pending or else
       ctx.has_pending_key_release or else ctx.pending_raw_event /= System.NULL_ADDRESS or else
       any_held_key (ctx.ordinary_owner.held_buttons) or else
       any_held_key (ctx.ordinary_owner.held_keys)
    then
      return;
    end if;
    if ctx.ordinary_owner.pointer_grabbed then
      begin
        raise_on_xcb_error
          (ctx.all, XCB_API.xcb_ungrab_pointer_checked (ctx.conn, 0),
           "XCB ordinary pointer release failed");
        ctx.ordinary_owner.pointer_grabbed := False;
      exception when error : others =>
        Ada.Exceptions.Save_Occurrence (failure, error);
        failed := True;
      end;
    end if;
    if ctx.ordinary_owner.keyboard_grabbed then
      begin
        raise_on_xcb_error
          (ctx.all, XCB_API.xcb_ungrab_keyboard_checked (ctx.conn, 0),
           "XCB ordinary keyboard release failed");
        ctx.ordinary_owner.keyboard_grabbed := False;
      exception when error : others =>
        if not failed then Ada.Exceptions.Save_Occurrence (failure, error); end if;
        failed := True;
      end;
    end if;
    if failed then
      publish_terminal_failure (ctx, 1);
      Ada.Exceptions.Reraise_Occurrence (failure);
    end if;
    if XCB_API.xcb_connection_has_error (ctx.conn) /= 0 then
      publish_terminal_failure (ctx, 1);
      return;
    end if;
    retire_ordinary_transport (ctx.all);
  end service_ordinary_owner;

  function grab_reply_granted
    (reply_address : System.Address; error_address : System.Address) return Boolean
  is
    granted : Boolean := False;
  begin
    if error_address /= System.NULL_ADDRESS or else reply_address = System.NULL_ADDRESS then
      if error_address /= System.NULL_ADDRESS then XCB_API.free (error_address); end if;
      if reply_address /= System.NULL_ADDRESS then XCB_API.free (reply_address); end if;
      raise Program_Error with "XCB ordinary input acquisition reply failed";
    end if;
    declare
      reply : XCB_API.Grab_Reply_T;
      for reply'Address use reply_address;
      pragma Import (Ada, reply);
    begin
      granted := reply.status = XCB_API.XCB_GRAB_STATUS_SUCCESS;
    end;
    XCB_API.free (reply_address);
    return granted;
  end grab_reply_granted;

  function capture_held_keys (ctx : Context_Access) return Key_Held_Bitmap is
    result : Key_Held_Bitmap := [others => 0];
    cookie : Query_Keymap_Cookie;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address := System.NULL_ADDRESS;
  begin
    cookie := xcb_query_keymap (ctx.conn);
    reply_address := xcb_query_keymap_reply
      (ctx.conn, cookie, error_address'Access);
    if error_address /= System.NULL_ADDRESS or else reply_address = System.NULL_ADDRESS then
      raise Program_Error with "XCB ordinary held-key snapshot failed";
    end if;
    declare
      reply : Query_Keymap_Reply;
      for reply'Address use reply_address;
      pragma Import (Ada, reply);
    begin
      for byte_index in reply.keys'Range loop
        for bit in 0 .. 7 loop
          if (reply.keys (byte_index) and Interfaces.C.unsigned_char (2 ** bit)) /= 0 then
            set_held_key
              (result,
               Interfaces.C.unsigned_char (byte_index * 8 + bit), True);
          end if;
        end loop;
      end loop;
    end;
    XCB_API.free (reply_address);
    reply_address := System.NULL_ADDRESS;
    return result;
  exception when others =>
    if error_address /= System.NULL_ADDRESS then XCB_API.free (error_address); end if;
    if reply_address /= System.NULL_ADDRESS then XCB_API.free (reply_address); end if;
    raise;
  end capture_held_keys;

  procedure wait_ordinary_prepare_for_test (ctx : Context_Access) is
    use type Ada.Real_Time.Time;
    barrier : Present_Test_Barrier_Access;
    released : Boolean;
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.Seconds (5);
  begin
    -- One existing test-owned slot: initial admission after pointer acquisition,
    -- or refresh after semantic closure, before checked Show reads queued input.
    -- No pool lock across waiting/X requests, and no access after completed.
    ctx.pool_mutex.lock;
    barrier := ctx.ordinary_prepare_barrier_for_test;
    ctx.ordinary_prepare_barrier_for_test := null;
    ctx.pool_mutex.unlock;
    if barrier /= null then
      barrier.entered := True;
      while not barrier.release_requested and then Ada.Real_Time.Clock < deadline loop
        delay 0.001;
      end loop;
      released := barrier.release_requested;
      barrier.armed := False;
      barrier.completed := True;
      if not released then
        raise Program_Error with "ordinary prepare test barrier timed out";
      end if;
    end if;
  end wait_ordinary_prepare_for_test;

  function prepare_ordinary_show
    (ctx : Context_Access; handle : Guiyom.Window_Handle;
     resource : Guiyom.Display.Resource_Snapshot; revision : Guiyom.Window_Control.Control_Revision)
    return Boolean
  is
    use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
    use type Guiyom.Display_Channels.Presentation_Key;
    observed : Guiyom.Display_Channels.Presentation_Snapshot;
    cookie : XCB_API.Grab_Cookie_T;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address;
    granted : Boolean;
  begin
    if ctx.channels = null or else ctx.channels.ordinary_presentation = null then return False; end if;
    observed := ctx.channels.ordinary_presentation.snapshot;
    if not observed.occupied or else not observed.committed or else
       observed.key.source /= ctx.anchor_source_generation or else
       observed.key.identity /= resource.owner_identity or else
       observed.key.handle /= handle or else revision < observed.key.attempt or else
       not ctx.channels.ordinary_presentation.permits_input (observed.key)
    then
      return False;
    end if;
    if ctx.ordinary_owner.phase /= No_Ordinary_Owner then
      if ctx.ordinary_owner.key /= observed.key or else
         ctx.ordinary_owner.phase /= Active_Ordinary
      then return False; end if;
      -- Refresh cannot give an older press/repeat new semantic authority.
      for index in ctx.ordinary_owner.preheld_keys'Range loop
        ctx.ordinary_owner.preheld_keys (index) :=
          ctx.ordinary_owner.preheld_keys (index) or ctx.ordinary_owner.held_keys (index);
      end loop;
      ctx.ordinary_owner.eligible_buttons := [others => 0];
      ctx.ordinary_owner.eligible_keys := [others => 0];
      ctx.ordinary_owner.readthrough_pending := True;
      ctx.anchor_input_barrier_pending := True;
      wait_ordinary_prepare_for_test (ctx);
      return True;
    end if;

    ctx.ordinary_owner :=
      (phase => Acquiring_Ordinary, key => observed.key,
       xid => Interfaces.C.unsigned (to_unsigned_long (resource.native_handle)),
       readthrough_pending => True, others => <>);
    ctx.anchor_input_barrier_pending := True;
    -- Conservatively retain acquisition responsibility until a definite status
    -- or checked ungrab/disconnect proves it absent.
    ctx.ordinary_owner.pointer_grabbed := True;
    cookie := XCB_API.xcb_grab_pointer
      (ctx.conn, 1, ctx.root_window,
       XCB_API.XCB_EVENT_MASK_BUTTON_PRESS or XCB_API.XCB_EVENT_MASK_BUTTON_RELEASE or
       XCB_API.XCB_EVENT_MASK_POINTER_MOTION,
       XCB_API.XCB_GRAB_MODE_ASYNC, XCB_API.XCB_GRAB_MODE_ASYNC, 0, 0, 0);
    ctx.ordinary_owner.pointer_sequence := Interfaces.Unsigned_32 (cookie.sequence);
    reply_address := XCB_API.xcb_grab_pointer_reply (ctx.conn, cookie, error_address'Access);
    granted := grab_reply_granted (reply_address, error_address);
    ctx.ordinary_owner.pointer_grabbed := granted;
    if not granted then
      ordinary_cancel (ctx, Guiyom.Display_Channels.Native_Unavailable);
      return False;
    end if;

    wait_ordinary_prepare_for_test (ctx);

    error_address := System.NULL_ADDRESS;
    ctx.ordinary_owner.keyboard_grabbed := True;
    cookie := XCB_API.xcb_grab_keyboard
      (ctx.conn, 1, ctx.root_window, 0,
       XCB_API.XCB_GRAB_MODE_ASYNC, XCB_API.XCB_GRAB_MODE_ASYNC);
    ctx.ordinary_owner.keyboard_sequence := Interfaces.Unsigned_32 (cookie.sequence);
    reply_address := XCB_API.xcb_grab_keyboard_reply (ctx.conn, cookie, error_address'Access);
    granted := grab_reply_granted (reply_address, error_address);
    ctx.ordinary_owner.keyboard_grabbed := granted;
    if not granted then
      ordinary_cancel (ctx, Guiyom.Display_Channels.Native_Unavailable);
      return False;
    end if;
    reload_xkb_keymap_state (ctx);
    if ctx.xkb_st = System.NULL_ADDRESS or else not ctx.xkb_group_state_known or else
       not ctx.xkb_events_selected then
      ordinary_cancel (ctx, Guiyom.Display_Channels.Native_Unavailable);
      return False;
    end if;
    ctx.ordinary_owner.preheld_keys := capture_held_keys (ctx);
    return True;
  exception when original : others =>
    declare saved : Ada.Exceptions.Exception_Occurrence; begin
      Ada.Exceptions.Save_Occurrence (saved, original);
      begin ordinary_cancel (ctx, Guiyom.Display_Channels.Native_Unavailable);
      exception when others => null; end;
      Ada.Exceptions.Reraise_Occurrence (saved);
    end;
  end prepare_ordinary_show;

  function commit_ordinary_show
    (ctx : Context_Access; revision : Guiyom.Window_Control.Control_Revision)
    return Boolean
  is
    accepted : Boolean;
  begin
    ctx.channels.ordinary_presentation.admit_native
      (ctx.ordinary_owner.key, revision, accepted);
    if accepted then
      ctx.ordinary_owner.revision := revision;
      ctx.ordinary_owner.phase := Active_Ordinary;
      ctx.ordinary_owner.unmap_requested := False;
    else
      ctx.ordinary_owner.phase := Closing_Ordinary;
    end if;
    return accepted;
  end commit_ordinary_show;

  procedure handle_xcb_error
    (ctx     : Context_Access;
     evt_ptr : System.Address)
  is
    err : XCB_API.generic_error_t;
    for err'address use evt_ptr;
    pragma import (ada, err);

  begin
    publish_terminal_failure (ctx, Integer(err.error_code));
  end handle_xcb_error;

  function resolve_xid_handle
    (ctx    : Context_Access;
     win_id : Interfaces.C.unsigned) return Guiyom.Window_Handle
  is
    c_cursor : XID_Maps.Cursor;
    res      : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
  begin
    ctx.pool_mutex.lock;
    begin
      c_cursor := ctx.window_map.find (win_id);
      if XID_Maps.has_element (c_cursor) then
        res := XID_Maps.element (c_cursor);
      end if;
    exception
      when others =>
        ctx.pool_mutex.unlock;
        raise;
    end;
    ctx.pool_mutex.unlock;
    return res;
  end resolve_xid_handle;

  function normalize_surface_point
    (ctx           : Context_Access;
     target_handle : Guiyom.Window_Handle;
     native_x      : Interfaces.C.short;
     native_y      : Interfaces.C.short;
     logical_x     : out Guiyom.Coord;
     logical_y     : out Guiyom.Coord) return Boolean
  is
    scale : Guiyom.Rational_Scale;
  begin
    logical_x := 0;
    logical_y := 0;

    if not ctx.capture_surface_observation_scale (target_handle, scale) then
      return False;
    end if;

    logical_x := Guiyom.to_logical_nearest
      (Guiyom.Physical_Coord(Interfaces.Integer_64(native_x)), scale);
    logical_y := Guiyom.to_logical_nearest
      (Guiyom.Physical_Coord(Interfaces.Integer_64(native_y)), scale);
    return True;
  end normalize_surface_point;

  procedure process_motion_event
    (ctx       : Context_Access;
     xid       : Interfaces.C.unsigned;
     x         : Interfaces.C.short;
     y         : Interfaces.C.short;
     timestamp : Interfaces.C.unsigned;
     queued    : out Boolean)
  is
    target_handle : constant Guiyom.Window_Handle :=
      resolve_xid_handle (ctx, xid);
    logical_x : Guiyom.Coord;
    logical_y : Guiyom.Coord;
    event : Guiyom.Events.Event;
  begin
    queued := False;
    if target_handle = Guiyom.NULL_WINDOW_HANDLE or else
       not normalize_surface_point
         (ctx, target_handle, x, y, logical_x, logical_y)
    then
      return;
    end if;

    event := (kind        => Guiyom.Events.Mouse_Motion,
        source      => Guiyom.Events.Native_Input,
        window_id   => target_handle,
        timestamp   => Long_Long_Integer(timestamp),
        text_service_consumed => False,
        presentation_revision => 0,
        sequence_id => 0,
        motion      => (x => logical_x, y => logical_y));
    if not qualify_anchor_input (ctx, event) then return; end if;
    Guiyom.Protocol.Event_Staging.stage_motion (ctx.staged_events, event);
    queued := True;
  end process_motion_event;

  procedure handle_motion_notify
    (ctx     : Context_Access;
     evt_ptr : System.Address)
  is
    motion : XCB_API.Motion_Notify_Event_T;
    for motion'address use evt_ptr;
    pragma import (ada, motion);
    queued : Boolean;
  begin
    if ctx.ordinary_owner.phase /= No_Ordinary_Owner and then
       (motion.event /= ctx.ordinary_owner.xid or else not ordinary_semantics_open (ctx))
    then return; end if;
    process_motion_event
      (ctx       => ctx,
       xid       => motion.event,
       x         => motion.event_x,
       y         => motion.event_y,
       timestamp => motion.time,
       queued    => queued);
  end handle_motion_notify;

  procedure handle_crossing_notify
    (ctx     : Context_Access;
     evt_ptr : System.Address;
     kind    : Crossing_Event_Type)
  is
    crossing : XCB_API.Enter_Notify_Event_T;
    for crossing'address use evt_ptr;
    pragma import (ada, crossing);

    queued : Boolean;
  begin
    if ctx.ordinary_owner.phase /= No_Ordinary_Owner and then
       (crossing.event /= ctx.ordinary_owner.xid or else not ordinary_semantics_open (ctx))
    then return; end if;
    process_crossing_event
      (ctx    => ctx,
       xid    => crossing.event,
       kind   => kind,
       queued => queued);
  end handle_crossing_notify;

  function build_modifier_observation
    (raw_state  : Interfaces.C.unsigned_short;
     alt_known  : Boolean;
     alt_active : Boolean)
     return Guiyom.Events.Modifier_Observation
  is
    use Guiyom.Events;

    CORE_MODIFIER_MASK : constant Interfaces.C.unsigned_short := 16#00FF#;
    standard_known     : Standard_Modifier_Mask :=
      STANDARD_MOD_SHIFT or STANDARD_MOD_CTRL;
    standard_active    : Standard_Modifier_Mask := 0;
    model_active       : Interfaces.Unsigned_64;
  begin
    if (raw_state and 16#01#) /= 0 then
      standard_active := standard_active or STANDARD_MOD_SHIFT;
    end if;
    if (raw_state and 16#04#) /= 0 then
      standard_active := standard_active or STANDARD_MOD_CTRL;
    end if;

    if alt_known then
      standard_known := standard_known or STANDARD_MOD_ALT;
      if alt_active then
        standard_active := standard_active or STANDARD_MOD_ALT;
      end if;
    end if;

    model_active := Interfaces.Unsigned_64(raw_state and CORE_MODIFIER_MASK);

    return
      (standard_known  => standard_known,
       standard_active => standard_active,
       model_id        => X11_CORE_MODIFIER_MODEL_V1,
       model_known     => 16#FF#,
       model_active    => model_active,
       model_coverage  => Complete,
       state_position  => Before_Transition);
  end build_modifier_observation;

  function standard_key_from_xkb (keysym : Interfaces.Unsigned_32)
  return Guiyom.Events.Standard_Key
  is
    use Guiyom.Events;
  begin
    case keysym is
      when 16#FF08# => return Standard_Backspace;
      -- Shifted XKB Tab retains its native keysym and modifier observation.
      when 16#FF09# | 16#FE20# => return Standard_Tab;
      when 16#FF0D# => return Standard_Enter;
      when 16#FF1B# => return Standard_Escape;
      when 16#0020# => return Standard_Space;
      when 16#FF50# => return Standard_Home;
      when 16#FF51# => return Standard_Left;
      when 16#FF52# => return Standard_Up;
      when 16#FF53# => return Standard_Right;
      when 16#FF54# => return Standard_Down;
      when 16#FF57# => return Standard_End;
      when 16#FFFF# => return Standard_Delete;
      when 16#FFE1# | 16#FFE2# => return Standard_Shift;
      when 16#FFE3# | 16#FFE4# => return Standard_Control;
      when 16#FFE9# | 16#FFEA# => return Standard_Alt;
      when others => return No_Standard_Key;
    end case;
  end standard_key_from_xkb;

  function build_logical_key_observation
    (xkb_available : Boolean;
     group_known   : Boolean;
     keysym        : Interfaces.Unsigned_32)
     return Guiyom.Events.Logical_Key_Observation is
  begin
    if not xkb_available then
      return (others => <>);
    end if;

    return
      (standard =>
         (if group_known then standard_key_from_xkb (keysym)
          else Guiyom.Events.No_Standard_Key),
       model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
       value    => Guiyom.Events.Input_Model_Value(keysym),
       coverage =>
         (if keysym = 0 or else not group_known then
            Guiyom.Events.Partial
          else
            Guiyom.Events.Complete));
  end build_logical_key_observation;

  procedure update_alt_tracking
    (ctx      : Context_Access;
     detail   : Interfaces.C.unsigned_char;
     standard : Guiyom.Events.Standard_Key;
     code     : Interfaces.C.unsigned_char) is
  begin
    if not ctx.alt_state_known or else
       standard /= Guiyom.Events.Standard_Alt
    then
      return;
    end if;

    set_held_key (ctx.alt_held_keys, detail, code = XCB_API.XCB_KEY_PRESS);
  end update_alt_tracking;

  function key_symbol_for_event
    (ctx       : Context_Access;
     detail    : Interfaces.C.unsigned_char;
     raw_state : Interfaces.C.unsigned_short) return Interfaces.Unsigned_32
  is
    CORE_MODIFIER_MASK : constant Interfaces.C.unsigned_short := 16#00FF#;
    dummy : Interfaces.C.unsigned;
    pragma unreferenced (dummy);
  begin
    if ctx.xkb_st = System.NULL_ADDRESS then
      return 0;
    end if;

    dummy := xkb_state_update_mask
      (ctx.xkb_st,
       Interfaces.C.unsigned(raw_state and CORE_MODIFIER_MASK),
       0, 0, 0, 0,
       (if ctx.xkb_group_state_known then
          Interfaces.C.unsigned(ctx.xkb_effective_group)
        else
          0));
    return xkb_state_key_get_one_sym
      (ctx.xkb_st, Interfaces.C.unsigned(detail));
  end key_symbol_for_event;

  function ordinary_key_input
    (ctx : Context_Access; detail : Interfaces.C.unsigned_char;
     code : Interfaces.C.unsigned_char; native_sequence : Interfaces.Unsigned_32;
     ownership : Guiyom.Display_Channels.Presentation_Key;
     ownership_revision : Guiyom.Window_Control.Control_Revision;
     standard : Guiyom.Events.Standard_Key) return Boolean
  is
    use type Guiyom.Display_Channels.Presentation_Key;
    allowed : Boolean;
  begin
    if ctx.ordinary_owner.phase = No_Ordinary_Owner then
      return ownership.source = 0;
    end if;
    if not ctx.ordinary_owner.keyboard_grabbed or else
       ownership /= ctx.ordinary_owner.key or else
       not sequence_has_reached (native_sequence, ctx.ordinary_owner.keyboard_sequence)
    then return False; end if;
    if code = XCB_API.XCB_KEY_PRESS then
      set_held_key (ctx.ordinary_owner.held_keys, detail, True);
      if held_code (ctx.ordinary_owner.preheld_keys, detail) or else
         ownership_revision /= ctx.ordinary_owner.revision or else
         ctx.ordinary_owner.phase /= Active_Ordinary
      then
        set_held_key (ctx.ordinary_owner.preheld_keys, detail, True);
        return False;
      end if;
      if ctx.xkb_st = System.NULL_ADDRESS or else not ctx.xkb_group_state_known then
        ordinary_cancel (ctx, Guiyom.Display_Channels.Native_Unavailable);
        return False;
      end if;
      if not ordinary_semantics_open (ctx) then
        -- A first press observed during read-through cannot acquire authority
        -- later through autorepeat after the semantic gate opens.
        set_held_key (ctx.ordinary_owner.preheld_keys, detail, True);
        return False;
      end if;
      if standard = Guiyom.Events.Standard_Escape then
        ordinary_cancel (ctx, Guiyom.Display_Channels.Escape_Input);
        return False;
      end if;
      set_held_key (ctx.ordinary_owner.eligible_keys, detail, True);
      return True;
    end if;
    if not ctx.detectable_autorepeat and then
       (held_code (ctx.ordinary_owner.held_keys, detail) or else
        held_code (ctx.ordinary_owner.preheld_keys, detail))
    then
      -- A split legacy repeat pair or a cross-refresh fake release cannot be
      -- distinguished by queue emptiness. A current down snapshot retains the
      -- obligation conservatively; it is not historical event-order evidence.
      begin
        if held_code (capture_held_keys (ctx), detail) then
          if ctx.ordinary_menu_enabled_for_test and then
             ctx.legacy_repeat_filtered_count_for_test < Natural'Last
          then
            ctx.legacy_repeat_filtered_count_for_test :=
              ctx.legacy_repeat_filtered_count_for_test + 1;
          end if;
          return False;
        end if;
      exception when original : others =>
        declare saved : Ada.Exceptions.Exception_Occurrence; begin
          Ada.Exceptions.Save_Occurrence (saved, original);
          begin ordinary_cancel (ctx, Guiyom.Display_Channels.Native_Unavailable);
          exception when others => null; end;
          publish_terminal_failure (ctx, 1);
          Ada.Exceptions.Reraise_Occurrence (saved);
        end;
      end;
    end if;
    allowed := held_code (ctx.ordinary_owner.held_keys, detail) and then
      held_code (ctx.ordinary_owner.eligible_keys, detail) and then
      ownership_revision = ctx.ordinary_owner.revision and then ordinary_semantics_open (ctx);
    set_held_key (ctx.ordinary_owner.held_keys, detail, False);
    set_held_key (ctx.ordinary_owner.eligible_keys, detail, False);
    set_held_key (ctx.ordinary_owner.preheld_keys, detail, False);
    return allowed;
  end ordinary_key_input;

  function ordinary_button_input
    (ctx : Context_Access; button : XCB_API.Button_Press_Event_T;
     code : Interfaces.C.unsigned_char; native_sequence : Interfaces.Unsigned_32)
    return Boolean
  is
    allowed : Boolean;
  begin
    if ctx.ordinary_owner.phase = No_Ordinary_Owner then return True; end if;
    if not ctx.ordinary_owner.pointer_grabbed or else
       not sequence_has_reached (native_sequence, ctx.ordinary_owner.pointer_sequence)
    then return False; end if;
    if code = XCB_API.XCB_BUTTON_PRESS then
      set_held_key (ctx.ordinary_owner.held_buttons, button.detail, True);
      if button.event /= ctx.ordinary_owner.xid then
        if ctx.ordinary_owner.phase = Active_Ordinary then
          ordinary_cancel (ctx, Guiyom.Display_Channels.Outside_Input);
        end if;
        return False;
      end if;
      if not ordinary_semantics_open (ctx) then return False; end if;
      set_held_key (ctx.ordinary_owner.eligible_buttons, button.detail, True);
      return True;
    end if;
    allowed := held_code (ctx.ordinary_owner.held_buttons, button.detail) and then
      held_code (ctx.ordinary_owner.eligible_buttons, button.detail) and then
      button.event = ctx.ordinary_owner.xid and then ordinary_semantics_open (ctx);
    set_held_key (ctx.ordinary_owner.held_buttons, button.detail, False);
    set_held_key (ctx.ordinary_owner.eligible_buttons, button.detail, False);
    return allowed;
  end ordinary_button_input;

  procedure publish_key_event
    (ctx       : Context_Access;
     xid       : Interfaces.C.unsigned;
     detail    : Interfaces.C.unsigned_char;
     raw_state : Interfaces.C.unsigned_short;
     time      : Interfaces.C.unsigned;
     code      : Interfaces.C.unsigned_char;
     native_sequence : Interfaces.Unsigned_32 := 0;
     ownership : Guiyom.Display_Channels.Presentation_Key := (others => <>);
     ownership_revision : Guiyom.Window_Control.Control_Revision := 0)
  is
    subtype Key_Event_Kind is Guiyom.Events.Event_Type range
      Guiyom.Events.Key_Press .. Guiyom.Events.Key_Release;

    target_handle : Guiyom.Window_Handle :=
      resolve_xid_handle (ctx, xid);
    keysym_val : constant Interfaces.Unsigned_32 :=
      key_symbol_for_event (ctx, detail, raw_state);
    logical_key : constant Guiyom.Events.Logical_Key_Observation :=
      build_logical_key_observation
        (xkb_available => ctx.xkb_st /= System.NULL_ADDRESS,
         group_known   => ctx.xkb_group_state_known,
         keysym        => keysym_val);
    standard : constant Guiyom.Events.Standard_Key := logical_key.standard;
    modifiers : constant Guiyom.Events.Modifier_Observation :=
      build_modifier_observation
        (raw_state  => raw_state,
         alt_known  => ctx.alt_state_known,
         alt_active => any_held_key (ctx.alt_held_keys));
    event_kind : constant Key_Event_Kind :=
      (if code = XCB_API.XCB_KEY_PRESS then
         Guiyom.Events.Key_Press
       else
         Guiyom.Events.Key_Release);
    key_data : constant Guiyom.Events.Key_Event :=
      (source_key  =>
         (model_id => Guiyom.Events.X11_SOURCE_KEY_MODEL_V1,
          value    => Guiyom.Events.Input_Model_Value(detail)),
       logical_key => logical_key,
       modifiers   => modifiers);
    ev : aliased Guiyom.Events.Event :=
      (kind        => event_kind,
       source      => Guiyom.Events.Native_Input,
       window_id   => target_handle,
       timestamp   => Long_Long_Integer(time),
       text_service_consumed => False,
       presentation_revision => 0,
       sequence_id => 0,
       key         => key_data);
    success : Boolean;
  begin
    if not ordinary_key_input
      (ctx, detail, code, native_sequence, ownership, ownership_revision, standard)
    then
      update_alt_tracking (ctx, detail, standard, code);
      return;
    end if;
    if ctx.ordinary_owner.phase /= No_Ordinary_Owner then
      target_handle := ctx.ordinary_owner.key.handle;
      ev.window_id := target_handle;
    end if;
    if target_handle = Guiyom.NULL_WINDOW_HANDLE then
      update_alt_tracking (ctx, detail, standard, code);
      return;
    end if;

    begin
      process_discrete_event (ctx, ev, success);
    exception
      when others =>
        update_alt_tracking (ctx, detail, standard, code);
        raise;
    end;

    update_alt_tracking (ctx, detail, standard, code);
  end publish_key_event;

  function is_synthetic_autorepeat_pair
    (pending : Pending_Key_Release_State;
     press   : XCB_API.Key_Press_Event_T) return Boolean is
  begin
    return pending.event = press.event and then
      pending.detail = press.detail and then
      pending.time = press.time;
  end is_synthetic_autorepeat_pair;

  procedure flush_pending_key_release (ctx : Context_Access)
  is
    pending : Pending_Key_Release_State;
  begin
    if not ctx.has_pending_key_release then
      return;
    end if;

    pending                     := ctx.pending_key_release;
    ctx.has_pending_key_release := False;
    ctx.pending_key_release     := (others => <>);

    publish_key_event
      (ctx       => ctx,
       xid       => pending.event,
       detail    => pending.detail,
       raw_state => pending.state,
       time      => pending.time,
       code      => XCB_API.XCB_KEY_RELEASE,
       native_sequence => pending.native_sequence,
       ownership => pending.ownership,
       ownership_revision => pending.ownership_revision);
  end flush_pending_key_release;

  procedure handle_key_event
    (ctx     : Context_Access;
     evt_ptr : System.Address;
     code    : Interfaces.C.unsigned_char)
  is
    key_ev : XCB_API.Key_Press_Event_T;
    for key_ev'address use evt_ptr;
    pragma import (ada, key_ev);
  begin
    if code = XCB_API.XCB_KEY_RELEASE and then
       not ctx.detectable_autorepeat
    then
      ctx.pending_key_release :=
        (event  => key_ev.event,
         detail => key_ev.detail,
         state  => key_ev.state,
         time   => key_ev.time,
         native_sequence => xcb_event_full_sequence (evt_ptr),
         ownership => ctx.ordinary_owner.key,
         ownership_revision => ctx.ordinary_owner.revision);
      ctx.has_pending_key_release := True;
      return;
    end if;

    publish_key_event
      (ctx       => ctx,
       xid       => key_ev.event,
       detail    => key_ev.detail,
       raw_state => key_ev.state,
       time      => key_ev.time,
       code      => code,
       native_sequence => xcb_event_full_sequence (evt_ptr),
       ownership => ctx.ordinary_owner.key,
       ownership_revision => ctx.ordinary_owner.revision);
  end handle_key_event;

  procedure stage_surface_observation
    (ctx                           : Context_Access;
     handle                        : Guiyom.Window_Handle;
     scales                        : Guiyom.Scale_Set;
     logical_width                 : Guiyom.Coord;
     logical_height                : Guiyom.Coord;
     physical_width                : Integer;
     physical_height               : Integer;
     applied_size_control_revision :
       Guiyom.Protocol.Window_Control.Size_Control_Revision;
     queued                        : out Boolean;
     retain_on_failed              : Boolean := False;
     defer_to_window               : Boolean := False)
  is
    observation_sequence :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    display_numerator   : Interfaces.Integer_32;
    display_denominator : Interfaces.Integer_32;
    text_numerator      : Interfaces.Integer_32;
    text_denominator    : Interfaces.Integer_32;
    event_data : Guiyom.Events.Event;
  begin
    queued := False;

    -- Complete bounded Event representation checks before advancing the
    -- resource-pool observation sequence.
    display_numerator := Interfaces.Integer_32(scales.display_scale.numerator);
    display_denominator :=
      Interfaces.Integer_32(scales.display_scale.denominator);
    text_numerator :=
      Interfaces.Integer_32(scales.text_scale_factor.numerator);
    text_denominator :=
      Interfaces.Integer_32(scales.text_scale_factor.denominator);

    ctx.issue_surface_observation
      (handle, scales.display_scale, observation_sequence);
    if observation_sequence =
       Guiyom.Protocol.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE
    then
      queued := False;
      return;
    end if;

    event_data :=
       (kind        => Guiyom.Events.Window_Resize,
        source      => Guiyom.Events.Native_Input,
        window_id   => handle,
        timestamp   => 0,
        text_service_consumed => False,
        presentation_revision => 0,
        sequence_id => 0,
        resize      =>
          (observation =>
             (source_generation => 0, rejected_show_revision => 0,
               sequence => observation_sequence,
              display_scale_numerator => display_numerator,
              display_scale_denominator => display_denominator,
              text_scale_factor_numerator => text_numerator,
              text_scale_factor_denominator => text_denominator,
              logical_extent_available => True,
              logical_width => Interfaces.Integer_64(logical_width),
              logical_height => Interfaces.Integer_64(logical_height),
              physical_extent_available => True,
              physical_width => Interfaces.Integer_64(physical_width),
              physical_height => Interfaces.Integer_64(physical_height),
              presentation_available => True,
              applied_size_control_revision =>
                applied_size_control_revision)));
    ctx.qualify_surface_observation (handle, event_data.resize.observation);
    if defer_to_window then
      -- Creation or a synchronous geometry query may run while another
      -- Surface occupies Event_Staging's single resize slot. Keep the latest
      -- observation in the existing Window resource slot until queue capacity
      -- permits transfer. Command/native boundaries flush this durable slot.
      ctx.defer_window_event (handle, event_data);
      queued := True;
      return;
    end if;
    Guiyom.Protocol.Event_Staging.stage_resize (ctx.staged_events, event_data);
    flush_staged_xcb_events
      (ctx, clear_on_failed => not retain_on_failed);
    queued :=
      not retain_on_failed or else
      not ctx.staged_events.has_pending_resize;
  end stage_surface_observation;

  function configure_after_geometry_query
    (ctx : Context_Access;
     handle : Guiyom.Window_Handle;
     sequence : Interfaces.Unsigned_32) return Boolean
  is
    idx : constant Guiyom.Display.Slot_Index := surface_slot(handle);
    accepted : Boolean := True;
  begin
    ctx.pool_mutex.lock;
    begin
      if ctx.surface_scale_states(idx).handle = handle and then
         ctx.surface_scale_states(idx).geometry_query_floor_valid
      then
        accepted := sequence_has_reached
          (sequence, ctx.surface_scale_states(idx).geometry_query_floor);
        if accepted then
          ctx.surface_scale_states(idx).geometry_query_floor_valid := False;
        end if;
      end if;
    exception
      when others => ctx.pool_mutex.unlock; raise;
    end;
    ctx.pool_mutex.unlock;
    return accepted;
  end configure_after_geometry_query;

  procedure clear_geometry_query_floors (ctx : Context_Access) is
  begin
    if not ctx.geometry_query_floors_armed then return; end if;
    ctx.pool_mutex.lock;
    begin
      for idx in ctx.surface_scale_states'Range loop
        ctx.surface_scale_states(idx).geometry_query_floor_valid := False;
      end loop;
      ctx.geometry_query_floors_armed := False;
    exception
      when others => ctx.pool_mutex.unlock; raise;
    end;
    ctx.pool_mutex.unlock;
  end clear_geometry_query_floors;

  procedure process_configure_event
    (ctx           : Context_Access;
     xid           : Interfaces.C.unsigned;
     width         : Interfaces.C.unsigned_short;
     height        : Interfaces.C.unsigned_short;
     full_sequence : Interfaces.Unsigned_32;
     queued        : out Boolean)
  is
    w : constant Integer := Integer(width);
    h : constant Integer := Integer(height);

    target_handle : constant Guiyom.Window_Handle :=
      resolve_xid_handle (ctx, xid);
    scales             : Guiyom.Scale_Set;
    logical_width      : Guiyom.Coord;
    logical_height     : Guiyom.Coord;
    record_pre_request : Boolean;
    rescan_required    : Boolean;
    resource           : Guiyom.Display.Resource_Snapshot;
  begin
    queued := False;
    if target_handle = Guiyom.NULL_WINDOW_HANDLE or else
       w <= 0 or else h <= 0
    then
      return;
    end if;

    -- A GetGeometry reply has already observed these earlier server effects.
    -- Reject them before any cached native extent or pending epoch mutation.
    if not configure_after_geometry_query(ctx, target_handle, full_sequence) then
      return;
    end if;

    if ctx.managed_configure_count_for_test < Natural'last then
      ctx.managed_configure_count_for_test :=
        ctx.managed_configure_count_for_test + 1;
    end if;

    resolve_surface_scale_for_configure
      (self               => ctx.all,
       handle             => target_handle,
       full_sequence      => full_sequence,
       scales             => scales,
       record_pre_request => record_pre_request,
       rescan_required    => rescan_required);

    ctx.set_native_size (target_handle, w, h);

    logical_width := Guiyom.to_logical_nearest
      (Guiyom.Physical_Coord(w), scales.display_scale);
    logical_height := Guiyom.to_logical_nearest
      (Guiyom.Physical_Coord(h), scales.display_scale);
    if logical_width <= 0 or else logical_height <= 0 then
      return;
    end if;

    if record_pre_request then
      record_pre_request_logical_size
        (ctx.all, target_handle, logical_width, logical_height);
    end if;

    if not ctx.snapshot_resource (target_handle, resource) then
      return;
    end if;

    stage_surface_observation
      (ctx                           => ctx,
       handle                        => target_handle,
       scales                        => scales,
       logical_width                 => logical_width,
       logical_height                => logical_height,
       physical_width                => w,
       physical_height               => h,
       applied_size_control_revision => resource.size_control_revision,
       queued                        => queued);

    if rescan_required or else scales /= ctx.scales then
      schedule_scale_transition_scan (ctx.all);
    end if;
  end process_configure_event;

  procedure handle_configure_notify
    (ctx     : Context_Access;
     evt_ptr : System.Address)
  is
    cfg : XCB_API.Configure_Notify_Event_T;
    for cfg'address use evt_ptr;
    pragma import (ada, cfg);
    queued : Boolean;
  begin
    process_configure_event
      (ctx           => ctx,
       xid           => cfg.window,
       width         => cfg.width,
       height        => cfg.height,
       full_sequence => xcb_event_full_sequence (evt_ptr),
       queued        => queued);
  end handle_configure_notify;

  procedure handle_map_notify
    (ctx     : Context_Access;
     evt_ptr : System.Address)
  is
    map_evt : XCB_API.Map_Notify_Event_T;
    for map_evt'address use evt_ptr;
    pragma import (ada, map_evt);

    target_handle : constant Guiyom.Window_Handle :=
                      resolve_xid_handle (ctx, map_evt.window);
  begin
    if ctx.map_notify_count_for_test < Natural'last then
      ctx.map_notify_count_for_test := ctx.map_notify_count_for_test + 1;
    end if;

    if target_handle /= Guiyom.NULL_WINDOW_HANDLE then
      if ctx.resolved_map_notify_count_for_test < Natural'last then
        ctx.resolved_map_notify_count_for_test :=
          ctx.resolved_map_notify_count_for_test + 1;
      end if;
    end if;
  end handle_map_notify;

  procedure handle_expose
    (ctx     : Context_Access;
     evt_ptr : System.Address)
  is
    exp : XCB_API.Expose_Event_T;
    for exp'address use evt_ptr;
    pragma import (ada, exp);

    target_handle : constant Guiyom.Window_Handle :=
                      resolve_xid_handle (ctx, exp.window);
  begin
    if target_handle = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    Guiyom.Protocol.Event_Staging.stage_expose
      (ctx.staged_events,
       (kind        => Guiyom.Events.Window_Redraw_Needed,
        source      => Guiyom.Events.Native_Input,
        window_id   => target_handle,
        timestamp   => 0,
        text_service_consumed => False,
        presentation_revision => 0,
        sequence_id => 0));
  end handle_expose;

  function mouse_button_kind (detail : Interfaces.C.unsigned_char)
  return Guiyom.Events.Mouse_Button_Kind
  is
  begin
    if detail = 1 then
      return Guiyom.Events.Left;
    elsif detail = 2 then
      return Guiyom.Events.Middle;
    elsif detail = 3 then
      return Guiyom.Events.Right;
    else
      return Guiyom.Events.Other;
    end if;
  end mouse_button_kind;

  procedure process_button_event
    (ctx       : Context_Access;
     xid       : Interfaces.C.unsigned;
     x         : Interfaces.C.short;
     y         : Interfaces.C.short;
     detail    : Interfaces.C.unsigned_char;
     timestamp : Interfaces.C.unsigned;
     code      : Interfaces.C.unsigned_char;
     raw_state : Interfaces.C.unsigned_short;
     queued    : out Boolean)
  is
    target_handle : constant Guiyom.Window_Handle :=
      resolve_xid_handle (ctx, xid);
    logical_x : Guiyom.Coord;
    logical_y : Guiyom.Coord;
  begin
    -- Only the native button state is event-time evidence here. A reseeded
    -- held-key bitmap may be newer, and Mod1 does not establish Alt identity.
    queued := False;
    if target_handle = Guiyom.NULL_WINDOW_HANDLE or else
       not normalize_surface_point
         (ctx, target_handle, x, y, logical_x, logical_y)
    then
      return;
    end if;

    if detail in 4 .. 7 then
      if code = XCB_API.XCB_BUTTON_PRESS then
        declare
          dx : constant Guiyom.Coord :=
            (if detail = 6 then -1 elsif detail = 7 then 1 else 0);
          dy : constant Guiyom.Coord :=
            (if detail = 4 then -1 elsif detail = 5 then 1 else 0);
          event_data : constant Guiyom.Events.Event :=
            (kind        => Guiyom.Events.Mouse_Wheel,
             source      => Guiyom.Events.Native_Input,
             window_id   => target_handle,
             timestamp   => Long_Long_Integer(timestamp),
             text_service_consumed => False,
             presentation_revision => 0,
             sequence_id => 0,
             wheel       =>
               (unit => Guiyom.Events.Scroll_Lines,
                x       => logical_x,
                y       => logical_y,
                delta_x => dx,
                delta_y => dy));
        begin
          process_discrete_event (ctx, event_data, queued);
        end;
      end if;
      return;
    end if;

    if code = XCB_API.XCB_BUTTON_PRESS then
      declare
        event_data : constant Guiyom.Events.Event :=
          (kind        => Guiyom.Events.Mouse_Button_Press,
           source      => Guiyom.Events.Native_Input,
           window_id   => target_handle,
           timestamp   => Long_Long_Integer(timestamp),
           text_service_consumed => False,
           presentation_revision => 0,
           sequence_id => 0,
           button      =>
             (x     => logical_x,
              y     => logical_y,
              which => mouse_button_kind (detail),
              modifiers => build_modifier_observation
                (raw_state, alt_known => False, alt_active => False)));
      begin
        process_discrete_event (ctx, event_data, queued);
      end;
    elsif code = XCB_API.XCB_BUTTON_RELEASE then
      declare
        event_data : constant Guiyom.Events.Event :=
          (kind        => Guiyom.Events.Mouse_Button_Release,
           source      => Guiyom.Events.Native_Input,
           window_id   => target_handle,
           timestamp   => Long_Long_Integer(timestamp),
           text_service_consumed => False,
           presentation_revision => 0,
           sequence_id => 0,
           button      =>
             (x     => logical_x,
              y     => logical_y,
              which => mouse_button_kind (detail),
              modifiers => build_modifier_observation
                (raw_state, alt_known => False, alt_active => False)));
      begin
        process_discrete_event (ctx, event_data, queued);
      end;
    end if;
  end process_button_event;

  procedure handle_button_event
    (ctx     : Context_Access;
     evt_ptr : System.Address;
     code    : Interfaces.C.unsigned_char)
  is
    btn : XCB_API.Button_Press_Event_T;
    for btn'address use evt_ptr;
    pragma import (ada, btn);
    queued : Boolean;
  begin
    if not ordinary_button_input (ctx, btn, code, xcb_event_full_sequence (evt_ptr)) then
      return;
    end if;
    process_button_event
      (ctx       => ctx,
       xid       => btn.event,
       x         => btn.event_x,
       y         => btn.event_y,
       detail    => btn.detail,
       timestamp => btn.time,
       code      => code,
       raw_state => btn.state,
       queued    => queued);
  end handle_button_event;

  procedure handle_focus_event
    (ctx     : Context_Access;
     evt_ptr : System.Address;
     code    : Interfaces.C.unsigned_char)
  is
    f_evt : XCB_API.Focus_In_Event_T;
    for f_evt'address use evt_ptr;
    pragma import (ada, f_evt);

    target_handle : constant Guiyom.Window_Handle :=
                      resolve_xid_handle (ctx, f_evt.event);
    success       : Boolean;
  begin
    -- Our ordinary grab changes event delivery, not logical focus. Outside
    -- that ownership preserve existing focus/XKB invalidation and reseeding:
    -- another client's grab can hide physical modifier changes from us.
    if ctx.ordinary_owner.keyboard_grabbed and then
       f_evt.mode in XCB_API.XCB_NOTIFY_MODE_GRAB | XCB_API.XCB_NOTIFY_MODE_UNGRAB
    then
      return;
    end if;
    if target_handle = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    if code = XCB_API.XCB_FOCUS_IN then
      reload_xkb_keymap_state (ctx);
      declare
        ev_f_in : aliased constant Guiyom.Events.Event :=
          (kind        => Guiyom.Events.Focus_In,
           source      => Guiyom.Events.Native_Input,
           window_id   => target_handle,
           timestamp   => 0,
           presentation_revision => 0,
           sequence_id => 0,
           others      => <>);
      begin
        process_discrete_event (ctx, ev_f_in, success);
      end;
    else
      declare
        ev_f_out : aliased constant Guiyom.Events.Event :=
          (kind        => Guiyom.Events.Focus_Out,
           source      => Guiyom.Events.Native_Input,
           window_id   => target_handle,
           timestamp   => 0,
           presentation_revision => 0,
           sequence_id => 0,
           others      => <>);
      begin
        process_discrete_event (ctx, ev_f_out, success);
      end;
      if not ctx.ordinary_owner.keyboard_grabbed then
        ctx.alt_state_known       := False;
        ctx.alt_held_keys         := [others => 0];
        ctx.xkb_group_state_known := False;
        ctx.xkb_effective_group   := 0;
      end if;
    end if;
  end handle_focus_event;

  procedure release_sync_counter
    (self   : in out Context;
     handle : Guiyom.Window_Handle) is
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    declare
      idx : constant Guiyom.Display.Slot_Index :=
        Guiyom.Display.Slot_Index
          (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
    begin
      if self.sync_states(idx).counter_id /= 0 then
        if self.sync_supported then
          ignore_void_cookie
            (XCB_API.xcb_sync_destroy_counter
               (self.conn, self.sync_states(idx).counter_id));
        end if;

        self.sync_states(idx).counter_id := 0;
        self.sync_states(idx).val_lo     := 0;
        self.sync_states(idx).val_hi     := 0;
        self.sync_states(idx).request_pending := False;
      end if;
    end;
  end release_sync_counter;

  procedure handle_property_notify
    (ctx     : Context_Access;
     evt_ptr : System.Address)
  is
    property : XCB_API.Property_Notify_Event_T;
    for property'address use evt_ptr;
    pragma import (ada, property);
  begin
    if property.window = ctx.xsettings_owner_window and then
       property.atom = ctx.xsettings_settings_atom
    then
      reload_xsettings_scale (ctx.all, initial => False);
    end if;
  end handle_property_notify;

  procedure handle_destroy_notify
    (ctx     : Context_Access;
     evt_ptr : System.Address)
  is
    d_evt : XCB_API.Destroy_Notify_Event_T;
    for d_evt'address use evt_ptr;
    pragma import (ada, d_evt);

    target_handle : constant Guiyom.Window_Handle :=
                      resolve_xid_handle (ctx, d_evt.window);
    event_data    : aliased constant Guiyom.Events.Event :=
      (kind        => Guiyom.Events.Window_Close,
       source      => Guiyom.Events.Native_Input,
       window_id   => target_handle,
       timestamp   => 0,
       presentation_revision => 0,
       sequence_id => 0,
       others      => <>);
    success       : Boolean;
  begin
    if ctx.ordinary_owner.phase /= No_Ordinary_Owner and then
       d_evt.window = ctx.ordinary_owner.xid
    then
      ctx.ordinary_owner.unmap_requested := True;
      ordinary_cancel (ctx, Guiyom.Display_Channels.Native_Unavailable);
    end if;
    if d_evt.window = ctx.xsettings_owner_window then
      ctx.xsettings_owner_window := 0;
      apply_xsettings_scales
        (ctx.all, XSettings_Scale_Snapshot'(others => <>), initial => False);
      return;
    end if;

    if target_handle = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    release_sync_counter (ctx.all, target_handle);

    ctx.pool_mutex.lock;
    begin
      ctx.window_map.exclude (d_evt.window);
    exception
      when others =>
        ctx.pool_mutex.unlock;
        raise;
    end;
    ctx.pool_mutex.unlock;

    clear_surface_scale_state (ctx.all, target_handle);
    process_discrete_event (ctx, event_data, success);
  end handle_destroy_notify;

  procedure handle_client_message
    (ctx     : Context_Access;
     evt_ptr : System.Address)
  is
    cm : XCB_API.Client_Message_Event_T;
    for cm'address use evt_ptr;
    pragma import (ada, cm);

    target_handle : constant Guiyom.Window_Handle :=
                      resolve_xid_handle (ctx, cm.window);
    event_data    : aliased constant Guiyom.Events.Event :=
      (kind        => Guiyom.Events.Window_Close,
       source      => Guiyom.Events.Native_Input,
       window_id   => target_handle,
       timestamp   => 0,
       presentation_revision => 0,
       sequence_id => 0,
       others      => <>);
    success       : Boolean;
  begin
    if cm.window = ctx.root_window and then
       cm.format = 32 and then
       cm.message_type = ctx.xsettings_manager_atom and then
       cm.data32(1) = ctx.xsettings_selection_atom
    then
      refresh_xsettings_manager (ctx.all, initial => False);
      return;
    end if;

    if target_handle = Guiyom.NULL_WINDOW_HANDLE or else
       cm.message_type /= ctx.wm_protocols
    then
      return;
    end if;

    if cm.data32(0) = ctx.wm_delete_window then
      process_discrete_event (ctx, event_data, success);
    elsif ctx.sync_supported and then
          cm.data32(0) = ctx.atom_net_wm_sync_request
    then
      if ctx.sync_request_count_for_test < Natural'last then
        ctx.sync_request_count_for_test :=
          ctx.sync_request_count_for_test + 1;
      end if;

      declare
        idx : constant Guiyom.Display.Slot_Index :=
                Guiyom.Display.Slot_Index
                  (Interfaces.Unsigned_64(target_handle) and 16#FFFF_FFFF#);
      begin
        ctx.sync_states(idx).val_lo := cm.data32(2);
        ctx.sync_states(idx).val_hi := cm.data32(3);
        ctx.sync_states(idx).request_pending := True;
      end;
    end if;
  end handle_client_message;

  procedure handle_xkb_event
    (ctx     : Context_Access;
     evt_ptr : System.Address)
  is
    type XKB_Event_Header is record
      response_type : Interfaces.C.unsigned_char;
      xkb_type      : Interfaces.C.unsigned_char;
      sequence      : Interfaces.C.unsigned_short;
    end record
    with convention => c;

    header : XKB_Event_Header;
    for header'address use evt_ptr;
    pragma import (ada, header);
  begin
    case header.xkb_type is
      when 0 =>
        declare
          new_device_id : constant Interfaces.C.int :=
            xkb_x11_get_core_keyboard_device_id (ctx.conn);
        begin
          if new_device_id /= -1 then
            ctx.xkb_device_id := new_device_id;
            reload_xkb_keymap_state (ctx);
          else
            ctx.xkb_device_id := -1;
            invalidate_xkb_logical_state (ctx);
          end if;
        end;

      when 1 =>
        reload_xkb_keymap_state (ctx);

      when 2 =>
        declare
          state_event : XKB_State_Notify_Event;
          for state_event'address use evt_ptr;
          pragma import (ada, state_event);
        begin
          ctx.xkb_effective_group   := state_event.group;
          ctx.xkb_group_state_known := True;
        end;

      when others =>
        null;
    end case;
  end handle_xkb_event;

  function handle_raw_event
    (ctx     : Context_Access;
     evt_ptr : System.Address) return Boolean
  is
    use type Guiyom.Display_Channels.Presentation_Key;
    code : Interfaces.C.unsigned_char;
    raw : XCB_API.Generic_Event_T;
    for raw'Address use evt_ptr;
    pragma Import (Ada, raw);
    synthetic : constant Boolean := (raw.response_type and 16#80#) /= 0;
  begin
    if ctx.fail_next_raw_event_for_test then
      ctx.fail_next_raw_event_for_test := False;
      raise Program_Error with
        "Guiyom.Display.XCB.Tester: injected raw event failure";
    end if;

    if ctx.raw_event_count_for_test < Natural'last then
      ctx.raw_event_count_for_test := ctx.raw_event_count_for_test + 1;
    end if;

    code := xcb_event_code (evt_ptr);

    if ctx.has_pending_key_release then
      if code = XCB_API.XCB_KEY_PRESS and then
         (ctx.ordinary_owner.phase = No_Ordinary_Owner or else not synthetic)
      then
        declare
          key_ev : XCB_API.Key_Press_Event_T;
          for key_ev'address use evt_ptr;
          pragma import (ada, key_ev);
        begin
          if is_synthetic_autorepeat_pair
               (ctx.pending_key_release, key_ev) and then
             ctx.pending_key_release.ownership = ctx.ordinary_owner.key and then
             ctx.pending_key_release.ownership_revision = ctx.ordinary_owner.revision
          then
            if not synthetic and then ctx.ordinary_menu_enabled_for_test and then
               ctx.ordinary_owner.phase /= No_Ordinary_Owner and then
               ctx.legacy_repeat_filtered_count_for_test < Natural'Last
            then
              ctx.legacy_repeat_filtered_count_for_test :=
                ctx.legacy_repeat_filtered_count_for_test + 1;
            end if;
            ctx.has_pending_key_release := False;
            ctx.pending_key_release     := (others => <>);
          else
            flush_pending_key_release (ctx);
            if Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
                 (ctx.staged_events)
            then
              return False;
            end if;
          end if;
        end;
      else
        flush_pending_key_release (ctx);
        if Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
             (ctx.staged_events)
        then
          return False;
        end if;
      end if;
    end if;

    if ctx.ordinary_owner.phase /= No_Ordinary_Owner and then synthetic and then
       code in XCB_API.XCB_KEY_PRESS | XCB_API.XCB_KEY_RELEASE |
         XCB_API.XCB_BUTTON_PRESS | XCB_API.XCB_BUTTON_RELEASE
    then
      -- XSendEvent is not evidence of physical ownership/debt. XTEST-generated
      -- server events do not carry this synthetic bit and remain eligible.
      return True;
    end if;

    if ctx.clipboard_xfixes_supported and then
       code = ctx.clipboard_xfixes_event_base
    then
      handle_clipboard_xfixes_notify (ctx.all, evt_ptr);
      return True;
    end if;

    if ctx.xkb_events_selected and then code = ctx.xkb_base_event then
      handle_xkb_event (ctx, evt_ptr);
      if ctx.ordinary_owner.phase = Active_Ordinary and then
         ctx.ordinary_owner.keyboard_grabbed and then
         (ctx.xkb_st = System.NULL_ADDRESS or else not ctx.xkb_group_state_known or else
          not ctx.xkb_events_selected)
      then
        ordinary_cancel (ctx, Guiyom.Display_Channels.Native_Unavailable);
      end if;
      return True;
    end if;

    case code is
      when 0 =>
        handle_xcb_error (ctx, evt_ptr);

      when XCB_API.XCB_MOTION_NOTIFY =>
        handle_motion_notify (ctx, evt_ptr);

      when XCB_API.XCB_ENTER_NOTIFY =>
        handle_crossing_notify (ctx, evt_ptr, Guiyom.Events.Mouse_Enter);

      when XCB_API.XCB_LEAVE_NOTIFY =>
        handle_crossing_notify (ctx, evt_ptr, Guiyom.Events.Mouse_Leave);

      when 2 | 3 =>
        handle_key_event (ctx, evt_ptr, code);

      when XCB_API.XCB_CONFIGURE_NOTIFY =>
        handle_configure_notify (ctx, evt_ptr);

      when XCB_API.XCB_PROPERTY_NOTIFY =>
        handle_property_notify (ctx, evt_ptr);

      when XCB_API.XCB_SELECTION_REQUEST =>
        handle_clipboard_selection_request (ctx.all, evt_ptr);

      when XCB_API.XCB_SELECTION_NOTIFY =>
        handle_clipboard_selection_notify (ctx.all, evt_ptr);

      when XCB_API.XCB_SELECTION_CLEAR =>
        null;

      when XCB_API.XCB_MAP_NOTIFY =>
        handle_map_notify (ctx, evt_ptr);

      when XCB_API.XCB_EXPOSE =>
        handle_expose (ctx, evt_ptr);

      when XCB_API.XCB_BUTTON_PRESS | XCB_API.XCB_BUTTON_RELEASE =>
        handle_button_event (ctx, evt_ptr, code);

      when XCB_API.XCB_FOCUS_IN | XCB_API.XCB_FOCUS_OUT =>
        handle_focus_event (ctx, evt_ptr, code);

      when XCB_API.XCB_DESTROY_NOTIFY =>
        handle_destroy_notify (ctx, evt_ptr);

      when XCB_API.XCB_CLIENT_MESSAGE =>
        handle_client_message (ctx, evt_ptr);

      when others =>
        null;
    end case;

    return True;
  end handle_raw_event;

  procedure release_polled_event
    (ctx     : Context_Access;
     evt_ptr : System.Address) is
  begin
    XCB_API.free (evt_ptr);
    ctx.polled_event_free_count_for_test :=
      ctx.polled_event_free_count_for_test + 1;
  end release_polled_event;

  procedure process_polled_event
    (ctx                : Context_Access;
     evt_ptr            : System.Address;
     catch_event_errors : Boolean) is
  begin
    begin
      if not handle_raw_event (ctx, evt_ptr) then
        if ctx.pending_raw_event /= System.NULL_ADDRESS then
          raise Program_Error with
            "XCB Display: more than one raw event retained by backpressure";
        end if;

        ctx.pending_raw_event := evt_ptr;
        return;
      end if;
    exception
      when e : others =>
        release_polled_event (ctx, evt_ptr);

        if catch_event_errors then
          Ada.Text_IO.put_line
            ("Display Error: Exception in on_xcb_event: " &
             Ada.Exceptions.exception_information (e));
          return;
        else
          raise;
        end if;
    end;

    release_polled_event (ctx, evt_ptr);
  end process_polled_event;

  function native_event_ingress_blocked
    (ctx : Context_Access) return Boolean is
  begin
    return ctx.pending_raw_event /= System.NULL_ADDRESS or else
      ctx.staged_events.has_pending_resize or else
      Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
        (ctx.staged_events);
  end native_event_ingress_blocked;

  procedure open_pending_anchor_input (ctx : Context_Access) is
  begin
    ctx.pool_mutex.lock;
    for state of ctx.surface_scale_states loop
      if state.anchor_input_pending then
        state.anchor_input_gated := state.anchor_input_pending_revision /= 0;
        state.anchor_input_revision := state.anchor_input_pending_revision;
        state.anchor_input_pending_revision := 0;
        state.anchor_input_pending := False;
      end if;
    end loop;
    ctx.pool_mutex.unlock;
    ctx.anchor_input_barrier_pending := False;
    ctx.ordinary_owner.readthrough_pending := False;
  end open_pending_anchor_input;

  procedure poll_xcb_events
    (ctx                 : Context_Access;
     catch_event_errors  : Boolean;
     clear_flush_failure : Boolean)
  is
    evt_ptr : System.Address;
    barrier_events : Natural := 0;
    owner_events : Natural := 0;
    reached_boundary : Boolean := False;
    -- Reuse existing wake/watch fairness while an ordinary grab owns input.
    -- Exhaustion is an opportunity boundary, never proof of drained input.
    MAX_BARRIER_EVENTS : constant := 64;
    retained_scale_resize : constant Boolean :=
      ctx.native_event_delivery_pending and then
      ctx.staged_events.has_pending_resize;
  begin
    service_ordinary_owner (ctx);
    flush_staged_xcb_events (ctx, clear_flush_failure);
    if retained_scale_resize and then
       not ctx.staged_events.has_pending_resize and then
       ctx.scale_transition_active and then
       not ctx.shutdown_requested
    then
      ctx.send_wake_up_signal;
    end if;
    if Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
         (ctx.staged_events)
    then
      ctx.native_event_ingress_blocked := True;
      return;
    end if;

    if ctx.pending_raw_event /= System.NULL_ADDRESS then
      evt_ptr               := ctx.pending_raw_event;
      ctx.pending_raw_event := System.NULL_ADDRESS;
      process_polled_event
        (ctx                => ctx,
         evt_ptr            => evt_ptr,
         catch_event_errors => catch_event_errors);

      if native_event_ingress_blocked (ctx) then
        ctx.native_event_ingress_blocked := True;
        return;
      end if;
    end if;

    loop
      if ctx.ordinary_owner.phase /= No_Ordinary_Owner and then
         owner_events = MAX_BARRIER_EVENTS
      then
        ctx.send_wake_up_signal;
        exit;
      end if;
      if ctx.anchor_input_barrier_pending then
        if barrier_events = MAX_BARRIER_EVENTS then
          ctx.send_wake_up_signal;
          exit;
        end if;
        evt_ptr := XCB_API.xcb_poll_for_queued_event (ctx.conn);
        if evt_ptr = System.NULL_ADDRESS then
          -- Autorepeat staging belongs before the read-through boundary too.
          -- Never relabel a delayed release after opening the new authority.
          flush_pending_key_release (ctx);
          flush_staged_xcb_events (ctx, clear_flush_failure);
          if native_event_ingress_blocked (ctx) then exit; end if;
          if ctx.shutdown_requested or else
             XCB_API.xcb_connection_has_error (ctx.conn) /= 0 or else
             ctx.get_terminal_failure.valid
          then
            ctx.native_event_ingress_blocked := True;
            return;
          end if;
          -- Legacy release settlement can perform a reply-producing query.
          -- Drain anything it read before opening semantic presentation input.
          evt_ptr := XCB_API.xcb_poll_for_queued_event (ctx.conn);
          if evt_ptr = System.NULL_ADDRESS then
            open_pending_anchor_input (ctx);
            evt_ptr := XCB_API.xcb_poll_for_event (ctx.conn);
          else
            barrier_events := barrier_events + 1;
          end if;
        else
          barrier_events := barrier_events + 1;
        end if;
      else
        evt_ptr := XCB_API.xcb_poll_for_event (ctx.conn);
      end if;

      if evt_ptr = System.NULL_ADDRESS then
        flush_pending_key_release (ctx);
        flush_staged_xcb_events (ctx, clear_flush_failure);
        if native_event_ingress_blocked (ctx) then exit; end if;
        evt_ptr := XCB_API.xcb_poll_for_queued_event (ctx.conn);
        if evt_ptr = System.NULL_ADDRESS then
          reached_boundary := True;
          exit;
        end if;
      end if;

      if ctx.ordinary_owner.phase /= No_Ordinary_Owner then
        owner_events := owner_events + 1;
      end if;
      process_polled_event
        (ctx                => ctx,
         evt_ptr            => evt_ptr,
         catch_event_errors => catch_event_errors);

      exit when native_event_ingress_blocked (ctx);
    end loop;

    ctx.native_event_ingress_blocked := native_event_ingress_blocked (ctx);
    if reached_boundary and then ctx.pending_raw_event = System.NULL_ADDRESS then
      clear_geometry_query_floors(ctx);
    end if;
    service_ordinary_owner (ctx, at_ingress_boundary => reached_boundary);
  end poll_xcb_events;

  procedure process_crossing_event
    (ctx    : Context_Access;
     xid    : Interfaces.C.unsigned;
     kind   : Crossing_Event_Type;
     queued : out Boolean)
  is
    target_handle : constant Guiyom.Window_Handle :=
                      resolve_xid_handle (ctx, xid);
    ev            : Guiyom.Events.Event;
  begin
    if target_handle = Guiyom.NULL_WINDOW_HANDLE then
      queued := False;
      return;
    end if;

    ev := Guiyom.Protocol.Events.make_native_crossing_event
      (kind, target_handle);

    process_discrete_event (ctx, ev, queued);
  end process_crossing_event;

  procedure process_pointer_projection_request_for_test
    (ctx : not null Context_Access)
  is
    request        : Pointer_Projection_Test_Request;
    found          : Boolean := False;
    surface_queued : Boolean := False;
    first_queued   : Boolean := False;
    second_queued  : Boolean := False;
    scale          : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
    scale_ready    : Boolean := False;
    physical_x     : Guiyom.Physical_Coord := 0;
    physical_y     : Guiyom.Physical_Coord := 0;
    admitted       : Boolean := False;

    function to_native_short
      (value : Guiyom.Physical_Coord) return Interfaces.C.short is
    begin
      if value < Guiyom.Physical_Coord(Interfaces.C.short'first) or else
         value > Guiyom.Physical_Coord(Interfaces.C.short'last)
      then
        raise Constraint_Error with
          "XCB pointer projection fixture coordinate exceeds native short";
      end if;
      return Interfaces.C.short(value);
    end to_native_short;
  begin
    if not ctx.pointer_projection_request_pending_for_test then
      return;
    end if;

    ctx.pointer_projection_request_pending_for_test := False;
    ctx.pointer_projection_probe_state.take (request, found);
    if not found then
      return;
    end if;

    -- Event_Staging has one backend-task writer. If an earlier native
    -- observation is retained by bounded backpressure, complete this probe as
    -- not admitted and let the fixture drain/retry.
    if ctx.native_event_ingress_blocked or else
       ctx.native_event_delivery_pending
    then
      ctx.pointer_projection_probe_state.complete (False);
      return;
    end if;

    if request.handle = Guiyom.NULL_WINDOW_HANDLE then
      raise Program_Error with
        "XCB pointer projection fixture requires a Window handle";
    end if;

    scale_ready := ctx.capture_surface_observation_scale
      (request.handle, scale);
    if request.prime_surface and then not scale_ready then
      if request.surface_width = 0 or else request.surface_height = 0 then
        raise Program_Error with
          "XCB pointer projection fixture requires a positive Surface size";
      end if;

      process_configure_event
        (ctx           => ctx,
         xid           => request.xid,
         width         => request.surface_width,
         height        => request.surface_height,
         full_sequence => 1,
         queued        => surface_queued);
      if not surface_queued then
        ctx.pointer_projection_probe_state.complete (False);
        return;
      end if;

      scale_ready :=
        ctx.capture_surface_observation_scale (request.handle, scale);
    end if;

    if not scale_ready then
      ctx.pointer_projection_probe_state.complete (False);
      return;
    end if;

    physical_x := Guiyom.to_physical_nearest (request.logical_x, scale);
    physical_y := Guiyom.to_physical_nearest (request.logical_y, scale);

    case request.kind is
      when Pointer_Motion_Then_Enter =>
        process_motion_event
          (ctx       => ctx,
           xid       => request.xid,
           x         => to_native_short (physical_x),
           y         => to_native_short (physical_y),
           timestamp => 1,
           queued    => first_queued);
        if first_queued then
          process_crossing_event
            (ctx    => ctx,
             xid    => request.xid,
             kind   => Guiyom.Events.Mouse_Enter,
             queued => second_queued);
        end if;

        admitted := first_queued and then
          (second_queued or else ctx.native_event_delivery_pending);

      when Pointer_Left_Button_Press =>
        process_button_event
          (ctx       => ctx,
           xid       => request.xid,
           x         => to_native_short (physical_x),
           y         => to_native_short (physical_y),
           detail    => 1,
           timestamp => 2,
           code      => Guiyom.Bindings.XCB.XCB_BUTTON_PRESS,
           raw_state => 0,
           queued    => first_queued);

        admitted := first_queued or else ctx.native_event_delivery_pending;
    end case;

    ctx.pointer_projection_probe_state.complete (admitted);
  exception
    when others =>
      ctx.pointer_projection_probe_state.complete (False);
      raise;
  end process_pointer_projection_request_for_test;

  function on_command_event
    (source    : System.Address;
     fd        : Clair.IO.Descriptor;
     events    : Interfaces.C.unsigned;
     user_data : System.Address) return Clair.Status.Code
  is
    pragma unreferenced (source, fd, events);
    function to_task_data is new Ada.Unchecked_Conversion
      (System.Address, Task_Data_Access);

    t_data : constant Task_Data_Access := to_task_data (user_data);
    ctx    : constant Context_Access   := t_data.ctx;
    status : Clair.Status.Code;
  begin
    begin
      status := Guiyom.Display_Commands.Channel.consume_wakeup
        (ctx.channels.control_consumer.all);
      if status = Clair.Status.OK then
        service_ordinary_owner (ctx);
        process_control_queue (ctx);
        service_ordinary_owner (ctx);
        if ctx.recovery_retirement_state_for_test = 1 then
          begin
            retire_native_for_recovery_test
              (ctx.all, ctx.recovery_retirement_handle_for_test);
            ctx.recovery_retirement_state_for_test := 2;
          exception when error : others =>
            Ada.Exceptions.Save_Occurrence
              (ctx.recovery_retirement_error_for_test, error);
            ctx.shutdown_requested := True;
            publish_terminal_failure(ctx, 1);
            ctx.recovery_retirement_state_for_test := -1;
          end;
        end if;
        if ctx.pointer_projection_request_pending_for_test then
          process_pointer_projection_request_for_test (ctx);
        end if;
        Guiyom.Display.Clipboard.process_pending (ctx.all);
        ctx.process_pending_presents;
        if ctx.has_deferred_resources then
          ctx.cleanup_deferred_resources;
        end if;
        if not ctx.shutdown_requested then
          process_scale_transition_batch (ctx);
        end if;
        poll_xcb_events
          (ctx                 => ctx,
           catch_event_errors  => True,
           clear_flush_failure => False);
      else
        Clair.Log.error ("XCB Display: command wakeup consume failed");
      end if;
    exception
      when e : others =>
        Ada.Text_IO.put_line
          ("Display Critical Error: on_command_event failed - " &
           Ada.Exceptions.exception_information (e));
    end;

    if ctx.executor_fatal_requested_for_test then
      return Clair.Event_Loop.quit (t_data.task_loop.all);
    end if;

    if ctx.backend_loop_failure_requested_for_test then
      ctx.backend_loop_failure_requested_for_test := False;
      return Clair.Status.CALLBACK_FAILED;
    end if;

    if ctx.shutdown_requested then
      return Clair.Event_Loop.quit (t_data.task_loop.all);
    end if;

    ctx.flush_pending_events;
    status := synchronize_xcb_watch (t_data);
    if status /= Clair.Status.OK then
      Clair.Log.error ("XCB Display: failed to rearm native input watch");
    end if;
    return status;
  end on_command_event;

  function on_xcb_event
    (source    : System.Address;
     fd        : Clair.IO.Descriptor;
     events    : Interfaces.C.unsigned;
     user_data : System.Address) return Clair.Status.Code
  is
    pragma unreferenced (source, fd, events);
    function to_task_data is new Ada.Unchecked_Conversion
      (System.Address, Task_Data_Access);

    task_data : constant Task_Data_Access := to_task_data (user_data);
    ctx       : constant Context_Access   := task_data.ctx;
    status    : Clair.Status.Code;
  begin
    if ctx.xcb_watch_callback_count_for_test < Natural'last then
      ctx.xcb_watch_callback_count_for_test :=
        ctx.xcb_watch_callback_count_for_test + 1;
    end if;

    poll_xcb_events
      (ctx                 => ctx,
       catch_event_errors  => True,
       clear_flush_failure => False);
    -- xcb_poll_for_event returns null both for an empty queue and for a
    -- disconnected server. On a native FD wakeup, explicitly distinguish
    -- terminal transport loss; otherwise a dead socket can remain an active
    -- event-loop watch without ever reaching Session recovery.
    if XCB_API.xcb_connection_has_error (ctx.conn) /= 0 then
      publish_terminal_failure (ctx, 5);
      return Clair.Status.CALLBACK_FAILED;
    end if;
    ctx.flush_pending_events;

    status := synchronize_xcb_watch (task_data);
    if status /= Clair.Status.OK then
      Clair.Log.error ("XCB Display: failed to synchronize native input watch");
    end if;
    return status;
  end on_xcb_event;

  function on_io
    (source  : access constant Clair.Event_Loop.Source_Handle;
     fd      : Clair.IO.Descriptor;
     events  : Clair.Event_Loop.Event_Mask;
     context : System.Address) return Clair.Status.Code
  is
    pragma unreferenced (source);
    handler : constant Backend_IO_Handler_Access :=
      to_backend_io_handler (context);
    native_events : constant Interfaces.C.unsigned :=
      Interfaces.C.unsigned(events);
  begin
    if handler = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    case handler.kind is
      when XCB_Event_Watch =>
        return on_xcb_event
          (System.NULL_ADDRESS, fd, native_events, handler.user_data);
      when Command_Watch =>
        return on_command_event
          (System.NULL_ADDRESS, fd, native_events, handler.user_data);
    end case;
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end on_io;

  task body Backend_Task is
    ctx        : constant Context_Access := to_ctx_ptr (parent.all'address);
    local_loop : aliased Clair.Event_Loop.Context;
    watch_xcb : aliased Clair.Event_Loop.Source_Handle :=
      Clair.Event_Loop.NULL_SOURCE;
    watch_cmd : Clair.Event_Loop.Source_Handle := Clair.Event_Loop.NULL_SOURCE;
    task_data : aliased Task_Data_Record := (others => <>);
    xcb_handler     : aliased Backend_IO_Handler;
    command_handler : aliased Backend_IO_Handler;
    startup_success : Boolean := False;
    loop_initialized : Boolean := False;
    watch_xcb_added  : aliased Boolean := False;
    watch_cmd_added  : Boolean := False;

    cleanup_initial_pass_done : Boolean := False;
    exit_barrier : Backend_Exit_Test_Barrier_Access := null;

    procedure wait_for_test_exit is
    begin
      if exit_barrier /= null then
        exit_barrier.entered := True;
        while not exit_barrier.release_requested loop
          delay 0.001;
        end loop;
      end if;
    end wait_for_test_exit;

    procedure cleanup_event_loop is
    begin
      -- Clair source cleanup remains owned by this task until its finalization
      -- succeeds. Once finalize has entered Cleanup_Pending, only finalize
      -- can retry cleanup; remove requires an Active context.
      if not cleanup_initial_pass_done then
        if watch_cmd_added then
          declare
            status : constant Clair.Status.Code :=
              Clair.Event_Loop.remove (local_loop, watch_cmd);
          begin
            if status = Clair.Status.OK then
              watch_cmd_added := False;
            else
              Clair.Log.error ("XCB Display: failed to remove command watch");
            end if;
          end;
        end if;

        if watch_xcb_added then
          declare
            status : constant Clair.Status.Code :=
              Clair.Event_Loop.remove (local_loop, watch_xcb);
          begin
            if status = Clair.Status.OK then
              watch_xcb_added := False;
            else
              Clair.Log.error ("XCB Display: failed to remove XCB watch");
            end if;
          end;
        end if;
        cleanup_initial_pass_done := True;
      end if;

      if loop_initialized then
        declare
          status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (local_loop);
        begin
          ctx.cleanup_finalize_ok_for_test := status = Clair.Status.OK;
          if status = Clair.Status.OK then
            loop_initialized := False;
            watch_cmd_added := False;
            watch_xcb_added := False;
            ctx.event_loop_cleanup_complete := True;
          else
            Clair.Log.error ("XCB Display: event loop finalize failed");
            publish_terminal_failure (ctx, 4);
          end if;
        end;
      end if;
      if not loop_initialized and then not watch_cmd_added and then
         not watch_xcb_added
      then
        ctx.event_loop_cleanup_complete := True;
      end if;
      ctx.cleanup_finish_seen_for_test := True;
    exception
      when others =>
        publish_terminal_failure (ctx, 4);
        ctx.cleanup_finish_seen_for_test := True;
    end cleanup_event_loop;

  begin
    accept start;

    begin
      declare
        status : constant Clair.Status.Code :=
          Clair.Event_Loop.initialize (local_loop);
      begin
        if status /= Clair.Status.OK then
          raise Program_Error with "XCB Display: event loop init failed";
        end if;
      end;
      loop_initialized := True;

      task_data.ctx             := ctx;
      task_data.task_loop       := local_loop'unchecked_access;
      task_data.xcb_watch       := watch_xcb'unchecked_access;
      task_data.xcb_watch_added := watch_xcb_added'unchecked_access;
      task_data.xcb_handler     := xcb_handler'unchecked_access;

      xcb_handler.kind          := XCB_Event_Watch;
      xcb_handler.user_data     := task_data'address;
      command_handler.kind      := Command_Watch;
      command_handler.user_data := task_data'address;

      declare
        status : constant Clair.Status.Code :=
          Clair.Event_Loop.add_watch
        (self             => local_loop,
         fd               => Clair.IO.Descriptor
                               (XCB_API.xcb_get_file_descriptor (ctx.conn)),
         events           => Clair.Event_Loop.EVENT_INPUT,
         callback         => on_io'access,
         callback_context => xcb_handler'address,
         source           => watch_xcb);
      begin
        if status /= Clair.Status.OK then
          raise Program_Error with "XCB Display: failed to add XCB watch";
        end if;
      end;
      watch_xcb_added := True;

      declare
        status : constant Clair.Status.Code :=
          Clair.Event_Loop.add_watch
        (self             => local_loop,
         fd               => Guiyom.Display_Commands.Channel.get_event_fd
                               (Parent.channels.control_consumer.all),
         events           => Clair.Event_Loop.EVENT_INPUT,
         callback         => on_io'access,
         callback_context => command_handler'address,
         source           => watch_cmd);
      begin
        if status /= Clair.Status.OK then
          raise Program_Error with "XCB Display: failed to add command watch";
        end if;
      end;
      watch_cmd_added := True;

      if ctx.startup_after_watches_fatal_for_test then
        ctx.startup_after_watches_fatal_for_test := False;
        raise Program_Error with "injected XCB startup fatal after watches";
      end if;

      startup_success := True;
    exception
      when e : others =>
        ctx.backend_task_crash_count := ctx.backend_task_crash_count + 1;
        publish_terminal_failure (ctx, 2);

        Ada.Text_IO.put_line
          ("Backend_Task Crash: " &
           Ada.Exceptions.exception_information (e));

        cleanup_event_loop;
    end;

    accept started (success : out Boolean) do
      success := startup_success;
    end started;

    if startup_success then
      declare
        status : constant Clair.Status.Code :=
          Clair.Event_Loop.run (local_loop);
      begin
        if status /= Clair.Status.OK then
          publish_terminal_failure (ctx, 3);
          Clair.Log.error ("XCB Display: event loop exited with error status");
          ctx.backend_loop_error_seen_for_test := True;
        end if;
      end;

      if ctx.has_deferred_resources then
        ctx.cleanup_deferred_resources;
      end if;

      if ctx.executor_fatal_requested_for_test then
        ctx.executor_fatal_requested_for_test := False;
        raise Program_Error with "injected XCB backend owner fatal";
      end if;

      cleanup_event_loop;
    end if;

    if startup_success or else not ctx.event_loop_cleanup_complete then
      loop
        accept stop (safe_to_release : out Boolean) do
          if not ctx.event_loop_cleanup_complete then
            cleanup_event_loop;
          end if;
          safe_to_release := ctx.event_loop_cleanup_complete;
          exit_barrier := ctx.exit_barrier_for_test;
          ctx.exit_barrier_for_test := null;
        end stop;
        wait_for_test_exit;
        exit when ctx.event_loop_cleanup_complete;
      end loop;
    end if;
    if exit_barrier /= null then
      exit_barrier.completed := True;
    end if;

  exception
    when e : others =>
      ctx.backend_task_crash_count := ctx.backend_task_crash_count + 1;
      publish_terminal_failure (ctx, 2);

      Ada.Text_IO.put_line
        ("Backend_Task Crash: " &
         Ada.Exceptions.exception_information (e));

      cleanup_event_loop;
      if not ctx.event_loop_cleanup_complete then
        -- Keep this rendezvous in the task body: callbacks still borrow its
        -- local handler records and Ada forbids accept in nested subprograms.
        loop
          accept stop (safe_to_release : out Boolean) do
            cleanup_event_loop;
            safe_to_release := ctx.event_loop_cleanup_complete;
          end stop;
          exit when ctx.event_loop_cleanup_complete;
        end loop;
      end if;
  end Backend_Task;

  -----------------------------------------------------------------------------
  --  Backend lifecycle helpers
  -----------------------------------------------------------------------------
  procedure connect_xcb (self : in out Context)
  is
    screen_num : aliased Interfaces.C.int := 0;
    screen     : XCB_API.Screen_Access;
  begin
    if self.conn /= XCB_API.NULL_CONNECTION then
      return;
    end if;

    self.conn := XCB_API.xcb_connect
                   (Interfaces.C.Strings.Null_Ptr, screen_num'access);

    if self.conn = System.NULL_ADDRESS or else
       XCB_API.xcb_connection_has_error (self.conn) /= 0
    then
      declare
        err_code : constant Interfaces.C.int
                 := (if self.conn = System.NULL_ADDRESS then 1
                     else XCB_API.xcb_connection_has_error (self.conn));
        err_msg  : constant String
                 := (case err_code is
                       when 1 => "XCB_CONN_ERROR",
                       when 2 => "XCB_CONN_CLOSED_EXT_EXTENSION",
                       when 3 => "XCB_CONN_CLOSED_MEM_INSUFFICIENT",
                       when 4 => "XCB_CONN_CLOSED_REQ_LEN_EXCEED",
                       when 5 => "XCB_CONN_CLOSED_PARSE_ERR",
                       when 6 => "XCB_CONN_CLOSED_INVALID_SCREEN",
                       when others => "Unknown XCB error");
      begin
        if self.conn /= System.NULL_ADDRESS then
          XCB_API.xcb_disconnect (self.conn);
          self.conn := XCB_API.NULL_CONNECTION;
        end if;

        raise Invalid_Connection with
          "Guiyom Display: Failed to connect to X Server. " &
          "Code:" & err_code'image & " - " & err_msg;
      end;
    end if;

    screen := get_screen (self.conn, screen_num);
    if screen = null or else screen.root = 0 then
      XCB_API.xcb_disconnect (self.conn);
      self.conn := XCB_API.NULL_CONNECTION;
      raise Invalid_Connection with
        "Guiyom Display: selected X screen is unavailable";
    end if;

    self.screen_number := screen_num;
    self.root_window   := screen.root;
  end connect_xcb;

  function xsettings_selection_name (screen_number : Interfaces.C.int)
  return String
  is
    image : constant String := Interfaces.C.int'image (screen_number);
    first : constant Positive :=
      (if image (image'first) = ' ' then image'first + 1
       else image'first);
  begin
    return "_XSETTINGS_S" & image (first .. image'last);
  end xsettings_selection_name;

  procedure initialize_initial_scale (self : in out Context) is
  begin
    self.pool_mutex.lock;
    begin
      self.scales := Guiyom.DEFAULT_SCALE;
      self.initial_display_scale_source :=
        Initial_Display_Scale_Default_Fallback;
      self.initial_font_scale_source := Initial_Font_Scale_Default_Fallback;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
    self.xsettings_selection_atom := intern_atom_sync
      (self.conn, xsettings_selection_name (self.screen_number));
    self.xsettings_settings_atom :=
      intern_atom_sync (self.conn, "_XSETTINGS_SETTINGS");
    self.xsettings_manager_atom := intern_atom_sync (self.conn, "MANAGER");

    if not try_select_xsettings_events
      (self, self.root_window, XCB_API.XCB_EVENT_MASK_STRUCTURE_NOTIFY)
    then
      Clair.Log.warning ("XCB Display: XSETTINGS manager tracking unavailable");
    end if;

    refresh_xsettings_manager (self, initial => True);
  end initialize_initial_scale;

  procedure initialize_xkb (self : in out Context) is
  begin
    self.xkb_ctx := xkb_context_new (0);

    if self.xkb_ctx = System.NULL_ADDRESS then
      if self.force_legacy_autorepeat_for_test then
        raise Program_Error with "Private legacy test requires XKB context";
      end if;
      return;
    end if;

    declare
      maj : aliased Interfaces.C.unsigned_short;
      min : aliased Interfaces.C.unsigned_short;
      ev  : aliased Interfaces.C.unsigned_char;
      err : aliased Interfaces.C.unsigned_char;
      ret      : Interfaces.C.int;
    begin
      ret := xkb_x11_setup_xkb_extension
               (self.conn, 1, 0, 0, maj'access, min'access, ev'access,
                err'access);

      if ret = 0 then
        if self.force_legacy_autorepeat_for_test then
          raise Program_Error with "Private legacy test requires XKB extension";
        end if;
        return;
      end if;

      self.xkb_base_event        := ev;
      self.xkb_events_selected   := select_xkb_events (self.conn);
      declare
        confirmed : constant Boolean := request_detectable_autorepeat
          (self.conn, enable => not self.force_legacy_autorepeat_for_test);
      begin
        if self.force_legacy_autorepeat_for_test and then not confirmed then
          raise Program_Error with "Private legacy autorepeat request unconfirmed";
        end if;
        self.detectable_autorepeat :=
          confirmed and then not self.force_legacy_autorepeat_for_test;
      end;

      self.xkb_device_id := xkb_x11_get_core_keyboard_device_id (self.conn);

      if self.xkb_device_id = -1 then
        return;
      end if;

      self.xkb_map := xkb_x11_keymap_new_from_device
                        (self.xkb_ctx, self.conn, self.xkb_device_id, 0);

      if self.xkb_map /= System.NULL_ADDRESS then
        self.xkb_st := xkb_x11_state_new_from_device
                         (self.xkb_map, self.conn, self.xkb_device_id);
        if self.xkb_st /= System.NULL_ADDRESS then
          refresh_xkb_group_state (self'unchecked_access);
          seed_alt_tracking (self'unchecked_access);
        end if;
      end if;
    end;
  end initialize_xkb;

  procedure finalize_xkb (self : in out Context) is
  begin
    self.xkb_base_event          := 0;
    self.xkb_events_selected     := False;
    self.detectable_autorepeat   := False;
    self.has_pending_key_release := False;
    self.pending_key_release     := (others => <>);
    self.alt_state_known         := False;
    self.alt_held_keys           := [others => 0];
    self.xkb_group_state_known   := False;
    self.xkb_effective_group     := 0;

    if self.xkb_st /= System.NULL_ADDRESS then
      xkb_state_unref (self.xkb_st);
      self.xkb_st := System.NULL_ADDRESS;
    end if;

    if self.xkb_map /= System.NULL_ADDRESS then
      xkb_keymap_unref (self.xkb_map);
      self.xkb_map := System.NULL_ADDRESS;
    end if;

    if self.xkb_ctx /= System.NULL_ADDRESS then
      xkb_context_unref (self.xkb_ctx);
      self.xkb_ctx := System.NULL_ADDRESS;
    end if;
  end finalize_xkb;

  procedure initialize_xsync (self : in out Context)
  is
    required_major : constant Interfaces.C.unsigned_char := 3;
    required_minor : constant Interfaces.C.unsigned_char := 0;
    extension      : XCB_API.Query_Extension_Reply_Access;
    cookie         : XCB_API.xcb_sync_initialize_cookie_t;
    reply          : XCB_API.xcb_sync_initialize_reply_access := null;
    error_address  : aliased System.Address := System.NULL_ADDRESS;
  begin
    self.sync_supported := False;
    extension           := XCB_API.xcb_get_extension_data
      (self.conn, XCB_API.xcb_sync_id'access);

    if extension = null then
      if XCB_API.xcb_connection_has_error (self.conn) /= 0 then
        raise Invalid_Connection with
          "Guiyom Display: X SYNC query lost the X connection";
      end if;
      return;
    elsif extension.present = 0 then
      return;
    end if;

    -- Guiyom uses only counters, which are part of SYNC 3.0.  Request the
    -- minimum protocol version required by the implementation rather than the
    -- newest version described by the installed client headers.
    cookie := XCB_API.xcb_sync_initialize
      (self.conn, required_major, required_minor);
    reply := XCB_API.xcb_sync_initialize_reply
      (self.conn, cookie, error_address'address);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
      if reply /= null then
        XCB_API.free (reply.all'address);
        reply := null;
      end if;
      Clair.Log.warning ("XCB Display: X SYNC initialization failed");
      return;
    end if;

    if reply = null then
      if XCB_API.xcb_connection_has_error (self.conn) /= 0 then
        raise Invalid_Connection with
          "Guiyom Display: X SYNC initialization lost the X connection";
      end if;

      Clair.Log.warning
        ("XCB Display: X SYNC initialization returned no reply");
      return;
    end if;

    self.sync_supported :=
      reply.major_version > required_major or else
      (reply.major_version = required_major and then
       reply.minor_version >= required_minor);

    if not self.sync_supported then
      Clair.Log.warning ("XCB Display: incompatible X SYNC protocol version");
    end if;

    XCB_API.free (reply.all'address);
    reply := null;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply /= null then
        XCB_API.free (reply.all'address);
      end if;
      raise;
  end initialize_xsync;

  procedure initialize_wm_atoms (self : in out Context) is
    type Atom_Kind is
      (Protocols,
       Delete_Window,
       State,
       State_Modal,
       Skip_Taskbar,
       Skip_Pager,
       Window_Type,
       Utility_Type,
       Active_Window,
       User_Time,
       Workarea,
       Current_Desktop,
       Motif_Hints,
       Sync_Request,
       Sync_Counter);
    function name_of (kind : Atom_Kind) return String is
      (case kind is
         when Protocols => "WM_PROTOCOLS",
         when Delete_Window => "WM_DELETE_WINDOW",
         when State => "_NET_WM_STATE",
         when State_Modal => "_NET_WM_STATE_MODAL",
         when Skip_Taskbar => "_NET_WM_STATE_SKIP_TASKBAR",
         when Skip_Pager => "_NET_WM_STATE_SKIP_PAGER",
         when Window_Type => "_NET_WM_WINDOW_TYPE",
         when Utility_Type => "_NET_WM_WINDOW_TYPE_UTILITY",
         when Active_Window => "_NET_ACTIVE_WINDOW",
         when User_Time => "_NET_WM_USER_TIME",
         when Workarea => "_NET_WORKAREA",
         when Current_Desktop => "_NET_CURRENT_DESKTOP",
         when Motif_Hints => "_MOTIF_WM_HINTS",
         when Sync_Request => "_NET_WM_SYNC_REQUEST",
         when Sync_Counter => "_NET_WM_SYNC_REQUEST_COUNTER");
    last : constant Atom_Kind :=
      (if self.sync_supported then Sync_Counter else Motif_Hints);
    cookies : array (Atom_Kind) of XCB_API.Intern_Atom_Cookie_T;
    atoms : array (Atom_Kind) of Interfaces.C.unsigned := [others => 0];
  begin
    -- These fixed independent requests share one connection.  Issue all before
    -- waiting for replies, instead of forcing a round trip for each atom.
    for kind in Atom_Kind'first .. last loop
      declare
        name : constant String := name_of (kind);
      begin
        cookies(kind) := XCB_API.xcb_intern_atom
          (self.conn, 0, Interfaces.C.unsigned_short(name'length),
           name(name'first)'address);
      end;
    end loop;
    for kind in Atom_Kind'first .. last loop
      atoms(kind) := receive_interned_atom
        (self.conn, cookies(kind), name_of (kind));
    end loop;
    -- Publish only complete results.  A failed receive leaves pending native
    -- replies with the connection, reclaimed by existing startup rollback.
    self.wm_protocols := atoms(Protocols);
    self.wm_delete_window := atoms(Delete_Window);
    self.atom_net_wm_state := atoms(State);
    self.atom_net_wm_state_modal := atoms(State_Modal);
    self.atom_net_wm_state_skip_taskbar := atoms(Skip_Taskbar);
    self.atom_net_wm_state_skip_pager := atoms(Skip_Pager);
    self.atom_net_wm_window_type := atoms(Window_Type);
    self.atom_net_wm_window_type_utility := atoms(Utility_Type);
    self.atom_net_active_window := atoms(Active_Window);
    self.atom_net_wm_user_time := atoms(User_Time);
    self.atom_net_workarea := atoms(Workarea);
    self.atom_net_current_desktop := atoms(Current_Desktop);
    self.atom_motif_wm_hints := atoms(Motif_Hints);
    self.atom_net_wm_sync_request := atoms(Sync_Request);
    self.atom_net_wm_sync_request_counter := atoms(Sync_Counter);
  end initialize_wm_atoms;

  procedure start_backend_task (self : in out Context)
  is
    startup_success : Boolean := False;
  begin
    if self.backend /= null then
      raise Program_Error with "XCB backend task is already owned";
    end if;

    self.event_loop_cleanup_complete := False;
    self.backend := new Backend_Task (self'unchecked_access);
    self.backend.start;
    self.backend.started (startup_success);

    if not startup_success then
      -- The task can fail during its startup due to an internal contract
      -- fault as well as an external outage. Without a typed native cause,
      -- retrying would conceal a potentially invalid owner/teardown state.
      raise Program_Error with "Guiyom: Backend_Task startup failed.";
    end if;
  end start_backend_task;

  procedure stop_backend_task (self : in out Context)
  is
    procedure free_backend is new Ada.Unchecked_Deallocation
      (Backend_Task, Backend_Task_Access);
    safe_to_release : Boolean := False;
  begin
    if self.backend = null then
      return;
    end if;

    if not self.backend'terminated then
      self.request_shutdown;
      self.send_wake_up_signal;
      self.backend.stop (safe_to_release);
      if not safe_to_release then
        raise Program_Error with
          "XCB backend retained cleanup-pending Event Loop callbacks";
      end if;
    end if;

    -- Do not infer native teardown from an already terminated Ada task.
    if not self.event_loop_cleanup_complete then
      raise Program_Error with "XCB backend callback teardown is unverified";
    end if;

    -- The stop receipt completes native cleanup, not the Ada task body.
    -- Retain both the discriminated task and its Display until termination.
    while not self.backend'terminated loop
      delay 0.001;
    end loop;
    free_backend (self.backend);
    self.backend := null;
  end stop_backend_task;

  procedure close_xcb_connection (self : in out Context) is
  begin
    if self.conn /= XCB_API.NULL_CONNECTION then
      XCB_API.xcb_disconnect (self.conn);
      self.conn := XCB_API.NULL_CONNECTION;
    end if;

    retire_ordinary_transport (self);
    self.screen_number                    := 0;
    self.root_window                      := 0;
    self.xsettings_selection_atom         := 0;
    self.xsettings_settings_atom          := 0;
    self.xsettings_manager_atom           := 0;
    self.xsettings_owner_window           := 0;
    self.sync_supported                   := False;
    self.atom_net_wm_sync_request         := 0;
    self.atom_net_wm_sync_request_counter := 0;
    self.atom_net_workarea                 := 0;
    self.atom_net_current_desktop          := 0;
    self.atom_net_wm_state                 := 0;
    self.atom_net_wm_state_modal           := 0;
    self.atom_net_wm_state_skip_taskbar    := 0;
    self.atom_net_wm_state_skip_pager      := 0;
    self.atom_net_wm_window_type           := 0;
    self.atom_net_wm_window_type_utility   := 0;
    self.atom_net_active_window            := 0;
    self.atom_net_wm_user_time             := 0;
    self.atom_motif_wm_hints               := 0;
    self.scale_transition_active          := False;
    self.scale_transition_next_slot       := 1;
    self.scale_transition_retry_round     := 0;
    self.scale_transition_retry_needed    := False;
    for index in self.surface_scale_states'range loop
      self.surface_scale_states(index) := (others => <>);
    end loop;
  end close_xcb_connection;


  -----------------------------------------------------------------------------
  --  Native window and presentation helpers
  -----------------------------------------------------------------------------
  function to_physical_int
    (logical : Integer;
     scale   : Guiyom.Rational_Scale) return Integer
  is
    num      : constant Interfaces.Integer_64 := scale.numerator;
    den      : constant Interfaces.Integer_64 :=
                 Interfaces.Integer_64(scale.denominator);
    half_den : constant Interfaces.Integer_64 :=
                 Interfaces.Integer_64(den / 2);
    temp     : constant Interfaces.Integer_64 :=
                 Interfaces.Integer_64(logical) * num;
  begin
    if temp >= 0 then
      return Integer((temp + half_den) / den);
    else
      return Integer((temp - half_den) / den);
    end if;
  end to_physical_int;

  function to_physical_pixel
    (self  : Context;
     value : Integer) return Integer is
  begin
    return to_physical_int (value, self.scales.display_scale);
  end to_physical_pixel;

  type XCB_Value_Array is array (1 .. 2) of Interfaces.C.unsigned;
  pragma convention (c, XCB_Value_Array);

  type XCB_Protocols_Array is array (Positive range <>)
    of Interfaces.C.unsigned;
  pragma convention (c, XCB_Protocols_Array);

  type WM_Hint_Words is array (Natural range 0 .. 8)
    of Interfaces.Unsigned_32
  with convention => c;

  WM_HINTS_INPUT_HINT : constant Interfaces.Unsigned_32 := 1;
  WM_HINTS_STATE_HINT : constant Interfaces.Unsigned_32 := 2;
  WM_STATE_NORMAL     : constant Interfaces.Unsigned_32 := 1;

  type Motif_WM_Hint_Words is array (Natural range 0 .. 4)
    of Interfaces.Unsigned_32
  with convention => c;

  MOTIF_WM_HINTS_DECORATIONS : constant Interfaces.Unsigned_32 := 2;

  type WM_Size_Hint_Words is array (Natural range 0 .. 17)
    of Interfaces.Unsigned_32
  with convention => c;

  package Hint_Word_Conversions is new
    System.Address_To_Access_Conversions (WM_Size_Hint_Words);

  procedure raise_on_xcb_error
    (self    : Context;
     cookie  : XCB_API.Void_Cookie_T;
     message : String)
  is
    error : XCB_API.Generic_Error_Access :=
      XCB_API.xcb_request_check (self.conn, cookie);
  begin
    if error /= null then
      declare
        code : constant Interfaces.C.unsigned_char := error.all.error_code;
      begin
        XCB_API.free (error.all'address);
        error := null;
        raise Program_Error with message & " error" & code'image;
      end;
    end if;
  end raise_on_xcb_error;

  function to_native_extent
    (value      : Guiyom.Extent;
     scale      : Guiyom.Rational_Scale;
     allow_zero : Boolean) return Interfaces.C.unsigned_short
  is
    logical  : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(value);
    numerator : constant Interfaces.Integer_64 := scale.numerator;
    denominator : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(scale.denominator);
    half_denominator : constant Interfaces.Integer_64 := denominator / 2;
    product  : Interfaces.Integer_64;
    physical : Interfaces.Integer_64;
  begin
    if numerator <= 0 or else denominator <= 0 then
      raise Program_Error with
        "Guiyom.Display.XCB: invalid display scale for client size";
    end if;

    if logical = 0 then
      if allow_zero then
        return 0;
      end if;

      raise Constraint_Error with
        "Guiyom.Display.XCB: native client extent must be positive";
    end if;

    if logical > Interfaces.Integer_64'last / numerator then
      raise Constraint_Error with
        "Guiyom.Display.XCB: client extent scaling overflow";
    end if;

    product := logical * numerator;
    if product > Interfaces.Integer_64'last - half_denominator then
      raise Constraint_Error with
        "Guiyom.Display.XCB: client extent rounding overflow";
    end if;

    physical := (product + half_denominator) / denominator;
    if physical <= 0 or else
       physical > Interfaces.Integer_64(Interfaces.C.unsigned_short'last)
    then
      raise Constraint_Error with
        "Guiyom.Display.XCB: client extent exceeds native range";
    end if;

    return Interfaces.C.unsigned_short(physical);
  end to_native_extent;

  function to_native_position
    (value : Guiyom.Coord;
     scale : Guiyom.Rational_Scale) return Interfaces.Integer_32
  is
    physical : constant Guiyom.Physical_Coord :=
      Guiyom.to_physical_nearest (value, scale);
  begin
    if physical < Guiyom.Physical_Coord(Interfaces.Integer_32'first) or else
       physical > Guiyom.Physical_Coord(Interfaces.Integer_32'last)
    then
      raise Constraint_Error with
        "Guiyom.Display.XCB: window position exceeds native INT32 range";
    end if;

    return Interfaces.Integer_32(physical);
  end to_native_position;

  function read_size_hints
    (self : Context;
     xid  : Interfaces.C.unsigned) return WM_Size_Hint_Words
  is
    hints        : WM_Size_Hint_Words := [others => 0];
    cookie       : XCB_API.Get_Property_Cookie_T;
    error_addr   : aliased System.Address := System.NULL_ADDRESS;
    reply        : System.Address := System.NULL_ADDRESS;
    value_addr   : System.Address;
    value_length : Interfaces.C.int;
  begin
    cookie := XCB_API.xcb_get_property
      (conn        => self.conn,
       delete      => 0,
       window      => xid,
       property    => XCB_API.XCB_ATOM_WM_NORMAL_HINTS,
       data_type   => XCB_API.XCB_ATOM_WM_SIZE_HINTS,
       long_offset => 0,
       long_length => Interfaces.C.unsigned(WM_Size_Hint_Words'length));

    reply := XCB_API.xcb_get_property_reply
      (self.conn, cookie, error_addr'address);

    if error_addr /= System.NULL_ADDRESS then
      XCB_API.free (error_addr);
      if reply /= System.NULL_ADDRESS then
        XCB_API.free (reply);
        reply := System.NULL_ADDRESS;
      end if;
      raise Program_Error with
        "Guiyom.Display.XCB: failed to read WM_NORMAL_HINTS";
    elsif reply = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Display.XCB: missing WM_NORMAL_HINTS reply";
    end if;

    value_length := XCB_API.xcb_get_property_value_length (reply);
    if value_length /= 0 then
      if value_length < WM_Size_Hint_Words'size / System.Storage_Unit then
        XCB_API.free (reply);
        reply := System.NULL_ADDRESS;
        raise Program_Error with
          "Guiyom.Display.XCB: malformed WM_NORMAL_HINTS";
      end if;

      value_addr := XCB_API.xcb_get_property_value (reply);
      if value_addr = System.NULL_ADDRESS then
        XCB_API.free (reply);
        reply := System.NULL_ADDRESS;
        raise Program_Error with
          "Guiyom.Display.XCB: missing WM_NORMAL_HINTS value";
      end if;

      hints := Hint_Word_Conversions.to_pointer (value_addr).all;
    end if;

    XCB_API.free (reply);
    return hints;
  exception
    when others =>
      if reply /= System.NULL_ADDRESS then
        XCB_API.free (reply);
      end if;
      raise;
  end read_size_hints;

  function try_write_size_hints
    (self  : in out Context;
     xid   : Interfaces.C.unsigned;
     hints : aliased WM_Size_Hint_Words) return Boolean
  is
    cookie : XCB_API.Void_Cookie_T;
    error  : XCB_API.Generic_Error_Access;
  begin
    cookie := XCB_API.xcb_change_property_checked
      (conn      => self.conn,
       mode      => 0,
       window    => xid,
       property  => XCB_API.XCB_ATOM_WM_NORMAL_HINTS,
       data_type => XCB_API.XCB_ATOM_WM_SIZE_HINTS,
       format    => 32,
       data_len  => Interfaces.C.unsigned(WM_Size_Hint_Words'length),
       data      => hints'address);
    error := XCB_API.xcb_request_check (self.conn, cookie);
    if error /= null then
      XCB_API.free (error.all'address);
      return False;
    end if;

    self.size_hint_write_count_for_test :=
      self.size_hint_write_count_for_test + 1;
    self.last_size_hint_flags_for_test      := hints(0);
    self.last_size_hint_min_width_for_test  := Integer(hints(5));
    self.last_size_hint_min_height_for_test := Integer(hints(6));
    self.last_size_hint_max_width_for_test  := Integer(hints(7));
    self.last_size_hint_max_height_for_test := Integer(hints(8));
    return True;
  end try_write_size_hints;

  procedure write_size_hints
    (self  : in out Context;
     xid   : Interfaces.C.unsigned;
     hints : aliased WM_Size_Hint_Words) is
  begin
    if not try_write_size_hints (self, xid, hints) then
      raise Program_Error with
        "Guiyom.Display.XCB: WM_NORMAL_HINTS update failed";
    end if;
  end write_size_hints;

  function maximum_hint_value
    (maximum : Guiyom.Protocol.Window_Control.Client_Maximum;
     scale   : Guiyom.Rational_Scale)
     return Interfaces.C.unsigned_short is
  begin
    case maximum.kind is
      when Guiyom.Protocol.Window_Control.Finite_Client_Maximum =>
        return to_native_extent (maximum.value, scale, False);
      when Guiyom.Protocol.Window_Control.Unbounded_Client_Maximum =>
        -- X11 exposes one PMaxSize flag for both axes.  When the other axis has
        -- a finite maximum, the native extent ceiling keeps this axis
        -- unconstrained over the complete representable protocol domain.
        return Interfaces.C.unsigned_short'last;
    end case;
  end maximum_hint_value;

  function build_size_hints
    (snapshot : Guiyom.Window_Control.Size_Control_Snapshot;
     base     : WM_Size_Hint_Words;
     scale    : Guiyom.Rational_Scale) return WM_Size_Hint_Words
  is
    use Guiyom.Protocol.Window_Control;

    hints              : WM_Size_Hint_Words := base;
    minimum_width      : Interfaces.C.unsigned_short := 0;
    minimum_height     : Interfaces.C.unsigned_short := 0;
    maximum_width      : Interfaces.C.unsigned_short := 0;
    maximum_height     : Interfaces.C.unsigned_short := 0;
    has_finite_maximum : Boolean := False;
  begin
    validate (snapshot);
    Guiyom.validate (scale);

    if snapshot.resizable then
      minimum_width := to_native_extent
        (snapshot.limits.horizontal.minimum, scale, True);
      minimum_height := to_native_extent
        (snapshot.limits.vertical.minimum, scale, True);
      has_finite_maximum :=
        snapshot.limits.horizontal.maximum.kind =
          Finite_Client_Maximum or else
        snapshot.limits.vertical.maximum.kind = Finite_Client_Maximum;

      if has_finite_maximum then
        maximum_width := maximum_hint_value
          (snapshot.limits.horizontal.maximum, scale);
        maximum_height := maximum_hint_value
          (snapshot.limits.vertical.maximum, scale);
      end if;
    else
      if not snapshot.fixed_anchor.present then
        raise Program_Error with
          "Guiyom.Display.XCB: fixed Window has no size anchor";
      end if;

      minimum_width := to_native_extent
        (snapshot.fixed_anchor.value.width, scale, False);
      minimum_height := to_native_extent
        (snapshot.fixed_anchor.value.height, scale, False);
      maximum_width  := minimum_width;
      maximum_height := minimum_height;
    end if;

    hints(0) := hints(0) and not
      (XCB_API.WM_SIZE_HINT_P_MIN_SIZE or
       XCB_API.WM_SIZE_HINT_P_MAX_SIZE);

    if snapshot.resizable then
      if minimum_width /= 0 or else minimum_height /= 0 then
        hints(0) := hints(0) or XCB_API.WM_SIZE_HINT_P_MIN_SIZE;
        hints(5) := Interfaces.Unsigned_32(minimum_width);
        hints(6) := Interfaces.Unsigned_32(minimum_height);
      else
        hints(5) := 0;
        hints(6) := 0;
      end if;

      if has_finite_maximum then
        hints(0) := hints(0) or XCB_API.WM_SIZE_HINT_P_MAX_SIZE;
        hints(7) := Interfaces.Unsigned_32(maximum_width);
        hints(8) := Interfaces.Unsigned_32(maximum_height);
      else
        hints(7) := 0;
        hints(8) := 0;
      end if;
    else
      hints(0) := hints(0) or
        XCB_API.WM_SIZE_HINT_P_MIN_SIZE or
        XCB_API.WM_SIZE_HINT_P_MAX_SIZE;
      hints(5) := Interfaces.Unsigned_32(minimum_width);
      hints(6) := Interfaces.Unsigned_32(minimum_height);
      hints(7) := Interfaces.Unsigned_32(maximum_width);
      hints(8) := Interfaces.Unsigned_32(maximum_height);
    end if;

    return hints;
  end build_size_hints;

  procedure cache_surface_size_control
    (self     : in out Context;
     snapshot : Guiyom.Window_Control.Size_Control_Snapshot)
  is
    idx : constant Guiyom.Display.Slot_Index :=
      surface_slot (snapshot.handle);
  begin
    self.pool_mutex.lock;
    begin
      if self.surface_scale_states(idx).handle = snapshot.handle then
        self.surface_scale_states(idx).size_control :=
          (valid        => True,
           limits       => snapshot.limits,
           resizable    => snapshot.resizable,
           fixed_anchor => snapshot.fixed_anchor);
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end cache_surface_size_control;

  procedure process_scale_transition_batch (ctx : Context_Access)
  is
    type Configure_Values is array (1 .. 2) of Interfaces.C.unsigned
    with convention => c;

    processed : Natural := 0;
    inspected : Natural := 0;

    procedure mark_retry is
    begin
      ctx.scale_transition_retry_needed := True;
    end mark_retry;

    procedure commit_active_scales
      (handle : Guiyom.Window_Handle;
       scales : Guiyom.Scale_Set)
    is
      idx : constant Guiyom.Display.Slot_Index := surface_slot (handle);
    begin
      ctx.pool_mutex.lock;
      begin
        if ctx.surface_scale_states(idx).handle = handle then
          ctx.surface_scale_states(idx).active_scales := scales;
        end if;
      exception
        when others =>
          ctx.pool_mutex.unlock;
          raise;
      end;
      ctx.pool_mutex.unlock;
    end commit_active_scales;

    procedure process_surface (state : Surface_Scale_State)
    is
      resource       : Guiyom.Display.Resource_Snapshot;
      active_scales  : Guiyom.Scale_Set;
      logical_width  : Guiyom.Coord;
      logical_height : Guiyom.Coord;
      target_width   : Interfaces.C.unsigned_short;
      target_height  : Interfaces.C.unsigned_short;
      xid             : Interfaces.C.unsigned;
      current_hints   : aliased WM_Size_Hint_Words := [others => 0];
      next_hints      : aliased WM_Size_Hint_Words := [others => 0];
      hints_changed   : Boolean := False;
      queued          : Boolean;
    begin
      if not ctx.snapshot_resource (state.handle, resource) or else
         resource.native_handle = System.NULL_ADDRESS or else
         resource.native_width <= 0 or else resource.native_height <= 0
      then
        return;
      end if;

      active_scales := current_surface_scales (ctx.all, state.handle);
      if state.pending_kind = No_Pending_Configure and then
         active_scales = ctx.scale_transition_target
      then
        return;
      end if;

      if state.pending_request_outstanding and then
         state.pending_scales /= ctx.scale_transition_target
      then
        return;
      end if;

      if state.pending_kind /= No_Pending_Configure and then
         (state.reconfigure_required or else
          state.pending_scales /= ctx.scale_transition_target) and then
         state.desired_logical_width > 0 and then
         state.desired_logical_height > 0
      then
        logical_width  := state.desired_logical_width;
        logical_height := state.desired_logical_height;
      else
        logical_width := Guiyom.to_logical_nearest
          (Guiyom.Physical_Coord(resource.native_width),
           active_scales.display_scale);
        logical_height := Guiyom.to_logical_nearest
          (Guiyom.Physical_Coord(resource.native_height),
           active_scales.display_scale);
      end if;

      if logical_width <= 0 or else logical_height <= 0 then
        mark_retry;
        Clair.Log.warning
          ("XCB Display: scale transition has no positive logical extent");
        return;
      end if;

      -- A text-only scale change does not require native geometry, WM hints,
      -- or a ConfigureWindow round trip. Publish the coherent Surface epoch
      -- directly through the existing bounded resize-observation slot.
      if state.pending_kind = No_Pending_Configure and then
         active_scales.display_scale =
           ctx.scale_transition_target.display_scale
      then
        stage_surface_observation
          (ctx                           => ctx,
           handle                        => state.handle,
           scales                        => ctx.scale_transition_target,
           logical_width                 => logical_width,
           logical_height                => logical_height,
           physical_width                => resource.native_width,
           physical_height               => resource.native_height,
           applied_size_control_revision => resource.size_control_revision,
           queued                        => queued,
           retain_on_failed              => True);
        if queued or else ctx.staged_events.has_pending_resize then
          commit_active_scales (state.handle, ctx.scale_transition_target);
        else
          mark_retry;
        end if;
        return;
      end if;

      begin
        target_width := to_native_extent
          (Guiyom.Extent(logical_width),
           ctx.scale_transition_target.display_scale,
           False);
        target_height := to_native_extent
          (Guiyom.Extent(logical_height),
           ctx.scale_transition_target.display_scale,
           False);
      exception
        when Constraint_Error =>
          mark_retry;
          Clair.Log.warning
            ("XCB Display: scale transition exceeds native extent range");
          return;
      end;

      xid := Interfaces.C.unsigned(to_unsigned_long (resource.native_handle));

      if state.size_control.valid then
        begin
          current_hints := read_size_hints (ctx.all, xid);
        exception
          when Program_Error =>
            mark_retry;
            Clair.Log.warning
              ("XCB Display: failed to read WM_NORMAL_HINTS for scale");
            return;
        end;

        declare
          snapshot : constant
            Guiyom.Window_Control.Size_Control_Snapshot :=
              (handle         => state.handle,
               revision       =>
                 Guiyom.Protocol.Window_Control.INITIAL_SIZE_CONTROL_REVISION,
               requested_size => (present => False),
               limits         => state.size_control.limits,
               resizable      => state.size_control.resizable,
               fixed_anchor   => state.size_control.fixed_anchor);
        begin
          next_hints := build_size_hints
            (snapshot,
             current_hints,
             ctx.scale_transition_target.display_scale);
        exception
          when Constraint_Error =>
            mark_retry;
            Clair.Log.warning
              ("XCB Display: scaled WM_NORMAL_HINTS exceed native range");
            return;
        end;

        hints_changed := next_hints /= current_hints;
        if hints_changed and then
           not try_write_size_hints (ctx.all, xid, next_hints)
        then
          mark_retry;
          Clair.Log.warning ("XCB Display: failed to rescale WM_NORMAL_HINTS");
          return;
        end if;
      end if;

      if state.pending_kind = No_Pending_Configure and then
         Integer(target_width) = resource.native_width and then
         Integer(target_height) = resource.native_height
      then
        stage_surface_observation
          (ctx                           => ctx,
           handle                        => state.handle,
           scales                        => ctx.scale_transition_target,
           logical_width                 => logical_width,
           logical_height                => logical_height,
           physical_width                => resource.native_width,
           physical_height               => resource.native_height,
           applied_size_control_revision => resource.size_control_revision,
           queued                        => queued,
           retain_on_failed              => True);
        if queued or else ctx.staged_events.has_pending_resize then
          commit_active_scales (state.handle, ctx.scale_transition_target);
        else
          mark_retry;
        end if;
        return;
      end if;

      declare
        values : aliased Configure_Values :=
          [Interfaces.C.unsigned(target_width),
           Interfaces.C.unsigned(target_height)];
        cookie : XCB_API.Void_Cookie_T;
        error  : XCB_API.Generic_Error_Access;
      begin
        cookie := XCB_API.xcb_configure_window_checked
          (conn       => ctx.conn,
           window     => xid,
           value_mask => XCB_API.CONFIG_WINDOW_WIDTH or
                         XCB_API.CONFIG_WINDOW_HEIGHT,
           value_list => values'address);
        error := XCB_API.xcb_request_check (ctx.conn, cookie);
        if error /= null then
          XCB_API.free (error.all'address);
          if hints_changed and then
             not try_write_size_hints (ctx.all, xid, current_hints)
          then
            Clair.Log.warning ("XCB Display: WM_NORMAL_HINTS rollback failed");
          end if;
          mark_retry;
          Clair.Log.warning
            ("XCB Display: native scale-transition resize failed");
          return;
        end if;

        begin_surface_scale_transition
          (ctx.all,
           state.handle,
           ctx.scale_transition_target,
           Interfaces.Unsigned_32(cookie.sequence),
           logical_width,
           logical_height);
      end;
    end process_surface;
  begin
    if not ctx.scale_transition_active or else
       ctx.native_event_delivery_pending
    then
      return;
    end if;

    while inspected < SCALE_TRANSITION_SLOT_BUDGET and then
          processed < SCALE_TRANSITION_SURFACE_BUDGET and then
          ctx.scale_transition_active
    loop
      declare
        state : Surface_Scale_State;
        found : Boolean := False;
      begin
        ctx.pool_mutex.lock;
        begin
          while inspected < SCALE_TRANSITION_SLOT_BUDGET and then
                ctx.scale_transition_next_slot <= Guiyom.MAX_WINDOW_HANDLES
          loop
            declare
              idx : constant Guiyom.Display.Slot_Index :=
                Guiyom.Display.Slot_Index(ctx.scale_transition_next_slot);
            begin
              ctx.scale_transition_next_slot :=
                ctx.scale_transition_next_slot + 1;
              inspected := inspected + 1;

              if ctx.surface_scale_states(idx).handle /=
                   Guiyom.NULL_WINDOW_HANDLE and then
                 (ctx.surface_scale_states(idx).pending_kind =
                    No_Pending_Configure or else
                  ctx.surface_scale_states(idx).pending_scales /=
                    ctx.scale_transition_target or else
                  ctx.surface_scale_states(idx).reconfigure_required)
              then
                state := ctx.surface_scale_states(idx);
                found := True;
                exit;
              end if;
            end;
          end loop;

          if ctx.scale_transition_next_slot > Guiyom.MAX_WINDOW_HANDLES then
            ctx.scale_transition_active := False;
          end if;
        exception
          when others =>
            ctx.pool_mutex.unlock;
            raise;
        end;
        ctx.pool_mutex.unlock;

        if found then
          process_surface (state);
          processed := processed + 1;
          exit when ctx.native_event_delivery_pending;
        elsif not ctx.scale_transition_active then
          exit;
        end if;
      end;
    end loop;

    if not ctx.scale_transition_active and then
       ctx.scale_transition_retry_needed
    then
      if ctx.scale_transition_retry_round <
           SCALE_TRANSITION_MAX_RETRY_ROUNDS
      then
        ctx.scale_transition_retry_round :=
          ctx.scale_transition_retry_round + 1;
        ctx.scale_transition_retry_needed := False;
        ctx.scale_transition_next_slot    := 1;
        ctx.scale_transition_active       := True;
      else
        Clair.Log.warning
          ("XCB Display: scale transition retry bound exhausted");
      end if;
    end if;

    if ctx.scale_transition_active and then
       not ctx.native_event_delivery_pending
    then
      ctx.send_wake_up_signal;
    end if;
  end process_scale_transition_batch;

  procedure require_valid_native_window_geometry
    (x      : Integer;
     y      : Integer;
     width  : Integer;
     height : Integer) is
  begin
    if x < Integer(Interfaces.C.short'first) or else
       x > Integer(Interfaces.C.short'last) or else
       y < Integer(Interfaces.C.short'first) or else
       y > Integer(Interfaces.C.short'last) or else
       width < 1 or else
       width > Integer(Interfaces.C.unsigned_short'last) or else
       height < 1 or else
       height > Integer(Interfaces.C.unsigned_short'last)
    then
      raise Program_Error with
        "Guiyom.Display.XCB: create_window requires valid native geometry.";
    end if;
  end require_valid_native_window_geometry;

  function create_native_window
    (self   : in out Context;
     x      : Integer;
     y      : Integer;
     width  : Integer;
     height : Integer;
     title  : String) return Interfaces.C.unsigned
  is
    root_win       : constant Interfaces.C.unsigned :=
                       self.root_window;
    real_id        : constant Interfaces.C.unsigned :=
                       XCB_API.xcb_generate_id (self.conn);
    mask           : constant Interfaces.C.unsigned :=
                       XCB_API.XCB_CW_BACK_PIXEL or
                       XCB_API.XCB_CW_EVENT_MASK;
    event_mask_val : constant Interfaces.C.unsigned :=
                       XCB_API.XCB_EVENT_MASK_EXPOSURE or
                       XCB_API.XCB_EVENT_MASK_BUTTON_PRESS or
                       XCB_API.XCB_EVENT_MASK_BUTTON_RELEASE or
                       XCB_API.XCB_EVENT_MASK_STRUCTURE_NOTIFY or
                       XCB_API.XCB_EVENT_MASK_POINTER_MOTION or
                       XCB_API.XCB_EVENT_MASK_KEY_PRESS or
                       XCB_API.XCB_EVENT_MASK_KEY_RELEASE or
                       XCB_API.XCB_EVENT_MASK_FOCUS_CHANGE;
    values         : aliased XCB_Value_Array := [0, event_mask_val];
    cookie         : XCB_API.Void_Cookie_T;
  begin
    cookie := XCB_API.xcb_create_window_checked
                (conn         => self.conn,
                 depth        => 0,
                 wid          => real_id,
                 parent       => root_win,
                 x            => Interfaces.C.short(x),
                 y            => Interfaces.C.short(y),
                 width        => Interfaces.C.unsigned_short(width),
                 height       => Interfaces.C.unsigned_short(height),
                 border_width => 0,
                 class_type   => 1,
                 visual       => 0,
                 value_mask   => mask,
                 value_list   => values'address);

    raise_on_xcb_error
      (self, cookie,
       "Guiyom.Display.XCB: native window creation failed");

    self.native_window_create_count_for_test :=
      self.native_window_create_count_for_test + 1;

    if title'length > 0 then
      ignore_void_cookie
        (XCB_API.xcb_change_property
           (conn      => self.conn,
            mode      => 0,
            window    => real_id,
            property  => XCB_API.XCB_ATOM_WM_NAME,
            data_type => XCB_API.XCB_ATOM_STRING,
            format    => 8,
            data_len  => Interfaces.C.unsigned(title'length),
            data      => title (title'first)'address));
    end if;

    return real_id;
  end create_native_window;

  procedure install_initial_wm_hints
    (self          : in out Context;
     real_id       : Interfaces.C.unsigned;
     accepts_input : Boolean)
  is
    hints : aliased constant WM_Hint_Words :=
      [0      =>
         (if accepts_input then WM_HINTS_STATE_HINT
          else WM_HINTS_INPUT_HINT or WM_HINTS_STATE_HINT),
       1      => (if accepts_input then 1 else 0),
       2      => WM_STATE_NORMAL,
       others => 0];
    cookie : XCB_API.Void_Cookie_T;
  begin
    cookie := XCB_API.xcb_change_property_checked
      (conn      => self.conn,
       mode      => 0,
       window    => real_id,
       property  => XCB_API.XCB_ATOM_WM_HINTS,
       data_type => XCB_API.XCB_ATOM_WM_HINTS,
       format    => 32,
       data_len  => Interfaces.C.unsigned(WM_Hint_Words'length),
       data      => hints'address);

    raise_on_xcb_error
      (self, cookie,
       "Guiyom.Display.XCB: failed to install initial WM_HINTS");
  end install_initial_wm_hints;

  procedure install_creation_decoration_hints
    (self            : in out Context;
     real_id         : Interfaces.C.unsigned;
     decoration_mode : Guiyom.Window_Decoration_Mode)
  is
    hints : aliased constant Motif_WM_Hint_Words :=
      [0      => MOTIF_WM_HINTS_DECORATIONS,
       2      => 0,
       others => 0];
    cookie : XCB_API.Void_Cookie_T;
  begin
    if decoration_mode = Guiyom.Decorated then
      return;
    end if;
    if self.atom_motif_wm_hints = 0 then
      raise Program_Error with
        "Guiyom.Display.XCB: undecorated creation atom is unavailable";
    end if;

    cookie := XCB_API.xcb_change_property_checked
      (conn      => self.conn,
       mode      => XCB_API.XCB_PROP_MODE_REPLACE,
       window    => real_id,
       property  => self.atom_motif_wm_hints,
       data_type => self.atom_motif_wm_hints,
       format    => 32,
       data_len  => Interfaces.C.unsigned(Motif_WM_Hint_Words'length),
       data      => hints'address);
    raise_on_xcb_error
      (self, cookie,
       "Guiyom.Display.XCB: failed to install creation decoration hints");
  end install_creation_decoration_hints;

  procedure install_auxiliary_role_hints
    (self    : in out Context;
     real_id : Interfaces.C.unsigned)
  is
    window_type : aliased constant Interfaces.C.unsigned :=
      self.atom_net_wm_window_type_utility;
    states : aliased constant XCB_Protocols_Array :=
      [self.atom_net_wm_state_skip_taskbar,
       self.atom_net_wm_state_skip_pager];
    type_cookie  : XCB_API.Void_Cookie_T;
    state_cookie : XCB_API.Void_Cookie_T;
  begin
    if self.atom_net_wm_window_type = 0 or else
       self.atom_net_wm_window_type_utility = 0 or else
       self.atom_net_wm_state = 0 or else
       self.atom_net_wm_state_skip_taskbar = 0 or else
       self.atom_net_wm_state_skip_pager = 0
    then
      raise Program_Error with
        "Guiyom.Display.XCB: auxiliary Window atoms are unavailable";
    end if;

    type_cookie := XCB_API.xcb_change_property_checked
      (conn      => self.conn,
       mode      => XCB_API.XCB_PROP_MODE_REPLACE,
       window    => real_id,
       property  => self.atom_net_wm_window_type,
       data_type => XCB_API.XCB_ATOM_ATOM,
       format    => 32,
       data_len  => 1,
       data      => window_type'address);

    state_cookie := XCB_API.xcb_change_property_checked
      (conn      => self.conn,
       mode      => XCB_API.XCB_PROP_MODE_REPLACE,
       window    => real_id,
       property  => self.atom_net_wm_state,
       data_type => XCB_API.XCB_ATOM_ATOM,
       format    => 32,
       data_len  => Interfaces.C.unsigned(states'length),
       data      => states'address);

    raise_on_xcb_error
      (self, type_cookie,
       "Guiyom.Display.XCB: failed to install auxiliary Window type");
    raise_on_xcb_error
      (self, state_cookie,
       "Guiyom.Display.XCB: failed to install auxiliary Window state");
  end install_auxiliary_role_hints;

  procedure install_window_protocols
    (self    : in out Context;
     handle  : Guiyom.Window_Handle;
     real_id : Interfaces.C.unsigned)
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    if self.sync_supported then
      declare
        protocols : aliased constant XCB_Protocols_Array :=
          [self.wm_delete_window, self.atom_net_wm_sync_request];
        sync_id : aliased constant Interfaces.C.unsigned :=
          XCB_API.xcb_generate_id (self.conn);
        init_val : constant XCB_API.xcb_sync_int64_t := (hi => 0, lo => 0);
        counter_cookie : XCB_API.Void_Cookie_T;
        counter_property_cookie : XCB_API.Void_Cookie_T;
        protocols_cookie : XCB_API.Void_Cookie_T;
      begin
        -- Queue the independent setup requests before synchronously checking
        -- them.  This preserves checked failure handling without forcing one
        -- server round trip per request.
        counter_cookie := XCB_API.xcb_sync_create_counter_checked
          (self.conn, sync_id, init_val);
        counter_property_cookie := XCB_API.xcb_change_property_checked
          (conn      => self.conn,
           mode      => 0,
           window    => real_id,
           property  => self.atom_net_wm_sync_request_counter,
           data_type => 6,
           format    => 32,
           data_len  => 1,
           data      => sync_id'address);
        protocols_cookie := XCB_API.xcb_change_property_checked
          (conn      => self.conn,
           mode      => 0,
           window    => real_id,
           property  => self.wm_protocols,
           data_type => XCB_API.XCB_ATOM_ATOM,
           format    => 32,
           data_len  => Interfaces.C.unsigned(protocols'length),
           data      => protocols'address);

        raise_on_xcb_error
          (self, counter_cookie,
           "Guiyom.Display.XCB: failed to create X SYNC counter");

        -- Once counter creation is known to have succeeded, record ownership
        -- before checking either property.  Any later failure is handled by
        -- the existing creation rollback, which then destroys the counter.
        self.sync_states(idx).counter_id := sync_id;
        self.sync_states(idx).val_lo     := 0;
        self.sync_states(idx).val_hi     := 0;
        self.sync_states(idx).request_pending := False;

        raise_on_xcb_error
          (self, counter_property_cookie,
           "Guiyom.Display.XCB: failed to publish X SYNC counter");
        raise_on_xcb_error
          (self, protocols_cookie,
           "Guiyom.Display.XCB: failed to publish WM protocols");
      end;
    else
      declare
        protocols : aliased constant XCB_Protocols_Array :=
          [1 => self.wm_delete_window];
        cookie : XCB_API.Void_Cookie_T;
      begin
        cookie := XCB_API.xcb_change_property_checked
          (conn      => self.conn,
           mode      => 0,
           window    => real_id,
           property  => self.wm_protocols,
           data_type => XCB_API.XCB_ATOM_ATOM,
           format    => 32,
           data_len  => Interfaces.C.unsigned(protocols'length),
           data      => protocols'address);
        raise_on_xcb_error
          (self, cookie,
           "Guiyom.Display.XCB: failed to publish WM protocols");
      end;
    end if;
  end install_window_protocols;

  procedure attach_native_resource
    (self    : in out Context;
     lease   : Guiyom.Display.Resource_Lease;
     real_id : Interfaces.C.unsigned)
  is
    gc_mask   : constant Interfaces.C.unsigned := 0;
    new_gc_id : constant Interfaces.C.unsigned
              := XCB_API.xcb_generate_id (self.conn);
    cookie    : XCB_API.Void_Cookie_T;
    pragma unreferenced (cookie);
  begin
    cookie := XCB_API.xcb_create_gc
                (self.conn, new_gc_id, real_id, gc_mask,
                 System.NULL_ADDRESS);

    Guiyom.Display.set_device_context
      (lease,
       to_address (Interfaces.C.unsigned_long(new_gc_id)));

    Guiyom.Display.set_native_handle
      (lease,
       to_address (Interfaces.C.unsigned_long(real_id)));
  end attach_native_resource;

  procedure register_native_window
    (self    : in out Context;
     real_id : Interfaces.C.unsigned;
     handle  : Guiyom.Window_Handle) is
  begin
    self.pool_mutex.lock;
    begin
      self.window_map.insert (key => real_id, new_item => handle);
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end register_native_window;

  procedure rollback_window_creation
    (self    : in out Context;
     handle  : Guiyom.Window_Handle;
     lease   : Guiyom.Display.Resource_Lease;
     real_id : Interfaces.C.unsigned)
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    clear_surface_scale_state (self, handle);

    if Guiyom.Display.is_valid (lease) then
      declare
        gc   : constant System.Address :=
          Guiyom.Display.device_context (lease);
      begin
        Guiyom.Display.free_renderer (lease);

        if gc /= System.NULL_ADDRESS then
          ignore_void_cookie
            (XCB_API.xcb_free_gc
               (self.conn,
                Interfaces.C.unsigned(to_unsigned_long (gc))));
        end if;

        Guiyom.Display.clear_native_resource (lease);
      end;
    end if;

    if self.sync_states(idx).counter_id /= 0 then
      if self.sync_supported then
        ignore_void_cookie
          (XCB_API.xcb_sync_destroy_counter
             (self.conn, self.sync_states(idx).counter_id));
      end if;
      self.sync_states(idx).counter_id := 0;
      self.sync_states(idx).val_lo     := 0;
      self.sync_states(idx).val_hi     := 0;
      self.sync_states(idx).request_pending := False;
    end if;

    if real_id /= 0 then
      self.pool_mutex.lock;
      begin
        self.window_map.exclude (real_id);
      exception
        when others =>
          self.pool_mutex.unlock;
          raise;
      end;
      self.pool_mutex.unlock;

      ignore_void_cookie (XCB_API.xcb_destroy_window (self.conn, real_id));
    end if;

    if XCB_API.xcb_flush (self.conn) <= 0 then null; end if;
  end rollback_window_creation;

  procedure put_image_chunks
    (self        : in out Context;
     win_id      : Interfaces.C.unsigned;
     gc_id       : Interfaces.C.unsigned;
     pixels_addr : System.Address;
     width       : Integer;
     height      : Integer)
  is
    img_w           : constant Interfaces.C.unsigned_short :=
                        Interfaces.C.unsigned_short(width);
    img_h           : constant Interfaces.C.unsigned_short :=
                        Interfaces.C.unsigned_short(height);
    stride          : constant Interfaces.C.unsigned :=
                        Interfaces.C.unsigned(img_w) * 4;
    max_chunk_bytes : constant Interfaces.C.unsigned := 204800;
    rows_per_chunk  : Interfaces.C.unsigned := max_chunk_bytes / stride;
    current_y       : Interfaces.C.int := 0;
    lines_to_send   : Interfaces.C.unsigned;
    byte_offset     : System.Storage_Elements.Storage_Offset;
    cookie          : XCB_API.Void_Cookie_T;
    pragma unreferenced (cookie);
  begin
    if rows_per_chunk < 1 then
      rows_per_chunk := 1;
    end if;

    while current_y < Interfaces.C.int(img_h) loop
      if Interfaces.C.int(rows_per_chunk) >
         Interfaces.C.int(img_h) - current_y
      then
        lines_to_send := Interfaces.C.unsigned
                           (Interfaces.C.int(img_h) - current_y);
      else
        lines_to_send := rows_per_chunk;
      end if;

      byte_offset := System.Storage_Elements.Storage_Offset
                       (Interfaces.C.unsigned(current_y) * stride);

      cookie := XCB_API.xcb_put_image
                  (conn     => self.conn,
                   format   => 2,
                   drawable => win_id,
                   gc       => gc_id,
                   width    => img_w,
                   height   => Interfaces.C.unsigned_short(lines_to_send),
                   dst_x    => 0,
                   dst_y    => Interfaces.C.short(current_y),
                   left_pad => 0,
                   depth    => 24,
                   data_len => lines_to_send * stride,
                   data     => pixels_addr + byte_offset);
      current_y := current_y + Interfaces.C.int(lines_to_send);
    end loop;
  end put_image_chunks;

  procedure update_sync_counter
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    idx      : constant Guiyom.Display.Slot_Index :=
                 Guiyom.Display.Slot_Index
                   (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
    sync_val : XCB_API.xcb_sync_int64_t;
  begin
    if not self.sync_supported or else
       self.sync_states(idx).counter_id = 0 or else
       not self.sync_states(idx).request_pending
    then
      return;
    end if;

    sync_val.lo := self.sync_states(idx).val_lo;
    sync_val.hi := to_c_int (self.sync_states(idx).val_hi);
    ignore_void_cookie
      (XCB_API.xcb_sync_set_counter
         (self.conn, self.sync_states(idx).counter_id, sync_val));

    if self.sync_counter_update_count_for_test < Natural'last then
      self.sync_counter_update_count_for_test :=
        self.sync_counter_update_count_for_test + 1;
    end if;
  end update_sync_counter;

  procedure finish_present
    (self : in out Context; handle : Guiyom.Window_Handle)
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    -- Native event handling and presentation share the backend executor.  No
    -- newer WM request can replace this obligation during the flush.  Zero and
    -- repeated values are requests too; value comparison cannot replace it.
    update_sync_counter (self, handle);
    if XCB_API.xcb_flush (self.conn) <= 0 then
      -- Preserve the obligation on failure; ordinary backend failure handling
      -- still owns the connection and does not imply an automatic retry.
      raise Program_Error with "Failed to flush to X Server.";
    end if;
    if self.sync_supported and then self.sync_states(idx).counter_id /= 0 then
      self.sync_states(idx).request_pending := False;
    end if;
  end finish_present;

  -----------------------------------------------------------------------------
  --  Implementation
  -----------------------------------------------------------------------------
  overriding procedure startup_backend (self : in out Context) is
  begin
    if self.conn /= XCB_API.NULL_CONNECTION then
      return;
    end if;

    connect_xcb (self);
    initialize_xsync (self);
    initialize_initial_scale (self);
    initialize_xkb (self);

    initialize_wm_atoms (self);
    initialize_clipboard (self);
    if not self.manual_native_ingress_for_test then
      start_backend_task (self);
    end if;
  end startup_backend;

  overriding procedure shutdown_backend (self : in out Context) is
  begin
    if self.is_shutdown then
      return;
    end if;

    stop_backend_task (self);
    if self.pending_raw_event /= System.NULL_ADDRESS then
      release_polled_event
        (self'unchecked_access, self.pending_raw_event);
      self.pending_raw_event := System.NULL_ADDRESS;
    end if;
    self.native_event_ingress_blocked  := False;
    self.native_event_delivery_pending := False;
    finalize_clipboard (self);
    finalize_xkb (self);
    close_xcb_connection (self);

  end shutdown_backend;

  overriding procedure complete_shutdown (self : in out Context) is
  begin
    self.is_shutdown := True;
  end complete_shutdown;

  overriding function get_native_window_capabilities (self : Context)
     return Guiyom.Display.Native_Window_Capabilities
  is
  begin
    return
      (absolute_position_request => True,
       undecorated_creation      => True,
       non_activating_auxiliary_creation => True,
       ordinary_menu_creation => True,
       active_focus_request      => True,
       client_size_request       => True,
       size_limits               => True,
       resizable_control         => True,
       transient_relationship    => True);
  end get_native_window_capabilities;

  overriding function import_x11_root_anchor
    (self : in out Context;
     root : Interfaces.Unsigned_32;
     rectangle : Guiyom.Physical_Rect) return Guiyom.Anchor_Import_Result
  is
  begin
    if self.conn = XCB_API.NULL_CONNECTION or else self.root_window = 0 then
      return (status => Guiyom.Anchor_Failed, anchor => Guiyom.NO_DESKTOP_ANCHOR);
    end if;
    if root = 0 or else root /= Interfaces.Unsigned_32(self.root_window) or else
       self.anchor_source_session = System.Null_Address or else
       self.anchor_source_generation = 0
    then
      return (status => Guiyom.Anchor_Unavailable, anchor => Guiyom.NO_DESKTOP_ANCHOR);
    end if;
    -- Check complete edges before any value is admitted. Root coordinates are
    -- physical X11 pixels, independent of GTK/Qt/Guiyom logical scale settings.
    if rectangle.x > Guiyom.Physical_Coord'Last - rectangle.width or else
       rectangle.y > Guiyom.Physical_Coord'Last - rectangle.height or else
       rectangle.x < Guiyom.Physical_Coord(Interfaces.Integer_32'First) or else
       rectangle.y < Guiyom.Physical_Coord(Interfaces.Integer_32'First) or else
       rectangle.x + rectangle.width >
         Guiyom.Physical_Coord(Interfaces.Integer_32'Last) or else
       rectangle.y + rectangle.height >
         Guiyom.Physical_Coord(Interfaces.Integer_32'Last)
    then
      return (status => Guiyom.Anchor_Unavailable, anchor => Guiyom.NO_DESKTOP_ANCHOR);
    end if;
    return
      (status => Guiyom.Anchor_Available,
       anchor =>
         (space => Guiyom.X11_Root_Pixels,
          source_session => self.anchor_source_session,
          source_generation => self.anchor_source_generation,
          native_root => root, rectangle => rectangle));
  end import_x11_root_anchor;

  function inverse_scale_edge
    (physical : Interfaces.Integer_64;
     scale    : Guiyom.Rational_Scale;
     round_up : Boolean) return Guiyom.Coord
  is
    denominator : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(scale.denominator);
    numerator : constant Interfaces.Integer_64 := scale.numerator;
    product   : Interfaces.Integer_64;
    quotient  : Interfaces.Integer_64;
    remainder : Interfaces.Integer_64;
  begin
    Guiyom.validate (scale);
    if physical > 0 and then
       physical > Interfaces.Integer_64'last / denominator
    then
      raise Constraint_Error with
        "Guiyom.Display.XCB: usable-area inverse scale overflow";
    elsif physical < 0 and then
          physical < Interfaces.Integer_64'first / denominator
    then
      raise Constraint_Error with
        "Guiyom.Display.XCB: usable-area inverse scale overflow";
    end if;

    product   := physical * denominator;
    quotient  := product / numerator;
    remainder := product rem numerator;
    if round_up and then remainder > 0 then
      quotient := quotient + 1;
    elsif not round_up and then remainder < 0 then
      quotient := quotient - 1;
    end if;
    return Guiyom.Coord(quotient);
  end inverse_scale_edge;

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation
  is
    result : Guiyom.Display.Initial_Typography_Observation;
  begin
    self.pool_mutex.lock;
    begin
      if self.initial_font_scale_source = Initial_Font_Scale_Unresolved then
        result := (status => Guiyom.Display.Initial_Typography_Not_Ready);
      else
        result :=
          (status            => Guiyom.Display.Initial_Typography_Ready,
           text_scale_factor => self.scales.text_scale_factor);
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
    return result;
  end query_initial_typography;

  overriding function query_usable_area
    (self : in out Context;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Usable_Area_Query_Result
  is
    physical_x : Guiyom.Physical_Coord;
    physical_y : Guiyom.Physical_Coord;
    area_x      : aliased Interfaces.Integer_32 := 0;
    area_y      : aliased Interfaces.Integer_32 := 0;
    area_width  : aliased Interfaces.Unsigned_32 := 0;
    area_height : aliased Interfaces.Unsigned_32 := 0;
    native_status : Interfaces.C.int;
    display_scale : Guiyom.Rational_Scale;
    left   : Guiyom.Coord;
    top    : Guiyom.Coord;
    right  : Guiyom.Coord;
    bottom : Guiyom.Coord;
  begin
    if self.conn = XCB_API.NULL_CONNECTION or else self.root_window = 0 then
      return
        (status => Guiyom.Usable_Area_Failed,
         area   => (others => 0));
    end if;

    self.pool_mutex.lock;
    begin
      display_scale := self.scales.display_scale;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
    Guiyom.validate (display_scale);

    begin
      physical_x := Guiyom.to_physical_nearest (x, display_scale);
      physical_y := Guiyom.to_physical_nearest (y, display_scale);
    exception
      when Constraint_Error =>
        return
          (status => Guiyom.Usable_Area_Unavailable,
           area   => (others => 0));
    end;

    if physical_x < Guiyom.Physical_Coord(Interfaces.Integer_32'first) or else
       physical_x > Guiyom.Physical_Coord(Interfaces.Integer_32'last) or else
       physical_y < Guiyom.Physical_Coord(Interfaces.Integer_32'first) or else
       physical_y > Guiyom.Physical_Coord(Interfaces.Integer_32'last)
    then
      return
        (status => Guiyom.Usable_Area_Unavailable,
         area   => (others => 0));
    end if;

    native_status := native_query_usable_area
      (connection           => self.conn,
       root                 => self.root_window,
       workarea_atom        => self.atom_net_workarea,
       current_desktop_atom => self.atom_net_current_desktop,
       point_x              => Interfaces.Integer_32(physical_x),
       point_y              => Interfaces.Integer_32(physical_y),
       area_x               => area_x'access,
       area_y               => area_y'access,
       area_width           => area_width'access,
       area_height          => area_height'access);

    case native_status is
      when NATIVE_AREA_UNAVAILABLE =>
        return
          (status => Guiyom.Usable_Area_Unavailable,
           area   => (others => 0));
      when NATIVE_AREA_UNSUPPORTED =>
        return
          (status => Guiyom.Usable_Area_Unsupported,
           area   => (others => 0));
      when NATIVE_AREA_FAILED =>
        return
          (status => Guiyom.Usable_Area_Failed,
           area   => (others => 0));
      when NATIVE_AREA_AVAILABLE =>
        null;
      when others =>
        raise Program_Error with
          "Guiyom.Display.XCB: invalid usable-area native status";
    end case;

    begin
      left := inverse_scale_edge
        (Interfaces.Integer_64(area_x), display_scale, True);
      top := inverse_scale_edge
        (Interfaces.Integer_64(area_y), display_scale, True);
      right := inverse_scale_edge
        (Interfaces.Integer_64(area_x) + Interfaces.Integer_64(area_width),
         display_scale,
         False);
      bottom := inverse_scale_edge
        (Interfaces.Integer_64(area_y) + Interfaces.Integer_64(area_height),
         display_scale,
         False);
    exception
      when Constraint_Error =>
        return
          (status => Guiyom.Usable_Area_Failed,
           area   => (others => 0));
    end;

    if right <= left or else bottom <= top then
      return
        (status => Guiyom.Usable_Area_Unavailable,
         area   => (others => 0));
    end if;

    return
      (status => Guiyom.Usable_Area_Available,
       area   =>
         (x      => left,
          y      => top,
          width  => right - left,
          height => bottom - top));
  end query_usable_area;

  overriding procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      :
       Guiyom.Window_Control.Size_Control_Snapshot)
  is
    use Guiyom.Protocol.Window_Control;

    type Configure_Values is array (1 .. 2) of Interfaces.C.unsigned
    with convention => c;

    xid              : Interfaces.C.unsigned;
    scales           : Guiyom.Scale_Set;
    hints            : aliased WM_Size_Hint_Words;
    requested_width  : Interfaces.C.unsigned_short := 0;
    requested_height : Interfaces.C.unsigned_short := 0;
    request_sequence : Interfaces.Unsigned_32;
  begin
    validate (snapshot);

    if native_handle = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Display.XCB: size control requires a native window";
    end if;

    xid := Interfaces.C.unsigned(to_unsigned_long (native_handle));
    if xid = 0 then
      raise Program_Error with
        "Guiyom.Display.XCB: size control requires a nonzero XID";
    end if;

    scales := surface_configure_scales (self, snapshot.handle);

    -- Complete every checked logical-to-native conversion before the first
    -- X11 operation so an unrepresentable snapshot cannot partially apply.
    if snapshot.requested_size.present then
      requested_width := to_native_extent
        (snapshot.requested_size.value.width, scales.display_scale, False);
      requested_height := to_native_extent
        (snapshot.requested_size.value.height, scales.display_scale, False);
    end if;

    hints := build_size_hints
      (snapshot, read_size_hints (self, xid), scales.display_scale);
    write_size_hints (self, xid, hints);

    if snapshot.requested_size.present then
      declare
        values : aliased Configure_Values :=
          [Interfaces.C.unsigned(requested_width),
           Interfaces.C.unsigned(requested_height)];
        cookie : XCB_API.Void_Cookie_T;
      begin
        cookie := XCB_API.xcb_configure_window_checked
          (conn       => self.conn,
           window     => xid,
           value_mask => XCB_API.CONFIG_WINDOW_WIDTH or
                         XCB_API.CONFIG_WINDOW_HEIGHT,
           value_list => values'address);
        raise_on_xcb_error
          (self, cookie,
           "Guiyom.Display.XCB: client-size request failed");

        request_sequence := Interfaces.Unsigned_32(cookie.sequence);
        begin_surface_size_request
          (self,
           snapshot.handle,
           scales,
           Interfaces.Unsigned_32(cookie.sequence),
           Guiyom.Coord(snapshot.requested_size.value.width),
           Guiyom.Coord(snapshot.requested_size.value.height));

        self.size_configure_call_count_for_test :=
          self.size_configure_call_count_for_test + 1;
        self.last_size_configure_mask_for_test :=
          XCB_API.CONFIG_WINDOW_WIDTH or XCB_API.CONFIG_WINDOW_HEIGHT;
        self.last_size_configure_width_for_test :=
          Integer(requested_width);
        self.last_size_configure_height_for_test :=
          Integer(requested_height);
      end;
    end if;

    if XCB_API.xcb_flush (self.conn) <= 0 then
      raise Program_Error with
        "Guiyom.Display.XCB: failed to flush size control";
    end if;

    cache_surface_size_control (self, snapshot);

    if snapshot.requested_size.present then
      declare
        use type XCB_API.get_geometry_reply_access;
        cookie : constant XCB_API.get_geometry_cookie_t :=
          XCB_API.xcb_get_geometry(self.conn, xid);
        error : aliased XCB_API.generic_error_access := null;
        reply : XCB_API.get_geometry_reply_access :=
          XCB_API.xcb_get_geometry_reply(self.conn, cookie, error'address);
        native_width, native_height : Integer;
        logical_width, logical_height : Guiyom.Coord;
        observed_scales : Guiyom.Scale_Set;
        record_pre_request, rescan_required, retained : Boolean;
        idx : constant Guiyom.Display.Slot_Index := surface_slot(snapshot.handle);
      begin
        if error /= null or else reply = null then
          if error /= null then XCB_API.free(error.all'address); end if;
          if reply /= null then XCB_API.free(reply.all'address); end if;
          raise Program_Error with "Guiyom.Display.XCB: requested geometry query failed";
        end if;
        native_width := Integer(reply.width);
        native_height := Integer(reply.height);
        XCB_API.free(reply.all'address);
        reply := null;
        if native_width <= 0 or else native_height <= 0 then
          raise Program_Error with "Guiyom.Display.XCB: invalid requested geometry observation";
        end if;
        -- A redirecting WM may not yet have applied the request. In that case
        -- only its later ConfigureNotify can complete the existing pending path.
        if native_width = Integer(requested_width) and then
           native_height = Integer(requested_height)
        then
          logical_width := Guiyom.to_logical_nearest
            (Guiyom.Physical_Coord(native_width), scales.display_scale);
          logical_height := Guiyom.to_logical_nearest
            (Guiyom.Physical_Coord(native_height), scales.display_scale);
          if logical_width <= 0 or else logical_height <= 0 then
            raise Program_Error with "Guiyom.Display.XCB: invalid logical geometry observation";
          end if;
          self.pool_mutex.lock;
          begin
            if self.surface_scale_states(idx).handle /= snapshot.handle then
              -- Retirement/recycling revoked this generated Surface authority.
              self.pool_mutex.unlock;
              return;
            end if;
            if not self.surface_scale_states(idx).pending_request_outstanding or else
               self.surface_scale_states(idx).pending_request_sequence /= request_sequence
            then
              raise Program_Error with "Guiyom.Display.XCB: geometry query epoch changed";
            end if;
            self.surface_scale_states(idx).geometry_query_floor :=
              Interfaces.Unsigned_32(cookie.sequence);
            self.surface_scale_states(idx).geometry_query_floor_valid := True;
            self.geometry_query_floors_armed := True;
          exception
            when others => self.pool_mutex.unlock; raise;
          end;
          self.pool_mutex.unlock;
          resolve_surface_scale_for_configure
            (self, snapshot.handle, Interfaces.Unsigned_32(cookie.sequence),
             observed_scales, record_pre_request, rescan_required);
          if record_pre_request or else observed_scales /= scales then
            raise Program_Error with "Guiyom.Display.XCB: geometry query scale epoch mismatch";
          end if;
          self.set_native_size(snapshot.handle, native_width, native_height);
          stage_surface_observation
            (ctx => self'unchecked_access,
             handle => snapshot.handle, scales => observed_scales,
             logical_width => logical_width, logical_height => logical_height,
             physical_width => native_width, physical_height => native_height,
             applied_size_control_revision => snapshot.revision,
             queued => retained, retain_on_failed => True, defer_to_window => True);
          if not retained then
            -- INITIAL observation sequence means the generated resource is no
            -- longer live. Preserve existing retirement cancellation semantics;
            -- live sequence exhaustion and delivery failures still propagate.
            return;
          end if;
          if rescan_required or else observed_scales /= self.scales then
            schedule_scale_transition_scan(self);
          end if;
        end if;
      end;
    end if;
  end apply_window_size_control;

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome
  is
    handle : constant Guiyom.Window_Handle := attempt.handle;
    lease  : Guiyom.Display.Resource_Lease;
    width  : constant Integer := Integer(initial_client_size.width);
    height : constant Integer := Integer(initial_client_size.height);
    phys_x : constant Integer := 0;
    phys_y : constant Integer := 0;
    phys_w : constant Integer := to_physical_pixel (self, width);
    phys_h : constant Integer := to_physical_pixel (self, height);
    real_id : Interfaces.C.unsigned := 0;
    native_width, native_height : Integer;
  begin
    if not Guiyom.Display.supports_creation_policy
      (self.get_native_window_capabilities, policy)
    then
      raise Program_Error with
        "Guiyom.Display.XCB: unsupported creation policy reached backend";
    end if;

    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.XCB: create_window requires a valid handle.";
    end if;

    require_valid_native_window_geometry
      (x      => phys_x,
       y      => phys_y,
       width  => phys_w,
       height => phys_h);

    begin
      real_id := create_native_window
                   (self   => self,
                    x      => phys_x,
                    y      => phys_y,
                    width  => phys_w,
                    height => phys_h,
                    title  => title);

      case policy.role is
        when Guiyom.Ordinary_Window =>
          install_initial_wm_hints
            (self, real_id, accepts_input => True);
          install_creation_decoration_hints
            (self, real_id, policy.decoration_mode);

        when Guiyom.Ordinary_Menu_Window =>
          install_initial_wm_hints (self, real_id, accepts_input => True);
          install_auxiliary_role_hints (self, real_id);
          install_creation_decoration_hints (self, real_id, Guiyom.Undecorated);

        when Guiyom.Non_Activating_Auxiliary_Window =>
          install_initial_wm_hints
            (self, real_id, accepts_input => False);
          install_auxiliary_role_hints (self, real_id);
          install_creation_decoration_hints
            (self, real_id, Guiyom.Undecorated);
      end case;

      install_window_protocols (self, handle, real_id);
      attach_native_resource (self, lease, real_id);
      register_native_window (self, real_id, handle);
      initialize_surface_scale_state (self, handle, self.scales);

      declare
        use type XCB_API.get_geometry_reply_access;
        cookie : constant XCB_API.get_geometry_cookie_t :=
          XCB_API.xcb_get_geometry (self.conn, real_id);
        error : aliased XCB_API.generic_error_access := null;
        reply : XCB_API.get_geometry_reply_access :=
          XCB_API.xcb_get_geometry_reply (self.conn, cookie, error'address);
      begin
        if error /= null or else reply = null then
          if error /= null then
            XCB_API.free (error.all'address);
          end if;
          if reply /= null then
            XCB_API.free (reply.all'address);
          end if;
          raise Program_Error with
            "Guiyom.Display.XCB: initial native geometry query failed";
        end if;
        native_width := Integer(reply.width);
        native_height := Integer(reply.height);
        XCB_API.free (reply.all'address);
        reply := null;
        if native_width <= 0 or else native_height <= 0 then
          raise Program_Error with
            "Guiyom.Display.XCB: invalid initial native geometry";
        end if;

        self.set_native_size (handle, native_width, native_height);
      end;
    exception
      when primary : others =>
        begin
          rollback_window_creation (self, handle, lease, real_id);
        exception
          when cleanup : others =>
            Ada.Exceptions.raise_exception
              (Ada.Exceptions.exception_identity (primary),
               Ada.Exceptions.exception_message (primary) &
               "; XCB creation rollback failed: " &
               Ada.Exceptions.exception_information (cleanup));
        end;
        raise;
    end;

    -- Native ownership is now committed. Publication failures must not
    -- destroy a resource whose realization/observation may already be owned
    -- by the Session. Display teardown retains authority over that resource.
    declare
      retained : Boolean;
    begin
      -- Create/Map need not cause ConfigureNotify. Query the server before
      -- publishing realization, then retain the actual size independently
      -- of visibility or window-manager policy.
      stage_surface_observation
        (ctx => self'unchecked_access,
         handle => handle,
         scales => self.scales,
         logical_width => Guiyom.to_logical_nearest
           (Guiyom.Physical_Coord(native_width), self.scales.display_scale),
         logical_height => Guiyom.to_logical_nearest
           (Guiyom.Physical_Coord(native_height), self.scales.display_scale),
         physical_width => native_width,
         physical_height => native_height,
         applied_size_control_revision =>
           Guiyom.Protocol.Window_Control.INITIAL_SIZE_CONTROL_REVISION,
         queued => retained,
         defer_to_window => True);
      if not retained then
        raise Program_Error with
          "Guiyom.Display.XCB: live creation lost its initial observation";
      end if;
    end;

    declare
      completion : constant Guiyom.Display.Native_Completion_Result :=
        Guiyom.Display.complete_window_creation(self, attempt);
    begin
      if completion /= Guiyom.Display.Completion_Committed then
        raise Program_Error with "XCB: exact native completion rejected";
      end if;
      if not lease.res.has_pending_realize and then
         self.realized_enqueue_count_for_test < Natural'Last
      then
        self.realized_enqueue_count_for_test :=
          self.realized_enqueue_count_for_test + 1;
      end if;

      -- This diagnostic is a cross-task completion witness for tests.  Do
      -- not publish it until the realization has either entered the Session
      -- queue or acquired the Display-owned deferred slot.  Publishing it
      -- before defer_window_event leaves a scheduling window where tests can
      -- observe "attempt completed" with neither owner established yet.
      if self.realized_publish_attempt_count_for_test < Natural'last then
        self.realized_publish_attempt_count_for_test :=
          self.realized_publish_attempt_count_for_test + 1;
      end if;

      if self.block_after_realization_publish_for_test then
        self.block_after_realization_publish_for_test   := False;
        self.realization_publish_block_entered_for_test := True;

        while not self.release_realization_publish_block_for_test loop
          delay 0.001;
        end loop;

        self.realization_publish_block_entered_for_test := False;
        self.release_realization_publish_block_for_test := False;
      end if;
    end;

    Guiyom.Display.release (lease);
    return Guiyom.Display.Creation_Complete;
  exception
    when others =>
      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;
      raise;
  end create_window;

  procedure set_no_activate_hint
    (self : in out Context;
     xid  : Interfaces.C.unsigned)
  is
    user_time : aliased Interfaces.C.unsigned := 0;
  begin
    if self.atom_net_wm_user_time = 0 then
      return;
    end if;

    ignore_void_cookie
      (XCB_API.xcb_change_property
         (conn      => self.conn,
          mode      => 0,
          window    => xid,
          property  => self.atom_net_wm_user_time,
          data_type => 6,
          format    => 32,
          data_len  => 1,
          data      => user_time'address));
  end set_no_activate_hint;

  overriding procedure apply_native_transient_for
    (self : in out Context;
     target, transient_for : Guiyom.Display.Resource_Lease)
  is
    xid : constant Interfaces.C.unsigned :=
      Interfaces.C.unsigned(to_unsigned_long(Guiyom.Display.native_handle(target)));
    parent : aliased Interfaces.C.unsigned;
    cookie : XCB_API.Void_Cookie_T;
  begin
    if self.conn = System.NULL_ADDRESS then
      if Guiyom.Display.is_valid(transient_for) then
        raise Program_Error with "XCB transient install requires a live connection";
      end if;
      -- Disconnect already destroyed this client's server-side relationships.
      -- Common resource finalization must not send another native request.
      return;
    end if;
    if Guiyom.Display.is_valid (transient_for) then
      parent := Interfaces.C.unsigned
        (to_unsigned_long(Guiyom.Display.native_handle(transient_for)));
      cookie := XCB_API.xcb_change_property_checked
        (self.conn, 0, xid, XCB_API.XCB_ATOM_WM_TRANSIENT_FOR,
         XCB_API.XCB_ATOM_WINDOW, 32, 1, parent'address);
    else
      cookie := XCB_API.xcb_delete_property_checked
        (self.conn, xid, XCB_API.XCB_ATOM_WM_TRANSIENT_FOR);
    end if;
    raise_on_xcb_error (self, cookie, "XCB transient relationship failed");
  end apply_native_transient_for;

  procedure request_mapped_modal_state
    (self : in out Context; xid : Interfaces.C.unsigned; modal : Boolean)
  is
    message : XCB_API.Client_Message_Event_T;
    cookie : XCB_API.Void_Cookie_T;
  begin
    if self.atom_net_wm_state = 0 or else self.atom_net_wm_state_modal = 0 then
      return;
    end if;
    -- Explicit latest Show intent must reach the WM after the server has
    -- accepted MapWindow. The observed atom set is not a WM acknowledgement:
    -- a prior asynchronous request may still be in flight.
    message.response_type := XCB_API.XCB_CLIENT_MESSAGE;
    message.format := 32;
    message.sequence := 0;
    message.window := xid;
    message.message_type := self.atom_net_wm_state;
    message.data32 := [0 => (if modal then 1 else 0),
                       1 => self.atom_net_wm_state_modal,
                       2 => 0, 3 => 1, 4 => 0];
    cookie := XCB_API.xcb_send_event_checked
      (self.conn, 0, self.root_window,
       XCB_API.XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or
       XCB_API.XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY, message'address);
    raise_on_xcb_error(self, cookie, "XCB modal state request failed");
  end request_mapped_modal_state;

  procedure set_modal_hint
    (self : in out Context; xid : Interfaces.C.unsigned; modal : Boolean)
  is
    -- EWMH state is a small atom set, not application text. Refuse a malformed
    -- or unbounded external property before changing it or mapping the Window.
    type State_Atoms is array (1 .. 128) of aliased Interfaces.C.unsigned;
    atoms : State_Atoms := [others => 0];
    count : Natural := 0;
    found_modal : Boolean := False;
    attributes : XCB_API.Get_Window_Attributes_Reply_Access;
    mapped : Boolean;
    package Reply_Pointers is new System.Address_To_Access_Conversions
      (XCB_API.Get_Property_Reply_T);
    package Atom_Pointers is new System.Address_To_Access_Conversions
      (Interfaces.C.unsigned);
    reply, value : System.Address := System.NULL_ADDRESS;
    error : aliased System.Address := System.NULL_ADDRESS;
    cookie : XCB_API.Get_Property_Cookie_T;
    write_cookie : XCB_API.Void_Cookie_T;
    header : Reply_Pointers.Object_Pointer;
  begin
    if self.atom_net_wm_state = 0 or else self.atom_net_wm_state_modal = 0 then
      return;
    end if;
    cookie := XCB_API.xcb_get_property
      (self.conn, 0, xid, self.atom_net_wm_state, XCB_API.XCB_ATOM_ATOM,
       0, Interfaces.C.unsigned(atoms'length));
    reply := XCB_API.xcb_get_property_reply (self.conn, cookie, error'address);
    if error /= System.NULL_ADDRESS then
      XCB_API.free (error);
      error := System.NULL_ADDRESS;
      raise Program_Error with "XCB modal state read failed";
    end if;
    if reply = System.NULL_ADDRESS then
      raise Program_Error with "XCB modal state reply missing";
    end if;
    header := Reply_Pointers.To_Pointer (reply);
    if header.bytes_after /= 0 or else
       header.value_len > Interfaces.C.unsigned(atoms'length) or else
       (header.value_len /= 0 and then
        (header.format /= 32 or else header.property_type /= XCB_API.XCB_ATOM_ATOM))
    then
      raise Program_Error with "XCB modal state property is malformed or excessive";
    end if;
    value := XCB_API.xcb_get_property_value (reply);
    for index in 1 .. Natural(header.value_len) loop
      declare
        atom : constant Interfaces.C.unsigned := Atom_Pointers.To_Pointer
          (System.Storage_Elements."+"
            (value, System.Storage_Elements.Storage_Offset((index - 1) * 4))).all;
      begin
        if atom /= self.atom_net_wm_state_modal then
          count := count + 1;
          atoms(count) := atom;
        else
          found_modal := True;
        end if;
      end;
    end loop;
    XCB_API.free (reply);
    reply := System.NULL_ADDRESS;
    attributes := XCB_API.xcb_get_window_attributes_reply
      (self.conn, XCB_API.xcb_get_window_attributes(self.conn, xid), error'address);
    if error /= System.NULL_ADDRESS then
      XCB_API.free(error);
      error := System.NULL_ADDRESS;
      if attributes /= null then XCB_API.free(attributes.all'address); end if;
      raise Program_Error with "XCB modal map-state query failed";
    end if;
    if attributes = null then
      raise Program_Error with "XCB modal map-state reply missing";
    end if;
    mapped := attributes.map_state /= 0;
    XCB_API.free(attributes.all'address);
    if mapped then
      -- A managed Window's property is WM-owned. MapWindow is issued
      -- immediately after this premap probe, then the latest modal intent
      -- is sent via EWMH in server request order. Never overwrite a
      -- possibly still WM-managed property on the mapped path.
      return;
    end if;
    -- Before mapping, Guiyom owns the initial property. A matching value
    -- needs no native property write (and must not disturb unrelated atoms).
    if found_modal = modal then return; end if;
    if modal then
      if count = atoms'length then
        raise Program_Error with "XCB modal state property has no bounded capacity";
      end if;
      count := count + 1;
      atoms(count) := self.atom_net_wm_state_modal;
    end if;
    write_cookie := XCB_API.xcb_change_property_checked
      (self.conn, 0, xid, self.atom_net_wm_state, XCB_API.XCB_ATOM_ATOM,
       32, Interfaces.C.unsigned(count), atoms'address);
    raise_on_xcb_error (self, write_cookie, "XCB modal state update failed");
  exception
    when others =>
      if reply /= System.NULL_ADDRESS then XCB_API.free (reply); end if;
      raise;
  end set_modal_hint;

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                         := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0)
  is
    target_snapshot : Guiyom.Display.Resource_Snapshot;
    target_xid      : Interfaces.C.unsigned;
    lease : Guiyom.Display.Resource_Lease;
    ordinary : Boolean := False;
    idx : constant Guiyom.Display.Slot_Index := surface_slot (handle);
  begin
    close_anchor_input (self, handle);
    if not self.snapshot_resource (handle, target_snapshot) or else
       target_snapshot.native_handle = System.NULL_ADDRESS
    then
      return;
    end if;

    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then return; end if;
    ordinary := lease.res.creation_role_recorded and then
      lease.res.creation_role = Guiyom.Ordinary_Menu_Window;
    Guiyom.Display.release (lease);
    if ordinary and then not prepare_ordinary_show
      (self'Unchecked_Access, handle, target_snapshot, input_revision)
    then return; end if;

    target_xid := Interfaces.C.unsigned
                    (to_unsigned_long (target_snapshot.native_handle));

    if self.show_window_call_count_for_test < Natural'last then
      self.show_window_call_count_for_test :=
        self.show_window_call_count_for_test + 1;
    end if;

    self.prepare_transient_for (handle, parent_handle);
    set_modal_hint (self, target_xid, is_modal);

    if activation_mode = Guiyom.No_Activate then
      set_no_activate_hint (self, target_xid);
    end if;

    declare
      cookie : XCB_API.Void_Cookie_T;
    begin
      cookie := XCB_API.xcb_map_window_checked (self.conn, target_xid);
      raise_on_xcb_error
        (self, cookie, "Guiyom.Display.XCB: map window failed");

      if self.map_window_success_count_for_test < Natural'last then
        self.map_window_success_count_for_test :=
          self.map_window_success_count_for_test + 1;
      end if;
    end;
    -- MapRequest precedes this WM request even when XCB reports Unmapped
    -- during an outstanding WM transition. Preserve latest Show order
    -- without blocking for the WM or changing unrelated state atoms.
    request_mapped_modal_state (self, target_xid, is_modal);
    self.pool_mutex.lock;
    if self.surface_scale_states(idx).handle = handle then
      if self.surface_scale_states(idx).anchor_input_gated or else input_revision /= 0 then
        self.surface_scale_states(idx).anchor_input_gated := True;
        self.surface_scale_states(idx).anchor_input_revision := 0;
        self.surface_scale_states(idx).anchor_input_pending_revision := input_revision;
        self.surface_scale_states(idx).anchor_input_pending := True;
        self.anchor_input_barrier_pending := True;
      end if;
    end if;
    self.pool_mutex.unlock;
    -- request_check above has read through a subsequent server reply.
    -- Existing ingress drains the already-read queue before opening input,
    -- including the transition back to ordinary logical placement.
    if ordinary and then not commit_ordinary_show (self'Unchecked_Access, input_revision) then
      close_anchor_input (self, handle);
      service_ordinary_owner (self'Unchecked_Access);
    end if;
  exception when original : others =>
    declare saved : Ada.Exceptions.Exception_Occurrence; begin
      Ada.Exceptions.Save_Occurrence (saved, original);
      if Guiyom.Display.is_valid (lease) then
        begin Guiyom.Display.release (lease); exception when others => null; end;
      end if;
      if ordinary then
        begin ordinary_cancel (self'Unchecked_Access, Guiyom.Display_Channels.Native_Unavailable);
        exception when others => null; end;
      end if;
      Ada.Exceptions.Reraise_Occurrence (saved);
    end;
  end show_window;

  overriding procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
    xid      : Interfaces.C.unsigned;
    cookie   : XCB_API.Void_Cookie_T;
    value    : aliased Interfaces.C.unsigned := XCB_API.STACK_MODE_ABOVE;
  begin
    if not self.snapshot_resource (handle, snapshot) or else
       snapshot.native_handle = System.NULL_ADDRESS
    then
      return;
    end if;

    xid := Interfaces.C.unsigned(to_unsigned_long (snapshot.native_handle));

    cookie := XCB_API.xcb_configure_window_checked
                (conn       => self.conn,
                 window     => xid,
                 value_mask => XCB_API.CONFIG_WINDOW_STACK_MODE,
                 value_list => value'address);
    raise_on_xcb_error
      (self, cookie, "Guiyom.Display.XCB: restack window failed");
  end restack_window;

  overriding procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
    xid      : Interfaces.C.unsigned;
    cookie   : XCB_API.Void_Cookie_T;
  begin
    close_anchor_input (self, handle);
    if not self.snapshot_resource (handle, snapshot) or else
       snapshot.native_handle = System.NULL_ADDRESS
    then
      return;
    end if;

    xid := Interfaces.C.unsigned(to_unsigned_long (snapshot.native_handle));

    if self.hide_window_call_count_for_test < Natural'last then
      self.hide_window_call_count_for_test :=
        self.hide_window_call_count_for_test + 1;
    end if;

    cookie := XCB_API.xcb_unmap_window_checked (self.conn, xid);
    raise_on_xcb_error
      (self, cookie, "Guiyom.Display.XCB: unmap window failed");

    if self.ordinary_owner.phase /= No_Ordinary_Owner and then
       self.ordinary_owner.key.handle = handle
    then
      self.ordinary_owner.unmap_requested := True;
      self.ordinary_owner.readthrough_pending := True;
      self.anchor_input_barrier_pending := True;
    end if;

    if XCB_API.xcb_flush (self.conn) <= 0 then
      raise Program_Error with
        "Guiyom.Display.XCB: failed to flush unmap window";
    end if;
  end hide_window;

  procedure move_window_physical
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     x      : Interfaces.Integer_32;
     y      : Interfaces.Integer_32)
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
    xid      : Interfaces.C.unsigned;
    cookie   : XCB_API.Void_Cookie_T;

    type Value_Array is array (1 .. 2) of Interfaces.Integer_32
    with convention => c;
  begin
    if not self.snapshot_resource (handle, snapshot) or else
       snapshot.native_handle = System.NULL_ADDRESS
    then
      raise Program_Error with
        "Guiyom.Display.XCB: position request requires a native window";
    end if;

    xid := Interfaces.C.unsigned(to_unsigned_long (snapshot.native_handle));
    if xid = 0 then
      raise Program_Error with
        "Guiyom.Display.XCB: position request requires a nonzero XID";
    end if;

    declare
      phys_x : constant Interfaces.Integer_32 := x;
      phys_y : constant Interfaces.Integer_32 := y;
      mask   : constant Interfaces.C.unsigned_short :=
        XCB_API.CONFIG_WINDOW_X or XCB_API.CONFIG_WINDOW_Y;
      values : aliased Value_Array := [phys_x, phys_y];
    begin
      cookie := XCB_API.xcb_configure_window_checked
                  (self.conn, xid, mask, values'address);

      self.configure_window_call_count_for_test :=
        self.configure_window_call_count_for_test + 1;
      self.last_configure_mask_for_test := mask;
      self.last_configure_x_for_test := phys_x;
      self.last_configure_y_for_test := phys_y;

      raise_on_xcb_error
        (self, cookie, "Guiyom.Display.XCB: position request failed");
    end;

    if XCB_API.xcb_flush (self.conn) <= 0 then
      raise Program_Error with
        "Guiyom.Display.XCB: failed to flush position request";
    end if;
  end move_window_physical;

  overriding procedure move_window
    (self : in out Context; handle : Guiyom.Window_Handle;
     x : Guiyom.Coord; y : Guiyom.Coord)
  is
    scale : constant Guiyom.Rational_Scale := current_surface_scale (self, handle);
  begin
    move_window_physical
      (self, handle, to_native_position (x, scale), to_native_position (y, scale));
  end move_window;

  overriding function content_extent_matches
    (self : in out Context; handle : Guiyom.Window_Handle;
     expected : Guiyom.Physical_Size) return Boolean
  is
    resource : Guiyom.Display.Resource_Snapshot;
    width, height : aliased Interfaces.Unsigned_32 := 0;
    status : Interfaces.C.int;
    scales : Guiyom.Scale_Set;
    queued : Boolean;
  begin
    if not self.snapshot_resource (handle, resource) or else
       resource.native_handle = System.Null_Address
    then return False; end if;
    status := native_query_window_extent
      (self.conn, Interfaces.C.unsigned(to_unsigned_long(resource.native_handle)),
       self.root_window, width'Access, height'Access);
    if status /= NATIVE_AREA_AVAILABLE or else width = 0 or else height = 0 then
      raise Guiyom.Display.External_Failure with
        "Guiyom.Display.XCB: content extent observation failed";
    end if;
    if Guiyom.Physical_Coord(width) = expected.width and then
       Guiyom.Physical_Coord(height) = expected.height
    then return True; end if;
    scales := current_surface_scales (self, handle);
    self.set_native_size (handle, Integer(width), Integer(height));
    stage_surface_observation
      (self'Unchecked_Access, handle, scales,
       Guiyom.to_logical_nearest (Guiyom.Physical_Coord(width), scales.display_scale),
       Guiyom.to_logical_nearest (Guiyom.Physical_Coord(height), scales.display_scale),
       Integer(width), Integer(height), resource.size_control_revision, queued,
       defer_to_window => True);
    return False;
  end content_extent_matches;

  overriding function place_anchor
    (self : in out Context; handle : Guiyom.Window_Handle;
     anchor : Guiyom.Desktop_Anchor) return Boolean
  is
    area_x : aliased Interfaces.Integer_32 := 0;
    area_y : aliased Interfaces.Integer_32 := 0;
    area_width : aliased Interfaces.Unsigned_32 := 0;
    area_height : aliased Interfaces.Unsigned_32 := 0;
    status : Interfaces.C.int;
    width : aliased Interfaces.Unsigned_32 := 0;
    height : aliased Interfaces.Unsigned_32 := 0;
    resource : Guiyom.Display.Resource_Snapshot;
    left, top, right, bottom, x, y : Guiyom.Physical_Coord;
  begin
    if anchor.space /= Guiyom.X11_Root_Pixels or else
       anchor.native_root /= Interfaces.Unsigned_32(self.root_window) or else
       not self.snapshot_resource (handle, resource) or else
       resource.native_handle = System.Null_Address
    then
      return False;
    end if;
    status := native_query_window_extent
      (self.conn, Interfaces.C.unsigned(to_unsigned_long(resource.native_handle)),
       self.root_window, width'Access, height'Access);
    if status = NATIVE_AREA_FAILED then
      raise Guiyom.Display.External_Failure with
        "Guiyom.Display.XCB: anchor extent query failed";
    elsif status /= NATIVE_AREA_AVAILABLE then
      return False;
    end if;
    status := native_query_usable_area
      (self.conn, self.root_window, self.atom_net_workarea,
       self.atom_net_current_desktop,
       Interfaces.Integer_32(anchor.rectangle.x),
       Interfaces.Integer_32(anchor.rectangle.y),
       area_x'Access, area_y'Access, area_width'Access, area_height'Access);
    if status = NATIVE_AREA_FAILED then
      raise Guiyom.Display.External_Failure with
        "Guiyom.Display.XCB: anchor usable-area query failed";
    elsif status /= NATIVE_AREA_AVAILABLE or else
          Interfaces.Unsigned_64(width) > Interfaces.Unsigned_64(area_width) or else
          Interfaces.Unsigned_64(height) > Interfaces.Unsigned_64(area_height)
    then
      return False;
    end if;
    left := Guiyom.Physical_Coord(area_x);
    top := Guiyom.Physical_Coord(area_y);
    right := left + Guiyom.Physical_Coord(area_width);
    bottom := top + Guiyom.Physical_Coord(area_height);
    x := Guiyom.Physical_Coord'Max
      (left, Guiyom.Physical_Coord'Min
        (anchor.rectangle.x, right - Guiyom.Physical_Coord(width)));
    y := anchor.rectangle.y + anchor.rectangle.height;
    if y > bottom - Guiyom.Physical_Coord(height) then
      y := anchor.rectangle.y - Guiyom.Physical_Coord(height);
    end if;
    y := Guiyom.Physical_Coord'Max
      (top, Guiyom.Physical_Coord'Min
        (y, bottom - Guiyom.Physical_Coord(height)));
    if x < Guiyom.Physical_Coord(Interfaces.Integer_32'First) or else
       x > Guiyom.Physical_Coord(Interfaces.Integer_32'Last) or else
       y < Guiyom.Physical_Coord(Interfaces.Integer_32'First) or else
       y > Guiyom.Physical_Coord(Interfaces.Integer_32'Last)
    then
      return False;
    end if;
    move_window_physical
      (self, handle, Interfaces.Integer_32(x), Interfaces.Integer_32(y));
    return True;
  end place_anchor;


  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0)
  is
    snapshot   : Guiyom.Display.Resource_Snapshot;
    target_xid : Interfaces.C.unsigned;
    root_win   : Interfaces.C.unsigned;
    ev         : XCB_API.Client_Message_Event_T;
    cookie     : XCB_API.Void_Cookie_T;
  begin
    if self.atom_net_active_window = 0 then
      raise Program_Error with
        "Guiyom.Display.XCB: active-window protocol is unavailable";
    end if;

    if not self.snapshot_resource (handle, snapshot) or else
       snapshot.native_handle = System.NULL_ADDRESS
    then
      raise Program_Error with
        "Guiyom.Display.XCB: active-focus request requires a native window";
    end if;

    target_xid := Interfaces.C.unsigned
                    (to_unsigned_long (snapshot.native_handle));
    root_win   := self.root_window;

    ev.response_type := XCB_API.XCB_CLIENT_MESSAGE;
    ev.format        := 32;
    ev.sequence      := 0;
    ev.window        := target_xid;
    ev.message_type  := self.atom_net_active_window;
    ev.data32(0)     := 1;
    ev.data32(1)     := Interfaces.C.unsigned
                        (Interfaces.Unsigned_64(timestamp) and 16#FFFF_FFFF#);
    ev.data32(2)     := 0;
    ev.data32(3)     := 0;
    ev.data32(4)     := 0;

    declare
      event_mask : constant Interfaces.C.unsigned :=
        XCB_API.XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or
        XCB_API.XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY;
    begin
      cookie := XCB_API.xcb_send_event_checked
                  (self.conn, 0, root_win, event_mask, ev'address);
    end;
    raise_on_xcb_error
      (self, cookie, "Guiyom.Display.XCB: active-focus request failed");

    if XCB_API.xcb_flush (self.conn) <= 0 then
      raise Program_Error with
        "Guiyom.Display.XCB: failed to flush active-focus request";
    end if;
  end request_active_focus;

  overriding function get_fd (self : Context) return Clair.IO.Descriptor is
  begin
    return Clair.IO.Descriptor (XCB_API.xcb_get_file_descriptor (self.conn));
  end get_fd;

  overriding procedure dispatch_events (self : in out Context) is
  begin
    poll_xcb_events
      (ctx                 => self'unchecked_access,
       catch_event_errors  => False,
       clear_flush_failure => self.shutdown_requested);

    if not self.shutdown_requested then
      process_scale_transition_batch (self'unchecked_access);
    end if;
    poll_xcb_events
      (ctx                 => self'unchecked_access,
       catch_event_errors  => False,
       clear_flush_failure => self.shutdown_requested);
    self.flush_pending_events;

    if XCB_API.xcb_flush (self.conn) <= 0 then null; end if;
  end dispatch_events;

  overriding procedure rearm_native_event_ingress
    (self : in out Context) is
  begin
    if self.native_event_delivery_pending and then
       not self.shutdown_requested
    then
      self.send_wake_up_signal;
    end if;
  end rearm_native_event_ingress;

  overriding procedure request_shutdown (self : in out Context) is
  begin
    self.shutdown_requested := True;
  end request_shutdown;

  overriding procedure sever_connection (self : in out Context) is
  begin
    if self.conn /= XCB_API.NULL_CONNECTION then
      XCB_API.xcb_disconnect (self.conn);
      self.conn := XCB_API.NULL_CONNECTION;
    end if;
    retire_ordinary_transport (self);
  end sever_connection;

  procedure retire_native_for_recovery_test
    (self : in out Context; handle : Guiyom.Window_Handle)
  is
    lease : Guiyom.Display.Resource_Lease;
    xid, gc : Interfaces.C.unsigned;
  begin
    self.acquire_resource_lease(handle, lease);
    if not Guiyom.Display.is_valid(lease) then
      raise Program_Error with "XCB recovery retirement requires exact resource";
    end if;
    begin
      if Guiyom.Display.creation_state(lease) /= Guiyom.Display.Creation_Completed
        or else self.conn = XCB_API.NULL_CONNECTION
        or else Guiyom.Display.native_handle(lease) = System.Null_Address
      then
        raise Program_Error with "XCB recovery retirement requires completed native owner";
      end if;
      self.detach_transient_dependents(Guiyom.Display.native_handle(lease));
      xid := Interfaces.C.unsigned(to_unsigned_long(Guiyom.Display.native_handle(lease)));
      gc := Interfaces.C.unsigned(to_unsigned_long(Guiyom.Display.device_context(lease)));
      Guiyom.Display.free_renderer(lease);
      if gc /= 0 then
        raise_on_xcb_error(self, XCB_API.xcb_free_gc_checked(self.conn, gc),
                          "XCB recovery checked GC retirement");
        Guiyom.Display.set_device_context(lease, System.Null_Address);
      end if;
      release_sync_counter(self, handle);
      raise_on_xcb_error(self, XCB_API.xcb_destroy_window_checked(self.conn, xid),
                        "XCB recovery checked Window retirement");
      -- Receipt follows real server consumption, not a NULL-pointer fiction.
      Guiyom.Display.set_native_handle(lease, System.Null_Address);
      self.pool_mutex.lock;
      begin self.window_map.exclude(xid);
      exception when others => self.pool_mutex.unlock; raise; end;
      self.pool_mutex.unlock;
      clear_surface_scale_state(self, handle);
      self.invalidate_creation_incarnation(lease);
      Guiyom.Display.clear_native_resource(lease);
    exception when others => Guiyom.Display.release(lease); raise; end;
    Guiyom.Display.release(lease);
  end retire_native_for_recovery_test;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address)
  is
    win_id : constant Interfaces.C.unsigned
           := Interfaces.C.unsigned(to_unsigned_long (native_handle));
    gc_id  : constant Interfaces.C.unsigned
           := Interfaces.C.unsigned(to_unsigned_long (device_context));
  begin
    if self.conn = XCB_API.NULL_CONNECTION then return; end if;

    if gc_id /= 0 then
      ignore_void_cookie (XCB_API.xcb_free_gc (self.conn, gc_id));
    end if;

    if win_id /= 0 then
      self.pool_mutex.lock;
      declare
        c_cursor : constant XID_Maps.Cursor := self.window_map.find (win_id);
      begin
        if XID_Maps.has_element (c_cursor) then
          release_sync_counter (self, XID_Maps.element (c_cursor));
        end if;
      exception
        when others =>
          self.pool_mutex.unlock;
          raise;
      end;
      self.pool_mutex.unlock;

      if self.ordinary_owner.phase /= No_Ordinary_Owner and then
         self.ordinary_owner.xid = win_id
      then
        ordinary_cancel (self'Unchecked_Access, Guiyom.Display_Channels.Native_Unavailable);
        self.ordinary_owner.unmap_requested := True;
      end if;
      ignore_void_cookie (XCB_API.xcb_destroy_window (self.conn, win_id));
    end if;

    if XCB_API.xcb_flush (self.conn) <= 0 then null; end if;
  end destroy_native_window;

  overriding function get_backend_crash_count (self : Context) return Natural is
  begin
    return self.backend_task_crash_count;
  end get_backend_crash_count;

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index)
  is
    lease      : Guiyom.Display.Resource_Lease;
    frame      : Guiyom.Display.Resource_Frame_Snapshot;
    win_id     : Interfaces.C.unsigned;
    gc_id      : Interfaces.C.unsigned;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;

    if self.block_next_present_for_test then
      declare
        barrier : constant Present_Test_Barrier_Access :=
          self.present_barrier_for_test;
      begin
        self.block_next_present_for_test := False;

        if barrier = null then
          raise Program_Error with
            "Guiyom.Display.XCB: armed present test barrier has no owner";
        end if;

        barrier.entered := True;
        while not barrier.release_requested loop
          delay 0.001;
        end loop;
        self.present_barrier_for_test := null;
        barrier.armed                 := False;
        barrier.completed             := True;
      end;
    end if;

    begin
      frame := Guiyom.Display.snapshot_present_frame (lease, buffer_idx);
      if not frame.valid then
        Guiyom.Display.release (lease);
        return;
      end if;

      win_id := Interfaces.C.unsigned
        (to_unsigned_long (Guiyom.Display.native_handle (lease)));
      gc_id  := Interfaces.C.unsigned
        (to_unsigned_long (Guiyom.Display.device_context (lease)));

      put_image_chunks
        (self        => self,
         win_id      => win_id,
         gc_id       => gc_id,
         pixels_addr => frame.pixels,
         width       => frame.width,
         height      => frame.height);

      finish_present (self, handle);
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;

    Guiyom.Display.release (lease);
  end present;

end Guiyom.Display.XCB;
