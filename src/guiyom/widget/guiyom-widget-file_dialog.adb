-- ============================================================================
-- guiyom-widget-file_dialog.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.UTF_Encoding;
with Ada.Strings.UTF_Encoding.Conversions;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Unicode.UTF8;
with Guiyom.File_Dialog_Filesystem;
with Guiyom.Session_Internals;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Widget.Dialog;
with Guiyom.Widget.Label.Presentation;
with Guiyom.Widget.List_View.Presentation;
with Guiyom.Widget.Layout.Row;

package body Guiyom.Widget.File_Dialog is

  package State renames Guiyom.File_Dialog_State;
  package FS renames Guiyom.File_Dialog_Filesystem;
  package Session_Internal renames Guiyom.Session_Internals;
  package UString renames Ada.Strings.Unbounded;

  use type Clair.Status.Code;
  use type FS.Status;
  use type Guiyom.Session.Context_Access;
  use type State.Batch_Result;
  use type State.Entry_Kind;
  use type State.Generation;
  use type State.Listing_State;
  use type State.Native_Path;
  use type State.Native_Path_Kind;
  use type Guiyom.Events.Standard_Key;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Widget.Text_Field.Text_Field_Access;

  INITIAL_SIZE : constant Guiyom.Size := (width => 640, height => 420);
  ITEM_HEIGHT  : constant Guiyom.Coord := 36;

  function make_posix_path (bytes : String) return Native_Path is
    (value => State.make_posix_path (bytes));

  function make_windows_path (units : Wide_String) return Native_Path is
    (value => State.make_windows_path (units));

  function kind_of (path : Native_Path) return Native_Path_Kind is
  begin
    case State.kind_of (path.value) is
      when State.Posix_Bytes =>
        return Posix_Bytes;
      when State.Windows_UTF16 =>
        return Windows_UTF16;
    end case;
  end kind_of;

  function posix_bytes_of (path : Native_Path) return String is
    (State.posix_bytes_of (path.value));

  function windows_units_of (path : Native_Path) return Wide_String is
    (State.windows_units_of (path.value));

  function export_path (path : State.Native_Path) return Native_Path is
    (value => path);

  function retain_dialog_owner_from_window
    (window : access Guiyom.Widget.Object'class) return Object_Access
  is
    token    : Guiyom.Widget.Lock_Token;
    retained : Guiyom.Widget.Widget_Access := null;
  begin
    if window = null then
      return null;
    end if;

    -- File_Dialog owns one private direct root child in its Dialog Window.
    -- Retain that child while the Window LCBS boundary still proves ownership;
    -- the hold then protects storage across close_and_publish destroying the
    -- Window/tree from inside this callback.
    window.acquire (token);
    begin
      for child of window.children loop
        if child /= null and then
           child.all in Object'class and then
           Guiyom.Widget.retain_live (child)
        then
          retained := child;
          exit;
        end if;
      end loop;
    exception
      when others =>
        Guiyom.Widget.release (token);
        if retained /= null then
          Guiyom.Widget.release_live (retained);
        end if;
        raise;
    end;
    Guiyom.Widget.release (token);

    if retained = null then
      return null;
    end if;
    return Object_Access(retained);
  end retain_dialog_owner_from_window;

  function retain_dialog_owner_from_child
    (child : not null Guiyom.Widget.Widget_Access) return Object_Access
  is
    current : Guiyom.Widget.Widget_Access := child.get_parent_retained;
    next    : Guiyom.Widget.Widget_Access := null;
  begin
    while current /= null loop
      if current.all in Object'class then
        return Object_Access(current);
      end if;

      begin
        next := current.get_parent_retained;
      exception
        when others =>
          Guiyom.Widget.release_live (current);
          raise;
      end;

      Guiyom.Widget.release_live (current);
      current := next;
      next := null;
    end loop;

    return null;
  exception
    when others =>
      if current /= null then
        Guiyom.Widget.release_live (current);
      end if;
      if next /= null then
        Guiyom.Widget.release_live (next);
      end if;
      raise;
  end retain_dialog_owner_from_child;

  procedure release_dialog_owner (owner : in out Object_Access) is
    retained : Guiyom.Widget.Widget_Access;
  begin
    if owner = null then
      return;
    end if;

    retained := Guiyom.Widget.Widget_Access(owner);
    owner := null;
    Guiyom.Widget.release_live (retained);
  end release_dialog_owner;

  function is_valid_utf8 (text : String) return Boolean is
  begin
    return Clair.Unicode.UTF8.validate (text) = Clair.Status.OK;
  end is_valid_utf8;

  procedure set_feedback
    (self : not null Object_Access;
     text : String)
  is
    label    : Guiyom.Widget.Label.Label_Access := null;
    retained : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;
    begin
      if self.terminal then
        Guiyom.Widget.release (token);
        return;
      end if;
      label := self.feedback_label;
      if label /= null then
        retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(label));
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not retained then
      return;
    end if;

    begin
      label.set_text (text);
      label.set_visible (text'Length > 0);
    exception
      when others =>
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(label));
        raise;
    end;
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(label));
  end set_feedback;

  procedure clear_feedback (self : not null Object_Access) is
  begin
    set_feedback (self, "");
  end clear_feedback;

  type Listing_Update_Result is
    (Listing_Published,
     Listing_Stale,
     Listing_Terminal,
     Listing_Resource_Limited);

  type Listing_Work is new Session_Internal.Blocking_Work_Item with record
    owner : Object_Access := null;
  end record;
  type Listing_Work_Access is access all Listing_Work;

  overriding procedure run_blocking (self : in out Listing_Work);

  procedure clear_save_confirmation_locked (self : in out Object);

  procedure Free_Listing_Work is new Ada.Unchecked_Deallocation
    (Object => Listing_Work,
     Name   => Listing_Work_Access);

  type Native_Validation_Request is record
    revision   : Interfaces.Unsigned_64 := 0;
    generation : State.Generation := State.NO_GENERATION;
    path       : State.Native_Path;
    kind       : Native_Path_Validation_Kind := Validate_Directory_Navigation;
  end record;

  type Validation_Work is new Session_Internal.Blocking_Work_Item with record
    owner : Object_Access := null;
  end record;
  type Validation_Work_Access is access all Validation_Work;

  overriding procedure run_blocking (self : in out Validation_Work);

  procedure Free_Validation_Work is new Ada.Unchecked_Deallocation
    (Object => Validation_Work,
     Name   => Validation_Work_Access);

  function dialog_accepts_async_update
    (self : not null Object_Access) return Boolean
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    result   : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return False;
    end if;

    begin
      result := self.native_filesystem_enabled and then
        self.state_initialized and then not self.terminal;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end dialog_accepts_async_update;

  procedure reload_listing_if_live (self : not null Object_Access)
  is
    list      : Directory_List_Access := null;
    retained  : Boolean := False;
    token     : Guiyom.Widget.Lock_Token;
    acquired  : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;

    begin
      if self.native_filesystem_enabled and then
         self.state_initialized and then not self.terminal
      then
        list := self.list;
        if list /= null then
          retained := Guiyom.Widget.retain_live
            (Guiyom.Widget.Widget_Access(list));
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not retained then
      return;
    end if;

    begin
      list.reload;
    exception
      when others =>
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        if dialog_accepts_async_update (self) then
          raise;
        end if;
        return;
    end;
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
  end reload_listing_if_live;

  procedure capture_listing_generation
    (self       : not null Object_Access;
     generation : out State.Generation;
     directory  : out State.Native_Path;
     should_run : out Boolean)
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    should_run := False;
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;

    begin
      if self.terminal or else
         not self.state_initialized or else
         not self.native_filesystem_enabled
      then
        self.filesystem_work_in_flight := False;
      elsif State.get_listing_state (self.state) = State.Loading then
        if not self.filesystem_work_in_flight then
          raise Program_Error with
            "Guiyom.Widget.File_Dialog: native listing lost in-flight ownership";
        end if;
        generation := State.current_generation (self.state);
        directory  := State.current_directory (self.state);
        should_run := True;
      else
        self.filesystem_work_in_flight := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_listing_generation;

  function publish_listing_batch
    (self       : not null Object_Access;
     generation : State.Generation;
     items      : State.Batch;
     complete   : Boolean) return Listing_Update_Result
  is
    token       : Guiyom.Widget.Lock_Token;
    acquired    : Boolean := False;
    batch_result : State.Batch_Result;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return Listing_Terminal;
    end if;

    begin
      if self.terminal or else
         not self.state_initialized or else
         not self.native_filesystem_enabled
      then
        Guiyom.Widget.release (token);
        return Listing_Terminal;
      elsif State.current_generation (self.state) /= generation then
        Guiyom.Widget.release (token);
        return Listing_Stale;
      end if;

      batch_result := State.apply_batch
        (self.state, generation, items, complete);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    case batch_result is
      when State.Applied =>
        return Listing_Published;
      when State.Stale_Generation =>
        return Listing_Stale;
      when State.Resource_Limit_Reached =>
        return Listing_Resource_Limited;
    end case;
  end publish_listing_batch;

  function publish_listing_failure
    (self       : not null Object_Access;
     generation : State.Generation) return Listing_Update_Result
  is
    token     : Guiyom.Widget.Lock_Token;
    acquired  : Boolean := False;
    published : Boolean;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return Listing_Terminal;
    end if;

    begin
      if self.terminal or else
         not self.state_initialized or else
         not self.native_filesystem_enabled
      then
        Guiyom.Widget.release (token);
        return Listing_Terminal;
      elsif State.current_generation (self.state) /= generation then
        Guiyom.Widget.release (token);
        return Listing_Stale;
      end if;

      published := State.publish_failure (self.state, generation);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if published then
      return Listing_Published;
    end if;
    return Listing_Stale;
  end publish_listing_failure;

  function filesystem_failure_text (status : FS.Status) return String is
  begin
    case status is
      when FS.Success =>
        return "";
      when FS.Invalid_Path_Kind | FS.Invalid_Path =>
        return "This location is not valid on this platform.";
      when FS.Not_Found =>
        return "This location no longer exists.";
      when FS.Not_Directory =>
        return "This location is not a directory.";
      when FS.Access_Denied =>
        return "Permission denied while reading this directory.";
      when FS.Resource_Limited =>
        return "This directory exceeds the supported resource limit.";
      when FS.Io_Failure =>
        return "Unable to read this directory.";
    end case;
  end filesystem_failure_text;

  procedure run_listing_generation
    (self       : not null Object_Access;
     generation : State.Generation;
     directory  : State.Native_Path)
  is
    cursor      : FS.Cursor;
    batch       : State.Batch;
    status      : FS.Status;
    complete    : Boolean := False;
    publication : Listing_Update_Result;
  begin
    -- Every filesystem operation in this procedure executes with no Widget/LCBS
    -- lease held. Only the bounded result publication helpers reacquire LCBS.
    FS.open (cursor, directory, status);
    if status /= FS.Success then
      publication := publish_listing_failure (self, generation);
      if publication = Listing_Published then
        reload_listing_if_live (self);
        set_feedback (self, filesystem_failure_text (status));
      end if;
      return;
    end if;

    loop
      FS.read_batch (cursor, batch, complete, status);
      if status /= FS.Success then
        FS.close (cursor);
        publication := publish_listing_failure (self, generation);
        if publication = Listing_Published then
          reload_listing_if_live (self);
          set_feedback (self, filesystem_failure_text (status));
        end if;
        return;
      end if;

      publication := publish_listing_batch
        (self, generation, batch, complete);
      case publication is
        when Listing_Published =>
          reload_listing_if_live (self);
          if complete then
            clear_feedback (self);
            FS.close (cursor);
            return;
          end if;

        when Listing_Resource_Limited =>
          FS.close (cursor);
          reload_listing_if_live (self);
          set_feedback
            (self, "This directory exceeds the supported resource limit.");
          return;

        when Listing_Stale | Listing_Terminal =>
          FS.close (cursor);
          return;
      end case;
    end loop;
  exception
    when others =>
      FS.close (cursor);
      raise;
  end run_listing_generation;

  procedure clear_listing_worker_flag (self : not null Object_Access)
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;
    self.filesystem_work_in_flight := False;
    Guiyom.Widget.release (token);
  exception
    when others =>
      if acquired then
        Guiyom.Widget.release (token);
      end if;
      raise;
  end clear_listing_worker_flag;

  overriding procedure run_blocking (self : in out Listing_Work)
  is
    generation : State.Generation;
    directory  : State.Native_Path;
    should_run : Boolean;
  begin
    if self.owner = null then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: native listing work lost its owner";
    end if;

    loop
      capture_listing_generation
        (self.owner, generation, directory, should_run);
      exit when not should_run;
      run_listing_generation (self.owner, generation, directory);
    end loop;

    release_dialog_owner (self.owner);
  exception
    when others =>
      if self.owner /= null then
        begin
          clear_listing_worker_flag (self.owner);
        exception
          when others =>
            null;
        end;
        release_dialog_owner (self.owner);
      end if;
      raise;
  end run_blocking;

  procedure publish_listing_submission_failure
    (self : not null Object_Access;
     text : String)
  is
    token     : Guiyom.Widget.Lock_Token;
    acquired  : Boolean := False;
    published : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;

    begin
      if self.native_filesystem_enabled and then
         self.state_initialized and then not self.terminal and then
         self.filesystem_work_in_flight
      then
        self.filesystem_work_in_flight := False;
        if State.get_listing_state (self.state) = State.Loading then
          published := State.publish_failure
            (self.state, State.current_generation (self.state));
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if published then
      reload_listing_if_live (self);
      set_feedback (self, text);
    end if;
  end publish_listing_submission_failure;

  procedure ensure_native_listing_work (self : not null Object_Access)
  is
    hold      : Object_Access := self;
    work      : Listing_Work_Access := null;
    item      : Session_Internal.Blocking_Work_Item_Access := null;
    session   : Guiyom.Session.Context_Access := null;
    retained  : Boolean := False;
    acquired  : Boolean := False;
    submit    : Boolean := False;
    accepted  : Boolean := False;
    status    : Clair.Status.Code := Clair.Status.OK;
    token     : Guiyom.Widget.Lock_Token;
  begin
    retained := Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self));
    if not retained then
      return;
    end if;

    self.try_acquire (token, acquired);
    if not acquired then
      release_dialog_owner (hold);
      return;
    end if;

    begin
      if self.native_filesystem_enabled and then
         self.state_initialized and then not self.terminal and then
         State.get_listing_state (self.state) = State.Loading and then
         not self.filesystem_work_in_flight
      then
        session := self.session;
        if session = null then
          raise Program_Error with
            "Guiyom.Widget.File_Dialog: native listing has no Session owner";
        end if;
        self.filesystem_work_in_flight := True;
        submit := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        release_dialog_owner (hold);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not submit then
      release_dialog_owner (hold);
      return;
    end if;

    begin
      work := new Listing_Work'(owner => hold);
      hold := null;
    exception
      when Storage_Error =>
        publish_listing_submission_failure
          (self, "Not enough resources to load this directory.");
        release_dialog_owner (hold);
        return;
    end;

    item := Session_Internal.Blocking_Work_Item_Access(work);
    begin
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (session.all, item, accepted);
    exception
      when others =>
        publish_listing_submission_failure
          (work.owner, "Directory loading is unavailable.");
        release_dialog_owner (work.owner);
        Free_Listing_Work (work);
        raise;
    end;

    if status = Clair.Status.OK and then accepted then
      work := null;
      return;
    end if;

    if status = Clair.Status.OUT_OF_MEMORY then
      publish_listing_submission_failure
        (work.owner, "Not enough resources to load this directory.");
    elsif status = Clair.Status.OK and then not accepted then
      publish_listing_submission_failure
        (work.owner, "Too many file operations are pending.");
    else
      publish_listing_submission_failure
        (work.owner, "Directory loading is unavailable.");
    end if;

    release_dialog_owner (work.owner);
    Free_Listing_Work (work);
  exception
    when others =>
      if work /= null then
        if work.owner /= null then
          begin
            clear_listing_worker_flag (work.owner);
          exception
            when others =>
              null;
          end;
          release_dialog_owner (work.owner);
        end if;
        Free_Listing_Work (work);
      elsif hold /= null then
        begin
          clear_listing_worker_flag (hold);
        exception
          when others =>
            null;
        end;
        release_dialog_owner (hold);
      end if;
      raise;
  end ensure_native_listing_work;

  procedure set_filename_text
    (self : not null Object_Access;
     text : String)
  is
    field    : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    retained : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      field := self.filename_field;
      if field /= null then
        retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(field));
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not retained then
      return;
    end if;

    begin
      field.set_text (text);
    exception
      when others =>
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(field));
        raise;
    end;
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(field));
  end set_filename_text;

  function try_join_filename
    (directory : State.Native_Path;
     filename  : String;
     result    : out State.Native_Path) return Boolean
  is
  begin
    result := directory;

    if filename'Length = 0 or else
       filename'Length > State.MAX_ENTRY_BYTES or else
       not is_valid_utf8 (filename) or else
       filename = "." or else filename = ".."
    then
      return False;
    end if;

    for value of filename loop
      if value = Character'Val (0) or else value = '/' then
        return False;
      end if;
    end loop;

    case State.kind_of (directory) is
      when State.Posix_Bytes =>
        declare
          parent : constant String := State.posix_bytes_of (directory);
          separator_bytes : constant Natural :=
            (if parent (parent'Last) = '/' then 0 else 1);
        begin
          if State.storage_bytes (directory) >
               State.MAX_ENTRY_BYTES - filename'Length - separator_bytes
          then
            return False;
          end if;

          result := State.make_posix_path
            (parent & (if separator_bytes = 0 then "" else "/") & filename);
          return True;
        end;

      when State.Windows_UTF16 =>
        for value of filename loop
          if value = Character'Val (16#5C#) then
            return False;
          end if;
        end loop;

        declare
          parent : constant Wide_String := State.windows_units_of (directory);
          child  : constant Ada.Strings.UTF_Encoding.UTF_16_Wide_String :=
            Ada.Strings.UTF_Encoding.Conversions.Convert
              (Ada.Strings.UTF_Encoding.UTF_8_String(filename));
          separator_units : constant Natural :=
            (if parent (parent'Last) = Wide_Character'Val (16#005C#) or else
                parent (parent'Last) = Wide_Character'Val (16#002F#)
             then 0 else 1);
          total_units : Natural;
        begin
          if parent'Length > Natural'Last - child'Length - separator_units then
            return False;
          end if;
          total_units := parent'Length + child'Length + separator_units;
          if total_units > State.MAX_ENTRY_BYTES / 2 then
            return False;
          end if;

          declare
            joined : Wide_String (1 .. total_units);
            cursor : Positive := joined'First;
          begin
            for value of parent loop
              joined (cursor) := value;
              cursor := cursor + 1;
            end loop;
            if separator_units = 1 then
              joined (cursor) := Wide_Character'Val (16#005C#);
              cursor := cursor + 1;
            end if;
            for value of child loop
              joined (cursor) := value;
              if cursor < joined'Last then
                cursor := cursor + 1;
              end if;
            end loop;

            result := State.make_windows_path (joined);
            return True;
          end;
        end;
    end case;
  exception
    when Ada.Strings.UTF_Encoding.Encoding_Error | Constraint_Error =>
      result := directory;
      return False;
  end try_join_filename;

  procedure close_and_publish
    (self                         : not null Object_Access;
     result                       : Completion;
     expected_generation          : State.Generation := State.NO_GENERATION;
     expected_validation_revision : Interfaces.Unsigned_64 := 0)
  is
    handler : Completion_Handler;
    data    : System.Address;
    window  : Guiyom.Widget.Window.Handle;
    token   : Guiyom.Widget.Lock_Token;
  begin
    if expected_validation_revision /= 0 and then
       expected_generation = State.NO_GENERATION
    then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: guarded completion has no generation";
    end if;

    self.acquire (token);
    begin
      if self.terminal or else
         (expected_validation_revision /= 0 and then
          (not self.native_filesystem_enabled or else
           not self.state_initialized or else
           State.current_generation (self.state) /= expected_generation or else
           self.validation_revision /= expected_validation_revision))
      then
        Guiyom.Widget.release (token);
        return;
      end if;

      self.terminal        := True;
      handler              := self.completion;
      data                 := self.completion_data;
      self.completion      := null;
      self.completion_data := System.NULL_ADDRESS;

      if result.kind = Cancelled and then self.state_initialized and then
         not State.is_cancelled (self.state)
      then
        State.cancel (self.state);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    window := Guiyom.Widget.Window.find_owning_window
      (Guiyom.Widget.Widget_Access(self));
    if window.is_null then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: terminal action has no owning Window";
    end if;

    -- Window destruction owns the Widget tree and closes further callback
    -- admission before application completion is published.
    Guiyom.Widget.Window.destroy (window);

    if handler = null then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: terminal completion handler is missing";
    end if;
    handler.all (result, data);
  end close_and_publish;

  procedure begin_native_navigation
    (self                         : not null Object_Access;
     directory                    : State.Native_Path;
     expected_generation          : State.Generation := State.NO_GENERATION;
     expected_validation_revision : Interfaces.Unsigned_64 := 0;
     loading_feedback             : String := "Loading directory...")
  is
    display_label : constant String := FS.display_text (directory);
    parent_status : FS.Status;
    next_parent_available : Boolean := False;
    next_parent : State.Native_Path;
    label         : Guiyom.Widget.Label.Label_Access := null;
    up            : Guiyom.Widget.Button.Button_Access := null;
    list          : Directory_List_Access := null;
    label_retained : Boolean := False;
    up_retained    : Boolean := False;
    list_retained  : Boolean := False;
    token           : Guiyom.Widget.Lock_Token;

    procedure release_controls is
    begin
      if list_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        list_retained := False;
      end if;
      if up_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(up));
        up_retained := False;
      end if;
      if label_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(label));
        label_retained := False;
      end if;
    end release_controls;
  begin
    if expected_validation_revision /= 0 and then
       expected_generation = State.NO_GENERATION
    then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: guarded navigation has no generation";
    end if;

    -- Lexical parent calculation is bounded and does not touch the filesystem.
    FS.parent_path
      (directory, next_parent_available, next_parent, parent_status);
    if parent_status /= FS.Success then
      set_feedback (self, filesystem_failure_text (parent_status));
      return;
    end if;

    self.acquire (token);
    begin
      if self.terminal or else not self.state_initialized or else
         not self.native_filesystem_enabled or else
         (expected_validation_revision /= 0 and then
          (State.current_generation (self.state) /= expected_generation or else
           self.validation_revision /= expected_validation_revision))
      then
        Guiyom.Widget.release (token);
        return;
      end if;

      label := self.location_label;
      up    := self.up_button;
      list  := self.list;
      if label /= null then
        label_retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(label));
      end if;
      if label_retained and then up /= null then
        up_retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(up));
      end if;
      if label_retained and then up_retained and then list /= null then
        list_retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(list));
      end if;

      if not label_retained or else not up_retained or else not list_retained then
        Guiyom.Widget.release (token);
        release_controls;
        return;
      end if;

      if State.kind_of (State.current_directory (self.state)) /=
           State.kind_of (directory)
      then
        raise Program_Error with
          "Guiyom.Widget.File_Dialog: native navigation changed path kind";
      end if;

      declare
        ignored_generation : constant State.Generation :=
          State.begin_navigation (self.state, directory);
        pragma Unreferenced (ignored_generation);
      begin
        null;
      end;
      clear_save_confirmation_locked (self.all);

      self.display_location := UString.To_Unbounded_String (display_label);
      self.parent_available := next_parent_available;
      if next_parent_available then
        self.parent_directory := next_parent;
        self.parent_location := UString.To_Unbounded_String
          (FS.display_text (next_parent));
      else
        self.parent_location := UString.Null_Unbounded_String;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        release_controls;
        raise;
    end;
    Guiyom.Widget.release (token);

    begin
      label.set_text (display_label);
      up.set_visible (next_parent_available);
      list.reload;
      set_feedback (self, loading_feedback);
    exception
      when others =>
        release_controls;
        raise;
    end;
    release_controls;

    ensure_native_listing_work (self);
  end begin_native_navigation;

  procedure begin_child_navigation
    (self          : not null Object_Access;
     directory     : State.Native_Path;
     display_label : String)
  is
    old_directory : State.Native_Path;
    old_location  : UString.Unbounded_String;
    label         : Guiyom.Widget.Label.Label_Access := null;
    up            : Guiyom.Widget.Button.Button_Access := null;
    list          : Directory_List_Access := null;
    label_retained : Boolean := False;
    up_retained    : Boolean := False;
    list_retained  : Boolean := False;
    token           : Guiyom.Widget.Lock_Token;

    procedure release_controls is
    begin
      if list_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        list_retained := False;
      end if;
      if up_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(up));
        up_retained := False;
      end if;
      if label_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(label));
        label_retained := False;
      end if;
    end release_controls;
  begin
    declare
      mode_token    : Guiyom.Widget.Lock_Token;
      mode_acquired : Boolean := False;
      native_mode   : Boolean := False;
    begin
      self.try_acquire (mode_token, mode_acquired);
      if not mode_acquired then
        return;
      end if;
      native_mode := self.native_filesystem_enabled;
      Guiyom.Widget.release (mode_token);

      if native_mode then
        begin_native_navigation (self, directory);
        return;
      end if;
    end;

    self.acquire (token);
    begin
      if self.terminal or else not self.state_initialized then
        Guiyom.Widget.release (token);
        return;
      end if;

      label := self.location_label;
      up    := self.up_button;
      list  := self.list;
      if label /= null then
        label_retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(label));
      end if;
      if label_retained and then up /= null then
        up_retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(up));
      end if;
      if label_retained and then up_retained and then list /= null then
        list_retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(list));
      end if;

      if not label_retained or else not up_retained or else not list_retained then
        Guiyom.Widget.release (token);
        release_controls;
        return;
      end if;

      old_directory := State.current_directory (self.state);
      if State.kind_of (old_directory) /= State.kind_of (directory) then
        raise Program_Error with
          "Guiyom.Widget.File_Dialog: directory entry changed path kind";
      end if;
      old_location := self.display_location;
      declare
        ignored_generation : constant State.Generation :=
          State.begin_navigation (self.state, directory);
        pragma Unreferenced (ignored_generation);
      begin
        null;
      end;

      self.parent_available := True;
      self.parent_directory := old_directory;
      self.parent_location  := old_location;
      self.display_location := UString.To_Unbounded_String (display_label);
    exception
      when others =>
        Guiyom.Widget.release (token);
        release_controls;
        raise;
    end;
    Guiyom.Widget.release (token);

    begin
      label.set_text (display_label);
      up.set_visible (True);
      list.reload;
      clear_feedback (self);
    exception
      when others =>
        release_controls;
        raise;
    end;
    release_controls;
  end begin_child_navigation;

  procedure navigate_up (self : not null Object_Access)
  is
    target       : State.Native_Path;
    target_label : UString.Unbounded_String;
    label        : Guiyom.Widget.Label.Label_Access := null;
    up           : Guiyom.Widget.Button.Button_Access := null;
    list         : Directory_List_Access := null;
    label_retained : Boolean := False;
    up_retained    : Boolean := False;
    list_retained  : Boolean := False;
    token           : Guiyom.Widget.Lock_Token;

    procedure release_controls is
    begin
      if list_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        list_retained := False;
      end if;
      if up_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(up));
        up_retained := False;
      end if;
      if label_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(label));
        label_retained := False;
      end if;
    end release_controls;
  begin
    declare
      mode_token    : Guiyom.Widget.Lock_Token;
      mode_acquired : Boolean := False;
      native_mode   : Boolean := False;
      native_target : State.Native_Path;
      have_target   : Boolean := False;
    begin
      self.try_acquire (mode_token, mode_acquired);
      if not mode_acquired then
        return;
      end if;
      if self.native_filesystem_enabled and then
         not self.terminal and then self.state_initialized and then
         self.parent_available
      then
        native_mode   := True;
        native_target := self.parent_directory;
        have_target   := True;
      elsif self.native_filesystem_enabled then
        native_mode := True;
      end if;
      Guiyom.Widget.release (mode_token);

      if native_mode then
        if have_target then
          begin_native_navigation (self, native_target);
        end if;
        return;
      end if;
    end;

    self.acquire (token);
    begin
      if self.terminal or else not self.state_initialized or else
         not self.parent_available
      then
        Guiyom.Widget.release (token);
        return;
      end if;

      label := self.location_label;
      up    := self.up_button;
      list  := self.list;
      if label /= null then
        label_retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(label));
      end if;
      if label_retained and then up /= null then
        up_retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(up));
      end if;
      if label_retained and then up_retained and then list /= null then
        list_retained := Guiyom.Widget.retain_live
          (Guiyom.Widget.Widget_Access(list));
      end if;

      if not label_retained or else not up_retained or else not list_retained then
        Guiyom.Widget.release (token);
        release_controls;
        return;
      end if;

      target       := self.parent_directory;
      target_label := self.parent_location;
      declare
        ignored_generation : constant State.Generation :=
          State.begin_navigation (self.state, target);
        pragma Unreferenced (ignored_generation);
      begin
        null;
      end;

      self.display_location := target_label;
      -- FDLG-02 has no native path-parent resolver.  The one exact parent
      -- authority created by child navigation is consumed here; FDLG-03 will
      -- refresh parent authority from each native directory generation.
      self.parent_available := False;
    exception
      when others =>
        Guiyom.Widget.release (token);
        release_controls;
        raise;
    end;
    Guiyom.Widget.release (token);

    begin
      label.set_text (UString.To_String (target_label));
      up.set_visible (False);
      list.reload;
      clear_feedback (self);
    exception
      when others =>
        release_controls;
        raise;
    end;
    release_controls;
  end navigate_up;

  function validation_is_current_locked
    (self    : Object;
     request : Native_Validation_Request) return Boolean
  is
  begin
    return self.native_filesystem_enabled and then
      self.state_initialized and then not self.terminal and then
      request.revision /= 0 and then
      self.validation_revision = request.revision and then
      State.current_generation (self.state) = request.generation;
  end validation_is_current_locked;

  procedure capture_validation_request
    (self       : not null Object_Access;
     request    : out Native_Validation_Request;
     should_run : out Boolean)
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    request    := (others => <>);
    should_run := False;
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;

    begin
      if self.terminal or else
         not self.state_initialized or else
         not self.native_filesystem_enabled
      then
        self.validation_request_pending := False;
        self.validation_work_in_flight  := False;
      elsif not self.validation_work_in_flight then
        raise Program_Error with
          "Guiyom.Widget.File_Dialog: native validation lost in-flight ownership";
      elsif self.validation_request_pending then
        request :=
          (revision   => self.validation_revision,
           generation => self.validation_generation,
           path       => self.validation_path,
           kind       => self.validation_kind);
        self.validation_request_pending := False;
        should_run := True;
      else
        self.validation_work_in_flight := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_validation_request;

  procedure clear_validation_worker_flag (self : not null Object_Access)
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;
    self.validation_request_pending := False;
    self.validation_work_in_flight  := False;
    Guiyom.Widget.release (token);
  exception
    when others =>
      if acquired then
        Guiyom.Widget.release (token);
      end if;
      raise;
  end clear_validation_worker_flag;

  function current_directory_for_validation
    (self      : not null Object_Access;
     request   : Native_Validation_Request;
     directory : out State.Native_Path) return Boolean
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    current  : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return False;
    end if;

    begin
      current := validation_is_current_locked (self.all, request);
      if current then
        directory := State.current_directory (self.state);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end current_directory_for_validation;

  procedure refresh_after_validation_mismatch
    (self    : not null Object_Access;
     request : Native_Validation_Request)
  is
    directory : State.Native_Path;
  begin
    if not current_directory_for_validation (self, request, directory) then
      return;
    end if;

    begin_native_navigation
      (self                         => self,
       directory                    => directory,
       expected_generation          => request.generation,
       expected_validation_revision => request.revision,
       loading_feedback             =>
         "Selection changed; refreshing directory...");
  end refresh_after_validation_mismatch;

  procedure clear_save_confirmation_locked (self : in out Object) is
  begin
    self.save_confirmation_active := False;
    self.save_confirmation_generation := State.NO_GENERATION;
  end clear_save_confirmation_locked;

  function save_confirmation_matches_locked
    (self       : Object;
     generation : State.Generation;
     path       : State.Native_Path) return Boolean
  is
  begin
    return self.save_confirmation_active and then
      self.save_confirmation_generation = generation and then
      self.save_confirmation_path = path;
  end save_confirmation_matches_locked;

  procedure clear_save_confirmation (self : not null Object_Access)
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;
    clear_save_confirmation_locked (self.all);
    Guiyom.Widget.release (token);
  exception
    when others =>
      if acquired then
        Guiyom.Widget.release (token);
      end if;
      raise;
  end clear_save_confirmation;

  procedure publish_save_confirmation
    (self    : not null Object_Access;
     request : Native_Validation_Request)
  is
    token     : Guiyom.Widget.Lock_Token;
    acquired  : Boolean := False;
    published : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;

    begin
      if validation_is_current_locked (self.all, request) and then
         self.dialog_mode = Save_File
      then
        self.save_confirmation_active := True;
        self.save_confirmation_generation := request.generation;
        self.save_confirmation_path := request.path;
        published := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if published then
      set_feedback
        (self,
         "A file with this name already exists. Activate Save again to replace it.");
    end if;
  end publish_save_confirmation;

  procedure publish_save_validation_failure
    (self    : not null Object_Access;
     request : Native_Validation_Request;
     text    : String)
  is
    token     : Guiyom.Widget.Lock_Token;
    acquired  : Boolean := False;
    published : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;

    begin
      if validation_is_current_locked (self.all, request) then
        clear_save_confirmation_locked (self.all);
        published := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if published then
      set_feedback (self, text);
    end if;
  end publish_save_validation_failure;

  function save_validation_failure_text (status : FS.Status) return String is
  begin
    case status is
      when FS.Success =>
        return "";
      when FS.Invalid_Path_Kind | FS.Invalid_Path =>
        return "This file name is not valid on this platform.";
      when FS.Not_Found =>
        return "";
      when FS.Not_Directory =>
        return "The save location is no longer a directory.";
      when FS.Access_Denied =>
        return "Permission denied while checking this file.";
      when FS.Resource_Limited =>
        return "This file path exceeds the supported resource limit.";
      when FS.Io_Failure =>
        return "Unable to check this file.";
    end case;
  end save_validation_failure_text;

  procedure run_save_validation_request
    (self    : not null Object_Access;
     request : Native_Validation_Request)
  is
    directory      : State.Native_Path;
    directory_kind : State.Entry_Kind := State.Other_Entry;
    observed_kind  : State.Entry_Kind := State.Other_Entry;
    directory_status : FS.Status;
    status           : FS.Status;
  begin
    if request.kind /= Validate_Save_Candidate and then
       request.kind /= Validate_Save_Replacement
    then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: non-Save request entered Save validation";
    end if;

    if not current_directory_for_validation (self, request, directory) then
      return;
    end if;

    -- A missing candidate is valid only while its exact owning directory still
    -- exists as a directory. Both metadata calls remain outside Widget/LCBS.
    FS.query_kind (directory, directory_kind, directory_status);
    if directory_status /= FS.Success or else
       directory_kind /= State.Directory_Entry
    then
      refresh_after_validation_mismatch (self, request);
      return;
    end if;

    FS.query_kind (request.path, observed_kind, status);
    if status = FS.Not_Found then
      close_and_publish
        (self                         => self,
         result                       => (kind => Accepted, path => export_path (request.path)),
         expected_generation          => request.generation,
         expected_validation_revision => request.revision);
      return;
    elsif status /= FS.Success then
      publish_save_validation_failure
        (self, request, save_validation_failure_text (status));
      return;
    end if;

    case observed_kind is
      when State.File_Entry =>
        if request.kind = Validate_Save_Candidate then
          publish_save_confirmation (self, request);
        else
          close_and_publish
            (self                         => self,
             result                       => (kind => Accepted, path => export_path (request.path)),
             expected_generation          => request.generation,
             expected_validation_revision => request.revision);
        end if;

      when State.Directory_Entry =>
        publish_save_validation_failure
          (self, request, "A directory already exists with this name.");

      when State.Other_Entry =>
        publish_save_validation_failure
          (self, request, "This path names an unsupported filesystem object.");
    end case;
  end run_save_validation_request;

  procedure run_validation_request
    (self    : not null Object_Access;
     request : Native_Validation_Request)
  is
    observed_kind : State.Entry_Kind := State.Other_Entry;
    status        : FS.Status;
    accepted_kind : Boolean := False;
  begin
    if request.kind = Validate_Save_Candidate or else
       request.kind = Validate_Save_Replacement
    then
      run_save_validation_request (self, request);
      return;
    end if;

    -- Native path metadata may block. It is queried only on the Session-owned
    -- worker, never while Widget/LCBS authority is held. The exact request
    -- generation and revision are revalidated before any logical action.
    FS.query_kind (request.path, observed_kind, status);

    if status = FS.Success then
      case request.kind is
        when Validate_Directory_Navigation |
             Validate_Directory_Acceptance =>
          accepted_kind := observed_kind = State.Directory_Entry;
        when Validate_Open_Acceptance =>
          accepted_kind := observed_kind = State.File_Entry;
        when Validate_Save_Candidate | Validate_Save_Replacement =>
          raise Program_Error with
            "Guiyom.Widget.File_Dialog: Save validation dispatch escaped";
      end case;
    end if;

    if not accepted_kind then
      refresh_after_validation_mismatch (self, request);
      return;
    end if;

    case request.kind is
      when Validate_Directory_Navigation =>
        begin_native_navigation
          (self                         => self,
           directory                    => request.path,
           expected_generation          => request.generation,
           expected_validation_revision => request.revision);

      when Validate_Open_Acceptance |
           Validate_Directory_Acceptance =>
        close_and_publish
          (self                         => self,
           result                       => (kind => Accepted, path => export_path (request.path)),
           expected_generation          => request.generation,
           expected_validation_revision => request.revision);

      when Validate_Save_Candidate | Validate_Save_Replacement =>
        raise Program_Error with
          "Guiyom.Widget.File_Dialog: Save validation dispatch escaped";
    end case;
  end run_validation_request;

  overriding procedure run_blocking (self : in out Validation_Work)
  is
    request    : Native_Validation_Request;
    should_run : Boolean;
  begin
    if self.owner = null then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: native validation work lost its owner";
    end if;

    loop
      capture_validation_request (self.owner, request, should_run);
      exit when not should_run;
      run_validation_request (self.owner, request);
    end loop;

    release_dialog_owner (self.owner);
  exception
    when others =>
      if self.owner /= null then
        begin
          clear_validation_worker_flag (self.owner);
        exception
          when others =>
            null;
        end;
        release_dialog_owner (self.owner);
      end if;
      raise;
  end run_blocking;

  procedure publish_validation_submission_failure
    (self : not null Object_Access;
     text : String)
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;

    begin
      if self.native_filesystem_enabled and then
         self.state_initialized and then not self.terminal
      then
        self.validation_request_pending := False;
        self.validation_work_in_flight  := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    set_feedback (self, text);
  end publish_validation_submission_failure;

  procedure request_native_validation
    (self       : not null Object_Access;
     generation : State.Generation;
     path       : State.Native_Path;
     kind       : Native_Path_Validation_Kind)
  is
    hold      : Object_Access := self;
    work      : Validation_Work_Access := null;
    item      : Session_Internal.Blocking_Work_Item_Access := null;
    session   : Guiyom.Session.Context_Access := null;
    retained  : Boolean := False;
    acquired  : Boolean := False;
    submit           : Boolean := False;
    owns_worker_slot : Boolean := False;
    accepted         : Boolean := False;
    status    : Clair.Status.Code := Clair.Status.OK;
    token     : Guiyom.Widget.Lock_Token;
  begin
    retained := Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self));
    if not retained then
      return;
    end if;

    self.try_acquire (token, acquired);
    if not acquired then
      release_dialog_owner (hold);
      return;
    end if;

    begin
      if self.terminal or else
         not self.state_initialized or else
         not self.native_filesystem_enabled or else
         State.get_listing_state (self.state) /= State.Ready or else
         State.current_generation (self.state) /= generation
      then
        Guiyom.Widget.release (token);
        release_dialog_owner (hold);
        return;
      end if;

      if State.kind_of (path) /=
           State.kind_of (State.current_directory (self.state))
      then
        raise Program_Error with
          "Guiyom.Widget.File_Dialog: validation path changed native kind";
      elsif self.validation_revision = Interfaces.Unsigned_64'Last then
        raise Program_Error with
          "Guiyom.Widget.File_Dialog: native validation revision exhausted";
      end if;

      self.validation_revision := self.validation_revision + 1;
      self.validation_generation := generation;
      self.validation_path := path;
      self.validation_kind := kind;
      self.validation_request_pending := True;

      if not self.validation_work_in_flight then
        session := self.session;
        if session = null then
          raise Program_Error with
            "Guiyom.Widget.File_Dialog: native validation has no Session owner";
        end if;
        self.validation_work_in_flight := True;
        submit := True;
        owns_worker_slot := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        release_dialog_owner (hold);
        raise;
    end;
    Guiyom.Widget.release (token);

    -- Publish the progress presentation before a newly submitted worker can
    -- complete, so a fast metadata query cannot be overwritten by stale
    -- "Checking" feedback from the initiating callback.
    set_feedback (self, "Checking selection...");

    if not submit then
      release_dialog_owner (hold);
      return;
    end if;

    begin
      work := new Validation_Work'(owner => hold);
      hold := null;
    exception
      when Storage_Error =>
        publish_validation_submission_failure
          (self, "Not enough resources to check this selection.");
        release_dialog_owner (hold);
        return;
    end;

    item := Session_Internal.Blocking_Work_Item_Access(work);
    begin
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (session.all, item, accepted);
    exception
      when others =>
        publish_validation_submission_failure
          (work.owner, "Selection validation is unavailable.");
        release_dialog_owner (work.owner);
        Free_Validation_Work (work);
        raise;
    end;

    if status = Clair.Status.OK and then accepted then
      work := null;
      return;
    end if;

    if status = Clair.Status.OUT_OF_MEMORY then
      publish_validation_submission_failure
        (work.owner, "Not enough resources to check this selection.");
    elsif status = Clair.Status.OK and then not accepted then
      publish_validation_submission_failure
        (work.owner, "Too many file operations are pending.");
    else
      publish_validation_submission_failure
        (work.owner, "Selection validation is unavailable.");
    end if;

    release_dialog_owner (work.owner);
    Free_Validation_Work (work);
  exception
    when others =>
      if work /= null then
        if work.owner /= null then
          begin
            clear_validation_worker_flag (work.owner);
          exception
            when others =>
              null;
          end;
          release_dialog_owner (work.owner);
        end if;
        Free_Validation_Work (work);
      elsif hold /= null then
        if owns_worker_slot then
          begin
            clear_validation_worker_flag (hold);
          exception
            when others =>
              null;
          end;
        end if;
        release_dialog_owner (hold);
      end if;
      raise;
  end request_native_validation;

  procedure request_native_save_validation
    (self       : not null Object_Access;
     generation : State.Generation;
     candidate  : State.Native_Path)
  is
    token        : Guiyom.Widget.Lock_Token;
    acquired     : Boolean := False;
    replacement  : Boolean := False;
  begin
    self.try_acquire (token, acquired);
    if not acquired then
      return;
    end if;

    begin
      if self.terminal or else
         not self.state_initialized or else
         not self.native_filesystem_enabled or else
         self.dialog_mode /= Save_File or else
         State.get_listing_state (self.state) /= State.Ready or else
         State.current_generation (self.state) /= generation
      then
        Guiyom.Widget.release (token);
        return;
      end if;

      replacement := save_confirmation_matches_locked
        (self.all, generation, candidate);
      if not replacement then
        clear_save_confirmation_locked (self.all);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    request_native_validation
      (self       => self,
       generation => generation,
       path       => candidate,
       kind       =>
         (if replacement
          then Validate_Save_Replacement
          else Validate_Save_Candidate));
  end request_native_save_validation;

  procedure process_primary (self : not null Object_Access)
  is
    selected       : Natural;
    kind           : State.Entry_Kind := State.Other_Entry;
    path           : State.Native_Path;
    directory      : State.Native_Path;
    label          : UString.Unbounded_String;
    dialog_mode    : Mode;
    native_mode    : Boolean := False;
    generation     : State.Generation := State.NO_GENERATION;
    ready          : Boolean := False;
    field          : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    field_retained : Boolean := False;
    token          : Guiyom.Widget.Lock_Token;

    procedure release_field is
    begin
      if field_retained then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(field));
        field_retained := False;
      end if;
    end release_field;
  begin
    self.acquire (token);
    begin
      if self.terminal or else not self.state_initialized then
        Guiyom.Widget.release (token);
        return;
      end if;

      ready       := State.get_listing_state (self.state) = State.Ready;
      selected    := State.selected_index (self.state);
      directory   := State.current_directory (self.state);
      dialog_mode := self.dialog_mode;
      native_mode := self.native_filesystem_enabled;
      generation  := State.current_generation (self.state);

      if selected > 0 then
        kind := State.entry_kind_at (self.state, Positive(selected));
        path := State.entry_path_at (self.state, Positive(selected));
        label := UString.To_Unbounded_String
          (State.entry_label_at (self.state, Positive(selected)));
      else
        path := directory;
      end if;

      if dialog_mode = Save_File then
        field := self.filename_field;
        if field /= null then
          field_retained := Guiyom.Widget.retain_live
            (Guiyom.Widget.Widget_Access(field));
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        release_field;
        raise;
    end;
    Guiyom.Widget.release (token);

    if not ready then
      release_field;
      set_feedback (self, "Directory contents are not ready.");
      return;
    end if;

    case dialog_mode is
      when Open_File =>
        if selected = 0 then
          set_feedback (self, "Select a file to open.");
        elsif kind = State.Directory_Entry then
          if native_mode then
            request_native_validation
              (self, generation, path, Validate_Directory_Navigation);
          else
            begin_child_navigation (self, path, UString.To_String (label));
          end if;
        elsif kind /= State.File_Entry then
          set_feedback (self, "The selected entry is not a file.");
        elsif native_mode then
          request_native_validation
            (self, generation, path, Validate_Open_Acceptance);
        else
          close_and_publish
            (self, (kind => Accepted, path => export_path (path)));
        end if;

      when Select_Directory =>
        if selected = 0 then
          if native_mode then
            request_native_validation
              (self, generation, directory, Validate_Directory_Acceptance);
          else
            close_and_publish
              (self, (kind => Accepted, path => export_path (directory)));
          end if;
        elsif kind = State.Directory_Entry then
          if native_mode then
            request_native_validation
              (self, generation, path, Validate_Directory_Acceptance);
          else
            close_and_publish
              (self, (kind => Accepted, path => export_path (path)));
          end if;
        else
          set_feedback (self, "Select a directory.");
        end if;

      when Save_File =>
        if not field_retained then
          return;
        end if;

        declare
          filename  : UString.Unbounded_String;
        begin
          begin
            filename := UString.To_Unbounded_String (field.get_text);
          exception
            when others =>
              release_field;
              raise;
          end;
          release_field;

          declare
            candidate : State.Native_Path := directory;
            valid     : constant Boolean :=
              try_join_filename
                (directory, UString.To_String (filename), candidate);
          begin
            if not valid then
              set_feedback (self, "Enter a valid file name.");
              return;
            end if;
            if native_mode then
              request_native_save_validation
                (self, generation, candidate);
            else
              close_and_publish
                (self, (kind => Accepted, path => export_path (candidate)));
            end if;
          end;
        end;
    end case;
  exception
    when others =>
      release_field;
      raise;
  end process_primary;

  procedure on_up_clicked
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (user_data);
    owner : Object_Access :=
      retain_dialog_owner_from_child (Guiyom.Widget.Widget_Access(sender));
  begin
    if owner = null then
      return;
    end if;

    begin
      navigate_up (owner);
    exception
      when others =>
        release_dialog_owner (owner);
        raise;
    end;
    release_dialog_owner (owner);
  end on_up_clicked;

  procedure on_cancel_clicked
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (user_data);
    owner : Object_Access :=
      retain_dialog_owner_from_child (Guiyom.Widget.Widget_Access(sender));
  begin
    if owner = null then
      return;
    end if;

    begin
      close_and_publish (owner, (kind => Cancelled));
    exception
      when others =>
        release_dialog_owner (owner);
        raise;
    end;
    release_dialog_owner (owner);
  end on_cancel_clicked;

  procedure on_primary_clicked
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (user_data);
    owner : Object_Access :=
      retain_dialog_owner_from_child (Guiyom.Widget.Widget_Access(sender));
  begin
    if owner = null then
      return;
    end if;

    begin
      process_primary (owner);
    exception
      when others =>
        release_dialog_owner (owner);
        raise;
    end;
    release_dialog_owner (owner);
  end on_primary_clicked;

  function on_window_close
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced (ev, user_data);
    owner : Object_Access := retain_dialog_owner_from_window (sender);
  begin
    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: close callback has no dialog root";
    end if;

    begin
      close_and_publish (owner, (kind => Cancelled));
    exception
      when others =>
        release_dialog_owner (owner);
        raise;
    end;
    release_dialog_owner (owner);
    return True;
  end on_window_close;

  overriding procedure retain (self : in out Directory_Adapter)
  is
    owner : constant Object_Access := self.owner;
  begin
    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: List adapter owner is null";
    end if;
    if not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(owner)) then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: List adapter owner is not Alive";
    end if;
  end retain;

  overriding procedure release (self : in out Directory_Adapter)
  is
    owner : constant Object_Access := self.owner;
  begin
    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: List adapter owner is null on release";
    end if;
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(owner));
  end release;

  overriding function get_item_count (self : Directory_Adapter) return Natural
  is
    owner : constant Object_Access := self.owner;
    result : Natural;
    token : Guiyom.Widget.Lock_Token;
  begin
    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: List adapter owner is null";
    end if;

    owner.acquire (token);
    begin
      if not owner.state_initialized or else owner.terminal then
        result := 0;
      else
        result := State.entry_count (owner.state);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end get_item_count;

  type Directory_Item is new Guiyom.Widget.Object with record
    index : Positive := 1;
    label : Guiyom.Widget.Label.Label_Access := null;
    binding_failed : Boolean := False;
    cleanup_failed : Boolean := False;
  end record;
  type Directory_Item_Access is access all Directory_Item;

  overriding function on_measure
    (self : in out Directory_Item; constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;
  overriding procedure on_arrange
    (self : in out Directory_Item; allocated_rect : Guiyom.Rect);
  overriding procedure on_draw
    (self : in out Directory_Item; batch : in out Guiyom.Render_Commands.Batch);

  overriding procedure on_destroying (self : in out Directory_Item);

  procedure initialize_item (self : in out Directory_Item) is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.binding_failed then
        raise Program_Error with "Directory item initialization failed";
      end if;
      if self.get_parent = null then
        raise Program_Error with "Directory item must be adopted before binding";
      end if;
      if self.label = null then
        -- List owns this row before Adapter.bind_widget runs. Preserve the
        -- pending Label in that durable row if its attachment fails.
        self.binding_failed := True;
        self.label := Guiyom.Widget.Label.create ("");
        self.label.set_hit_test_enabled (False);
        self.add_child (Guiyom.Widget.Widget_Access(self.label));
        self.binding_failed := False;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end initialize_item;

  overriding procedure on_destroying (self : in out Directory_Item) is
    child : Guiyom.Widget.Widget_Access;
    parent : Guiyom.Widget.Widget_Access;
  begin
    if self.cleanup_failed then
      raise Program_Error with "Directory Label cleanup is quarantined";
    end if;
    if self.label = null then return; end if;
    parent := self.label.get_parent;
    if parent = self'unchecked_access then
      self.label := null; -- Base child finalization owns the attached Label.
    elsif parent = null then
      child := Guiyom.Widget.Widget_Access(self.label);
      self.cleanup_failed := True;
      Guiyom.Widget.destroy (child);
      self.label := null;
      self.cleanup_failed := False;
    else
      raise Program_Error with "Directory Label has a foreign parent";
    end if;
  end on_destroying;

  function directory_content_inset (self : in out Directory_Item)
  return Guiyom.Extent is
    metrics : constant Guiyom.Theme.Metrics := self.get_theme.metrics;
  begin
    return Guiyom.Extent'max
      (metrics.control_padding_horizontal, metrics.item_inset_horizontal);
  end directory_content_inset;

  overriding function on_measure
    (self : in out Directory_Item; constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (directory_content_inset (self), 2);
    result : Guiyom.Measure_Result;
  begin
    self.label.measure
      (Guiyom.Widget.loose_constraints (constraints, horizontal_inset => inset));
    result := self.label.get_measure_result;
    result.minimum.width :=
      Guiyom.Widget.saturating_add (result.minimum.width, inset);
    result.preferred.width :=
      Guiyom.Widget.saturating_add (result.preferred.width, inset);
    return result;
  end on_measure;

  overriding procedure on_arrange
    (self : in out Directory_Item; allocated_rect : Guiyom.Rect)
  is
    width : constant Guiyom.Extent := Guiyom.Widget.to_extent(allocated_rect.width);
    inset : constant Guiyom.Extent :=
      Guiyom.Extent'min (directory_content_inset (self), width / 2);
  begin
    self.label.arrange
      ((Guiyom.Coord(inset), 0, Guiyom.Coord(width - 2 * inset),
        allocated_rect.height));
  end on_arrange;

  overriding procedure on_draw
    (self : in out Directory_Item; batch : in out Guiyom.Render_Commands.Batch)
  is
    parent : constant Guiyom.Widget.Widget_Access := self.get_parent;
    colors : Guiyom.Theme.Item_Colors;
  begin
    if parent = null or else
       parent.all not in Guiyom.Widget.List_View.Object'class
    then
      raise Program_Error with "Directory item has no containing List";
    end if;
    colors := Guiyom.Widget.List_View.Presentation.item_colors
      (Guiyom.Widget.List_View.Object'class(parent.all), self.index);
    Guiyom.Widget.Label.Presentation.set_owned_text_color
      (self.label.all, colors.foreground);
    self.draw_visible_children (batch);
  end on_draw;

  overriding function create_widget (self : Directory_Adapter)
  return Guiyom.Widget.Widget_Access
  is
    pragma Unreferenced (self);
    item : constant Directory_Item_Access := new Directory_Item;
  begin
    -- Private, unpublished allocation: no pointer state exists to retire.
    item.hit_test_enabled := False;
    return Guiyom.Widget.Widget_Access(item);
  end create_widget;

  overriding procedure bind_widget
    (self   : Directory_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive)
  is
    owner : constant Object_Access := self.owner;
    text  : UString.Unbounded_String;
    token : Guiyom.Widget.Lock_Token;
  begin
    if owner = null or else widget = null then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: invalid List adapter binding";
    end if;

    owner.acquire (token);
    begin
      text := UString.To_Unbounded_String
        (State.entry_label_at (owner.state, index));
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    initialize_item (Directory_Item_Access(widget).all);
    Directory_Item_Access(widget).index := index;
    Directory_Item_Access(widget).label.set_text (UString.To_String (text));
  end bind_widget;

  overriding procedure on_selection_changed (self : in out Directory_List)
  is
    selected : constant Natural := self.get_selected_index;
    owner    : Object_Access :=
      retain_dialog_owner_from_child
        (Guiyom.Widget.Widget_Access'(self'unchecked_access));
    token    : Guiyom.Widget.Lock_Token;
  begin
    if owner = null or else selected = 0 then
      release_dialog_owner (owner);
      return;
    end if;

    begin
      owner.acquire (token);
      begin
        if owner.state_initialized and then not owner.terminal and then
           State.get_listing_state (owner.state) = State.Ready
        then
          State.select_entry (owner.state, Positive(selected));
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
      clear_feedback (owner);
    exception
      when others =>
        release_dialog_owner (owner);
        raise;
    end;
    release_dialog_owner (owner);
  end on_selection_changed;

  procedure activate_item
    (self               : in out Directory_List;
     index              : Natural;
     pointer_activation : Boolean)
  is
    owner : Object_Access :=
      retain_dialog_owner_from_child
        (Guiyom.Widget.Widget_Access'(self'unchecked_access));
    kind  : State.Entry_Kind;
    path  : State.Native_Path;
    label : UString.Unbounded_String;
    dialog_mode : Mode;
    native_mode : Boolean := False;
    generation  : State.Generation := State.NO_GENERATION;
    token : Guiyom.Widget.Lock_Token;
  begin
    if owner = null or else index = 0 then
      release_dialog_owner (owner);
      return;
    end if;

    begin
      owner.acquire (token);
      begin
        if owner.terminal or else not owner.state_initialized or else
           State.get_listing_state (owner.state) /= State.Ready or else
           index > State.entry_count (owner.state)
        then
          Guiyom.Widget.release (token);
          release_dialog_owner (owner);
          return;
        end if;

        kind  := State.entry_kind_at (owner.state, Positive(index));
        path  := State.entry_path_at (owner.state, Positive(index));
        label := UString.To_Unbounded_String
          (State.entry_label_at (owner.state, Positive(index)));
        dialog_mode := owner.dialog_mode;
        native_mode := owner.native_filesystem_enabled;
        generation  := State.current_generation (owner.state);
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      -- File open/select dialogs keep pointer clicks selection-only. Generic
      -- List_View pointer activation remains unchanged for controls that need
      -- it (for example Combo_Box), while File Dialog requires an explicit
      -- primary action or Enter after selection. Save keeps its existing
      -- single-click filename/navigation behavior.
      if pointer_activation and then dialog_mode /= Save_File then
        release_dialog_owner (owner);
        return;
      end if;

      case kind is
        when State.Directory_Entry =>
          if native_mode then
            request_native_validation
              (owner, generation, path, Validate_Directory_Navigation);
          else
            begin_child_navigation (owner, path, UString.To_String (label));
          end if;

        when State.File_Entry =>
          case dialog_mode is
            when Open_File =>
              if native_mode then
                request_native_validation
                  (owner, generation, path, Validate_Open_Acceptance);
              else
                close_and_publish (owner, (kind => Accepted, path => export_path (path)));
              end if;
            when Save_File =>
              clear_save_confirmation (owner);
              set_filename_text (owner, UString.To_String (label));
              clear_feedback (owner);
            when Select_Directory =>
              set_feedback (owner, "Select a directory.");
          end case;

        when State.Other_Entry =>
          set_feedback (owner, "This entry cannot be selected.");
      end case;
    exception
      when others =>
        release_dialog_owner (owner);
        raise;
    end;
    release_dialog_owner (owner);
  end activate_item;

  overriding procedure on_item_activated
    (self  : in out Directory_List;
     index : Natural) is
  begin
    activate_item (self, index, pointer_activation => True);
  end on_item_activated;

  overriding procedure on_key_press
    (self : in out Directory_List;
     ev   : access constant Guiyom.Events.Event)
  is
    selected : Natural;
  begin
    if ev.key.logical_key.standard = Guiyom.Events.Standard_Enter then
      selected := self.get_selected_index;
      if selected > 0 then
        activate_item (self, selected, pointer_activation => False);
      end if;
      return;
    end if;

    Guiyom.Widget.List_View.on_key_press
      (Guiyom.Widget.List_View.Object(self), ev);
  end on_key_press;

  overriding procedure on_finalize_owned_resources (self : in out Object) is
  begin
    if self.state_initialized then
      State.finalize (self.state);
      self.state_initialized := False;
    end if;

    self.adapter.owner  := null;
    self.list           := null;
    self.location_label := null;
    self.up_button      := null;
    self.filename_field := null;
    self.feedback_label := null;
    self.cancel_button  := null;
    self.primary_button := null;
    self.completion     := null;
    self.completion_data := System.NULL_ADDRESS;
    self.native_filesystem_enabled := False;
    self.filesystem_work_in_flight := False;
    self.validation_request_pending := False;
    self.validation_work_in_flight := False;
    self.validation_revision := 0;
    self.validation_generation := State.NO_GENERATION;
    self.save_confirmation_active := False;
    self.save_confirmation_generation := State.NO_GENERATION;
    self.session := null;
    self.parent_available := False;
    self.display_location := UString.Null_Unbounded_String;
    self.parent_location  := UString.Null_Unbounded_String;
  end on_finalize_owned_resources;

  function primary_text (dialog_mode : Mode) return String is
  begin
    case dialog_mode is
      when Open_File        => return "Open";
      when Save_File        => return "Save";
      when Select_Directory => return "Select";
    end case;
  end primary_text;

  function dialog_title (dialog_mode : Mode) return String is
  begin
    case dialog_mode is
      when Open_File        => return "Open File";
      when Save_File        => return "Save File";
      when Select_Directory => return "Select Directory";
    end case;
  end dialog_title;

  function create_internal
    (parent            : in out Guiyom.Widget.Window.Handle;
     dialog_mode       : Mode;
     initial_directory : State.Native_Path;
     display_location  : String;
     initial_items     : State.Batch;
     native_filesystem : Boolean;
     completion        : not null Completion_Handler;
     user_data         : System.Address := System.NULL_ADDRESS)
  return Guiyom.Widget.Window.Handle
  is
    self          : Object_Access := null;
    dialog        : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root_attached : Boolean := False;

    procedure attach_owned
      (parent_widget : in out Guiyom.Widget.Object'class;
       child         : not null Guiyom.Widget.Widget_Access)
    is
      owned : Guiyom.Widget.Widget_Access := child;
    begin
      parent_widget.add_child (child);
    exception
      when others =>
        Guiyom.Widget.destroy (owned);
        raise;
    end attach_owned;

    procedure rollback is
      failed : Boolean := False;
    begin
      if not dialog.is_null then
        begin
          Guiyom.Widget.Window.destroy (dialog);
        exception
          when others =>
            failed := True;
        end;
      end if;

      if self /= null and then not root_attached then
        declare
          root_widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(self);
        begin
          Guiyom.Widget.destroy (root_widget);
          self := null;
        exception
          when others =>
            failed := True;
        end;
      end if;

      if failed then
        raise Program_Error with
          "Guiyom.Widget.File_Dialog: creation rollback failed";
      end if;
    end rollback;
  begin
    if State.is_empty (initial_directory) then
      raise Constraint_Error with
        "Guiyom.Widget.File_Dialog: initial directory must not be empty";
    elsif display_location'Length = 0 or else
          not is_valid_utf8 (display_location)
    then
      raise Constraint_Error with
        "Guiyom.Widget.File_Dialog: display location must be nonempty UTF-8";
    end if;

    self := new Object;
    self.set_visible (True);
    self.set_spacing (10);
    self.set_padding ((left => 12, top => 12, right => 12, bottom => 12));
    self.dialog_mode     := dialog_mode;
    self.completion      := completion;
    self.completion_data := user_data;
    self.native_filesystem_enabled := native_filesystem;
    self.display_location := UString.To_Unbounded_String (display_location);
    self.adapter.owner   := self;

    State.initialize (self.state, initial_directory);
    self.state_initialized := True;
    if native_filesystem then
      declare
        parent_status : FS.Status;
      begin
        FS.parent_path
          (initial_directory,
           self.parent_available,
           self.parent_directory,
           parent_status);
        if parent_status /= FS.Success then
          raise Constraint_Error with
            "Guiyom.Widget.File_Dialog: native initial directory is invalid";
        end if;
        if self.parent_available then
          self.parent_location := UString.To_Unbounded_String
            (FS.display_text (self.parent_directory));
        end if;
      end;
    elsif State.apply_batch
      (self.state,
       State.current_generation (self.state),
       initial_items,
       complete => True) /= State.Applied
    then
      raise Program_Error with
        "Guiyom.Widget.File_Dialog: deterministic initial listing was rejected";
    end if;

    declare
      location_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
        Guiyom.Widget.Layout.Row.create;
      location_widget : constant Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(location_row);
    begin
      attach_owned (self.all, location_widget);
      location_row.set_spacing (8);

      self.up_button := Guiyom.Widget.Button.create ("Up");
      self.up_button.set_click_handler
        (on_up_clicked'access);
      self.up_button.set_visible (self.parent_available);
      attach_owned
        (location_row.all, Guiyom.Widget.Widget_Access(self.up_button));

      self.location_label := Guiyom.Widget.Label.create (display_location);
      self.location_label.set_hit_test_enabled (False);
      attach_owned
        (location_row.all, Guiyom.Widget.Widget_Access(self.location_label));
      location_row.set_child_grow_weight
        (Guiyom.Widget.Widget_Access(self.location_label), 1);
    end;

    self.list := new Directory_List;
    Guiyom.Widget.List_View.initialize
      (self.list.all, self.adapter'unchecked_access, item_height => ITEM_HEIGHT);
    attach_owned (self.all, Guiyom.Widget.Widget_Access(self.list));
    self.set_child_grow_weight (Guiyom.Widget.Widget_Access(self.list), 1);

    if dialog_mode = Save_File then
      self.filename_field := Guiyom.Widget.Text_Field.create;
      self.filename_field.set_placeholder_text ("File name");
      attach_owned
        (self.all, Guiyom.Widget.Widget_Access(self.filename_field));
    end if;

    self.feedback_label := Guiyom.Widget.Label.create ("");
    self.feedback_label.set_hit_test_enabled (False);
    self.feedback_label.set_visible (False);
    attach_owned
      (self.all, Guiyom.Widget.Widget_Access(self.feedback_label));

    declare
      action_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
        Guiyom.Widget.Layout.Row.create;
      spacer : constant Guiyom.Widget.Label.Label_Access :=
        Guiyom.Widget.Label.create ("");
    begin
      attach_owned (self.all, Guiyom.Widget.Widget_Access(action_row));
      action_row.set_spacing (8);

      spacer.set_hit_test_enabled (False);
      attach_owned (action_row.all, Guiyom.Widget.Widget_Access(spacer));
      action_row.set_child_grow_weight (Guiyom.Widget.Widget_Access(spacer), 1);

      self.cancel_button := Guiyom.Widget.Button.create ("Cancel");
      self.cancel_button.set_click_handler
        (on_cancel_clicked'access);
      attach_owned
        (action_row.all, Guiyom.Widget.Widget_Access(self.cancel_button));

      self.primary_button := Guiyom.Widget.Button.create (primary_text (dialog_mode));
      self.primary_button.set_click_handler
        (on_primary_clicked'access);
      attach_owned
        (action_row.all, Guiyom.Widget.Widget_Access(self.primary_button));
    end;

    dialog := Guiyom.Widget.Dialog.create
      (parent       => parent,
       title        => dialog_title (dialog_mode),
       initial_size => INITIAL_SIZE);
    dialog.add_child (Guiyom.Widget.Widget_Access(self));
    root_attached := True;
    self.session := dialog.get_session;

    dialog.add_listener
      (Guiyom.Events.Window_Close,
       on_window_close'access);

    if dialog_mode = Save_File then
      dialog.request_widget_focus
        (Guiyom.Widget.Widget_Access(self.filename_field));
    else
      dialog.request_widget_focus (Guiyom.Widget.Widget_Access(self.list));
    end if;
    dialog.set_visible (True);
    if native_filesystem then
      set_feedback (self, "Loading directory...");
      ensure_native_listing_work (self);
    end if;
    return dialog;
  exception
    when others =>
      rollback;
      raise;
  end create_internal;

  function create_deterministic
    (parent            : in out Guiyom.Widget.Window.Handle;
     dialog_mode       : Mode;
     initial_directory : State.Native_Path;
     display_location  : String;
     initial_items     : State.Batch;
     completion        : not null Completion_Handler;
     user_data         : System.Address := System.NULL_ADDRESS)
  return Guiyom.Widget.Window.Handle is
  begin
    return create_internal
      (parent            => parent,
       dialog_mode       => dialog_mode,
       initial_directory => initial_directory,
       display_location  => display_location,
       initial_items     => initial_items,
       native_filesystem => False,
       completion        => completion,
       user_data         => user_data);
  end create_deterministic;

  function create
    (parent            : in out Guiyom.Widget.Window.Handle;
     dialog_mode       : Mode;
     initial_directory : Native_Path;
     completion        : not null Completion_Handler;
     user_data         : System.Address := System.NULL_ADDRESS)
  return Guiyom.Widget.Window.Handle
  is
    empty_items : State.Batch;
    location    : constant String := FS.display_text (initial_directory.value);
  begin
    return create_internal
      (parent            => parent,
       dialog_mode       => dialog_mode,
       initial_directory => initial_directory.value,
       display_location  => location,
       initial_items     => empty_items,
       native_filesystem => True,
       completion        => completion,
       user_data         => user_data);
  end create;

end Guiyom.Widget.File_Dialog;
