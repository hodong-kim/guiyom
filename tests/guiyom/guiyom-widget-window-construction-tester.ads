with Guiyom.Session;

package Guiyom.Widget.Window.Construction.Tester is
  -- Borrowed construction owner only; caller captures identity before inducing
  -- uncertainty. This wrapper adds no new production identity authority.
  procedure capture_identity_for_test
    (owner : Guiyom.Widget.Widget_Access;
     context : out Guiyom.Session.Context_Access;
     identity : out Guiyom.Window_Identity);

  -- Isolated fail-stop probe only. Caller deliberately owns the child's LCBS.
  procedure quarantine_held_initial_boundary_for_test
    (owner : Guiyom.Widget.Widget_Access);
  function retained_transient_matches_for_test
    (owner : Guiyom.Widget.Widget_Access; context : Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity; parent : Guiyom.Widget.Widget_Access)
  return Boolean;
end Guiyom.Widget.Window.Construction.Tester;
