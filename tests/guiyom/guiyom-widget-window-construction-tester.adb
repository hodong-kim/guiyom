with Guiyom.Widget.Window_Impl;
with Guiyom.Widget.Tester;

package body Guiyom.Widget.Window.Construction.Tester is
  procedure capture_identity_for_test
    (owner : Guiyom.Widget.Widget_Access;
     context : out Guiyom.Session.Context_Access;
     identity : out Guiyom.Window_Identity) is
  begin
    if not Guiyom.Widget.Window_Impl.try_get_identity
      (owner, context, identity)
    then
      raise Program_Error with "Boundary probe requires exact construction owner";
    end if;
  end capture_identity_for_test;

  procedure quarantine_held_initial_boundary_for_test
    (owner : Guiyom.Widget.Widget_Access) is
  begin
    if not Guiyom.Widget.Tester.local_boundary_owned_by_current_task_for_test
      (owner.all)
    then
      raise Program_Error with "Boundary probe requires the held child LCBS";
    end if;
    Guiyom.Widget.Window_Impl.quarantine_about_construction
      (Guiyom.Widget.Window_Impl.from_widget(owner));
  end quarantine_held_initial_boundary_for_test;
  function retained_transient_matches_for_test
    (owner : Guiyom.Widget.Widget_Access; context : Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity; parent : Guiyom.Widget.Widget_Access)
  return Boolean is
  begin
    return Guiyom.Widget.Window_Impl.test_quarantined_transient_matches
      (Guiyom.Widget.Window_Impl.from_widget(owner), context, identity, parent);
  end retained_transient_matches_for_test;

end Guiyom.Widget.Window.Construction.Tester;
