-- Test-only native-release fixture for the isolated close-error executable.
package Guiyom.Wakeup.Tester.Close_Failure is
  -- Caller must own the Wakeup exclusively, before any watcher borrows its fd.
  -- Moves its live kernel reference to an exclusively allocated fixture slot.
  procedure move_to_failure_slot (self : in out Context);
  function is_quarantined (self : Context) return Boolean;
end Guiyom.Wakeup.Tester.Close_Failure;
