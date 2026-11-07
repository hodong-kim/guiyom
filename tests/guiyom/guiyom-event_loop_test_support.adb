-- ============================================================================
-- guiyom-event_loop_test_support.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with System.Address_To_Access_Conversions;
with Ada.Exceptions;
with Ada.Text_IO;
with GNAT.OS_Lib;

package body Guiyom.Event_Loop_Test_Support is

  use type Clair.Event_Loop.Context_Access;
  use type Clair.Status.Code;

  function unregister_or_fail_stop
    (source : in out Guiyom.Session.Event_Source.Context)
    return Clair.Status.Code
  is
    status : Clair.Status.Code;
    procedure stop (message : String) with No_Return;
    procedure stop (message : String) is
    begin
      begin
        Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
          "SESSION_EVENT_SOURCE_CLEANUP_FAIL_STOP: " & message);
        Ada.Text_IO.Flush (Ada.Text_IO.Standard_Error);
      exception when others => null; end;
      GNAT.OS_Lib.OS_Exit (1);
    end stop;
  begin
    status := Guiyom.Session.Event_Source.unregister (source);
    if status /= Clair.Status.OK then
      stop (status'Image);
    end if;
    return status;
  exception
    when error : others =>
      -- Formatting can allocate and fail too; it must not precede containment.
      begin
        Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
          "SESSION_EVENT_SOURCE_CLEANUP_FAIL_STOP: " &
          Ada.Exceptions.Exception_Information (error));
        Ada.Text_IO.Flush (Ada.Text_IO.Standard_Error);
      exception when others => null; end;
      GNAT.OS_Lib.OS_Exit (1);
  end unregister_or_fail_stop;


  package Stop_Context_Conversions is new
    System.Address_To_Access_Conversions (Stop_Context);
  subtype Stop_Context_Access is Stop_Context_Conversions.Object_Pointer;
  use type Stop_Context_Access;

  function stop_callback
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  is
    pragma unreferenced (source);
    state : constant Stop_Context_Access :=
      Stop_Context_Conversions.To_Pointer (context);
  begin
    if state = null or else state.main_loop = null then
      return Clair.Status.INVALID_STATE;
    end if;

    return Clair.Event_Loop.quit (state.main_loop.all);
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end stop_callback;

end Guiyom.Event_Loop_Test_Support;
