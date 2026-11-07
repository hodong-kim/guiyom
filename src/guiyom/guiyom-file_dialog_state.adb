-- ============================================================================
-- guiyom-file_dialog_state.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;

package body Guiyom.File_Dialog_State is

  use type Generation;

  package UString renames Ada.Strings.Unbounded;
  package UWString renames Ada.Strings.Wide_Unbounded;

  procedure require_active (self : Context) is
  begin
    if self.state /= Active then
      raise Program_Error with
        "Guiyom.File_Dialog_State: navigation owner is not active";
    end if;
  end require_active;

  function checked_sum
    (left  : Natural;
     right : Natural) return Natural is
  begin
    if right > Natural'Last - left then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: retained byte count overflow";
    end if;
    return left + right;
  end checked_sum;

  function make_posix_path (bytes : String) return Native_Path
  is
    result : Native_Path;
  begin
    if bytes'Length = 0 then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: POSIX path must not be empty";
    end if;

    for value of bytes loop
      if value = Character'Val (0) then
        raise Constraint_Error with
          "Guiyom.File_Dialog_State: POSIX path contains NUL";
      end if;
    end loop;

    result.kind := Posix_Bytes;
    result.posix_bytes := UString.To_Unbounded_String (bytes);
    return result;
  end make_posix_path;

  function make_windows_path (units : Wide_String) return Native_Path
  is
    result : Native_Path;
  begin
    if units'Length = 0 then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: Windows path must not be empty";
    elsif units'Length > Natural'Last / 2 then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: Windows path storage size overflows";
    end if;

    for value of units loop
      if value = Wide_Character'Val (0) then
        raise Constraint_Error with
          "Guiyom.File_Dialog_State: Windows path contains NUL";
      end if;
    end loop;

    result.kind := Windows_UTF16;
    result.windows_units := UWString.To_Unbounded_Wide_String (units);
    return result;
  end make_windows_path;

  function kind_of (path : Native_Path) return Native_Path_Kind is
  begin
    return path.kind;
  end kind_of;

  function is_empty (path : Native_Path) return Boolean is
  begin
    case path.kind is
      when Posix_Bytes =>
        return UString.Length (path.posix_bytes) = 0;
      when Windows_UTF16 =>
        return UWString.Length (path.windows_units) = 0;
    end case;
  end is_empty;

  function storage_bytes (path : Native_Path) return Natural
  is
    units : Natural;
  begin
    case path.kind is
      when Posix_Bytes =>
        return UString.Length (path.posix_bytes);
      when Windows_UTF16 =>
        units := UWString.Length (path.windows_units);
        if units > Natural'Last / 2 then
          raise Constraint_Error with
            "Guiyom.File_Dialog_State: Windows path storage size overflows";
        end if;
        return units * 2;
    end case;
  end storage_bytes;

  function posix_bytes_of (path : Native_Path) return String is
  begin
    if path.kind /= Posix_Bytes then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: path is not POSIX bytes";
    end if;
    return UString.To_String (path.posix_bytes);
  end posix_bytes_of;

  function windows_units_of (path : Native_Path) return Wide_String is
  begin
    if path.kind /= Windows_UTF16 then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: path is not Windows UTF-16";
    end if;
    return UWString.To_Wide_String (path.windows_units);
  end windows_units_of;

  function make_entry
    (path         : Native_Path;
     display_name : String;
     kind         : Entry_Kind) return Item
  is
    bytes : Natural;
  begin
    if is_empty (path) then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: entry path must not be empty";
    elsif display_name'Length = 0 then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: entry display name must not be empty";
    end if;

    bytes := checked_sum (storage_bytes (path), display_name'Length);
    if bytes > MAX_ENTRY_BYTES then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: entry exceeds retained byte bound";
    end if;

    return
      (path         => path,
       display_name => UString.To_Unbounded_String (display_name),
       kind         => kind,
       storage      => bytes);
  end make_entry;

  procedure append (self : in out Batch; value : Item)
  is
    next_bytes : Natural;
  begin
    if Natural (self.entries.Length) >= MAX_BATCH_ENTRIES then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: directory batch entry bound exceeded";
    end if;

    next_bytes := checked_sum (self.bytes, value.storage);
    if next_bytes > MAX_BATCH_BYTES then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: directory batch byte bound exceeded";
    end if;

    self.entries.Append (New_Item => value);
    self.bytes := next_bytes;
  end append;

  procedure clear (self : in out Batch) is
  begin
    self.entries.Clear;
    self.bytes := 0;
  end clear;

  function length (self : Batch) return Natural is
  begin
    return Natural (self.entries.Length);
  end length;

  function retained_bytes (self : Batch) return Natural is
  begin
    return self.bytes;
  end retained_bytes;

  procedure initialize
    (self              : in out Context;
     initial_directory : Native_Path) is
  begin
    if self.state /= Uninitialized then
      raise Program_Error with
        "Guiyom.File_Dialog_State: navigation owner already initialized";
    elsif is_empty (initial_directory) then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: initial directory must not be empty";
    end if;

    self.directory        := initial_directory;
    self.generation_value := INITIAL_GENERATION;
    self.listing          := Loading;
    self.bytes      := 0;
    self.selection  := 0;
    self.entries.Clear;
    self.state := Active;
  end initialize;

  procedure finalize (self : in out Context) is
  begin
    self.entries.Clear;
    self.directory :=
      (kind          => Posix_Bytes,
       posix_bytes   => UString.Null_Unbounded_String,
       windows_units => UWString.Null_Unbounded_Wide_String);
    self.generation_value := NO_GENERATION;
    self.listing          := Loading;
    self.bytes      := 0;
    self.selection  := 0;
    self.state      := Uninitialized;
  end finalize;

  function begin_navigation
    (self      : in out Context;
     directory : Native_Path) return Generation
  is
    next_generation : Generation;
  begin
    require_active (self);
    if is_empty (directory) then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: directory must not be empty";
    elsif self.generation_value = Generation'Last then
      raise Storage_Error with
        "Guiyom.File_Dialog_State: directory generation exhausted";
    end if;

    next_generation := self.generation_value + 1;
    self.directory        := directory;
    self.entries.Clear;
    self.bytes             := 0;
    self.selection         := 0;
    self.listing           := Loading;
    self.generation_value  := next_generation;
    return next_generation;
  end begin_navigation;

  function current_generation (self : Context) return Generation is
  begin
    require_active (self);
    return self.generation_value;
  end current_generation;

  function current_directory (self : Context) return Native_Path is
  begin
    require_active (self);
    return self.directory;
  end current_directory;

  function get_listing_state (self : Context) return Listing_State is
  begin
    require_active (self);
    return self.listing;
  end get_listing_state;

  function entry_count (self : Context) return Natural is
  begin
    require_active (self);
    return Natural (self.entries.Length);
  end entry_count;

  function entry_path_at
    (self : Context;
     index : Positive) return Native_Path is
  begin
    require_active (self);
    if index > Natural (self.entries.Length) then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: entry index out of range";
    end if;
    return self.entries (index).path;
  end entry_path_at;

  function entry_label_at
    (self : Context;
     index : Positive) return String is
  begin
    require_active (self);
    if index > Natural (self.entries.Length) then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: entry index out of range";
    end if;
    return UString.To_String (self.entries (index).display_name);
  end entry_label_at;

  function entry_kind_at
    (self : Context;
     index : Positive) return Entry_Kind is
  begin
    require_active (self);
    if index > Natural (self.entries.Length) then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: entry index out of range";
    end if;
    return self.entries (index).kind;
  end entry_kind_at;

  function apply_batch
    (self             : in out Context;
     generation_token : Generation;
     items            : Batch;
     complete         : Boolean) return Batch_Result
  is
    old_count      : constant Natural := Natural (self.entries.Length);
    batch_count    : constant Natural := Natural (items.entries.Length);
    next_bytes     : Natural;
    appended_count : Natural := 0;
  begin
    if self.state = Cancelled then
      return Stale_Generation;
    end if;
    require_active (self);

    if generation_token /= self.generation_value then
      return Stale_Generation;
    elsif self.listing /= Loading then
      raise Program_Error with
        "Guiyom.File_Dialog_State: current listing no longer accepts batches";
    end if;

    if batch_count > MAX_RETAINED_ENTRIES - old_count then
      self.entries.Clear;
      self.bytes     := 0;
      self.selection := 0;
      self.listing   := Resource_Limited;
      return Resource_Limit_Reached;
    end if;
    if items.bytes > MAX_RETAINED_BYTES - self.bytes then
      self.entries.Clear;
      self.bytes     := 0;
      self.selection := 0;
      self.listing   := Resource_Limited;
      return Resource_Limit_Reached;
    end if;
    next_bytes := self.bytes + items.bytes;

    -- Reserve structural storage before copying element payloads.  If an
    -- element copy later raises, delete exactly the newly appended suffix so
    -- the previous Loading prefix remains authoritative.
    self.entries.Reserve_Capacity
      (Ada.Containers.Count_Type (old_count + batch_count));
    begin
      for value of items.entries loop
        self.entries.Append (New_Item => value);
        appended_count := appended_count + 1;
      end loop;
    exception
      when others =>
        while appended_count > 0 loop
          self.entries.Delete_Last;
          appended_count := appended_count - 1;
        end loop;
        raise;
    end;

    self.bytes := next_bytes;
    if complete then
      self.listing := Ready;
    end if;
    return Applied;
  end apply_batch;

  function publish_failure
    (self             : in out Context;
     generation_token : Generation) return Boolean is
  begin
    if self.state = Cancelled then
      return False;
    end if;
    require_active (self);
    if generation_token /= self.generation_value then
      return False;
    elsif self.listing /= Loading then
      raise Program_Error with
        "Guiyom.File_Dialog_State: current listing no longer accepts failure";
    end if;

    self.entries.Clear;
    self.bytes     := 0;
    self.selection := 0;
    self.listing   := Failed;
    return True;
  end publish_failure;

  procedure select_entry (self : in out Context; index : Positive) is
  begin
    require_active (self);
    if self.listing /= Ready then
      raise Program_Error with
        "Guiyom.File_Dialog_State: selection requires a complete listing";
    elsif index > Natural (self.entries.Length) then
      raise Constraint_Error with
        "Guiyom.File_Dialog_State: selection index out of range";
    end if;

    self.selection := index;
  end select_entry;

  function selected_index (self : Context) return Natural is
  begin
    require_active (self);
    return self.selection;
  end selected_index;

  function selected_entry_path (self : Context) return Native_Path is
  begin
    require_active (self);
    if self.listing /= Ready or else self.selection = 0 or else
       self.selection > Natural (self.entries.Length)
    then
      raise Program_Error with
        "Guiyom.File_Dialog_State: no selected entry path is available";
    end if;
    return self.entries (Positive (self.selection)).path;
  end selected_entry_path;

  procedure cancel (self : in out Context) is
  begin
    if self.state = Cancelled then
      return;
    elsif self.state /= Active then
      raise Program_Error with
        "Guiyom.File_Dialog_State: cannot cancel an uninitialized owner";
    end if;

    self.entries.Clear;
    self.bytes     := 0;
    self.selection := 0;
    self.listing   := Loading;
    self.state     := Cancelled;
  end cancel;

  function is_cancelled (self : Context) return Boolean is
  begin
    return self.state = Cancelled;
  end is_cancelled;

end Guiyom.File_Dialog_State;
