package Guiyom.Session.Tester.Close_Failure is
  -- Only the existing pre-startup hook may arm this isolated reference fixture.
  procedure move_control_to_failure_slot (self : in out Context);
  function control_is_quarantined (self : Context) return Boolean;
end Guiyom.Session.Tester.Close_Failure;
