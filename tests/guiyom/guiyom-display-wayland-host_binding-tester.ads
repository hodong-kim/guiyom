-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
package Guiyom.Display.Wayland.Host_Binding.Tester is
  procedure close_admission_for_test (self : in out Prepared_Target);
  function resource (self : Prepared_Target) return Window_Resource_Access;
  function surface (self : Prepared_Target) return Surface_Context_Access;
  function handle (self : Prepared_Target) return Guiyom.Window_Handle;
  procedure require_detached_rejection_before_tag
    (host_port : aliased in out Port; permit : aliased in out Turn;
     preparation : aliased in out Prepared_Target;
     session : not null Guiyom.Session.Context_Access);
  -- Uses a valid unrelated tagged test object as the already-detached pointer.
  -- A tag check before durable admission raises Constraint_Error, not the
  -- required Program_Error; no invalid address or inaccessible memory is used.

end Guiyom.Display.Wayland.Host_Binding.Tester;
