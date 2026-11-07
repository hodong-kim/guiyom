-- ============================================================================
-- guiyom-renderer-backend.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Text_IO;
with Ada.Exceptions;
with Ada.Unchecked_Conversion;
with Ada.Unchecked_Deallocation;
with Guiyom.Raster_Allocation;

package body Guiyom.Renderer.Backend is

  use type System.Address;

  task type Render_Task
    (ctx : not null access Guiyom.Renderer.Context) is
    entry start;
    entry stop;
  end Render_Task;
  type Render_Task_Access is access all Render_Task;

  task body Render_Task is
    current_idx : Guiyom.Frame_Index;
    should_exit : Boolean := False;
    handoff_released : Boolean;
    handoff_target   : Guiyom.Window_Handle;
  begin
    accept start;
    loop
      Guiyom.Renderer.wait_new_frame
        (ctx.all,
         current_idx,
         should_exit,
         handoff_released,
         handoff_target);
      exit when should_exit;

      if handoff_released and then ctx.handoff_available /= null then
        begin
          ctx.handoff_available
            (ctx.delegate.user_data, handoff_target);
        exception
          when e : others =>
            Ada.Text_IO.put_line
              ("Renderer backend handoff notification failed: " &
               Ada.Exceptions.exception_information (e));
        end;
      end if;

      declare
        job : constant access constant Guiyom.Renderer.Render_Job
            := ctx.buffers(current_idx)'access;
      begin
        if job.target_handle = Guiyom.NULL_WINDOW_HANDLE or else
           ctx.delegate.render = null
        then
          goto Next_Job;
        end if;

        begin
          ctx.delegate.render
            (user_data     => ctx.delegate.user_data,
             handle        => job.target_handle,
             target_width  => job.target_width,
             target_height => job.target_height,
             configuration_revision => job.configuration_revision,
             batch         => job.batch'access,
             idx           => current_idx);
        exception
          when e : Guiyom.Raster_Allocation.Budget_Exhausted =>
            Ada.Text_IO.put_line
              ("Renderer raster allocation budget exhausted: " &
               Ada.Exceptions.exception_information (e));
          when e : others =>
            Ada.Text_IO.put_line
              ("Renderer backend panic during draw: " &
               Ada.Exceptions.exception_information (e));
        end;

        <<Next_Job>>
        null;
      exception
        when e : Storage_Error =>
          Ada.Text_IO.put_line
            ("Critical memory error in renderer backend: " &
             Ada.Exceptions.exception_information (e));
        when e : others =>
          Ada.Text_IO.put_line
            ("Renderer backend panic: " &
             Ada.Exceptions.exception_information (e));
      end;
    end loop;

    accept stop;
  end Render_Task;

  function to_addr is new Ada.Unchecked_Conversion
    (Render_Task_Access, System.Address);
  function to_ptr is new Ada.Unchecked_Conversion
    (System.Address, Render_Task_Access);

  function spawn_worker
    (context : not null access Guiyom.Renderer.Context)
  return System.Address
  is
    worker : constant Render_Task_Access := new Render_Task (context);
  begin
    worker.start;
    return to_addr (worker);
  end spawn_worker;

  procedure destroy_worker (worker_ptr : System.Address)
  is
    procedure free_task is new Ada.Unchecked_Deallocation
      (Render_Task, Render_Task_Access);
    worker : Render_Task_Access := to_ptr (worker_ptr);
  begin
    if worker /= null then
      worker.stop;
      free_task (worker);
    end if;
  end destroy_worker;

end Guiyom.Renderer.Backend;
