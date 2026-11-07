-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Session-local cooperative executor observations, not native cancellation.
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;

package body Cpu_Blocking_Workload is
   use type Ada.Real_Time.Time;
   use type Clair.Status.Code;
   use type Guiyom.Session_Internals.Blocking_Work_Item_Access;
   Cycles : constant := 50;
   type Counts is array (1 .. 11) of Natural;
   protected type Gate is
      procedure Step (Identity : Positive);
      procedure Finish;
      procedure Cancel;
      procedure Release_All;
      entry Wait_Release;
      function Steps return Natural;
      function Completed return Natural;
      function Cancelled return Natural;
      function Fair return Boolean;
   private
      Released : Boolean := False;
      Total, Completions, Cancellations : Natural := 0;
      Seen : Counts := [others => 0];
      Unrelated, Fair_Repeat, Unfair_Repeat : Boolean := False;
   end Gate;
   protected body Gate is
      procedure Step (Identity : Positive) is
      begin
         Total := Total + 1; Seen (Identity) := Seen (Identity) + 1;
         if Identity > 2 then Unrelated := True;
         elsif Seen (Identity) > 1 then
            if Unrelated then Fair_Repeat := True; else Unfair_Repeat := True; end if;
         end if;
      end Step;
      procedure Finish is begin Completions := Completions + 1; end Finish;
      procedure Cancel is begin Cancellations := Cancellations + 1; end Cancel;
      procedure Release_All is begin Released := True; end Release_All;
      entry Wait_Release when Released is begin null; end Wait_Release;
      function Steps return Natural is (Total);
      function Completed return Natural is (Completions);
      function Cancelled return Natural is (Cancellations);
      function Fair return Boolean is (Fair_Repeat and then not Unfair_Repeat);
   end Gate;
   type Work is new Guiyom.Session_Internals.Blocking_Work_Item with record
      Observation : access Gate;
      Identity : Positive;
      Remaining : Natural;
   end record;
   overriding procedure run_blocking (Self : in out Work);
   overriding procedure query_blocking_continuation (Self : Work; Pending : in out Boolean);
   overriding procedure cancel_blocking_continuation (Self : in out Work);
   overriding procedure run_blocking (Self : in out Work) is
   begin
      Self.Observation.Step (Self.Identity);
      Self.Observation.Wait_Release;
      Self.Remaining := Self.Remaining - 1;
      if Self.Remaining = 0 then Self.Observation.Finish; end if;
   end run_blocking;
   overriding procedure query_blocking_continuation (Self : Work; Pending : in out Boolean) is
   begin Pending := Self.Remaining /= 0; end query_blocking_continuation;
   overriding procedure cancel_blocking_continuation (Self : in out Work) is
   begin
      if Self.Remaining /= 0 then Self.Observation.Cancel; Self.Remaining := 0; end if;
   end cancel_blocking_continuation;
   procedure Free is new Ada.Unchecked_Deallocation
     (Guiyom.Session_Internals.Blocking_Work_Item'Class,
      Guiyom.Session_Internals.Blocking_Work_Item_Access);
   procedure Check (Okay : Boolean; Message : String) is
   begin if not Okay then raise Program_Error with Message; end if; end Check;
   procedure Submit
     (Session : in out Guiyom.Session.Context; Observation : aliased in out Gate;
      Identity, Steps : Positive; Expected_Accepted : Boolean)
   is
      Item : Guiyom.Session_Internals.Blocking_Work_Item_Access :=
        new Work'(Observation => Observation'Unchecked_Access,
                  Identity => Identity, Remaining => Steps);
      Accepted : Boolean := False;
      Status : Clair.Status.Code;
      Free_Attempted : Boolean := False;
   begin
      Status := Guiyom.Session.Widget_Bridge.submit_blocking_work (Session, Item, Accepted);
      Check (Status = Clair.Status.OK and then Accepted = Expected_Accepted
        and then (if Accepted then Item = null else Item /= null),
        "Admission or exact ownership mismatch");
      if Item /= null then Free_Attempted := True; Free (Item); end if;
   exception
      when E : others =>
         declare Saved : Ada.Exceptions.Exception_Occurrence;
         begin
            Ada.Exceptions.Save_Occurrence (Saved, E);
            if Item /= null and then not Free_Attempted then
               Free_Attempted := True;
               begin Free (Item);
               exception when C : others =>
                  Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
                    "CLEANUP_FAILURE," & Ada.Exceptions.Exception_Information (C));
               end;
            end if;
            Ada.Exceptions.Reraise_Occurrence (Saved);
         end;
   end Submit;
   protected type Final_State is
      procedure Start;
      procedure Finish;
      procedure Fail (E : Ada.Exceptions.Exception_Occurrence);
      procedure Reraise_If_Failed;
      procedure Require_Pending;
      function Done return Boolean;
      function Seconds return Duration;
   private
      Is_Done, Failed : Boolean := False;
      Began, Ended : Ada.Real_Time.Time;
      Failure : Ada.Exceptions.Exception_Occurrence;
   end Final_State;
   protected body Final_State is
      procedure Start is begin Began := Ada.Real_Time.Clock; end Start;
      procedure Finish is begin Ended := Ada.Real_Time.Clock; Is_Done := True; end Finish;
      procedure Fail (E : Ada.Exceptions.Exception_Occurrence) is
      begin
         Ada.Exceptions.Save_Occurrence (Failure, E);
         Failed := True; Ended := Ada.Real_Time.Clock; Is_Done := True;
      end Fail;
      procedure Reraise_If_Failed is
      begin if Failed then Ada.Exceptions.Reraise_Occurrence (Failure); end if; end Reraise_If_Failed;
      procedure Require_Pending is
      begin
         if Failed then Ada.Exceptions.Reraise_Occurrence (Failure);
         elsif Is_Done then
            raise Program_Error with "Finalizer finished before cooperative release";
         end if;
      end Require_Pending;
      function Done return Boolean is (Is_Done);
      function Seconds return Duration is (Ada.Real_Time.To_Duration (Ended - Began));
   end Final_State;
   task type Finalizer (Session : access Guiyom.Session.Context; State : access Final_State);
   task body Finalizer is
   begin
      State.Start;
      Guiyom.Session.Reference_Runtime_Fixture.finalize (Session.all);
      State.Finish;
   exception when E : others => State.Fail (E);
   end Finalizer;
   type Series is array (1 .. Cycles) of Duration;
   Setup, Saturated, Finalize_Time, Release_To_Return : Series;

   procedure Scenario (Cycle : Positive; Shutdown : Boolean) is
      Session : aliased Guiyom.Session.Context;
      Observation : aliased Gate;
      State : aliased Final_State;
      Initialized, Finalization_Attempted : Boolean := False;
      Started, Released : Ada.Real_Time.Time;
   begin
      Started := Ada.Real_Time.Clock;
      Guiyom.Session.Reference_Runtime_Fixture.initialize (Session);
      Initialized := True;
      if not Shutdown then Setup (Cycle) := Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - Started); end if;
      for Identity in 1 .. 2 loop
         Submit (Session, Observation, Identity, (if Shutdown then 10_000 else 3), True);
      end loop;
      for Attempt in 1 .. 2000 loop
         exit when Observation.Steps = 2;
         delay 0.001;
      end loop;
      Check (Observation.Steps = 2, "Both active workers must reach the pause");
      if Shutdown then
         Finalization_Attempted := True;
         declare
            Worker : Finalizer (Session'Access, State'Access);
            pragma Unreferenced (Worker);
         begin
            for Attempt in 1 .. 2000 loop
               exit when State.Done or else
                 not Guiyom.Session.Tester.blocking_work_is_accepting_for_test (Session);
               delay 0.001;
            end loop;
            State.Require_Pending;
            Check (not Guiyom.Session.Tester.blocking_work_is_accepting_for_test (Session),
                   "Shutdown must close admission before cooperative release");
            Released := Ada.Real_Time.Clock;
            Observation.Release_All;
            for Attempt in 1 .. 5000 loop
               exit when State.Done;
               delay 0.001;
            end loop;
            Check (State.Done, "Finalizer did not complete in observation interval");
         exception
            when others =>
               -- This runs before dependent-task implicit join.
               Observation.Release_All;
               raise;
         end;
         Initialized := False;
         State.Reraise_If_Failed;
         Finalize_Time (Cycle) := State.Seconds;
         Release_To_Return (Cycle) := Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - Released);
         Check (Observation.Steps = 2 and then Observation.Completed = 0
           and then Observation.Cancelled = 2 and then Guiyom.Session.is_closed (Session),
           "Shutdown cancellation/closed state mismatch");
      else
         for Identity in 3 .. 10 loop Submit (Session, Observation, Identity, 1, True); end loop;
         Submit (Session, Observation, 11, 1, False);
         Started := Ada.Real_Time.Clock;
         Observation.Release_All;
         for Attempt in 1 .. 5000 loop
            exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test (Session);
            delay 0.001;
         end loop;
         Check (Guiyom.Session.Tester.blocking_work_is_idle_for_test (Session)
           and then Observation.Steps = 14 and then Observation.Completed = 10
           and then Observation.Cancelled = 0 and then Observation.Fair,
           "Saturated continuation progress mismatch");
         Saturated (Cycle) := Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - Started);
         Finalization_Attempted := True;
         Guiyom.Session.Reference_Runtime_Fixture.finalize (Session);
         Initialized := False;
         Check (Guiyom.Session.is_closed (Session), "Saturation fixture did not close");
      end if;
   exception
      when E : others =>
         declare Saved : Ada.Exceptions.Exception_Occurrence;
         begin
            Ada.Exceptions.Save_Occurrence (Saved, E);
            Observation.Release_All;
            if Initialized and then not Finalization_Attempted then
               Finalization_Attempted := True;
               begin Guiyom.Session.Reference_Runtime_Fixture.finalize (Session);
               exception when C : others =>
                  Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
                    "CLEANUP_FAILURE," & Ada.Exceptions.Exception_Information (C));
               end;
            end if;
            Ada.Exceptions.Reraise_Occurrence (Saved);
         end;
   end Scenario;
procedure Run is
begin
   for Cycle in 1 .. Cycles loop Scenario (Cycle, False); Scenario (Cycle, True); end loop;
   Ada.Text_IO.Put_Line ("CYCLES,50");
   Ada.Text_IO.Put_Line ("SATURATION_ACTIVE,2");
   Ada.Text_IO.Put_Line ("SATURATION_PENDING,8");
   Ada.Text_IO.Put_Line ("REJECTED_OWNERSHIP_PRESERVED,50");
   Ada.Text_IO.Put_Line ("SATURATION_STEPS,700");
   Ada.Text_IO.Put_Line ("SATURATION_COMPLETIONS,500");
   Ada.Text_IO.Put_Line ("SHUTDOWN_CANCELLATIONS,100");
   Ada.Text_IO.Put_Line ("FINAL_SESSIONS_CLOSED,100");
   for Cycle in 1 .. Cycles loop
      Ada.Text_IO.Put_Line ("SETUP_SECONDS," & Cycle'Image & "," & Setup (Cycle)'Image);
      Ada.Text_IO.Put_Line ("SATURATION_SECONDS," & Cycle'Image & "," & Saturated (Cycle)'Image);
      Ada.Text_IO.Put_Line ("FINALIZE_SECONDS," & Cycle'Image & "," & Finalize_Time (Cycle)'Image);
      Ada.Text_IO.Put_Line ("RELEASE_TO_RETURN_SECONDS," & Cycle'Image & "," & Release_To_Return (Cycle)'Image);
   end loop;
   Ada.Text_IO.Put_Line ("CLEANUP,OK");
end Run;
end Cpu_Blocking_Workload;
