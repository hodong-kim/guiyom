with Guiyom.Display.Resource_Pool;
-- ============================================================================
-- guiyom-display-command_execution.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Guiyom.Display.Reconciliation;
with Guiyom.Protocol.Window_Control;
with System;

package body Guiyom.Display.Command_Execution is

  use type Guiyom.Display_Commands.Command_Access;
  use type System.Address;
  use type Guiyom.Window_Control.Position_Target_Kind;
  use type Guiyom.Window_Control.Position_Control_Revision;

  procedure apply_position
    (context : in out Guiyom.Display.Context'class;
     lease : Guiyom.Display.Resource_Lease;
     snapshot : Guiyom.Window_Control.Position_Control_Snapshot)
  is
    ready : Boolean;
  begin
    Guiyom.Protocol.Window_Control.validate (snapshot);
    if snapshot.target.present and then
       (Guiyom.Display.is_position_control_revision_newer (lease, snapshot.revision) or else
        (snapshot.target.value.kind = Guiyom.Window_Control.Anchored_Position and then
         Guiyom.Display.current_position_control_revision (lease) = snapshot.revision))
    then
      ready := context.apply_position_target (snapshot.handle, snapshot.target.value);
      Guiyom.Display.commit_position_control_revision (lease, snapshot.revision, ready, snapshot.target.value.kind);
    end if;
  end apply_position;

  procedure execute
    (command : not null access constant Guiyom.Display_Commands.Command;
     context : in out Guiyom.Display.Context'class)
  is
    creation_outcome : Guiyom.Display.Native_Creation_Outcome;
    pragma unreferenced (creation_outcome);
    lease : Guiyom.Display.Resource_Lease;
  begin
    case command.kind is
      when Guiyom.Display_Commands.Create_Window =>
        -- Null cannot name a previously admitted exact preparation. Preserve
        -- malformed-policy classification there, while a nonzero stale handle
        -- may be a legitimately queued prepared target after logical retirement.
        if command.create_window.handle = Guiyom.NULL_WINDOW_HANDLE and then
           not Guiyom.Display.supports_creation_policy
             (context.get_native_window_capabilities, command.create_window.policy)
        then
          raise Program_Error with
            "Guiyom.Display.Command_Execution: unsupported creation policy admitted";
        end if;
        context.acquire_resource_lease (command.create_window.handle, lease);
        if Guiyom.Display.is_valid (lease) then
          begin
            creation_outcome := context.ensure_window_created
              (handle              => command.create_window.handle,
               initial_client_size => command.create_window.initial_client_size,
               title               => Ada.Strings.Unbounded.to_string
                 (command.create_window.title),
               policy              => command.create_window.policy);
          exception
            when others =>
              Guiyom.Display.release (lease);
              raise;
          end;
          Guiyom.Display.release (lease);
        end if;

      when Guiyom.Display_Commands.Show_Window =>
        context.acquire_resource_lease (command.show_window.handle, lease);
        if Guiyom.Display.is_valid (lease) then
          begin
            if not Guiyom.Display.is_control_revision_newer
              (lease, command.show_window.revision)
            then
              Guiyom.Display.release(lease);
              return;
            end if;
            if Guiyom.Display.creation_state(lease) /=
               Guiyom.Display.Creation_Completed or else
               not Guiyom.Display.native_admission_open(lease)
            then
              if Guiyom.Display.creation_state(lease) =
                 Guiyom.Display.Creation_Not_Attempted
              then
                context.request_creation_reconciliation(lease);
              end if;
              Guiyom.Display.release(lease);
              return;
            end if;
            if command.show_window.parent_handle /= Guiyom.NULL_WINDOW_HANDLE then
              declare
                parent : Guiyom.Display.Resource_Lease;
                ready : Boolean := False;
              begin
                context.acquire_resource_lease(command.show_window.parent_handle, parent);
                if Guiyom.Display.is_valid(parent) then
                  begin
                    ready := Guiyom.Display.creation_state(parent) =
                      Guiyom.Display.Creation_Completed and then
                      Guiyom.Display.native_admission_open(parent);
                    if Guiyom.Display.creation_state(parent) =
                       Guiyom.Display.Creation_Not_Attempted
                    then
                      context.request_creation_reconciliation(lease);
                    end if;
                  exception when others =>
                    Guiyom.Display.release(parent); raise;
                  end;
                  Guiyom.Display.release(parent);
                elsif Guiyom.Display.Resource_Pool.is_current_handle
                  (context, command.show_window.parent_handle)
                then
                  -- A still-live logical parent can have a physical gap.
                  -- Recover that exact generation, never detach it as retired.
                  context.request_creation_reconciliation(lease);
                else
                  -- Existing detached-parent contract: a retired exact handle
                  -- (including slot reuse) no longer supplies a relationship.
                  ready := True;
                end if;
                if not ready then
                  -- Existing child can be hidden using its own authority;
                  -- never leave old visible intent under an unavailable parent.
                  context.hide_window(command.show_window.handle);
                  Guiyom.Display.release(lease);
                  return;
                end if;
              end;
            end if;
            if Guiyom.Display.is_control_revision_newer
                 (lease, command.show_window.revision)
            then
              if command.show_window.position_control.target.present and then
                 command.show_window.position_control.handle /= command.show_window.handle
              then
                raise Program_Error with "Show position dependency handle mismatch";
              end if;
              apply_position (context, lease, command.show_window.position_control);
              if context.admit_content_presentation
                (command.show_window.handle, command.show_window.revision,
                 command.show_window.content_readiness) and then
                 Guiyom.Display.position_is_ready
                (lease, command.show_window.position_control.revision,
                 command.show_window.position_control.target.present and then
                 command.show_window.position_control.target.value.kind /=
                   Guiyom.Window_Control.Logical_Position)
              then
              context.show_window
                (command.show_window.handle,
                 command.show_window.is_modal,
                 command.show_window.parent_handle,
                 command.show_window.activation_mode,
                 (if Guiyom.Display.requires_qualified_input(lease) or else
                     (command.show_window.position_control.target.present and then
                      command.show_window.position_control.target.value.kind =
                        Guiyom.Window_Control.Anchored_Position)
                  then command.show_window.revision else 0));

              if Guiyom.Display.presentation_admitted
                (context, lease, command.show_window.revision) then
                context.restack_window (command.show_window.handle);
              end if;

              if Guiyom.Display.presentation_admitted
                (context, lease, command.show_window.revision) and then
                 command.show_window.activation_mode = Guiyom.Activate then
                declare
                  capabilities : constant
                    Guiyom.Display.Native_Window_Capabilities :=
                      context.get_native_window_capabilities;
                begin
                  if capabilities.active_focus_request then
                    context.request_active_focus (command.show_window.handle);
                  end if;
                end;
              end if;

              else
                context.hide_window (command.show_window.handle);
              end if;
              if Guiyom.Display.presentation_admitted
                (context, lease, command.show_window.revision) then
                Guiyom.Display.commit_control_revision(lease, command.show_window.revision);
              end if;
            end if;
          exception
            when others =>
              Guiyom.Display.release (lease);
              raise;
          end;
          Guiyom.Display.release (lease);
        end if;

      when Guiyom.Display_Commands.Hide_Window =>
        context.acquire_resource_lease (command.hide_window.handle, lease);
        if Guiyom.Display.is_valid (lease) then
          begin
            if Guiyom.Display.creation_state(lease) /=
               Guiyom.Display.Creation_Completed or else
               not Guiyom.Display.native_admission_open(lease)
            then
              Guiyom.Display.release(lease);
              return;
            end if;
            if Guiyom.Display.is_control_revision_newer
                 (lease, command.hide_window.revision)
            then
              context.clear_content_rejection (command.hide_window.handle);
              context.hide_window (command.hide_window.handle);
              if Guiyom.Display.native_admission_open(lease) then
                Guiyom.Display.commit_control_revision(lease, command.hide_window.revision);
              end if;
            end if;
          exception
            when others =>
              Guiyom.Display.release (lease);
              raise;
          end;
          Guiyom.Display.release (lease);
        end if;

      when Guiyom.Display_Commands.Apply_Window_Size_Control =>
        Guiyom.Protocol.Window_Control.validate (command.size_control);

        context.acquire_resource_lease (command.size_control.handle, lease);
        if Guiyom.Display.is_valid (lease) then
          begin
            if Guiyom.Display.creation_state(lease) /=
               Guiyom.Display.Creation_Completed or else
               not Guiyom.Display.native_admission_open(lease)
            then
              Guiyom.Display.release(lease);
              return;
            end if;
            if (Guiyom.Display.is_size_control_revision_newer
                  (lease, command.size_control.revision) or else
                (lease.res.prepared_fixed_configuration and then
                 not Guiyom.Display.is_size_control_revision_stale
                   (lease, command.size_control.revision)))
              and then
                Guiyom.Display.native_handle (lease) /= System.NULL_ADDRESS
            then
              declare
                capabilities : constant
                  Guiyom.Display.Native_Window_Capabilities :=
                    context.get_native_window_capabilities;
              begin
                -- Exact prepared fixed geometry may receive default snapshots
                -- without advertising mutable controls. The backend validates
                -- their complete shape before revision acknowledgement.
                if not lease.res.prepared_fixed_configuration and then
                   ((command.size_control.requested_size.present and then
                     not capabilities.client_size_request) or else
                    (not capabilities.client_size_request and then
                     not capabilities.size_limits and then
                     not capabilities.resizable_control))
                then
                  raise Program_Error with
                    "Guiyom.Display.Command_Execution: backend lacks " &
                    "required native size control";
                end if;
              end;

              context.apply_window_size_control
                (native_handle => Guiyom.Display.native_handle (lease),
                 snapshot      => command.size_control);

              Guiyom.Display.commit_size_control_revision
                (lease, command.size_control.revision);
            end if;
          exception
            when others =>
              Guiyom.Display.release (lease);
              raise;
          end;
          Guiyom.Display.release (lease);
        end if;

      when Guiyom.Display_Commands.Apply_Window_Position =>
        Guiyom.Protocol.Window_Control.validate (command.position_control);

        context.acquire_resource_lease (command.position_control.handle, lease);
        if Guiyom.Display.is_valid (lease) then
          begin
            if Guiyom.Display.creation_state(lease) /=
               Guiyom.Display.Creation_Completed or else
               not Guiyom.Display.native_admission_open(lease)
            then
              Guiyom.Display.release(lease);
              return;
            end if;
            if Guiyom.Display.is_position_control_revision_newer
                 (lease, command.position_control.revision)
            then
              declare
                capabilities : constant
                  Guiyom.Display.Native_Window_Capabilities :=
                    context.get_native_window_capabilities;
              begin
                if not capabilities.absolute_position_request then
                  raise Program_Error with
                    "Guiyom.Display.Command_Execution: unsupported position command admitted";
                end if;
              end;

              if not command.position_control.target.present then
                raise Program_Error with
                  "Guiyom.Display.Command_Execution: position command has no target";
              end if;

              apply_position (context, lease, command.position_control);
            end if;
          exception
            when others =>
              Guiyom.Display.release (lease);
              raise;
          end;
          Guiyom.Display.release (lease);
        end if;

      when Guiyom.Display_Commands.Destroy_Window =>
        Guiyom.Display.Resource_Pool.confirm_destruction
          (Guiyom.Display.Context(context), command.destroy_window.handle,
           command.destroy_window.revision, terminal_retirement => True);

      when Guiyom.Display_Commands.Quit =>
        context.request_shutdown;

      when Guiyom.Display_Commands.Snapshot_Recovery =>
        Guiyom.Display.Reconciliation.reconcile_snapshot
          (context, command.system_snapshot);

      when Guiyom.Display_Commands.Request_Focus =>
        context.acquire_resource_lease (command.focus.handle, lease);
        if Guiyom.Display.is_valid (lease) then
          begin
            if Guiyom.Display.creation_state(lease) /=
               Guiyom.Display.Creation_Completed or else
               not Guiyom.Display.native_admission_open(lease)
            then
              Guiyom.Display.release(lease);
              return;
            end if;
            declare
              capabilities : constant
                Guiyom.Display.Native_Window_Capabilities :=
                  context.get_native_window_capabilities;
            begin
              if not capabilities.active_focus_request then
                raise Program_Error with
                  "Guiyom.Display.Command_Execution: unsupported focus command admitted";
              end if;
            end;

            context.request_active_focus
              (command.focus.handle, command.focus.timestamp);
          exception
            when others =>
              Guiyom.Display.release (lease);
              raise;
          end;
          Guiyom.Display.release (lease);
        end if;
    end case;
  end execute;

  procedure execute_and_release
    (command : in out Guiyom.Display_Commands.Command_Access;
     context : in out Guiyom.Display.Context'class;
     failed  : out Boolean;
     error   : out Ada.Exceptions.Exception_Occurrence)
  is
  begin
    if command = null then
      raise Program_Error with
        "Guiyom.Display.Command_Execution: cannot execute an absent command";
    end if;

    failed := False;
    Ada.Exceptions.save_occurrence (error, Ada.Exceptions.Null_Occurrence);
    begin
      execute (command, context);
    exception
      when execution_error : others =>
        failed := True;
        Ada.Exceptions.save_occurrence (error, execution_error);
    end;

    Guiyom.Display_Commands.release (command);
  end execute_and_release;

end Guiyom.Display.Command_Execution;
