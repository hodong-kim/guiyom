-- ============================================================================
-- guiyom-widget-file_dialog-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window.Tester;

package body Guiyom.Widget.File_Dialog.Tester is

  package State renames Guiyom.File_Dialog_State;

  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Widget.Text_Field.Text_Field_Access;

  function create_deterministic_for_test
    (parent            : in out Guiyom.Widget.Window.Handle;
     dialog_mode       : Mode;
     initial_directory : Guiyom.File_Dialog_State.Native_Path;
     display_location  : String;
     initial_items     : Guiyom.File_Dialog_State.Batch;
     completion        : not null Completion_Handler;
     user_data         : System.Address := System.NULL_ADDRESS)
  return Guiyom.Widget.Window.Handle is
  begin
    return create_deterministic
      (parent            => parent,
       dialog_mode       => dialog_mode,
       initial_directory => initial_directory,
       display_location  => display_location,
       initial_items     => initial_items,
       completion        => completion,
       user_data         => user_data);
  end create_deterministic_for_test;

  procedure retain_root
    (dialog : Guiyom.Widget.Window.Handle;
     root   : out Object_Access;
     widget : out Guiyom.Widget.Widget_Access)
  is
  begin
    widget := Guiyom.Widget.Window.Tester.retain_widget_for_test (dialog);
    begin
      declare
        child : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
      begin
        Guiyom.Widget.release_live (widget);
        widget := child;
        root := Object_Access(child);
      end;
    exception
      when others =>
        if widget /= null then
          Guiyom.Widget.release_live (widget);
          widget := null;
        end if;
        raise;
    end;
  end retain_root;


  function root_child_count_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Natural
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Natural;
  begin
    retain_root (dialog, root, widget);
    result := Guiyom.Widget.Tester.child_count_for_test (root.all);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end root_child_count_for_test;

  function current_directory_for_test
    (dialog : Guiyom.Widget.Window.Handle) return State.Native_Path
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : State.Native_Path;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := State.current_directory (root.state);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end current_directory_for_test;

  function listing_state_for_test
    (dialog : Guiyom.Widget.Window.Handle) return State.Listing_State
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : State.Listing_State;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := State.get_listing_state (root.state);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end listing_state_for_test;

  function selected_index_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Natural
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Natural;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := State.selected_index (root.state);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end selected_index_for_test;

  function entry_count_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Natural
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Natural;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := State.entry_count (root.state);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end entry_count_for_test;

  function entry_label_for_test
    (dialog : Guiyom.Widget.Window.Handle;
     index  : Positive) return String
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Ada.Strings.Unbounded.Unbounded_String;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := Ada.Strings.Unbounded.To_Unbounded_String
        (State.entry_label_at (root.state, index));
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return Ada.Strings.Unbounded.To_String (result);
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end entry_label_for_test;

  function entry_kind_for_test
    (dialog : Guiyom.Widget.Window.Handle;
     index  : Positive) return State.Entry_Kind
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : State.Entry_Kind;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := State.entry_kind_at (root.state, index);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end entry_kind_for_test;

  function filesystem_work_in_flight_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Boolean;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := root.filesystem_work_in_flight;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end filesystem_work_in_flight_for_test;

  function validation_work_in_flight_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Boolean;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := root.validation_work_in_flight;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end validation_work_in_flight_for_test;

  function save_confirmation_active_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Boolean;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := root.save_confirmation_active;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end save_confirmation_active_for_test;

  function parent_available_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Boolean;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := root.parent_available;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end parent_available_for_test;

  procedure publish_current_batch_for_test
    (dialog   : Guiyom.Widget.Window.Handle;
     items    : State.Batch;
     complete : Boolean;
     result   : out State.Batch_Result)
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    list   : Directory_List_Access := null;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := State.apply_batch
        (root.state,
         State.current_generation (root.state),
         items,
         complete);
      list := root.list;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if list /= null then
      list.reload;
    end if;
    Guiyom.Widget.release_live (widget);
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end publish_current_batch_for_test;

  function retain_list_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.List_View.List_View_Access
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Directory_List_Access := null;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := root.list;
      if result = null or else
         not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(result))
      then
        raise Program_Error with
          "File Dialog test: List_View is not live";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return Guiyom.Widget.List_View.List_View_Access(result);
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end retain_list_for_test;

  function retain_filename_field_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.Text_Field.Text_Field_Access
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      result := root.filename_field;
      if result /= null and then
         not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(result))
      then
        raise Program_Error with
          "File Dialog test: filename field is not live";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end retain_filename_field_for_test;

  function retain_button
    (dialog : Guiyom.Widget.Window.Handle;
     which  : Positive) return Guiyom.Widget.Button.Button_Access
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    result : Guiyom.Widget.Button.Button_Access := null;
    token  : Guiyom.Widget.Lock_Token;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      case which is
        when 1 => result := root.up_button;
        when 2 => result := root.cancel_button;
        when 3 => result := root.primary_button;
        when others => raise Program_Error;
      end case;
      if result = null or else
         not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(result))
      then
        raise Program_Error with "File Dialog test: Button is not live";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end retain_button;

  function retain_up_button_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.Button.Button_Access is
  begin
    return retain_button (dialog, 1);
  end retain_up_button_for_test;

  function retain_cancel_button_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.Button.Button_Access is
  begin
    return retain_button (dialog, 2);
  end retain_cancel_button_for_test;

  function retain_primary_button_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.Button.Button_Access is
  begin
    return retain_button (dialog, 3);
  end retain_primary_button_for_test;

  function feedback_visible_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean
  is
    root   : Object_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    label  : Guiyom.Widget.Label.Label_Access := null;
    token  : Guiyom.Widget.Lock_Token;
    result : Boolean := False;
  begin
    retain_root (dialog, root, widget);
    root.acquire (token);
    begin
      label := root.feedback_label;
      if label /= null and then
         not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(label))
      then
        raise Program_Error with "File Dialog test: feedback Label is not live";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if label /= null then
      result := label.is_visible;
      Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(label));
      label := null;
    end if;
    Guiyom.Widget.release_live (widget);
    return result;
  exception
    when others =>
      if label /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(label));
      end if;
      if widget /= null then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end feedback_visible_for_test;

end Guiyom.Widget.File_Dialog.Tester;
