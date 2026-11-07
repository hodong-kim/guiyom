-- ===========================================================================
-- guiyom-c.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ===========================================================================
with Ada.Exceptions;
with Ada.Unchecked_Conversion;
with System.Address_To_Access_Conversions;
with Clair.Event_Loop;
with Clair.Status;
with Clair.Log;
with Guiyom.Session;
with Guiyom.Session.Event_Source;
with Guiyom.Events;
with Guiyom.Default_Runtime;
with Guiyom.Runtime;
with Guiyom.Widget.Window;
with Guiyom.Widget.Button;
with Guiyom.Widget.Switch;
with Guiyom.Widget.Check_Box;
with Guiyom.Widget.Radio_Button;
with Guiyom.Widget.Radio_Button.Managed_Groups;
with Guiyom.Widget.Combo_Box;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Frame;
with Guiyom.Widget.Toggle_Base;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Area;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Box;
with Guiyom.Widget.Layout.Form;
with Guiyom.Widget.List_View;
with Guiyom.Adapters;
with Ada.Unchecked_Deallocation;

package body Guiyom.C is

  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Listener_Id;
  use type Interfaces.C.int;
  use type C_Int64;
  use type C_UInt32;
  use type C_UInt64;
  use type Ada.Exceptions.Exception_Id;
  use type Clair.Status.Code;
  use type Interfaces.Integer_32;
  use type Interfaces.C.Strings.chars_ptr;
  use type System.Address;

  protected type Host_Use_Control is
    procedure begin_operation (status : out C_Status);
    procedure end_operation;
    procedure begin_window_create (status : out C_Status);
    procedure commit_window_create;
    procedure begin_close (status : out C_Status);
    procedure release_window (status : out C_Status);
  private
    closing           : Boolean := False;
    active_operations : Natural := 0;
    active_windows    : Natural := 0;
  end Host_Use_Control;

  protected body Host_Use_Control is
    procedure begin_operation (status : out C_Status) is
    begin
      if closing then
        status := C_STATUS_INVALID_STATE;
      elsif active_operations = Natural'last then
        status := C_STATUS_INTERNAL_ERROR;
      else
        active_operations := active_operations + 1;
        status := C_STATUS_OK;
      end if;
    end begin_operation;

    procedure end_operation is
    begin
      if active_operations = 0 then
        raise Program_Error with
          "Guiyom.C: host operation accounting underflow";
      end if;
      active_operations := active_operations - 1;
    end end_operation;

    procedure begin_window_create (status : out C_Status) is
    begin
      if closing then
        status := C_STATUS_INVALID_STATE;
      elsif active_operations = Natural'last then
        status := C_STATUS_INTERNAL_ERROR;
      elsif active_windows = Natural'last then
        status := C_STATUS_OUT_OF_MEMORY;
      else
        active_operations := active_operations + 1;
        status := C_STATUS_OK;
      end if;
    end begin_window_create;

    procedure commit_window_create is
    begin
      if active_operations = 0 or else active_windows = Natural'last then
        raise Program_Error with
          "Guiyom.C: invalid host Window creation accounting";
      end if;
      active_operations := active_operations - 1;
      active_windows := active_windows + 1;
    end commit_window_create;

    procedure begin_close (status : out C_Status) is
    begin
      if closing then
        status := C_STATUS_OK;
      elsif active_operations /= 0 or else active_windows /= 0 then
        status := C_STATUS_INVALID_STATE;
      else
        closing := True;
        status := C_STATUS_OK;
      end if;
    end begin_close;

    procedure release_window (status : out C_Status) is
    begin
      if active_windows = 0 then
        status := C_STATUS_INTERNAL_ERROR;
      else
        active_windows := active_windows - 1;
        status := C_STATUS_OK;
      end if;
    end release_window;

  end Host_Use_Control;

  protected type Window_Use_Control is
    procedure begin_call (status : out C_Status);
    procedure end_call;
    procedure begin_destroy (status : out C_Status);
    procedure finish_destroy_attempt;
  private
    closing      : Boolean := False;
    destroy_busy : Boolean := False;
    active_calls : Natural := 0;
  end Window_Use_Control;

  protected body Window_Use_Control is
    procedure begin_call (status : out C_Status) is
    begin
      if closing or else destroy_busy then
        status := C_STATUS_INVALID_STATE;
      elsif active_calls = Natural'last then
        status := C_STATUS_INTERNAL_ERROR;
      else
        active_calls := active_calls + 1;
        status := C_STATUS_OK;
      end if;
    end begin_call;

    procedure end_call is
    begin
      if active_calls = 0 then
        raise Program_Error with
          "Guiyom.C: Window call accounting underflow";
      end if;
      active_calls := active_calls - 1;
    end end_call;

    procedure begin_destroy (status : out C_Status) is
    begin
      if destroy_busy or else active_calls /= 0 then
        status := C_STATUS_INVALID_STATE;
      else
        closing := True;
        destroy_busy := True;
        status := C_STATUS_OK;
      end if;
    end begin_destroy;

    procedure finish_destroy_attempt is
    begin
      if not destroy_busy then
        raise Program_Error with
          "Guiyom.C: Window destroy accounting mismatch";
      end if;
      destroy_busy := False;
    end finish_destroy_attempt;
  end Window_Use_Control;

  type Host_Context is limited record
    event_loop       : aliased Clair.Event_Loop.Context;
    default_runtime  : aliased Guiyom.Default_Runtime.Owner;
    session          : aliased Guiyom.Session.Context;
    event_source     : Guiyom.Session.Event_Source.Context;
    use_control      : Host_Use_Control;
    loop_ready       : Boolean := False;
    runtime_owned    : Boolean := False;
    session_owned    : Boolean := False;
    source_ready     : Boolean := False;
  end record;

  package Host_Context_Conversions is new
    System.Address_To_Access_Conversions (Host_Context);
  subtype Host_Context_Access is Host_Context_Conversions.Object_Pointer;
  use type Host_Context_Access;

  type Window_Context is limited record
    owner   : Host_Context_Access := null;
    handle  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    control : Window_Use_Control;
  end record;

  package Window_Context_Conversions is new
    System.Address_To_Access_Conversions (Window_Context);
  subtype Window_Context_Access is Window_Context_Conversions.Object_Pointer;
  use type Window_Context_Access;

  procedure free_window_context is new Ada.Unchecked_Deallocation
    (object => Window_Context,
     name   => Window_Context_Access);

  package Runtime_Context_Conversions is new
    System.Address_To_Access_Conversions (Guiyom.Runtime.Context);
  use type Runtime_Context_Conversions.Object_Pointer;

  package Widget_Address_Conversions is new
    System.Address_To_Access_Conversions (Guiyom.Widget.Object'class);

  function widget_from_address (address : System.Address)
  return Guiyom.Widget.Widget_Access is
  begin
    if address = System.NULL_ADDRESS then
      return null;
    end if;
    return Guiyom.Widget.Widget_Access
      (Widget_Address_Conversions.to_pointer (address));
  end widget_from_address;

  function address_from_widget (widget : Guiyom.Widget.Widget_Access)
  return System.Address is
  begin
    if widget = null then
      return System.NULL_ADDRESS;
    end if;
    return Widget_Address_Conversions.to_address
      (Widget_Address_Conversions.Object_Pointer (widget));
  end address_from_widget;

  procedure free_host_context is new Ada.Unchecked_Deallocation
    (object => Host_Context,
     name   => Host_Context_Access);

  function map_clair_status (status : Clair.Status.Code) return C_Status;
  function map_exception
    (error : Ada.Exceptions.Exception_Occurrence) return C_Status;
  function map_session_exception
    (session : in out Guiyom.Session.Context;
     error   : Ada.Exceptions.Exception_Occurrence) return C_Status;
  function context_create_common
    (result  : Context_Access;
     runtime : access Guiyom.Runtime.Context)
  return C_Status;
  function begin_window_call
    (handle : Window;
     item   : out Window_Context_Access) return C_Status;
  procedure end_window_call (item : Window_Context_Access);

  function checked_extent (value : C_Int64) return Guiyom.Extent;
  function window_creation_role_is_valid
    (value : C_Window_Creation_Role) return Boolean;
  function to_ada_window_creation_policy
    (value : C_Window_Creation_Role)
  return Guiyom.Window_Creation_Policy;
  function event_type_is_valid (value : C_Event_Type) return Boolean;
  function to_ada_event_type
    (value : C_Event_Type) return Guiyom.Events.Event_Type;
  function to_ada_policy (value : C_Size_Policy) return Guiyom.Size_Policy;
  function to_c_policy (value : Guiyom.Size_Policy) return C_Size_Policy;
  function to_c_usable_area_result
    (value : Guiyom.Usable_Area_Query_Result)
  return C_Usable_Area_Query_Result;

  function to_c_usable_area_result
    (value : Guiyom.Usable_Area_Query_Result)
  return C_Usable_Area_Query_Result
  is
    result : C_Usable_Area_Query_Result :=
      C_DEFAULT_USABLE_AREA_QUERY_RESULT;
  begin
    case value.status is
      when Guiyom.Usable_Area_Available =>
        result.status := C_USABLE_AREA_AVAILABLE;
        result.x      := C_Int64(value.area.x);
        result.y      := C_Int64(value.area.y);
        result.width  := C_Int64(value.area.width);
        result.height := C_Int64(value.area.height);
      when Guiyom.Usable_Area_Unavailable =>
        result.status := C_USABLE_AREA_UNAVAILABLE;
      when Guiyom.Usable_Area_Unsupported =>
        result.status := C_USABLE_AREA_UNSUPPORTED;
      when Guiyom.Usable_Area_Failed =>
        result.status := C_USABLE_AREA_FAILED;
    end case;
    return result;
  end to_c_usable_area_result;

  function map_clair_status (status : Clair.Status.Code) return C_Status is
  begin
    if status = Clair.Status.OK then
      return C_STATUS_OK;
    elsif status = Clair.Status.INVALID_ARGUMENT or else
          status = Clair.Status.RANGE_ERROR
    then
      return C_STATUS_INVALID_ARGUMENT;
    elsif status = Clair.Status.INVALID_HANDLE then
      return C_STATUS_INVALID_HANDLE;
    elsif status = Clair.Status.INVALID_STATE then
      return C_STATUS_INVALID_STATE;
    elsif status = Clair.Status.CONTRACT_VIOLATION then
      return C_STATUS_CONTRACT_VIOLATION;
    elsif status = Clair.Status.OUT_OF_MEMORY then
      return C_STATUS_OUT_OF_MEMORY;
    elsif status = Clair.Status.INTERNAL_ERROR or else
          status = Clair.Status.CALLBACK_FAILED
    then
      return C_STATUS_INTERNAL_ERROR;
    end if;

    return C_STATUS_EXTERNAL_FAILURE;
  end map_clair_status;

  function map_exception
    (error : Ada.Exceptions.Exception_Occurrence) return C_Status
  is
    id : constant Ada.Exceptions.Exception_Id :=
      Ada.Exceptions.exception_identity (error);
  begin
    if id = Storage_Error'identity then
      return C_STATUS_OUT_OF_MEMORY;
    elsif id = Program_Error'identity or else
          id = Constraint_Error'identity or else
          id = Tasking_Error'identity
    then
      return C_STATUS_INTERNAL_ERROR;
    end if;

    -- Backend/provider packages may raise target-specific exceptions while the
    -- C boundary intentionally remains backend-neutral.
    return C_STATUS_EXTERNAL_FAILURE;
  end map_exception;

  function map_session_exception
    (session : in out Guiyom.Session.Context;
     error   : Ada.Exceptions.Exception_Occurrence) return C_Status
  is
    status : Clair.Status.Code := Clair.Status.OK;
  begin
    begin
      status := Guiyom.Session.get_lifecycle_failure_status (session);
    exception
      when others =>
        return map_exception (error);
    end;

    if status /= Clair.Status.OK then
      return map_clair_status (status);
    end if;
    return map_exception (error);
  end map_session_exception;

  procedure remember_failure
    (primary : in out C_Status;
     next    : C_Status) is
  begin
    if primary = C_STATUS_OK and then next /= C_STATUS_OK then
      primary := next;
    end if;
  end remember_failure;

  procedure teardown_host
    (host    : in out Host_Context_Access;
     primary : in out C_Status)
  is
    status : Clair.Status.Code;
    next   : C_Status;
  begin
    if host = null then
      return;
    end if;

    -- A failed registration may retain cleanup ownership without readiness.
    -- An initialized Session is sufficient to require the empty-safe cleanup.
    if host.session_owned then
      status := Guiyom.Session.Event_Source.unregister (host.event_source);
      if status /= Clair.Status.OK then
        remember_failure (primary, map_clair_status (status));
        return;
      end if;
      host.source_ready := False;
    end if;

    if host.session_owned then
      begin
        Guiyom.Session.finalize (host.session);
        host.session_owned := False;
      exception
        when error : others =>
          next := map_session_exception (host.session, error);
          remember_failure (primary, next);
          begin
            if Guiyom.Session.is_closed (host.session) then
              host.session_owned := False;
            else
              return;
            end if;
          exception
            when observation_error : others =>
              remember_failure (primary, map_exception (observation_error));
              return;
          end;
      end;
    end if;

    if host.runtime_owned then
      status := Guiyom.Default_Runtime.finalize (host.default_runtime);
      if Guiyom.Default_Runtime.is_empty (host.default_runtime) then
        host.runtime_owned := False;
      end if;
      if status /= Clair.Status.OK then
        remember_failure (primary, map_clair_status (status));
      end if;
      if host.runtime_owned then
        return;
      end if;
    end if;

    if host.loop_ready then
      status := Clair.Event_Loop.finalize (host.event_loop);
      if status /= Clair.Status.OK then
        remember_failure (primary, map_clair_status (status));
        return;
      end if;
      host.loop_ready := False;
    end if;

    free_host_context (host);
  end teardown_host;

  function context_create_common
    (result  : Context_Access;
     runtime : access Guiyom.Runtime.Context)
  return C_Status
  is
    host              : Host_Context_Access := null;
    effective_runtime : access Guiyom.Runtime.Context := runtime;
    status            : Clair.Status.Code;
    primary           : C_Status := C_STATUS_OK;
  begin
    if result = null then
      return C_STATUS_INVALID_ARGUMENT;
    elsif result.all /= NULL_CONTEXT then
      return C_STATUS_INVALID_STATE;
    end if;

    begin
      host := new Host_Context;
    exception
      when Storage_Error =>
        return C_STATUS_OUT_OF_MEMORY;
      when others =>
        return C_STATUS_INTERNAL_ERROR;
    end;

    status := Clair.Event_Loop.initialize (host.event_loop);
    if status /= Clair.Status.OK then
      primary := map_clair_status (status);
      free_host_context (host);
      return primary;
    end if;
    host.loop_ready := True;

    if effective_runtime = null then
      status := Guiyom.Default_Runtime.initialize (host.default_runtime);
      host.runtime_owned := not Guiyom.Default_Runtime.is_empty
        (host.default_runtime);
      if status /= Clair.Status.OK then
        primary := map_clair_status (status);
        teardown_host (host, primary);
        if host /= null then
          result.all := Context
            (Host_Context_Conversions.To_Address (host));
        end if;
        return primary;
      end if;

      effective_runtime := Guiyom.Default_Runtime.get_runtime
        (host.default_runtime);
    end if;

    begin
      Guiyom.Session.initialize (host.session, effective_runtime.all);
      host.session_owned := True;
    exception
      when error : others =>
        primary := map_session_exception (host.session, error);
        begin
          host.session_owned := not Guiyom.Session.is_closed (host.session);
        exception
          when observation_error : others =>
            host.session_owned := True;
            remember_failure (primary, map_exception (observation_error));
        end;
        teardown_host (host, primary);
        if host /= null then
          result.all := Context
            (Host_Context_Conversions.To_Address (host));
        end if;
        return primary;
    end;

    status := Guiyom.Session.Event_Source.register
      (host.event_source,
       host.event_loop'unchecked_access,
       host.session'unchecked_access);
    if status /= Clair.Status.OK then
      primary := map_clair_status (status);
      teardown_host (host, primary);
      if host /= null then
        result.all := Context
          (Host_Context_Conversions.To_Address (host));
      end if;
      return primary;
    end if;
    host.source_ready := True;

    result.all := Context (Host_Context_Conversions.To_Address (host));
    return C_STATUS_OK;
  exception
    when error : others =>
      primary := map_exception (error);
      teardown_host (host, primary);
      if result /= null and then host /= null then
        result.all := Context (Host_Context_Conversions.To_Address (host));
      end if;
      return primary;
  end context_create_common;

  function context_create (result : Context_Access) return C_Status is
  begin
    return context_create_common (result, null);
  end context_create;

  function context_create_with_runtime_for_test
    (result          : Context_Access;
     runtime_address : System.Address)
  return C_Status
  is
    runtime : constant Runtime_Context_Conversions.Object_Pointer :=
      Runtime_Context_Conversions.To_Pointer (runtime_address);
  begin
    if runtime = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    return context_create_common (result, runtime);
  end context_create_with_runtime_for_test;

  function context_session_address_for_test
    (handle : Context) return System.Address
  is
    host : Host_Context_Access := null;
  begin
    if handle = NULL_CONTEXT then
      return System.NULL_ADDRESS;
    end if;

    host := Host_Context_Conversions.To_Pointer (System.Address(handle));
    if host = null or else not host.session_owned then
      return System.NULL_ADDRESS;
    end if;

    return host.session'address;
  exception
    when others =>
      return System.NULL_ADDRESS;
  end context_session_address_for_test;

  function context_destroy (handle : Context_Access) return C_Status
  is
    host           : Host_Context_Access;
    primary        : C_Status := C_STATUS_OK;
    control_status : C_Status;
  begin
    if handle = null then
      return C_STATUS_INVALID_ARGUMENT;
    elsif handle.all = NULL_CONTEXT then
      return C_STATUS_INVALID_HANDLE;
    end if;

    host := Host_Context_Conversions.To_Pointer (System.Address(handle.all));
    if host = null then
      return C_STATUS_INVALID_HANDLE;
    end if;

    host.use_control.begin_close (control_status);
    if control_status /= C_STATUS_OK then
      return control_status;
    end if;

    teardown_host (host, primary);
    if host = null then
      handle.all := NULL_CONTEXT;
    end if;
    return primary;
  exception
    when error : others =>
      return map_exception (error);
  end context_destroy;

  function context_iterate
    (handle         : Context;
     timeout_ms     : C_Int64;
     dispatched_out : C_Bool_Access)
  return C_Status
  is
    host           : Host_Context_Access;
    dispatched     : Boolean := False;
    status         : Clair.Status.Code;
    result_status  : C_Status := C_STATUS_OK;
    call_started   : Boolean := False;
  begin
    if dispatched_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    dispatched_out.all := Interfaces.C.C_bool(False);

    if handle = NULL_CONTEXT then
      return C_STATUS_INVALID_HANDLE;
    elsif timeout_ms < 0 then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    host := Host_Context_Conversions.To_Pointer (System.Address(handle));
    if host = null then
      return C_STATUS_INVALID_HANDLE;
    end if;

    host.use_control.begin_operation (result_status);
    if result_status /= C_STATUS_OK then
      return result_status;
    end if;
    call_started := True;

    if not host.loop_ready or else
       not host.session_owned or else
       not host.source_ready
    then
      result_status := C_STATUS_INVALID_STATE;
    else
      status := Clair.Event_Loop.iterate
        (host.event_loop, Clair.Event_Loop.Milliseconds(timeout_ms), dispatched);
      result_status := map_clair_status (status);
      if result_status = C_STATUS_OK then
        dispatched_out.all := Interfaces.C.C_bool(dispatched);
      end if;
    end if;

    host.use_control.end_operation;
    call_started := False;
    return result_status;
  exception
    when error : others =>
      if call_started and then host /= null then
        begin
          host.use_control.end_operation;
        exception
          when others => null;
        end;
      end if;
      return map_exception (error);
  end context_iterate;

  function context_query_usable_area
    (handle     : Context;
     x          : C_Int64;
     y          : C_Int64;
     result_out : C_Usable_Area_Query_Result_Access)
  return C_Status
  is
    host         : Host_Context_Access := null;
    status       : C_Status := C_STATUS_OK;
    query_result : Guiyom.Usable_Area_Query_Result;
    call_started : Boolean := False;
  begin
    if result_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    result_out.all := C_DEFAULT_USABLE_AREA_QUERY_RESULT;

    if handle = NULL_CONTEXT then
      return C_STATUS_INVALID_HANDLE;
    end if;

    host := Host_Context_Conversions.To_Pointer (System.Address(handle));
    if host = null then
      return C_STATUS_INVALID_HANDLE;
    end if;

    host.use_control.begin_operation (status);
    if status /= C_STATUS_OK then
      return status;
    end if;
    call_started := True;

    if not host.loop_ready or else
       not host.session_owned or else
       not host.source_ready
    then
      status := C_STATUS_INVALID_STATE;
    else
      query_result := Guiyom.Session.query_usable_area
        (host.session, Guiyom.Coord(x), Guiyom.Coord(y));
      result_out.all := to_c_usable_area_result (query_result);
    end if;

    host.use_control.end_operation;
    call_started := False;
    return status;
  exception
    when error : others =>
      if call_started and then host /= null then
        begin
          host.use_control.end_operation;
        exception
          when others => null;
        end;
      end if;
      return map_exception (error);
  end context_query_usable_area;

  function begin_window_call
    (handle : Window;
     item   : out Window_Context_Access) return C_Status
  is
    status : C_Status;
  begin
    item := null;
    if handle = NULL_WINDOW then
      return C_STATUS_INVALID_HANDLE;
    end if;

    item := Window_Context_Conversions.To_Pointer (System.Address(handle));
    if item = null then
      return C_STATUS_INVALID_HANDLE;
    end if;

    item.control.begin_call (status);
    if status /= C_STATUS_OK then
      item := null;
      return status;
    end if;

    if item.owner = null then
      item.control.end_call;
      item := null;
      return C_STATUS_INTERNAL_ERROR;
    end if;

    return C_STATUS_OK;
  exception
    when error : others =>
      if item /= null then
        begin
          item.control.end_call;
        exception
          when others => null;
        end;
        item := null;
      end if;
      return map_exception (error);
  end begin_window_call;

  procedure end_window_call (item : Window_Context_Access) is
  begin
    if item = null then
      raise Program_Error with "Guiyom.C: null Window call owner";
    end if;
    item.control.end_call;
  end end_window_call;

  function window_create
    (host_context : Context;
     width        : Interfaces.C.int;
     height       : Interfaces.C.int;
     title        : C_String;
     role         : C_Window_Creation_Role;
     accepted_out : C_Bool_Access;
     result       : Window_Access)
  return C_Status
  is
    host              : Host_Context_Access := null;
    item              : Window_Context_Access := null;
    status            : C_Status := C_STATUS_OK;
    operation_started : Boolean := False;
    width_value       : Integer;
    height_value      : Integer;
  begin
    if accepted_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    accepted_out.all := Interfaces.C.C_bool(False);

    if result = null or else title = Interfaces.C.Strings.Null_Ptr then
      return C_STATUS_INVALID_ARGUMENT;
    elsif not window_creation_role_is_valid (role) then
      return C_STATUS_INVALID_ARGUMENT;
    elsif result.all /= NULL_WINDOW then
      return C_STATUS_INVALID_STATE;
    elsif host_context = NULL_CONTEXT then
      return C_STATUS_INVALID_HANDLE;
    end if;

    begin
      width_value  := Integer(width);
      height_value := Integer(height);
    exception
      when Constraint_Error =>
        return C_STATUS_INVALID_ARGUMENT;
    end;

    if width_value <= 0 or else height_value <= 0 then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    host := Host_Context_Conversions.To_Pointer (System.Address(host_context));
    if host = null then
      return C_STATUS_INVALID_HANDLE;
    elsif not host.loop_ready or else
          not host.session_owned or else
          not host.source_ready
    then
      return C_STATUS_INVALID_STATE;
    end if;

    host.use_control.begin_window_create (status);
    if status /= C_STATUS_OK then
      return status;
    end if;
    operation_started := True;

    begin
      item := new Window_Context'
        (owner   => host,
         handle  => Guiyom.Widget.Window.NULL_HANDLE,
         control => <>);
    exception
      when Storage_Error =>
        host.use_control.end_operation;
        operation_started := False;
        return C_STATUS_OUT_OF_MEMORY;
      when error : others =>
        host.use_control.end_operation;
        operation_started := False;
        return map_exception (error);
    end;

    begin
      item.handle := Guiyom.Widget.Window.create
        (context             => host.session'unchecked_access,
         initial_client_size =>
           (width  => Guiyom.Extent(width_value),
            height => Guiyom.Extent(height_value)),
         title               => Interfaces.C.Strings.Value (title),
         policy              => to_ada_window_creation_policy (role));
    exception
      when Guiyom.Widget.Window.Unsupported_Creation_Policy =>
        free_window_context (item);
        host.use_control.end_operation;
        operation_started := False;
        return C_STATUS_OK;
      when error : others =>
        free_window_context (item);
        host.use_control.end_operation;
        operation_started := False;
        return map_exception (error);
    end;

    host.use_control.commit_window_create;
    operation_started := False;
    result.all := Window (Window_Context_Conversions.To_Address (item));
    accepted_out.all := Interfaces.C.C_bool(True);
    return C_STATUS_OK;
  exception
    when error : others =>
      if operation_started and then host /= null then
        begin
          host.use_control.end_operation;
        exception
          when others => null;
        end;
      end if;
      if item /= null then
        begin
          if not item.handle.is_null then
            Guiyom.Widget.Window.destroy (item.handle);
          end if;
        exception
          when others => null;
        end;
        free_window_context (item);
      end if;
      return map_exception (error);
  end window_create;

  function window_destroy (handle : Window_Access) return C_Status
  is
    item        : Window_Context_Access := null;
    host        : Host_Context_Access;
    status      : C_Status;
    destroy_begun : Boolean := False;
  begin
    if handle = null then
      return C_STATUS_INVALID_ARGUMENT;
    elsif handle.all = NULL_WINDOW then
      return C_STATUS_INVALID_HANDLE;
    end if;

    item := Window_Context_Conversions.To_Pointer (System.Address(handle.all));
    if item = null then
      return C_STATUS_INVALID_HANDLE;
    end if;

    item.control.begin_destroy (status);
    if status /= C_STATUS_OK then
      return status;
    end if;
    destroy_begun := True;
    host := item.owner;
    if host = null then
      item.control.finish_destroy_attempt;
      return C_STATUS_INTERNAL_ERROR;
    end if;

    begin
      if not item.handle.is_null then
        Guiyom.Widget.Window.destroy (item.handle);
      end if;
    exception
      when error : others =>
        item.control.finish_destroy_attempt;
        destroy_begun := False;
        return map_exception (error);
    end;

    host.use_control.release_window (status);
    if status /= C_STATUS_OK then
      item.control.finish_destroy_attempt;
      destroy_begun := False;
      return status;
    end if;

    item.control.finish_destroy_attempt;
    destroy_begun := False;
    item.owner := null;
    free_window_context (item);
    handle.all := NULL_WINDOW;
    return C_STATUS_OK;
  exception
    when error : others =>
      if destroy_begun and then item /= null then
        begin
          item.control.finish_destroy_attempt;
        exception
          when others => null;
        end;
      end if;
      return map_exception (error);
  end window_destroy;

  function window_add_child
    (handle                    : Window;
     child                     : Widget;
     ownership_transferred_out : C_Bool_Access)
  return C_Status
  is
    item   : Window_Context_Access := null;
    target : Guiyom.Widget.Widget_Access;
    parent : Guiyom.Widget.Widget_Access := null;
    status : C_Status;
  begin
    if ownership_transferred_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    ownership_transferred_out.all := Interfaces.C.C_bool(False);

    if child = NULL_WIDGET then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    target := widget_from_address (System.Address(child));
    if target = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    status := begin_window_call (handle, item);
    if status /= C_STATUS_OK then
      return status;
    end if;

    begin
      parent := target.get_parent_retained;
      if parent /= null then
        Guiyom.Widget.release_live (parent);
        parent := null;
        end_window_call (item);
        item := null;
        return C_STATUS_INVALID_STATE;
      end if;

      item.handle.add_child (target);
      ownership_transferred_out.all := Interfaces.C.C_bool(True);
    exception
      when error : others =>
        if parent /= null then
          Guiyom.Widget.release_live (parent);
          parent := null;
        end if;
        begin
          ownership_transferred_out.all :=
            Interfaces.C.C_bool(target.get_parent /= null);
        exception
          when others =>
            -- An uncertain ownership observation must fail safe: the caller
            -- must not destroy storage that may already belong to the Window.
            ownership_transferred_out.all := Interfaces.C.C_bool(True);
        end;
        end_window_call (item);
        item := null;
        return map_exception (error);
    end;
    end_window_call (item);
    item := null;
    return C_STATUS_OK;
  exception
    when error : others =>
      if parent /= null then
        begin
          Guiyom.Widget.release_live (parent);
        exception
          when others => null;
        end;
      end if;
      if item /= null then
        begin
          end_window_call (item);
        exception
          when others => null;
        end;
      end if;
      return map_exception (error);
  end window_add_child;

  function window_set_visible
    (handle : Window;
     state  : Interfaces.C.C_bool)
  return C_Status
  is
    item   : Window_Context_Access := null;
    status : C_Status;
  begin
    status := begin_window_call (handle, item);
    if status /= C_STATUS_OK then
      return status;
    end if;

    begin
      item.handle.set_visible (Boolean(state));
    exception
      when error : others =>
        end_window_call (item);
        return map_exception (error);
    end;
    end_window_call (item);
    return C_STATUS_OK;
  exception
    when error : others =>
      if item /= null then
        begin
          end_window_call (item);
        exception
          when others => null;
        end;
      end if;
      return map_exception (error);
  end window_set_visible;

  function window_request_client_size
    (handle       : Window;
     width        : C_Int64;
     height       : C_Int64;
     accepted_out : C_Bool_Access)
  return C_Status
  is
    item     : Window_Context_Access := null;
    status   : C_Status;
    accepted : Boolean;
  begin
    if accepted_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    accepted_out.all := Interfaces.C.C_bool(False);

    if width <= 0 or else height <= 0 then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    status := begin_window_call (handle, item);
    if status /= C_STATUS_OK then
      return status;
    end if;

    begin
      accepted := item.handle.request_client_size
        ((width  => Guiyom.Extent(width),
          height => Guiyom.Extent(height)));
    exception
      when error : others =>
        end_window_call (item);
        item := null;
        return map_exception (error);
    end;

    end_window_call (item);
    item := null;
    accepted_out.all := Interfaces.C.C_bool(accepted);
    return C_STATUS_OK;
  exception
    when error : others =>
      if item /= null then
        begin
          end_window_call (item);
        exception
          when others => null;
        end;
      end if;
      return map_exception (error);
  end window_request_client_size;

  function window_request_position
    (handle       : Window;
     x            : C_Int64;
     y            : C_Int64;
     accepted_out : C_Bool_Access)
  return C_Status
  is
    item     : Window_Context_Access := null;
    status   : C_Status;
    accepted : Boolean;
  begin
    if accepted_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    accepted_out.all := Interfaces.C.C_bool(False);

    status := begin_window_call (handle, item);
    if status /= C_STATUS_OK then
      return status;
    end if;

    begin
      accepted := item.handle.request_position
        (Guiyom.Coord(x), Guiyom.Coord(y));
    exception
      when error : others =>
        end_window_call (item);
        item := null;
        return map_exception (error);
    end;

    end_window_call (item);
    item := null;
    accepted_out.all := Interfaces.C.C_bool(accepted);
    return C_STATUS_OK;
  exception
    when error : others =>
      if item /= null then
        begin
          end_window_call (item);
        exception
          when others => null;
        end;
      end if;
      return map_exception (error);
  end window_request_position;

  function window_add_listener
    (handle     : Window;
     event_type : C_Event_Type;
     handler    : C_Event_Handler;
     user_data  : System.Address;
     result     : Listener_Id_Access)
  return C_Status
  is
    item   : Window_Context_Access := null;
    status : C_Status;
    id     : Guiyom.Widget.Listener_Id;
  begin
    if result = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    result.all := 0;
    if handler = null or else not event_type_is_valid (event_type) then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    status := begin_window_call (handle, item);
    if status /= C_STATUS_OK then
      return status;
    end if;

    begin
      id := item.handle.add_c_listener
        (to_ada_event_type (event_type),
         Guiyom.Widget.C_Event_Handler(handler),
         user_data);
    exception
      when error : others =>
        end_window_call (item);
        return map_exception (error);
    end;
    end_window_call (item);

    if id = Guiyom.Widget.NULL_LISTENER_ID then
      return C_STATUS_INTERNAL_ERROR;
    end if;
    result.all := Listener_Id(id);
    return C_STATUS_OK;
  exception
    when error : others =>
      if item /= null then
        begin
          end_window_call (item);
        exception
          when others => null;
        end;
      end if;
      return map_exception (error);
  end window_add_listener;

  function window_remove_listener
    (handle     : Window;
     event_type : C_Event_Type;
     id         : Listener_Id)
  return C_Status
  is
    item   : Window_Context_Access := null;
    status : C_Status;
  begin
    if not event_type_is_valid (event_type) or else id = 0 then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    status := begin_window_call (handle, item);
    if status /= C_STATUS_OK then
      return status;
    end if;

    begin
      item.handle.remove_listener
        (to_ada_event_type (event_type),
         Guiyom.Widget.Listener_Id(id));
    exception
      when error : others =>
        end_window_call (item);
        return map_exception (error);
    end;
    end_window_call (item);
    return C_STATUS_OK;
  exception
    when error : others =>
      if item /= null then
        begin
          end_window_call (item);
        exception
          when others => null;
        end;
      end if;
      return map_exception (error);
  end window_remove_listener;

  function checked_extent (value : C_Int64) return Guiyom.Extent is
  begin
    -- C_Int64 and Guiyom.Coord are both signed 64-bit types.  Consequently,
    -- every non-negative C_Int64 value is representable by Guiyom.Extent.
    if value < 0 then
      raise Constraint_Error with "C extent is outside Guiyom.Extent";
    end if;

    return Guiyom.Extent(value);
  end checked_extent;

  function window_creation_role_is_valid
    (value : C_Window_Creation_Role) return Boolean is
  begin
    return value = C_WINDOW_CREATION_ROLE_ORDINARY or else
      value = C_WINDOW_CREATION_ROLE_NON_ACTIVATING_AUXILIARY;
  end window_creation_role_is_valid;

  function to_ada_window_creation_policy
    (value : C_Window_Creation_Role)
  return Guiyom.Window_Creation_Policy is
  begin
    case value is
      when C_WINDOW_CREATION_ROLE_ORDINARY =>
        return Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
      when C_WINDOW_CREATION_ROLE_NON_ACTIVATING_AUXILIARY =>
        return (role => Guiyom.Non_Activating_Auxiliary_Window);
      when others =>
        raise Constraint_Error with
          "C Window creation role is outside the public ABI";
    end case;
  end to_ada_window_creation_policy;

  function event_type_is_valid (value : C_Event_Type) return Boolean is
  begin
    return value in C_EVENT_NONE .. C_EVENT_SYSTEM_ERROR;
  end event_type_is_valid;

  function to_ada_event_type
    (value : C_Event_Type) return Guiyom.Events.Event_Type is
  begin
    case value is
      when C_EVENT_NONE                 => return Guiyom.Events.None;
      when C_EVENT_WINDOW_REALIZED      => return Guiyom.Events.Window_Realized;
      when C_EVENT_WINDOW_REDRAW_NEEDED => return Guiyom.Events.Window_Redraw_Needed;
      when C_EVENT_WINDOW_CLOSE         => return Guiyom.Events.Window_Close;
      when C_EVENT_WINDOW_RESIZE        => return Guiyom.Events.Window_Resize;
      when C_EVENT_MOUSE_BUTTON_PRESS   => return Guiyom.Events.Mouse_Button_Press;
      when C_EVENT_MOUSE_BUTTON_RELEASE => return Guiyom.Events.Mouse_Button_Release;
      when C_EVENT_MOUSE_WHEEL          => return Guiyom.Events.Mouse_Wheel;
      when C_EVENT_MOUSE_MOTION         => return Guiyom.Events.Mouse_Motion;
      when C_EVENT_MOUSE_ENTER          => return Guiyom.Events.Mouse_Enter;
      when C_EVENT_MOUSE_LEAVE          => return Guiyom.Events.Mouse_Leave;
      when C_EVENT_MOUSE_CANCEL         => return Guiyom.Events.Mouse_Cancel;
      when C_EVENT_KEY_PRESS            => return Guiyom.Events.Key_Press;
      when C_EVENT_KEY_RELEASE          => return Guiyom.Events.Key_Release;
      when C_EVENT_KEY_CANCEL           => return Guiyom.Events.Key_Cancel;
      when C_EVENT_FOCUS_IN             => return Guiyom.Events.Focus_In;
      when C_EVENT_FOCUS_OUT            => return Guiyom.Events.Focus_Out;
      when C_EVENT_INPUT_RESET          => return Guiyom.Events.Input_Reset;
      when C_EVENT_RECOVERY_TICK        => return Guiyom.Events.Recovery_Tick;
      when C_EVENT_SYSTEM_ERROR         => return Guiyom.Events.System_Error;
      when others =>
        raise Constraint_Error with "C event type is outside the public ABI";
    end case;
  end to_ada_event_type;

  function to_ada_optional
    (kind  : C_UInt32;
     value : C_Int64) return Guiyom.Optional_Extent is
  begin
    case kind is
      when C_OPTIONAL_EXTENT_UNSPECIFIED =>
        return (kind => Guiyom.Unspecified_Extent);
      when C_OPTIONAL_EXTENT_FINITE =>
        return (kind => Guiyom.Finite_Extent, value => checked_extent (value));
      when others =>
        raise Constraint_Error with "unknown optional extent tag";
    end case;
  end to_ada_optional;

  function to_ada_maximum
    (kind  : C_UInt32;
     value : C_Int64) return Guiyom.Policy_Maximum is
  begin
    case kind is
      when C_POLICY_MAXIMUM_UNSPECIFIED =>
        return (kind => Guiyom.Unspecified_Maximum);
      when C_POLICY_MAXIMUM_FINITE =>
        return (kind => Guiyom.Finite_Maximum, value => checked_extent (value));
      when C_POLICY_MAXIMUM_UNBOUNDED =>
        return (kind => Guiyom.Unbounded_Maximum);
      when others =>
        raise Constraint_Error with "unknown policy maximum tag";
    end case;
  end to_ada_maximum;

  function to_ada_axis (value : C_Axis_Size_Policy)
  return Guiyom.Axis_Size_Policy is
  begin
    if value.reserved /= 0 then
      raise Constraint_Error with "size policy reserved field must be zero";
    end if;

    return
      (minimum =>
         to_ada_optional (value.minimum_kind, value.minimum_value),
       preferred =>
         to_ada_optional (value.preferred_kind, value.preferred_value),
       maximum =>
         to_ada_maximum (value.maximum_kind, value.maximum_value));
  end to_ada_axis;

  function to_ada_policy (value : C_Size_Policy) return Guiyom.Size_Policy
  is
    result : constant Guiyom.Size_Policy :=
      (horizontal => to_ada_axis (value.horizontal),
       vertical   => to_ada_axis (value.vertical));
  begin
    Guiyom.validate (result);
    return result;
  end to_ada_policy;

  function to_c_axis (value : Guiyom.Axis_Size_Policy) return C_Axis_Size_Policy
  is
    result : C_Axis_Size_Policy := C_DEFAULT_AXIS_SIZE_POLICY;
  begin
    case value.minimum.kind is
      when Guiyom.Unspecified_Extent =>
        null;
      when Guiyom.Finite_Extent =>
        result.minimum_kind  := C_OPTIONAL_EXTENT_FINITE;
        result.minimum_value := C_Int64(value.minimum.value);
    end case;

    case value.preferred.kind is
      when Guiyom.Unspecified_Extent =>
        null;
      when Guiyom.Finite_Extent =>
        result.preferred_kind  := C_OPTIONAL_EXTENT_FINITE;
        result.preferred_value := C_Int64(value.preferred.value);
    end case;

    case value.maximum.kind is
      when Guiyom.Unspecified_Maximum =>
        null;
      when Guiyom.Finite_Maximum =>
        result.maximum_kind  := C_POLICY_MAXIMUM_FINITE;
        result.maximum_value := C_Int64(value.maximum.value);
      when Guiyom.Unbounded_Maximum =>
        result.maximum_kind := C_POLICY_MAXIMUM_UNBOUNDED;
    end case;

    return result;
  end to_c_axis;

  function to_c_policy (value : Guiyom.Size_Policy) return C_Size_Policy is
  begin
    return
      (horizontal => to_c_axis (value.horizontal),
       vertical   => to_c_axis (value.vertical));
  end to_c_policy;

  protected body Adapter_Lifecycle_Counters is
    procedure reset is
    begin
      live_adapters  := 0;
      created_total  := 0;
      retained_total := 0;
      released_total := 0;
      freed_total    := 0;
    end reset;

    procedure note_created is
    begin
      live_adapters := live_adapters + 1;
      created_total := created_total + 1;
    end note_created;

    procedure note_retained is
    begin
      retained_total := retained_total + 1;
    end note_retained;

    procedure note_released is
    begin
      released_total := released_total + 1;
    end note_released;

    procedure note_freed is
    begin
      if live_adapters > 0 then
        live_adapters := live_adapters - 1;
      end if;
      freed_total := freed_total + 1;
    end note_freed;

    function live_count return Natural is
    begin
      return live_adapters;
    end live_count;

    function created_count return Natural is
    begin
      return created_total;
    end created_count;

    function retained_count return Natural is
    begin
      return retained_total;
    end retained_count;

    function released_count return Natural is
    begin
      return released_total;
    end released_count;

    function freed_count return Natural is
    begin
      return freed_total;
    end freed_count;
  end Adapter_Lifecycle_Counters;

  -- Implements the structural bridge pattern to map C-compatible procedural
  -- callbacks into the strongly-typed Ada virtualization adapter interface.
  type FFI_Adapter is limited new Guiyom.Adapters.List_Adapter with record
    get_count     : C_List_View_Get_Count;
    create_widget : C_List_View_Create_Widget;
    bind_widget   : C_List_View_Bind_Widget;
    user_data     : System.Address;
    ref_count     : Natural := 1;
    ref_mutex     : Guiyom.Mutex;
  end record;
  type FFI_Adapter_Access is access all FFI_Adapter;

  overriding procedure retain  (self : in out FFI_Adapter);
  overriding procedure release (self : in out FFI_Adapter);

  overriding function get_item_count (self : FFI_Adapter) return Natural;

  overriding function create_widget (self : FFI_Adapter)
  return Guiyom.Widget.Widget_Access;

  overriding procedure bind_widget
    (self  : FFI_Adapter;
     item  : Guiyom.Widget.Widget_Access;
     index : Positive);

  -- FFI_Adapter objects are allocated only by guiyom_list_view_adapter_create
  -- and released by reference counting.  The final release deallocates the
  -- adapter storage; callers must not use the Adapter handle after the final
  -- unref.
  procedure free_ffi_adapter is new Ada.Unchecked_Deallocation
    (FFI_Adapter, FFI_Adapter_Access);

  function to_c_adapter is new Ada.Unchecked_Conversion
    (FFI_Adapter_Access, Adapter);
  function to_ffi_adapter is new Ada.Unchecked_Conversion
    (Adapter, FFI_Adapter_Access);

  package Radio_Group_Conversions is new
    System.Address_To_Access_Conversions
      (Guiyom.Widget.Radio_Button.group);

  function to_c_radio_group (group : Guiyom.Widget.Radio_Button.Group_Access)
     return Radio_Group;

  function to_ada_radio_group (group : Radio_Group)
     return Guiyom.Widget.Radio_Button.Group_Access;

  function to_c_radio_group (group : Guiyom.Widget.Radio_Button.Group_Access)
     return Radio_Group is
  begin
    return Radio_Group
      (Radio_Group_Conversions.to_address
         (Radio_Group_Conversions.Object_Pointer (group)));
  end to_c_radio_group;

  function to_ada_radio_group (group : Radio_Group)
     return Guiyom.Widget.Radio_Button.Group_Access is
  begin
    return Guiyom.Widget.Radio_Button.Group_Access
      (Radio_Group_Conversions.to_pointer
         (System.Address(group)));
  end to_ada_radio_group;

  overriding procedure retain (self : in out FFI_Adapter) is
  begin
    self.ref_mutex.lock;
    self.ref_count := self.ref_count + 1;
    Adapter_Lifecycle_Counters.note_retained;
    self.ref_mutex.unlock;
  end retain;

  overriding procedure release (self : in out FFI_Adapter)
  is
    ffi_adapter : FFI_Adapter_Access := self'unchecked_access;
    should_free : Boolean := False;
  begin
    self.ref_mutex.lock;
    if self.ref_count > 0 then
      self.ref_count := self.ref_count - 1;
      Adapter_Lifecycle_Counters.note_released;
      should_free := self.ref_count = 0;
    end if;
    self.ref_mutex.unlock;

    if should_free then
      Adapter_Lifecycle_Counters.note_freed;
      free_ffi_adapter (ffi_adapter);
    end if;
  end release;

  overriding function get_item_count (self : FFI_Adapter) return Natural
  is
    count : Interfaces.C.int;
  begin
    if self.get_count = null then
      raise Program_Error with
        "Guiyom.C: List_View adapter has no get-count callback";
    end if;

    count := self.get_count (self.user_data);
    if count < 0 then
      raise Program_Error with
        "Guiyom.C: List_View get-count callback returned a negative count";
    end if;

    return Natural(count);
  end get_item_count;

  overriding function create_widget (self : FFI_Adapter)
  return Guiyom.Widget.Widget_Access
  is
    result : Widget;
  begin
    if self.create_widget = null then
      raise Program_Error with
        "Guiyom.C: List_View adapter has no create-widget callback";
    end if;

    result := self.create_widget (self.user_data);
    if result = NULL_WIDGET then
      raise Program_Error with
        "Guiyom.C: List_View create-widget callback returned null";
    end if;

    return widget_from_address (System.Address(result));
  end create_widget;

  overriding procedure bind_widget
    (self  : FFI_Adapter;
     item  : Guiyom.Widget.Widget_Access;
     index : Positive) is
  begin
    if self.bind_widget = null then
      raise Program_Error with
        "Guiyom.C: List_View adapter has no bind-widget callback";
    end if;

    self.bind_widget
      (Widget(address_from_widget (item)),
       Interfaces.C.int(index),
       self.user_data);
  end bind_widget;

  function widget_add_listener
    (handle     : Widget;
     event_type : C_Event_Type;
     handler    : C_Event_Handler;
     user_data  : System.Address)
  return Listener_Id
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(handle));
  begin
    if handler = null or else not event_type_is_valid (event_type) then
      return 0;
    end if;

    return Listener_Id
      (w.add_c_listener
         (to_ada_event_type (event_type),
          Guiyom.Widget.C_Event_Handler(handler),
          user_data));
  end widget_add_listener;

  procedure widget_remove_listener
    (handle     : Widget;
     event_type : C_Event_Type;
     id         : Listener_Id)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(handle));
  begin
    if not event_type_is_valid (event_type) then
      return;
    end if;

    w.remove_listener
      (to_ada_event_type (event_type),
       Guiyom.Widget.Listener_Id(id));
  end widget_remove_listener;

  procedure string_free (text : C_String)
  is
    owned : Interfaces.C.Strings.chars_ptr := text;
  begin
    Interfaces.C.Strings.Free (owned);
  end string_free;

  function widget_add_child
    (parent                    : Widget;
     child                     : Widget;
     ownership_transferred_out : C_Bool_Access)
  return C_Status
  is
    p : Guiyom.Widget.Widget_Access := null;
    c : Guiyom.Widget.Widget_Access := null;
    old_parent : Guiyom.Widget.Widget_Access := null;
    parent_retained : Boolean := False;
    child_retained  : Boolean := False;

    procedure capture_transfer_state is
    begin
      if c = null then
        return;
      end if;

      begin
        ownership_transferred_out.all :=
          Interfaces.C.C_bool(c.get_parent /= null);
      exception
        when others =>
          -- If ownership can no longer be proven to remain with the caller,
          -- fail safe against a double destroy.
          ownership_transferred_out.all := Interfaces.C.C_bool(True);
      end;
    end capture_transfer_state;

    procedure release_pins is
    begin
      if old_parent /= null then
        Guiyom.Widget.release_live (old_parent);
        old_parent := null;
      end if;
      if child_retained then
        child_retained := False;
        Guiyom.Widget.release_live (c);
      end if;
      if parent_retained then
        parent_retained := False;
        Guiyom.Widget.release_live (p);
      end if;
    end release_pins;
  begin
    if ownership_transferred_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    ownership_transferred_out.all := Interfaces.C.C_bool(False);

    if parent = NULL_WIDGET or else child = NULL_WIDGET then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    p := widget_from_address (System.Address(parent));
    c := widget_from_address (System.Address(child));
    if p = null or else c = null or else p = c then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    parent_retained := Guiyom.Widget.retain_live (p);
    if not parent_retained then
      return C_STATUS_INVALID_STATE;
    end if;
    child_retained := Guiyom.Widget.retain_live (c);
    if not child_retained then
      release_pins;
      return C_STATUS_INVALID_STATE;
    end if;

    old_parent := c.get_parent_retained;
    if old_parent /= null then
      release_pins;
      return C_STATUS_INVALID_STATE;
    end if;

    begin
      p.add_child (c);
      ownership_transferred_out.all := Interfaces.C.C_bool(True);
    exception
      when error : others =>
        capture_transfer_state;
        release_pins;
        return map_exception (error);
    end;

    release_pins;
    return C_STATUS_OK;
  exception
    when error : others =>
      if ownership_transferred_out /= null and then child_retained then
        capture_transfer_state;
      end if;
      begin
        release_pins;
      exception
        when others => null;
      end;
      return map_exception (error);
  end widget_add_child;

  procedure widget_destroy (handle : Widget)
  is
    w : Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(handle));
  begin
    Guiyom.Widget.destroy (w);
  end widget_destroy;

  procedure widget_set_visible
    (handle : Widget;
     state  : Interfaces.C.C_bool)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(handle));
  begin
    if w /= null then
      w.set_visible (Boolean(state));
    end if;
  end widget_set_visible;

  function widget_set_border_policy
    (handle : Widget;
     policy : C_Border_Policy_Access) return C_Status
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(handle));
    value : Guiyom.Widget.Border_Policy := Guiyom.Widget.default_border_policy;
    use type Guiyom.Widget.Border_Policy;
    use type Guiyom.Widget.Border_Surface_Kind;
  begin
    if w = null or else policy = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    if policy.display > 2 or else policy.width_source > 1 or else
       policy.color_source > 1 or else policy.width < 0 or else
       policy.width > C_Int64(Guiyom.Extent'last) or else
       (policy.width_source = 0 and then policy.width /= 0) or else
       (policy.color_source = 0 and then policy.rgba /= 0)
    then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    case policy.display is
      when 0 => value.display := Guiyom.Widget.Border_Visible;
      when 1 => value.display := Guiyom.Widget.Border_Hidden;
      when 2 => value.display := Guiyom.Widget.Border_None;
      when others => raise Program_Error;
    end case;
    if policy.width_source = 1 then
      value.width := (source => Guiyom.Widget.Explicit_Border,
                      value => Guiyom.Extent(policy.width));
    end if;
    if policy.color_source = 1 then
      value.color :=
        (source => Guiyom.Widget.Explicit_Border,
         value =>
           (red => Interfaces.Unsigned_8
              (Interfaces.shift_right (policy.rgba, 24)),
            green => Interfaces.Unsigned_8
              (Interfaces.shift_right (policy.rgba, 16) and 255),
            blue => Interfaces.Unsigned_8
              (Interfaces.shift_right (policy.rgba, 8) and 255),
            alpha => Interfaces.Unsigned_8(policy.rgba and 255)));
    end if;
    -- Type capability is immutable and reads no Widget logical state.
    if w.border_surface = Guiyom.Widget.No_Border_Surface and then
       value /= Guiyom.Widget.default_border_policy
    then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    w.set_border_policy (value);
    return C_STATUS_OK;
  exception
    when error : others => return map_exception (error);
  end widget_set_border_policy;

  function widget_get_border_policy
    (handle : Widget;
     policy_out : C_Border_Policy_Access) return C_Status
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(handle));
    value : Guiyom.Widget.Border_Policy;
    result : C_Border_Policy;
    use type Guiyom.Widget.Border_Source;
  begin
    if w = null or else policy_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    value := w.get_border_policy;
    case value.display is
      when Guiyom.Widget.Border_Visible => result.display := 0;
      when Guiyom.Widget.Border_Hidden => result.display := 1;
      when Guiyom.Widget.Border_None => result.display := 2;
    end case;
    if value.width.source = Guiyom.Widget.Explicit_Border then
      result.width_source := 1;
      result.width := C_Int64(value.width.value);
    end if;
    if value.color.source = Guiyom.Widget.Explicit_Border then
      result.color_source := 1;
      result.rgba :=
        Interfaces.shift_left (C_UInt32(value.color.value.red), 24) or
        Interfaces.shift_left (C_UInt32(value.color.value.green), 16) or
        Interfaces.shift_left (C_UInt32(value.color.value.blue), 8) or
        C_UInt32(value.color.value.alpha);
    end if;
    policy_out.all := result;
    return C_STATUS_OK;
  exception
    when error : others => return map_exception (error);
  end widget_get_border_policy;

  function widget_reset_border_policy (handle : Widget) return C_Status
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(handle));
  begin
    if w = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    w.reset_border_policy;
    return C_STATUS_OK;
  exception
    when error : others => return map_exception (error);
  end widget_reset_border_policy;

  function widget_get_border_surface
    (handle : Widget;
     surface_out : C_UInt32_Access) return C_Status
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(handle));
    retained : Boolean := False;
    result : C_UInt32;
  begin
    if w = null or else surface_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    retained := Guiyom.Widget.retain_live (w);
    if not retained then
      return C_STATUS_INVALID_STATE;
    end if;
    case w.border_surface is
      when Guiyom.Widget.No_Border_Surface => result := 0;
      when Guiyom.Widget.Painted_Border_Surface => result := 1;
      when Guiyom.Widget.Inset_Border_Surface => result := 2;
    end case;
    retained := False;
    Guiyom.Widget.release_live (w);
    surface_out.all := result;
    return C_STATUS_OK;
  exception
    when error : others =>
      if retained then
        Guiyom.Widget.release_live (w);
      end if;
      return map_exception (error);
  end widget_get_border_surface;

  function widget_set_size_policy
    (handle : Widget;
     policy : C_Size_Policy_Access)
  return Interfaces.C.C_bool
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(handle));
    converted : Guiyom.Size_Policy;
  begin
    if w = null or else policy = null then
      return Interfaces.C.C_bool(False);
    end if;

    converted := to_ada_policy (policy.all);
    w.set_size_policy (converted);
    return Interfaces.C.C_bool(True);
  exception
    when others =>
      return Interfaces.C.C_bool(False);
  end widget_set_size_policy;

  function widget_get_size_policy
    (handle     : Widget;
     policy_out : C_Size_Policy_Access)
  return Interfaces.C.C_bool
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(handle));
    result : C_Size_Policy;
  begin
    if w = null or else policy_out = null then
      return Interfaces.C.C_bool(False);
    end if;

    result         := to_c_policy (w.get_size_policy);
    policy_out.all := result;
    return Interfaces.C.C_bool(True);
  exception
    when others =>
      return Interfaces.C.C_bool(False);
  end widget_get_size_policy;

  function widget_clear_size_policy (handle : Widget) return Interfaces.C.C_bool
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(handle));
  begin
    if w = null then
      return Interfaces.C.C_bool(False);
    end if;

    w.clear_size_policy;
    return Interfaces.C.C_bool(True);
  exception
    when others =>
      return Interfaces.C.C_bool(False);
  end widget_clear_size_policy;

  function widget_button_create (text : C_String) return Widget
  is
    str : constant String := Interfaces.C.Strings.Value (text);
    btn : constant Guiyom.Widget.Button.Button_Access
        := Guiyom.Widget.Button.create (str);
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(btn)));
  end widget_button_create;

  procedure widget_button_set_text
    (btn  : Widget;
     text : C_String)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(btn));
  begin
    if w /= null and then w.all in Guiyom.Widget.Button.Object'class then
      Guiyom.Widget.Button.Object'class(w.all).set_text
        (Interfaces.C.Strings.Value (text));
    end if;
  end widget_button_set_text;

  function widget_switch_create (text : C_String) return Widget
  is
    str : constant String := Interfaces.C.Strings.Value (text);
    sw  : constant Guiyom.Widget.Switch.Switch_Access
        := Guiyom.Widget.Switch.create (str);
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(sw)));
  end widget_switch_create;

  function widget_check_box_create (text : C_String) return Widget
  is
    str : constant String := Interfaces.C.Strings.Value (text);
    cb  : constant Guiyom.Widget.Check_Box.Check_Box_Access
        := Guiyom.Widget.Check_Box.create (str);
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(cb)));
  end widget_check_box_create;

  function radio_group_create return Radio_Group
  is
    group : constant Guiyom.Widget.Radio_Button.Group_Access :=
      Guiyom.Widget.Radio_Button.Managed_Groups.create;
  begin
    return to_c_radio_group (group);
  end radio_group_create;

  function radio_group_ref (group : Radio_Group) return Radio_Group
  is
    group_ref : constant Guiyom.Widget.Radio_Button.Group_Access :=
      to_ada_radio_group (group);
    retained : Guiyom.Widget.Radio_Button.Group_Access;
  begin
    retained := Guiyom.Widget.Radio_Button.Managed_Groups.retain (group_ref);
    return to_c_radio_group (retained);
  end radio_group_ref;

  procedure radio_group_unref (group : Radio_Group)
  is
    group_ref : Guiyom.Widget.Radio_Button.Group_Access :=
      to_ada_radio_group (group);
  begin
    Guiyom.Widget.Radio_Button.Managed_Groups.release (group_ref);
  end radio_group_unref;

  function widget_radio_button_create
    (text  : C_String;
     group : Radio_Group)
  return Widget
  is
    grp : constant Guiyom.Widget.Radio_Button.Group_Access
        := to_ada_radio_group (group);
    rb  : constant Guiyom.Widget.Radio_Button.Radio_Button_Access
        := Guiyom.Widget.Radio_Button.create
             (Interfaces.C.Strings.Value (text), grp);
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(rb)));
  end widget_radio_button_create;

  function widget_toggle_is_checked (toggle : Widget) return Interfaces.C.C_bool
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(toggle));
  begin
    if w /= null
      and then w.all in Guiyom.Widget.Toggle_Base.Object'class
    then
      return Interfaces.C.C_bool
               (Guiyom.Widget.Toggle_Base.Object'class(w.all).is_checked);
    end if;
    return Interfaces.C.C_bool(False);
  end widget_toggle_is_checked;

  procedure widget_toggle_set_checked
    (toggle : Widget;
     state  : Interfaces.C.C_bool)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(toggle));
  begin
    if w /= null
      and then w.all in Guiyom.Widget.Toggle_Base.Object'class
    then
      Guiyom.Widget.Toggle_Base.Object'class(w.all).set_checked
        (Boolean(state));
    end if;
  end widget_toggle_set_checked;

  function widget_combo_box_create return Widget
  is
    cb : constant Guiyom.Widget.Combo_Box.Combo_Box_Access
       := Guiyom.Widget.Combo_Box.create;
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(cb)));
  end widget_combo_box_create;

  procedure widget_combo_box_add_item
    (combo : Widget;
     text  : C_String)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(combo));
  begin
    if w /= null and then w.all in Guiyom.Widget.Combo_Box.Object'class then
      Guiyom.Widget.Combo_Box.Object'class(w.all).add_item
        (Interfaces.C.Strings.Value (text));
    end if;
  end widget_combo_box_add_item;

  procedure widget_combo_box_clear_items (combo : Widget)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(combo));
  begin
    if w /= null and then w.all in Guiyom.Widget.Combo_Box.Object'class then
      Guiyom.Widget.Combo_Box.Object'class(w.all).clear_items;
    end if;
  end widget_combo_box_clear_items;

  procedure widget_combo_box_set_selected_index
    (combo : Widget;
     index : Interfaces.C.int)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(combo));
  begin
    if index < 0 then
      return;
    end if;

    if w /= null and then w.all in Guiyom.Widget.Combo_Box.Object'class then
      if not Guiyom.Widget.Combo_Box.Object'class(w.all).try_set_selected_index
        (Natural(index))
      then
        return;
      end if;
    end if;
  end widget_combo_box_set_selected_index;

  function widget_combo_box_get_selected_index (combo : Widget)
  return Interfaces.C.int
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(combo));
  begin
    if w /= null and then w.all in Guiyom.Widget.Combo_Box.Object'class then
      return Interfaces.C.int
        (Guiyom.Widget.Combo_Box.Object'class(w.all).get_selected_index);
    end if;
    return 0;
  end widget_combo_box_get_selected_index;

  function widget_combo_box_get_selected_text (combo : Widget) return C_String
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(combo));
  begin
    if w /= null and then w.all in Guiyom.Widget.Combo_Box.Object'class then
      return Interfaces.C.Strings.New_String
        (Guiyom.Widget.Combo_Box.Object'class(w.all).get_selected_text);
    end if;
    return Interfaces.C.Strings.Null_Ptr;
  end widget_combo_box_get_selected_text;

  function widget_text_field_create (text : C_String) return Widget
  is
    tf : constant Guiyom.Widget.Text_Field.Text_Field_Access
       := Guiyom.Widget.Text_Field.create (Interfaces.C.Strings.Value (text));
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(tf)));
  end widget_text_field_create;

  procedure widget_text_field_set_text
    (tf   : Widget;
     text : C_String)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(tf));
  begin
    if w /= null and then w.all in Guiyom.Widget.Text_Field.Object'class then
      Guiyom.Widget.Text_Field.Object'class(w.all).set_text
        (Interfaces.C.Strings.Value (text));
    end if;
  end widget_text_field_set_text;

  function widget_text_field_get_text (tf : Widget) return C_String
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(tf));
  begin
    if w /= null and then w.all in Guiyom.Widget.Text_Field.Object'class then
      return Interfaces.C.Strings.New_String
        (Guiyom.Widget.Text_Field.Object'class(w.all).get_text);
    end if;
    return Interfaces.C.Strings.Null_Ptr;
  end widget_text_field_get_text;

  function widget_expander_create (title : C_String) return Widget
  is
    ex : constant Guiyom.Widget.Expander.Expander_Access
       := Guiyom.Widget.Expander.create (Interfaces.C.Strings.Value (title));
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(ex)));
  end widget_expander_create;

  function widget_expander_set_content
    (expander                  : Widget;
     child                     : Widget;
     ownership_transferred_out : C_Bool_Access)
  return C_Status
  is
    w : Guiyom.Widget.Widget_Access := null;
    c : Guiyom.Widget.Widget_Access := null;
    old_parent : Guiyom.Widget.Widget_Access := null;
    expander_retained : Boolean := False;
    child_retained    : Boolean := False;

    procedure capture_transfer_state is
    begin
      if c = null then
        return;
      end if;

      begin
        ownership_transferred_out.all :=
          Interfaces.C.C_bool(c.get_parent /= null);
      exception
        when others =>
          ownership_transferred_out.all := Interfaces.C.C_bool(True);
      end;
    end capture_transfer_state;

    procedure release_pins is
    begin
      if old_parent /= null then
        Guiyom.Widget.release_live (old_parent);
        old_parent := null;
      end if;
      if child_retained then
        child_retained := False;
        Guiyom.Widget.release_live (c);
      end if;
      if expander_retained then
        expander_retained := False;
        Guiyom.Widget.release_live (w);
      end if;
    end release_pins;
  begin
    if ownership_transferred_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    ownership_transferred_out.all := Interfaces.C.C_bool(False);

    if expander = NULL_WIDGET then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    w := widget_from_address (System.Address(expander));
    if w = null or else not (w.all in Guiyom.Widget.Expander.Object'class) then
      return C_STATUS_INVALID_ARGUMENT;
    end if;

    expander_retained := Guiyom.Widget.retain_live (w);
    if not expander_retained then
      return C_STATUS_INVALID_STATE;
    end if;

    if child /= NULL_WIDGET then
      c := widget_from_address (System.Address(child));
      if c = null or else c = w then
        release_pins;
        return C_STATUS_INVALID_ARGUMENT;
      end if;

      child_retained := Guiyom.Widget.retain_live (c);
      if not child_retained then
        release_pins;
        return C_STATUS_INVALID_STATE;
      end if;

      old_parent := c.get_parent_retained;
      if old_parent /= null then
        release_pins;
        return C_STATUS_INVALID_STATE;
      end if;
    end if;

    begin
      Guiyom.Widget.Expander.Object'class(w.all).set_content (c);
      if c /= null then
        ownership_transferred_out.all := Interfaces.C.C_bool(True);
      end if;
    exception
      when error : others =>
        capture_transfer_state;
        release_pins;
        return map_exception (error);
    end;

    release_pins;
    return C_STATUS_OK;
  exception
    when error : others =>
      if ownership_transferred_out /= null and then child_retained then
        capture_transfer_state;
      end if;
      begin
        release_pins;
      exception
        when others => null;
      end;
      return map_exception (error);
  end widget_expander_set_content;

  procedure widget_expander_set_expanded
    (expander : Widget;
     state    : Interfaces.C.C_bool)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(expander));
  begin
    if w /= null and then w.all in Guiyom.Widget.Expander.Object'class then
      Guiyom.Widget.Expander.Object'class(w.all).set_expanded (Boolean(state));
    end if;
  end widget_expander_set_expanded;

  function widget_expander_is_expanded (expander : Widget)
  return Interfaces.C.C_bool
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(expander));
  begin
    if w /= null and then w.all in Guiyom.Widget.Expander.Object'class then
      return Interfaces.C.C_bool
        (Guiyom.Widget.Expander.Object'class(w.all).is_expanded);
    end if;
    return Interfaces.C.C_bool(False);
  end widget_expander_is_expanded;

  function widget_frame_create return Widget
  is
    frame : constant Guiyom.Widget.Frame.Frame_Access
          := Guiyom.Widget.Frame.create;
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(frame)));
  end widget_frame_create;

  function widget_scroll_area_create return Widget
  is
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create;
  begin
    return Widget(address_from_widget(Guiyom.Widget.Widget_Access(area)));
  end widget_scroll_area_create;

  function widget_scroll_area_set_content
    (area : Widget;
     child : Widget;
     ownership_transferred_out : C_Bool_Access)
  return C_Status
  is
    w : Guiyom.Widget.Widget_Access := null;
    c : Guiyom.Widget.Widget_Access := null;
    old_parent : Guiyom.Widget.Widget_Access := null;
    area_retained : Boolean := False;
    child_retained : Boolean := False;

    procedure capture_transfer_state is
    begin
      if c = null then
        return;
      end if;
      begin
        ownership_transferred_out.all :=
          Interfaces.C.C_bool (c.get_parent /= null);
      exception
        when others =>
          ownership_transferred_out.all := Interfaces.C.C_bool(True);
      end;
    end capture_transfer_state;

    procedure release_pins is
    begin
      if old_parent /= null then
        Guiyom.Widget.release_live (old_parent);
        old_parent := null;
      end if;
      if child_retained then
        child_retained := False;
        Guiyom.Widget.release_live (c);
      end if;
      if area_retained then
        area_retained := False;
        Guiyom.Widget.release_live (w);
      end if;
    end release_pins;
  begin
    if ownership_transferred_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    ownership_transferred_out.all := Interfaces.C.C_bool (False);
    if area = NULL_WIDGET or else child = NULL_WIDGET then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    w := widget_from_address (System.Address(area));
    if w = null or else not (w.all in Guiyom.Widget.Scroll_Area.Object'class) then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    area_retained := Guiyom.Widget.retain_live(w);
    if not area_retained then
      return C_STATUS_INVALID_STATE;
    end if;
    c := widget_from_address(System.Address(child));
    if c = null or else c = w then
      release_pins;
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    child_retained := Guiyom.Widget.retain_live(c);
    if not child_retained then
      release_pins;
      return C_STATUS_INVALID_STATE;
    end if;
    old_parent := c.get_parent_retained;
    if old_parent /= null then
      release_pins;
      return C_STATUS_INVALID_STATE;
    end if;

    begin
      Guiyom.Widget.Scroll_Area.Object'class(w.all).set_content(c);
      ownership_transferred_out.all := Interfaces.C.C_bool (True);
    exception
      when error : others =>
        capture_transfer_state;
        release_pins;
        return map_exception(error);
    end;
    release_pins;
    return C_STATUS_OK;
  exception
    when error : others =>
      if ownership_transferred_out /= null and then child_retained then
        capture_transfer_state;
      end if;
      begin
        release_pins;
      exception
        when others => null;
      end;
      return map_exception(error);
  end widget_scroll_area_set_content;

  function widget_scroll_area_set_policies
    (area : Widget;
     horizontal : Interfaces.C.int;
     vertical   : Interfaces.C.int)
  return C_Status
  is
    w : Guiyom.Widget.Widget_Access := null;
    retained : Boolean := False;
  begin
    if area = NULL_WIDGET or else
       horizontal not in 0 .. 2 or else vertical not in 0 .. 2
    then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    w := widget_from_address(System.Address(area));
    if w = null or else not (w.all in Guiyom.Widget.Scroll_Area.Object'class) then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    retained := Guiyom.Widget.retain_live (w);
    if not retained then
      return C_STATUS_INVALID_STATE;
    end if;
    Guiyom.Widget.Scroll_Area.Object'class(w.all).set_scroll_bar_policies
      (horizontal => Guiyom.Widget.Scroll_Area.Scroll_Bar_Policy'val(Integer(horizontal)),
       vertical => Guiyom.Widget.Scroll_Area.Scroll_Bar_Policy'val(Integer(vertical)));
    retained := False;
    Guiyom.Widget.release_live(w);
    return C_STATUS_OK;
  exception
    when error : others =>
      if retained then
        begin
          Guiyom.Widget.release_live(w);
        exception
          when others => null;
        end;
      end if;
      return map_exception(error);
  end widget_scroll_area_set_policies;

  function widget_scroll_viewport_create return Widget
  is
    sv : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
       := Guiyom.Widget.Scroll_Viewport.create;
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(sv)));
  end widget_scroll_viewport_create;

  function widget_layout_row_create return Widget
  is
    r : constant Guiyom.Widget.Layout.Row.Row_Access
      := Guiyom.Widget.Layout.Row.create;
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(r)));
  end widget_layout_row_create;

  function widget_layout_column_create return Widget
  is
    c : constant Guiyom.Widget.Layout.Column.Column_Access
      := Guiyom.Widget.Layout.Column.create;
  begin
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(c)));
  end widget_layout_column_create;

  function widget_layout_form_create return Widget is
    form : Guiyom.Widget.Layout.Form.Form_Access := null;
  begin
    form := Guiyom.Widget.Layout.Form.create;
    return Widget(address_from_widget (Guiyom.Widget.Widget_Access(form)));
  exception
    when others => return NULL_WIDGET;
  end widget_layout_form_create;

  function widget_layout_form_add_cell
    (layout : Widget;
     child : Widget;
     row, role : C_UInt32;
     ownership_transferred_out : C_Bool_Access)
  return C_Status
  is
    w : Guiyom.Widget.Widget_Access := null;
    c : Guiyom.Widget.Widget_Access := null;
    old_parent : Guiyom.Widget.Widget_Access := null;
    form_retained : Boolean := False;
    child_retained : Boolean := False;

    procedure capture_transfer_state is
    begin
      if c = null then
        return;
      end if;
      begin
        ownership_transferred_out.all :=
          Interfaces.C.C_bool (c.get_parent /= null);
      exception
        when others =>
          ownership_transferred_out.all := Interfaces.C.C_bool(True);
      end;
    end capture_transfer_state;

    procedure release_pins is
      first_error : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;

      procedure release_one (owned : Guiyom.Widget.Widget_Access) is
      begin
        Guiyom.Widget.release_live (owned);
      exception
        when error : others =>
          if not failed then
            Ada.Exceptions.save_occurrence (first_error, error);
            failed := True;
          end if;
      end release_one;
    begin
      if old_parent /= null then
        declare
          owned : constant Guiyom.Widget.Widget_Access := old_parent;
        begin
          old_parent := null;
          release_one (owned);
        end;
      end if;
      if child_retained then
        child_retained := False;
        release_one (c);
      end if;
      if form_retained then
        form_retained := False;
        release_one (w);
      end if;
      if failed then
        Ada.Exceptions.reraise_occurrence (first_error);
      end if;
    end release_pins;

    procedure cleanup_after_failure is
    begin
      release_pins;
    exception
      when others =>
        begin
          Clair.Log.error ("Guiyom.C: secondary Form pin cleanup failure");
        exception when others => null; end;
    end cleanup_after_failure;
  begin
    if ownership_transferred_out = null then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    ownership_transferred_out.all := Interfaces.C.C_bool (False);
    if layout = NULL_WIDGET or else child = NULL_WIDGET then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    if row = 0 or else row > C_UInt32(Guiyom.Widget.Layout.Form.MAX_ROWS) or else
       role > C_FORM_VALUE_CELL
    then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    w := widget_from_address (System.Address(layout));
    if w = null or else not (w.all in Guiyom.Widget.Layout.Form.Object'class) then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    form_retained := Guiyom.Widget.retain_live(w);
    if not form_retained then
      return C_STATUS_INVALID_STATE;
    end if;
    c := widget_from_address(System.Address(child));
    if c = null or else c = w then
      release_pins;
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    child_retained := Guiyom.Widget.retain_live(c);
    if not child_retained then
      release_pins;
      return C_STATUS_INVALID_STATE;
    end if;
    old_parent := c.get_parent_retained;
    if old_parent /= null then
      release_pins;
      return C_STATUS_INVALID_STATE;
    end if;

    begin
      Guiyom.Widget.Layout.Form.Object'class(w.all).add_cell
        (c, Positive(row), Guiyom.Widget.Layout.Form.Cell_Role'val(role));
      ownership_transferred_out.all := Interfaces.C.C_bool (True);
    exception
      when error : others =>
        capture_transfer_state;
        cleanup_after_failure;
        return map_exception(error);
    end;
    release_pins;
    return C_STATUS_OK;
  exception
    when error : others =>
      if ownership_transferred_out /= null and then child_retained then
        capture_transfer_state;
      end if;
      cleanup_after_failure;
      return map_exception(error);
  end widget_layout_form_add_cell;

  function widget_layout_form_set_spacing
    (layout : Widget; spacing : C_Int64) return C_Status
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(layout));
  begin
    if w = null or else spacing < 0 or else
       not (w.all in Guiyom.Widget.Layout.Form.Object'class)
    then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    Guiyom.Widget.Layout.Form.Object'class(w.all).set_spacing (Guiyom.Extent(spacing));
    return C_STATUS_OK;
  exception
    when error : others => return map_exception(error);
  end widget_layout_form_set_spacing;

  function widget_layout_form_set_padding
    (layout : Widget; left, top, right, bottom : C_Int64) return C_Status
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(layout));
  begin
    if w = null or else left < 0 or else top < 0 or else right < 0
      or else bottom < 0
      or else not (w.all in Guiyom.Widget.Layout.Form.Object'class)
    then
      return C_STATUS_INVALID_ARGUMENT;
    end if;
    Guiyom.Widget.Layout.Form.Object'class(w.all).set_padding
      ((Guiyom.Extent(left), Guiyom.Extent(top), Guiyom.Extent(right),
        Guiyom.Extent(bottom)));
    return C_STATUS_OK;
  exception
    when error : others => return map_exception(error);
  end widget_layout_form_set_padding;

  procedure widget_layout_box_set_spacing
    (layout  : Widget;
     spacing : C_Int64)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(layout));
  begin
    if spacing < 0 then
      return;
    end if;

    if w /= null and then w.all in Guiyom.Widget.Layout.Box.Object'class then
      Guiyom.Widget.Layout.Box.Object'class(w.all).set_spacing
        (Guiyom.Extent(spacing));
    end if;
  end widget_layout_box_set_spacing;

  function widget_layout_box_set_child_grow_weight
    (layout : Widget;
     child  : Widget;
     weight : C_UInt64)
  return Interfaces.C.C_bool
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(layout));
    c : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(child));
  begin
    if w = null or else c = null or else
       not (w.all in Guiyom.Widget.Layout.Box.Object'class)
    then
      return Interfaces.C.C_bool(False);
    end if;

    if weight > C_UInt64(Natural'last) then
      return Interfaces.C.C_bool(False);
    end if;

    Guiyom.Widget.Layout.Box.Object'class(w.all).set_child_grow_weight
      (c, Natural(weight));
    return Interfaces.C.C_bool(True);
  exception
    when others =>
      return Interfaces.C.C_bool(False);
  end widget_layout_box_set_child_grow_weight;

  function widget_layout_box_get_child_grow_weight
    (layout     : Widget;
     child      : Widget;
     weight_out : access C_UInt64)
  return Interfaces.C.C_bool
  is
    w : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(layout));
    c : constant Guiyom.Widget.Widget_Access :=
      widget_from_address (System.Address(child));
    result : Natural;
  begin
    if w = null or else c = null or else weight_out = null or else
       not (w.all in Guiyom.Widget.Layout.Box.Object'class)
    then
      return Interfaces.C.C_bool(False);
    end if;

    result :=
      Guiyom.Widget.Layout.Box.Object'class(w.all).get_child_grow_weight (c);
    weight_out.all := C_UInt64(result);
    return Interfaces.C.C_bool(True);
  exception
    when others =>
      return Interfaces.C.C_bool(False);
  end widget_layout_box_get_child_grow_weight;

  function list_view_adapter_create
    (get_count_cb     : C_List_View_Get_Count;
     create_widget_cb : C_List_View_Create_Widget;
     bind_widget_cb   : C_List_View_Bind_Widget;
     user_data        : System.Address)
  return Adapter
  is
    adapter : FFI_Adapter_Access := null;
  begin
    if get_count_cb = null or else
       create_widget_cb = null or else
       bind_widget_cb = null
    then
      return Guiyom.C.Adapter(System.NULL_ADDRESS);
    end if;

    adapter := new FFI_Adapter'
      (get_count     => get_count_cb,
       create_widget => create_widget_cb,
       bind_widget   => bind_widget_cb,
       user_data     => user_data,
       ref_count     => 1,
       ref_mutex     => <>);
    Adapter_Lifecycle_Counters.note_created;
    return to_c_adapter (adapter);
  end list_view_adapter_create;

  function adapter_ref (handle : Adapter) return Adapter
  is
    ffi_adapter : constant FFI_Adapter_Access := to_ffi_adapter (handle);
  begin
    if ffi_adapter /= null then
      ffi_adapter.all.retain;
    end if;
    return handle;
  end adapter_ref;

  procedure adapter_unref (handle : Adapter)
  is
    ffi_adapter : constant FFI_Adapter_Access := to_ffi_adapter (handle);
  begin
    if ffi_adapter /= null then
      ffi_adapter.all.release;
    end if;
  end adapter_unref;

  function widget_list_view_create
    (adapter_handle : Adapter;
     item_height    : Interfaces.C.int)
  return Widget
  is
    ffi_adapter : constant FFI_Adapter_Access
                := to_ffi_adapter (adapter_handle);
    view : constant Guiyom.Widget.List_View.List_View_Access
         := Guiyom.Widget.List_View.create
              (ffi_adapter, Guiyom.Coord(item_height));
  begin
    return Widget(address_from_widget(Guiyom.Widget.Widget_Access(view)));
  end widget_list_view_create;

  procedure widget_list_view_reload (view : Widget)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(view));
  begin
    if w /= null and then w.all in Guiyom.Widget.List_View.Object'class then
      Guiyom.Widget.List_View.Object'class(w.all).reload;
    end if;
  end widget_list_view_reload;

  procedure widget_list_view_set_selected_index
    (view  : Widget;
     index : Interfaces.C.int)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(view));
  begin
    if index < 0 then
      return;
    end if;

    if w /= null and then w.all in Guiyom.Widget.List_View.Object'class then
      if not Guiyom.Widget.List_View.Object'class(w.all).try_set_selected_index
        (Natural(index))
      then
        return;
      end if;
    end if;
  end widget_list_view_set_selected_index;

  function widget_list_view_get_selected_index (view : Widget)
  return Interfaces.C.int
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(view));
  begin
    if w /= null and then w.all in Guiyom.Widget.List_View.Object'class then
      return Interfaces.C.int
        (Guiyom.Widget.List_View.Object'class(w.all).get_selected_index);
    end if;

    return 0;
  end widget_list_view_get_selected_index;

  procedure widget_list_view_items_changed
    (view     : Widget;
     position : Interfaces.C.int;
     removed  : Interfaces.C.int;
     added    : Interfaces.C.int)
  is
    w : constant Guiyom.Widget.Widget_Access
      := widget_from_address (System.Address(view));
  begin
    if position <= 0 or else removed < 0 or else added < 0 then
      return;
    end if;

    if w /= null and then w.all in Guiyom.Widget.List_View.Object'class then
      Guiyom.Widget.List_View.Object'class(w.all).items_changed
        (Positive(position),
         Natural(removed),
         Natural(added));
    end if;
  end widget_list_view_items_changed;

end Guiyom.C;
