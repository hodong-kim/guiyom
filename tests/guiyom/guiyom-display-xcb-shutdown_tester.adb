-- ============================================================================
-- guiyom-display-xcb-shutdown_tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;

package body Guiyom.Display.XCB.Shutdown_Tester is

  procedure require_xcb (self : Guiyom.Display.Context'class) is
  begin
    if self not in Context'class then
      raise Program_Error with
        "Guiyom.Display.XCB.Shutdown_Tester requires an XCB Context";
    end if;
  end require_xcb;

  procedure block_next_present
    (self    : in out Guiyom.Display.Context'class;
     barrier : aliased in out Present_Barrier) is
  begin
    require_xcb (self);

    declare
      ctx : Context renames Context(self);
    begin
      if ctx.block_next_present_for_test or else
         ctx.present_barrier_for_test /= null or else
         barrier.state.armed
      then
        raise Program_Error with
          "Guiyom.Display.XCB.Shutdown_Tester already has a blocked present";
      end if;

      barrier.state.release_requested := False;
      barrier.state.entered           := False;
      barrier.state.completed         := False;
      barrier.state.armed             := True;
      ctx.present_barrier_for_test    := barrier.state'unchecked_access;
      ctx.block_next_present_for_test := True;
    end;
  end block_next_present;

  function blocked_present_entered (barrier : Present_Barrier) return Boolean is
  begin
    return barrier.state.entered;
  end blocked_present_entered;

  function blocked_present_completed (barrier : Present_Barrier) return Boolean is
  begin
    return barrier.state.completed;
  end blocked_present_completed;

  function resource_reference_count
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Natural
  is
    use type Interfaces.Unsigned_64;

    raw_index : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#;
    result    : Natural := 0;
  begin
    require_xcb (self);

    if raw_index < 1 or else
       raw_index > Interfaces.Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
    then
      return 0;
    end if;

    declare
      ctx : Context renames Context(self);
      idx : constant Guiyom.Display.Slot_Index :=
        Guiyom.Display.Slot_Index(raw_index);
    begin
      ctx.pool_mutex.lock;
      begin
        if ctx.pool(idx).res /= null then
          result := Natural(ctx.pool(idx).res.ref_count);
        end if;
      exception
        when others =>
          ctx.pool_mutex.unlock;
          raise;
      end;
      ctx.pool_mutex.unlock;
    end;

    return result;
  end resource_reference_count;

  procedure release_blocked_present (barrier : in out Present_Barrier) is
  begin
    barrier.state.release_requested := True;
  end release_blocked_present;

end Guiyom.Display.XCB.Shutdown_Tester;
