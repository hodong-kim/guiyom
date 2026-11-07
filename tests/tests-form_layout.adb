with Clair.Test.Assertions;
with Ada.Exceptions;
with Guiyom.Widget.Tester;
with Guiyom.Widget;
with Guiyom.Widget.Layout.Form;

package body Tests.Form_Layout is
  use type Guiyom.Coord;
  use type Guiyom.Limit_Kind;
  use type Guiyom.Rect;
  use type Guiyom.Size;
  use type Guiyom.Widget.Widget_Access;
  package Form renames Guiyom.Widget.Layout.Form;
  UNBOUNDED : constant Guiyom.Measure_Constraints :=
    (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
     vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));

  type Probe is new Guiyom.Widget.Object with record
    natural_width : Guiyom.Extent := 10;
    minimum_height : Guiyom.Extent := 2;
    preferred_height : Guiyom.Extent := 5;
    calls : Natural := 0;
    width : Guiyom.Extent := 0;
    fail_measure, fail_arrange : Boolean := False;
  end record;
  type Probe_Access is access all Probe;
  overriding function on_measure
    (self : in out Probe; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;
  overriding procedure on_arrange
    (self : in out Probe; allocated_rect : Guiyom.Rect);

  overriding function on_measure
    (self : in out Probe; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    lines : Guiyom.Extent := 1;
  begin
    self.calls := self.calls + 1;
    if self.fail_measure then raise Constraint_Error with "form measure " &
      "probe"; end if;
    self.width := self.natural_width;
    if constraints.horizontal.maximum.kind = Guiyom.Finite then
      self.width := Guiyom.Extent'min (self.natural_width,
        constraints.horizontal.maximum.value);
      if self.width > 0 and then self.natural_width > self.width then
        lines := 1 + (self.natural_width - 1) / self.width;
      end if;
    end if;
    return
      (minimum => (self.width, self.minimum_height),
       preferred => (self.width, self.preferred_height + lines - 1));
  end on_measure;

  overriding procedure on_arrange
    (self : in out Probe; allocated_rect : Guiyom.Rect) is
    pragma Unreferenced (allocated_rect);
  begin
    if self.fail_arrange then raise Constraint_Error with "form arrange " &
      "probe"; end if;
  end on_arrange;

  function make (width : Guiyom.Extent) return Probe_Access is
    p : constant Probe_Access := new Probe;
  begin
    p.natural_width := width;
    return p;
  end make;

  procedure add
    (f : Form.Form_Access; p : Probe_Access; row : Positive;
      role : Form.Cell_Role) is
  begin
    f.add_cell (Guiyom.Widget.Widget_Access(p), row, role);
  end add;

  procedure dispose (f : in out Form.Form_Access) is
    w : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(f);
  begin
    f := null;
    Guiyom.Widget.destroy (w);
  end dispose;

  procedure test_columns_and_boundary
    (r : in out Clair.Test.Reporter.Context) is
    f : Form.Form_Access := Form.create;
    a : constant Probe_Access := make (10);
    b : constant Probe_Access := make (30);
    v : constant Probe_Access := make (20);
    w : constant Probe_Access := make (40);
    m : Guiyom.Measure_Result;
  begin
    f.set_spacing (3);
    add (f, a, 1, Form.Label_Cell); add (f, v, 1, Form.Value_Cell);
    add (f, b, 4, Form.Label_Cell); add (f, w, 4, Form.Value_Cell);
    f.measure (UNBOUNDED); m := f.get_measure_result;
    Clair.Test.Assertions.assert_true (r,
      m.minimum = (73, 7) and then m.preferred = (73, 13),
      "Shared natural columns and occupied-row gaps retain distinct " &
        "minimum/preferred heights.");
    f.arrange ((0, 0, 73, 100));
    Clair.Test.Assertions.assert_true (r,
      v.get_geometry = (33, 0, 40, 5) and then w.get_geometry = (33, 8, 40, 5),
      "Unequal labels align values at the exact natural-width threshold.");
    Clair.Test.Assertions.assert_true (r, a.calls = 4 and then w.calls = 4,
      "Each measure/arrange uses exactly two child measurement passes.");
    f.arrange ((0, 0, 72, 100));
    Clair.Test.Assertions.assert_true (r,
      a.get_geometry = (0, 0, 72, 5) and then v.get_geometry = (0, 8, 72, 5)
      and then b.get_geometry.y = 16 and then w.get_geometry.y = 24,
      "One below the content threshold stacks every row without a fixed " &
        "breakpoint.");
    b.set_visible (False); f.arrange ((0, 0, 53, 100));
    Clair.Test.Assertions.assert_true (r, v.get_geometry.x = 13
      and then w.get_geometry.x = 13,
      "Hiding the widest label shrinks the common column without dropping a " &
        "value-only row.");
    b.set_visible (True); b.natural_width := 15; f.arrange ((0, 0, 58, 100));
    Clair.Test.Assertions.assert_true (r, v.get_geometry.x = 18,
      "Changed label content shrinks the shared width on the next layout.");
    a.set_visible (False); b.set_visible (False); f.arrange ((0, 0, 100, 100));
    Clair.Test.Assertions.assert_true (r, w.get_geometry = (0, 8, 100, 5),
      "A value-only Form reserves neither label width nor a column gap.");
    dispose (f);
  exception
    when error : others =>
      begin dispose (f); exception when others => null; end;
      Ada.Exceptions.reraise_occurrence (error);
  end test_columns_and_boundary;

  procedure test_width_and_extremes (r : in out Clair.Test.Reporter.Context) is
    f : Form.Form_Access := Form.create;
    a : constant Probe_Access := make (30);
    v : constant Probe_Access := make (40);
    c : Guiyom.Measure_Constraints := UNBOUNDED;
    m : Guiyom.Measure_Result;
  begin
    add (f, a, 1, Form.Label_Cell); add (f, v, 1, Form.Value_Cell);
    f.set_spacing (3);
    c.horizontal.maximum := Guiyom.finite_limit (10);
    f.measure (c); m := f.get_measure_result;
    Clair.Test.Assertions.assert_true (r,
      m.minimum = (10, 7) and then m.preferred = (10, 18),
      "Stacked height is remeasured at the final width, retaining height " &
        "ordering.");
    f.arrange ((0, 0, 1, 1));
    Clair.Test.Assertions.assert_true (r,
      a.get_geometry = (0, 0, 1, 1) and then v.get_geometry = (0, 1, 1, 0),
      "Forced small height consumes only remaining space, including the gap.");
    f.set_padding ((others => Guiyom.Extent'Last));
    f.set_spacing (Guiyom.Extent'Last);
    f.arrange ((0, 0, 0, 0));
    Clair.Test.Assertions.assert_true (r,
      a.get_geometry = (0, 0, 0, 0) and then v.get_geometry = (0, 0, 0, 0),
      "Zero allocation plus extreme padding/gaps retains representable zero " &
        "origins.");
    f.set_padding ((others => 0));
    a.natural_width := Guiyom.Extent'Last; v.natural_width := 1;
    f.set_spacing (0);
    f.measure (UNBOUNDED);
    Clair.Test.Assertions.assert_true (r,
      f.get_measure_result.preferred.width = Guiyom.Extent'Last,
      "Only the reported aggregate saturates at the representable extent.");
    f.arrange ((0, 0, Guiyom.Extent'Last, 100));
    Clair.Test.Assertions.assert_true (r, v.get_geometry.x = 0
      and then v.get_geometry.y = 5,
      "An overflowing natural sum cannot masquerade as a two-column fit.");
    dispose (f);
  exception
    when error : others =>
      begin dispose (f); exception when others => null; end;
      Ada.Exceptions.reraise_occurrence (error);
  end test_width_and_extremes;

  procedure test_preferred_width_height_coherence
    (r : in out Clair.Test.Reporter.Context) is
    f : Form.Form_Access := Form.create;
    label : constant Probe_Access := make (30);
    value : constant Probe_Access := make (400);
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    constraints : Guiyom.Measure_Constraints := UNBOUNDED;
    m : Guiyom.Measure_Result;
  begin
    policy.horizontal.maximum := (Guiyom.Finite_Maximum, 20);
    value.set_size_policy (policy);
    f.set_spacing (3);
    add (f, label, 1, Form.Label_Cell); add (f, value, 1, Form.Value_Cell);
    constraints.horizontal.maximum := Guiyom.finite_limit (1000);
    f.measure (constraints); m := f.get_measure_result;
    Clair.Test.Assertions.assert_true (r, m.preferred.width = 1000,
      "Finite Form width request matches the width used for content height.");
    f.arrange ((0, 0, m.preferred.width, m.preferred.height));
    Clair.Test.Assertions.assert_true (r,
      value.get_geometry.height = value.get_measure_result.preferred.height,
      "Granting preferred size cannot itself introduce new wrapping " &
        "compression.");
    f.measure (UNBOUNDED); m := f.get_measure_result;
    Clair.Test.Assertions.assert_true (r, m.preferred = (53, 24),
      "Unbounded preferred size uses natural policy-limited columns and " &
        "final-width height.");
    f.arrange ((0, 0, 53, 24));
    Clair.Test.Assertions.assert_true (r, value.get_geometry.height = 24,
      "Natural preferred width and height are coherent at actual arrangement.");
    policy := Guiyom.DEFAULT_SIZE_POLICY;
    policy.horizontal.maximum := (Guiyom.Finite_Maximum, 10);
    f.set_size_policy (policy);
    f.measure (constraints); m := f.get_measure_result;
    Clair.Test.Assertions.assert_true (r, m.preferred.width = 10
      and then m.preferred.height = 54,
      "Form's own width maximum is applied before final-width content height.");
    f.arrange ((0, 0, m.preferred.width, m.preferred.height));
    Clair.Test.Assertions.assert_true (r,
      value.get_geometry.y + value.get_geometry.height = m.preferred.height,
      "The own-policy stacked preferred allocation contains the final " &
        "content.");
    policy.horizontal.maximum := (kind => Guiyom.Unbounded_Maximum);
    policy.horizontal.preferred := (Guiyom.Finite_Extent, 10);
    f.set_size_policy (policy);
    f.measure (constraints);
    Clair.Test.Assertions.assert_true (r,
      f.get_measure_result.preferred = m.preferred,
      "Explicit preferred width uses the same coherent height-for-width " &
        "policy.");
    dispose (f);
  exception
    when error : others =>
      begin dispose (f); exception when others => null; end;
      Ada.Exceptions.reraise_occurrence (error);
  end test_preferred_width_height_coherence;

  procedure test_topology_and_failures
    (r : in out Clair.Test.Reporter.Context) is
    f : Form.Form_Access := Form.create;
    other : Form.Form_Access := Form.create;
    a : constant Probe_Access := make (10);
    b : constant Probe_Access := make (20);
    aw : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(a);
    bw : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(b);
    rejected : Boolean;
    old : Guiyom.Rect;
  begin
    add (f, a, 1, Form.Label_Cell); add (other, b, 1, Form.Value_Cell);
    other.add_cell (Guiyom.Widget.Widget_Access(f), 2, Form.Label_Cell);
    rejected := False;
    begin
      f.add_cell (Guiyom.Widget.Widget_Access(f), 2, Form.Value_Cell);
    exception
      when error : Constraint_Error =>
        rejected := Ada.Exceptions.exception_message (error) =
          "Guiyom.Form: cannot add self as cell";
      when Program_Error => null;
    end;
    Clair.Test.Assertions.assert_true (r,
      rejected and then
        f.get_parent = Guiyom.Widget.Widget_Access(other),
      "Self-adoption is rejected before removing the Form's old parent.");
    if f.get_parent = Guiyom.Widget.Widget_Access(other) then
      other.remove_child (Guiyom.Widget.Widget_Access(f));
    end if;
    rejected := False;
    begin add (f, b, 1, Form.Label_Cell); exception when Constraint_Error
      => rejected := True; end;
    Clair.Test.Assertions.assert_true (r,
      rejected and then bw.get_parent = Guiyom.Widget.Widget_Access(other),
      "Occupied target rejection preserves the old parent and cell.");
    rejected := False;
    begin f.add_child (bw); exception when Program_Error => rejected := True;
      end;
    Clair.Test.Assertions.assert_true (r,
      rejected and then bw.get_parent = Guiyom.Widget.Widget_Access(other),
      "Generic child admission rejects before reparenting.");
    rejected := False;
    begin add (f, b, Form.MAX_ROWS + 1, Form.Value_Cell);
      exception when Constraint_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true (r,
      rejected and then bw.get_parent = Guiyom.Widget.Widget_Access(other),
      "Topology bound rejects before dense allocation or reparenting.");
    add (f, b, Form.MAX_ROWS, Form.Value_Cell);
    f.measure (UNBOUNDED); f.arrange ((0, 0, 30, 100));
    Clair.Test.Assertions.assert_true (r, b.get_geometry.y = 5,
      "Exact maximum row index is supported; empty rows add no gaps.");
    add (f, b, 1, Form.Value_Cell); f.arrange ((0, 0, 30, 100));
    Clair.Test.Assertions.assert_true (r, b.get_geometry = (10, 0, 20, 5),
      "Moving an existing child changes exactly one placement.");
    old := f.get_geometry;
    a.preferred_height := 9;
    b.fail_arrange := True;
    rejected := False;
    begin
      f.arrange ((0, 0, 50, 200));
    exception when error : Constraint_Error =>
      rejected := Ada.Exceptions.exception_message (error) = "form arrange " &
        "probe";
    end;
    Clair.Test.Assertions.assert_true (r,
      rejected and then f.get_geometry = old and then a.get_geometry.height = 9,
      "Arrange failure preserves receiving geometry without claiming subtree " &
        "rollback.");
    b.fail_arrange := False; b.fail_measure := True; rejected := False;
    begin
      f.measure (UNBOUNDED);
    exception when error : Constraint_Error =>
      rejected := Ada.Exceptions.exception_message (error) = "form measure " &
        "probe";
    end;
    Clair.Test.Assertions.assert_true (r, rejected,
      "Intermediate measurement failure propagates without a guessed layout.");
    b.fail_measure := False;
    f.remove_child (aw); Guiyom.Widget.destroy (aw);
    f.measure (UNBOUNDED); f.arrange ((0, 0, 50, 100));
    Clair.Test.Assertions.assert_true (r, b.get_geometry = (0, 0, 50, 5),
      "Detached label metadata is removed before reclamation.");
    Guiyom.Widget.destroy (bw);
    f.measure (UNBOUNDED);
    Clair.Test.Assertions.assert_true (r, f.get_measure_result.preferred = (0,
      0),
      "Direct child destruction removes its cell and the empty row.");
    dispose (other); dispose (f);
  exception
    when error : others =>
      begin dispose (other); exception when others => null; end;
      begin dispose (f); exception when others => null; end;
      Ada.Exceptions.reraise_occurrence (error);
  end test_topology_and_failures;

  procedure test_repeated_setters_and_lifetime
    (r : in out Clair.Test.Reporter.Context) is
    invalidations : aliased Natural := 0;
    parent : Guiyom.Widget.Widget_Access
      := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_invalidation_counter => invalidations'access);
    f : Form.Form_Access := Form.create;
    child : Probe_Access;
    w : Guiyom.Widget.Widget_Access;
    rejected : Boolean := False;
  begin
    parent.add_child (Guiyom.Widget.Widget_Access(f));
    invalidations := 0;
    f.set_spacing (7); f.set_spacing (7);
    f.set_padding ((1, 2, 3, 4)); f.set_padding ((1, 2, 3, 4));
    Clair.Test.Assertions.assert_true (r, invalidations = 2,
      "Equal spacing/padding assignments schedule no additional work.");
    for cycle in 1 .. 128 loop
      child := make (10);
      w := Guiyom.Widget.Widget_Access(child);
      add (f, child, Form.MAX_ROWS, Form.Value_Cell);
      invalidations := 0;
      add (f, child, Form.MAX_ROWS, Form.Value_Cell);
      Clair.Test.Assertions.assert_true (r, invalidations = 0,
        "Equal cell placement is a strict layout no-op.");
      f.measure (UNBOUNDED); f.arrange ((0, 0, 100, 100));
      Clair.Test.Assertions.assert_true (r, child.calls = 4,
        "Repeated lifecycle work stays two measurement passes per operation.");
      f.remove_child (w); Guiyom.Widget.destroy (w);
      f.measure (UNBOUNDED);
      Clair.Test.Assertions.assert_true (r,
        f.get_measure_result.preferred = (4, 6),
        "After each exact detach only padding remains.");
    end loop;
    f.all.finalize;
    begin f.set_spacing (8); exception when Program_Error => rejected := True;
      end;
    Clair.Test.Assertions.assert_true (r, rejected,
      "Destroyed Form rejects further mutation.");
    dispose (f);
    Guiyom.Widget.destroy (parent);
  exception
    when error : others =>
      begin dispose (f); exception when others => null; end;
      begin Guiyom.Widget.destroy (parent); exception when others => null; end;
      Ada.Exceptions.reraise_occurrence (error);
  end test_repeated_setters_and_lifetime;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario (reporter,
      "Form repeated no-op and lifetime",
      test_repeated_setters_and_lifetime'access);
    Clair.Test.Reporter.run_scenario (reporter,
      "Form preferred width/height coherence",
      test_preferred_width_height_coherence'access);
    Clair.Test.Reporter.run_scenario (reporter,
      "Form shared columns and content threshold",
      test_columns_and_boundary'access);
    Clair.Test.Reporter.run_scenario (reporter,
      "Form final width and extreme arithmetic",
      test_width_and_extremes'access);
    Clair.Test.Reporter.run_scenario (reporter,
      "Form structural ownership and failure",
      test_topology_and_failures'access);
  end run;
end Tests.Form_Layout;
