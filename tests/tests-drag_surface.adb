-- ============================================================================
-- tests-drag_surface.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Ada.Tags;
with Interfaces;
with System;
with Clair.Test.Assertions;
with Clair.Status;
with Guiyom.Text_Layout_Provider;
with Guiyom.DnD;
with Guiyom.Events;
with Guiyom.Widget.Window.Tester;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget.Window;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Theme;
with Guiyom.Theme.Guiyom;
with Guiyom.Render_Commands;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Label;
with Guiyom.Widget.Drag_Surface;

package body Tests.Drag_Surface is
  package Surface renames Guiyom.Widget.Drag_Surface;
  use type Surface.Drag_Surface_Access;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Coord;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Size;
  use type Guiyom.Rect;
  use type Guiyom.Measure_Result;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Render_Commands.Command;
  use type Guiyom.Widget.Border_Surface_Kind;
  use type Guiyom.Widget.Border_Display;
  use type Interfaces.Unsigned_64;
  use type System.Address;
  UNBOUNDED : constant Guiyom.Measure_Constraints :=
    (horizontal => (0, Guiyom.unbounded_limit),
     vertical => (0, Guiyom.unbounded_limit));

  procedure stop_failed_fixture (error : Ada.Exceptions.Exception_Occurrence) is
  begin
    begin
      Ada.Text_IO.Put_Line("Drag Surface fixture ownership failure: " & Ada.Exceptions.Exception_Information(error));
      Ada.Text_IO.Flush;
    exception when others => null; end;
    GNAT.OS_Lib.OS_Exit(87);
  end stop_failed_fixture;

  procedure release_once (item : in out Guiyom.Widget.Widget_Access) is
    operand : constant Guiyom.Widget.Widget_Access := item;
  begin
    item := null;
    if operand /= null then Guiyom.Widget.release_live(operand); end if;
  exception when error : others => stop_failed_fixture(error);
  end release_once;

  procedure destroy_once (item : in out Guiyom.Widget.Widget_Access) is
    operand : Guiyom.Widget.Widget_Access := item;
  begin
    item := null;
    Guiyom.Widget.destroy(operand);
  exception when error : others => stop_failed_fixture(error);
  end destroy_once;

  procedure attach_once (parent, child : Guiyom.Widget.Widget_Access) is
  begin
    parent.add_child(child);
  exception when error : others => stop_failed_fixture(error);
  end attach_once;

  procedure clear_once (batch : in out Guiyom.Render_Commands.Batch) is
  begin
    Guiyom.Render_Commands.clear(batch);
  exception when error : others => stop_failed_fixture(error);
  end clear_once;

  function measure_control
    (control : Surface.Drag_Surface_Access; limits : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result is
  begin
    control.measure(limits);
    return control.get_measure_result;
  end measure_control;

  procedure check_real_label_resources (reporter : in out Clair.Test.Reporter.Context) is
    package Reference renames Guiyom.Text_Layout.Reference_Provider;
    use type Reference.Diagnostic_Snapshot;
    use type Clair.Status.Code;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    initialized : Boolean := False;
    provider_acquired : Boolean := False;
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access := Reference.get_provider;
    status : Clair.Status.Code;
    control : Surface.Drag_Surface_Access := null;
    orphan : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    before, after_draw : Reference.Diagnostic_Snapshot;
    paragraphs : Natural := 0;
    label_hold : Guiyom.Widget.Widget_Access := null;
    armed, mutated, refused : Boolean := False;
    mutate_child : Boolean := False;
    published : Guiyom.Measure_Result;
    procedure observe (operation : Reference.Observed_Operation) is
      use type Reference.Observed_Operation;
    begin
      if armed and then operation = Reference.Compute_Operation then
        armed := False;
        -- Scalar intent reentry does not detach a factory or dispose an
        -- active Label layout. Arbitrary destructive Provider reentry is not
        -- asserted by this ordinary extraction test.
        Reference.set_operation_observer(null);
        if mutate_child then label_hold.set_size_policy(Guiyom.preferred_size(201, 61));
        else control.set_size_policy(Guiyom.preferred_size(201, 61)); end if;
        mutated := True;
      end if;
    end observe;
    procedure cleanup is
    begin
      Reference.set_operation_observer(null);
      clear_once(batch);
      if label_hold /= null then
        declare operand : Guiyom.Widget.Widget_Access := label_hold; begin
          if operand.get_parent = null then destroy_once(operand); end if;
        end;
        release_once(label_hold);
      end if;
      destroy_once(orphan);
      control := null;
      if not window.is_null then
        declare operand : Guiyom.Widget.Window.Handle := window; begin
          window := Guiyom.Widget.Window.NULL_HANDLE;
          Guiyom.Widget.Window.destroy(operand);
        exception when error : others => stop_failed_fixture(error); end;
      end if;
      if initialized then
        initialized := False;
        begin Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
        exception when error : others => stop_failed_fixture(error); end;
      end if;
      if provider_acquired then
        provider_acquired := False;
        begin
          status := provider.all.release;
          if status /= Clair.Status.OK then raise Program_Error with "Drag Surface Reference provider release failed"; end if;
        exception when error : others => stop_failed_fixture(error); end;
      end if;
      Reference.set_emit_paragraph_resources(False);
    end cleanup;
  begin
    before := Reference.diagnostics;
    if before.provider_references /= 0 or else before.live_layouts /= 0 or else
      before.live_paragraph_resources /= 0
    then raise Program_Error with "Drag Surface Reference fixture requires drained prior resources"; end if;
    Reference.set_emit_paragraph_resources(True);
    begin
      status := provider.all.acquire;
      if status /= Clair.Status.OK then raise Program_Error with "Drag Surface Reference provider acquisition failed"; end if;
    exception when error : others => stop_failed_fixture(error); end;
    provider_acquired := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    window := Guiyom.Widget.Window.create(context => session'unchecked_access,
      initial_client_size => (320, 200), title => "Concrete Drag Surface text");
    control := Surface.create("Actual owned Label text");
    orphan := Guiyom.Widget.Widget_Access(control);
    begin window.add_child(orphan);
    exception when error : others => stop_failed_fixture(error); end;
    orphan := null;
    -- Reference_Runtime_Fixture supplies the Window/display runtime, not this
    -- instrumented text provider. Establish its explicit post-attachment
    -- factory binding just as the maintained Label movement fixture does.
    control.bind_text_layout_factory(Reference.get_factory);
    control.measure(UNBOUNDED); control.arrange((0, 0, 200, 60)); control.draw(batch);
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Paragraph then paragraphs := paragraphs + 1; end if;
    end loop;
    after_draw := Reference.diagnostics;
    Clair.Test.Assertions.assert_true(reporter, paragraphs > 0 and then
      after_draw.live_layouts > before.live_layouts and then
      after_draw.live_paragraph_resources > before.live_paragraph_resources,
      "Real Reference-bound owned Label supplies genuine text resources and paragraph commands: commands=" &
      paragraphs'Image & " layouts=" & before.live_layouts'Image & "/" & after_draw.live_layouts'Image &
      " paragraphs=" & before.live_paragraph_resources'Image & "/" & after_draw.live_paragraph_resources'Image);
    clear_once(batch);
    control.set_text("Actual owned Label text");
    control.measure(UNBOUNDED); control.arrange((0, 0, 200, 60));
    Clair.Test.Assertions.assert_true(reporter,
      Reference.diagnostics.compute_attempts = after_draw.compute_attempts,
      "Equal text preserves the real Label shaping cache");
    published := control.get_measure_result;
    label_hold := Guiyom.Widget.Tester.retain_child_for_test(control.all, 1);
    declare
      before_terminal : constant Reference.Diagnostic_Snapshot := Reference.diagnostics;
      own_revision : constant Interfaces.Unsigned_64 := Guiyom.Widget.Tester.layout_revision_for_test(control.all);
      child_revision : constant Interfaces.Unsigned_64 := Guiyom.Widget.Tester.layout_revision_for_test(label_hold.all);
      rejected : Natural := 0;
    begin
      Guiyom.Widget.Tester.set_layout_revision_for_test(control.all, Interfaces.Unsigned_64'Last);
      begin control.measure(UNBOUNDED);
      exception when error : Program_Error =>
        if Ada.Exceptions.Exception_Message(error) /= "Guiyom.Drag_Surface: terminal layout revision" then raise; end if;
        rejected := rejected + 1;
      end;
      Guiyom.Widget.Tester.set_layout_revision_for_test(control.all, own_revision);
      Guiyom.Widget.Tester.set_layout_revision_for_test(label_hold.all, Interfaces.Unsigned_64'Last);
      begin control.measure(UNBOUNDED);
      exception when error : Program_Error =>
        if Ada.Exceptions.Exception_Message(error) /= "Guiyom.Drag_Surface: terminal Label revision" then raise; end if;
        rejected := rejected + 1;
      end;
      Guiyom.Widget.Tester.set_layout_revision_for_test(label_hold.all, child_revision);
      Clair.Test.Assertions.assert_true(reporter, rejected = 2 and then Reference.diagnostics = before_terminal
        and then control.get_measure_result = published,
        "Terminal self or Label revision refuses before Provider work and preserves published measurement");
    exception when others =>
      Guiyom.Widget.Tester.set_layout_revision_for_test(control.all, own_revision);
      Guiyom.Widget.Tester.set_layout_revision_for_test(label_hold.all, child_revision);
      raise;
    end;
    for child_intent in Boolean loop
      mutate_child := child_intent; mutated := False; refused := False;
      published := control.get_measure_result;
      control.set_text("Changed before scalar callback " & child_intent'Image);
      armed := True;
      Reference.set_operation_observer(observe'unrestricted_access);
      begin control.measure(UNBOUNDED);
      exception when error : Program_Error =>
        if Ada.Exceptions.Exception_Message(error) /=
          (if child_intent then "Guiyom.Drag_Surface: Label changed during child work"
           else "Guiyom.Drag_Surface: child changed during layout") then raise; end if;
        refused := True;
      end;
      Reference.set_operation_observer(null);
      Clair.Test.Assertions.assert_true(reporter, mutated and then not armed and then refused and then
        control.get_measure_result = published and then
        label_hold.get_parent = Guiyom.Widget.Widget_Access(control) and then
        Guiyom.Widget.Tester.child_count_for_test(control.all) = 1,
        "Real Provider scalar-intent reentry rejects stale parent measurement without replacing its live child");
      control.clear_size_policy; label_hold.clear_size_policy;
      control.measure(UNBOUNDED); control.arrange((0, 0, 200, 60));
      Clair.Test.Assertions.assert_true(reporter,
        control.get_measure_result.preferred.width > 0 and then control.get_geometry = (0, 0, 200, 60),
        "Fresh unchanged ordinary measurement and allocation recover after scalar reentry refusal");
    end loop;
    cleanup;
    Clair.Test.Assertions.assert_true(reporter,
      Reference.diagnostics.provider_references = before.provider_references and then
      Reference.diagnostics.live_layouts = before.live_layouts and then
      Reference.diagnostics.live_paragraph_resources = before.live_paragraph_resources,
      "Batch, surface, Window and session teardown restore exact text resource inventory");
  exception when others => cleanup; raise;
  end check_real_label_resources;

  procedure test_geometry_and_paint (reporter : in out Clair.Test.Reporter.Context) is
    use type Ada.Tags.Tag;
    theme : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    root : Guiyom.Widget.Widget_Access := null;
    other_root : Guiyom.Widget.Widget_Access := null;
    extreme_theme : Guiyom.Theme.Definition := theme;
    zero_theme : Guiyom.Theme.Definition := theme;
    control : Surface.Drag_Surface_Access := null;
    child : Guiyom.Widget.Widget_Access := null;
    measured, child_measured : Guiyom.Measure_Result;
    batch : Guiyom.Render_Commands.Batch;
    command, original_command : Guiyom.Render_Commands.Command;
    policy : Guiyom.Widget.Border_Policy := Guiyom.Widget.default_border_policy;
    original_child : Guiyom.Rect;
    original_measure : Guiyom.Measure_Result;
    custom : constant Guiyom.Color_RGBA := (180, 27, 65, 128);
    changed : Boolean;
    revision, root_revision : Interfaces.Unsigned_64;
    limits : constant Guiyom.Measure_Constraints :=
      (horizontal => (100, Guiyom.finite_limit(200)),
       vertical => (50, Guiyom.finite_limit(100)));
    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
    end check;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe(theme => theme);
    control := Surface.create("Drag source");
    attach_once(root, Guiyom.Widget.Widget_Access(control));
    child := Guiyom.Widget.Tester.retain_child_for_test(control.all, 1);
    check(Guiyom.Widget.Widget_Access(control).all'Tag = Surface.Object'Tag and then
      child.all'Tag = Guiyom.Widget.Label.Object'Tag and then
      Guiyom.Widget.Tester.child_count_for_test(control.all) = 1 and then
      not child.is_hit_test_enabled and then not control.is_focusable and then
      control.border_surface = Guiyom.Widget.Painted_Border_Surface,
      "Concrete nonfocusable surface owns one genuine passive Label");
    measured := measure_control(control, limits);
    child_measured := child.get_measure_result;
    check(child_measured.minimum.width >= 76 and then child_measured.minimum.height >= 34,
      "Original constraint minima reach the actual Label after exact 24 by 16 inset");
    check(measured.minimum =
      (Guiyom.Extent'Max(80, child_measured.minimum.width + 24),
       Guiyom.Extent'Max(32, child_measured.minimum.height + 16)) and then
      measured.preferred =
      (Guiyom.Extent'Max(160, child_measured.preferred.width + 24),
       Guiyom.Extent'Max(48, child_measured.preferred.height + 16)),
      "Unclipped measurement preserves canonical floors and real Label contribution");
    for scale in 1 .. 3 loop
      Guiyom.Widget.Tester.set_root_scales_for_test(root,
        (display_scale => (Interfaces.Integer_64(scale), 1),
         text_scale_factor => (1, 1), font_scale => (Interfaces.Integer_64(scale), 1)));
      check(measure_control(control, limits) = measured,
        "Display scale does not multiply logical padding or policy floors");
    end loop;
    control.arrange((7, 9, 101, 51));
    check(child.get_geometry =
      ((101 - Guiyom.Coord'Min(101, child_measured.preferred.width)) / 2,
       (51 - Guiyom.Coord'Min(51, child_measured.preferred.height)) / 2,
       Guiyom.Coord'Min(101, child_measured.preferred.width),
       Guiyom.Coord'Min(51, child_measured.preferred.height)),
      "Label centers in the whole allocation, without a second padding inset");
    for extent in 0 .. 1 loop
      control.arrange((0, 0, Guiyom.Coord(extent), Guiyom.Coord(extent)));
      check(child.get_geometry.width <= Guiyom.Coord(extent) and then
        child.get_geometry.height <= Guiyom.Coord(extent),
        "Zero and tiny allocations clamp actual Label extents");
    end loop;
    control.arrange((0, 0, 160, 48));
    revision := Guiyom.Widget.Tester.layout_revision_for_test(control.all);
    root_revision := Guiyom.Widget.Tester.layout_revision_for_test(root.all);
    for state in Boolean loop
      control.set_drag_over(state, changed);
      check(changed = state, "Initial normal is a no-op; entering accepted paint is one transition");
      clear_once(batch); control.draw(batch);
      command := batch.commands.first_element;
      check(command.action = Guiyom.Render_Commands.Inset_Round_Rect and then
        command.rrx = 0 and then command.rry = 0 and then
        command.rrw = 160 and then command.rrh = 48 and then
        command.rr_radius = 6 and then command.rr_border_width = (if state then 3 else 1) and then
        command.rr_border_color = theme.palette.Border and then
        command.rr_fill_color = theme.palette.Control_Bg
          (if state then Guiyom.Theme.Hovered else Guiyom.Theme.Normal),
        "Ordinary paint preserves exact canonical surface and accepted cue");
      control.set_drag_over(state, changed);
      check(not changed, "Repeated drag-over intent reports no transition");
    end loop;
    control.set_drag_over(False, changed);
    check(changed and then revision = Guiyom.Widget.Tester.layout_revision_for_test(control.all)
      and then root_revision = Guiyom.Widget.Tester.layout_revision_for_test(root.all)
      and then control.get_geometry = (0, 0, 160, 48),
      "Paint-only transitions preserve both layout revisions and allocation");
    original_child := child.get_geometry;
    original_measure := measure_control(control, UNBOUNDED);
    clear_once(batch); control.draw(batch);
    original_command := batch.commands.first_element;
    for display in Guiyom.Widget.Border_Display loop
      policy.display := display;
      policy.width := (Guiyom.Widget.Explicit_Border, 7);
      policy.color := (Guiyom.Widget.Explicit_Border, custom);
      control.set_border_policy(policy);
      for state in Boolean loop
        control.set_drag_over(state, changed);
        declare current_batch : Guiyom.Render_Commands.Batch; begin
          control.draw(current_batch); command := current_batch.commands.first_element;
          check(command.action = Guiyom.Render_Commands.Inset_Round_Rect and then
            command.rr_border_width = (if display = Guiyom.Widget.Border_Visible then 7 else 0) and then
            command.rr_border_color = custom and then command.rr_radius = 6 and then
            command.rr_fill_color = theme.palette.Control_Bg
              (if state then Guiyom.Theme.Hovered else Guiyom.Theme.Normal) and then
            child.get_geometry = original_child and then measure_control(control, UNBOUNDED) = original_measure,
            "Explicit border overrides both cue widths; Hidden and None suppress only inside border paint");
          clear_once(current_batch);
        exception when others => clear_once(current_batch); raise; end;
        check(batch.commands.first_element = original_command,
          "Already emitted command retains its original border snapshot after later policy changes");
      end loop;
    end loop;
    policy.display := Guiyom.Widget.Border_Visible;
    policy.width := (Guiyom.Widget.Explicit_Border, Guiyom.Extent'Last);
    control.set_border_policy(policy);
    for extent in 0 .. 3 loop
      control.arrange((0, 0, Guiyom.Coord(extent), Guiyom.Coord(extent)));
      declare tiny_batch : Guiyom.Render_Commands.Batch; begin
        control.draw(tiny_batch);
        for item of tiny_batch.commands loop
          if item.action = Guiyom.Render_Commands.Inset_Round_Rect then
            check(item.rr_radius <= Guiyom.Coord(extent) / 2 and then
              item.rr_border_width = Guiyom.Extent'Last and then
              item.rrw = Guiyom.Coord(extent) and then item.rrh = Guiyom.Coord(extent),
              "Tiny inside-border command bounds radius and preserves exact requested stroke without geometry overflow");
          end if;
        end loop;
        clear_once(tiny_batch);
      exception when others => clear_once(tiny_batch); raise; end;
    end loop;
    control.reset_border_policy;
    clear_once(batch);
    zero_theme.metrics.drag_surface_minimum_width := 0;
    zero_theme.metrics.drag_surface_minimum_height := 0;
    zero_theme.metrics.drag_surface_preferred_width := 0;
    zero_theme.metrics.drag_surface_preferred_height := 0;
    zero_theme.metrics.drag_surface_padding_horizontal := 0;
    zero_theme.metrics.drag_surface_padding_vertical := 0;
    zero_theme.metrics.drag_surface_corner_radius := 0;
    zero_theme.metrics.drag_surface_border_width := 0;
    zero_theme.metrics.drag_surface_drag_over_border_width := 0;
    other_root := Guiyom.Widget.Tester.create_root_endpoint_probe(theme => zero_theme);
    attach_once(other_root, Guiyom.Widget.Widget_Access(control));
    measured := measure_control(control, UNBOUNDED);
    check(measured = child.get_measure_result,
      "Reparent observes generic zero metrics without deleting the actual Label contribution");
    destroy_once(root);
    extreme_theme.metrics.drag_surface_padding_horizontal := Guiyom.Extent'Last;
    extreme_theme.metrics.drag_surface_padding_vertical := Guiyom.Extent'Last;
    root := Guiyom.Widget.Tester.create_root_endpoint_probe(theme => extreme_theme);
    attach_once(root, Guiyom.Widget.Widget_Access(control));
    measured := measure_control(control, UNBOUNDED);
    check(measured.minimum = (Guiyom.Extent'Last, Guiyom.Extent'Last) and then
      measured.preferred = measured.minimum,
      "Extreme positive padding saturates doubled inset and unbounded measurement without overflow");
    release_once(child);
    destroy_once(other_root); destroy_once(root);
    check_real_label_resources(reporter);
  exception when others =>
    clear_once(batch);
    if child /= null then release_once(child); end if;
    destroy_once(other_root); destroy_once(root); raise;
  end test_geometry_and_paint;

  procedure test_handlers_and_failures (reporter : in out Clair.Test.Reporter.Context) is
    root : Guiyom.Widget.Widget_Access := null;
    control : Surface.Drag_Surface_Access := null;
    context : aliased constant Natural := 0;
    calls : array (1 .. 6) of Natural := [others => 0];
    fail_at : Natural := 0;
    locked_calls : Natural := 0;
    revision : Interfaces.Unsigned_64;
    holds : Natural;
    offer : Guiyom.DnD.Offer := Guiyom.DnD.EMPTY_OFFER;
    result : Boolean := False;
    procedure observed (sender : access Surface.Object'class; data : System.Address; index : Positive) is
    begin
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Widget_Access(sender) = Guiyom.Widget.Widget_Access(control)
        and then data = context'Address, "Each typed hook receives exact sender and borrowed context");
      if Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(root.all) then
        locked_calls := locked_calls + 1;
      end if;
      calls(index) := calls(index) + 1;
      if fail_at = index then
        fail_at := 0;
        raise Constraint_Error with "Drag Surface callback failure";
      end if;
    end observed;
    function start (sender : access Surface.Object'class; user_data : System.Address) return Guiyom.DnD.Offer is
    begin observed(sender, user_data, 1); return Guiyom.DnD.make_text_offer("Payload"); end start;
    function accept_offer (sender : access Surface.Object'class; offer : Guiyom.DnD.Offer;
      user_data : System.Address) return Boolean is
    begin observed(sender, user_data, 2); return Guiyom.DnD.text(offer) = "Payload"; end accept_offer;
    procedure enter (sender : access Surface.Object'class; user_data : System.Address) is
    begin observed(sender, user_data, 3); end enter;
    procedure leave (sender : access Surface.Object'class; user_data : System.Address) is
    begin observed(sender, user_data, 4); end leave;
    function drop (sender : access Surface.Object'class; offer : Guiyom.DnD.Offer;
      user_data : System.Address) return Boolean is
    begin observed(sender, user_data, 5); return Guiyom.DnD.text(offer) = "Payload"; end drop;
    procedure finished (sender : access Surface.Object'class; result : Guiyom.DnD.Terminal_Result;
      user_data : System.Address) is
      use type Guiyom.DnD.Terminal_Result;
    begin
      observed(sender, user_data, 6);
      Clair.Test.Assertions.assert_true(reporter, result = Guiyom.DnD.Dropped,
        "Finished hook receives the unmodified terminal result");
    end finished;
    callbacks : constant Surface.Handlers :=
      (start'unrestricted_access, accept_offer'unrestricted_access,
       enter'unrestricted_access, leave'unrestricted_access,
       drop'unrestricted_access, finished'unrestricted_access);
    procedure invoke (index : Positive) is
    begin
      case index is
        when 1 => offer := control.on_drag_start;
        when 2 => result := control.on_drag_accept(Guiyom.DnD.make_text_offer("Payload"));
        when 3 => control.on_drag_enter;
        when 4 => control.on_drag_leave;
        when 5 => result := control.on_drag_drop(Guiyom.DnD.make_text_offer("Payload"));
        when 6 => control.on_drag_finished(Guiyom.DnD.Dropped);
        when others => raise Program_Error;
      end case;
    end invoke;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    control := Surface.create("Callbacks");
    attach_once(root, Guiyom.Widget.Widget_Access(control));
    offer := control.on_drag_start;
    Clair.Test.Assertions.assert_true(reporter, not Guiyom.DnD.is_present(offer) and then
      not control.on_drag_accept(Guiyom.DnD.make_text_offer("Payload")) and then
      not control.on_drag_drop(Guiyom.DnD.make_text_offer("Payload")),
      "Unregistered typed hooks return empty or false without implicit target policy");
    control.on_drag_enter; control.on_drag_leave; control.on_drag_finished(Guiyom.DnD.Cancelled);
    revision := Guiyom.Widget.Tester.layout_revision_for_test(root.all);
    holds := Guiyom.Widget.Tester.active_reference_count_for_test(control.all);
    control.set_handlers(callbacks, context'Address);
    control.set_handlers(callbacks, context'Address);
    Clair.Test.Assertions.assert_true(reporter,
      revision = Guiyom.Widget.Tester.layout_revision_for_test(root.all) and then
      Guiyom.Widget.Tester.active_reference_count_for_test(control.all) = holds and then
      (for all index in calls'Range => calls(index) = 0),
      "Atomic borrowed registration is passive and acquires no owned Widget hold");
    for index in calls'Range loop
      fail_at := index;
      declare raised : Boolean := False; begin
        begin invoke(index);
        exception when error : Constraint_Error =>
          if Ada.Exceptions.Exception_Message(error) /= "Drag Surface callback failure" then raise; end if;
          raised := True;
        end;
        Clair.Test.Assertions.assert_true(reporter, raised and then calls(index) = 1,
          "Each of six raising hooks propagates its original exception once");
      end;
      invoke(index);
      Clair.Test.Assertions.assert_true(reporter, calls(index) = 2,
        "A distinct invocation succeeds after each callback failure");
    end loop;
    Clair.Test.Assertions.assert_true(reporter, Guiyom.DnD.text(offer) = "Payload" and then result
      and then locked_calls = 0 and then
      Guiyom.Widget.Tester.active_reference_count_for_test(control.all) = holds,
      "Typed return values and off-root invocation preserve exact caller-owned lifetime");
    control.set_handlers((others => <>));
    for index in calls'Range loop invoke(index); end loop;
    Clair.Test.Assertions.assert_true(reporter,
      (for all index in calls'Range => calls(index) = 2) and then
      not Guiyom.DnD.is_present(offer) and then not result,
      "Clearing the whole record suppresses all later hook calls");
    destroy_once(root);
  exception when others => destroy_once(root); raise;
  end test_handlers_and_failures;

  procedure test_reentry_and_retirement (reporter : in out Clair.Test.Reporter.Context) is
    type Mode is (Self_Clear, Replace, Destroy_Root);
    requested : Mode := Self_Clear;
    root : Guiyom.Widget.Widget_Access := null;
    control : Surface.Drag_Surface_Access := null;
    held : Guiyom.Widget.Widget_Access := null;
    first_context, next_context : aliased constant Natural := 0;
    first_calls, next_calls : Natural := 0;
    completed : Boolean := False;
    procedure replacement (sender : access Surface.Object'class; user_data : System.Address) is
    begin
      next_calls := next_calls + 1;
      Clair.Test.Assertions.assert_true(reporter, user_data = next_context'Address and then
        Guiyom.Widget.Widget_Access(sender) = Guiyom.Widget.Widget_Access(control) and then
        not Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(root.all),
        "Nested replacement observes its own paired context outside the root boundary");
    end replacement;
    procedure handler (sender : access Surface.Object'class; user_data : System.Address) is
    begin
      first_calls := first_calls + 1;
      Clair.Test.Assertions.assert_true(reporter, user_data = first_context'Address and then
        not Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(root.all),
        "Original callback snapshots its context and runs off-root before reentry");
      case requested is
        when Self_Clear =>
          sender.set_handlers((others => <>)); sender.set_text("Changed in callback"); sender.on_drag_enter;
        when Replace =>
          sender.set_handlers((on_enter => replacement'unrestricted_access, others => <>), next_context'Address);
          sender.on_drag_enter;
        when Destroy_Root =>
          control := null; destroy_once(root);
      end case;
      completed := True;
    end handler;
  begin
    for action in Mode loop
      requested := action; completed := False; first_calls := 0; next_calls := 0;
      root := Guiyom.Widget.Tester.create_root_endpoint_probe;
      control := Surface.create("Reentry"); attach_once(root, Guiyom.Widget.Widget_Access(control));
      control.set_handlers((on_enter => handler'unrestricted_access, others => <>), first_context'Address);
      held := Guiyom.Widget.Widget_Access(control);
      if not Guiyom.Widget.retain_live(held) then raise Program_Error; end if;
      control.on_drag_enter;
      Clair.Test.Assertions.assert_true(reporter, completed and then first_calls = 1 and then
        next_calls = (if action = Replace then 1 else 0),
        "Self-clear or replacement affects nested calls while the copied callback completes once");
      if action = Destroy_Root then
        declare refused : Natural := 0; changed : Boolean; begin
          begin Surface.Object(held.all).set_handlers((others => <>));
          exception when error : Program_Error =>
            if Ada.Exceptions.Exception_Message(error) /= "Guiyom.Drag_Surface: operation requires Alive" then raise; end if;
            refused := refused + 1;
          end;
          begin Surface.Object(held.all).on_drag_enter;
          exception when error : Program_Error =>
            if Ada.Exceptions.Exception_Message(error) /= "Guiyom.Drag_Surface: operation requires Alive" then raise; end if;
            refused := refused + 1;
          end;
          begin Surface.Object(held.all).set_drag_over(True, changed);
          exception when error : Program_Error =>
            if Ada.Exceptions.Exception_Message(error) /= "Guiyom.Drag_Surface: operation requires Alive" then raise; end if;
            refused := refused + 1;
          end;
          Clair.Test.Assertions.assert_true(reporter, root = null and then control = null and then refused = 3,
            "Retained retired storage rejects registration, hook and paint setter before invoking user code");
        end;
      end if;
      release_once(held);
      destroy_once(root); control := null;
    end loop;
  exception when others =>
    destroy_once(root); control := null;
    if held /= null then release_once(held); end if;
    raise;
  end test_reentry_and_retirement;

  procedure test_child_ownership (reporter : in out Clair.Test.Reporter.Context) is
    root : Guiyom.Widget.Widget_Access := null;
    destination : Guiyom.Widget.Widget_Access := null;
    control : Surface.Drag_Surface_Access := null;
    child, extra : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    measured : Guiyom.Measure_Result;
    refused : Boolean;
  begin
    -- Exercise public remove, reparent and logical child destruction separately.
    for operation in 1 .. 3 loop
      root := Guiyom.Widget.Tester.create_root_endpoint_probe;
      destination := Guiyom.Widget.Tester.create_root_endpoint_probe;
      control := Surface.create("Owned"); attach_once(root, Guiyom.Widget.Widget_Access(control));
      child := Guiyom.Widget.Tester.retain_child_for_test(control.all, 1);
      extra := Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create("Extra"));
      refused := False;
      begin control.add_child(extra);
      exception when error : Program_Error =>
        if Ada.Exceptions.Exception_Message(error) /=
          "Guiyom.Drag_Surface: only its original Label is admitted" then raise; end if;
        refused := True;
      end;
      Clair.Test.Assertions.assert_true(reporter, refused and then extra.get_parent = null and then
        child.get_parent = Guiyom.Widget.Widget_Access(control) and then
        Guiyom.Widget.Tester.child_count_for_test(control.all) = 1,
        "Extra child admission refuses before altering either tree");
      destroy_once(extra);
      case operation is
        when 1 => control.remove_child(child);
        when 2 => destination.add_child(child);
        when 3 =>
          declare operand : Guiyom.Widget.Widget_Access := child; begin
            destroy_once(operand);
          end;
      end case;
      refused := False;
      begin control.set_text("No replacement");
      exception when error : Program_Error =>
        if Ada.Exceptions.Exception_Message(error) /= "Guiyom.Drag_Surface: Label was detached" then raise; end if;
        refused := True;
      end;
      Clair.Test.Assertions.assert_true(reporter, refused and then
        Guiyom.Widget.Tester.child_count_for_test(control.all) = 0,
        "Committed detachment clears the owned alias and permanently refuses text replacement");
      extra := Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create("Replacement"));
      refused := False;
      begin control.add_child(extra);
      exception when error : Program_Error =>
        if Ada.Exceptions.Exception_Message(error) /=
          "Guiyom.Drag_Surface: only its original Label is admitted" then raise; end if;
        refused := True;
      end;
      Clair.Test.Assertions.assert_true(reporter, refused and then extra.get_parent = null,
        "Permanent empty state cannot adopt an arbitrary replacement Label");
      destroy_once(extra);
      measured := measure_control(control, UNBOUNDED);
      control.arrange((0, 0, 19, 13));
      clear_once(batch); control.draw(batch);
      Clair.Test.Assertions.assert_true(reporter,
        measured.minimum.width <= measured.preferred.width and then
        measured.minimum.height <= measured.preferred.height and then
        Natural(batch.commands.length) = 1 and then
        batch.commands.first_element.action = Guiyom.Render_Commands.Inset_Round_Rect,
        "Detached surface retains valid empty measurement and surface-only paint");
      clear_once(batch);
      if operation = 1 then
        declare operand : Guiyom.Widget.Widget_Access := child; begin
          destroy_once(operand);
        end;
      end if;
      release_once(child);
      destroy_once(destination); destroy_once(root); control := null;
    end loop;
  exception when others =>
    clear_once(batch);
    destroy_once(extra);
    if child /= null then release_once(child); end if;
    destroy_once(destination); destroy_once(root); control := null; raise;
  end test_child_ownership;

  procedure test_window_drag_route (reporter : in out Clair.Test.Reporter.Context) is
    use type Guiyom.DnD.Terminal_Result;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    initialized : Boolean := False;
    source, target : Surface.Drag_Surface_Access := null;
    starts, enters, leaves, drops, finishes : Natural := 0;
    changed_enters : Natural := 0;
    terminal : Guiyom.DnD.Terminal_Result := Guiyom.DnD.Cancelled;
    source_context, target_context : aliased constant Natural := 0;
    function start (sender : access Surface.Object'class; user_data : System.Address) return Guiyom.DnD.Offer is
    begin
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Widget_Access(sender) = Guiyom.Widget.Widget_Access(source) and then
        user_data = source_context'Address, "Window routes source start to the concrete surface, not its passive Label");
      starts := starts + 1; return Guiyom.DnD.make_text_offer("Concrete drag payload");
    end start;
    function accept_offer (sender : access Surface.Object'class; offer : Guiyom.DnD.Offer;
      user_data : System.Address) return Boolean is
    begin
      return Guiyom.Widget.Widget_Access(sender) = Guiyom.Widget.Widget_Access(target)
        and then user_data = target_context'Address and then Guiyom.DnD.is_present(offer);
    end accept_offer;
    procedure enter (sender : access Surface.Object'class; user_data : System.Address) is
      changed : Boolean;
    begin
      Clair.Test.Assertions.assert_true(reporter, user_data = target_context'Address,
        "Window target-enter retains its borrowed paired context");
      enters := enters + 1; sender.set_drag_over(True, changed);
      if changed then changed_enters := changed_enters + 1; end if;
    end enter;
    procedure leave (sender : access Surface.Object'class; user_data : System.Address) is
      changed : Boolean;
    begin
      Clair.Test.Assertions.assert_true(reporter, user_data = target_context'Address,
        "Window target-leave retains its borrowed paired context");
      leaves := leaves + 1; sender.set_drag_over(False, changed);
      Clair.Test.Assertions.assert_true(reporter, changed, "Terminal leave clears the actual accepted paint cue once");
    end leave;
    function drop (sender : access Surface.Object'class; offer : Guiyom.DnD.Offer;
      user_data : System.Address) return Boolean is
    begin
      drops := drops + 1;
      return Guiyom.Widget.Widget_Access(sender) = Guiyom.Widget.Widget_Access(target)
        and then user_data = target_context'Address and then Guiyom.DnD.text(offer) = "Concrete drag payload";
    end drop;
    procedure finished (sender : access Surface.Object'class; result : Guiyom.DnD.Terminal_Result;
      user_data : System.Address) is
    begin
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Widget_Access(sender) = Guiyom.Widget.Widget_Access(source) and then
        user_data = source_context'Address, "Window terminal returns to the retained concrete source");
      finishes := finishes + 1; terminal := result;
    end finished;
    procedure dispatch (kind : Guiyom.Events.Event_Type; x, y : Guiyom.Coord) is
    begin
      if kind = Guiyom.Events.Mouse_Motion then
        declare event : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Motion, source => Guiyom.Events.Synthetic_Input,
           motion => (x, y), others => <>); begin
          Guiyom.Widget.Window.Tester.dispatch_event_for_test(window, kind, event'access);
        end;
      elsif kind = Guiyom.Events.Mouse_Button_Press then
        declare event : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Press, source => Guiyom.Events.Synthetic_Input,
           button => (x => x, y => y, which => Guiyom.Events.Left, others => <>), others => <>); begin
          Guiyom.Widget.Window.Tester.dispatch_event_for_test(window, kind, event'access);
        end;
      else
        declare event : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Release, source => Guiyom.Events.Synthetic_Input,
           button => (x => x, y => y, which => Guiyom.Events.Left, others => <>), others => <>); begin
          Guiyom.Widget.Window.Tester.dispatch_event_for_test(window, kind, event'access);
        end;
      end if;
    end dispatch;
    procedure cleanup is
    begin
      source := null; target := null;
      if not window.is_null then
        declare operand : Guiyom.Widget.Window.Handle := window; begin
          window := Guiyom.Widget.Window.NULL_HANDLE;
          Guiyom.Widget.Window.destroy(operand);
        exception when error : others => stop_failed_fixture(error); end;
      end if;
      if initialized then
        initialized := False;
        begin Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
        exception when error : others => stop_failed_fixture(error); end;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    window := Guiyom.Widget.Window.create(context => session'unchecked_access,
      initial_client_size => (320, 160), title => "Concrete surface route");
    Guiyom.Widget.Window.Tester.arrange_for_test(window, (0, 0, 320, 160));
    window.set_visible(True);
    source := Surface.create("Source");
    begin window.add_child(Guiyom.Widget.Widget_Access(source));
    exception when error : others => stop_failed_fixture(error); end;
    -- Source is already tree-owned if the second constructor fails.
    target := Surface.create("Target");
    begin window.add_child(Guiyom.Widget.Widget_Access(target));
    exception when error : others => stop_failed_fixture(error); end;
    source.set_handlers((on_start => start'unrestricted_access, on_finished => finished'unrestricted_access,
      others => <>), source_context'Address);
    target.set_handlers((on_accept => accept_offer'unrestricted_access, on_enter => enter'unrestricted_access,
      on_leave => leave'unrestricted_access, on_drop => drop'unrestricted_access, others => <>), target_context'Address);
    source.measure(UNBOUNDED); target.measure(UNBOUNDED);
    source.arrange((10, 20, 100, 80)); target.arrange((180, 20, 100, 80));
    dispatch(Guiyom.Events.Mouse_Button_Press, 60, 60);
    dispatch(Guiyom.Events.Mouse_Motion, 230, 60);
    dispatch(Guiyom.Events.Mouse_Motion, 231, 60);
    dispatch(Guiyom.Events.Mouse_Button_Release, 231, 60);
    Clair.Test.Assertions.assert_true(reporter, starts = 1 and then enters = 1 and then changed_enters = 1
      and then leaves = 1 and then drops = 1 and then finishes = 1 and then terminal = Guiyom.DnD.Dropped,
      "Actual Window routing delivers one concrete drop and terminal; unchanged-target motion adds no enter");
    cleanup;
  exception when others => cleanup; raise;
  end test_window_drag_route;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario(reporter, "Drag Surface ordinary geometry and paint", test_geometry_and_paint'access);
    Clair.Test.Reporter.run_scenario(reporter, "Drag Surface typed handlers and failures", test_handlers_and_failures'access);
    Clair.Test.Reporter.run_scenario(reporter, "Drag Surface callback reentry and retirement", test_reentry_and_retirement'access);
    Clair.Test.Reporter.run_scenario(reporter, "Drag Surface owned Label detachment", test_child_ownership'access);
    Clair.Test.Reporter.run_scenario(reporter, "Drag Surface actual Window routing", test_window_drag_route'access);
  end run;
end Tests.Drag_Surface;
