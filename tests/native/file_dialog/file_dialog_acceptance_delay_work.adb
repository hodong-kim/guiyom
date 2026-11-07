-- ============================================================================
-- file_dialog_acceptance_delay_work.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;

package body File_Dialog_Acceptance_Delay_Work is

  package Session_Internal renames Guiyom.Session_Internals;

  use type Clair.Status.Code;
  use type Session_Internal.Blocking_Work_Item_Access;

  type Delay_Work is new Session_Internal.Blocking_Work_Item with record
    span : Duration := 0.0;
  end record;

  overriding procedure run_blocking (self : in out Delay_Work) is
  begin
    delay self.span;
  end run_blocking;

  procedure Free_Blocking_Work is new Ada.Unchecked_Deallocation
    (Object => Session_Internal.Blocking_Work_Item'Class,
     Name   => Session_Internal.Blocking_Work_Item_Access);

  procedure occupy_pair
    (session : in out Guiyom.Session.Context;
     span    : Duration) is
  begin
    for worker in 1 .. 2 loop
      pragma Unreferenced (worker);
      declare
        item : Session_Internal.Blocking_Work_Item_Access :=
          new Delay_Work'(span => span);
        accepted : Boolean := False;
        result : Clair.Status.Code;
      begin
        result := Guiyom.Session.Widget_Bridge.submit_blocking_work
          (session, item, accepted);
        if result /= Clair.Status.OK or else not accepted then
          if item /= null then
            Free_Blocking_Work (item);
          end if;
          raise Program_Error with
            "File Dialog acceptance could not occupy blocking workers: " &
            result'image;
        end if;
      exception
        when others =>
          if item /= null then
            Free_Blocking_Work (item);
          end if;
          raise;
      end;
    end loop;
  end occupy_pair;

end File_Dialog_Acceptance_Delay_Work;
