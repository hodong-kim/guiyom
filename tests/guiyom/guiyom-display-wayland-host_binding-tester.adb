with Guiyom.Widget.Window.Construction;
with Ada.Unchecked_Deallocation;
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with Guiyom.Display.Resource_Pool.Tester;
with System.Address_To_Access_Conversions;
package body Guiyom.Display.Wayland.Host_Binding.Tester is
  package Resource_Conversions is new
    System.Address_To_Access_Conversions(Window_Resource);
  procedure close_admission_for_test (self : in out Prepared_Target) is
  begin
    if self.surface = null then raise Program_Error; end if;
    Surface_Context_Access(self.surface).admission_closed := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
  end close_admission_for_test;
  function resource (self : Prepared_Target) return Window_Resource_Access is
  begin
    return Window_Resource_Access(Resource_Conversions.To_Pointer
      (Guiyom.Display.Resource_Pool.Tester.prepared_resource_for_test(self.allocation)));
  end resource;
  function surface (self : Prepared_Target) return Surface_Context_Access is
  begin
    return Surface_Context_Access(self.surface);
  end surface;
  function handle (self : Prepared_Target) return Guiyom.Window_Handle is
  begin
    return Guiyom.Display.Resource_Pool.allocated_handle(self.allocation);
  end handle;
  type Foreign_Surface is new
    Guiyom.Wayland_Host_Storage.Surface_Representation with null record;
  procedure free_foreign is new Ada.Unchecked_Deallocation
    (Guiyom.Wayland_Host_Storage.Surface_Representation'Class,
     Guiyom.Wayland_Host_Storage.Surface_Access);
  procedure require_detached_rejection_before_tag
    (host_port : aliased in out Port; permit : aliased in out Turn;
     preparation : aliased in out Prepared_Target;
     session : not null Guiyom.Session.Context_Access)
  is
    saved : constant Guiyom.Wayland_Host_Storage.Surface_Access :=
      preparation.surface;
    sentinel : Guiyom.Wayland_Host_Storage.Surface_Access := null;
    rejected, composed : Boolean := False;
    duplicate : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    before : constant Target_View := snapshot(preparation);
    use type Guiyom.Widget.Window.Handle;
    procedure compose
      (widget : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) is
      pragma Unreferenced(widget, size);
    begin
      composed := True;
      raise Program_Error with "Detached tag probe reached composition";
    end compose;
  begin
    if not before.detached_after_return then
      raise Program_Error with "Detached tag probe requires settled target";
    end if;
    sentinel := new Foreign_Surface;
    preparation.surface := sentinel;
    for qualified in Boolean loop
      rejected := False;
      begin
        if qualified then
          declare
            view : Creation_View :=
              borrow_creation_qualification(host_port,permit,preparation);
          begin
            duplicate := Guiyom.Widget.Window.Construction.create_qualified
              (view,session,(64,48),"Detached qualified tag admission",
               (role => Guiyom.Non_Activating_Auxiliary_Window),compose'Access);
          end;
        else
          duplicate := create_prepared_window
            (host_port,permit,preparation,session,"Detached raw tag admission",compose'Access);
        end if;
      exception
        when Program_Error => rejected := True;
      end;
      if not rejected or else composed or else
         duplicate /= Guiyom.Widget.Window.NULL_HANDLE or else
         snapshot(preparation) /= before or else snapshot(host_port).operation_borrowed
      then
        raise Program_Error with "Detached admission touched surface or ownership";
      end if;
    end loop;
    preparation.surface := saved;
    free_foreign(sentinel);
  exception
    when others =>
      preparation.surface := saved;
      if sentinel /= null then free_foreign(sentinel); end if;
      raise;
  end require_detached_rejection_before_tag;
end Guiyom.Display.Wayland.Host_Binding.Tester;
