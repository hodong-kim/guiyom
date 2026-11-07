-- ============================================================================
-- guiyom-text_document.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Interfaces.C;

package body Guiyom.Text_Document is

  package UString renames Ada.Strings.Unbounded;

  use type Interfaces.C.int;
  use type Offset;
  use type Piece_Tree.Backing_Id;
  use type Piece_Tree.Backing_Kind;
  use type System.Address;

  NATIVE_SUCCESS          : constant Interfaces.C.int := 0;
  NATIVE_INVALID_PATH     : constant Interfaces.C.int := 1;
  NATIVE_NOT_FOUND        : constant Interfaces.C.int := 2;
  NATIVE_ACCESS_DENIED    : constant Interfaces.C.int := 3;
  NATIVE_RESOURCE_LIMITED : constant Interfaces.C.int := 4;
  NATIVE_IO_FAILURE       : constant Interfaces.C.int := 5;
  NATIVE_ALREADY_EXISTS    : constant Interfaces.C.int := 6;

  subtype Native_Offset is Interfaces.C.unsigned_long_long;

  type U16_Array is array (Positive range <>) of Interfaces.Unsigned_16
  with Convention => C;
  type U16_Array_Access is access U16_Array;
  procedure free_u16_array is new Ada.Unchecked_Deallocation
    (Object => U16_Array,
     Name   => U16_Array_Access);

  function native_open_posix
    (path_data   : System.Address;
     path_bytes  : Interfaces.C.size_t;
     source_size : access Native_Offset;
     status      : access Interfaces.C.int)
  return System.Address
  with Import, Convention => C,
       External_Name => "guiyom_text_document_source_open_posix";

  function native_open_windows
    (path_data   : System.Address;
     path_units  : Interfaces.C.size_t;
     source_size : access Native_Offset;
     status      : access Interfaces.C.int)
  return System.Address
  with Import, Convention => C,
       External_Name => "guiyom_text_document_source_open_windows";

  function native_read
    (handle : System.Address;
     offset : Native_Offset;
     target : System.Address;
     bytes  : Interfaces.C.size_t;
     status : access Interfaces.C.int)
  return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_text_document_source_read";

  procedure native_close (handle : System.Address)
  with Import, Convention => C,
       External_Name => "guiyom_text_document_source_close";

  function native_output_create_posix
    (path_data  : System.Address;
     path_bytes : Interfaces.C.size_t;
     status     : access Interfaces.C.int)
  return System.Address
  with Import, Convention => C,
       External_Name => "guiyom_text_document_output_create_posix";

  function native_output_create_windows
    (path_data  : System.Address;
     path_units : Interfaces.C.size_t;
     status     : access Interfaces.C.int)
  return System.Address
  with Import, Convention => C,
       External_Name => "guiyom_text_document_output_create_windows";

  function native_output_write
    (handle : System.Address;
     data   : System.Address;
     bytes  : Interfaces.C.size_t;
     status : access Interfaces.C.int)
  return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_text_document_output_write";

  function native_output_close
    (handle : System.Address;
     status : access Interfaces.C.int)
  return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_text_document_output_close";

  procedure native_output_commit (handle : System.Address)
  with Import, Convention => C,
       External_Name => "guiyom_text_document_output_commit";

  function native_output_abort
    (handle : System.Address;
     status : access Interfaces.C.int)
  return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_text_document_output_abort";

  procedure free_control is new Ada.Unchecked_Deallocation
    (Object => Control,
     Name   => Control_Access);

  type String_Access is access String;
  procedure free_string is new Ada.Unchecked_Deallocation
    (Object => String,
     Name   => String_Access);

  function mapped_status (value : Interfaces.C.int) return Status is
  begin
    case value is
      when NATIVE_SUCCESS          => return Success;
      when NATIVE_INVALID_PATH     => return Invalid_Path;
      when NATIVE_NOT_FOUND        => return Not_Found;
      when NATIVE_ACCESS_DENIED    => return Access_Denied;
      when NATIVE_RESOURCE_LIMITED => return Resource_Limited;
      when NATIVE_IO_FAILURE       => return Io_Failure;
      when NATIVE_ALREADY_EXISTS    => return Already_Exists;
      when others                  => return Io_Failure;
    end case;
  end mapped_status;

  function has_nul (value : String) return Boolean is
  begin
    for item of value loop
      if item = Character'Val (0) then
        return True;
      end if;
    end loop;
    return False;
  end has_nul;

  function has_nul (value : Wide_String) return Boolean is
  begin
    for item of value loop
      if item = Wide_Character'Val (0) then
        return True;
      end if;
    end loop;
    return False;
  end has_nul;

  protected body Lifetime_Gate is

    procedure retain (result : out Status) is
    begin
      if not accepting or else references = 0 then
        result := Closed;
      elsif references = Natural'Last then
        result := Resource_Limited;
      else
        references := references + 1;
        result := Success;
      end if;
    end retain;

    procedure retain_reference (result : out Status) is
    begin
      if references = 0 then
        result := Closed;
      elsif references = Natural'Last then
        result := Resource_Limited;
      else
        references := references + 1;
        result := Success;
      end if;
    end retain_reference;

    procedure close_owner (last : out Boolean) is
    begin
      if references = 0 then
        raise Program_Error with
          "Guiyom.Text_Document owner reference already released";
      end if;
      accepting := False;
      references := references - 1;
      last := references = 0;
    end close_owner;

    procedure release_reference (last : out Boolean) is
    begin
      if references = 0 then
        raise Program_Error with
          "Guiyom.Text_Document reference underflow";
      end if;
      references := references - 1;
      last := references = 0;
    end release_reference;

    entry lock when not locked is
    begin
      locked := True;
    end lock;

    procedure try_lock (acquired : out Boolean) is
    begin
      acquired := not locked;
      if acquired then
        locked := True;
      end if;
    end try_lock;

    procedure unlock is
    begin
      if not locked then
        raise Program_Error with
          "Guiyom.Text_Document data lock is not held";
      end if;
      locked := False;
    end unlock;

  end Lifetime_Gate;

  procedure close_source (self : in out Source_State) is
  begin
    if self.kind = Native_Source and then
       self.handle /= System.NULL_ADDRESS
    then
      native_close (self.handle);
    end if;
    self.handle := System.NULL_ADDRESS;
    self.size := 0;
    self.pattern := UString.Null_Unbounded_String;
    self.fail_reads := False;
    self.kind := No_Source;
  end close_source;

  procedure destroy_control (value : in out Control_Access) is
  begin
    if value = null then
      return;
    end if;
    close_source (value.source);
    free_control (value);
  end destroy_control;

  procedure move_source
    (source : in out Source_State;
     target : in out Source_State) is
  begin
    if target.kind /= No_Source then
      raise Program_Error with
        "Guiyom.Text_Document source move target is not empty";
    end if;

    case source.kind is
      when No_Source =>
        null;

      when Native_Source =>
        target.handle := source.handle;
        target.size := source.size;
        target.kind := Native_Source;

        source.handle := System.NULL_ADDRESS;
        source.size := 0;
        source.kind := No_Source;

      when Synthetic_Source =>
        -- Copy the only potentially allocating component before publishing the
        -- target kind. On allocation failure both values remain independently
        -- finalizable and no native handle can have two owners.
        target.pattern := source.pattern;
        target.size := source.size;
        target.fail_reads := source.fail_reads;
        target.kind := Synthetic_Source;

        source.pattern := UString.Null_Unbounded_String;
        source.size := 0;
        source.fail_reads := False;
        source.kind := No_Source;
    end case;
  end move_source;

  procedure install_source
    (self   : in out Context;
     source : in out Source_State;
     result : out Status)
  is
    created : Control_Access := null;
  begin
    if self.control /= null then
      close_source (source);
      result := Invalid_State;
      return;
    end if;

    begin
      created := new Control;
      move_source (source, created.source);
      if created.source.size /= 0 then
        Piece_Tree.initialize
          (created.pieces,
           Piece_Tree.make_piece
             (kind           => Piece_Tree.Source_Backing,
              backing        => SOURCE_BACKING,
              backing_offset => 0,
              length         => created.source.size));
      end if;
      self.control := created;
      result := Success;
    exception
      when Storage_Error =>
        if created = null then
          close_source (source);
        else
          destroy_control (created);
        end if;
        result := Resource_Limited;
      when others =>
        if created = null then
          close_source (source);
        else
          destroy_control (created);
        end if;
        raise;
    end;
  end install_source;

  procedure open_posix
    (self   : in out Context;
     path   : String;
     result : out Status)
  is
    native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
    native_size   : aliased Native_Offset := 0;
    handle        : System.Address := System.NULL_ADDRESS;
    source        : Source_State;
  begin
    result := Invalid_Path;
    if self.control /= null then
      result := Invalid_State;
      return;
    elsif path'Length = 0 or else path (path'First) /= '/' then
      return;
    elsif path'Length > MAX_NATIVE_PATH_BYTES then
      result := Resource_Limited;
      return;
    elsif has_nul (path) then
      return;
    end if;

    handle := native_open_posix
      (path (path'First)'Address,
       Interfaces.C.size_t (path'Length),
       native_size'access,
       native_status'access);
    result := mapped_status (native_status);
    if result /= Success then
      if handle /= System.NULL_ADDRESS then
        native_close (handle);
      end if;
      return;
    elsif handle = System.NULL_ADDRESS then
      result := Io_Failure;
      return;
    end if;

    source.kind := Native_Source;
    source.handle := handle;
    source.size := Offset (native_size);
    install_source (self, source, result);
  end open_posix;

  procedure open_windows
    (self   : in out Context;
     path   : Wide_String;
     result : out Status)
  is
    native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
    native_size   : aliased Native_Offset := 0;
    handle        : System.Address := System.NULL_ADDRESS;
    source        : Source_State;
  begin
    result := Invalid_Path;
    if self.control /= null then
      result := Invalid_State;
      return;
    elsif path'Length = 0 then
      return;
    elsif path'Length > MAX_NATIVE_PATH_UNITS then
      result := Resource_Limited;
      return;
    elsif has_nul (path) then
      return;
    end if;

    declare
      units : U16_Array_Access := null;
    begin
      begin
        units := new U16_Array (1 .. path'Length);
      exception
        when Storage_Error =>
          result := Resource_Limited;
          return;
      end;

      for index in path'Range loop
        if Wide_Character'Pos (path (index)) > 16#FFFF# then
          free_u16_array (units);
          result := Invalid_Path;
          return;
        end if;
        units (index - path'First + 1) :=
          Interfaces.Unsigned_16 (Wide_Character'Pos (path (index)));
      end loop;
      handle := native_open_windows
        (units (units'First)'Address,
         Interfaces.C.size_t (units'Length),
         native_size'access,
         native_status'access);
      free_u16_array (units);
    exception
      when others =>
        free_u16_array (units);
        raise;
    end;

    result := mapped_status (native_status);
    if result /= Success then
      if handle /= System.NULL_ADDRESS then
        native_close (handle);
      end if;
      return;
    elsif handle = System.NULL_ADDRESS then
      result := Io_Failure;
      return;
    end if;

    source.kind := Native_Source;
    source.handle := handle;
    source.size := Offset (native_size);
    install_source (self, source, result);
  end open_windows;

  procedure open_synthetic
    (self        : in out Context;
     source_size : Offset;
     pattern     : String;
     fail_reads  : Boolean;
     result      : out Status)
  is
    source : Source_State;
  begin
    if self.control /= null then
      result := Invalid_State;
      return;
    elsif pattern'Length = 0 then
      result := Invalid_Path;
      return;
    elsif Offset (pattern'Length) > MAX_READ_BYTES then
      result := Resource_Limited;
      return;
    end if;

    begin
      source.kind := Synthetic_Source;
      source.size := source_size;
      source.pattern := UString.To_Unbounded_String (pattern);
      source.fail_reads := fail_reads;
    exception
      when Storage_Error =>
        result := Resource_Limited;
        return;
    end;
    install_source (self, source, result);
  end open_synthetic;

  procedure close (self : in out Context)
  is
    value : Control_Access := self.control;
    last  : Boolean := False;
  begin
    if value = null then
      return;
    end if;
    self.control := null;
    value.lifetime.close_owner (last);
    if last then
      destroy_control (value);
    end if;
  end close;

  overriding procedure finalize (self : in out Context) is
  begin
    close (self);
  end finalize;

  function is_open (self : Context) return Boolean is
    (self.control /= null);

  procedure acquire_hold
    (self   : Context;
     target : in out Hold;
     result : out Status)
  is
    value : constant Control_Access := self.control;
  begin
    if target.state.control /= null then
      result := Invalid_State;
      return;
    elsif value = null then
      result := Closed;
      return;
    end if;

    value.lifetime.retain (result);
    if result = Success then
      target.state.control := value;
    end if;
  end acquire_hold;

  procedure acquire_hold
    (self   : Hold;
     target : in out Hold;
     result : out Status)
  is
    value : constant Control_Access := self.state.control;
  begin
    if target.state.control /= null then
      result := Invalid_State;
      return;
    elsif value = null then
      result := Closed;
      return;
    end if;

    value.lifetime.retain_reference (result);
    if result = Success then
      target.state.control := value;
    end if;
  end acquire_hold;

  procedure release (self : in out Hold)
  is
    value : Control_Access := self.state.control;
    last  : Boolean := False;
  begin
    if value = null then
      return;
    end if;
    self.state.control := null;
    value.lifetime.release_reference (last);
    if last then
      destroy_control (value);
    end if;
  end release;

  overriding procedure finalize (self : in out Hold_State)
  is
    value : Control_Access := self.control;
    last  : Boolean := False;
  begin
    if value = null then
      return;
    end if;
    self.control := null;
    value.lifetime.release_reference (last);
    if last then
      destroy_control (value);
    end if;
  end finalize;

  function is_active (self : Hold) return Boolean is
    (self.state.control /= null);

  function extent (self : Hold) return Offset
  is
    value  : constant Control_Access := self.state.control;
    answer : Offset;
    locked : Boolean := False;
  begin
    if value = null then
      raise Program_Error with "Guiyom.Text_Document Hold is inactive";
    end if;
    value.lifetime.lock;
    locked := True;
    answer := Piece_Tree.extent (value.pieces);
    value.lifetime.unlock;
    locked := False;
    return answer;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end extent;

  function current_revision (self : Hold) return Revision
  is
    value  : constant Control_Access := self.state.control;
    answer : Revision;
    locked : Boolean := False;
  begin
    if value = null then
      raise Program_Error with "Guiyom.Text_Document Hold is inactive";
    end if;
    value.lifetime.lock;
    locked := True;
    answer := value.revision_value;
    value.lifetime.unlock;
    locked := False;
    return answer;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end current_revision;

  function is_dirty (self : Hold) return Boolean
  is
    value  : constant Control_Access := self.state.control;
    answer : Boolean;
    locked : Boolean := False;
  begin
    if value = null then
      raise Program_Error with "Guiyom.Text_Document Hold is inactive";
    end if;
    value.lifetime.lock;
    locked := True;
    answer := value.dirty;
    value.lifetime.unlock;
    locked := False;
    return answer;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end is_dirty;

  procedure materialize_output
    (self              : in out Hold;
     expected_revision : Revision;
     output            : in out System.Address;
     result            : out Status;
     cleanup_result    : out Status)
  is
    value           : constant Control_Access := self.state.control;
    expected_extent : Offset := 0;
    cursor          : Offset := 0;
    locked          : Boolean := False;

    procedure abort_output is
      native_status : aliased Interfaces.C.int := NATIVE_SUCCESS;
      ignored       : Interfaces.C.int;
    begin
      if output /= System.NULL_ADDRESS then
        ignored := native_output_abort (output, native_status'access);
        pragma Unreferenced (ignored);
        cleanup_result := mapped_status (native_status);
        output := System.NULL_ADDRESS;
      end if;
    end abort_output;
  begin
    cleanup_result := Success;
    if value = null then
      abort_output;
      result := Closed;
      return;
    elsif expected_revision = NO_REVISION then
      abort_output;
      result := Stale_Revision;
      return;
    elsif output = System.NULL_ADDRESS then
      result := Io_Failure;
      return;
    end if;

    value.lifetime.lock;
    locked := True;
    if value.revision_value /= expected_revision then
      value.lifetime.unlock;
      locked := False;
      abort_output;
      result := Stale_Revision;
      return;
    end if;
    expected_extent := Piece_Tree.extent (value.pieces);
    value.lifetime.unlock;
    locked := False;

    while cursor < expected_extent loop
      declare
        data              : UString.Unbounded_String;
        next_offset       : Offset;
        captured_revision : Revision;
        complete          : Boolean;
      begin
        read
          (self,
           cursor,
           expected_extent - cursor,
           data,
           next_offset,
           captured_revision,
           complete,
           result);
        if result /= Success then
          abort_output;
          return;
        elsif captured_revision /= expected_revision then
          abort_output;
          result := Stale_Revision;
          return;
        elsif next_offset <= cursor then
          abort_output;
          raise Program_Error with
            "Guiyom.Text_Document materialization made no progress";
        end if;

        declare
          text          : constant String := UString.To_String (data);
          native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
          written       : Interfaces.C.int;
        begin
          if text'Length = 0 then
            abort_output;
            raise Program_Error with
              "Guiyom.Text_Document materialization produced no bytes";
          end if;
          written := native_output_write
            (output,
             text (text'First)'Address,
             Interfaces.C.size_t (text'Length),
             native_status'access);
          result := mapped_status (native_status);
          if result /= Success or else written /= 1 then
            if result = Success then
              result := Io_Failure;
            end if;
            abort_output;
            return;
          end if;
        exception
          when Storage_Error =>
            abort_output;
            result := Resource_Limited;
            return;
        end;

        cursor := next_offset;
      end;
    end loop;

    declare
      native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
      close_result  : Interfaces.C.int;
    begin
      close_result := native_output_close (output, native_status'access);
      result := mapped_status (native_status);
      if result /= Success or else close_result /= 1 then
        if result = Success then
          result := Io_Failure;
        end if;
        abort_output;
        return;
      end if;
    end;

    value.lifetime.lock;
    locked := True;
    if value.revision_value /= expected_revision or else
       Piece_Tree.extent (value.pieces) /= expected_extent
    then
      value.lifetime.unlock;
      locked := False;
      abort_output;
      result := Stale_Revision;
      return;
    end if;
    value.dirty := False;
    value.lifetime.unlock;
    locked := False;

    native_output_commit (output);
    output := System.NULL_ADDRESS;
    result := Success;
  exception
    when Storage_Error =>
      if locked then
        value.lifetime.unlock;
      end if;
      abort_output;
      result := Resource_Limited;
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      abort_output;
      raise;
  end materialize_output;

  procedure materialize_posix
    (self              : in out Hold;
     expected_revision : Revision;
     path              : String;
     result            : out Status;
     cleanup_result    : out Status)
  is
    native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
    output        : System.Address := System.NULL_ADDRESS;
  begin
    cleanup_result := Success;
    if self.state.control = null then
      result := Closed;
      return;
    elsif path'Length = 0 or else path (path'First) /= '/' then
      result := Invalid_Path;
      return;
    elsif path'Length > MAX_NATIVE_PATH_BYTES then
      result := Resource_Limited;
      return;
    elsif has_nul (path) then
      result := Invalid_Path;
      return;
    end if;

    -- Reject stale work before creating a destination.
    declare
      value  : constant Control_Access := self.state.control;
      locked : Boolean := False;
    begin
      value.lifetime.lock;
      locked := True;
      if value.revision_value /= expected_revision then
        value.lifetime.unlock;
        locked := False;
        result := Stale_Revision;
        return;
      end if;
      value.lifetime.unlock;
      locked := False;
    exception
      when others =>
        if locked then
          value.lifetime.unlock;
        end if;
        raise;
    end;

    output := native_output_create_posix
      (path (path'First)'Address,
       Interfaces.C.size_t (path'Length),
       native_status'access);
    result := mapped_status (native_status);
    if result /= Success then
      if output /= System.NULL_ADDRESS then
        declare
          cleanup_status : aliased Interfaces.C.int := NATIVE_SUCCESS;
          ignored        : Interfaces.C.int;
        begin
          ignored := native_output_abort (output, cleanup_status'access);
          pragma Unreferenced (ignored);
          cleanup_result := mapped_status (cleanup_status);
        end;
      end if;
      return;
    elsif output = System.NULL_ADDRESS then
      result := Io_Failure;
      return;
    end if;

    materialize_output
      (self, expected_revision, output, result, cleanup_result);
  end materialize_posix;

  procedure materialize_windows
    (self              : in out Hold;
     expected_revision : Revision;
     path              : Wide_String;
     result            : out Status;
     cleanup_result    : out Status)
  is
    native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
    output        : System.Address := System.NULL_ADDRESS;
  begin
    cleanup_result := Success;
    if self.state.control = null then
      result := Closed;
      return;
    elsif path'Length = 0 then
      result := Invalid_Path;
      return;
    elsif path'Length > MAX_NATIVE_PATH_UNITS then
      result := Resource_Limited;
      return;
    elsif has_nul (path) then
      result := Invalid_Path;
      return;
    end if;

    declare
      value  : constant Control_Access := self.state.control;
      locked : Boolean := False;
    begin
      value.lifetime.lock;
      locked := True;
      if value.revision_value /= expected_revision then
        value.lifetime.unlock;
        locked := False;
        result := Stale_Revision;
        return;
      end if;
      value.lifetime.unlock;
      locked := False;
    exception
      when others =>
        if locked then
          value.lifetime.unlock;
        end if;
        raise;
    end;

    declare
      units : U16_Array_Access := null;
    begin
      begin
        units := new U16_Array (1 .. path'Length);
      exception
        when Storage_Error =>
          result := Resource_Limited;
          return;
      end;

      for index in path'Range loop
        if Wide_Character'Pos (path (index)) > 16#FFFF# then
          free_u16_array (units);
          result := Invalid_Path;
          return;
        end if;
        units (index - path'First + 1) :=
          Interfaces.Unsigned_16 (Wide_Character'Pos (path (index)));
      end loop;
      output := native_output_create_windows
        (units (units'First)'Address,
         Interfaces.C.size_t (units'Length),
         native_status'access);
      free_u16_array (units);
    exception
      when others =>
        free_u16_array (units);
        raise;
    end;

    result := mapped_status (native_status);
    if result /= Success then
      if output /= System.NULL_ADDRESS then
        declare
          cleanup_status : aliased Interfaces.C.int := NATIVE_SUCCESS;
          ignored        : Interfaces.C.int;
        begin
          ignored := native_output_abort (output, cleanup_status'access);
          pragma Unreferenced (ignored);
          cleanup_result := mapped_status (cleanup_status);
        end;
      end if;
      return;
    elsif output = System.NULL_ADDRESS then
      result := Io_Failure;
      return;
    end if;

    materialize_output
      (self, expected_revision, output, result, cleanup_result);
  end materialize_windows;

  procedure capture_read_plan
    (self            : Hold;
     start           : Offset;
     requested_bytes : Offset;
     plan            : out Read_Plan;
     result          : out Status)
  is
    value           : constant Control_Access := self.state.control;
    document_extent : Offset;
    target_end      : Offset;
    cursor          : Offset;
    remaining       : Offset;
    piece_start     : Offset;
    piece_value     : Piece_Tree.Piece;
    piece_offset    : Offset;
    available       : Offset;
    budget          : Offset;
    take            : Offset;
    found           : Boolean;
    locked          : Boolean := False;
  begin
    plan := (others => <>);
    if value = null then
      result := Closed;
      return;
    end if;

    value.lifetime.lock;
    locked := True;
    document_extent := Piece_Tree.extent (value.pieces);
    plan.revision_value := value.revision_value;
    plan.start_offset := start;
    plan.next_offset := start;

    if start > document_extent or else
       requested_bytes > document_extent - start
    then
      result := Invalid_Range;
      value.lifetime.unlock;
      locked := False;
      return;
    end if;

    target_end := start + requested_bytes;
    cursor := start;
    budget := MAX_READ_BYTES;

    while cursor < target_end and then
          budget /= 0 and then
          plan.span_count < MAX_READ_SPANS
    loop
      Piece_Tree.lookup
        (value.pieces, cursor, found, piece_start, piece_value);
      if not found then
        raise Program_Error with
          "Guiyom.Text_Document read plan lost indexed position";
      end if;

      piece_offset := cursor - piece_start;
      available := Piece_Tree.get_length (piece_value) - piece_offset;
      remaining := target_end - cursor;
      take := Offset'Min (available, Offset'Min (remaining, budget));
      if take = 0 then
        raise Program_Error with
          "Guiyom.Text_Document read plan made no progress";
      end if;

      plan.span_count := plan.span_count + 1;
      plan.spans (plan.span_count) :=
        (piece_value    => piece_value,
         backing_offset =>
           Piece_Tree.get_backing_offset (piece_value) + piece_offset,
         length         => Natural (take));
      plan.output_bytes := plan.output_bytes + Natural (take);
      cursor := cursor + take;
      budget := budget - take;
    end loop;

    plan.next_offset := cursor;
    plan.complete := cursor = target_end;
    result := Success;
    value.lifetime.unlock;
    locked := False;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end capture_read_plan;

  procedure capture_backward_read_plan
    (self            : Hold;
     before          : Offset;
     requested_bytes : Offset;
     plan            : out Read_Plan;
     result          : out Status)
  is
    value           : constant Control_Access := self.state.control;
    document_extent : Offset;
    target_start    : Offset;
    cursor          : Offset;
    remaining       : Offset;
    piece_start     : Offset;
    piece_value     : Piece_Tree.Piece;
    piece_offset    : Offset;
    available       : Offset;
    budget          : Offset;
    take            : Offset;
    found           : Boolean;
    locked          : Boolean := False;
  begin
    plan := (others => <>);
    if value = null then
      result := Closed;
      return;
    end if;

    value.lifetime.lock;
    locked := True;
    document_extent := Piece_Tree.extent (value.pieces);
    plan.revision_value := value.revision_value;
    plan.start_offset := before;
    plan.next_offset := before;

    if before > document_extent or else requested_bytes > before then
      result := Invalid_Range;
      value.lifetime.unlock;
      locked := False;
      return;
    end if;

    target_start := before - requested_bytes;
    cursor := before;
    budget := MAX_READ_BYTES;

    while cursor > target_start and then
          budget /= 0 and then
          plan.span_count < MAX_READ_SPANS
    loop
      Piece_Tree.lookup
        (value.pieces, cursor - 1, found, piece_start, piece_value);
      if not found then
        raise Program_Error with
          "Guiyom.Text_Document backward read plan lost indexed position";
      end if;

      available := cursor - piece_start;
      remaining := cursor - target_start;
      take := Offset'Min (available, Offset'Min (remaining, budget));
      if take = 0 then
        raise Program_Error with
          "Guiyom.Text_Document backward read plan made no progress";
      end if;

      piece_offset := cursor - take - piece_start;
      plan.span_count := plan.span_count + 1;
      plan.spans (plan.span_count) :=
        (piece_value     => piece_value,
         backing_offset =>
           Piece_Tree.get_backing_offset (piece_value) + piece_offset,
         length          => Natural (take));
      plan.output_bytes := plan.output_bytes + Natural (take);
      cursor := cursor - take;
      budget := budget - take;
    end loop;

    plan.next_offset := cursor;
    plan.complete := cursor = target_start;
    result := Success;
    value.lifetime.unlock;
    locked := False;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end capture_backward_read_plan;

  procedure read_source
    (source : Source_State;
     source_offset : Offset;
     target : out String;
     result : out Status)
  is
    native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
    native_result : Interfaces.C.int;
  begin
    if Offset (target'Length) > source.size or else
       source_offset > source.size - Offset (target'Length)
    then
      result := Invalid_Range;
      return;
    elsif target'Length = 0 then
      result := Success;
      return;
    end if;

    case source.kind is
      when No_Source =>
        result := Closed;

      when Native_Source =>
        if source.handle = System.NULL_ADDRESS then
          result := Io_Failure;
          return;
        end if;
        native_result := native_read
          (source.handle,
           Native_Offset (source_offset),
           target (target'First)'Address,
           Interfaces.C.size_t (target'Length),
           native_status'access);
        result := mapped_status (native_status);
        if result = Success and then native_result /= 1 then
          result := Io_Failure;
        end if;

      when Synthetic_Source =>
        if source.fail_reads then
          result := Io_Failure;
          return;
        end if;
        declare
          pattern_length : constant Natural := UString.Length (source.pattern);
          pattern_index  : Natural :=
            Natural (source_offset mod Offset (pattern_length));
        begin
          for index in target'Range loop
            target (index) := UString.Element
              (source.pattern, pattern_index + 1);
            pattern_index := pattern_index + 1;
            if pattern_index = pattern_length then
              pattern_index := 0;
            end if;
          end loop;
        end;
        result := Success;
    end case;
  end read_source;

  procedure read
    (self              : in out Hold;
     start             : Offset;
     requested_bytes   : Offset;
     data              : out UString.Unbounded_String;
     next_offset       : out Offset;
     captured_revision : out Revision;
     complete          : out Boolean;
     result            : out Status)
  is
    plan  : Read_Plan;
    value : constant Control_Access := self.state.control;
  begin
    data := UString.Null_Unbounded_String;
    next_offset := start;
    complete := False;

    capture_read_plan (self, start, requested_bytes, plan, result);
    captured_revision := plan.revision_value;
    if result /= Success then
      return;
    end if;

    next_offset := plan.next_offset;
    complete := plan.complete;
    if plan.output_bytes = 0 then
      return;
    end if;

    declare
      buffer       : String_Access := null;
      output_index : Positive := 1;
    begin
      begin
        buffer := new String (1 .. plan.output_bytes);
      exception
        when Storage_Error =>
          next_offset := start;
          complete := False;
          result := Resource_Limited;
          return;
      end;

      begin
        for index in 1 .. plan.span_count loop
          declare
            span : constant Read_Span := plan.spans (index);
            last : constant Natural := output_index + span.length - 1;
          begin
            case Piece_Tree.get_kind (span.piece_value) is
              when Piece_Tree.Source_Backing =>
                if Piece_Tree.get_backing (span.piece_value) /= SOURCE_BACKING then
                  raise Program_Error with
                    "Guiyom.Text_Document read plan has unknown source backing";
                end if;
                read_source
                  (value.source,
                   span.backing_offset,
                   buffer.all (output_index .. last),
                   result);
                if result /= Success then
                  data := UString.Null_Unbounded_String;
                  next_offset := start;
                  complete := False;
                  free_string (buffer);
                  return;
                end if;

              when Piece_Tree.Edit_Backing =>
                Piece_Tree.read_edit
                  (span.piece_value,
                   span.backing_offset,
                   buffer.all (output_index .. last));
            end case;
            if last < buffer.all'Last then
              output_index := last + 1;
            end if;
          end;
        end loop;

        data := UString.To_Unbounded_String (buffer.all);
        free_string (buffer);
      exception
        when Storage_Error =>
          free_string (buffer);
          data := UString.Null_Unbounded_String;
          next_offset := start;
          complete := False;
          result := Resource_Limited;
          return;
        when others =>
          free_string (buffer);
          raise;
      end;
    end;
  end read;

  procedure read_before
    (self              : in out Hold;
     before            : Offset;
     requested_bytes   : Offset;
     data              : out UString.Unbounded_String;
     next_offset       : out Offset;
     captured_revision : out Revision;
     complete          : out Boolean;
     result            : out Status)
  is
    plan  : Read_Plan;
    value : constant Control_Access := self.state.control;
  begin
    data := UString.Null_Unbounded_String;
    next_offset := before;
    complete := False;

    capture_backward_read_plan
      (self, before, requested_bytes, plan, result);
    captured_revision := plan.revision_value;
    if result /= Success then
      return;
    end if;

    next_offset := plan.next_offset;
    complete := plan.complete;
    if plan.output_bytes = 0 then
      return;
    end if;

    declare
      buffer       : String_Access := null;
      output_index : Positive := 1;
    begin
      begin
        buffer := new String (1 .. plan.output_bytes);
      exception
        when Storage_Error =>
          next_offset := before;
          complete := False;
          result := Resource_Limited;
          return;
      end;

      begin
        for index in reverse 1 .. plan.span_count loop
          declare
            span : constant Read_Span := plan.spans (index);
            last : constant Natural := output_index + span.length - 1;
          begin
            case Piece_Tree.get_kind (span.piece_value) is
              when Piece_Tree.Source_Backing =>
                if Piece_Tree.get_backing (span.piece_value) /= SOURCE_BACKING then
                  raise Program_Error with
                    "Guiyom.Text_Document backward read plan has unknown source backing";
                end if;
                read_source
                  (value.source,
                   span.backing_offset,
                   buffer.all (output_index .. last),
                   result);
                if result /= Success then
                  data := UString.Null_Unbounded_String;
                  next_offset := before;
                  complete := False;
                  free_string (buffer);
                  return;
                end if;

              when Piece_Tree.Edit_Backing =>
                Piece_Tree.read_edit
                  (span.piece_value,
                   span.backing_offset,
                   buffer.all (output_index .. last));
            end case;
            if last < buffer.all'Last then
              output_index := last + 1;
            end if;
          end;
        end loop;

        data := UString.To_Unbounded_String (buffer.all);
        free_string (buffer);
      exception
        when Storage_Error =>
          free_string (buffer);
          data := UString.Null_Unbounded_String;
          next_offset := before;
          complete := False;
          result := Resource_Limited;
          return;
        when others =>
          free_string (buffer);
          raise;
      end;
    end;
  end read_before;

  procedure discover_line_starts
    (self              : in out Hold;
     start             : Offset;
     requested_bytes   : Offset;
     anchors           : out Line_Anchor_Array;
     anchor_count      : out Natural;
     next_offset       : out Offset;
     captured_revision : out Revision;
     complete          : out Boolean;
     result            : out Status)
  is
    data          : UString.Unbounded_String;
    read_next     : Offset;
    read_complete : Boolean;
  begin
    anchors := [others => 0];
    anchor_count := 0;
    next_offset := start;
    captured_revision := NO_REVISION;
    complete := False;

    read
      (self,
       start,
       requested_bytes,
       data,
       read_next,
       captured_revision,
       read_complete,
       result);
    if result /= Success then
      return;
    end if;

    declare
      text       : constant String := UString.To_String (data);
      target_end : constant Offset := start + requested_bytes;
    begin
      for index in text'Range loop
        if text (index) = Character'Val (10) then
          anchor_count := anchor_count + 1;
          anchors (anchor_count) :=
            start + Offset (index - text'First + 1);
          if anchor_count = MAX_LINE_ANCHORS then
            next_offset := anchors (anchor_count);
            complete := read_complete and then next_offset = target_end;
            return;
          end if;
        end if;
      end loop;
    exception
      when Storage_Error =>
        anchors := [others => 0];
        anchor_count := 0;
        next_offset := start;
        complete := False;
        result := Resource_Limited;
        return;
    end;

    next_offset := read_next;
    complete := read_complete;
  end discover_line_starts;

  procedure discover_previous_line_starts
    (self              : in out Hold;
     before            : Offset;
     anchors           : out Line_Anchor_Array;
     anchor_count      : out Natural;
     next_offset       : out Offset;
     captured_revision : out Revision;
     complete          : out Boolean;
     result            : out Status)
  is
    data          : UString.Unbounded_String;
    read_complete : Boolean;
  begin
    anchors := [others => 0];
    anchor_count := 0;
    next_offset := before;
    captured_revision := NO_REVISION;
    complete := False;

    read_before
      (self,
       before,
       before,
       data,
       next_offset,
       captured_revision,
       read_complete,
       result);
    if result /= Success then
      return;
    end if;

    declare
      text : constant String := UString.To_String (data);
    begin
      for index in reverse text'Range loop
        if text (index) = Character'Val (10) then
          anchor_count := anchor_count + 1;
          anchors (anchor_count) :=
            next_offset + Offset (index - text'First + 1);
          if anchor_count = MAX_LINE_ANCHORS then
            -- The LF that produced this final anchor has already been
            -- inspected. Continue strictly before it so the next opportunity
            -- neither skips nor republishes an anchor.
            next_offset := anchors (anchor_count) - 1;
            complete := False;
            return;
          end if;
        end if;
      end loop;
    exception
      when Storage_Error =>
        anchors := [others => 0];
        anchor_count := 0;
        next_offset := before;
        complete := False;
        result := Resource_Limited;
        return;
    end;

    if read_complete then
      if next_offset /= 0 then
        raise Program_Error with
          "Guiyom.Text_Document backward discovery complete before byte zero";
      elsif anchor_count = MAX_LINE_ANCHORS then
        raise Program_Error with
          "Guiyom.Text_Document backward discovery exhausted anchor capacity";
      end if;

      anchor_count := anchor_count + 1;
      anchors (anchor_count) := 0;
      complete := True;
    end if;
  end discover_previous_line_starts;

  function is_continuation (value : Natural) return Boolean is
    (value in 16#80# .. 16#BF#);

  function scalar_length
    (text            : String;
     window_start    : Offset;
     scalar_start    : Offset;
     document_extent : Offset;
     valid           : out Boolean)
  return Natural
  is
    function byte_at (position : Offset) return Natural is
      index : constant Positive :=
        text'First + Natural (position - window_start);
    begin
      return Character'Pos (text (index));
    end byte_at;

    first  : Natural;
    second : Natural := 0;
    length : Natural;
  begin
    valid := False;
    if scalar_start >= document_extent or else
       scalar_start < window_start or else
       scalar_start - window_start >= Offset (text'Length)
    then
      return 0;
    end if;

    first := byte_at (scalar_start);
    if first <= 16#7F# then
      length := 1;
    elsif first in 16#C2# .. 16#DF# then
      length := 2;
    elsif first in 16#E0# .. 16#EF# then
      length := 3;
    elsif first in 16#F0# .. 16#F4# then
      length := 4;
    else
      return 0;
    end if;

    if Offset (length) > document_extent - scalar_start or else
       scalar_start + Offset (length) >
         window_start + Offset (text'Length)
    then
      return 0;
    end if;

    if length >= 2 then
      second := byte_at (scalar_start + 1);
      if not is_continuation (second) then
        return 0;
      end if;
    end if;
    for index in 2 .. length - 1 loop
      if not is_continuation
        (byte_at (scalar_start + Offset (index)))
      then
        return 0;
      end if;
    end loop;

    if length = 3 and then
       ((first = 16#E0# and then second < 16#A0#) or else
        (first = 16#ED# and then second > 16#9F#))
    then
      return 0;
    elsif length = 4 and then
          ((first = 16#F0# and then second < 16#90#) or else
           (first = 16#F4# and then second > 16#8F#))
    then
      return 0;
    end if;

    valid := True;
    return length;
  end scalar_length;

  function valid_utf8_text (text : String) return Boolean
  is
    cursor       : Offset := 0;
    text_extent  : constant Offset := Offset (text'Length);
    scalar_bytes : Natural;
    valid        : Boolean;
  begin
    while cursor < text_extent loop
      scalar_bytes := scalar_length
        (text, 0, cursor, text_extent, valid);
      if not valid or else scalar_bytes = 0 then
        return False;
      end if;
      cursor := cursor + Offset (scalar_bytes);
    end loop;
    return True;
  end valid_utf8_text;

  function local_scalar_boundary
    (text     : String;
     position : Offset)
  return Boolean
  is
    text_extent : constant Offset := Offset (text'Length);
    index       : Positive;
  begin
    if position > text_extent then
      return False;
    elsif position = 0 or else position = text_extent then
      return True;
    end if;

    index := text'First + Natural (position);
    return not is_continuation (Character'Pos (text (index)));
  end local_scalar_boundary;

  procedure validate_scalar_boundary
    (self              : in out Hold;
     position          : Offset;
     is_boundary       : out Boolean;
     captured_revision : out Revision;
     result            : out Status)
  is
    document_extent : Offset;
    window_start    : Offset;
    window_end      : Offset;
    data            : UString.Unbounded_String;
    next_offset     : Offset;
    complete        : Boolean;
  begin
    is_boundary := False;
    captured_revision := NO_REVISION;
    result := Success;

    if self.state.control = null then
      result := Closed;
      return;
    end if;

    document_extent := extent (self);
    if position > document_extent then
      result := Invalid_Range;
      return;
    end if;

    window_start := (if position > 4 then position - 4 else 0);
    window_end :=
      (if document_extent - position < 4 then document_extent
       else position + 4);

    read
      (self,
       window_start,
       window_end - window_start,
       data,
       next_offset,
       captured_revision,
       complete,
       result);
    if result /= Success then
      return;
    elsif not complete or else next_offset /= window_end then
      raise Program_Error with
        "Guiyom.Text_Document UTF-8 boundary read did not complete";
    end if;

    declare
      text : constant String := UString.To_String (data);

      function byte_at (global : Offset) return Natural is
        index : constant Positive :=
          text'First + Natural (global - window_start);
      begin
        return Character'Pos (text (index));
      end byte_at;

      procedure find_previous_start
        (before : Offset;
         start  : out Offset;
         valid  : out Boolean)
      is
        cursor : Offset := before - 1;
        count  : Natural := 0;
      begin
        valid := True;
        while is_continuation (byte_at (cursor)) loop
          count := count + 1;
          if count > 3 or else cursor = 0 then
            valid := False;
            return;
          end if;
          cursor := cursor - 1;
        end loop;
        start := cursor;
      end find_previous_start;

      scalar_start : Offset := position;
      scalar_bytes : Natural;
      valid        : Boolean;
    begin
      if position < document_extent and then
         is_continuation (byte_at (position))
      then
        scalar_start := position;
        declare
          count : Natural := 0;
        begin
          while is_continuation (byte_at (scalar_start)) loop
            count := count + 1;
            if count > 3 or else scalar_start = 0 then
              result := Invalid_UTF8;
              return;
            end if;
            scalar_start := scalar_start - 1;
          end loop;
        end;

        scalar_bytes := scalar_length
          (text, window_start, scalar_start, document_extent, valid);
        if not valid or else
           position >= scalar_start + Offset (scalar_bytes)
        then
          result := Invalid_UTF8;
          return;
        end if;
        is_boundary := False;
        return;
      end if;

      if position > 0 then
        find_previous_start (position, scalar_start, valid);
        if not valid then
          result := Invalid_UTF8;
          return;
        end if;
        scalar_bytes := scalar_length
          (text, window_start, scalar_start, document_extent, valid);
        if not valid or else
           scalar_start + Offset (scalar_bytes) /= position
        then
          result := Invalid_UTF8;
          return;
        end if;
      end if;

      if position < document_extent then
        scalar_bytes := scalar_length
          (text, window_start, position, document_extent, valid);
        if not valid or else scalar_bytes = 0 then
          result := Invalid_UTF8;
          return;
        end if;
      end if;

      is_boundary := True;
    end;
  exception
    when Storage_Error =>
      is_boundary := False;
      result := Resource_Limited;
  end validate_scalar_boundary;

  procedure validate_candidate_boundary
    (mapping           : Piece_Tree.Context;
     original          : in out Hold;
     edits             : Edit_Array;
     position          : Offset;
     expected_revision : Revision;
     result            : out Status)
  is
    mapping_extent : constant Offset := Piece_Tree.extent (mapping);
    lookup_position : Offset;
    piece_start     : Offset;
    piece_value     : Piece_Tree.Piece;
    local_offset    : Offset;
    found           : Boolean;
    boundary        : Boolean;
    observed        : Revision;
  begin
    if position > mapping_extent then
      result := Invalid_Range;
      return;
    elsif mapping_extent = 0 then
      result := Success;
      return;
    end if;

    lookup_position :=
      (if position = mapping_extent then position - 1 else position);
    Piece_Tree.lookup
      (mapping, lookup_position, found, piece_start, piece_value);
    if not found then
      raise Program_Error with
        "Guiyom.Text_Document staging boundary lookup failed";
    end if;

    local_offset :=
      (if position = mapping_extent
       then Piece_Tree.get_length (piece_value)
       else position - piece_start);

    case Piece_Tree.get_kind (piece_value) is
      when Piece_Tree.Source_Backing =>
        validate_scalar_boundary
          (original,
           Piece_Tree.get_backing_offset (piece_value) + local_offset,
           boundary,
           observed,
           result);
        if result = Success and then observed /= expected_revision then
          result := Stale_Revision;
        elsif result = Success and then not boundary then
          result := Invalid_Range;
        end if;

      when Piece_Tree.Edit_Backing =>
        declare
          backing : constant Piece_Tree.Backing_Id :=
            Piece_Tree.get_backing (piece_value);
          ordinal : Natural;
        begin
          if backing <= SOURCE_BACKING or else
             backing > SOURCE_BACKING + Piece_Tree.Backing_Id (edits'Length)
          then
            raise Program_Error with
              "Guiyom.Text_Document staging edit backing is invalid";
          end if;
          ordinal := Natural (backing - SOURCE_BACKING);
          declare
            edit_index : constant Positive := edits'First + ordinal - 1;
            text       : constant String :=
              UString.To_String (edits (edit_index).replacement);
          begin
            if local_scalar_boundary
              (text,
               Piece_Tree.get_backing_offset (piece_value) + local_offset)
            then
              result := Success;
            else
              result := Invalid_Range;
            end if;
          end;
        end;
    end case;
  exception
    when Storage_Error =>
      result := Resource_Limited;
  end validate_candidate_boundary;

  procedure prepare_edits
    (self                : in out Hold;
     expected_revision   : Revision;
     edits               : Edit_Array;
     required_boundaries : Boundary_Array;
     prepared            : in out Prepared_Edits;
     result              : out Status)
  is
    value            : constant Control_Access := self.state.control;
    total_text_bytes : Offset := 0;
    edit_block_count : Natural := 0;
    backing_cursor   : Piece_Tree.Backing_Id;
    locked           : Boolean := False;
  begin
    result := Success;
    if prepared.ready then
      raise Program_Error with
        "Guiyom.Text_Document prepared edit target is already active";
    elsif value = null then
      result := Closed;
      return;
    elsif expected_revision = NO_REVISION then
      result := Stale_Revision;
      return;
    elsif edits'Length > MAX_TRANSACTION_EDITS then
      result := Limit_Exceeded;
      return;
    end if;

    value.lifetime.lock;
    locked := True;
    if value.revision_value /= expected_revision then
      value.lifetime.unlock;
      locked := False;
      result := Stale_Revision;
      return;
    end if;
    prepared.original_extent := Piece_Tree.extent (value.pieces);
    prepared.initial_backing := value.next_edit_backing;
    value.lifetime.unlock;
    locked := False;

    for item of edits loop
      declare
        bytes : constant Natural := UString.Length (item.replacement);
      begin
        if item.start_offset > item.end_offset then
          result := Invalid_Range;
          return;
        elsif Offset (bytes) > MAX_TRANSACTION_TEXT_BYTES - total_text_bytes then
          result := Limit_Exceeded;
          return;
        end if;

        if bytes /= 0 then
          declare
            text : constant String := UString.To_String (item.replacement);
          begin
            if not valid_utf8_text (text) then
              result := Invalid_UTF8;
              return;
            end if;
          end;
        end if;
        total_text_bytes := total_text_bytes + Offset (bytes);
      end;
    end loop;

    -- Model the complete ordered result using only bounded metadata. Source
    -- pieces refer to the captured logical document; staged edit pieces refer
    -- to the corresponding bounded replacement payload.
    declare
      mapping : Piece_Tree.Context;
      ordinal : Natural := 0;
    begin
      if prepared.original_extent /= 0 then
        Piece_Tree.initialize
          (mapping,
           Piece_Tree.make_piece
             (Piece_Tree.Source_Backing,
              SOURCE_BACKING,
              0,
              prepared.original_extent));
      end if;

      for item of edits loop
        ordinal := ordinal + 1;
        declare
          candidate_extent   : constant Offset := Piece_Tree.extent (mapping);
          replacement_length : constant Offset :=
            Offset (UString.Length (item.replacement));
          removed_length : Offset;
          staged_piece   : Piece_Tree.Piece := Piece_Tree.NO_PIECE;
        begin
          if item.end_offset > candidate_extent then
            result := Invalid_Range;
            return;
          end if;

          validate_candidate_boundary
            (mapping, self, edits, item.start_offset,
             expected_revision, result);
          if result /= Success then
            return;
          end if;
          if item.end_offset /= item.start_offset then
            validate_candidate_boundary
              (mapping, self, edits, item.end_offset,
               expected_revision, result);
            if result /= Success then
              return;
            end if;
          end if;

          removed_length := item.end_offset - item.start_offset;
          if replacement_length /= 0 then
            edit_block_count := edit_block_count + 1;
            staged_piece := Piece_Tree.make_piece
              (Piece_Tree.Edit_Backing,
               SOURCE_BACKING + Piece_Tree.Backing_Id (ordinal),
               0,
               replacement_length);
          end if;

          begin
            Piece_Tree.replace
              (mapping, item.start_offset, removed_length, staged_piece);
          exception
            when Storage_Error =>
              result := Resource_Limited;
              return;
            when Constraint_Error =>
              result := Limit_Exceeded;
              return;
          end;
        end;
      end loop;

      for boundary of required_boundaries loop
        validate_candidate_boundary
          (mapping, self, edits, boundary, expected_revision, result);
        if result /= Success then
          return;
        end if;
      end loop;
    exception
      when Storage_Error =>
        result := Resource_Limited;
        return;
    end;

    if edits'Length /= 0 and then expected_revision = Revision'Last then
      -- A batch containing only semantic no-ops is still handled below without
      -- consuming a revision. Active mutation count is determined while the
      -- concrete operation list is built.
      null;
    end if;

    if edit_block_count /= 0 and then
       Piece_Tree.Backing_Id (edit_block_count) >
         Piece_Tree.Backing_Id'Last - prepared.initial_backing
    then
      result := Limit_Exceeded;
      return;
    end if;

    prepared.operation_count := 0;
    backing_cursor := prepared.initial_backing;

    begin
      for item of edits loop
        declare
          replacement_length : constant Offset :=
            Offset (UString.Length (item.replacement));
          removed_length : constant Offset :=
            item.end_offset - item.start_offset;
          new_piece : Piece_Tree.Piece := Piece_Tree.NO_PIECE;
        begin
          if removed_length /= 0 or else replacement_length /= 0 then
            if prepared.operation_count = MAX_TRANSACTION_EDITS then
              raise Program_Error with
                "Guiyom.Text_Document prepared operation count overflow";
            end if;

            if replacement_length /= 0 then
              declare
                text : constant String := UString.To_String (item.replacement);
              begin
                new_piece := Piece_Tree.make_edit_piece
                  (backing_cursor, text);
              end;
              backing_cursor := backing_cursor + 1;
            end if;

            prepared.operation_count := prepared.operation_count + 1;
            prepared.operations (prepared.operation_count) :=
              Piece_Tree.make_replacement
                (item.start_offset, removed_length, new_piece);
          end if;
        end;
      end loop;
    exception
      when Storage_Error =>
        result := Resource_Limited;
        return;
    end;

    if prepared.operation_count /= 0 and then
       expected_revision = Revision'Last
    then
      result := Limit_Exceeded;
      return;
    end if;

    prepared.expected_revision := expected_revision;
    prepared.final_backing := backing_cursor;

    if prepared.operation_count /= 0 then
      begin
        Piece_Tree.prepare_replace_many
          (prepared.operations (1 .. prepared.operation_count),
           prepared.reservation);
      exception
        when Piece_Tree.Batch_Allocation_Failed | Storage_Error =>
          result := Resource_Limited;
          return;
      end;
    end if;

    -- One final observation closes source-I/O races in boundary validation.
    if current_revision (self) /= expected_revision then
      result := Stale_Revision;
      return;
    end if;

    prepared.ready := True;
    result := Success;
  exception
    when Storage_Error =>
      if locked then
        value.lifetime.unlock;
      end if;
      result := Resource_Limited;
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end prepare_edits;

  procedure commit_prepared_edits_locked
    (value    : not null Control_Access;
     prepared : in out Prepared_Edits;
     result   : out Status) is
  begin
    if value.revision_value /= prepared.expected_revision or else
       value.next_edit_backing /= prepared.initial_backing
    then
      prepared.ready := False;
      result := Stale_Revision;
      return;
    elsif Piece_Tree.extent (value.pieces) /= prepared.original_extent then
      raise Program_Error with
        "Guiyom.Text_Document extent changed without revision advance";
    end if;

    if prepared.operation_count /= 0 then
      Piece_Tree.commit_replace_many
        (value.pieces,
         prepared.operations (1 .. prepared.operation_count),
         prepared.reservation);
      value.next_edit_backing := prepared.final_backing;
      value.revision_value := value.revision_value + 1;
      value.dirty := True;
    end if;

    prepared.ready := False;
    result := Success;
  end commit_prepared_edits_locked;

  procedure commit_prepared_edits
    (self     : in out Hold;
     prepared : in out Prepared_Edits;
     result   : out Status)
  is
    value  : constant Control_Access := self.state.control;
    locked : Boolean := False;
  begin
    if value = null then
      result := Closed;
      return;
    elsif not prepared.ready then
      result := Invalid_State;
      return;
    end if;

    value.lifetime.lock;
    locked := True;
    commit_prepared_edits_locked (value, prepared, result);
    value.lifetime.unlock;
    locked := False;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end commit_prepared_edits;

  procedure try_commit_prepared_edits
    (self      : in out Hold;
     prepared  : in out Prepared_Edits;
     available : out Boolean;
     result    : out Status)
  is
    value  : constant Control_Access := self.state.control;
    locked : Boolean := False;
  begin
    available := False;
    result := Success;
    if value = null then
      available := True;
      result := Closed;
      return;
    elsif not prepared.ready then
      available := True;
      result := Invalid_State;
      return;
    end if;

    value.lifetime.try_lock (locked);
    if not locked then
      return;
    end if;

    available := True;
    commit_prepared_edits_locked (value, prepared, result);
    value.lifetime.unlock;
    locked := False;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end try_commit_prepared_edits;

  procedure apply_edits
    (self              : in out Hold;
     expected_revision : Revision;
     edits             : Edit_Array;
     result            : out Status)
  is
    no_boundaries : constant Boundary_Array (1 .. 0) := [others => 0];
    prepared      : Prepared_Edits;
  begin
    prepare_edits
      (self, expected_revision, edits, no_boundaries, prepared, result);
    if result = Success then
      commit_prepared_edits (self, prepared, result);
    end if;
  end apply_edits;

  procedure apply_edits
    (self              : in out Context;
     expected_revision : Revision;
     edits             : Edit_Array;
     result            : out Status)
  is
    retained : Hold;
  begin
    if self.control = null then
      result := Closed;
      return;
    elsif expected_revision = NO_REVISION then
      result := Stale_Revision;
      return;
    elsif edits'Length > MAX_TRANSACTION_EDITS then
      result := Limit_Exceeded;
      return;
    end if;

    acquire_hold (self, retained, result);
    if result /= Success then
      return;
    end if;

    apply_edits (retained, expected_revision, edits, result);
  end apply_edits;

  procedure replace_range
    (self              : in out Context;
     expected_revision : Revision;
     start_offset      : Offset;
     end_offset        : Offset;
     replacement       : String;
     result            : out Status)
  is
    items : Edit_Array (1 .. 1);
  begin
    if Offset (replacement'Length) > MAX_TRANSACTION_TEXT_BYTES then
      result := Limit_Exceeded;
      return;
    end if;

    begin
      items (1).start_offset := start_offset;
      items (1).end_offset := end_offset;
      items (1).replacement := UString.To_Unbounded_String (replacement);
    exception
      when Storage_Error =>
        result := Resource_Limited;
        return;
    end;
    apply_edits (self, expected_revision, items, result);
  end replace_range;

  procedure replace_range
    (self              : in out Hold;
     expected_revision : Revision;
     start_offset      : Offset;
     end_offset        : Offset;
     replacement       : String;
     result            : out Status)
  is
    items : Edit_Array (1 .. 1);
  begin
    if Offset (replacement'Length) > MAX_TRANSACTION_TEXT_BYTES then
      result := Limit_Exceeded;
      return;
    end if;

    begin
      items (1).start_offset := start_offset;
      items (1).end_offset := end_offset;
      items (1).replacement := UString.To_Unbounded_String (replacement);
    exception
      when Storage_Error =>
        result := Resource_Limited;
        return;
    end;
    apply_edits (self, expected_revision, items, result);
  end replace_range;

end Guiyom.Text_Document;
