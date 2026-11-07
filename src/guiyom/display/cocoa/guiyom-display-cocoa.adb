-- ============================================================================
-- guiyom-display-cocoa.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Channels;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Guiyom.Protocol.Window_Control;
with Ada.Unchecked_Deallocation;
with Ada.Strings.Unbounded;
with Interfaces.C.Strings;
with System.Address_To_Access_Conversions;
with Clair.Log;
with Clair.Errno;
with Guiyom.Display_Commands.Channel;
with Guiyom.Provider_Identity.Cocoa;
with Interfaces;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Text_Input;

package body Guiyom.Display.Cocoa is

  Native_Operation_Error : exception;

  use type Guiyom.Display_Channels.Bundle_Access;

  use type Clair.Status.Code;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Interfaces.C.int;
  use type Interfaces.Unsigned_64;
  use type Ada.Exceptions.Exception_Id;

  procedure free_display_instance is new Ada.Unchecked_Deallocation
    (object => Guiyom.Display.Context'class,
     name   => Guiyom.Display_Factory.Instance_Access);

  procedure free_provider is new Ada.Unchecked_Deallocation
    (object => Provider_Implementation,
     name   => Provider_Implementation_Access);

  -----------------------------------------------------------------------------
  --  Display provider and factory
  -----------------------------------------------------------------------------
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
    return Guiyom.Provider_Identity.Cocoa.DISPLAY_PROVIDER_ID;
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

    -- The host AppKit application is attached during Context startup.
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

  -----------------------------------------------------------------------------
  --  Cocoa C glue
  -----------------------------------------------------------------------------
  type Native_Callback is access function (owner : System.Address)
    return Interfaces.C.int with Convention => C;

  function glue_invoke (owner : System.Address; callback : Native_Callback)
    return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_cocoa_invoke";
  function glue_is_main_thread return Interfaces.C.int
    with Import, Convention => C,
         External_Name => "guiyom_cocoa_is_main_thread";
  function glue_attach
    (fd : Interfaces.C.int; owner : System.Address; service : Native_Callback;
     status : out Interfaces.C.int)
    return System.Address
    with Import, Convention => C, External_Name => "guiyom_cocoa_attach";
  function glue_detach (attachment : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_cocoa_detach";

  package Context_Conversions is new
    System.Address_To_Access_Conversions (Context);

  procedure require_main_thread is
  begin
    if glue_is_main_thread = 0 then
      raise Program_Error with
        "Guiyom.Display.Cocoa: native execution requires the main thread";
    end if;
  end require_main_thread;

  overriding procedure validate_session_teardown_context
    (self : Provider_Implementation)
  is
    pragma unreferenced (self);
  begin
    if glue_is_main_thread /= 0 then
      raise Program_Error with
        "Guiyom.Display.Cocoa: finalize Session outside the AppKit main " &
        "thread while the host continues native dispatch";
    end if;
  end validate_session_teardown_context;

  procedure require_native_success (status : Interfaces.C.int) is
  begin
    if status = 0 then
      return;
    elsif status = 3 then
      raise Storage_Error with "Guiyom.Display.Cocoa: native allocation failed";
    elsif status = 1 or else
      status = Interfaces.C.int(Clair.Status.CONTRACT_VIOLATION) or else
      status = Interfaces.C.int(Clair.Status.INVALID_STATE) or else
      status = Interfaces.C.int(Clair.Status.INTERNAL_ERROR)
    then
      raise Program_Error with
        "Guiyom.Display.Cocoa: native contract violation:" & status'image;
    else
      raise Native_Operation_Error with
        "Guiyom.Display.Cocoa: native operation failed:" & status'image;
    end if;
  end require_native_success;

  function glue_create_window
    (x     : Interfaces.C.int;
     y     : Interfaces.C.int;
     w     : Interfaces.C.int;
     h     : Interfaces.C.int;
     title : Interfaces.C.Strings.chars_ptr;
     status : out Interfaces.C.int)
  return System.Address;
  pragma import (c, glue_create_window, "guiyom_cocoa_create_window");

  function glue_set_resizable
    (window : System.Address; enabled : Interfaces.C.int)
     return Interfaces.C.int;
  pragma import (c, glue_set_resizable, "guiyom_cocoa_set_resizable");

  function glue_set_transient_for
    (window, parent : System.Address) return Interfaces.C.int;
  pragma import (c, glue_set_transient_for, "guiyom_cocoa_set_transient_for");

  function glue_show_window
    (win      : System.Address;
     activate : Interfaces.C.int) return Interfaces.C.int;
  pragma import (c, glue_show_window, "guiyom_cocoa_show_window");

  function glue_restack_window (win : System.Address) return Interfaces.C.int;
  pragma import (c, glue_restack_window, "guiyom_cocoa_restack_window");

  function glue_hide_window (win : System.Address) return Interfaces.C.int;
  pragma import (c, glue_hide_window, "guiyom_cocoa_hide_window");

  function glue_request_focus (win : System.Address) return Interfaces.C.int;
  pragma import (c, glue_request_focus, "guiyom_cocoa_request_focus");

  function glue_destroy_window (win : System.Address) return Interfaces.C.int;
  pragma import (c, glue_destroy_window, "guiyom_cocoa_destroy_window");

  function glue_update_layer
    (win    : System.Address;
     pixels : System.Address;
     w : Interfaces.C.int;
     h : Interfaces.C.int) return Interfaces.C.int;
  pragma import (c, glue_update_layer, "guiyom_cocoa_update_layer");

  type Native_Metrics is record
    width, height, pixel_width, pixel_height, scale : Interfaces.C.int;
  end record with Convention => C;

  type Observation_Callback is access function
    (owner : System.Address; handle : Guiyom.Window_Handle;
     metrics : access constant Native_Metrics;
     status : Interfaces.C.int) return Interfaces.C.int
    with Convention => C;

  -- Private value ABI shared with guiyom-display-cocoa-native.m.
  type Native_Input is record
    kind, button, precise, logical_available : Interfaces.C.int;
    x, y, delta_x, delta_y, timestamp : Interfaces.Integer_64;
    key_code, logical_scalar, modifiers : Interfaces.Unsigned_64;
    key_event : System.Address;
  end record with Convention => C;

  type Input_Callback is access function
    (owner : System.Address; handle : Guiyom.Window_Handle;
     input : access constant Native_Input; status : Interfaces.C.int)
    return Interfaces.C.int with Convention => C;

  type Native_Text_Snapshot is record
    target, revision, activation, origin, extent, anchor, focus : Interfaces.Unsigned_64;
    bytes : System.Address;
    length : Interfaces.Unsigned_64;
    composing, multiline : Interfaces.C.int;
    replace_start, replace_end, mark_anchor, mark_focus : Interfaces.Unsigned_64;
    marked_bytes : System.Address;
    marked_length : Interfaces.Unsigned_64;
    caret_x, caret_y, caret_width, caret_height : Interfaces.Integer_64;
  end record with Convention => C;

  type Native_Text_Edit is record
    first, last : Interfaces.Unsigned_64;
    bytes : System.Address;
    length : Interfaces.Unsigned_64;
  end record with Convention => C;
  type Native_Text_Attribute is record
    first, last : Interfaces.Unsigned_64;
    kind : Interfaces.C.int;
  end record with Convention => C;
  type Native_Text_Change is record
    target, revision, activation : Interfaces.Unsigned_64;
    edits : System.Address;
    edit_count, anchor, focus : Interfaces.Unsigned_64;
    composing : Interfaces.C.int;
    replace_start, replace_end, mark_anchor, mark_focus : Interfaces.Unsigned_64;
    marked_bytes : System.Address;
    marked_length : Interfaces.Unsigned_64;
    attributes : System.Address;
    attribute_count : Interfaces.Unsigned_64;
  end record with Convention => C;
  type Text_Capture_Callback is access function
    (owner : System.Address; handle : Guiyom.Window_Handle; sink : System.Address)
    return Interfaces.C.int with Convention => C;
  type Text_Apply_Callback is access function
    (owner : System.Address; handle : Guiyom.Window_Handle;
     change : access constant Native_Text_Change)
    return Interfaces.C.int with Convention => C;
  function glue_store_snapshot
    (sink : System.Address; snapshot : access constant Native_Text_Snapshot)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_cocoa_store_text_snapshot";
  function glue_retain_key (event : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_cocoa_retain_key";
  procedure glue_release_key (event : System.Address)
    with Import, Convention => C, External_Name => "guiyom_cocoa_release_key";
  function glue_prepare_text (window : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_cocoa_prepare_text";
  function glue_interpret_key
    (window, event : System.Address; consumed : out Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_cocoa_interpret_key";

  function glue_window_metrics
    (window : System.Address; metrics : access Native_Metrics)
    return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_cocoa_window_metrics";
  function glue_observe_window
    (window : System.Address; owner : System.Address;
     handle : Guiyom.Window_Handle; callback : Observation_Callback;
     input_handler : Input_Callback;
     capture : Text_Capture_Callback; apply : Text_Apply_Callback)
    return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_cocoa_observe_window";

  procedure fail_execution
    (ctx : in out Context; error : Ada.Exceptions.Exception_Occurrence)
  is
    is_new : Boolean;
    status : Clair.Status.Code;
  begin
    ctx.shutdown_requested := True;
    -- One terminal execution outage per Display lifetime. Concurrent native
    -- and Session-side failures must not race a read/modify/write counter.
    ctx.backend_task_crash_count := 1;
    status :=
      (if Ada.Exceptions.exception_identity (error) = Native_Operation_Error'identity
       then Clair.Status.from_errno (Clair.Errno.EIO)
       elsif Ada.Exceptions.exception_identity (error) = Storage_Error'identity
       then Clair.Status.OUT_OF_MEMORY
       elsif Ada.Exceptions.exception_identity (error) = Program_Error'identity
       then Clair.Status.CONTRACT_VIOLATION
       else Clair.Status.INTERNAL_ERROR);
    ctx.record_terminal_failure (Integer(status), is_new);
    Clair.Log.error
      ("Cocoa Display execution failed: " &
       Ada.Exceptions.exception_information (error));
    if is_new then
      status := Guiyom.Events.Queue.signal (ctx.channels.event_queue.all);
      if status /= Clair.Status.OK then
        Clair.Log.error ("Cocoa: terminal failure notification failed");
      end if;
    end if;
  exception
    when others =>
      -- The failure is sticky before best-effort logging/notification. Never
      -- unwind an Ada exception through an AppKit callback.
      null;
  end fail_execution;

  function text_status_code (status : Guiyom.Text_Input.Status)
    return Interfaces.C.int is
    (Interfaces.C.int (Guiyom.Text_Input.Status'Pos (status)));

  function capture_text
    (owner : System.Address; handle : Guiyom.Window_Handle; sink : System.Address)
    return Interfaces.C.int with Convention => C;
  function capture_text
    (owner : System.Address; handle : Guiyom.Window_Handle; sink : System.Address)
    return Interfaces.C.int
  is
    ctx : constant Context_Access :=
      Context_Access (Context_Conversions.To_Pointer (owner));
    snapshot : Guiyom.Text_Input.Snapshot;
    target : Native_Text_Target_Token;
    result : Guiyom.Text_Input.Status;
    use type Guiyom.Text_Input.Status;
  begin
    require_main_thread;
    if ctx.shutdown_requested then
      return text_status_code (Guiyom.Text_Input.Stale_Activation);
    end if;
    result := Guiyom.Display.capture_native_text_target
      (ctx.all, handle, target, snapshot);
    if result /= Guiyom.Text_Input.Applied then return text_status_code (result); end if;
    declare
      text : constant String := Ada.Strings.Unbounded.To_String (snapshot.text);
      marked : constant String := Ada.Strings.Unbounded.To_String (snapshot.composition.text);
      native : aliased Native_Text_Snapshot :=
        (target => target, revision => snapshot.revision,
         activation => snapshot.activation_epoch,
         origin => snapshot.text_start, extent => snapshot.document_extent,
         anchor => snapshot.selection.anchor_offset, focus => snapshot.selection.focus_offset,
         bytes => text'Address, length => text'Length,
         composing => Boolean'Pos (snapshot.composition.active),
         multiline => Boolean'Pos (snapshot.multiline),
         replace_start => snapshot.composition.replacement_range.start_offset,
         replace_end => snapshot.composition.replacement_range.end_offset,
         mark_anchor => snapshot.composition.selection.anchor_offset,
         mark_focus => snapshot.composition.selection.focus_offset,
         marked_bytes => marked'Address, marked_length => marked'Length,
         caret_x => Interfaces.Integer_64 (snapshot.caret.rectangle.x),
         caret_y => Interfaces.Integer_64 (snapshot.caret.rectangle.y),
         caret_width => (if snapshot.caret.available
           then Interfaces.Integer_64 (snapshot.caret.rectangle.width) else 0),
         caret_height => (if snapshot.caret.available
           then Interfaces.Integer_64 (snapshot.caret.rectangle.height) else 0));
    begin
      -- The native sink copies these bounded slices before this scope ends.
      require_native_success (glue_store_snapshot (sink, native'Access));
    end;
    return text_status_code (Guiyom.Text_Input.Applied);
  exception
    when Storage_Error => return text_status_code (Guiyom.Text_Input.Resource_Limited);
    when error : others =>
      fail_execution (ctx.all, error);
      return text_status_code (Guiyom.Text_Input.External_Failure);
  end capture_text;

  function apply_text
    (owner : System.Address; handle : Guiyom.Window_Handle;
     change : access constant Native_Text_Change)
    return Interfaces.C.int with Convention => C;
  function apply_text
    (owner : System.Address; handle : Guiyom.Window_Handle;
     change : access constant Native_Text_Change)
    return Interfaces.C.int
  is
    ctx : constant Context_Access :=
      Context_Access (Context_Conversions.To_Pointer (owner));
    type Edit_Array is array (1 .. Guiyom.Text_Input.MAX_TRANSACTION_EDITS) of Native_Text_Edit
      with Convention => C;
    type Attribute_Array is array (1 .. Guiyom.Text_Input.MAX_PREEDIT_ATTRIBUTES) of Native_Text_Attribute
      with Convention => C;
    package Edit_Conversions is new System.Address_To_Access_Conversions (Edit_Array);
    package Attribute_Conversions is new System.Address_To_Access_Conversions (Attribute_Array);
    edits : Edit_Conversions.Object_Pointer;
    attributes : Attribute_Conversions.Object_Pointer;
    transaction : Guiyom.Text_Input.Transaction;
    budget : Interfaces.Unsigned_64;
    function copy_text (address : System.Address; length : Interfaces.Unsigned_64)
      return Ada.Strings.Unbounded.Unbounded_String
    is
      borrowed : String (1 .. Natural (length)) with Import, Address => address;
    begin
      return Ada.Strings.Unbounded.To_Unbounded_String (borrowed);
    end copy_text;
  begin
    require_main_thread;
    if ctx.shutdown_requested then
      return text_status_code (Guiyom.Text_Input.Stale_Activation);
    end if;
    if change = null then
      raise Program_Error with "Cocoa: missing native text transaction";
    end if;
    if change.edit_count > Interfaces.Unsigned_64 (Guiyom.Text_Input.MAX_TRANSACTION_EDITS) or else
       change.attribute_count > Interfaces.Unsigned_64 (Guiyom.Text_Input.MAX_PREEDIT_ATTRIBUTES) or else
       change.marked_length > Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES
    then
      return text_status_code (Guiyom.Text_Input.Limit_Exceeded);
    end if;
    if change.composing not in 0 .. 1 or else
       (change.edit_count /= 0 and then change.edits = System.Null_Address) or else
       (change.attribute_count /= 0 and then change.attributes = System.Null_Address) or else
       (change.marked_length /= 0 and then change.marked_bytes = System.Null_Address)
    then
      return text_status_code (Guiyom.Text_Input.Invalid_Range);
    end if;
    edits := Edit_Conversions.To_Pointer (change.edits);
    attributes := Attribute_Conversions.To_Pointer (change.attributes);
    -- Bound the complete borrowed payload before allocating any owned copy.
    budget := Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES - change.marked_length;
    for index in 1 .. Natural (change.edit_count) loop
      if edits (index).length > budget then
        return text_status_code (Guiyom.Text_Input.Limit_Exceeded);
      elsif edits (index).length /= 0 and then edits (index).bytes = System.Null_Address then
        return text_status_code (Guiyom.Text_Input.Invalid_Range);
      end if;
      budget := budget - edits (index).length;
    end loop;
    transaction.expected_revision := change.revision;
    transaction.activation_epoch := change.activation;
    transaction.selection := (change.anchor, change.focus);
    for index in 1 .. Natural (change.edit_count) loop
      transaction.edits.Append (Guiyom.Text_Input.Edit'
        (target => (edits (index).first, edits (index).last),
         replacement => copy_text (edits (index).bytes, edits (index).length)));
    end loop;
    transaction.composition.active := change.composing /= 0;
    transaction.composition.replacement_range := (change.replace_start, change.replace_end);
    transaction.composition.selection := (change.mark_anchor, change.mark_focus);
    transaction.composition.text := copy_text (change.marked_bytes, change.marked_length);
    for index in 1 .. Natural (change.attribute_count) loop
      if attributes (index).kind not in 0 .. 1 then
        return text_status_code (Guiyom.Text_Input.Invalid_Range);
      end if;
      transaction.composition.attributes.Append (Guiyom.Text_Input.Presentation'
        (kind => Guiyom.Text_Input.Presentation_Kind'Val (attributes (index).kind),
         start_offset => attributes (index).first, end_offset => attributes (index).last));
    end loop;
    return text_status_code (Guiyom.Display.submit_native_text_transaction
      (ctx.all, handle, change.target, transaction));
  exception
    when Storage_Error => return text_status_code (Guiyom.Text_Input.Resource_Limited);
    when error : others =>
      fail_execution (ctx.all, error);
      return text_status_code (Guiyom.Text_Input.External_Failure);
  end apply_text;

  protected body Input_Completion is
    procedure reset is
    begin
      current := Guiyom.Events.Queue.NO_DELIVERY;
      target := Guiyom.NULL_WINDOW_HANDLE;
      phase := Input_Idle;
      completed := False;
    end reset;

    procedure publish
      (delivery : Guiyom.Events.Queue.Delivery_Id;
       window : Guiyom.Window_Handle) is
    begin
      if phase /= Input_Idle then
        raise Program_Error with "Cocoa: invalid input completion publication";
      end if;
      current := delivery;
      target := window;
      phase := (if delivery = Guiyom.Events.Queue.NO_DELIVERY
                then Editor_Readiness else Event_Dispatch);
      completed := False;
    end publish;

    procedure snapshot
      (delivery : out Guiyom.Events.Queue.Delivery_Id;
       window : out Guiyom.Window_Handle; waiting : out Input_Wait; ready : out Boolean) is
    begin
      delivery := current;
      window := target;
      waiting := phase;
      ready := completed;
    end snapshot;

    procedure complete is
    begin
      if phase = Input_Idle or else completed then
        raise Program_Error with "Cocoa: invalid input completion";
      end if;
      completed := True;
    end complete;

    procedure retire is
    begin
      if phase = Input_Idle or else not completed then
        raise Program_Error with "Cocoa: incomplete input retirement";
      end if;
      current := Guiyom.Events.Queue.NO_DELIVERY;
      target := Guiyom.NULL_WINDOW_HANDLE;
      phase := Input_Idle;
      completed := False;
    end retire;
  end Input_Completion;

  procedure check_text_result (ctx : in out Context; result : Interfaces.C.int) is
  begin
    if result = text_status_code (Guiyom.Text_Input.Resource_Limited) then
      raise Storage_Error with "Cocoa: native text resources exhausted";
    elsif result not in 0 .. 6 then
      if not ctx.get_terminal_failure.pending then
        raise Native_Operation_Error with "Cocoa: native text service failed";
      end if;
    elsif result in 2 .. 4 then
      raise Native_Operation_Error with "Cocoa: native text payload rejected";
    end if;
  end check_text_result;

  procedure flush_native_input (ctx : in out Context) is
    success : Boolean := False;
    status : Clair.Status.Code;
    delivery : Guiyom.Events.Queue.Delivery_Id;
    window : Guiyom.Window_Handle;
    waiting : Input_Wait;
    ready : Boolean;
    editor_ready : Boolean := False;
    resource : Guiyom.Display.Resource_Snapshot;
    text_result, consumed : Interfaces.C.int;
    use type Guiyom.Events.Event_Type;
  begin
    ctx.input_completion.snapshot (delivery, window, waiting, ready);
    if waiting /= Input_Idle then
      if not ready then return; end if;
      editor_ready := waiting = Editor_Readiness;
      ctx.input_completion.retire;
      if waiting = Event_Dispatch and then ctx.text_refresh_pending then
        ctx.text_refresh_pending := False;
        if ctx.snapshot_resource (window, resource) then
          check_text_result (ctx, glue_prepare_text (resource.native_handle));
          if ctx.shutdown_requested then return; end if;
        end if;
      end if;
    end if;
    if ctx.input_count = 0 then
      ctx.input_delivery_pending := False;
      return;
    end if;
    if ctx.input_events(ctx.input_head).key_event /= System.Null_Address then
      if not editor_ready then
        ctx.input_completion.publish
          (Guiyom.Events.Queue.NO_DELIVERY, ctx.input_events(ctx.input_head).observation.window_id);
        status := Guiyom.Events.Queue.signal_if_empty (ctx.channels.event_queue.all);
        require_native_success (Interfaces.C.int(status));
        return;
      end if;
      if ctx.snapshot_resource (ctx.input_events(ctx.input_head).observation.window_id, resource) then
        text_result := glue_interpret_key
          (resource.native_handle, ctx.input_events(ctx.input_head).key_event, consumed);
        if text_result = text_status_code (Guiyom.Text_Input.Pending) then
          -- A new semantic operation won after readiness was observed. The
          -- native method has not interpreted this key; retain the same head.
          ctx.input_completion.publish
            (Guiyom.Events.Queue.NO_DELIVERY, ctx.input_events(ctx.input_head).observation.window_id);
          status := Guiyom.Events.Queue.signal_if_empty (ctx.channels.event_queue.all);
          require_native_success (Interfaces.C.int(status));
          return;
        end if;
        check_text_result (ctx, text_result);
        if ctx.shutdown_requested then return; end if;
        ctx.input_events(ctx.input_head).observation.text_service_consumed := consumed /= 0;
      end if;
      glue_release_key (ctx.input_events(ctx.input_head).key_event);
      ctx.input_events(ctx.input_head).key_event := System.Null_Address;
      -- Interpretation is final even if Session queue admission must wait.
    end if;
    if ctx.input_events(ctx.input_head).observation.kind = Guiyom.Events.None then
      -- Modifier-only native input ends at AppKit. It has no proven public
      -- key direction and must not manufacture a Session event or receipt.
      ctx.input_head := ctx.input_head mod COCOA_INPUT_CAPACITY + 1;
      ctx.input_count := ctx.input_count - 1;
      ctx.input_delivery_pending := ctx.input_count /= 0;
      if ctx.input_delivery_pending then ctx.send_wake_up_signal; end if;
      return;
    end if;
    status := Guiyom.Events.Queue.enqueue
      (ctx.channels.event_queue.all, ctx.input_events(ctx.input_head).observation, success, delivery);
    require_native_success (Interfaces.C.int(status));
    if success then
      ctx.text_refresh_pending := ctx.input_events(ctx.input_head).observation.kind in
        Guiyom.Events.Key_Press | Guiyom.Events.Mouse_Button_Press |
        Guiyom.Events.Focus_In | Guiyom.Events.Focus_Out;
      ctx.input_completion.publish
        (delivery, ctx.input_events(ctx.input_head).observation.window_id);
      ctx.input_head := ctx.input_head mod COCOA_INPUT_CAPACITY + 1;
      ctx.input_count := ctx.input_count - 1;
      status := Guiyom.Events.Queue.signal_if_empty (ctx.channels.event_queue.all);
      require_native_success (Interfaces.C.int(status));
    end if;
    ctx.input_delivery_pending := True;
  end flush_native_input;

  overriding procedure rearm_native_event_ingress (self : in out Context) is
    delivery : Guiyom.Events.Queue.Delivery_Id;
    window : Guiyom.Window_Handle;
    waiting : Input_Wait;
    ready : Boolean;
    target : Guiyom.Display.Native_Text_Target_Token;
    snapshot : Guiyom.Text_Input.Snapshot;
    result : Guiyom.Text_Input.Status;
    use type Guiyom.Text_Input.Status;
  begin
    if not self.input_delivery_pending or else self.shutdown_requested then return; end if;
    self.input_completion.snapshot (delivery, window, waiting, ready);
    if waiting /= Input_Idle and then not ready then
      if waiting = Event_Dispatch then
        if not Guiyom.Events.Queue.delivery_completed
          (self.channels.event_queue.all, delivery)
        then
          return;
        end if;
      else
        -- This callback runs at a Session opportunity, outside native callbacks
        -- and Widget LCBS. A dequeued key is not yet a committed caret move.
        result := Guiyom.Display.capture_native_text_target
          (self, window, target, snapshot);
        if result = Guiyom.Text_Input.Pending then return; end if;
        if result = Guiyom.Text_Input.Resource_Limited then
          raise Storage_Error with "Cocoa: editor readiness capture failed";
        elsif result = Guiyom.Text_Input.External_Failure then
          -- A caught callback defect is already sticky; a returned external
          -- failure may instead describe unavailable editor/provider state.
          -- Neither outcome may strand the FIFO without a future opportunity.
          if not self.get_terminal_failure.pending then
            raise Native_Operation_Error with "Cocoa: editor readiness failed";
          end if;
          return;
        end if;
      end if;
      self.input_completion.complete;
    end if;
    self.send_wake_up_signal;
  exception
    when error : others => fail_execution (self, error);
  end rearm_native_event_ingress;

  function observe_input
    (owner : System.Address; handle : Guiyom.Window_Handle;
     input : access constant Native_Input; status : Interfaces.C.int)
    return Interfaces.C.int with Convention => C;

  function observe_input
    (owner : System.Address; handle : Guiyom.Window_Handle;
     input : access constant Native_Input; status : Interfaces.C.int)
    return Interfaces.C.int
  is
    use Guiyom.Events;
    subtype Button_Event_Kind is Event_Type range
      Mouse_Button_Press .. Mouse_Button_Release;
    subtype Key_Event_Kind is Event_Type range Key_Press .. Key_Release;
    ctx : constant Context_Access :=
      Context_Access(Context_Conversions.To_Pointer (owner));
    resource : Guiyom.Display.Resource_Snapshot;
    event : Guiyom.Events.Event;
    tail : Positive;

    function modifier_observation return Modifier_Observation is
      result : Guiyom.Events.Modifier_Observation;
    begin
      result :=
        (standard_known => STANDARD_MOD_ALL, standard_active => 0,
         model_id => COCOA_MODIFIER_MODEL_V1, model_known => 16#00FF0000#,
         model_active => input.modifiers and 16#00FF0000#,
         model_coverage => Complete, state_position => Relation_Unspecified);
      if (input.modifiers and 16#020000#) /= 0 then
        result.standard_active :=
          result.standard_active or STANDARD_MOD_SHIFT;
      end if;
      if (input.modifiers and 16#040000#) /= 0 then
        result.standard_active :=
          result.standard_active or STANDARD_MOD_CTRL;
      end if;
      if (input.modifiers and 16#080000#) /= 0 then
        result.standard_active :=
          result.standard_active or STANDARD_MOD_ALT;
      end if;
      return result;
    end modifier_observation;
  begin
    require_main_thread;
    if ctx.hold_native_input_for_test then
      -- This genuine AppKit NSWindow callback borrows the exact native
      -- Display. Recovery's main-thread detach must not reclaim it while
      -- that borrow remains active.
      ctx.native_input_held_for_test := True;
      for attempt in 1 .. 5_000 loop
        exit when not ctx.hold_native_input_for_test;
        delay 0.001;
      end loop;
      ctx.native_input_held_for_test := False;
      if ctx.hold_native_input_for_test then
        raise Program_Error with "Cocoa native input callback hold timed out";
      end if;
    end if;
    if ctx.shutdown_requested then return 1; end if;
    require_native_success (status);
    if input = null then
      raise Program_Error with "Cocoa: missing native input observation";
    end if;
    if not ctx.snapshot_resource (handle, resource) then return 0; end if;

    case input.kind is
      when 1 | 2 =>
        if input.button not in 0 .. 3 then
          raise Program_Error with "Cocoa: invalid native button mapping";
        end if;
        event :=
          (kind => Button_Event_Kind'
             (if input.kind = 1 then Mouse_Button_Press else Mouse_Button_Release),
           button => (x => Guiyom.Coord(input.x), y => Guiyom.Coord(input.y),
                      which => Mouse_Button_Kind'val(input.button),
                      modifiers => modifier_observation), others => <>);
      when 3 =>
        event := (kind => Mouse_Motion,
                  motion => (Guiyom.Coord(input.x), Guiyom.Coord(input.y)), others => <>);
      when 4 =>
        if input.precise not in 0 .. 1 then
          raise Program_Error with "Cocoa: invalid native scroll unit";
        end if;
        event := (kind => Mouse_Wheel,
                  wheel => (Guiyom.Coord(input.x), Guiyom.Coord(input.y),
                            Guiyom.Coord(input.delta_x), Guiyom.Coord(input.delta_y),
                            (if input.precise /= 0 then Logical_Distance else Scroll_Lines)),
                  others => <>);
      when 5 => event := (kind => Mouse_Enter, others => <>);
      when 6 => event := (kind => Mouse_Leave, others => <>);
      when 7 => event := (kind => Mouse_Cancel, others => <>);
      when 8 => event := (kind => Focus_In, others => <>);
      when 9 => event := (kind => Focus_Out, others => <>);
      when 10 => event := (kind => Window_Close, others => <>);
      when 13 =>
        if input.key_event = System.Null_Address then
          raise Program_Error with "Cocoa: missing native modifier event";
        end if;
        event := (kind => None, others => <>);
      when 11 | 12 =>
        if input.key_code > 16#FFFF# or else
           input.logical_available not in 0 .. 1 or else
           (input.logical_available = 1 and then
             (input.logical_scalar > 16#10FFFF# or else
              input.logical_scalar in 16#D800# .. 16#DFFF#))
        then
          raise Program_Error with "Cocoa: invalid native key observation";
        end if;
        event := (kind => Key_Event_Kind'
          (if input.kind = 11 then Key_Press else Key_Release), others => <>);
        event.key.source_key :=
          (COCOA_SOURCE_KEY_MODEL_V1, Input_Model_Value(input.key_code));
        if input.logical_available = 1 then
          event.key.logical_key :=
            (No_Standard_Key, COCOA_LOGICAL_KEY_MODEL_V1,
             Input_Model_Value(input.logical_scalar), Complete);
          case input.logical_scalar is
            when 8 | 127 => event.key.logical_key.standard := Standard_Backspace;
            when 9 | 25 => event.key.logical_key.standard := Standard_Tab;
            when 10 | 13 => event.key.logical_key.standard := Standard_Enter;
            when 27 => event.key.logical_key.standard := Standard_Escape;
            when 32 => event.key.logical_key.standard := Standard_Space;
            when 16#F700# => event.key.logical_key.standard := Standard_Up;
            when 16#F701# => event.key.logical_key.standard := Standard_Down;
            when 16#F702# => event.key.logical_key.standard := Standard_Left;
            when 16#F703# => event.key.logical_key.standard := Standard_Right;
            when 16#F728# => event.key.logical_key.standard := Standard_Delete;
            when 16#F729# => event.key.logical_key.standard := Standard_Home;
            when 16#F72B# => event.key.logical_key.standard := Standard_End;
            when others => null;
          end case;
        end if;
        event.key.modifiers := modifier_observation;
      when others =>
        raise Program_Error with "Cocoa: invalid native input kind";
    end case;
    event.window_id := handle;
    event.source := Guiyom.Events.Native_Input;
    event.timestamp := Long_Long_Integer(input.timestamp);

    if ctx.input_count /= 0 and then event.kind = Mouse_Motion then
      tail := (ctx.input_head + ctx.input_count - 2) mod COCOA_INPUT_CAPACITY + 1;
      if ctx.input_events(tail).observation.kind = Mouse_Motion and then
         ctx.input_events(tail).observation.window_id = handle
      then
        ctx.input_events(tail).observation := event;
        ctx.send_wake_up_signal;
        return 0;
      end if;
    end if;
    if ctx.input_count = COCOA_INPUT_CAPACITY then
      raise Native_Operation_Error with "Cocoa: bounded native input capacity exhausted";
    end if;
    tail := (ctx.input_head + ctx.input_count - 1) mod COCOA_INPUT_CAPACITY + 1;
    ctx.input_events(tail).observation := event;
    ctx.input_events(tail).key_event := glue_retain_key (input.key_event);
    ctx.input_count := ctx.input_count + 1;
    -- Native callbacks only admit observations. Interpretation runs at the
    -- existing Display opportunity, preventing recursive FIFO consumption if
    -- AppKit generates callbacks while handling a key.
    ctx.input_delivery_pending := True;
    ctx.send_wake_up_signal;
    return 0;
  exception
    when error : others =>
      fail_execution (ctx.all, error);
      return 1;
  end observe_input;

  function observe_metrics
    (owner : System.Address; handle : Guiyom.Window_Handle;
     metrics : access constant Native_Metrics;
     status : Interfaces.C.int) return Interfaces.C.int
    with Convention => C;

  function observe_metrics
    (owner : System.Address; handle : Guiyom.Window_Handle;
     metrics : access constant Native_Metrics;
     status : Interfaces.C.int) return Interfaces.C.int
  is
    ctx : constant Context_Access :=
      Context_Access(Context_Conversions.To_Pointer (owner));
    sequence : Guiyom.Window_Control.Surface_Observation_Sequence;
    resource : Guiyom.Display.Resource_Snapshot;
    event_data : Guiyom.Events.Event;
  begin
    require_main_thread;
    if ctx.shutdown_requested then
      return 1;
    end if;
    require_native_success (status);
    if metrics = null then
      raise Program_Error with "Cocoa: missing native surface observation";
    end if;
    if metrics.width <= 0 or else metrics.height <= 0 or else
       metrics.pixel_width <= 0 or else metrics.pixel_height <= 0 or else
       metrics.scale <= 0
    then
      raise Native_Operation_Error with "Cocoa: invalid native surface observation";
    end if;
    -- Retirement can precede delayed native callbacks; exact slot generation
    -- validation rejects them before publishing any observation.
    if not ctx.snapshot_resource (handle, resource) then
      return 0;
    end if;
    ctx.set_native_size
      (handle, Integer(metrics.pixel_width), Integer(metrics.pixel_height));
    ctx.issue_surface_observation
      (handle, (Interfaces.Integer_64(metrics.scale), 1), sequence);
    if sequence = Guiyom.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE then
      return 0;
    end if;
    event_data :=
       (kind => Guiyom.Events.Window_Resize,
        source => Guiyom.Events.Native_Input,
        window_id => handle,
        resize => (observation =>
          (source_generation => 0, rejected_show_revision => 0,
               sequence => sequence,
           display_scale_numerator => Interfaces.Integer_32(metrics.scale),
           display_scale_denominator => 1,
           text_scale_factor_numerator => 1,
           text_scale_factor_denominator => 1,
           logical_extent_available => True,
           logical_width => Interfaces.Integer_64(metrics.width),
           logical_height => Interfaces.Integer_64(metrics.height),
           physical_extent_available => True,
           physical_width => Interfaces.Integer_64(metrics.pixel_width),
           physical_height => Interfaces.Integer_64(metrics.pixel_height),
           presentation_available => True,
           applied_size_control_revision => resource.size_control_revision)),
        others => <>);
    ctx.qualify_surface_observation (handle, event_data.resize.observation);
    ctx.defer_window_event (handle, event_data);
    ctx.flush_pending_events;
    return 0;
  exception
    when error : others =>
      fail_execution (ctx.all, error);
      return 1;
  end observe_metrics;

  function native_window
    (self   : Context;
     handle : Guiyom.Window_Handle)
  return System.Address
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
  begin
    if self.snapshot_resource (handle, snapshot) then
      return snapshot.native_handle;
    end if;

    return System.NULL_ADDRESS;
  end native_window;

  function create_native_window
    (x      : Integer;
     y      : Integer;
     width  : Integer;
     height : Integer;
     title  : String)
  return System.Address
  is
    c_title : Interfaces.C.Strings.chars_ptr
            := Interfaces.C.Strings.new_string (title);
    native  : System.Address;
    status  : Interfaces.C.int;
  begin
    begin
      native := glue_create_window
        (Interfaces.C.int(x),
         Interfaces.C.int(y),
         Interfaces.C.int(width),
         Interfaces.C.int(height),
         c_title, status);
      require_native_success (status);
      Interfaces.C.Strings.free (c_title);
      return native;
    exception
      when others =>
        Interfaces.C.Strings.free (c_title);
        raise;
    end;
  end create_native_window;

  procedure process_commands (ctx : Context_Access)
  is
    cmd              : Guiyom.Display_Commands.Command_Access;
    found            : Boolean;
    execution_failed : Boolean;
    execution_error  : Ada.Exceptions.Exception_Occurrence;
  begin
    if ctx = null or else ctx.channels = null or else
       ctx.channels.control_consumer = null
    then
      raise Program_Error with "Cocoa: missing command consumer";
    end if;

    for turn in 1 .. 64 loop
      Guiyom.Display_Commands.Channel.get
        (ctx.channels.control_consumer.all, cmd, found);
      exit when not found;

      if cmd /= null then
        Guiyom.Display.Command_Execution.execute_and_release
          (cmd, ctx.all, execution_failed, execution_error);
        if execution_failed then
          Ada.Exceptions.reraise_occurrence (execution_error);
        end if;
      end if;
    end loop;

    if ctx.channels.control_consumer.has_pending then
      require_native_success
        (Interfaces.C.int(ctx.channels.control_consumer.signal_checked));
    end if;
  end process_commands;

  -----------------------------------------------------------------------------
  -- Main-run-loop attachment. DCTR retains command ownership; AppKit supplies
  -- bounded processing opportunities without a second queue or polling task.
  -----------------------------------------------------------------------------
  function service (owner : System.Address) return Interfaces.C.int
    with Convention => C;

  function service (owner : System.Address) return Interfaces.C.int
  is
    ctx : constant Context_Access :=
      Context_Access(Context_Conversions.To_Pointer (owner));
  begin
    require_main_thread;
    if ctx.shutdown_requested then
      return 1;
    end if;
    if ctx.servicing then
      raise Program_Error with "Cocoa: recursive Display execution";
    end if;
    ctx.servicing := True;
    require_native_success
      (Interfaces.C.int(ctx.channels.control_consumer.consume_wakeup));
    if ctx.hold_service_callback_for_test then
      -- The existing native CFFileDescriptor callback borrows this Display
      -- until its return. A host-main-thread lifecycle detach is serialized
      -- behind this callback, not allowed to reclaim its owner mid-service.
      ctx.service_callback_held_for_test := True;
      for attempt in 1 .. 5_000 loop
        exit when not ctx.hold_service_callback_for_test;
        delay 0.001;
      end loop;
      ctx.service_callback_held_for_test := False;
      if ctx.hold_service_callback_for_test then
        raise Program_Error with "Cocoa native callback hold timed out";
      end if;
    end if;
    if ctx.fail_service_resource_for_test then
      ctx.fail_service_resource_for_test := False;
      raise Storage_Error with "Injected Cocoa service resource exhaustion";
    end if;
    process_commands (ctx);
    ctx.process_pending_presents;
    flush_native_input (ctx.all);
    ctx.flush_pending_events;
    ctx.servicing := False;
    return 0;
  exception
    when error : others =>
      ctx.servicing := False;
      fail_execution (ctx.all, error);
      return 1;
  end service;

  function attach (owner : System.Address) return Interfaces.C.int
    with Convention => C;

  function attach (owner : System.Address) return Interfaces.C.int
  is
    ctx : constant Context_Access :=
      Context_Access(Context_Conversions.To_Pointer (owner));
    status : Interfaces.C.int;
  begin
    require_main_thread;
    if ctx.native_attachment /= System.NULL_ADDRESS then
      raise Program_Error with "Cocoa: duplicate Display attachment";
    end if;
    ctx.shutdown_requested := False;
    ctx.hold_service_callback_for_test := False;
    ctx.service_callback_held_for_test := False;
    ctx.fail_service_resource_for_test := False;
    ctx.hold_native_input_for_test := False;
    ctx.native_input_held_for_test := False;
    -- A successfully quiesced prior execution may have stopped while waiting
    -- for Session dispatch or caret completion. That receipt belongs only to
    -- the prior execution and cannot gate newly admitted native input.
    ctx.input_completion.reset;
    ctx.input_head := 1;
    ctx.input_count := 0;
    ctx.text_refresh_pending := False;
    ctx.input_delivery_pending := False;
    ctx.is_shutdown := False;
    ctx.native_attachment := glue_attach
      (Interfaces.C.int(ctx.channels.control_consumer.get_event_fd),
       owner, service'access, status);
    require_native_success (status);
    if ctx.native_attachment = System.NULL_ADDRESS then
      raise Guiyom.Display.External_Failure with
        "Cocoa: main-run-loop attachment failed";
    end if;
    return 0;
  exception
    when error : others =>
      Ada.Exceptions.save_occurrence (ctx.lifecycle_error, error);
      return 1;
  end attach;

  function detach (owner : System.Address) return Interfaces.C.int
    with Convention => C;

  function detach (owner : System.Address) return Interfaces.C.int
  is
    ctx : constant Context_Access :=
      Context_Access(Context_Conversions.To_Pointer (owner));
  begin
    require_main_thread;
    if ctx.servicing then
      raise Program_Error with "Cocoa: shutdown inside Display execution";
    end if;
    if ctx.native_attachment /= System.NULL_ADDRESS then
      require_native_success (glue_detach (ctx.native_attachment));
      ctx.native_attachment := System.NULL_ADDRESS;
    end if;
    for slot of ctx.input_events loop
      glue_release_key (slot.key_event);
      slot.key_event := System.Null_Address;
    end loop;
    ctx.input_count := 0;
    ctx.text_refresh_pending := False;
    -- Native destruction belongs to this same main-thread boundary. The
    -- framework shutdown wrapper observes the completed common phase.
    Guiyom.Display.finalize_common_shutdown (ctx.all);
    return 0;
  exception
    when error : others =>
      Ada.Exceptions.save_occurrence (ctx.lifecycle_error, error);
      return 1;
  end detach;

  procedure invoke_lifecycle
    (self : in out Context; callback : Native_Callback)
  is
    status : Interfaces.C.int;
  begin
    Ada.Exceptions.save_occurrence
      (self.lifecycle_error, Ada.Exceptions.Null_Occurrence);
    status := glue_invoke (self'address, callback);
    if status /= 0 then
      if Ada.Exceptions.exception_identity (self.lifecycle_error) /=
        Ada.Exceptions.Null_Id
      then
        Ada.Exceptions.reraise_occurrence (self.lifecycle_error);
      end if;
      require_native_success (status);
    end if;
  end invoke_lifecycle;

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation
  is
    pragma unreferenced (self);
  begin
    -- This backend currently defines logical typography at factor one,
    -- independently of native raster density. No platform text factor is
    -- currently observed; this explicit policy is also used before creation.
    return
      (status            => Guiyom.Display.Initial_Typography_Ready,
       text_scale_factor => Guiyom.UNIT_SCALE);
  end query_initial_typography;

  overriding procedure startup_backend (self : in out Context) is
  begin
    invoke_lifecycle (self, attach'access);
  end startup_backend;

  overriding procedure shutdown_backend (self : in out Context) is
  begin
    if self.is_shutdown then
      return;
    end if;
    self.request_shutdown;
    invoke_lifecycle (self, detach'access);
  end shutdown_backend;

  overriding procedure complete_shutdown (self : in out Context) is
  begin
    self.is_shutdown := True;
  end complete_shutdown;

  -----------------------------------------------------------------------------
  --  Native windows
  -----------------------------------------------------------------------------
  overriding function get_native_window_capabilities (self : Context)
     return Guiyom.Display.Native_Window_Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (absolute_position_request => False,
       undecorated_creation      => False,
       non_activating_auxiliary_creation => False,
       ordinary_menu_creation => False,
       active_focus_request      => True,
       client_size_request       => False,
       size_limits               => False,
       resizable_control         => True,
       transient_relationship    => True);
  end get_native_window_capabilities;

  overriding procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      : Guiyom.Window_Control.Size_Control_Snapshot)
  is
    pragma Unreferenced (self);
  begin
    Guiyom.Protocol.Window_Control.validate (snapshot);
    if snapshot.requested_size.present or else
       snapshot.limits /= Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS
    then
      raise Program_Error with
        "Guiyom.Display.Cocoa: unsupported native size-control state";
    end if;
    require_native_success
      (glue_set_resizable
        (native_handle, (if snapshot.resizable then 1 else 0)));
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
    width      : constant Integer := Integer(initial_client_size.width);
    height     : constant Integer := Integer(initial_client_size.height);
    lease      : Guiyom.Display.Resource_Lease;
    native     : System.Address := System.NULL_ADDRESS;
    metrics    : aliased Native_Metrics;
    native_transferred : Boolean := False;
  begin
    require_main_thread;
    if not Guiyom.Display.supports_creation_policy
      (self.get_native_window_capabilities, policy)
    then
      raise Program_Error with
        "Guiyom.Display: unsupported Window creation policy reached backend";
    end if;

    if width <= 0 or else height <= 0 then
      raise Program_Error with
        "Guiyom.Display.Cocoa: native window size must be positive";
    end if;

    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.Cocoa: create_window requires a valid handle";
    end if;

    begin
      native := create_native_window (0, 0, width, height, title);
      if native = System.NULL_ADDRESS then
        raise Native_Operation_Error with
          "Guiyom.Display.Cocoa: native window creation failed";
      end if;

      Guiyom.Display.set_native_handle (lease, native);
      native_transferred := True;
      require_native_success (glue_window_metrics (native, metrics'access));
      Guiyom.Display.create_renderer
        (lease, Integer(metrics.pixel_width), Integer(metrics.pixel_height));
      Guiyom.Display.set_native_size
        (lease, Integer(metrics.pixel_width), Integer(metrics.pixel_height));

      require_native_success
        (glue_observe_window
           (native, self'address, handle, observe_metrics'access,
            observe_input'access, capture_text'Access, apply_text'Access));

      if Guiyom.Display.complete_window_creation(self, attempt) /=
         Guiyom.Display.Completion_Committed
      then
        raise Program_Error with "Display: exact native completion was rejected";
      end if;
      require_native_success
        (observe_metrics (self'address, handle, metrics'access, 0));
    exception
      when error : others =>
        -- Once published into the resource lease, renderer/native ownership
        -- stays with that exact resource through terminal Display teardown.
        -- Never erase the handle before native destruction has succeeded.
        fail_execution (self, error);
        if not native_transferred and then native /= System.NULL_ADDRESS then
          begin
            require_native_success (glue_destroy_window (native));
          exception
            when cleanup_error : others =>
              fail_execution (self, cleanup_error);
          end;
        end if;
        begin
          Guiyom.Display.release (lease);
        exception
          when cleanup_error : others =>
            fail_execution (self, cleanup_error);
        end;
        Ada.Exceptions.reraise_occurrence (error);
    end;

    Guiyom.Display.release (lease);
    return Guiyom.Display.Creation_Complete;
  end create_window;

  overriding procedure apply_native_transient_for
    (self : in out Context;
     target, transient_for : Guiyom.Display.Resource_Lease)
  is
    pragma Unreferenced (self);
  begin
    require_native_success
      (glue_set_transient_for
        (Guiyom.Display.native_handle (target),
         (if Guiyom.Display.is_valid (transient_for)
          then Guiyom.Display.native_handle (transient_for)
          else System.NULL_ADDRESS)));
  end apply_native_transient_for;

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                     := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0)
  is
    pragma unreferenced (is_modal);
    native : constant System.Address := native_window (self, handle);
  begin
    if Guiyom.Window_Control.Control_Revision'Pos(input_revision) /= 0 then
      raise Program_Error with "backend does not support anchored input admission";
    end if;
    if native = System.NULL_ADDRESS then
      return;
    end if;

    self.prepare_transient_for (handle, parent_handle);
    case activation_mode is
      when Guiyom.Activate =>
        require_native_success (glue_show_window (native, 1));
      when Guiyom.No_Activate =>
        require_native_success (glue_show_window (native, 0));
    end case;
  end show_window;

  overriding procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    native : constant System.Address := native_window (self, handle);
  begin
    if native /= System.NULL_ADDRESS then
      require_native_success (glue_restack_window (native));
    end if;
  end restack_window;

  overriding procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    native : constant System.Address := native_window (self, handle);
  begin
    if native /= System.NULL_ADDRESS then
      self.prepare_transient_for (handle, Guiyom.NULL_WINDOW_HANDLE);
      require_native_success (glue_hide_window (native));
    end if;
  end hide_window;

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0)
  is
    pragma unreferenced (timestamp);
    native : constant System.Address := native_window (self, handle);
  begin
    if native = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Display.Cocoa: active-focus request requires a native window";
    end if;

    require_native_success (glue_request_focus (native));
  end request_active_focus;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address)
  is
    pragma unreferenced (self, device_context);
  begin
    if native_handle /= System.NULL_ADDRESS then
      require_native_success (glue_destroy_window (native_handle));
    end if;
  end destroy_native_window;

  -----------------------------------------------------------------------------
  --  Presentation and event processing
  -----------------------------------------------------------------------------
  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index)
  is
    lease : Guiyom.Display.Resource_Lease;
    frame : Guiyom.Display.Resource_Frame_Snapshot;
    win   : System.Address;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;

    begin
      frame := Guiyom.Display.snapshot_present_frame (lease, buffer_idx);
      win   := Guiyom.Display.native_handle (lease);

      if frame.valid and then win /= System.NULL_ADDRESS then
        require_native_success
          (glue_update_layer
             (win, frame.pixels,
              Interfaces.C.int(frame.width), Interfaces.C.int(frame.height)));
      end if;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;

    Guiyom.Display.release (lease);

    if self.has_deferred_resources then
      self.cleanup_deferred_resources;
    end if;
  end present;

  overriding function get_fd (self : Context) return Clair.IO.Descriptor
  is
    pragma unreferenced (self);
  begin
    return Clair.IO.INVALID_DESCRIPTOR;
  end get_fd;

  overriding procedure dispatch_events (self : in out Context) is
  begin
    require_main_thread;
    require_native_success (service (self'address));
  end dispatch_events;

  overriding procedure request_shutdown (self : in out Context) is
  begin
    self.shutdown_requested := True;
  end request_shutdown;

  overriding function get_backend_crash_count (self : Context) return Natural is
  begin
    return self.backend_task_crash_count;
  end get_backend_crash_count;

end Guiyom.Display.Cocoa;
