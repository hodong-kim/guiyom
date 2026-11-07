-- ============================================================================
-- guiyom-widget-dialog.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Session;

package body Guiyom.Widget.Dialog is

  procedure commit_modal_or_rollback
    (dialog : in out Guiyom.Widget.Window.Handle)
  is
  begin
    dialog.set_modal (True);
  exception
    when failure : others =>
      declare
        primary_error : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.save_occurrence (primary_error, failure);
        if not dialog.is_null then
          begin
            Guiyom.Widget.Window.destroy (dialog);
          exception
            when cleanup_error : others =>
              Ada.Exceptions.raise_exception
                (Ada.Exceptions.exception_identity (primary_error),
                 "Guiyom.Widget.Dialog: creation rollback failed; primary=" &
                 Ada.Exceptions.exception_name (primary_error) &
                 ", cleanup=" &
                 Ada.Exceptions.exception_name (cleanup_error));
          end;
        end if;
        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end commit_modal_or_rollback;

  function create
    (parent       : in out Guiyom.Widget.Window.Handle;
     title        : String;
     initial_size : Guiyom.Size) return Guiyom.Widget.Window.Handle
  is
    context       : Guiyom.Session.Context_Access;
    parent_handle : Guiyom.Window_Handle;
    pragma unreferenced (parent_handle);
    dialog        : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
  begin
    if title'length = 0 then
      raise Constraint_Error with
        "Guiyom.Widget.Dialog: title must not be empty";
    end if;

    -- Validation and delegated Window construction happen before this facade
    -- owns any rollback obligation. Window.create owns and cleans up its own
    -- construction transaction if it fails.
    parent_handle := parent.get_handle;
    context := parent.get_session;

    dialog := Guiyom.Widget.Window.create
      (context             => context,
       initial_client_size => initial_size,
       title               => title,
       transient_for       => parent);

    -- Dialog owns a Window only after Window.create returns successfully.
    -- Keep the Dialog-specific commit/rollback transaction in a separate
    -- subprogram so its cleanup scope matches that ownership boundary.
    commit_modal_or_rollback (dialog);
    return dialog;
  end create;

end Guiyom.Widget.Dialog;
