-- ============================================================================
-- guiyom-display-xcb-shutdown_tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Display.XCB.Shutdown_Tester is

  -- The caller owns this token and must keep it alive until a blocked present
  -- has completed or the owning test scope is otherwise abandoned.
  type Present_Barrier is limited private;

  procedure block_next_present
    (self    : in out Guiyom.Display.Context'class;
     barrier : aliased in out Present_Barrier);

  function blocked_present_entered (barrier : Present_Barrier) return Boolean;

  function blocked_present_completed (barrier : Present_Barrier) return Boolean;

  function resource_reference_count
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Natural;

  procedure release_blocked_present (barrier : in out Present_Barrier);

private

  type Present_Barrier is limited record
    state : aliased Guiyom.Display.XCB.Present_Test_Barrier_State;
  end record;

end Guiyom.Display.XCB.Shutdown_Tester;
