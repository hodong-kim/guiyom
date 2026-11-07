-- ============================================================================
-- guiyom-widget-file_dialog-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.File_Dialog_State;
with Guiyom.Widget.Button;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Window;
with System;

package Guiyom.Widget.File_Dialog.Tester is

  function create_deterministic_for_test
    (parent            : in out Guiyom.Widget.Window.Handle;
     dialog_mode       : Mode;
     initial_directory : Guiyom.File_Dialog_State.Native_Path;
     display_location  : String;
     initial_items     : Guiyom.File_Dialog_State.Batch;
     completion        : not null Completion_Handler;
     user_data         : System.Address := System.NULL_ADDRESS)
  return Guiyom.Widget.Window.Handle;

  function root_child_count_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Natural;

  function current_directory_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.File_Dialog_State.Native_Path;

  function listing_state_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.File_Dialog_State.Listing_State;

  function selected_index_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Natural;

  function entry_count_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Natural;

  function entry_label_for_test
    (dialog : Guiyom.Widget.Window.Handle;
     index  : Positive) return String;

  function entry_kind_for_test
    (dialog : Guiyom.Widget.Window.Handle;
     index  : Positive) return Guiyom.File_Dialog_State.Entry_Kind;

  function filesystem_work_in_flight_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean;

  function validation_work_in_flight_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean;

  function save_confirmation_active_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean;

  function parent_available_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean;

  procedure publish_current_batch_for_test
    (dialog   : Guiyom.Widget.Window.Handle;
     items    : Guiyom.File_Dialog_State.Batch;
     complete : Boolean;
     result   : out Guiyom.File_Dialog_State.Batch_Result);

  -- Every retained child returned below owns one retain_live barrier.  The
  -- caller releases it exactly once through Guiyom.Widget.release_live after
  -- use; the File Dialog remains the structural owner.
  function retain_list_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.List_View.List_View_Access;

  function retain_filename_field_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.Text_Field.Text_Field_Access;

  function retain_up_button_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.Button.Button_Access;

  function retain_cancel_button_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.Button.Button_Access;

  function retain_primary_button_for_test
    (dialog : Guiyom.Widget.Window.Handle)
  return Guiyom.Widget.Button.Button_Access;

  function feedback_visible_for_test
    (dialog : Guiyom.Widget.Window.Handle) return Boolean;

end Guiyom.Widget.File_Dialog.Tester;
