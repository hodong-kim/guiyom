-- ============================================================================
-- guiyom-widget-file_dialog.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Window;
with System;
private with Ada.Strings.Unbounded;
private with Guiyom.Adapters;
private with Guiyom.Events;
private with Guiyom.File_Dialog_State;
private with Guiyom.Session;
private with Interfaces;
private with Guiyom.Widget.Button;
private with Guiyom.Widget.Label;
private with Guiyom.Widget.Layout.Column;
private with Guiyom.Widget.List_View;
private with Guiyom.Widget.Text_Field;

package Guiyom.Widget.File_Dialog is

  type Mode is (Open_File, Save_File, Select_Directory);

  -- Lossless local-filesystem identity. POSIX paths retain exact non-NUL bytes;
  -- Windows paths retain exact non-NUL UTF-16 code units, including units that
  -- are not Unicode scalar values. Display text is never used to reconstruct a
  -- returned path.
  type Native_Path_Kind is (Posix_Bytes, Windows_UTF16);
  type Native_Path is private;

  -- Both constructors reject an empty value or an embedded NUL with
  -- Constraint_Error. They construct an identity value only; create additionally
  -- requires an absolute path of the native kind supported by the current target.
  function make_posix_path (bytes : String) return Native_Path;
  function make_windows_path (units : Wide_String) return Native_Path;

  function kind_of (path : Native_Path) return Native_Path_Kind;

  -- The kind-specific accessors raise Constraint_Error when used with the other
  -- native path kind.
  function posix_bytes_of (path : Native_Path) return String;
  function windows_units_of (path : Native_Path) return Wide_String;

  type Completion_Kind is (Accepted, Cancelled);
  type Completion (kind : Completion_Kind := Cancelled) is record
    case kind is
      when Accepted =>
        path : Native_Path;
      when Cancelled =>
        null;
    end case;
  end record;

  type Completion_Handler is access procedure
    (result    : Completion;
     user_data : System.Address);

  -- Creates and shows one modal Guiyom-rendered File Dialog. Directory and path
  -- metadata work is bounded and runs outside Widget/LCBS mutation authority. The
  -- returned Window Handle is non-owning and is valid only while the dialog is
  -- active. A terminal action retires the dialog Window before invoking
  -- completion, so every copied dialog Handle is stale when the callback begins.
  --
  -- After a successful return, exactly one Accepted or Cancelled completion is
  -- delivered for the dialog. Callback code and user_data remain caller-owned and
  -- must stay valid until that callback returns. No main-loop or UI-thread affinity
  -- is promised. Callback reentry remains subject to the ordinary ownership,
  -- lifecycle, and reentrancy contract of each invoked Guiyom operation.
  function create
    (parent            : in out Guiyom.Widget.Window.Handle;
     dialog_mode       : Mode;
     initial_directory : Native_Path;
     completion        : not null Completion_Handler;
     user_data         : System.Address := System.NULL_ADDRESS)
  return Guiyom.Widget.Window.Handle;

private

  -- The public value is a narrow facade over the already-proven internal path
  -- representation. This keeps enumeration state and budgets implementation-only
  -- without duplicating native path identity semantics.
  type Native_Path is record
    value : Guiyom.File_Dialog_State.Native_Path;
  end record;

  type Object;
  type Object_Access is access all Object;

  type Directory_Adapter is new Guiyom.Adapters.List_Adapter with record
    owner : Object_Access := null;
  end record;

  overriding procedure retain (self : in out Directory_Adapter);
  overriding procedure release (self : in out Directory_Adapter);
  overriding function get_item_count (self : Directory_Adapter) return Natural;
  overriding function create_widget (self : Directory_Adapter)
  return Guiyom.Widget.Widget_Access;
  overriding procedure bind_widget
    (self   : Directory_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive);

  type Directory_List is new Guiyom.Widget.List_View.Object with null record;
  type Directory_List_Access is access all Directory_List;

  type Native_Path_Validation_Kind is
    (Validate_Directory_Navigation,
     Validate_Open_Acceptance,
     Validate_Directory_Acceptance,
     Validate_Save_Candidate,
     Validate_Save_Replacement);

  overriding procedure on_selection_changed (self : in out Directory_List);
  overriding procedure on_item_activated
    (self  : in out Directory_List;
     index : Natural);
  overriding procedure on_key_press
    (self : in out Directory_List;
     ev   : access constant Guiyom.Events.Event);

  -- Deterministic composition seam retained only for white-box regression. It is
  -- intentionally private and therefore not part of the Ada SDK contract.
  function create_deterministic
    (parent            : in out Guiyom.Widget.Window.Handle;
     dialog_mode       : Mode;
     initial_directory : Guiyom.File_Dialog_State.Native_Path;
     display_location  : String;
     initial_items     : Guiyom.File_Dialog_State.Batch;
     completion        : not null Completion_Handler;
     user_data         : System.Address := System.NULL_ADDRESS)
  return Guiyom.Widget.Window.Handle;

  type Object is new Guiyom.Widget.Layout.Column.Object with record
    state             : Guiyom.File_Dialog_State.Context;
    state_initialized : Boolean := False;
    dialog_mode       : Mode := Open_File;
    terminal          : Boolean := False;
    completion        : Completion_Handler := null;
    completion_data   : System.Address := System.NULL_ADDRESS;

    native_filesystem_enabled : Boolean := False;
    filesystem_work_in_flight : Boolean := False;
    validation_work_in_flight : Boolean := False;
    validation_request_pending : Boolean := False;
    validation_revision : Interfaces.Unsigned_64 := 0;
    validation_generation : Guiyom.File_Dialog_State.Generation :=
      Guiyom.File_Dialog_State.NO_GENERATION;
    validation_path : Guiyom.File_Dialog_State.Native_Path;
    validation_kind : Native_Path_Validation_Kind :=
      Validate_Directory_Navigation;
    save_confirmation_active : Boolean := False;
    save_confirmation_generation : Guiyom.File_Dialog_State.Generation :=
      Guiyom.File_Dialog_State.NO_GENERATION;
    save_confirmation_path : Guiyom.File_Dialog_State.Native_Path;
    session : Guiyom.Session.Context_Access := null;

    display_location : Ada.Strings.Unbounded.Unbounded_String;
    parent_available : Boolean := False;
    parent_directory : Guiyom.File_Dialog_State.Native_Path;
    parent_location  : Ada.Strings.Unbounded.Unbounded_String;

    adapter        : aliased Directory_Adapter;
    list           : Directory_List_Access := null;
    location_label : Guiyom.Widget.Label.Label_Access := null;
    up_button      : Guiyom.Widget.Button.Button_Access := null;
    filename_field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    feedback_label : Guiyom.Widget.Label.Label_Access := null;
    cancel_button  : Guiyom.Widget.Button.Button_Access := null;
    primary_button : Guiyom.Widget.Button.Button_Access := null;
  end record;

  overriding procedure on_finalize_owned_resources (self : in out Object);

end Guiyom.Widget.File_Dialog;
