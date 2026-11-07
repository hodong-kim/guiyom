-- ============================================================================
-- guiyom-file_dialog_filesystem.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Unicode.UTF8;
with Interfaces;
with Interfaces.C;

package body Guiyom.File_Dialog_Filesystem is

  package State renames Guiyom.File_Dialog_State;
  package UString renames Ada.Strings.Unbounded;

  use type Clair.Status.Code;
  use type Interfaces.C.int;
  use type Interfaces.C.size_t;
  use type State.Native_Path_Kind;
  use type System.Address;

  NATIVE_SUCCESS           : constant Interfaces.C.int := 0;
  NATIVE_INVALID_PATH_KIND : constant Interfaces.C.int := 1;
  NATIVE_NOT_FOUND         : constant Interfaces.C.int := 2;
  NATIVE_NOT_DIRECTORY     : constant Interfaces.C.int := 3;
  NATIVE_ACCESS_DENIED     : constant Interfaces.C.int := 4;
  NATIVE_RESOURCE_LIMITED  : constant Interfaces.C.int := 5;
  NATIVE_IO_FAILURE        : constant Interfaces.C.int := 6;
  NATIVE_INVALID_PATH      : constant Interfaces.C.int := 7;

  NATIVE_FILE      : constant Interfaces.C.int := 1;
  NATIVE_DIRECTORY : constant Interfaces.C.int := 2;

  function native_open
    (path_kind : Interfaces.C.int;
     path_data : System.Address;
     path_units : Interfaces.C.size_t;
     status    : access Interfaces.C.int) return System.Address
  with Import, Convention => C,
       External_Name => "guiyom_file_dialog_directory_open";

  function native_next
    (handle      : System.Address;
     name_data   : access System.Address;
     name_units  : access Interfaces.C.size_t;
     entry_kind  : access Interfaces.C.int;
     status      : access Interfaces.C.int) return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_file_dialog_directory_next";

  procedure native_close (handle : System.Address)
  with Import, Convention => C,
       External_Name => "guiyom_file_dialog_directory_close";

  function native_query
    (path_kind  : Interfaces.C.int;
     path_data  : System.Address;
     path_units : Interfaces.C.size_t;
     entry_kind : access Interfaces.C.int;
     status     : access Interfaces.C.int) return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_file_dialog_path_query";

  function copy_memory
    (target : System.Address;
     source : System.Address;
     bytes  : Interfaces.C.size_t) return System.Address
  with Import, Convention => C, External_Name => "memcpy";

  type U16_Array is array (Positive range <>) of Interfaces.Unsigned_16
  with Convention => C;

  function mapped_status (value : Interfaces.C.int) return Status is
  begin
    case value is
      when NATIVE_SUCCESS           => return Success;
      when NATIVE_INVALID_PATH_KIND => return Invalid_Path_Kind;
      when NATIVE_NOT_FOUND         => return Not_Found;
      when NATIVE_NOT_DIRECTORY     => return Not_Directory;
      when NATIVE_ACCESS_DENIED     => return Access_Denied;
      when NATIVE_RESOURCE_LIMITED  => return Resource_Limited;
      when NATIVE_IO_FAILURE        => return Io_Failure;
      when NATIVE_INVALID_PATH      => return Invalid_Path;
      when others                   => return Io_Failure;
    end case;
  end mapped_status;

  function hex_digit (value : Natural) return Character is
  begin
    if value < 10 then
      return Character'Val (Character'Pos ('0') + value);
    end if;
    return Character'Val (Character'Pos ('A') + value - 10);
  end hex_digit;

  procedure append_hex_byte
    (output : in out UString.Unbounded_String;
     value  : Natural) is
  begin
    UString.Append (output, '\');
    UString.Append (output, 'x');
    UString.Append (output, hex_digit (value / 16));
    UString.Append (output, hex_digit (value mod 16));
  end append_hex_byte;

  procedure append_hex_unit
    (output : in out UString.Unbounded_String;
     value  : Natural) is
  begin
    UString.Append (output, '\');
    UString.Append (output, 'u');
    UString.Append (output, hex_digit ((value / 16#1000#) mod 16));
    UString.Append (output, hex_digit ((value / 16#100#) mod 16));
    UString.Append (output, hex_digit ((value / 16#10#) mod 16));
    UString.Append (output, hex_digit (value mod 16));
  end append_hex_unit;

  procedure append_utf8_scalar
    (output : in out UString.Unbounded_String;
     value  : Natural) is
  begin
    if value <= 16#7F# then
      UString.Append (output, Character'Val (value));
    elsif value <= 16#7FF# then
      UString.Append (output, Character'Val (16#C0# + value / 64));
      UString.Append (output, Character'Val (16#80# + value mod 64));
    elsif value <= 16#FFFF# then
      UString.Append (output, Character'Val (16#E0# + value / 4096));
      UString.Append
        (output, Character'Val (16#80# + (value / 64) mod 64));
      UString.Append (output, Character'Val (16#80# + value mod 64));
    else
      UString.Append (output, Character'Val (16#F0# + value / 16#40000#));
      UString.Append
        (output, Character'Val (16#80# + (value / 4096) mod 64));
      UString.Append
        (output, Character'Val (16#80# + (value / 64) mod 64));
      UString.Append (output, Character'Val (16#80# + value mod 64));
    end if;
  end append_utf8_scalar;

  function posix_display_name (name : String) return String is
    has_control : Boolean := False;
  begin
    for value of name loop
      if Character'Pos (value) < 16#20# or else
         Character'Pos (value) = 16#7F#
      then
        has_control := True;
        exit;
      end if;
    end loop;

    if not has_control and then
       Clair.Unicode.UTF8.validate (name) = Clair.Status.OK
    then
      return name;
    end if;

    declare
      output : UString.Unbounded_String;
    begin
      for value of name loop
        declare
          byte : constant Natural := Character'Pos (value);
        begin
          if byte in 16#20# .. 16#7E# then
            UString.Append (output, value);
          else
            append_hex_byte (output, byte);
          end if;
        end;
      end loop;
      return UString.To_String (output);
    end;
  end posix_display_name;

  function windows_display_name (name : Wide_String) return String is
    output : UString.Unbounded_String;
    index  : Positive := name'First;
  begin
    while index <= name'Last loop
      declare
        first : constant Natural := Wide_Character'Pos (name (index));
      begin
        if first in 16#D800# .. 16#DBFF# then
          if index < name'Last then
            declare
              second : constant Natural :=
                Wide_Character'Pos (name (index + 1));
            begin
              if second in 16#DC00# .. 16#DFFF# then
                append_utf8_scalar
                  (output,
                   16#10000# +
                     (first - 16#D800#) * 16#400# +
                     (second - 16#DC00#));
                index := index + 2;
              else
                append_hex_unit (output, first);
                index := index + 1;
              end if;
            end;
          else
            append_hex_unit (output, first);
            index := index + 1;
          end if;
        elsif first in 16#DC00# .. 16#DFFF# or else
              first < 16#20# or else first = 16#7F#
        then
          append_hex_unit (output, first);
          index := index + 1;
        else
          append_utf8_scalar (output, first);
          index := index + 1;
        end if;
      end;
    end loop;
    return UString.To_String (output);
  end windows_display_name;

  function posix_child_path
    (directory : State.Native_Path;
     name      : String;
     result    : out State.Native_Path) return Boolean
  is
    parent : constant String := State.posix_bytes_of (directory);
    add_separator : constant Boolean := parent (parent'Last) /= '/';
    separator_bytes : constant Natural := (if add_separator then 1 else 0);
  begin
    result := directory;
    if parent'Length > State.MAX_ENTRY_BYTES - separator_bytes or else
       name'Length > State.MAX_ENTRY_BYTES - parent'Length - separator_bytes
    then
      return False;
    end if;

    result := State.make_posix_path
      (parent & (if add_separator then "/" else "") & name);
    return True;
  end posix_child_path;

  function windows_child_path
    (directory : State.Native_Path;
     name      : Wide_String;
     result    : out State.Native_Path) return Boolean
  is
    parent : constant Wide_String := State.windows_units_of (directory);
    add_separator : constant Boolean :=
      parent (parent'Last) /= Wide_Character'Val (16#005C#) and then
      parent (parent'Last) /= Wide_Character'Val (16#002F#);
    separator_units : constant Natural := (if add_separator then 1 else 0);
    max_units : constant Natural := State.MAX_ENTRY_BYTES / 2;
  begin
    result := directory;
    if parent'Length > max_units - separator_units or else
       name'Length > max_units - parent'Length - separator_units
    then
      return False;
    end if;

    declare
      joined : Wide_String
        (1 .. parent'Length + separator_units + name'Length);
      cursor : Positive := joined'First;
    begin
      for value of parent loop
        joined (cursor) := value;
        cursor := cursor + 1;
      end loop;
      if add_separator then
        joined (cursor) := Wide_Character'Val (16#005C#);
        cursor := cursor + 1;
      end if;
      for value of name loop
        joined (cursor) := value;
        if cursor < joined'Last then
          cursor := cursor + 1;
        end if;
      end loop;
      result := State.make_windows_path (joined);
    end;
    return True;
  end windows_child_path;

  function is_windows_separator (value : Wide_Character) return Boolean is
  begin
    return value = Wide_Character'Val (16#005C#) or else
           value = Wide_Character'Val (16#002F#);
  end is_windows_separator;

  function windows_root_length (path : Wide_String) return Natural is
    function is_ascii_letter (value : Wide_Character) return Boolean is
      code : constant Natural := Wide_Character'Pos (value);
    begin
      return code in Character'Pos ('A') .. Character'Pos ('Z') or else
             code in Character'Pos ('a') .. Character'Pos ('z');
    end is_ascii_letter;

    function unc_root_length (start_index : Positive) return Natural is
      cursor          : Natural := start_index;
      component_start : Natural;
    begin
      component_start := cursor;
      while cursor <= path'Last and then
            not is_windows_separator (path (cursor))
      loop
        cursor := cursor + 1;
      end loop;
      if cursor = component_start or else cursor > path'Last then
        return 0;
      end if;

      while cursor <= path'Last and then
            is_windows_separator (path (cursor))
      loop
        cursor := cursor + 1;
      end loop;

      component_start := cursor;
      while cursor <= path'Last and then
            not is_windows_separator (path (cursor))
      loop
        cursor := cursor + 1;
      end loop;
      if cursor = component_start then
        return 0;
      elsif cursor <= path'Last then
        return cursor - path'First + 1;
      else
        return path'Length;
      end if;
    end unc_root_length;

    first : constant Positive := path'First;
  begin
    if path'Length >= 3 and then
       is_ascii_letter (path (first)) and then
       path (first + 1) = Wide_Character'Val (16#003A#) and then
       is_windows_separator (path (first + 2))
    then
      return 3;
    end if;

    if path'Length < 2 or else
       not is_windows_separator (path (first)) or else
       not is_windows_separator (path (first + 1))
    then
      return 0;
    end if;

    if path'Length >= 4 and then
       path (first + 2) = Wide_Character'Val (16#003F#) and then
       is_windows_separator (path (first + 3))
    then
      if path'Length >= 8 and then
         (path (first + 4) = 'U' or else path (first + 4) = 'u') and then
         (path (first + 5) = 'N' or else path (first + 5) = 'n') and then
         (path (first + 6) = 'C' or else path (first + 6) = 'c') and then
         is_windows_separator (path (first + 7))
      then
        if path'Length = 8 then
          return 0;
        end if;
        return unc_root_length (first + 8);
      elsif path'Length >= 7 and then
            is_ascii_letter (path (first + 4)) and then
            path (first + 5) = Wide_Character'Val (16#003A#) and then
            is_windows_separator (path (first + 6))
      then
        return 7;
      else
        declare
          cursor : Natural := first + 4;
        begin
          while cursor <= path'Last and then
                not is_windows_separator (path (cursor))
          loop
            cursor := cursor + 1;
          end loop;
          if cursor = first + 4 or else cursor > path'Last then
            return 0;
          end if;
          return cursor - first + 1;
        end;
      end if;
    end if;

    if path'Length = 2 then
      return 0;
    end if;
    return unc_root_length (first + 2);
  end windows_root_length;

  function is_windows_absolute (path : Wide_String) return Boolean is
  begin
    return windows_root_length (path) /= 0;
  end is_windows_absolute;

  function native_kind (value : Interfaces.C.int) return State.Entry_Kind;

  function display_text (path : State.Native_Path) return String is
  begin
    case State.kind_of (path) is
      when State.Posix_Bytes =>
        return posix_display_name (State.posix_bytes_of (path));
      when State.Windows_UTF16 =>
        return windows_display_name (State.windows_units_of (path));
    end case;
  end display_text;

  procedure query_kind
    (path   : State.Native_Path;
     kind   : out State.Entry_Kind;
     result : out Status)
  is
    native_entry  : aliased Interfaces.C.int := 0;
    native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
    call_result   : Interfaces.C.int := 0;
  begin
    kind := State.Other_Entry;

    if State.is_empty (path) then
      result := Invalid_Path;
      return;
    end if;

    case State.kind_of (path) is
      when State.Posix_Bytes =>
        declare
          value : constant String := State.posix_bytes_of (path);
        begin
          if value (value'First) /= '/' then
            result := Invalid_Path;
            return;
          end if;
          call_result := native_query
            (0,
             value (value'First)'Address,
             Interfaces.C.size_t (value'Length),
             native_entry'access,
             native_status'access);
        end;

      when State.Windows_UTF16 =>
        declare
          value : constant Wide_String := State.windows_units_of (path);
          units : U16_Array (1 .. value'Length);
        begin
          if not is_windows_absolute (value) then
            result := Invalid_Path;
            return;
          end if;
          for index in value'Range loop
            units (index - value'First + 1) :=
              Interfaces.Unsigned_16 (Wide_Character'Pos (value (index)));
          end loop;
          call_result := native_query
            (1,
             units (units'First)'Address,
             Interfaces.C.size_t (units'Length),
             native_entry'access,
             native_status'access);
        end;
    end case;

    result := mapped_status (native_status);
    if result = Success then
      if call_result /= 1 then
        result := Io_Failure;
      else
        kind := native_kind (native_entry);
      end if;
    end if;
  end query_kind;

  procedure parent_path
    (path      : State.Native_Path;
     available : out Boolean;
     parent    : out State.Native_Path;
     result    : out Status)
  is
  begin
    available := False;
    parent    := path;
    result    := Success;

    if State.is_empty (path) then
      result := Invalid_Path;
      return;
    end if;

    case State.kind_of (path) is
      when State.Posix_Bytes =>
        declare
          value       : constant String := State.posix_bytes_of (path);
          root_length : Natural := 1;
          ending      : Natural := value'Last;
          separator   : Natural;
          parent_last : Natural;
        begin
          if value (value'First) /= '/' then
            result := Invalid_Path;
            return;
          end if;
          if value'Length >= 2 and then value (value'First + 1) = '/' and then
             (value'Length = 2 or else value (value'First + 2) /= '/')
          then
            root_length := 2;
          end if;

          while ending - value'First + 1 > root_length and then
                value (ending) = '/'
          loop
            ending := ending - 1;
          end loop;
          if ending - value'First + 1 <= root_length then
            return;
          end if;

          separator := ending;
          while separator - value'First + 1 > root_length and then
                value (separator) /= '/'
          loop
            separator := separator - 1;
          end loop;

          if separator - value'First + 1 <= root_length then
            parent_last := value'First + root_length - 1;
          else
            parent_last := separator - 1;
            while parent_last - value'First + 1 > root_length and then
                  value (parent_last) = '/'
            loop
              parent_last := parent_last - 1;
            end loop;
            if parent_last - value'First + 1 < root_length then
              parent_last := value'First + root_length - 1;
            end if;
          end if;

          parent := State.make_posix_path
            (value (value'First .. parent_last));
          available := True;
        end;

      when State.Windows_UTF16 =>
        declare
          value       : constant Wide_String := State.windows_units_of (path);
          root_length : constant Natural := windows_root_length (value);
          ending      : Natural := value'Last;
          separator   : Natural;
          parent_last : Natural;
        begin
          if root_length = 0 then
            result := Invalid_Path;
            return;
          end if;

          while ending - value'First + 1 > root_length and then
                is_windows_separator (value (ending))
          loop
            ending := ending - 1;
          end loop;
          if ending - value'First + 1 <= root_length then
            return;
          end if;

          separator := ending;
          while separator - value'First + 1 > root_length and then
                not is_windows_separator (value (separator))
          loop
            separator := separator - 1;
          end loop;

          if separator - value'First + 1 <= root_length then
            parent_last := value'First + root_length - 1;
          else
            parent_last := separator - 1;
            while parent_last - value'First + 1 > root_length and then
                  is_windows_separator (value (parent_last))
            loop
              parent_last := parent_last - 1;
            end loop;
            if parent_last - value'First + 1 < root_length then
              parent_last := value'First + root_length - 1;
            end if;
          end if;

          parent := State.make_windows_path
            (value (value'First .. parent_last));
          available := True;
        end;
    end case;
  end parent_path;

  function native_kind (value : Interfaces.C.int) return State.Entry_Kind is
  begin
    if value = NATIVE_FILE then
      return State.File_Entry;
    elsif value = NATIVE_DIRECTORY then
      return State.Directory_Entry;
    end if;
    return State.Other_Entry;
  end native_kind;

  procedure close (self : in out Cursor) is
  begin
    if self.native_handle /= System.NULL_ADDRESS then
      native_close (self.native_handle);
    end if;
    self.native_handle := System.NULL_ADDRESS;
    self.state         := Closed;
    self.pending_valid := False;
    self.pending_label := UString.Null_Unbounded_String;
  end close;

  function is_open (self : Cursor) return Boolean is
  begin
    return self.state = Opened;
  end is_open;

  procedure open
    (self      : in out Cursor;
     directory : State.Native_Path;
     result    : out Status)
  is
    native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
    handle        : System.Address := System.NULL_ADDRESS;
  begin
    if self.state /= Closed or else
       self.native_handle /= System.NULL_ADDRESS
    then
      raise Program_Error with
        "Guiyom.File_Dialog_Filesystem: cursor is already open";
    elsif State.is_empty (directory) then
      result := Invalid_Path;
      return;
    end if;

    case State.kind_of (directory) is
      when State.Posix_Bytes =>
        declare
          path : constant String := State.posix_bytes_of (directory);
        begin
          if path (path'First) /= '/' then
            result := Invalid_Path;
            return;
          end if;
          handle := native_open
            (0,
             path (path'First)'Address,
             Interfaces.C.size_t (path'Length),
             native_status'access);
        end;

      when State.Windows_UTF16 =>
        declare
          path : constant Wide_String := State.windows_units_of (directory);
          units : U16_Array (1 .. path'Length);
        begin
          if not is_windows_absolute (path) then
            result := Invalid_Path;
            return;
          end if;
          for index in path'Range loop
            units (index - path'First + 1) :=
              Interfaces.Unsigned_16 (Wide_Character'Pos (path (index)));
          end loop;
          handle := native_open
            (1,
             units (units'First)'Address,
             Interfaces.C.size_t (units'Length),
             native_status'access);
        end;
    end case;

    result := mapped_status (native_status);
    if result = Success then
      if handle = System.NULL_ADDRESS then
        result := Io_Failure;
        return;
      end if;
      self.native_handle := handle;
      self.directory     := directory;
      self.pending_valid := False;
      self.pending_label := UString.Null_Unbounded_String;
      self.state         := Opened;
    elsif handle /= System.NULL_ADDRESS then
      native_close (handle);
    end if;
  end open;

  procedure read_one
    (self      : in out Cursor;
     available : out Boolean;
     complete  : out Boolean;
     path      : out State.Native_Path;
     label     : out UString.Unbounded_String;
     kind      : out State.Entry_Kind;
     result    : out Status)
  is
    name_data     : aliased System.Address := System.NULL_ADDRESS;
    name_units    : aliased Interfaces.C.size_t := 0;
    native_entry  : aliased Interfaces.C.int := 0;
    native_status : aliased Interfaces.C.int := NATIVE_IO_FAILURE;
    next_result   : Interfaces.C.int;
  begin
    available := False;
    complete  := False;
    path      := self.directory;
    label     := UString.Null_Unbounded_String;
    kind      := State.Other_Entry;
    result    := Success;

    next_result := native_next
      (self.native_handle,
       name_data'access,
       name_units'access,
       native_entry'access,
       native_status'access);

    if next_result = 0 then
      result   := mapped_status (native_status);
      complete := result = Success;
      return;
    elsif next_result /= 1 then
      result := mapped_status (native_status);
      if result = Success then
        result := Io_Failure;
      end if;
      return;
    elsif native_status /= NATIVE_SUCCESS or else
          name_data = System.NULL_ADDRESS or else name_units = 0
    then
      result := mapped_status (native_status);
      if result = Success then
        result := Io_Failure;
      end if;
      return;
    end if;

    kind := native_kind (native_entry);

    case State.kind_of (self.directory) is
      when State.Posix_Bytes =>
        if name_units > Interfaces.C.size_t (State.MAX_ENTRY_BYTES) then
          result := Resource_Limited;
          return;
        end if;
        declare
          name : String (1 .. Natural (name_units));
        begin
          declare
            copied : constant System.Address := copy_memory
              (name (name'First)'Address,
               name_data,
               Interfaces.C.size_t (name'Length));
            pragma Unreferenced (copied);
          begin
            null;
          end;
          if not posix_child_path (self.directory, name, path) then
            result := Resource_Limited;
            return;
          end if;
          label := UString.To_Unbounded_String (posix_display_name (name));
        end;

      when State.Windows_UTF16 =>
        if name_units > Interfaces.C.size_t (State.MAX_ENTRY_BYTES / 2) then
          result := Resource_Limited;
          return;
        end if;
        declare
          units : U16_Array (1 .. Natural (name_units));
          name  : Wide_String (1 .. Natural (name_units));
        begin
          declare
            copied : constant System.Address := copy_memory
              (units (units'First)'Address,
               name_data,
               Interfaces.C.size_t (units'Length * 2));
            pragma Unreferenced (copied);
          begin
            null;
          end;
          for index in units'Range loop
            name (index) := Wide_Character'Val (Natural (units (index)));
          end loop;
          if not windows_child_path (self.directory, name, path) then
            result := Resource_Limited;
            return;
          end if;
          label := UString.To_Unbounded_String (windows_display_name (name));
        end;
    end case;

    if UString.Length (label) = 0 or else
       State.storage_bytes (path) > State.MAX_ENTRY_BYTES or else
       UString.Length (label) >
         State.MAX_ENTRY_BYTES - State.storage_bytes (path)
    then
      result := Resource_Limited;
      return;
    end if;

    available := True;
  end read_one;

  procedure read_batch
    (self     : in out Cursor;
     items    : in out State.Batch;
     complete : out Boolean;
     result   : out Status)
  is
    path      : State.Native_Path;
    label     : UString.Unbounded_String;
    kind      : State.Entry_Kind;
    available : Boolean;
    at_end    : Boolean;
    item_bytes : Natural;
  begin
    State.clear (items);
    complete := False;
    result   := Success;

    if self.state = Exhausted then
      complete := True;
      return;
    elsif self.state /= Opened or else
          self.native_handle = System.NULL_ADDRESS
    then
      raise Program_Error with
        "Guiyom.File_Dialog_Filesystem: read requires an open cursor";
    end if;

    if self.pending_valid then
      State.append
        (items,
         State.make_entry
           (self.pending_path,
            UString.To_String (self.pending_label),
            self.pending_kind));
      self.pending_valid := False;
      self.pending_label := UString.Null_Unbounded_String;
    end if;

    while State.length (items) < State.MAX_BATCH_ENTRIES loop
      read_one
        (self, available, at_end, path, label, kind, result);

      if result /= Success then
        close (self);
        return;
      elsif at_end then
        native_close (self.native_handle);
        self.native_handle := System.NULL_ADDRESS;
        self.state := Exhausted;
        complete := True;
        return;
      elsif not available then
        close (self);
        result := Io_Failure;
        return;
      end if;

      item_bytes := State.storage_bytes (path) + UString.Length (label);
      if item_bytes > State.MAX_ENTRY_BYTES then
        close (self);
        result := Resource_Limited;
        return;
      end if;

      if State.retained_bytes (items) >
           State.MAX_BATCH_BYTES - item_bytes
      then
        self.pending_path  := path;
        self.pending_label := label;
        self.pending_kind  := kind;
        self.pending_valid := True;
        return;
      end if;

      State.append
        (items,
         State.make_entry (path, UString.To_String (label), kind));
    end loop;
  end read_batch;

end Guiyom.File_Dialog_Filesystem;
