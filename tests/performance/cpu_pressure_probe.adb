-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Real raster allocation component; no native presentation.
with Ada.Text_IO;
with Ada.Real_Time;
with Ada.Exceptions;
with Clair.Status;
with Guiyom;
with Guiyom.Display;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Display.Raster_Budget;
with Guiyom.Protocol.Window_Control;
with Guiyom.Raster_Allocation;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Render_Commands;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Interfaces;

procedure Cpu_Pressure_Probe is
   use type Clair.Status.Code;
   use type Ada.Real_Time.Time;
   use type Guiyom.Window_Handle;
   use type Guiyom.Raster_Allocation_Byte_Count;
   use type Guiyom.Renderer.Render_Target_Generation;
   use type Guiyom.Frame_Index;
   package Pool renames Guiyom.Display.Resource_Pool.Tester;
   package Fixture renames Guiyom.Rendering_Profile.Skia.Test_Fixture;
   package Commands renames Guiyom.Render_Commands;
   Owner : Fixture.Context;
   Profile : Guiyom.Rendering_Profile.Profile_Lease;
   Factory : Guiyom.Renderer_Factory.Factory_Access;
   Context : Pool.Context;
   Budget : aliased Guiyom.Raster_Allocation.Budget_Control;
   Waiter : aliased Guiyom.Raster_Allocation.Waiter;
   Budget_Live : Boolean := False;
   Handles : array (1 .. 3) of Guiyom.Window_Handle :=
     [others => Guiyom.NULL_WINDOW_HANDLE];
   Leases : array (1 .. 3) of Guiyom.Display.Resource_Lease;
   Batch : Commands.Batch;
   Owner_Live, Cleanup_Attempted : Boolean := False;
   Ready : Boolean := False;
   Destruction_Uncertain : Boolean := False;
   Before_Generation : Guiyom.Renderer.Render_Target_Generation;
   Generation : Guiyom.Renderer.Render_Target_Generation;
   Exact : constant Guiyom.Raster_Allocation_Byte_Count := 2_560_000;
   Grown : constant Guiyom.Raster_Allocation_Byte_Count := 2_566_400;
   Cycles : constant := 100;
   type Samples is array (1 .. Cycles) of Duration;
   Times : Samples;
   Started : Ada.Real_Time.Time;

   procedure Check (Condition : Boolean; Message : String) is
   begin
      if not Condition then raise Program_Error with Message; end if;
   end Check;
   procedure Okay (Status : Clair.Status.Code) is
   begin Check (Status = Clair.Status.OK, "Provider operation failed"); end Okay;
   procedure Ledger
     (Bytes : Guiyom.Raster_Allocation_Byte_Count;
      Waiting, Granted : Natural := 0)
   is
      State : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
        Pool.raster_budget_snapshot_for_test (Context);
   begin
      Check (State.active and then State.capacity_bytes = Exact * 2 and then
             State.reserved_bytes = Bytes and then State.waiter_count = Waiting
             and then State.granted_waiter_count = Granted,
             "Unexpected aggregate reservation/waiter state");
   end Ledger;
   procedure Resize (Index : Positive; Width, Height : Positive) is
   begin
      Guiyom.Display.resize_renderer_if_needed
        (Leases (Index), Width, Height, Ready);
      Check (Ready, "Renderer resize did not settle");
   end Resize;
   procedure Draw (Index : Guiyom.Frame_Index) is
   begin
      Guiyom.Display.draw_renderer_batch (Leases (1), Batch, Index, Generation);
      Check (Generation /= Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
        and then Generation =
          Pool.current_render_target_generation_for_test (Context, Handles (1)),
        "Raster target generation did not complete");
   end Draw;
   procedure Reject (Index : Positive; Width, Height : Positive) is
      Rejected : Boolean := False;
   begin
      begin
         Resize (Index, Width, Height);
      exception
         when Guiyom.Raster_Allocation.Budget_Exhausted => Rejected := True;
      end;
      Check (Rejected, "Expected capacity rejection");
   end Reject;
   procedure Free (Index : Positive) is
   begin
      Check (not Destruction_Uncertain, "Destructive ownership is uncertain");
      Destruction_Uncertain := True;
      Guiyom.Display.free_renderer (Leases (Index));
      Destruction_Uncertain := False;
   end Free;
   procedure Cleanup is
   begin
      Check (not Cleanup_Attempted, "Cleanup must not be retried");
      Cleanup_Attempted := True;
      Check (not Destruction_Uncertain, "Retaining owners after uncertain destruction");
      Commands.clear (Batch);
      if Budget_Live then
         Guiyom.Raster_Allocation.cancel_wait (Budget'Unchecked_Access, Waiter);
      end if;
      -- A failed destructive operation leaves its exact Context/Profile owner
      -- alive; never free dependent ownership or retry an ambiguous release.
      for I in Leases'Range loop
         if Guiyom.Display.is_valid (Leases (I)) then
            Free (I);
            Guiyom.Display.release (Leases (I));
         end if;
      end loop;
      for I in Handles'Range loop
         if Handles (I) /= Guiyom.NULL_WINDOW_HANDLE then
            Context.invalidate_handle (Handles (I));
            Context.confirm_destruction
              (Handles (I), Guiyom.Protocol.Window_Control.Control_Revision (20 + I));
            Handles (I) := Guiyom.NULL_WINDOW_HANDLE;
         end if;
      end loop;
      Context.purge_deferred_resources;
      if Budget_Live then
         Ledger (0);
         Guiyom.Raster_Allocation.deactivate (Budget);
         Budget_Live := False;
      end if;
      if Guiyom.Rendering_Profile.is_active (Profile) then
         Okay (Guiyom.Rendering_Profile.release (Profile));
      end if;
      if Owner_Live then Okay (Fixture.finalize (Owner)); Owner_Live := False; end if;
      Check (Fixture.is_empty (Owner), "Profile resources did not settle");
   end Cleanup;
begin
   Okay (Fixture.initialize (Owner)); Owner_Live := True;
   Okay (Guiyom.Rendering_Profile.acquire (Fixture.get_profile (Owner).all, Profile));
   Factory := Guiyom.Renderer_Factory.from_provider
     (Guiyom.Rendering_Profile.get_graphics_provider (Profile));
   Guiyom.Raster_Allocation.activate (Budget, Exact * 2);
   Budget_Live := True;
   Guiyom.Display.Raster_Budget.bind
     (Context, Budget'Unchecked_Access, Waiter'Unchecked_Access);
   Context.bind_renderer_factory (Factory);
   for I in Handles'Range loop
      Pool.prepare_resource (Context, Handles (I), width => 400, height => 400);
      Context.acquire_resource_lease (Handles (I), Leases (I));
   end loop;
   Batch.commands.append (Commands.Command'
     (action => Commands.Clear, clear_color => Guiyom.COLOR_WHITE));

   for Cycle in Times'Range loop
      Started := Ada.Real_Time.Clock;
      Resize (1, 400, 400);
      Resize (2, 400, 400);
      Ledger (Exact * 2);
      Reject (3, 400, 400);
      Ledger (Exact * 2, Waiting => 1);
      Free (2);
      Ledger (Exact * 2, Granted => 1);
      Resize (3, 400, 400);
      Ledger (Exact * 2);
      Before_Generation :=
        Pool.current_render_target_generation_for_test (Context, Handles (1));
      Reject (1, 401, 400);
      Check (Pool.current_render_target_generation_for_test (Context, Handles (1)) = Before_Generation
        and then Pool.renderer_reserved_bytes_for_test (Context, Handles (1)) = Exact,
             "Rejected resize changed reservation");
      Ledger (Exact * 2, Waiting => 1);
      Free (3);
      Ledger (Grown, Granted => 1);
      Resize (1, 401, 400);
      Ledger (Grown);
      for Index in Guiyom.Frame_Index loop Draw (Index); end loop;
      Resize (1, 200, 200);
      Ledger (Grown);
      Draw (0);
      Ledger (2_084_800);
      Resize (1, 300, 300);
      Ledger (2_284_800);
      Resize (1, 200, 200);
      Ledger (2_284_800);
      for Index in Guiyom.Frame_Index loop
         if Index /= 0 then Draw (Index); end if;
      end loop;
      Ledger (640_000);
      Resize (3, 400, 400);
      Ledger (3_200_000);
      Free (1);
      Free (3);
      Ledger (0);
      Times (Cycle) := Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - Started);
   end loop;
   -- Untimed cancellation observations: no sleeping worker or Session shutdown.
   Resize (1, 400, 400); Resize (2, 400, 400);
   Reject (3, 400, 400); Ledger (Exact * 2, Waiting => 1);
   Guiyom.Raster_Allocation.cancel_wait (Budget'Unchecked_Access, Waiter);
   Ledger (Exact * 2);
   Check (not Guiyom.Raster_Allocation.wait_for_capacity
     (Budget'Unchecked_Access, Waiter), "Cancelled queued request was granted");
   Free (1); Free (2); Ledger (0);
   Resize (1, 400, 400); Resize (2, 400, 400);
   Reject (3, 400, 400); Free (2); Ledger (Exact * 2, Granted => 1);
   Guiyom.Raster_Allocation.cancel_wait (Budget'Unchecked_Access, Waiter);
   Ledger (Exact);
   Check (not Guiyom.Raster_Allocation.wait_for_capacity
     (Budget'Unchecked_Access, Waiter), "Cancelled provisional grant survived");
   Free (1); Ledger (0);
   Check (Pool.raster_budget_snapshot_for_test (Context).rejection_count =
            Interfaces.Unsigned_64 (Cycles * 2 + 2),
          "Wrong rejection history");
   Cleanup;
   Ada.Text_IO.Put_Line ("CAPACITY_BYTES,5120000");
   Ada.Text_IO.Put_Line ("CYCLES," & Cycles'Image);
   Ada.Text_IO.Put_Line ("REJECTIONS," & Integer'Image (Cycles * 2 + 2));
   Ada.Text_IO.Put_Line ("CANCELLATION_CASES,2");
   Ada.Text_IO.Put_Line ("FINAL_RESERVED_BYTES,0");
   Ada.Text_IO.Put_Line ("FINAL_WAITERS,0");
   Ada.Text_IO.Put_Line ("FINAL_GRANTS,0");
   for I in Times'Range loop
      Ada.Text_IO.Put_Line ("CYCLE_SECONDS," & I'Image & "," & Times (I)'Image);
   end loop;
   Ada.Text_IO.Put_Line ("CLEANUP,OK");
exception
   when E : others =>
      declare
         Original : Ada.Exceptions.Exception_Occurrence;
      begin
         Ada.Exceptions.Save_Occurrence (Original, E);
         if not Cleanup_Attempted then
            begin Cleanup;
            exception
               when C : others =>
                  Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
                    "CLEANUP_FAILURE," & Ada.Exceptions.Exception_Information (C));
            end;
         end if;
         Ada.Exceptions.Reraise_Occurrence (Original);
      end;
end Cpu_Pressure_Probe;
