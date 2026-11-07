-- ============================================================================
-- tests-theme_observation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Fonts;
with Guiyom.Render_Commands;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Render_Resources;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Theme;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Tester;
with Guiyom.Widget.Label.Presentation;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Text_Field.Tester;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;
with System;

package body Tests.Theme_Observation is

  use type Clair.Status.Code;
  use type Guiyom.Coord;
  use type Guiyom.Theme.Definition;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Fonts.Description;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Widget.Label.Horizontal_Alignment;
  use type Guiyom.Widget.Text_Field.Text_Field_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Color_RGBA;
  use type System.Address;

  probe_finalize_count : aliased Natural := 0;
  theme_capture_count  : aliased Natural := 0;

  type Definition_Reference is access constant Guiyom.Theme.Definition;
  type Window_Handle_Access is access all Guiyom.Widget.Window.Handle;

  UNBOUNDED_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
     vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit));

  protected type Start_Gate is
    entry wait;
    procedure open;
  private
    opened : Boolean := False;
  end Start_Gate;

  protected body Start_Gate is
    entry wait when opened is
    begin
      null;
    end wait;

    procedure open is
    begin
      opened := True;
    end open;
  end Start_Gate;

  type Start_Gate_Access is access all Start_Gate;

  protected type Race_Result is
    procedure record_failure;
    function failures return Natural;
  private
    failure_count : Natural := 0;
  end Race_Result;

  protected body Race_Result is
    procedure record_failure is
    begin
      failure_count := failure_count + 1;
    end record_failure;

    function failures return Natural is
    begin
      return failure_count;
    end failures;
  end Race_Result;

  type Race_Result_Access is access all Race_Result;

  protected type Destroy_Gate is
    entry wait_until_ready;
    procedure mark_ready;
    entry wait_until_destroyed;
    procedure mark_destroyed;
  private
    ready     : Boolean := False;
    destroyed : Boolean := False;
  end Destroy_Gate;

  protected body Destroy_Gate is
    entry wait_until_ready when ready is
    begin
      null;
    end wait_until_ready;

    procedure mark_ready is
    begin
      ready := True;
    end mark_ready;

    entry wait_until_destroyed when destroyed is
    begin
      null;
    end wait_until_destroyed;

    procedure mark_destroyed is
    begin
      destroyed := True;
    end mark_destroyed;
  end Destroy_Gate;

  type Destroy_Gate_Access is access all Destroy_Gate;

  task type Theme_Setter
    (target : Window_Handle_Access;
     first  : Definition_Reference;
     second : Definition_Reference;
     gate   : Start_Gate_Access;
     result : Race_Result_Access);

  task body Theme_Setter is
  begin
    gate.wait;
    for index in 1 .. 100 loop
      if index mod 2 = 1 then
        target.all.set_theme (first.all);
      else
        target.all.set_theme (second.all);
      end if;
    end loop;
  exception
    when others =>
      result.record_failure;
  end Theme_Setter;

  task type Theme_Reader
    (target   : Guiyom.Widget.Widget_Access;
     fallback : Definition_Reference;
     first    : Definition_Reference;
     second   : Definition_Reference;
     gate     : Start_Gate_Access;
     result   : Race_Result_Access);

  task body Theme_Reader is
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    valid    : Boolean;
    samples  : Natural := 0;
  begin
    gate.wait;
    while samples < 1_000 loop
      samples := samples + 1;
      Guiyom.Widget.capture_theme (target.all, observed, revision);

      if revision = Guiyom.Theme.INITIAL_REVISION then
        valid := observed = fallback.all;
      elsif Natural(revision) mod 2 = 1 then
        valid := observed = first.all;
      else
        valid := observed = second.all;
      end if;

      if not valid then
        result.record_failure;
        exit;
      end if;
    end loop;
  exception
    when others =>
      result.record_failure;
  end Theme_Reader;

  task type Reparent_Mover
    (target : Guiyom.Widget.Widget_Access;
     first  : Window_Handle_Access;
     second : Window_Handle_Access;
     gate   : Start_Gate_Access;
     result : Race_Result_Access);

  task body Reparent_Mover is
  begin
    gate.wait;
    for index in 1 .. 100 loop
      if index mod 2 = 1 then
        second.all.add_child (target);
      else
        first.all.add_child (target);
      end if;
    end loop;
  exception
    when others =>
      result.record_failure;
  end Reparent_Mover;

  task type Reparent_Reader
    (target   : Guiyom.Widget.Widget_Access;
     fallback : Definition_Reference;
     first    : Definition_Reference;
     second   : Definition_Reference;
     gate     : Start_Gate_Access;
     result   : Race_Result_Access);

  task body Reparent_Reader is
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    samples  : Natural := 0;
  begin
    gate.wait;
    while samples < 1_000 loop
      samples := samples + 1;
      Guiyom.Widget.capture_theme (target.all, observed, revision);

      if not
        ((revision = Guiyom.Theme.INITIAL_REVISION and then
         observed = fallback.all) or else
         (revision = 1 and then
          (observed = first.all or else observed = second.all)))
      then
        result.record_failure;
        exit;
      end if;
    end loop;
  exception
    when others =>
      result.record_failure;
  end Reparent_Reader;

  task type Destroy_Observer
    (target : Guiyom.Widget.Widget_Access;
     gate   : Destroy_Gate_Access;
     result : Race_Result_Access);

  task body Destroy_Observer is
    retained : Boolean := False;
    rejected : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (target);
    if not retained then
      result.record_failure;
    end if;

    gate.mark_ready;

    if retained then
      gate.wait_until_destroyed;
      begin
        declare
          observed : constant Guiyom.Theme.Definition := target.all.get_theme;
        begin
          result.record_failure;
          if not Guiyom.Theme.is_valid (observed) then
            result.record_failure;
          end if;
        end;
      exception
        when Program_Error =>
          rejected := True;
      end;

      if not rejected then
        result.record_failure;
      end if;

      retained := False;
      Guiyom.Widget.release_live (target);
    end if;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (target);
      end if;
      result.record_failure;
  end Destroy_Observer;

  type Test_Fixture is limited record
    session             : aliased Guiyom.Session.Context;
    first_window        : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    second_window       : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
  end record;

  procedure finalize (fixture : in out Test_Fixture);

  procedure initialize (fixture : in out Test_Fixture) is
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (fixture.session);
    fixture.session_initialized := True;

    fixture.first_window := Guiyom.Widget.Window.create
                              (context             => fixture.session'unchecked_access,
                               initial_client_size =>
                                 (width  => Guiyom.Extent(640),
                                  height => Guiyom.Extent(480)),
                               title               => "Theme first");
    fixture.second_window := Guiyom.Widget.Window.create
                               (context             => fixture.session'unchecked_access,
                                initial_client_size =>
                                  (width  => Guiyom.Extent(640),
                                   height => Guiyom.Extent(480)),
                                title               => "Theme second");
  exception
    when others =>
      finalize (fixture);
      raise;
  end initialize;

  procedure finalize (fixture : in out Test_Fixture) is
  begin
    if not fixture.second_window.is_null then
      Guiyom.Widget.Window.destroy (fixture.second_window);
    end if;

    if not fixture.first_window.is_null then
      Guiyom.Widget.Window.destroy (fixture.first_window);
    end if;

    if fixture.session_initialized then
      Guiyom.Session.Reference_Runtime_Fixture.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;
  end finalize;

  procedure test_detached_and_attached_snapshots
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    widget : Guiyom.Widget.Widget_Access := null;
    expected : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    widget := Guiyom.Widget.Tester.create_probe (probe_finalize_count'access);

    Guiyom.Widget.capture_theme (widget.all, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       observed = Guiyom.Theme.default_definition and then
         revision = Guiyom.Theme.INITIAL_REVISION,
       "An unattached Widget must observe the canonical unbound Theme.");

    expected.palette.background := Guiyom.COLOR_BLACK;
    fixture.first_window.set_theme (expected);
    fixture.first_window.add_child (widget);
    Guiyom.Widget.capture_theme (widget.all, observed, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       observed = expected and then revision = 1,
       "An attached Widget must observe its Window Theme snapshot.");

    observed.palette.background :=
      Guiyom.Theme.default_definition.palette.background;
    Guiyom.Widget.capture_theme (widget.all, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       observed = expected and then revision = 1,
       "A caller mutation must not alias Window-owned Theme storage.");

    fixture.first_window.remove_child (widget);
    Guiyom.Widget.capture_theme (widget.all, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       observed = Guiyom.Theme.default_definition and then
         revision = Guiyom.Theme.INITIAL_REVISION,
       "A detached Widget must return to the canonical unbound Theme.");

    Guiyom.Widget.destroy (widget);
    finalize (fixture);
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.destroy (widget);
      end if;
      finalize (fixture);
      raise;
  end test_detached_and_attached_snapshots;

  procedure test_distinct_windows_and_no_parent_walk
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    trap : Guiyom.Widget.Widget_Access := null;
    leaf : Guiyom.Widget.Widget_Access := null;
    other : Guiyom.Widget.Widget_Access := null;
    first_definition : Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    second_definition : Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    first_definition.palette.background  := Guiyom.COLOR_BLACK;
    second_definition.palette.background := Guiyom.COLOR_TRANSPARENT;
    fixture.first_window.set_theme (first_definition);
    fixture.second_window.set_theme (second_definition);

    theme_capture_count := 0;
    trap                := Guiyom.Widget.Tester.create_theme_capture_trap
      (theme_capture_count'access);
    leaf  := Guiyom.Widget.Tester.create_probe (probe_finalize_count'access);
    other := Guiyom.Widget.Tester.create_probe (probe_finalize_count'access);

    fixture.first_window.add_child (trap);
    trap.add_child (leaf);
    fixture.second_window.add_child (other);

    Guiyom.Widget.Tester.set_parent_reference_only_for_test (leaf.all, null);
    begin
      Guiyom.Widget.capture_theme (leaf.all, observed, revision);
    exception
      when others =>
        Guiyom.Widget.Tester.set_parent_reference_only_for_test
          (leaf.all, trap);
        raise;
    end;
    Guiyom.Widget.Tester.set_parent_reference_only_for_test (leaf.all, trap);

    Clair.Test.Assertions.assert_true
      (reporter,
       observed = first_definition and then revision = 1,
       "Theme observation must use the cached Window boundary, not parent.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       theme_capture_count,
       0,
       "Theme observation must not dispatch through an intermediate parent.");

    Guiyom.Widget.capture_theme (other.all, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       observed = second_definition and then revision = 1,
       "Widgets in different Windows must observe distinct Themes.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_distinct_windows_and_no_parent_walk;

  procedure test_concurrent_set_and_observe
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    widget : Guiyom.Widget.Widget_Access := null;
    fallback : aliased Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    first : aliased Guiyom.Theme.Definition := fallback;
    second : aliased Guiyom.Theme.Definition := fallback;
    gate : aliased Start_Gate;
    result : aliased Race_Result;
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    first.palette.background  := Guiyom.COLOR_BLACK;
    second.palette.background := Guiyom.COLOR_TRANSPARENT;
    widget                    :=
      Guiyom.Widget.Tester.create_probe (probe_finalize_count'access);
    fixture.first_window.add_child (widget);

    declare
      setter : Theme_Setter
        (fixture.first_window'unchecked_access,
         first'unchecked_access,
         second'unchecked_access,
         gate'unchecked_access,
         result'unchecked_access);
      reader : Theme_Reader
        (widget,
         fallback'unchecked_access,
         first'unchecked_access,
         second'unchecked_access,
         gate'unchecked_access,
         result'unchecked_access);
      pragma unreferenced (setter, reader);
    begin
      gate.open;
    end;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       result.failures,
       0,
       "Concurrent Theme publication and observation must remain coherent.");

    Guiyom.Widget.capture_theme (widget.all, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       observed = second and then Natural(revision) = 100,
       "The final observed Theme pair must match the final publication.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_concurrent_set_and_observe;

  procedure test_reparent_and_destroy_safety
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    widget : Guiyom.Widget.Widget_Access := null;
    destroy_target : Guiyom.Widget.Widget_Access := null;
    fallback : aliased Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    first : aliased Guiyom.Theme.Definition := fallback;
    second : aliased Guiyom.Theme.Definition := fallback;
    gate : aliased Start_Gate;
    destroy_sync : aliased Destroy_Gate;
    result : aliased Race_Result;
  begin
    initialize (fixture);
    first.palette.background  := Guiyom.COLOR_BLACK;
    second.palette.background := Guiyom.COLOR_TRANSPARENT;
    fixture.first_window.set_theme (first);
    fixture.second_window.set_theme (second);

    widget := Guiyom.Widget.Tester.create_probe (probe_finalize_count'access);
    fixture.first_window.add_child (widget);
    declare
      mover : Reparent_Mover
        (widget,
         fixture.first_window'unchecked_access,
         fixture.second_window'unchecked_access,
         gate'unchecked_access,
         result'unchecked_access);
      reader : Reparent_Reader
        (widget,
         fallback'unchecked_access,
         first'unchecked_access,
         second'unchecked_access,
         gate'unchecked_access,
         result'unchecked_access);
      pragma unreferenced (mover, reader);
    begin
      gate.open;
    end;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       result.failures,
       0,
       "Reparent observation must return only old, new, or " &
         "detached snapshots.");

    destroy_target := Guiyom.Widget.Tester.create_probe
      (probe_finalize_count'access);
    fixture.first_window.add_child (destroy_target);
    declare
      observer : Destroy_Observer
        (destroy_target,
         destroy_sync'unchecked_access,
         result'unchecked_access);
      owned : Guiyom.Widget.Widget_Access := destroy_target;
      pragma unreferenced (observer);
    begin
      destroy_sync.wait_until_ready;
      begin
        Guiyom.Widget.destroy (owned);
        if owned /= null then
          result.record_failure;
        end if;
      exception
        when others =>
          destroy_sync.mark_destroyed;
          raise;
      end;
      destroy_sync.mark_destroyed;
    end;
    destroy_target := null;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       result.failures,
       0,
       "Logical destruction must reject observation while retention " &
         "prevents UAF.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_reparent_and_destroy_safety;

  procedure test_text_field_cache_propagation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    text_color : Guiyom.Color_RGBA;
    placeholder_color : Guiyom.Color_RGBA;
    original_text_color : Guiyom.Color_RGBA;
    original_placeholder_color : Guiyom.Color_RGBA;
    layouts_ready : Boolean;
    cache_valid : Boolean;
    revision : Guiyom.Theme.Revision;
    root_parent : Guiyom.Widget.Widget_Access := null;
    parent : Guiyom.Widget.Widget_Access;
    node : Guiyom.Widget.Widget_Access;
  begin
    initialize (fixture);
    field := Guiyom.Widget.Text_Field.create ("Theme cache");

    root_parent :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (fixture.first_window);
    parent := root_parent;
    for index in 1 .. 64 loop
      node := Guiyom.Widget.Tester.create_probe (probe_finalize_count'access);
      parent.add_child (node);
      parent := node;
    end loop;
    parent.add_child (Guiyom.Widget.Widget_Access(field));
    Guiyom.Widget.release_live (root_parent);
    root_parent := null;

    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_layout_colors_for_test
      (field.all,
       original_text_color,
       original_placeholder_color,
       layouts_ready);

    definition.palette.text       := Guiyom.COLOR_WHITE;
    definition.palette.text_muted := Guiyom.COLOR_TRANSPARENT;
    fixture.first_window.set_theme (definition);

    Guiyom.Widget.Text_Field.Tester.capture_layout_colors_for_test
      (field.all, text_color, placeholder_color, layouts_ready);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       layouts_ready,
       "An attached Text Field must retain both cached layouts.");
    Clair.Test.Assertions.assert_true
      (reporter,
       text_color = original_text_color and then
         placeholder_color = original_placeholder_color and then
         cache_valid and then revision = Guiyom.Theme.INITIAL_REVISION,
       "Theme mutation must not eagerly update an unused Text Field cache.");

    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_layout_colors_for_test
      (field.all, text_color, placeholder_color, layouts_ready);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       text_color =
         (definition.palette.text) and then
       placeholder_color =
         (definition.palette.text_muted) and then
       cache_valid and then revision = 1,
       "The next measure must synchronize the latest Text Field Theme cache.");

    definition.palette.text := Guiyom.COLOR_BLACK;
    fixture.first_window.set_theme (definition);
    definition.palette.text := Guiyom.COLOR_TRANSPARENT;
    fixture.first_window.set_theme (definition);

    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = 1,
       "Several unused Theme changes must not replay intermediate revisions.");

    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_layout_colors_for_test
      (field.all, text_color, placeholder_color, layouts_ready);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_color =
         (definition.palette.text) and then revision = 3,
       "Lazy synchronization must collapse changes to the latest Definition.");

    finalize (fixture);
  exception
    when others =>
      if root_parent /= null then
        Guiyom.Widget.release_live (root_parent);
      end if;
      finalize (fixture);
      raise;
  end test_text_field_cache_propagation;

  procedure test_text_field_typography_retry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    diagnostics : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    status : Clair.Status.Code;
    font : Guiyom.Fonts.Description;
    layouts_ready : Boolean;
    cache_valid : Boolean;
    revision : Guiyom.Theme.Revision;
    failed : Boolean := False;
    provider_acquired : Boolean := False;
  begin
    initialize (fixture);
    field := Guiyom.Widget.Text_Field.create ("Theme typography");
    fixture.first_window.add_child (Guiyom.Widget.Widget_Access(field));

    status := provider.all.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Theme test failed to acquire the reference text layout provider";
    end if;
    provider_acquired := True;

    Guiyom.Widget.bind_text_layout_factory
      (Guiyom.Widget.Object'class(field.all),
       Guiyom.Text_Layout.Reference_Provider.get_factory);
    field.measure (UNBOUNDED_CONSTRAINTS);

    definition.typography.default_font.Size :=
      definition.typography.default_font.Size + 7;
    fixture.first_window.set_theme (definition);

    diagnostics := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Guiyom.Text_Layout.Reference_Provider.fail_create_on
      (diagnostics.create_attempts + 1);
    begin
      field.measure (UNBOUNDED_CONSTRAINTS);
    exception
      when Program_Error =>
        failed := True;
    end;
    Guiyom.Text_Layout.Reference_Provider.fail_create_on (0);

    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then cache_valid and then
         revision = Guiyom.Theme.INITIAL_REVISION,
       "A failed cache rebuild must not advance the observed Revision.");

    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Guiyom.Widget.Text_Field.Tester.capture_layout_font_for_test
      (field.all, font, layouts_ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = 1 and then layouts_ready and then
         font = definition.typography.default_font,
       "A later measure must retry and commit the latest Typography cache.");

    diagnostics := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    field.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Text_Layout.Reference_Provider.diagnostics.create_attempts,
       diagnostics.create_attempts,
       "A synchronized cache must not rebuild again for the same Revision.");

    finalize (fixture);
    status            := provider.all.release;
    provider_acquired := False;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Theme test failed to release the reference text layout provider";
    end if;
  exception
    when others =>
      Guiyom.Text_Layout.Reference_Provider.fail_create_on (0);
      finalize (fixture);
      if provider_acquired then
        declare
          ignored_status : constant Clair.Status.Code := provider.all.release;
          pragma unreferenced (ignored_status);
        begin
          null;
        end;
      end if;
      raise;
  end test_text_field_typography_retry;

  procedure test_text_scale_rebuilds_typography_caches
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root  : Guiyom.Widget.Widget_Access := null;
    label : Guiyom.Widget.Label.Label_Access := null;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_factory;
    status : Clair.Status.Code;
    provider_acquired : Boolean := False;
    label_color : Guiyom.Color_RGBA;
    label_font  : Guiyom.Fonts.Description;
    field_font  : Guiyom.Fonts.Description;
    label_ready : Boolean := False;
    field_ready : Boolean := False;

    procedure cleanup is
    begin
      if root /= null then
        Guiyom.Widget.destroy (root);
        label := null;
        field := null;
      end if;
      if provider_acquired then
        status := provider.all.release;
        provider_acquired := False;
        if status /= Clair.Status.OK then
          raise Program_Error with
            "Text-scale test failed to release text layout provider";
        end if;
      end if;
    end cleanup;
  begin
    status := provider.all.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Text-scale test failed to acquire text layout provider";
    end if;
    provider_acquired := True;

    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (scales => (display_scale     => Guiyom.UNIT_SCALE,
                  text_scale_factor => Guiyom.UNIT_SCALE,
                  font_scale        => Guiyom.UNIT_SCALE));
    root.all.bind_text_layout_factory (factory);
    label := Guiyom.Widget.Label.create ("Scaled label");
    field := Guiyom.Widget.Text_Field.create ("Scaled field");
    root.all.add_child (Guiyom.Widget.Widget_Access(label));
    root.all.add_child (Guiyom.Widget.Widget_Access(field));

    label.measure (UNBOUNDED_CONSTRAINTS);
    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, label_color, label_font, label_ready);
    Guiyom.Widget.Text_Field.Tester.capture_layout_font_for_test
      (field.all, field_font, field_ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       label_ready and then field_ready and then
       label_font.size = Guiyom.DEFAULT_FONT_SIZE and then
       field_font.size = Guiyom.DEFAULT_FONT_SIZE,
       "Unit text scale must preserve logical Theme font size.");

    Guiyom.Widget.Tester.set_root_scales_for_test
      (root,
       (display_scale     => Guiyom.UNIT_SCALE,
        text_scale_factor => (numerator => 3, denominator => 2),
        font_scale        => (numerator => 3, denominator => 2)));
    label.measure (UNBOUNDED_CONSTRAINTS);
    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, label_color, label_font, label_ready);
    Guiyom.Widget.Text_Field.Tester.capture_layout_font_for_test
      (field.all, field_font, field_ready);

    Clair.Test.Assertions.assert_true
      (reporter,
       label_ready and then field_ready and then
       label_font.size = 21 and then field_font.size = 21,
       "Text-only scale transition must rebuild cached logical fonts.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_text_scale_rebuilds_typography_caches;

  procedure test_palette_only_dirty_state_retry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    label : Guiyom.Widget.Label.Label_Access := null;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    status : Clair.Status.Code;
    before_failure :
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    after_failure :
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    after_retry :
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    label_color : Guiyom.Color_RGBA;
    label_font : Guiyom.Fonts.Description;
    text_color : Guiyom.Color_RGBA;
    placeholder_color : Guiyom.Color_RGBA;
    layout_ready : Boolean;
    layouts_ready : Boolean;
    cache_valid : Boolean;
    revision : Guiyom.Theme.Revision;
    label_failed : Boolean := False;
    field_failed : Boolean := False;
    label_added : Boolean := False;
    field_added : Boolean := False;
    provider_acquired : Boolean := False;
  begin
    initialize (fixture);
    label := Guiyom.Widget.Label.create ("Palette retry label");
    field := Guiyom.Widget.Text_Field.create ("Palette retry text");
    field.set_placeholder_text ("Palette retry placeholder");

    fixture.first_window.add_child (Guiyom.Widget.Widget_Access(label));
    label_added := True;
    fixture.first_window.add_child (Guiyom.Widget.Widget_Access(field));
    field_added := True;

    status := provider.all.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Theme test failed to acquire the reference text layout provider";
    end if;
    provider_acquired := True;

    Guiyom.Widget.bind_text_layout_factory
      (Guiyom.Widget.Object'class(label.all),
       Guiyom.Text_Layout.Reference_Provider.get_factory);
    Guiyom.Widget.bind_text_layout_factory
      (Guiyom.Widget.Object'class(field.all),
       Guiyom.Text_Layout.Reference_Provider.get_factory);

    label.measure (UNBOUNDED_CONSTRAINTS);
    field.measure (UNBOUNDED_CONSTRAINTS);

    before_failure :=
      Guiyom.Text_Layout.Reference_Provider.diagnostics;
    definition.palette.text := Guiyom.COLOR_WHITE;
    fixture.first_window.set_theme (definition);
    Guiyom.Text_Layout.Reference_Provider.fail_compute_on
      (before_failure.compute_attempts + 1);

    begin
      label.measure (UNBOUNDED_CONSTRAINTS);
    exception
      when Program_Error =>
        label_failed := True;
    end;
    Guiyom.Text_Layout.Reference_Provider.fail_compute_on (0);

    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, label_color, label_font, layout_ready);
    after_failure := Guiyom.Text_Layout.Reference_Provider.diagnostics;

    Clair.Test.Assertions.assert_true
      (reporter,
       label_failed and then cache_valid and then revision = 0 and then
         layout_ready and then
         label_color =
           (definition.palette.text) and then
         label_font = definition.typography.default_font,
       "A failed Label Palette refresh retains the previous cache Revision " &
         "until paragraph materialization succeeds.");
    Clair.Test.Assertions.assert_true
      (reporter,
       after_failure.create_attempts = before_failure.create_attempts and then
         after_failure.compute_attempts =
           before_failure.compute_attempts + 1 and then
         after_failure.compute_successes = before_failure.compute_successes,
       "A failed Label paragraph computation must not rebuild the layout.");

    label.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    after_retry := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = 1 and then
         after_retry.create_attempts = before_failure.create_attempts and then
         after_retry.compute_attempts =
           before_failure.compute_attempts + 2 and then
         after_retry.compute_successes =
           before_failure.compute_successes + 1,
       "A dirty Label retries paragraph computation and publishes the new " &
         "Theme Revision only after success, without rebuilding its layout.");

    -- The Text Field portion must establish its own Revision-1 baseline.
    -- Native rendering may happen to observe that revision on some backends,
    -- but this deterministic Theme test must not depend on backend scheduling
    -- or Window mapping to dirty its two paragraph layouts.
    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = 1,
       "Text Field retry setup must explicitly observe Theme Revision 1.");

    before_failure                :=
      Guiyom.Text_Layout.Reference_Provider.diagnostics;
    definition.palette.text       := Guiyom.COLOR_BLACK;
    definition.palette.text_muted := Guiyom.COLOR_TRANSPARENT;
    fixture.first_window.set_theme (definition);
    Guiyom.Text_Layout.Reference_Provider.fail_compute_on
      (before_failure.compute_attempts + 1);

    begin
      field.measure (UNBOUNDED_CONSTRAINTS);
    exception
      when Program_Error =>
        field_failed := True;
    end;
    Guiyom.Text_Layout.Reference_Provider.fail_compute_on (0);

    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Guiyom.Widget.Text_Field.Tester.capture_layout_colors_for_test
      (field.all, text_color, placeholder_color, layouts_ready);
    after_failure := Guiyom.Text_Layout.Reference_Provider.diagnostics;

    Clair.Test.Assertions.assert_true
      (reporter,
       field_failed and then cache_valid and then revision = 2 and then
         layouts_ready and then
         text_color =
           (definition.palette.text) and then
         placeholder_color =
           (definition.palette.text_muted),
       "A Text Field Palette cache may publish both requested colors and " &
         "Revision before paragraph materialization succeeds.");
    Clair.Test.Assertions.assert_true
      (reporter,
       after_failure.create_attempts = before_failure.create_attempts and then
         after_failure.compute_attempts =
           before_failure.compute_attempts + 1 and then
         after_failure.compute_successes = before_failure.compute_successes,
       "A failed Text Field paragraph computation must not rebuild layouts.");

    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    after_retry := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = 2 and then
         after_retry.create_attempts = before_failure.create_attempts and then
         after_retry.compute_attempts =
           before_failure.compute_attempts + 3 and then
         after_retry.compute_successes =
           before_failure.compute_successes + 2,
       "Dirty Text Field layouts must retry both paragraph computations " &
         "without rebuilding or republishing the Theme cache.");

    finalize (fixture);
    label_added := False;
    field_added := False;
    label       := null;
    field       := null;

    status            := provider.all.release;
    provider_acquired := False;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Theme test failed to release the reference text layout provider";
    end if;
  exception
    when others =>
      Guiyom.Text_Layout.Reference_Provider.fail_compute_on (0);

      if field /= null and then not field_added then
        declare
          owned : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(field);
        begin
          Guiyom.Widget.destroy (owned);
        end;
        field := null;
      end if;

      if label /= null and then not label_added then
        declare
          owned : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(label);
        begin
          Guiyom.Widget.destroy (owned);
        end;
        label := null;
      end if;

      finalize (fixture);
      if provider_acquired then
        declare
          ignored_status : constant Clair.Status.Code := provider.all.release;
          pragma unreferenced (ignored_status);
        begin
          null;
        end;
      end if;
      raise;
  end test_palette_only_dirty_state_retry;

  procedure test_numeric_palette_failure_closes_evidence
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    label : Guiyom.Widget.Label.Label_Access := null;
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    status : Clair.Status.Code;
    provider_acquired, label_added, cleanup_started : Boolean := False;
    failed, cache_valid : Boolean := False;
    revision : Guiyom.Theme.Revision;
    bound : Guiyom.Coord;
    paragraph_extents : Guiyom.Text_Layout.Extents;
    alignment : Guiyom.Widget.Label.Horizontal_Alignment;
    token : Guiyom.Widget.Lock_Token;

    procedure cleanup is
    begin
      if cleanup_started then
        return;
      end if;
      cleanup_started := True;
      Guiyom.Text_Layout.Reference_Provider.fail_compute_on (0);
      if label /= null and then not label_added then
        declare
          owned : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(label);
        begin
          Guiyom.Widget.destroy (owned);
          if owned /= null then
            raise Program_Error with "Numeric Theme detached Label cleanup pending";
          end if;
        end;
        label := null;
      end if;
      finalize (fixture);
      label := null;
      if provider_acquired then
        provider_acquired := False;
        status := provider.release;
        if status /= Clair.Status.OK then
          raise Program_Error with "Numeric Theme fixture provider release failed";
        end if;
      end if;
    end cleanup;
  begin
    initialize (fixture);
    label := Guiyom.Widget.Label.create ("Numeric palette retry");
    Guiyom.Widget.Label.Presentation.configure_numeric_evidence (label.all);
    fixture.first_window.add_child (Guiyom.Widget.Widget_Access(label));
    label_added := True;
    status := provider.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with "Numeric Theme fixture provider acquire failed";
    end if;
    provider_acquired := True;
    Guiyom.Widget.bind_text_layout_factory
      (Guiyom.Widget.Object'Class(label.all),
       Guiyom.Text_Layout.Reference_Provider.get_factory);
    label.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter, cache_valid and then revision = 0,
       "Opted-in Label starts from a successfully measured theme cache.");

    definition.palette.text := Guiyom.COLOR_WHITE;
    fixture.first_window.set_theme (definition);
    Guiyom.Text_Layout.Reference_Provider.fail_compute_on
      (Guiyom.Text_Layout.Reference_Provider.diagnostics.compute_attempts + 1);
    begin
      label.measure (UNBOUNDED_CONSTRAINTS);
    exception
      when failure : Program_Error =>
        failed := Ada.Exceptions.exception_message (failure) =
          "reference text layout injected compute failure";
    end;
    Guiyom.Text_Layout.Reference_Provider.fail_compute_on (0);
    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    label.acquire (token);
    begin
      Guiyom.Widget.Label.Presentation.query_numeric_bound_locked
        (label.all, bound, paragraph_extents, alignment);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Clair.Test.Assertions.assert_true
      (reporter, failed and then not cache_valid and then revision = 0 and then
       bound = -1 and then alignment = Guiyom.Widget.Label.Leading and then
       paragraph_extents.width = 0 and then
       paragraph_extents.height = 0,
       "Opted-in failed palette materialization closes numeric evidence, " &
       "unlike ordinary retained cache semantics.");

    label.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter, cache_valid and then revision = 1,
       "Successful opted-in retry publishes the new theme cache.");
    cleanup;
  exception
    when primary : others =>
      begin
        cleanup;
      exception
        when secondary : others =>
          declare
            name : constant String := Ada.Exceptions.exception_name (secondary);
          begin
            Ada.Exceptions.raise_exception
              (Ada.Exceptions.exception_identity (primary),
               "Numeric Theme cleanup failed: " &
               name (name'First .. name'First + Natural'min (name'Length, 160) - 1));
          end;
      end;
      raise;
  end test_numeric_palette_failure_closes_evidence;

  procedure test_label_lazy_theme_cache
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    label : Guiyom.Widget.Label.Label_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    original_color : Guiyom.Color_RGBA;
    text_color : Guiyom.Color_RGBA;
    font : Guiyom.Fonts.Description;
    expected_font : Guiyom.Fonts.Description;
    layout_ready : Boolean;
    cache_valid : Boolean;
    revision : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    label := Guiyom.Widget.Label.create ("Theme label");
    fixture.first_window.add_child (Guiyom.Widget.Widget_Access(label));
    label.measure (UNBOUNDED_CONSTRAINTS);

    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, original_color, font, layout_ready);
    definition.palette.text := Guiyom.COLOR_WHITE;
    fixture.first_window.set_theme (definition);

    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, text_color, font, layout_ready);
    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       layout_ready and then text_color = original_color and then
         cache_valid and then revision = Guiyom.Theme.INITIAL_REVISION,
       "A Theme change must not eagerly update an unused Label cache.");

    label.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, text_color, font, layout_ready);
    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_color =
         (definition.palette.text) and then revision = 1,
       "The next Label measure must apply the latest Palette.");

    label.set_font_size (20);
    label.set_font_weight (Guiyom.Fonts.Bold);
    label.measure (UNBOUNDED_CONSTRAINTS);

    definition.typography.default_font.Size :=
      definition.typography.default_font.Size + 5;
    definition.typography.default_font.Weight := Guiyom.Fonts.Light;
    definition.typography.default_font.Style := Guiyom.Fonts.Italic;
    definition.typography.default_font.Stretch := Guiyom.Fonts.Condensed;
    fixture.first_window.set_theme (definition);
    label.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, text_color, font, layout_ready);
    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    expected_font := definition.typography.default_font;
    expected_font.Size := 20;
    expected_font.Weight := Guiyom.Fonts.Bold;
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = 2 and then font = expected_font,
       "A Theme Typography change must preserve Label overrides while " &
       "updating every non-overridden font field.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_label_lazy_theme_cache;

  procedure test_text_field_boundary_identity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    first : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    second : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    text_color : Guiyom.Color_RGBA;
    placeholder_color : Guiyom.Color_RGBA;
    layouts_ready : Boolean;
    cache_valid : Boolean;
    revision : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    field := Guiyom.Widget.Text_Field.create ("Theme boundary");
    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = Guiyom.Theme.INITIAL_REVISION,
       "An unattached Text Field must cache the default unbound Theme.");

    first.palette.text  := Guiyom.COLOR_WHITE;
    -- Both Windows must advance independently to Revision 1.  COLOR_BLACK is
    -- the default Theme text color, so using it here would leave the second
    -- Window at Revision 0 and would not exercise equal-revision boundary
    -- identity at all.
    second.palette.text := (32, 64, 96, 255);
    fixture.first_window.set_theme (first);
    fixture.second_window.set_theme (second);

    fixture.first_window.add_child (Guiyom.Widget.Widget_Access(field));
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       not cache_valid,
       "Attaching to a Window must invalidate the unbound Theme cache key.");

    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_layout_colors_for_test
      (field.all, text_color, placeholder_color, layouts_ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_color =  (first.palette.text),
       "The first Window Theme must populate the attached cache.");

    fixture.second_window.add_child (Guiyom.Widget.Widget_Access(field));
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       not cache_valid,
       "Moving between Windows must invalidate equal numeric Revisions.");

    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_layout_colors_for_test
      (field.all, text_color, placeholder_color, layouts_ready);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = 1 and then
         text_color =  (second.palette.text),
       "The cache key must include the exact Window boundary identity.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_text_field_boundary_identity;

  procedure test_large_tree_set_theme_does_not_visit_descendants
    (reporter : in out Clair.Test.Reporter.Context)
  is
    TREE_DEPTH : constant Positive := 256;
    fixture : Test_Fixture;
    root_parent : Guiyom.Widget.Widget_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    deepest : Guiyom.Widget.Widget_Access := null;
    node : Guiyom.Widget.Widget_Access := null;
    definition : Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    cache_invalidation_count : aliased Natural := 0;
    measure_count : aliased Natural := 0;
    arrange_count : aliased Natural := 0;
    draw_count : aliased Natural := 0;
    observation_count : aliased Natural := 0;
    cache_invalidation_baseline : Natural;
    measure_baseline : Natural;
    arrange_baseline : Natural;
    draw_baseline : Natural;
    observation_baseline : Natural;
  begin
    initialize (fixture);
    root_parent :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (fixture.first_window);
    parent := root_parent;

    for depth in 1 .. TREE_DEPTH loop
      node := Guiyom.Widget.Tester.create_theme_activity_probe
        (cache_invalidation_count'unchecked_access,
         measure_count'unchecked_access,
         arrange_count'unchecked_access,
         draw_count'unchecked_access,
         observation_count'unchecked_access);
      begin
        parent.add_child (node);
      exception
        when others =>
          Guiyom.Widget.destroy (node);
          raise;
      end;

      parent := node;
      if depth = TREE_DEPTH then
        deepest := node;
      end if;
      node := null;
    end loop;

    Guiyom.Widget.release_live (root_parent);
    root_parent := null;

    cache_invalidation_baseline := cache_invalidation_count;
    measure_baseline            := measure_count;
    arrange_baseline            := arrange_count;
    draw_baseline               := draw_count;
    observation_baseline        := observation_count;

    Clair.Test.Assertions.assert_true
      (reporter,
       cache_invalidation_baseline > 0 and then
         measure_baseline = 0 and then
         arrange_baseline = 0 and then
         draw_baseline = 0 and then
         observation_baseline = 0,
       "Tree construction must activate only the structural test hook.");

    definition.palette.background := Guiyom.COLOR_BLACK;
    fixture.first_window.set_theme (definition);

    Clair.Test.Assertions.assert_true
      (reporter,
       cache_invalidation_count = cache_invalidation_baseline and then
         measure_count = measure_baseline and then
         arrange_count = arrange_baseline and then
         draw_count = draw_baseline and then
         observation_count = observation_baseline,
       "set_theme must not visit or invalidate descendant Widget caches.");

    deepest.measure (UNBOUNDED_CONSTRAINTS);

    Clair.Test.Assertions.assert_true
      (reporter,
       cache_invalidation_count = cache_invalidation_baseline and then
         measure_count = measure_baseline + 1 and then
         arrange_count = arrange_baseline and then
         draw_count = draw_baseline and then
         observation_count = observation_baseline + 1,
       "Only the explicitly measured leaf must observe the new Theme lazily.");

    Guiyom.Widget.capture_theme (deepest.all, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       observed = definition and then revision = 1,
       "The measured deep leaf must observe the hosting Window Theme.");

    finalize (fixture);
  exception
    when others =>
      if node /= null then
        Guiyom.Widget.destroy (node);
      end if;
      if root_parent /= null then
        Guiyom.Widget.release_live (root_parent);
      end if;
      finalize (fixture);
      raise;
  end test_large_tree_set_theme_does_not_visit_descendants;

  procedure test_wide_tree_theme_work_tracks_visited_widgets
    (reporter : in out Clair.Test.Reporter.Context)
  is
    WIDE_TREE_SIZE : constant Positive := 512;
    VISIT_STRIDE   : constant Positive := 64;
    VISITED_COUNT  : constant Positive := WIDE_TREE_SIZE / VISIT_STRIDE;

    type Widget_Array is array (Positive range <>) of
      Guiyom.Widget.Widget_Access;

    fixture : Test_Fixture;
    probes : Widget_Array (1 .. WIDE_TREE_SIZE) := [others => null];
    node : Guiyom.Widget.Widget_Access := null;
    definition : Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    cache_invalidation_count : aliased Natural := 0;
    measure_count : aliased Natural := 0;
    arrange_count : aliased Natural := 0;
    draw_count : aliased Natural := 0;
    observation_count : aliased Natural := 0;
    cache_invalidation_baseline : Natural;
    measure_baseline : Natural;
    arrange_baseline : Natural;
    draw_baseline : Natural;
    observation_baseline : Natural;
  begin
    initialize (fixture);

    for index in probes'range loop
      node := Guiyom.Widget.Tester.create_theme_activity_probe
        (cache_invalidation_count'unchecked_access,
         measure_count'unchecked_access,
         arrange_count'unchecked_access,
         draw_count'unchecked_access,
         observation_count'unchecked_access);
      begin
        fixture.first_window.add_child (node);
      exception
        when others =>
          Guiyom.Widget.destroy (node);
          raise;
      end;

      probes(index) := node;
      node          := null;
    end loop;

    cache_invalidation_baseline := cache_invalidation_count;
    measure_baseline            := measure_count;
    arrange_baseline            := arrange_count;
    draw_baseline               := draw_count;
    observation_baseline        := observation_count;

    Clair.Test.Assertions.assert_true
      (reporter,
       cache_invalidation_baseline > 0 and then
         measure_baseline = 0 and then
         arrange_baseline = 0 and then
         draw_baseline = 0 and then
         observation_baseline = 0,
       "Wide-tree construction must activate only structural hooks.");

    definition.palette.background := Guiyom.COLOR_BLACK;
    fixture.first_window.set_theme (definition);

    Clair.Test.Assertions.assert_true
      (reporter,
       cache_invalidation_count = cache_invalidation_baseline and then
         measure_count = measure_baseline and then
         arrange_count = arrange_baseline and then
         draw_count = draw_baseline and then
         observation_count = observation_baseline,
       "set_theme must perform no descendant work in a wide tree.");

    for index in 1 .. VISITED_COUNT loop
      probes(index * VISIT_STRIDE).all.measure (UNBOUNDED_CONSTRAINTS);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       cache_invalidation_count = cache_invalidation_baseline and then
         measure_count = measure_baseline + VISITED_COUNT and then
         arrange_count = arrange_baseline and then
         draw_count = draw_baseline and then
         observation_count = observation_baseline + VISITED_COUNT,
       "Only explicitly measured wide-tree probes may observe Theme changes.");

    Guiyom.Widget.capture_theme (probes(VISIT_STRIDE).all, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       observed = definition and then revision = 1,
       "A visited wide-tree probe must observe the committed Window Theme.");

    finalize (fixture);
  exception
    when others =>
      if node /= null then
        Guiyom.Widget.destroy (node);
      end if;
      finalize (fixture);
      raise;
  end test_wide_tree_theme_work_tracks_visited_widgets;

  procedure test_overlay_lazy_theme_cache
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    text_color : Guiyom.Color_RGBA;
    placeholder_color : Guiyom.Color_RGBA;
    layouts_ready : Boolean;
    cache_valid : Boolean;
    revision : Guiyom.Theme.Revision;
    published : Boolean := False;
    owned : Guiyom.Widget.Widget_Access := null;
  begin
    initialize (fixture);
    field := Guiyom.Widget.Text_Field.create ("Theme overlay");
    Guiyom.Widget.Window.Presentation.show_popup (fixture.first_window, Guiyom.Widget.Widget_Access(field), 10, 10);
    published := True;

    definition.palette.text := Guiyom.COLOR_WHITE;
    fixture.first_window.set_theme (definition);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = Guiyom.Theme.INITIAL_REVISION,
       "Theme mutation must not recurse through the Window overlay table.");

    field.measure (UNBOUNDED_CONSTRAINTS);
    Guiyom.Widget.Text_Field.Tester.capture_layout_colors_for_test
      (field.all, text_color, placeholder_color, layouts_ready);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = 1 and then
         text_color =  (definition.palette.text),
       "An overlay Widget must lazily observe its Window Theme boundary.");

    finalize (fixture);
  exception
    when others =>
      if field /= null and then not published then
        owned := Guiyom.Widget.Widget_Access(field);
        Guiyom.Widget.destroy (owned);
      end if;
      finalize (fixture);
      raise;
  end test_overlay_lazy_theme_cache;

  procedure test_typography_resource_integration
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    label : Guiyom.Widget.Label.Label_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_factory;
    first_batch : Guiyom.Render_Commands.Batch;
    second_batch : Guiyom.Render_Commands.Batch;
    first_view : Guiyom.Render_Resources.Paragraph_Resource_View;
    second_view : Guiyom.Render_Resources.Paragraph_Resource_View;
    observed_view : Guiyom.Render_Resources.Paragraph_Resource_View;
    diagnostics_before :
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    diagnostics_after :
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    result : Guiyom.Measure_Result;
    text_color : Guiyom.Color_RGBA;
    font : Guiyom.Fonts.Description;
    layout_ready : Boolean;
    cache_valid : Boolean;
    revision : Guiyom.Theme.Revision;
    status : Clair.Status.Code;
    failed : Boolean := False;
    provider_acquired : Boolean := False;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    initialize (fixture);

    status := provider.all.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Theme integration test failed to acquire text layout provider";
    end if;
    provider_acquired := True;
    Guiyom.Text_Layout.Reference_Provider.set_emit_paragraph_resources (True);

    label := Guiyom.Widget.Label.create ("Theme resource integration");
    label.set_visible (True);
    widget := Guiyom.Widget.Widget_Access(label);
    fixture.first_window.add_child (widget);
    Guiyom.Widget.bind_text_layout_factory
      (Guiyom.Widget.Object'class(label.all), factory);

    label.measure (UNBOUNDED_CONSTRAINTS);
    result := label.get_measure_result;
    label.arrange
      ((x => 0,
        y => 0,
        width => result.preferred.width,
        height => result.preferred.height));
    widget.all.draw (first_batch);
    first_view := Guiyom.Render_Resources.snapshot
      (first_batch.paragraph_resources, 1);
    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, text_color, font, layout_ready);
    diagnostics_before := Guiyom.Text_Layout.Reference_Provider.diagnostics;

    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then
         revision = Guiyom.Theme.INITIAL_REVISION and then
         layout_ready and then
         font = definition.typography.default_font and then
         text_color =
           (definition.palette.text) and then
         label.get_text_layout_factory = factory and then
         Guiyom.Render_Resources.length
           (first_batch.paragraph_resources) = 1 and then
         first_view.handle /= System.NULL_ADDRESS and then
         diagnostics_before.paragraph_resource_creates = 1 and then
         diagnostics_before.paragraph_resource_releases = 0,
       "The initial Theme layout must use the exact bound factory " &
       "and publish one batch-owned paragraph resource.");

    definition.typography.default_font.Size :=
      definition.typography.default_font.Size + 4;
    fixture.first_window.set_theme (definition);
    diagnostics_after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       label.get_text_layout_factory = factory and then
         diagnostics_after.create_attempts =
           diagnostics_before.create_attempts and then
         diagnostics_after.compute_attempts =
           diagnostics_before.compute_attempts,
       "Theme publication must neither rebind the factory nor " &
       "eagerly rebuild the frontend layout.");

    Guiyom.Text_Layout.Reference_Provider.fail_create_on
      (diagnostics_after.create_attempts + 1);
    begin
      label.measure (UNBOUNDED_CONSTRAINTS);
    exception
      when Program_Error =>
        failed := True;
    end;
    Guiyom.Text_Layout.Reference_Provider.fail_create_on (0);

    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, text_color, font, layout_ready);
    diagnostics_after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    observed_view     := Guiyom.Render_Resources.snapshot
      (first_batch.paragraph_resources, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then cache_valid and then
         revision = Guiyom.Theme.INITIAL_REVISION and then
         layout_ready and then
         font /= definition.typography.default_font and then
         label.get_text_layout_factory = factory and then
         observed_view.handle = first_view.handle and then
         diagnostics_after.paragraph_resource_releases = 0,
       "A failed Theme Typography replacement must preserve the prior " &
       "layout, cache key, exact factory, and old batch resource.");

    label.measure (UNBOUNDED_CONSTRAINTS);
    result := label.get_measure_result;
    label.arrange
      ((x => 0,
        y => 0,
        width => result.preferred.width,
        height => result.preferred.height));
    widget.all.draw (second_batch);
    second_view := Guiyom.Render_Resources.snapshot
      (second_batch.paragraph_resources, 1);
    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid, revision);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all, text_color, font, layout_ready);
    diagnostics_after := Guiyom.Text_Layout.Reference_Provider.diagnostics;

    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid and then revision = 1 and then layout_ready and then
         font = definition.typography.default_font and then
         label.get_text_layout_factory = factory and then
         second_view.handle /= System.NULL_ADDRESS and then
         second_view.handle /= first_view.handle and then
         diagnostics_after.paragraph_resource_creates = 2 and then
         diagnostics_after.paragraph_resource_releases = 0,
       "The retry must replace the layout through the same factory while the " &
         "older batch retains its distinct paragraph resource.");

    Guiyom.Render_Commands.clear (first_batch);
    diagnostics_after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    observed_view     := Guiyom.Render_Resources.snapshot
      (second_batch.paragraph_resources, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics_after.paragraph_resource_releases = 1 and then
         observed_view.handle = second_view.handle,
       "Clearing the old batch must release only the old paragraph resource.");

    Guiyom.Render_Commands.clear (second_batch);
    finalize (fixture);
    status            := provider.all.release;
    provider_acquired := False;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Theme integration test failed to release text layout provider";
    end if;
    Guiyom.Text_Layout.Reference_Provider.set_emit_paragraph_resources (False);
    diagnostics_after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics_after.paragraph_resource_releases = 2 and then
         diagnostics_after.live_layouts = 0 and then
         diagnostics_after.provider_references = 0,
       "Final layout and provider cleanup must release the replacement " &
       "resource without Theme lifetime coupling.");
  exception
    when others =>
      Guiyom.Text_Layout.Reference_Provider.fail_create_on (0);
      begin
        Guiyom.Render_Commands.clear (first_batch);
      exception
        when others =>
          null;
      end;
      begin
        Guiyom.Render_Commands.clear (second_batch);
      exception
        when others =>
          null;
      end;
      finalize (fixture);
      Guiyom.Text_Layout.Reference_Provider
        .set_emit_paragraph_resources (False);
      if provider_acquired then
        declare
          ignored_status : constant Clair.Status.Code := provider.all.release;
          pragma unreferenced (ignored_status);
        begin
          null;
        end;
      end if;
      raise;
  end test_typography_resource_integration;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme detached and attached value snapshots",
       test_detached_and_attached_snapshots'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme distinct Windows and cached boundary dispatch",
       test_distinct_windows_and_no_parent_walk'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme concurrent publication and observation",
       test_concurrent_set_and_observe'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme reparent and destroy observation safety",
       test_reparent_and_destroy_safety'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Text Field lazy cache synchronization",
       test_text_field_cache_propagation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Text Field Typography retry",
       test_text_field_typography_retry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text scale rebuilds Label and Text Field typography caches",
       test_text_scale_rebuilds_typography_caches'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Opted-in numeric Label palette failure closes evidence",
       test_numeric_palette_failure_closes_evidence'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Palette-only dirty-state publication retry",
       test_palette_only_dirty_state_retry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Label lazy cache synchronization",
       test_label_lazy_theme_cache'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme cache Window boundary identity",
       test_text_field_boundary_identity'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme deep tree set_theme non-traversal",
       test_large_tree_set_theme_does_not_visit_descendants'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme wide tree lazy observation scaling",
       test_wide_tree_theme_work_tracks_visited_widgets'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme overlay lazy cache synchronization",
       test_overlay_lazy_theme_cache'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Text Layout factory and resource integration",
       test_typography_resource_integration'access);
  end run;

end Tests.Theme_Observation;
