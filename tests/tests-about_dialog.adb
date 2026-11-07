with Ada.Tags;
with Guiyom.Default_Runtime;
with Guiyom.Window_Control;
-- ============================================================================
-- tests-about_dialog.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Directories;
with Ada.Exceptions;
with Ada.Environment_Variables;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada.Unchecked_Deallocation;
with Interfaces;
with Clair.Desktop;
with Clair.Errno;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display.Reference_Provider;
with Guiyom.Events;
with Guiyom.Display_Commands;
with Guiyom.Fonts;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;
with Guiyom.Snapshot;
with Guiyom.Theme;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Widget;
with Guiyom.Widget.About_Dialog;
with Guiyom.Widget.Button;
with Guiyom.Widget.Dialog;
with Guiyom.Widget.Hyperlink;
with Guiyom.Widget.Image;
with Guiyom.Widget.Image.Tester;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Tester;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Frame;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Area;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.About_Dialog is

  use type Ada.Real_Time.Time;
  use type Clair.Status.Code;
  use type Guiyom.Coord;
  use type Guiyom.Display_Commands.Kind;
  use type Guiyom.Display.Initial_Typography_Status;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Fonts.Weight;
  use type Guiyom.Fonts.Size_Request;
  use type Guiyom.Fonts.Size_Mode;
  use type Guiyom.Runtime.State;
  use type Guiyom.Rect;
  use type Guiyom.Size;
  use type Guiyom.Window_Handle;
  use type Guiyom.Widget.Label.Horizontal_Alignment;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Session_Internals.Blocking_Work_Item_Access;

  type Test_Fixture is limited record
    provider_owner      : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    runtime             : aliased Guiyom.Runtime.Context;
    session             : aliased Guiyom.Session.Context;
    parent              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    dialog              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    dialog_live         : Boolean := False;
    provider_created    : Boolean := False;
    profile_created   : Boolean := False;
    runtime_initialized : Boolean := False;
    session_initialized : Boolean := False;
  end record;

  procedure finalize (fixture : in out Test_Fixture);

  procedure initialize (fixture : in out Test_Fixture; with_parent : Boolean := True)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Display.Reference_Provider.create_provider
      (fixture.provider_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "About reference Provider creation failed";
    end if;
    fixture.provider_created := True;

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (fixture.profile_fixture);
    if status /= Clair.Status.OK then
      raise Program_Error with "About Skia profile creation failed";
    end if;
    fixture.profile_created := True;

    status := Guiyom.Runtime.initialize
      (fixture.runtime,
       Guiyom.Display.Reference_Provider.get_provider (fixture.provider_owner),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
         (fixture.profile_fixture));
    if status /= Clair.Status.OK then
      raise Program_Error with "About reference Runtime initialization failed";
    end if;
    fixture.runtime_initialized := True;

    Guiyom.Session.initialize (fixture.session, fixture.runtime);
    fixture.session_initialized := True;
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all, True);
    if with_parent then
    fixture.parent := Guiyom.Widget.Window.create
                        (context             => fixture.session'unchecked_access,
                         initial_client_size =>
                           (width  => Guiyom.Extent(640),
                            height => Guiyom.Extent(480)),
                         title               => "About parent");
    end if;
  exception
    when others =>
      finalize (fixture);
      raise;
  end initialize;

  procedure finalize (fixture : in out Test_Fixture)
  is
    status : Clair.Status.Code;
  begin
    if fixture.dialog_live and then not fixture.dialog.is_null then
      Guiyom.Widget.Window.destroy (fixture.dialog);
      fixture.dialog_live := False;
    end if;

    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    if not fixture.parent.is_null then
      Guiyom.Widget.Window.destroy (fixture.parent);
    end if;

    if fixture.session_initialized then
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test
        (fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test (fixture.session);
      Guiyom.Session.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;

    if fixture.runtime_initialized then
      if Guiyom.Runtime.get_state (fixture.runtime) = Guiyom.Runtime.Ready then
        status := Guiyom.Runtime.shutdown (fixture.runtime);
        if status /= Clair.Status.OK then
          raise Program_Error with "About reference Runtime shutdown failed";
        end if;
      end if;

      if Guiyom.Runtime.get_state (fixture.runtime) = Guiyom.Runtime.Closing and then
         Guiyom.Runtime.get_active_session_count (fixture.runtime) = 0
      then
        status := Guiyom.Runtime.finalize (fixture.runtime);
        if status /= Clair.Status.OK then
          raise Program_Error with "About reference Runtime finalize failed";
        end if;
      end if;
      fixture.runtime_initialized := False;
    end if;

    if fixture.profile_created then
      status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
        (fixture.profile_fixture);
      if status /= Clair.Status.OK then
        raise Program_Error with "About Skia profile destruction failed";
      end if;
      fixture.profile_created := False;
    end if;

    if fixture.provider_created then
      status := Guiyom.Display.Reference_Provider.destroy_provider
        (fixture.provider_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "About reference Provider destruction failed";
      end if;
      fixture.provider_created := False;
    end if;
  end finalize;

  procedure open_about
    (fixture           : in out Test_Fixture;
     logo_path         : String := "";
     version           : String := "";
     description       : String := "";
     copyright_notice : String := "";
     license_text     : String := "";
     website_text     : String := "";
     website_uri      : String := "";
     dismissal_policy : Guiyom.Widget.Window.Dismissal_Policy :=
       Guiyom.Widget.Window.Destroy_On_Close;
     show_initial_focus_indicator : Boolean := False) is
  begin
    fixture.dialog := Guiyom.Widget.About_Dialog.create
      (context => fixture.parent.get_session,
       transient_for => fixture.parent,
       application_name => "Guiyom",
       logo_path        => logo_path,
       version          => version,
       description      => description,
       copyright_notice => copyright_notice,
       license_text     => license_text,
       website_text     => website_text,
       website_uri      => website_uri,
       dismissal_policy => dismissal_policy,
       show_initial_focus_indicator => show_initial_focus_indicator);
    fixture.dialog_live := True;
  end open_about;

  function direct_content_child_count
    (dialog : Guiyom.Widget.Window.Handle) return Natural
  is
    window_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (dialog);
    root       : Guiyom.Widget.Widget_Access := null;
    content_column : Guiyom.Widget.Widget_Access := null;
    action_row : Guiyom.Widget.Widget_Access := null;
    count      : Natural := 0;
  begin
    root := Guiyom.Widget.Tester.retain_child_for_test
      (window_widget.all, 1);
    Guiyom.Widget.release_live (window_widget);
    window_widget := null;

    content_column := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
    action_row := Guiyom.Widget.Tester.retain_child_for_test (root.all, 2);
    count := Guiyom.Widget.Tester.child_count_for_test (content_column.all) +
      Guiyom.Widget.Tester.child_count_for_test (action_row.all);

    Guiyom.Widget.release_live (action_row);
    action_row := null;
    Guiyom.Widget.release_live (content_column);
    content_column := null;
    Guiyom.Widget.release_live (root);
    root := null;
    return count;
  exception
    when others =>
      if action_row /= null then
        Guiyom.Widget.release_live (action_row);
      end if;
      if content_column /= null then
        Guiyom.Widget.release_live (content_column);
      end if;
      if root /= null then
        Guiyom.Widget.release_live (root);
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
      end if;
      raise;
  end direct_content_child_count;

  procedure test_generic_dialog_construction_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture       : Test_Fixture;
    window_widget : Guiyom.Widget.Widget_Access := null;
    snapshot      : Guiyom.Snapshot.Window_Snapshot;
  begin
    initialize (fixture);
    fixture.dialog := Guiyom.Widget.Dialog.create
      (parent       => fixture.parent,
       title        => "Generic Dialog",
       initial_size => (width => 360, height => 240));
    fixture.dialog_live := True;

    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (fixture.dialog, snapshot);
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.dialog.is_modal and then fixture.dialog.is_resizable and then
         not fixture.dialog.is_visible and then
       Ada.Strings.Unbounded.to_string (fixture.dialog.get_title) =
         "Generic Dialog" and then
       snapshot.initial_client_size = (width => 360, height => 240) and then
       Guiyom.Widget.Tester.child_count_for_test (window_widget.all) = 0,
       "Dialog.create must return one hidden, empty, modal Window at the " &
         "requested initial client size.");
    Guiyom.Widget.release_live (window_widget);
    window_widget := null;

    fixture.dialog.set_visible (True);
    Clair.Test.Assertions.assert_true
      (reporter, fixture.dialog.is_visible,
       "Dialog caller must be able to publish the composed Window explicitly.");

    finalize (fixture);
  exception
    when others =>
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
      end if;
      finalize (fixture);
      raise;
  end test_generic_dialog_construction_contract;

  procedure test_generic_dialog_rejects_invalid_construction
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture         : Test_Fixture;
    candidate       : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    empty_rejected  : Boolean := False;
    zero_rejected   : Boolean := False;
    range_rejected  : Boolean := False;
  begin
    initialize (fixture);

    begin
      candidate := Guiyom.Widget.Dialog.create
        (parent       => fixture.parent,
         title        => "",
         initial_size => (width => 320, height => 200));
    exception
      when Constraint_Error =>
        empty_rejected := True;
    end;

    begin
      candidate := Guiyom.Widget.Dialog.create
        (parent       => fixture.parent,
         title        => "Zero Width",
         initial_size => (width => 0, height => 200));
    exception
      when Constraint_Error =>
        zero_rejected := True;
    end;

    if Guiyom.Extent'last > Guiyom.Extent(Integer'last) then
      begin
        candidate := Guiyom.Widget.Dialog.create
          (parent       => fixture.parent,
           title        => "Out Of Range",
           initial_size =>
             (width  => Guiyom.Extent(Integer'last) + 1,
              height => 200));
      exception
        when Constraint_Error =>
          range_rejected := True;
      end;
    else
      range_rejected := True;
    end if;

    if not candidate.is_null then
      Guiyom.Widget.Window.destroy (candidate);
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       empty_rejected and then zero_rejected and then range_rejected and then
       Guiyom.Session.Tester.z_order_window_count (fixture.session) = 1,
       "Dialog must reject invalid title/size before allocating a Window.");

    finalize (fixture);
  exception
    when others =>
      if not candidate.is_null then
        Guiyom.Widget.Window.destroy (candidate);
      end if;
      finalize (fixture);
      raise;
  end test_generic_dialog_rejects_invalid_construction;

  procedure capture_label_presentation
    (widget         : not null Guiyom.Widget.Widget_Access;
     request        : out Guiyom.Fonts.Size_Request;
     weight_present : out Boolean;
     weight         : out Guiyom.Fonts.Weight;
     alignment      : out Guiyom.Widget.Label.Horizontal_Alignment)
  is
    label : Guiyom.Widget.Label.Object renames
      Guiyom.Widget.Label.Object (widget.all);
  begin
    Guiyom.Widget.Label.Tester.capture_presentation_state_for_test
      (label,
       request,
       weight_present,
       weight,
       alignment);
  end capture_label_presentation;

  procedure test_minimal_composition_and_optional_rows
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture           : Test_Fixture;
    window_widget     : Guiyom.Widget.Widget_Access := null;
    root              : Guiyom.Widget.Widget_Access := null;
    content_column    : Guiyom.Widget.Widget_Access := null;
    application_label : Guiyom.Widget.Widget_Access := null;
    version_label     : Guiyom.Widget.Widget_Access := null;
    description_label : Guiyom.Widget.Widget_Access := null;
    copyright_label   : Guiyom.Widget.Widget_Access := null;
    request           : Guiyom.Fonts.Size_Request;
    weight_present    : Boolean;
    weight            : Guiyom.Fonts.Weight;
    alignment         : Guiyom.Widget.Label.Horizontal_Alignment;

    procedure release_widgets is
    begin
      if copyright_label /= null then
        Guiyom.Widget.release_live (copyright_label);
        copyright_label := null;
      end if;
      if description_label /= null then
        Guiyom.Widget.release_live (description_label);
        description_label := null;
      end if;
      if version_label /= null then
        Guiyom.Widget.release_live (version_label);
        version_label := null;
      end if;
      if application_label /= null then
        Guiyom.Widget.release_live (application_label);
        application_label := null;
      end if;
      if content_column /= null then
        Guiyom.Widget.release_live (content_column);
        content_column := null;
      end if;
      if root /= null then
        Guiyom.Widget.release_live (root);
        root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;
    end release_widgets;
  begin
    initialize (fixture);
    open_about (fixture);

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.dialog.is_modal and then fixture.dialog.is_visible and then
         not fixture.dialog.is_resizable,
       "About must be visible, modal and non-resizable.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Ada.Strings.Unbounded.to_string (fixture.dialog.get_title) =
         "About Guiyom",
       "About title must derive from the required application name.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       direct_content_child_count (fixture.dialog),
       2,
       "Empty optional values must leave only application and Close rows.");

    Guiyom.Widget.Window.destroy (fixture.dialog);
    fixture.dialog_live := False;

    open_about
      (fixture,
       version           => "0.0.0",
       description       => "A small generic GUI toolkit",
       copyright_notice => "Copyright");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       direct_content_child_count (fixture.dialog),
       5,
       "Version, description, and copyright must add exactly three rows.");

    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test
      (window_widget.all, 1);
    content_column := Guiyom.Widget.Tester.retain_child_for_test
      (root.all, 1);
    application_label := Guiyom.Widget.Tester.retain_child_for_test
      (content_column.all, 1);
    version_label := Guiyom.Widget.Tester.retain_child_for_test
      (content_column.all, 2);
    description_label := Guiyom.Widget.Tester.retain_child_for_test
      (content_column.all, 3);
    copyright_label := Guiyom.Widget.Tester.retain_child_for_test
      (content_column.all, 4);

    capture_label_presentation
      (application_label,
       request,
       weight_present,
       weight,
       alignment);
    Clair.Test.Assertions.assert_true
      (reporter,
       request = (mode => Guiyom.Fonts.Numeric, size => 20) and then
       weight_present and then weight = Guiyom.Fonts.Bold and then
       alignment = Guiyom.Widget.Label.Center,
       "About application name must be larger, bold, and centered.");

    capture_label_presentation
      (version_label,
       request,
       weight_present,
       weight,
       alignment);
    Clair.Test.Assertions.assert_true
      (reporter,
       request.mode = Guiyom.Fonts.Theme_Default and then
       not weight_present and then
       alignment = Guiyom.Widget.Label.Center,
       "About version must keep Theme typography and center its paragraph.");

    capture_label_presentation
      (description_label,
       request,
       weight_present,
       weight,
       alignment);
    Clair.Test.Assertions.assert_true
      (reporter,
       request.mode = Guiyom.Fonts.Theme_Default and then
       not weight_present and then
       alignment = Guiyom.Widget.Label.Center,
       "About description must keep Theme typography and center its paragraph.");

    capture_label_presentation
      (copyright_label,
       request,
       weight_present,
       weight,
       alignment);
    Clair.Test.Assertions.assert_true
      (reporter,
       request.mode = Guiyom.Fonts.Theme_Default and then
       not weight_present and then
       alignment = Guiyom.Widget.Label.Center,
       "About copyright must keep Theme typography and center its paragraph.");

    release_widgets;
    finalize (fixture);
  exception
    when others =>
      release_widgets;
      finalize (fixture);
      raise;
  end test_minimal_composition_and_optional_rows;

  procedure test_fixed_size_unsupported_rolls_back
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    candidate : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    unsupported : Boolean := False;
  begin
    initialize (fixture);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all, False);
    begin
      candidate := Guiyom.Widget.About_Dialog.create
        (context => fixture.session'unchecked_access,
         application_name => "Guiyom",
         transient_for => fixture.parent);
    exception
      when Guiyom.Widget.About_Dialog.Unsupported_Fixed_Size =>
        unsupported := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, unsupported and then candidate.is_null and then
         fixture.parent.is_resizable and then
         Guiyom.Session.Tester.z_order_window_count (fixture.session) = 1,
       "Unsupported fixed-size About must retire child and preserve parent.");

    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all, True);
    open_about (fixture);
    Clair.Test.Assertions.assert_true
      (reporter, not fixture.dialog.is_resizable,
       "An About after unsupported rollback must still use fixed-size policy.");
    finalize (fixture);
  exception
    when others =>
      if not candidate.is_null then
        Guiyom.Widget.Window.destroy (candidate);
      end if;
      finalize (fixture);
      raise;
  end test_fixed_size_unsupported_rolls_back;

  procedure test_logo_failure_atomicity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    candidate : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    missing_rejected : Boolean := False;
    initial_gc : Natural;
  begin
    initialize (fixture);
    Guiyom.Session.Tester.process_widget_gc_for_test (fixture.session);
    initial_gc := Guiyom.Session.Tester.pending_widget_gc_count
      (fixture.session);
    begin
      candidate := Guiyom.Widget.About_Dialog.create
        (context => fixture.parent.get_session,
       transient_for => fixture.parent,
         application_name => "Missing logo",
         license_text => "Scroll_Area content is already adopted.",
         logo_path => "build/tmp/guiyom-about-missing-logo.svg");
    exception
      when Guiyom.Widget.Image.Image_Load_Error =>
        missing_rejected := True;
    end;
    if not candidate.is_null then
      Guiyom.Widget.Window.destroy (candidate);
      candidate := Guiyom.Widget.Window.NULL_HANDLE;
    end if;
    Guiyom.Session.Tester.process_maintenance_opportunity_for_test
      (fixture.session);
    Guiyom.Session.Tester.process_widget_gc_for_test (fixture.session);
    for attempt in 1 .. 200 loop
      exit when Guiyom.Session.Tester.z_order_window_count(fixture.session) = 1 and then
        Guiyom.Session.Tester.pending_widget_gc_count(fixture.session) = initial_gc;
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(fixture.session);
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       missing_rejected and then
       Guiyom.Session.Tester.z_order_window_count (fixture.session) = 1 and then
       Guiyom.Session.Tester.pending_widget_gc_count (fixture.session) = initial_gc,
       "Failure after Scroll_Area content adoption must preserve the first " &
       "Image error and reclaim the complete unpublished About subtree.");
    finalize (fixture);
  exception
    when others =>
      if not candidate.is_null then
        Guiyom.Widget.Window.destroy (candidate);
      end if;
      finalize (fixture);
      raise;
  end test_logo_failure_atomicity;

  procedure test_logo_layout_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture          : Test_Fixture;
    window_widget    : Guiyom.Widget.Widget_Access := null;
    root             : Guiyom.Widget.Widget_Access := null;
    body_column      : Guiyom.Widget.Widget_Access := null;
    logo_row         : Guiyom.Widget.Widget_Access := null;
    logo_image       : Guiyom.Widget.Widget_Access := null;
    website          : Guiyom.Widget.Widget_Access := null;
    logo_geometry    : Guiyom.Rect;
    image_geometry   : Guiyom.Rect;
    website_geometry : Guiyom.Rect;
    available        : Boolean;
    is_svg           : Boolean;
    unique           : Boolean;

    procedure release_widgets is
    begin
      if website /= null then
        Guiyom.Widget.release_live (website);
        website := null;
      end if;
      if logo_image /= null then
        Guiyom.Widget.release_live (logo_image);
        logo_image := null;
      end if;
      if logo_row /= null then
        Guiyom.Widget.release_live (logo_row);
        logo_row := null;
      end if;
      if body_column /= null then
        Guiyom.Widget.release_live (body_column);
        body_column := null;
      end if;
      if root /= null then
        Guiyom.Widget.release_live (root);
        root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;
    end release_widgets;
  begin
    initialize (fixture);

    open_about
      (fixture,
       logo_path        => "assets/guiyom-logo.svg",
       version          => "2026.09.21",
       description      => "A small generic GUI toolkit",
       copyright_notice => "Copyright",
       website_text     => "Nimfsoft",
       website_uri      => "not-a-web-uri");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       direct_content_child_count (fixture.dialog),
       7,
       "Logo plus all current optional rows must compose exactly once.");

    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test
      (window_widget.all, 1);
    body_column := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
    logo_row := Guiyom.Widget.Tester.retain_child_for_test (body_column.all, 1);
    website := Guiyom.Widget.Tester.retain_child_for_test (body_column.all, 5);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (logo_row.all) = 1 and then
       not logo_row.is_focusable,
       "About logo row must own one passive presentation child only.");

    logo_image := Guiyom.Widget.Tester.retain_child_for_test (logo_row.all, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       logo_image.all in Guiyom.Widget.Image.Object'class and then
       not logo_image.is_hit_test_enabled and then
       not logo_image.is_focusable,
       "About logo content must reuse one passive generic Image Widget.");

    -- Host font metrics are not fixed by the Reference Display. Exercise
    -- both a constrained initial allocation and the measured preferred size,
    -- with ordinary and enlarged Theme typography.
    for enlarged in Boolean loop
      declare
        theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
        preferred : Guiyom.Size;
      begin
        if enlarged then
          theme.typography.default_font.size := 32;
        end if;
        fixture.dialog.set_theme (theme);
        root.measure
          ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (420)),
            vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)));
        preferred := root.get_measure_result.preferred;
        for natural_size in Boolean loop
          Guiyom.Widget.Window.Tester.measure_for_test
            (fixture.dialog,
             (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (420)),
              vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)));
          Guiyom.Widget.Window.Tester.arrange_for_test
            (fixture.dialog,
             (x => 0, y => 0,
              width => (if natural_size then Guiyom.Coord(preferred.width) else 420),
              height => (if natural_size then Guiyom.Coord(preferred.height) else 320)));
          logo_geometry := logo_row.get_geometry;
          image_geometry := logo_image.get_geometry;
          Clair.Test.Assertions.assert_true
            (reporter,
             image_geometry.width >= 0 and then
             image_geometry.width <= 96 and then
             image_geometry.height = image_geometry.width and then
             image_geometry.width <= logo_geometry.width and then
             image_geometry.height <= logo_geometry.height and then
             image_geometry.x = (logo_geometry.width - image_geometry.width) / 2 and then
             image_geometry.y = (logo_geometry.height - image_geometry.height) / 2,
             "About logo must be a centered bounded square under font-dependent allocation.");
          if natural_size then
            website_geometry := website.get_geometry;
            Clair.Test.Assertions.assert_true
              (reporter,
               image_geometry.width = 96 and then
               website.all in Guiyom.Widget.Hyperlink.Object'class and then
               website_geometry.height >= 24,
               "Measured full composition must preserve the 96-unit logo and Hyperlink target.");
          end if;
        end loop;
      end;
    end loop;

    -- Isolate Logo_Row's allocation contract from all text/font measurement.
    declare
      type Layout_Case is record
        allocation : Guiyom.Rect;
        expected : Guiyom.Rect;
      end record;
      cases : constant array (Positive range <>) of Layout_Case :=
        [((0, 0, 128, 128), (16, 16, 96, 96)),
         ((0, 0, 97, 97), (0, 0, 96, 96)),
         ((0, 0, 48, 40), (4, 0, 40, 40)),
         ((0, 0, 1, 1), (0, 0, 1, 1)),
         ((0, 0, 0, 128), (0, 64, 0, 0)),
         ((0, 0, 128, 0), (64, 0, 0, 0)),
         ((0, 0, 0, 0), (0, 0, 0, 0))];
    begin
      for item of cases loop
        logo_row.arrange (item.allocation);
        Clair.Test.Assertions.assert_true
          (reporter, logo_image.get_geometry = item.expected,
           "Logo allocation must center and bound the image, including zero and odd extents.");
      end loop;
    end;

    Guiyom.Widget.Image.Tester.capture_native_reference_state_for_test
      (Guiyom.Widget.Image.Object'class(logo_image.all),
       available,
       is_svg,
       unique);
    Clair.Test.Assertions.assert_true
      (reporter,
       available and then is_svg,
       "About logo must load through the existing SVG-capable Image resource path.");

    release_widgets;
    finalize (fixture);
  exception
    when others =>
      release_widgets;
      finalize (fixture);
      raise;
  end test_logo_layout_contract;

  procedure test_license_view_composition_and_toggle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;

    function make_long_license return String
    is
      text : Ada.Strings.Unbounded.Unbounded_String;
    begin
      for iteration in 1 .. 160 loop
        Ada.Strings.Unbounded.append
          (text,
           "License clause " & Positive'image (iteration) &
           " is presented read-only inside the existing About dialog. ");
      end loop;
      return Ada.Strings.Unbounded.to_string (text);
    end make_long_license;

    license_text : constant String := make_long_license;
    window_widget  : Guiyom.Widget.Widget_Access := null;
    root           : Guiyom.Widget.Widget_Access := null;
    normal_body    : Guiyom.Widget.Widget_Access := null;
    license_body   : Guiyom.Widget.Widget_Access := null;
    license_title  : Guiyom.Widget.Widget_Access := null;
    document_frame : Guiyom.Widget.Widget_Access := null;
    scroll_area   : Guiyom.Widget.Widget_Access := null;
    text_column    : Guiyom.Widget.Widget_Access := null;
    action_row     : Guiyom.Widget.Widget_Access := null;
    viewport       : Guiyom.Widget.Widget_Access := null;
    scroll_bar     : Guiyom.Widget.Widget_Access := null;
    horizontal_bar : Guiyom.Widget.Widget_Access := null;
    label          : Guiyom.Widget.Widget_Access := null;
    license_button : Guiyom.Widget.Widget_Access := null;
    back_button    : Guiyom.Widget.Widget_Access := null;
    close_button   : Guiyom.Widget.Widget_Access := null;
    action_geometry  : Guiyom.Rect;
    license_geometry : Guiyom.Rect;
    back_geometry    : Guiyom.Rect;
    close_geometry   : Guiyom.Rect;
    title_geometry   : Guiyom.Rect;
    frame_geometry   : Guiyom.Rect;
    row_geometry     : Guiyom.Rect;
    viewport_geometry : Guiyom.Rect;
    bar_geometry     : Guiyom.Rect;
    text_geometry    : Guiyom.Rect;
    scroll_snapshot  : Guiyom.Widget.Scroll.Snapshot;
    pointer_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    pointer_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    key_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Enter, others => <>),
               others => <>),
       others => <>);
    key_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Enter, others => <>),
               others => <>),
       others => <>);
    focus_out : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
    focus_in : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    pointer_cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel, others => <>);

    procedure release_widgets is
    begin
      if close_button /= null then
        Guiyom.Widget.release_live (close_button);
        close_button := null;
      end if;
      if back_button /= null then
        Guiyom.Widget.release_live (back_button);
        back_button := null;
      end if;
      if license_button /= null then
        Guiyom.Widget.release_live (license_button);
        license_button := null;
      end if;
      if label /= null then
        Guiyom.Widget.release_live (label);
        label := null;
      end if;
      if text_column /= null then
        Guiyom.Widget.release_live (text_column);
        text_column := null;
      end if;
      if scroll_bar /= null then
        Guiyom.Widget.release_live (scroll_bar);
        scroll_bar := null;
      end if;
      if horizontal_bar /= null then
        Guiyom.Widget.release_live (horizontal_bar);
        horizontal_bar := null;
      end if;
      if viewport /= null then
        Guiyom.Widget.release_live (viewport);
        viewport := null;
      end if;
      if scroll_area /= null then
        Guiyom.Widget.release_live (scroll_area);
        scroll_area := null;
      end if;
      if document_frame /= null then
        Guiyom.Widget.release_live (document_frame);
        document_frame := null;
      end if;
      if license_title /= null then
        Guiyom.Widget.release_live (license_title);
        license_title := null;
      end if;
      if action_row /= null then
        Guiyom.Widget.release_live (action_row);
        action_row := null;
      end if;
      if license_body /= null then
        Guiyom.Widget.release_live (license_body);
        license_body := null;
      end if;
      if normal_body /= null then
        Guiyom.Widget.release_live (normal_body);
        normal_body := null;
      end if;
      if root /= null then
        Guiyom.Widget.release_live (root);
        root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;
    end release_widgets;
  begin
    initialize (fixture);
    open_about (fixture, license_text => license_text,
      dismissal_policy => Guiyom.Widget.Window.Hide_On_Close,
      show_initial_focus_indicator => True);

    Guiyom.Widget.Window.Tester.measure_for_test
      (fixture.dialog,
       (horizontal =>
          (minimum => 0, maximum => Guiyom.finite_limit (420)),
        vertical =>
          (minimum => 0, maximum => Guiyom.finite_limit (200))));
    Guiyom.Widget.Window.Tester.arrange_for_test
      (fixture.dialog, (x => 0, y => 0, width => 420, height => 200));

    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test
      (window_widget.all, 1);
    normal_body := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
    license_body := Guiyom.Widget.Tester.retain_child_for_test (root.all, 2);
    action_row := Guiyom.Widget.Tester.retain_child_for_test (root.all, 3);
    if license_body.all not in Guiyom.Widget.Layout.Column.Object'class then
      Clair.Test.Assertions.assert_true
        (reporter, False,
         "License page must separate a readable heading and document area.");
      release_widgets;
      finalize (fixture);
      return;
    end if;
    license_title := Guiyom.Widget.Tester.retain_child_for_test (license_body.all, 1);
    document_frame := Guiyom.Widget.Tester.retain_child_for_test (license_body.all, 2);
    scroll_area := Guiyom.Widget.Tester.retain_child_for_test
      (document_frame.all, 1);
    if scroll_area.all not in Guiyom.Widget.Scroll_Area.Object'class then
      Clair.Test.Assertions.assert_true
        (reporter, False,
         "License document uses the reusable automatic Scroll_Area.");
      release_widgets;
      finalize (fixture);
      return;
    end if;
    viewport := Guiyom.Widget.Tester.retain_child_for_test (scroll_area.all, 1);
    horizontal_bar := Guiyom.Widget.Tester.retain_child_for_test (scroll_area.all, 2);
    scroll_bar := Guiyom.Widget.Tester.retain_child_for_test (scroll_area.all, 3);
    text_column := Guiyom.Widget.Tester.retain_child_for_test (viewport.all, 1);
    label := Guiyom.Widget.Tester.retain_child_for_test (text_column.all, 1);
    license_button := Guiyom.Widget.Tester.retain_child_for_test
      (action_row.all, 1);
    back_button := Guiyom.Widget.Tester.retain_child_for_test
      (action_row.all, 2);
    close_button := Guiyom.Widget.Tester.retain_child_for_test
      (action_row.all, 3);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (root.all) = 3 and then
       normal_body.is_visible and then not license_body.is_visible and then
       license_body.all in Guiyom.Widget.Layout.Column.Object'class and then
       Guiyom.Widget.Tester.child_count_for_test (license_body.all) = 2 and then
       license_title.all in Guiyom.Widget.Label.Object'class and then
       not license_title.is_focusable and then
       not license_title.is_hit_test_enabled and then
       document_frame.all in Guiyom.Widget.Frame.Object'class and then
       scroll_area.all in Guiyom.Widget.Scroll_Area.Object'class and then
       Guiyom.Widget.Tester.child_count_for_test (scroll_area.all) = 3 and then
       horizontal_bar.all in Guiyom.Widget.Scroll_Bar.Object'class and then
       not horizontal_bar.is_visible and then
       viewport.all in Guiyom.Widget.Scroll_Viewport.Object'class and then
       scroll_bar.all in Guiyom.Widget.Scroll_Bar.Object'class and then
       text_column.all in Guiyom.Widget.Layout.Column.Object'class and then
       label.all in Guiyom.Widget.Label.Object'class and then
       not label.is_hit_test_enabled and then not label.is_focusable,
       "License page must have a passive heading and framed, inset, " &
       "bounded read-only scroll content.");

    action_geometry := action_row.get_geometry;
    license_geometry := license_button.get_geometry;
    back_geometry := back_button.get_geometry;
    close_geometry := close_button.get_geometry;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (action_row.all) = 3 and then
       license_button.is_visible and then not back_button.is_visible and then
       license_geometry = back_geometry and then
       license_geometry.x = 0 and then license_geometry.width > 0 and then
       license_geometry.width = close_geometry.width and then
       back_geometry.width = close_geometry.width and then
       close_geometry.x + close_geometry.width = action_geometry.width and then
       license_geometry.x + license_geometry.width <= close_geometry.x,
       "License, Back and Close must share one button width, with stable " &
       "left/right positions.");

    declare
      widest : constant Guiyom.Extent := Guiyom.Extent'max
        (Guiyom.Extent'max
           (license_button.get_measure_result.preferred.width,
            back_button.get_measure_result.preferred.width),
         close_button.get_measure_result.preferred.width);
    begin
      Clair.Test.Assertions.assert_true
        (reporter, close_geometry.width = Guiyom.Coord(widest),
         "The shared About button width must follow the widest measured " &
         "action label, not a fixed size.");
    end;

    --  Forced narrow allocations must preserve equal action targets without
    --  overlapping. Restore the normal allocation before interaction tests.
    declare
      widths : constant array (Positive range <>) of Guiyom.Coord :=
        [181, 180, 420];
    begin
      for width of widths loop
        Guiyom.Widget.Window.Tester.measure_for_test
          (fixture.dialog,
           (horizontal =>
              (minimum => 0, maximum => Guiyom.finite_limit (Guiyom.Extent(width))),
            vertical =>
              (minimum => 0, maximum => Guiyom.finite_limit (200))));
        Guiyom.Widget.Window.Tester.arrange_for_test
          (fixture.dialog, (x => 0, y => 0, width => width, height => 200));

        action_geometry := action_row.get_geometry;
        license_geometry := license_button.get_geometry;
        back_geometry := back_button.get_geometry;
        close_geometry := close_button.get_geometry;
        Clair.Test.Assertions.assert_true
          (reporter,
           license_geometry = back_geometry and then
           license_geometry.width = close_geometry.width and then
           license_geometry.x = 0 and then
           close_geometry.x + close_geometry.width = action_geometry.width and then
           license_geometry.x + license_geometry.width <= close_geometry.x,
           "About shared action widths must remain symmetric and nonoverlapping " &
           "under constrained or odd allocations.");
      end loop;
    end;

    declare
      before : constant Interfaces.Unsigned_64
             := Guiyom.Widget.Tester.focus_revision_for_test (back_button.all);
      rejected : Boolean := False;
    begin
      Guiyom.Widget.Tester.set_focus_revision_for_test
        (back_button.all, Interfaces.Unsigned_64'Last);
      begin
        Guiyom.Widget.Button.Object'class(license_button.all).on_clicked;
      exception
        when Program_Error => rejected := True;
      end;
      Guiyom.Widget.Tester.set_focus_revision_for_test
        (back_button.all, before);
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then normal_body.is_visible and then
         not license_body.is_visible and then license_button.is_visible and then
         not back_button.is_visible and then close_button.is_focused and then
         close_button.is_focus_visible,
         "Rejected Back focus preflight must preserve About visibility, " &
         "mode, and current focus.");
    end;

    Guiyom.Widget.Button.Object'class(license_button.all).on_clicked;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.z_order_window_count (fixture.session) = 2 and then
       not normal_body.is_visible and then license_body.is_visible and then
       not license_button.is_visible and then back_button.is_visible and then
       back_button.is_focused and then back_button.is_focus_visible,
       "Explicit License activation must preserve visible Close focus " &
       "on Back.");

    Guiyom.Widget.Window.Tester.measure_for_test
      (fixture.dialog,
       (horizontal =>
          (minimum => 0, maximum => Guiyom.finite_limit (420)),
        vertical =>
          (minimum => 0, maximum => Guiyom.finite_limit (200))));
    Guiyom.Widget.Window.Tester.arrange_for_test
      (fixture.dialog, (x => 0, y => 0, width => 420, height => 200));

    title_geometry := license_title.get_geometry;
    frame_geometry := document_frame.get_geometry;
    row_geometry := scroll_area.get_geometry;
    viewport_geometry := viewport.get_geometry;
    bar_geometry := scroll_bar.get_geometry;
    text_geometry := label.get_geometry;
    Clair.Test.Assertions.assert_true
      (reporter,
       title_geometry.x = 0 and then title_geometry.y = 0 and then
       frame_geometry.y >= title_geometry.y + title_geometry.height + 8 and then
       frame_geometry.width > 0 and then frame_geometry.height > 0 and then
       row_geometry.width > 0 and then
       viewport_geometry.width > 0 and then
       scroll_bar.is_visible and then not horizontal_bar.is_visible and then
       bar_geometry.x >=
         viewport_geometry.x + viewport_geometry.width + 4 and then
       text_geometry.x = 12 and then text_geometry.y = 8,
       "License heading, framed scroll area, four-unit scrollbar gutter " &
       "and document insets must align without text touching the edge.");

    Clair.Test.Assertions.assert_true
      (reporter,
       row_geometry = (0, 0, frame_geometry.width, frame_geometry.height) and then
       bar_geometry.y = 0 and then
       bar_geometry.height = row_geometry.height and then
       bar_geometry.x + bar_geometry.width = row_geometry.width and then
       bar_geometry.width = 16,
       "About opts into full Frame bounds: the visible sixteen-unit vertical bar " &
       "shares its top and right allocation boundaries without moving document insets.");

    scroll_snapshot :=
      Guiyom.Widget.Scroll_Viewport.Object(viewport.all)
        .get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       scroll_snapshot.viewport_extent > 0 and then
       scroll_snapshot.content_extent > scroll_snapshot.viewport_extent,
       "Long License text must produce a bounded vertically scrollable viewport.");

    declare
      close_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Close, others => <>);
      scroll : constant Guiyom.Widget.Scroll.Context_Access :=
        Guiyom.Widget.Scroll_Viewport.Object(viewport.all).get_vertical_scroll_context;
      before : Guiyom.Widget.Scroll.Snapshot;
    begin
      scroll.set_offset (30);
      before := scroll.get_snapshot;
      Guiyom.Widget.Button.Object'class(close_button.all).on_clicked;
      Clair.Test.Assertions.assert_true
        (reporter, not fixture.dialog.is_visible and then fixture.dialog.is_modal,
         "About Close button applies common Hide policy");
      fixture.dialog.set_visible (True);
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (fixture.dialog, Guiyom.Events.Window_Close, close_event'access);
      Clair.Test.Assertions.assert_true
        (reporter, not fixture.dialog.is_visible and then
         Guiyom.Session.Tester.z_order_window_count(fixture.session) = 2,
         "About native close retains the same hidden Window");
      fixture.dialog.set_visible (True);
      Clair.Test.Assertions.assert_true
        (reporter, license_body.is_visible and then not normal_body.is_visible and then
         back_button.is_focused and then scroll.get_snapshot.offset = before.offset,
         "Reopen preserves License page, scroll offset and logical focus");
    end;

    Guiyom.Widget.Button.Object'class(back_button.all).on_clicked;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.z_order_window_count (fixture.session) = 2 and then
       normal_body.is_visible and then not license_body.is_visible and then
       license_button.is_visible and then not back_button.is_visible and then
       license_button.is_focused and then license_button.is_focus_visible,
       "Explicit Back activation must preserve visible focus on License.");

    -- Exercise Button_Base's actual pointer and keyboard activation path.
    -- The old About implementation overrides the pointer-hidden focus intent.
    license_button.all.on_button_press (pointer_press'access);
    Clair.Test.Assertions.assert_true
      (reporter, license_button.is_focused and then
       not license_button.is_focus_visible,
       "Primary pointer press focuses License without its keyboard ring.");
    license_button.all.on_button_release (pointer_release'access);
    Clair.Test.Assertions.assert_true
      (reporter, back_button.is_focused and then
       not back_button.is_focus_visible and then license_body.is_visible,
       "Pointer License activation must transfer hidden indication to Back.");

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_Out, focus_out'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter, back_button.is_focused and then
       not back_button.is_focus_visible,
       "Native deactivation/reactivation must retain hidden Back indication.");

    back_button.all.on_button_press (pointer_press'access);
    back_button.all.on_button_release (pointer_release'access);
    Clair.Test.Assertions.assert_true
      (reporter, license_button.is_focused and then
       not license_button.is_focus_visible and then normal_body.is_visible,
       "Pointer Back activation must retain hidden indication on License.");

    license_button.all.on_key_press (key_press'access);
    Clair.Test.Assertions.assert_true
      (reporter, license_button.is_focus_visible,
       "Accepted Enter press must reveal focused License.");
    license_button.all.on_key_release (key_release'access);
    Clair.Test.Assertions.assert_true
      (reporter, back_button.is_focused and then back_button.is_focus_visible,
       "Keyboard License activation must preserve visible indication on Back.");
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_Out, focus_out'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter, back_button.is_focus_visible,
       "Native deactivation/reactivation must restore visible Back intent.");

    back_button.all.on_key_press (key_press'access);
    back_button.all.on_key_release (key_release'access);
    Clair.Test.Assertions.assert_true
      (reporter, license_button.is_focused and then
       license_button.is_focus_visible and then normal_body.is_visible,
       "Keyboard Back activation must preserve visible License indication.");

    fixture.dialog.request_widget_focus (null);
    Guiyom.Widget.Button.Object'class(license_button.all).on_clicked;
    Clair.Test.Assertions.assert_true
      (reporter, back_button.is_focused and then
       not back_button.is_focus_visible,
       "Inheriting without a current focus target cannot invent " &
       "a keyboard ring.");
    Guiyom.Widget.Button.Object'class(back_button.all).on_clicked;
    Clair.Test.Assertions.assert_true
      (reporter, license_button.is_focused and then
       not license_button.is_focus_visible,
       "Nonfocused explicit activation preserves inherited hidden intent.");

    license_button.all.on_button_press (pointer_press'access);
    license_button.all.on_input_reset (pointer_cancel'access);
    license_button.all.on_button_release (pointer_release'access);
    Clair.Test.Assertions.assert_true
      (reporter, normal_body.is_visible and then
       license_button.is_focused and then
       not license_button.is_focus_visible,
       "Cancelled License pointer press must not switch to Back.");
    license_button.all.on_button_press (pointer_press'access);
    license_button.all.on_button_release (pointer_release'access);
    Clair.Test.Assertions.assert_true
      (reporter, license_body.is_visible and then
       back_button.is_focused and then not back_button.is_focus_visible,
       "Fresh pointer activation after cancellation keeps the hidden ring.");

    -- Changing content in the same visible fixed-size About must not leave a
    -- redundant scrollbar or reuse stale Scroll.Context geometry.
    Guiyom.Widget.Label.Object'class(label.all).set_text ("Short license.");
    Guiyom.Widget.Window.Tester.measure_for_test
      (fixture.dialog,
       (horizontal => (0, Guiyom.finite_limit(420)),
        vertical => (0, Guiyom.finite_limit(200))));
    Guiyom.Widget.Window.Tester.arrange_for_test
      (fixture.dialog, (0, 0, 420, 200));
    scroll_snapshot :=
      Guiyom.Widget.Scroll_Viewport.Object(viewport.all)
        .get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       not horizontal_bar.is_visible and then not scroll_bar.is_visible and then
       viewport.get_geometry.width = scroll_area.get_geometry.width and then
       scroll_snapshot.offset = 0 and then
       scroll_snapshot.content_extent <= scroll_snapshot.viewport_extent,
       "A short License must hide its scrollbar and release the gutter " &
       "without changing the fixed About Window.");

    Guiyom.Widget.Label.Object'class(label.all).set_text (license_text);
    Guiyom.Widget.Window.Tester.measure_for_test
      (fixture.dialog,
       (horizontal => (0, Guiyom.finite_limit(420)),
        vertical => (0, Guiyom.finite_limit(200))));
    Guiyom.Widget.Window.Tester.arrange_for_test
      (fixture.dialog, (0, 0, 420, 200));
    Clair.Test.Assertions.assert_true
      (reporter,
       not horizontal_bar.is_visible and then scroll_bar.is_visible and then
       viewport.get_geometry.width < scroll_area.get_geometry.width,
       "Restoring long License text must recover the vertical scrollbar.");

    release_widgets;
    finalize (fixture);
  exception
    when others =>
      release_widgets;
      finalize (fixture);
      raise;
  end test_license_view_composition_and_toggle;

  -- Hold both existing Session workers without adding a Desktop mock or
  -- changing the public About constructor. The queued Website jobs then
  -- exercise their real Session admission and Window-independent ownership.
  protected type Website_Work_Gate is
    procedure mark_started;
    procedure mark_completed;
    entry wait_release;
    procedure release_all;
    function started_count return Natural;
    function completed_count return Natural;
  private
    started : Natural := 0;
    completed : Natural := 0;
    released : Boolean := False;
  end Website_Work_Gate;

  protected body Website_Work_Gate is
    procedure mark_started is
    begin
      started := started + 1;
    end mark_started;

    procedure mark_completed is
    begin
      completed := completed + 1;
    end mark_completed;

    entry wait_release when released is
    begin
      null;
    end wait_release;

    procedure release_all is
    begin
      released := True;
    end release_all;

    function started_count return Natural is (started);
    function completed_count return Natural is (completed);
  end Website_Work_Gate;

  type Website_Hold_Work is new Guiyom.Session_Internals.Blocking_Work_Item
    with record
      gate : access Website_Work_Gate := null;
    end record;

  overriding procedure run_blocking (self : in out Website_Hold_Work) is
  begin
    if self.gate = null then
      raise Program_Error with "About work fixture lost its gate";
    end if;
    self.gate.mark_started;
    self.gate.wait_release;
    self.gate.mark_completed;
  end run_blocking;

  procedure Free_Website_Hold_Work is new Ada.Unchecked_Deallocation
    (Guiyom.Session_Internals.Blocking_Work_Item'Class,
     Guiyom.Session_Internals.Blocking_Work_Item_Access);

  procedure occupy_website_workers
    (fixture : in out Test_Fixture;
     gate : aliased in out Website_Work_Gate)
  is
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    accepted : Boolean := False;
    status : Clair.Status.Code;
  begin
    for index in 1 .. 2 loop
      pragma Unreferenced (index);
      item := new Website_Hold_Work'(gate => gate'Unchecked_Access);
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (fixture.session, item, accepted);
      if status /= Clair.Status.OK or else not accepted or else item /= null then
        raise Program_Error with "About fixture could not occupy both workers";
      end if;
    end loop;
  exception
    when others =>
      if item /= null then Free_Website_Hold_Work (item); end if;
      gate.release_all;
      raise;
  end occupy_website_workers;

  procedure await_website_workers (gate : in out Website_Work_Gate) is
  begin
    for attempt in 1 .. 4_000 loop
      pragma Unreferenced (attempt);
      exit when gate.started_count = 2;
      delay 0.001;
    end loop;
    if gate.started_count /= 2 then
      raise Program_Error with "About workers did not reach the held callback";
    end if;
  end await_website_workers;

  procedure await_website_idle (fixture : in out Test_Fixture) is
  begin
    for attempt in 1 .. 4_000 loop
      pragma Unreferenced (attempt);
      exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test
        (fixture.session);
      delay 0.001;
    end loop;
    if not Guiyom.Session.Tester.blocking_work_is_idle_for_test
      (fixture.session)
    then
      raise Program_Error with "About Session work did not become idle";
    end if;
  end await_website_idle;

  procedure activate_website_link (dialog : Guiyom.Widget.Window.Handle)
  is
    window_widget : Guiyom.Widget.Widget_Access := null;
    root : Guiyom.Widget.Widget_Access := null;
    content_column : Guiyom.Widget.Widget_Access := null;
    link : Guiyom.Widget.Widget_Access := null;

    procedure release_all is
    begin
      if link /= null then Guiyom.Widget.release_live (link); end if;
      if content_column /= null then
        Guiyom.Widget.release_live (content_column);
      end if;
      if root /= null then Guiyom.Widget.release_live (root); end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
      end if;
    end release_all;
  begin
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test (dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test (window_widget.all, 1);
    content_column := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
    link := Guiyom.Widget.Tester.retain_child_for_test
      (content_column.all, 2);
    Guiyom.Widget.Hyperlink.Object'class (link.all).on_clicked;
    release_all;
  exception
    when others =>
      release_all;
      raise;
  end activate_website_link;

  procedure test_website_queue_pressure_and_window_reuse
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    gate : aliased Website_Work_Gate;
  begin
    initialize (fixture);
    open_about
      (fixture, website_text => "Website", website_uri => "not-a-web-uri");
    occupy_website_workers (fixture, gate);
    await_website_workers (gate);

    -- Two held workers and eight real Website activations consume all ten
    -- Session allocations; additional activations must not grow the queue.
    for index in 1 .. 8 loop
      pragma Unreferenced (index);
      activate_website_link (fixture.dialog);
    end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session),
       10,
       "About Website jobs share the ten-allocation Session limit");

    for index in 1 .. 12 loop
      pragma Unreferenced (index);
      activate_website_link (fixture.dialog);
    end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session),
       10,
       "Rapid rejected Website clicks cannot expand the saturated pool");

    Guiyom.Widget.Window.destroy (fixture.dialog);
    fixture.dialog_live := False;
    open_about
      (fixture, website_text => "Website", website_uri => "not-a-web-uri");
    for index in 1 .. 4 loop
      pragma Unreferenced (index);
      activate_website_link (fixture.dialog);
    end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session),
       10,
       "Window destroy/recreate cannot inherit or bypass outstanding work");

    gate.release_all;
    await_website_idle (fixture);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session),
       0,
       "Every admitted Website item settles after stalled workers resume");
    activate_website_link (fixture.dialog);
    await_website_idle (fixture);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session),
       0,
       "About website activation remains usable after backpressure");
    finalize (fixture);
  exception
    when others =>
      gate.release_all;
      finalize (fixture);
      raise;
  end test_website_queue_pressure_and_window_reuse;

  protected type Website_Shutdown_Result is
    procedure finish (failed : Boolean);
    function done return Boolean;
    function failed return Boolean;
  private
    is_done : Boolean := False;
    is_failed : Boolean := False;
  end Website_Shutdown_Result;

  protected body Website_Shutdown_Result is
    procedure finish (failed : Boolean) is
    begin
      is_failed := failed;
      is_done := True;
    end finish;
    function done return Boolean is (is_done);
    function failed return Boolean is (is_failed);
  end Website_Shutdown_Result;

  task type Website_Finalizer
    (fixture : access Test_Fixture;
     result : access Website_Shutdown_Result);

  task body Website_Finalizer is
  begin
    finalize (fixture.all);
    result.finish (False);
  exception
    when others =>
      result.finish (True);
  end Website_Finalizer;

  procedure test_website_shutdown_with_pending_activations
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : aliased Test_Fixture;
    gate : aliased Website_Work_Gate;
    result : aliased Website_Shutdown_Result;
  begin
    initialize (fixture);
    open_about
      (fixture, website_text => "Website", website_uri => "not-a-web-uri");
    occupy_website_workers (fixture, gate);
    await_website_workers (gate);

    for index in 1 .. 8 loop
      pragma Unreferenced (index);
      activate_website_link (fixture.dialog);
    end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session),
       10,
       "Shutdown fixture retains two running and eight pending allocations");

    Guiyom.Widget.Window.destroy (fixture.dialog);
    fixture.dialog_live := False;

    -- Wait for the actual worker-pool admission closure, not a guessed
    -- delay, before resuming the two callbacks. The finalizer cannot
    -- retire the Session while those callbacks still hold their gate.
    declare
      finalizer : Website_Finalizer (fixture'Access, result'Access);
      pragma Unreferenced (finalizer);
    begin
      for attempt in 1 .. 4_000 loop
        pragma Unreferenced (attempt);
        exit when not Guiyom.Session.Tester.blocking_work_is_accepting_for_test
          (fixture.session);
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         not Guiyom.Session.Tester.blocking_work_is_accepting_for_test
           (fixture.session) and then not result.done,
         "Session stops accepting Website work before blocked callbacks settle");
      gate.release_all;
    exception
      when others =>
        gate.release_all;
        raise;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       result.done and then not result.failed and then gate.completed_count = 2,
       "Session finalization joins both stalled callbacks before returning");
  exception
    when others =>
      gate.release_all;
      finalize (fixture);
      raise;
  end test_website_shutdown_with_pending_activations;

  -- AD-11c native acceptance is intentionally separate from the ordinary
  -- suite: the operator supplies a BROWSER-controlled xdg-open fixture and a
  -- private trace directory. No production API or process-global environment
  -- mutation is needed. The main unit runner uses --ad11c-launcher-probe.
  SLOW_URI : constant String := "https://example.com/ad11c-slow";
  TIMEOUT_URI : constant String := "https://example.com/ad11c-timeout";
  REJECT_URI : constant String := "https://example.com/ad11c-reject";
  MULTI_A_URI : constant String := "https://example.com/ad11c-multi-a";
  MULTI_B_URI : constant String := "https://example.com/ad11c-multi-b";
  MULTI_C_URI : constant String := "https://example.com/ad11c-multi-c";
  MULTI_D_URI : constant String := "https://example.com/ad11c-multi-d";

  function native_path (name : String) return String is
  begin
    if not Ada.Environment_Variables.Exists (name) then
      raise Program_Error with "AD-11c native fixture missing " & name;
    end if;
    return Ada.Environment_Variables.Value (name);
  end native_path;

  function trace_count (trace : String; marker : String) return Natural is
    input : Ada.Text_IO.File_Type;
    count : Natural := 0;
  begin
    if not Ada.Directories.Exists (trace) then
      return 0;
    end if;
    Ada.Text_IO.Open (input, Ada.Text_IO.In_File, trace);
    while not Ada.Text_IO.End_Of_File (input) loop
      if Ada.Text_IO.Get_Line (input) = marker then
        count := count + 1;
      end if;
    end loop;
    Ada.Text_IO.Close (input);
    return count;
  exception
    when others =>
      if Ada.Text_IO.Is_Open (input) then
        Ada.Text_IO.Close (input);
      end if;
      raise;
  end trace_count;

  procedure await_trace
    (trace : String; marker : String; expected : Positive) is
  begin
    for attempt in 1 .. 12_000 loop
      pragma Unreferenced (attempt);
      exit when trace_count (trace, marker) >= expected;
      delay 0.001;
    end loop;
    if trace_count (trace, marker) < expected then
      raise Program_Error with "AD-11c browser fixture never reached " & marker;
    end if;
  end await_trace;

  procedure allow_native_browser (path : String) is
    file : Ada.Text_IO.File_Type;
  begin
    Ada.Text_IO.Create (file, Ada.Text_IO.Out_File, path);
    Ada.Text_IO.Close (file);
  end allow_native_browser;

  procedure await_native_idle (fixture : in out Test_Fixture) is
  begin
    for attempt in 1 .. 15_000 loop
      pragma Unreferenced (attempt);
      exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test
        (fixture.session);
      delay 0.001;
    end loop;
    if not Guiyom.Session.Tester.blocking_work_is_idle_for_test
      (fixture.session)
    then
      raise Program_Error with "AD-11c native work did not settle";
    end if;
  end await_native_idle;

  procedure test_native_slow_browser_and_window_churn
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    trace : constant String := native_path ("GUIYOM_AD11C_TRACE");
    release_path : constant String :=
      native_path ("GUIYOM_AD11C_RELEASE_SLOW");
    started : Ada.Real_Time.Time;
  begin
    initialize (fixture);
    open_about (fixture, website_text => "Website", website_uri => SLOW_URI);

    started := Ada.Real_Time.Clock;
    activate_website_link (fixture.dialog);
    activate_website_link (fixture.dialog);
    Clair.Test.Assertions.assert_true
      (reporter,
       Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - started) < 3.0,
       "Two valid Website clicks return before blocked native xdg-open handoffs");

    -- These are two actual BROWSER invocations by /usr/local/bin/xdg-open,
    -- not test-held Session workers. The browser fixture cannot return
    -- until the explicit release file is created.
    await_trace (trace, "slow-start", 2);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session),
       2,
       "Two actual native launcher calls occupy both Session workers");

    for index in 1 .. 8 loop
      pragma Unreferenced (index);
      activate_website_link (fixture.dialog);
    end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session),
       10,
       "Eight queued URI handoffs saturate the bounded Session executor");

    -- Repeated transient Window retirement never owns or cancels an admitted
    -- browser handoff. Rejected clicks cannot grow the bounded work count.
    for iteration in 1 .. 12 loop
      pragma Unreferenced (iteration);
      Guiyom.Widget.Window.destroy (fixture.dialog);
      fixture.dialog_live := False;
      open_about (fixture, website_text => "Website", website_uri => SLOW_URI);
      for click in 1 .. 5 loop
        pragma Unreferenced (click);
        activate_website_link (fixture.dialog);
      end loop;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session) = 10 and then
       trace_count (trace, "slow-start") = 2,
       "Window churn and 60 rejected clicks retain exactly two native launches");

    allow_native_browser (release_path);
    await_native_idle (fixture);
    await_trace (trace, "slow-finished", 10);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session),
       0,
       "Ten accepted native URI handoffs settle without Window references");

    activate_website_link (fixture.dialog);
    await_native_idle (fixture);
    await_trace (trace, "slow-finished", 11);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       trace_count (trace, "slow-start"),
       11,
       "Native browser handoff resumes after bounded admission recovery");
    finalize (fixture);
  exception
    when others =>
      allow_native_browser (release_path);
      finalize (fixture);
      raise;
  end test_native_slow_browser_and_window_churn;

  procedure test_native_timeout_and_concurrent_shutdown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : aliased Test_Fixture;
    result : aliased Website_Shutdown_Result;
    status : Clair.Status.Code;
    trace : constant String := native_path ("GUIYOM_AD11C_TRACE");
    release_path : constant String :=
      native_path ("GUIYOM_AD11C_RELEASE_TIMEOUT");
    started : Ada.Real_Time.Time;
  begin
    initialize (fixture);
    open_about (fixture, website_text => "Website", website_uri => TIMEOUT_URI);
    activate_website_link (fixture.dialog);
    activate_website_link (fixture.dialog);
    await_trace (trace, "timeout-start", 2);

    Guiyom.Widget.Window.destroy (fixture.dialog);
    fixture.dialog_live := False;

    -- The fixture browser does not exit on its own. The *actual* xdg-open
    -- process must time out; Session finalization joins only that bounded
    -- handoff, not the independently running browser.
    started := Ada.Real_Time.Clock;
    declare
      finalizer : Website_Finalizer (fixture'Access, result'Access);
      pragma Unreferenced (finalizer);
    begin
      for attempt in 1 .. 4_000 loop
        pragma Unreferenced (attempt);
        exit when not Guiyom.Session.Tester.blocking_work_is_accepting_for_test
          (fixture.session);
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         not Guiyom.Session.Tester.blocking_work_is_accepting_for_test
           (fixture.session) and then not result.done,
         "Shutdown closes Website admission while two real xdg-open calls hang");
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       result.done and then not result.failed and then
       Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - started) < 12.0,
       "Actual xdg-open timeout allows Session shutdown to join without browser exit");

    -- Check the portable Desktop contract directly as well as the About
    -- lifecycle: a timed-out native handoff must return ETIMEDOUT, not OK.
    status := Clair.Desktop.open_web_uri (TIMEOUT_URI);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Clair.Status.from_errno (Clair.Errno.ETIMEDOUT),
       "Real xdg-open timeout returns its distinct non-OK Desktop status");

    -- The fake browser may outlive its launcher. Release it explicitly;
    -- neither Session nor Guiyom ever owns its eventual browser lifetime.
    allow_native_browser (release_path);
    await_trace (trace, "timeout-finished", 3);
  exception
    when others =>
      allow_native_browser (release_path);
      if not result.done then
        finalize (fixture);
      end if;
      raise;
  end test_native_timeout_and_concurrent_shutdown;

  procedure test_native_browser_rejection_status
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    trace : constant String := native_path ("GUIYOM_AD11C_TRACE");
    status : Clair.Status.Code;
  begin
    initialize (fixture);
    open_about (fixture, website_text => "Website", website_uri => REJECT_URI);
    activate_website_link (fixture.dialog);
    await_trace (trace, "reject-start", 1);
    await_native_idle (fixture);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session),
       0,
       "A nonzero native browser exit settles its About work allocation");

    -- The real xdg-open launcher may try BROWSER more than once; assert the
    -- generic nonzero-exit error mapping rather than any call count.
    status := Clair.Desktop.open_web_uri (REJECT_URI);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Clair.Status.from_errno (Clair.Errno.EIO) and then
       trace_count (trace, "reject-start") >= 2,
       "Rejected native BROWSER handoff returns EIO without success or retry by Guiyom");
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_native_browser_rejection_status;

  procedure test_native_large_volume_session_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    gate : aliased Website_Work_Gate;
  begin
    initialize (fixture);
    open_about
      (fixture, website_text => "Website", website_uri => "not-a-web-uri");
    occupy_website_workers (fixture, gate);
    await_website_workers (gate);
    for index in 1 .. 8 loop
      pragma Unreferenced (index);
      activate_website_link (fixture.dialog);
    end loop;

    for iteration in 1 .. 128 loop
      pragma Unreferenced (iteration);
      Guiyom.Widget.Window.destroy (fixture.dialog);
      fixture.dialog_live := False;
      open_about
        (fixture, website_text => "Website", website_uri => "not-a-web-uri");
      for click in 1 .. 8 loop
        pragma Unreferenced (click);
        activate_website_link (fixture.dialog);
      end loop;
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Session.Tester.blocking_work_outstanding_for_test
           (fixture.session),
         10,
         "Repeated About lifecycle cannot exceed bounded Session admission");
    end loop;

    gate.release_all;
    await_native_idle (fixture);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session),
       0,
       "128 Window lifetimes and 1,024 rejected submissions settle cleanly");
    finalize (fixture);
  exception
    when others =>
      gate.release_all;
      finalize (fixture);
      raise;
  end test_native_large_volume_session_admission;

  procedure test_native_multi_session_isolation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first : Test_Fixture;
    second : Test_Fixture;
    trace : constant String := native_path ("GUIYOM_AD11C_TRACE");
    release_a : constant String :=
      native_path ("GUIYOM_AD11C_RELEASE_MULTI_A");
    release_b : constant String :=
      native_path ("GUIYOM_AD11C_RELEASE_MULTI_B");
  begin
    initialize (first);
    initialize (second);
    open_about (first, website_text => "Website", website_uri => MULTI_A_URI);
    open_about (second, website_text => "Website", website_uri => MULTI_B_URI);

    -- Each Session has its own executor and independent two-worker ceiling.
    -- The four real BROWSER processes stay blocked on separate release files.
    for click in 1 .. 2 loop
      pragma Unreferenced (click);
      activate_website_link (first.dialog);
      activate_website_link (second.dialog);
    end loop;
    await_trace (trace, "multi-a-start", 2);
    await_trace (trace, "multi-b-start", 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (first.session) = 2 and then
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (second.session) = 2,
       "Four real native handoffs occupy two workers in each Session");

    for click in 1 .. 8 loop
      pragma Unreferenced (click);
      activate_website_link (first.dialog);
      activate_website_link (second.dialog);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (first.session) = 10 and then
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (second.session) = 10,
       "Both Sessions independently admit ten bounded Website allocations");

    -- Exercise independent Window lifetimes while 20 accepted handoffs
    -- remain live. All extra activations must be rejected locally.
    for iteration in 1 .. 24 loop
      pragma Unreferenced (iteration);
      Guiyom.Widget.Window.destroy (first.dialog);
      first.dialog_live := False;
      open_about (first, website_text => "Website", website_uri => MULTI_A_URI);
      Guiyom.Widget.Window.destroy (second.dialog);
      second.dialog_live := False;
      open_about (second, website_text => "Website", website_uri => MULTI_B_URI);
      for click in 1 .. 4 loop
        pragma Unreferenced (click);
        activate_website_link (first.dialog);
        activate_website_link (second.dialog);
      end loop;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (first.session) = 10 and then
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (second.session) = 10 and then
       trace_count (trace, "multi-a-start") = 2 and then
       trace_count (trace, "multi-b-start") = 2,
       "48 About replacements and 192 rejected activations preserve both bounds");

    -- Only the first owner's native calls resume. The second owner must
    -- remain saturated, still live and able to close independently.
    allow_native_browser (release_a);
    await_native_idle (first);
    await_trace (trace, "multi-a-finished", 10);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (first.session) = 0 and then
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (second.session) = 10 and then
       trace_count (trace, "multi-b-start") = 2,
       "Draining one Session does not release the other's native handoffs");

    activate_website_link (first.dialog);
    await_native_idle (first);
    await_trace (trace, "multi-a-finished", 11);
    finalize (first);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_is_accepting_for_test
         (second.session) and then
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (second.session) = 10,
       "Retiring one Runtime/Session leaves the other saturated owner intact");

    allow_native_browser (release_b);
    await_native_idle (second);
    await_trace (trace, "multi-b-finished", 10);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (second.session), 0,
       "Second Session independently reclaims all accepted native handoffs");
    finalize (second);
  exception
    when others =>
      allow_native_browser (release_a);
      allow_native_browser (release_b);
      begin finalize (first); exception when others => null; end;
      begin finalize (second); exception when others => null; end;
      raise;
  end test_native_multi_session_isolation;

  procedure test_native_multi_session_simultaneous_shutdown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first : aliased Test_Fixture;
    second : aliased Test_Fixture;
    result_a : aliased Website_Shutdown_Result;
    result_b : aliased Website_Shutdown_Result;
    trace : constant String := native_path ("GUIYOM_AD11C_TRACE");
    release_c : constant String :=
      native_path ("GUIYOM_AD11C_RELEASE_MULTI_C");
    release_d : constant String :=
      native_path ("GUIYOM_AD11C_RELEASE_MULTI_D");
  begin
    initialize (first);
    initialize (second);
    open_about (first, website_text => "Website", website_uri => MULTI_C_URI);
    open_about (second, website_text => "Website", website_uri => MULTI_D_URI);
    for click in 1 .. 2 loop
      pragma Unreferenced (click);
      activate_website_link (first.dialog);
      activate_website_link (second.dialog);
    end loop;
    await_trace (trace, "multi-c-start", 2);
    await_trace (trace, "multi-d-start", 2);
    for click in 1 .. 8 loop
      pragma Unreferenced (click);
      activate_website_link (first.dialog);
      activate_website_link (second.dialog);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (first.session) = 10 and then
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (second.session) = 10,
       "Concurrent shutdown starts with 20 accepted URI allocations");

    Guiyom.Widget.Window.destroy (first.dialog);
    first.dialog_live := False;
    Guiyom.Widget.Window.destroy (second.dialog);
    second.dialog_live := False;

    -- Both finalizers enter while all four xdg-open processes are held.
    -- Explicitly wait for both independent admission gates to close.
    declare
      finalizer_a : Website_Finalizer (first'Access, result_a'Access);
      finalizer_b : Website_Finalizer (second'Access, result_b'Access);
      pragma Unreferenced (finalizer_a, finalizer_b);
    begin
      for attempt in 1 .. 4_000 loop
        pragma Unreferenced (attempt);
        exit when
          not Guiyom.Session.Tester.blocking_work_is_accepting_for_test
            (first.session) and then
          not Guiyom.Session.Tester.blocking_work_is_accepting_for_test
            (second.session);
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         not Guiyom.Session.Tester.blocking_work_is_accepting_for_test
           (first.session) and then
         not Guiyom.Session.Tester.blocking_work_is_accepting_for_test
           (second.session) and then
         not result_a.done and then not result_b.done and then
         trace_count (trace, "multi-c-start") = 2 and then
         trace_count (trace, "multi-d-start") = 2,
         "Both Session finalizers close admission before native work settles");

      -- Never let a failure inside the task scope leave a held browser.
      allow_native_browser (release_c);
      allow_native_browser (release_d);
    exception
      when others =>
        allow_native_browser (release_c);
        allow_native_browser (release_d);
        raise;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       result_a.done and then not result_a.failed and then
       result_b.done and then not result_b.failed and then
       not first.session_initialized and then not second.session_initialized,
       "Both independent Session/Runtime finalizers join all native work");
    await_trace (trace, "multi-c-finished", 10);
    await_trace (trace, "multi-d-finished", 10);
    Clair.Test.Assertions.assert_true
      (reporter,
       trace_count (trace, "multi-c-start") = 10 and then
       trace_count (trace, "multi-d-start") = 10,
       "Simultaneous shutdown settles all 20 accepted native handoffs exactly once");
  exception
    when others =>
      allow_native_browser (release_c);
      allow_native_browser (release_d);
      if not result_a.done then
        begin finalize (first); exception when others => null; end;
      end if;
      if not result_b.done then
        begin finalize (second); exception when others => null; end;
      end if;
      raise;
  end test_native_multi_session_simultaneous_shutdown;

  procedure run_launcher_probe
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    -- Fail closed when invoked outside the isolated native test harness.
    if not Ada.Environment_Variables.Exists ("BROWSER") then
      raise Program_Error with "AD-11c native probe requires a fake BROWSER";
    end if;
    declare
      trace : constant String := native_path ("GUIYOM_AD11C_TRACE");
      slow : constant String := native_path ("GUIYOM_AD11C_RELEASE_SLOW");
      hung : constant String := native_path ("GUIYOM_AD11C_RELEASE_TIMEOUT");
      multi_a : constant String := native_path ("GUIYOM_AD11C_RELEASE_MULTI_A");
      multi_b : constant String := native_path ("GUIYOM_AD11C_RELEASE_MULTI_B");
      multi_c : constant String := native_path ("GUIYOM_AD11C_RELEASE_MULTI_C");
      multi_d : constant String := native_path ("GUIYOM_AD11C_RELEASE_MULTI_D");
    begin
      if Ada.Directories.Exists (trace) or else
         Ada.Directories.Exists (slow) or else
         Ada.Directories.Exists (hung) or else
         Ada.Directories.Exists (multi_a) or else
         Ada.Directories.Exists (multi_b) or else
         Ada.Directories.Exists (multi_c) or else
         Ada.Directories.Exists (multi_d)
      then
        raise Program_Error with
          "AD-11c native probe requires fresh trace/release files";
      end if;
    end;

    Clair.Test.Reporter.run_scenario
      (reporter, "Native xdg-open slow browser and About Window churn",
       test_native_slow_browser_and_window_churn'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Native xdg-open timeout and concurrent Session shutdown",
       test_native_timeout_and_concurrent_shutdown'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Native xdg-open nonzero browser exit and Desktop status",
       test_native_browser_rejection_status'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "128 About lifetimes under saturated Website work",
       test_native_large_volume_session_admission'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Two native Session workers and independent drain/recovery",
       test_native_multi_session_isolation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Two Sessions finalize concurrently with 20 native handoffs",
       test_native_multi_session_simultaneous_shutdown'access);
  end run_launcher_probe;

  procedure test_website_lifetime_without_host_loop
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    window_widget : Guiyom.Widget.Widget_Access := null;
    root : Guiyom.Widget.Widget_Access := null;
    content_column : Guiyom.Widget.Widget_Access := null;
    link : Guiyom.Widget.Widget_Access := null;

    procedure release_widgets is
    begin
      if link /= null then
        Guiyom.Widget.release_live (link);
        link := null;
      end if;
      if content_column /= null then
        Guiyom.Widget.release_live (content_column);
        content_column := null;
      end if;
      if root /= null then
        Guiyom.Widget.release_live (root);
        root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;
    end release_widgets;
  begin
    -- No Clair event loop or host event-source adapter is initialized.
    initialize (fixture);
    for iteration in 1 .. 2 loop
      pragma Unreferenced (iteration);
      open_about
        (fixture,
         website_text => "Website",
         website_uri => "not-a-web-uri");
      window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
        (fixture.dialog);
      root := Guiyom.Widget.Tester.retain_child_for_test
        (window_widget.all, 1);
      content_column := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
      link := Guiyom.Widget.Tester.retain_child_for_test (content_column.all, 2);

      -- Submission must return independently of the launcher result.
      Guiyom.Widget.Hyperlink.Object'class (link.all).on_clicked;
      Clair.Test.Assertions.assert_true
        (reporter, fixture.dialog.is_visible,
         "Website submission keeps the current About visible");

      release_widgets;
      Guiyom.Widget.Window.destroy (fixture.dialog);
      fixture.dialog_live := False;
      Clair.Test.Assertions.assert_true
        (reporter, fixture.dialog.is_null,
         "An About Window can retire without a Desktop completion callback");
    end loop;

    -- Session finalization joins accepted work. No late callback borrows
    -- Window/Widget/Session or a foreign loop after the owner is retired.
    finalize (fixture);
  exception
    when others =>
      release_widgets;
      finalize (fixture);
      raise;
  end test_website_lifetime_without_host_loop;

  procedure test_website_pair_admission_and_composition
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture            : Test_Fixture;
    candidate          : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    text_only_rejected : Boolean := False;
    uri_only_rejected  : Boolean := False;
    window_widget      : Guiyom.Widget.Widget_Access := null;
    root               : Guiyom.Widget.Widget_Access := null;
    body_column        : Guiyom.Widget.Widget_Access := null;
    website            : Guiyom.Widget.Widget_Access := null;
    website_label      : Guiyom.Widget.Widget_Access := null;
    body_geometry      : Guiyom.Rect;
    website_geometry   : Guiyom.Rect;

    procedure destroy_candidate is
    begin
      if not candidate.is_null then
        Guiyom.Widget.Window.destroy (candidate);
        candidate := Guiyom.Widget.Window.NULL_HANDLE;
      end if;
    end destroy_candidate;

    procedure release_widgets is
    begin
      if website_label /= null then
        Guiyom.Widget.release_live (website_label);
        website_label := null;
      end if;
      if website /= null then
        Guiyom.Widget.release_live (website);
        website := null;
      end if;
      if body_column /= null then
        Guiyom.Widget.release_live (body_column);
        body_column := null;
      end if;
      if root /= null then
        Guiyom.Widget.release_live (root);
        root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;
    end release_widgets;
  begin
    initialize (fixture);

    begin
      candidate := Guiyom.Widget.About_Dialog.create
        (context => fixture.parent.get_session,
       transient_for => fixture.parent,
         application_name => "Pair text only",
         website_text     => "Nimfsoft");
    exception
      when Constraint_Error =>
        text_only_rejected := True;
    end;
    destroy_candidate;

    begin
      candidate := Guiyom.Widget.About_Dialog.create
        (context => fixture.parent.get_session,
       transient_for => fixture.parent,
         application_name => "Pair URI only",
         website_uri      => "https://nimfsoft.com");
    exception
      when Constraint_Error =>
        uri_only_rejected := True;
    end;
    destroy_candidate;

    Clair.Test.Assertions.assert_true
      (reporter,
       text_only_rejected and then uri_only_rejected and then
       Guiyom.Session.Tester.z_order_window_count (fixture.session) = 1,
       "Half-present website data must be rejected before About allocation.");

    open_about
      (fixture,
       version          => "2026.09.21",
       copyright_notice => "Copyright",
       website_text     => "Nimfsoft",
       website_uri      => "not-a-web-uri");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       direct_content_child_count (fixture.dialog),
       5,
       "A complete website pair must add exactly one body Hyperlink row.");

    Guiyom.Widget.Window.Tester.measure_for_test
      (fixture.dialog,
       (horizontal =>
          (minimum => 0, maximum => Guiyom.finite_limit (420)),
        vertical =>
          (minimum => 0, maximum => Guiyom.finite_limit (200))));
    Guiyom.Widget.Window.Tester.arrange_for_test
      (fixture.dialog, (x => 0, y => 0, width => 420, height => 200));

    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test
      (window_widget.all, 1);
    body_column := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
    website := Guiyom.Widget.Tester.retain_child_for_test (body_column.all, 3);

    Clair.Test.Assertions.assert_true
      (reporter,
       website.all in Guiyom.Widget.Hyperlink.Object'class and then
       website.is_focusable and then
       Guiyom.Widget.Tester.child_count_for_test (website.all) = 1,
       "About website row must be one generic focusable Hyperlink composition.");

    body_geometry := body_column.get_geometry;
    website_geometry := website.get_geometry;
    Clair.Test.Assertions.assert_true
      (reporter,
       website_geometry.x = 0 and then
       website_geometry.width = body_geometry.width,
       "About website Hyperlink must span the centered content row.");
    Clair.Test.Assertions.assert_true
      (reporter,
       website_geometry.height >= 24,
       "About website Hyperlink must preserve its minimum interactive target.");

    website_label := Guiyom.Widget.Tester.retain_child_for_test (website.all, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       website_label.all in Guiyom.Widget.Label.Object'class and then
       not website_label.is_hit_test_enabled and then
       not website_label.is_focusable,
       "About website Hyperlink must retain the passive Label child contract.");

    -- The invalid scheme is intentional: it executes the About-owned Desktop
    -- action path while Clair rejects before any external launcher side effect.
    Guiyom.Widget.Hyperlink.Object'class(website.all).on_clicked;
    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.dialog.is_visible,
       "A rejected Desktop handoff must not destroy or retry the About dialog.");

    release_widgets;
    finalize (fixture);
  exception
    when others =>
      destroy_candidate;
      release_widgets;
      finalize (fixture);
      raise;
  end test_website_pair_admission_and_composition;

  procedure test_action_layout_is_bounded_and_bottom_aligned
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture       : Test_Fixture;
    window_widget : Guiyom.Widget.Widget_Access := null;
    root          : Guiyom.Widget.Widget_Access := null;
    content_column : Guiyom.Widget.Widget_Access := null;
    action_row    : Guiyom.Widget.Widget_Access := null;
    close_button  : Guiyom.Widget.Widget_Access := null;
    content_geometry : Guiyom.Rect;
    action_geometry : Guiyom.Rect;
    close_geometry  : Guiyom.Rect;

    procedure release_widgets is
    begin
      if close_button /= null then
        Guiyom.Widget.release_live (close_button);
        close_button := null;
      end if;
      if action_row /= null then
        Guiyom.Widget.release_live (action_row);
        action_row := null;
      end if;
      if content_column /= null then
        Guiyom.Widget.release_live (content_column);
        content_column := null;
      end if;
      if root /= null then
        Guiyom.Widget.release_live (root);
        root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;
    end release_widgets;
  begin
    initialize (fixture);
    open_about (fixture, version => "2026");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (fixture.dialog, (x => 0, y => 0, width => 420, height => 200));

    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test
      (window_widget.all, 1);
    content_column := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
    action_row := Guiyom.Widget.Tester.retain_child_for_test (root.all, 2);
    close_button := Guiyom.Widget.Tester.retain_child_for_test
      (action_row.all, 1);

    content_geometry := content_column.all.get_geometry;
    action_geometry := action_row.all.get_geometry;
    close_geometry  := close_button.all.get_geometry;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (root.all) = 2 and then
       Guiyom.Widget.Tester.child_count_for_test (content_column.all) = 2 and then
       Guiyom.Widget.Tester.child_count_for_test (action_row.all) = 1,
       "About must separate content and one action row without extra hierarchy.");

    Clair.Test.Assertions.assert_true
      (reporter,
       content_geometry.x = 12 and then content_geometry.y = 12 and then
       action_geometry.x = 12 and then
       action_geometry.x + action_geometry.width = 408 and then
       action_geometry.y + action_geometry.height = 188 and then
       content_geometry.y + content_geometry.height + 12 <= action_geometry.y,
       "About body and action row must preserve twelve-unit outer/gap spacing.");

    Clair.Test.Assertions.assert_true
      (reporter,
       close_geometry.width < action_geometry.width and then
       close_geometry.x + close_geometry.width = action_geometry.width and then
       close_geometry.y >= 0 and then
       close_geometry.y + close_geometry.height <= action_geometry.height,
       "About Close must keep natural size and align to the action row's right edge.");

    release_widgets;
    finalize (fixture);
  exception
    when others =>
      release_widgets;
      finalize (fixture);
      raise;
  end test_action_layout_is_bounded_and_bottom_aligned;

  procedure test_default_initial_close_indicator
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    window_widget : Guiyom.Widget.Widget_Access := null;
    root : Guiyom.Widget.Widget_Access := null;
    action_row : Guiyom.Widget.Widget_Access := null;
    close_button : Guiyom.Widget.Widget_Access := null;
    focus_out : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
    focus_in : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    tab_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Tab, others => <>),
               others => <>), others => <>);

    procedure release_widgets is
    begin
      if close_button /= null then
        Guiyom.Widget.release_live (close_button);
        close_button := null;
      end if;
      if action_row /= null then
        Guiyom.Widget.release_live (action_row);
        action_row := null;
      end if;
      if root /= null then
        Guiyom.Widget.release_live (root);
        root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;
    end release_widgets;
  begin
    initialize (fixture);
    open_about (fixture);
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test
      (window_widget.all, 1);
    action_row := Guiyom.Widget.Tester.retain_child_for_test (root.all, 2);
    close_button := Guiyom.Widget.Tester.retain_child_for_test
      (action_row.all, 1);
    Clair.Test.Assertions.assert_true
      (reporter, close_button.is_focused and then
       not close_button.is_focus_visible,
       "Default About Close owns focus without a keyboard focus ring.");

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_Out, focus_out'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter, close_button.is_focused and then
       not close_button.is_focus_visible,
       "Native focus reactivation preserves the hidden initial ring.");

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Key_Press, tab_press'access);
    Clair.Test.Assertions.assert_true
      (reporter, close_button.is_focused and then
       close_button.is_focus_visible,
       "Tab traversal reveals keyboard focus on the sole Close button.");

    release_widgets;
    Guiyom.Widget.Window.destroy (fixture.dialog);
    fixture.dialog_live := False;

    -- The caller owns the keyboard-origin decision, not the Window backend.
    open_about (fixture, show_initial_focus_indicator => True);
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test
      (window_widget.all, 1);
    action_row := Guiyom.Widget.Tester.retain_child_for_test (root.all, 2);
    close_button := Guiyom.Widget.Tester.retain_child_for_test
      (action_row.all, 1);
    Clair.Test.Assertions.assert_true
      (reporter, close_button.is_focused and then
       close_button.is_focus_visible,
       "Keyboard-origin About opt-in reveals initial Close focus.");

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_Out, focus_out'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter, close_button.is_focused and then
       close_button.is_focus_visible,
       "Native focus reactivation restores opted-in initial indication.");

    release_widgets;
    finalize (fixture);
  exception
    when others =>
      release_widgets;
      finalize (fixture);
      raise;
  end test_default_initial_close_indicator;

  procedure test_close_focus_and_parent_focus_return
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure run_case (visible, native_close : Boolean) is
      fixture : Test_Fixture;
      parent_button : Guiyom.Widget.Button.Button_Access := null;
      focus_in : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Focus_In, others => <>);
      focus_out : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Focus_Out, others => <>);
      close_event : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Close, others => <>);
      enter_press : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Press,
         key  =>
           (logical_key =>
              (standard => Guiyom.Events.Standard_Enter, others => <>),
            others => <>),
         others => <>);
      enter_release : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Release,
         key  =>
           (logical_key =>
              (standard => Guiyom.Events.Standard_Enter, others => <>),
            others => <>),
         others => <>);
    begin
      initialize (fixture);
      parent_button := Guiyom.Widget.Button.create ("Parent focus");
      fixture.parent.add_child (Guiyom.Widget.Widget_Access(parent_button));
      fixture.parent.request_widget_focus
        (Guiyom.Widget.Widget_Access(parent_button),
         show_indicator => visible);
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (fixture.parent, Guiyom.Events.Focus_In, focus_in'access);

      Clair.Test.Assertions.assert_true
        (reporter,
         parent_button.is_focused and then
         parent_button.is_focus_visible = visible,
         "Parent fixture must begin with the requested Widget focused.");

      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (fixture.parent, Guiyom.Events.Focus_Out, focus_out'access);
      Clair.Test.Assertions.assert_false
        (reporter,
         parent_button.is_focused,
         "Native parent focus-out must visually deactivate its " &
         "focused Widget.");

      open_about (fixture);
      Clair.Test.Assertions.assert_false
        (reporter, parent_button.is_focus_visible,
         "Opening About must not reveal the inactive parent's focus cue.");
      if native_close then
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (fixture.dialog, Guiyom.Events.Window_Close, close_event'access);
      else
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (fixture.dialog, Guiyom.Events.Key_Press, enter_press'access);
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (fixture.dialog, Guiyom.Events.Key_Release, enter_release'access);
      end if;
      fixture.dialog_live := False;
      fixture.dialog      := Guiyom.Widget.Window.NULL_HANDLE;

      Guiyom.Session.Tester.process_maintenance_opportunity_for_test
        (fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test (fixture.session);

      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Session.Tester.z_order_window_count (fixture.session),
         1,
         "Closing About must retire only the dialog.");

      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (fixture.parent, Guiyom.Events.Focus_In, focus_in'access);
      Clair.Test.Assertions.assert_true
        (reporter,
         parent_button.is_focused and then
         parent_button.is_focus_visible = visible,
         "About close must preserve parent target and " &
         "pointer/keyboard intent.");

      finalize (fixture);
    exception
      when others =>
        finalize (fixture);
        raise;
    end run_case;
  begin
    for visible in Boolean loop
      for native_close in Boolean loop
        run_case (visible, native_close);
      end loop;
    end loop;
  end test_close_focus_and_parent_focus_return;

  procedure test_native_close_and_repeated_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    close_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Close, others => <>);
    pending_before : Natural;
  begin
    initialize (fixture);
    pending_before :=
      Guiyom.Session.Tester.pending_widget_gc_count (fixture.session);

    for iteration in 1 .. 16 loop
      open_about
        (fixture,
         license_text => "License",
         website_text => "Nimfsoft",
         website_uri  => "not-a-web-uri");
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (fixture.dialog, Guiyom.Events.Window_Close, close_event'access);
      fixture.dialog_live := False;
      fixture.dialog      := Guiyom.Widget.Window.NULL_HANDLE;

      Guiyom.Session.Tester.process_maintenance_opportunity_for_test
        (fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test (fixture.session);

      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Session.Tester.z_order_window_count (fixture.session),
         1,
         "Native close must leave only the parent Window at iteration" &
           Positive'image (iteration) & ".");
    end loop;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.pending_widget_gc_count (fixture.session),
       pending_before,
       "Repeated About open/close must leave no additional Widget GC hold.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Ada.Strings.Unbounded.to_string (fixture.parent.get_title) =
         "About parent",
       "About native close must leave the parent Window alive.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_native_close_and_repeated_lifetime;

  procedure test_modal_conflict_rolls_back_second_window
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Test_Fixture;
    rejected : Boolean := False;
    second   : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  begin
    initialize (fixture);
    open_about (fixture);

    begin
      second := Guiyom.Widget.About_Dialog.create
        (context => fixture.parent.get_session,
       transient_for => fixture.parent, application_name => "Second About");
    exception
      when Program_Error =>
        rejected := True;
    end;

    if not second.is_null then
      Guiyom.Widget.Window.destroy (second);
    end if;

    Guiyom.Session.Tester.process_maintenance_opportunity_for_test
      (fixture.session);
    Guiyom.Session.Tester.process_widget_gc_for_test (fixture.session);

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
         Guiyom.Session.Tester.z_order_window_count (fixture.session) = 2,
       "A modal conflict must roll back the second About and preserve the " &
         "parent plus original modal Window only.");

    finalize (fixture);
  exception
    when others =>
      if not second.is_null then
        Guiyom.Widget.Window.destroy (second);
      end if;
      finalize (fixture);
      raise;
  end test_modal_conflict_rolls_back_second_window;

  procedure test_empty_application_name_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Test_Fixture;
    rejected : Boolean := False;
  begin
    initialize (fixture);
    begin
      fixture.dialog := Guiyom.Widget.About_Dialog.create
        (context => fixture.parent.get_session,
       transient_for => fixture.parent, application_name => "");
      fixture.dialog_live := True;
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
         Guiyom.Session.Tester.z_order_window_count (fixture.session) = 1,
       "Empty application name must be rejected before allocating About.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_empty_application_name_rejected;

  procedure test_parentless_about
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    close_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Close, others => <>);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key => (standard => Guiyom.Events.Standard_Enter, others => <>),
               others => <>), others => <>);
    release_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key => (logical_key => (standard => Guiyom.Events.Standard_Enter, others => <>),
               others => <>), others => <>);
    initial_gc : Natural;
  begin
    initialize (fixture, with_parent => False);
    initial_gc := Guiyom.Session.Tester.pending_widget_gc_count(fixture.session);
    for iteration in 1 .. 16 loop
      fixture.dialog := Guiyom.Widget.About_Dialog.create
        (context => fixture.session'unchecked_access,
         application_name => "Standalone About",
         modal => iteration mod 2 = 0,
         version => "1.0", license_text => "Example license");
      fixture.dialog_live := True;
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
        (fixture.dialog, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter, fixture.dialog.is_visible and then
         fixture.dialog.is_modal = (iteration mod 2 = 0) and then
         snapshot.parent_handle = Guiyom.NULL_WINDOW_HANDLE,
         "A Session with no other Window must support independent About modality");
      if iteration mod 2 = 0 then
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (fixture.dialog, Guiyom.Events.Window_Close, close_event'access);
      else
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (fixture.dialog, Guiyom.Events.Key_Press, press'access);
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (fixture.dialog, Guiyom.Events.Key_Release, release_event'access);
      end if;
      fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;
      fixture.dialog_live := False;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test(fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test(fixture.session);
      Clair.Test.Assertions.assert_true
        (reporter, Guiyom.Session.Tester.z_order_window_count(fixture.session) = 0 and then
         Guiyom.Session.Tester.pending_widget_gc_count(fixture.session) = initial_gc,
         "Close and native close leave the parentless Session reusable");
    end loop;
    finalize (fixture);
  exception
    when others => finalize(fixture); raise;
  end test_parentless_about;

  procedure test_about_context_and_transient_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture, other : Test_Fixture;
    stale, unexpected : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    rejected : Boolean;
  begin
    initialize(fixture);
    initialize(other);
    fixture.dialog := Guiyom.Widget.About_Dialog.create
      (context => fixture.session'unchecked_access, application_name => "Transient only",
       transient_for => fixture.parent, modal => False);
    fixture.dialog_live := True;
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test(fixture.dialog, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter, not fixture.dialog.is_modal and then
       snapshot.parent_handle = fixture.parent.get_handle,
       "A nonmodal About retains its independent transient relationship");
    Guiyom.Widget.Window.destroy(fixture.dialog);
    fixture.dialog_live := False;

    rejected := False;
    begin
      unexpected := Guiyom.Widget.About_Dialog.create
        (context => null, application_name => "Null Session");
    exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then unexpected.is_null, "Null context rejects before allocation");

    rejected := False;
    begin
      unexpected := Guiyom.Widget.About_Dialog.create
        (context => fixture.session'unchecked_access, application_name => "Foreign target",
         transient_for => other.parent);
    exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then unexpected.is_null and then
       Guiyom.Session.Tester.z_order_window_count(fixture.session) = 1,
       "Cross-Session transient target rejects before content or Window allocation");

    stale := fixture.parent;
    Guiyom.Widget.Window.destroy(fixture.parent);
    rejected := False;
    begin
      unexpected := Guiyom.Widget.About_Dialog.create
        (context => fixture.session'unchecked_access, application_name => "Stale target",
         transient_for => stale);
    exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then unexpected.is_null and then
       Guiyom.Session.Tester.z_order_window_count(fixture.session) = 0,
       "A stale nonnull target fails instead of becoming a standalone Window");
    finalize(other);
    finalize(fixture);
  exception
    when others =>
      begin finalize(other); exception when others => null; end;
      begin finalize(fixture); exception when others => null; end;
      raise;
  end test_about_context_and_transient_admission;

  procedure test_initial_content_height
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    consumer_paused : Boolean := False;
    window_widget, root : Guiyom.Widget.Widget_Access := null;
    command : Guiyom.Display_Commands.Command_Access := null;
    found : Boolean;
    creates : Natural;
    initial : Guiyom.Size;
    natural : Guiyom.Size;
    snapshot : Guiyom.Snapshot.Window_Snapshot;

    procedure resume_consumer is
    begin
      if consumer_paused then
        consumer_paused := False;
        Guiyom.Display.Reference_Provider.resume_control_processing
          (Guiyom.Session.Tester.get_display_for_test(fixture.session).all);
      end if;
    end resume_consumer;

    procedure release_widgets is
    begin
      if root /= null then
        Guiyom.Widget.release_live(root); root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live(window_widget); window_widget := null;
      end if;
    end release_widgets;
  begin
    initialize(fixture);
    -- The test borrows the sole DCTR Consumer endpoint only after the real
    -- Reference backend has completed its deterministic pause rendezvous.
    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Tester.get_display_for_test(fixture.session).all);
    consumer_paused := True;
    Guiyom.Session.Tester.drain_control_commands_for_test(fixture.session);
    -- All six optional groups, including the paired website and hidden
    -- License document. The first immutable Create intent is the oracle
    -- target, not a snapshot corrected by a later resize.
    for mask in 0 .. 63 loop
      open_about
        (fixture,
         logo_path => (if mask mod 2 = 1 then "assets/guiyom-logo.svg" else ""),
         version => (if (mask / 2) mod 2 = 1 then "2026.10" else ""),
         description => (if (mask / 4) mod 2 = 1 then
           "A width-constrained description that wraps over several lines " &
           "while retaining every word in the actual content tree." else ""),
         copyright_notice => (if (mask / 8) mod 2 = 1 then "Copyright" else ""),
         website_text => (if (mask / 16) mod 2 = 1 then "Nimfsoft" else ""),
         website_uri => (if (mask / 16) mod 2 = 1 then "https://nimfsoft.com" else ""),
         license_text => (if (mask / 32) mod 2 = 1 then
           "Hidden License details must not increase the initial body height." else ""));
      creates := 0;
      initial := (0, 0);
      Guiyom.Session.Tester.publish_control_commands_for_test(fixture.session);
      loop
        Guiyom.Session.Tester.take_control_command_for_test
          (fixture.session, command, found);
        exit when not found;
        if command.kind = Guiyom.Display_Commands.Create_Window then
          creates := creates + 1;
          initial := command.create_window.initial_client_size;
        end if;
        Guiyom.Display_Commands.release(command);
      end loop;
      window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
        (fixture.dialog);
      root := Guiyom.Widget.Tester.retain_child_for_test(window_widget.all, 1);
      root.measure
        ((horizontal => (minimum => 0, maximum => (Guiyom.Finite, 420)),
          vertical => (minimum => 0, maximum => (kind => Guiyom.Unbounded))));
      natural := root.get_measure_result.preferred;
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
        (fixture.dialog, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter, creates = 1 and then initial.width = 420 and then
         initial.height = natural.height and then
         snapshot.initial_client_size = initial,
         "The first and only About Create intent must use actual natural " &
         "content height for optional mask" & Integer'image(mask));
      release_widgets;
      Guiyom.Widget.Window.destroy(fixture.dialog);
      fixture.dialog_live := False;
      Guiyom.Session.Tester.drain_control_commands_for_test(fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test(fixture.session);
    end loop;
    resume_consumer;
    finalize(fixture);
  exception
    when others =>
      Guiyom.Display_Commands.release(command);
      release_widgets;
      resume_consumer;
      finalize(fixture);
      raise;
  end test_initial_content_height;

  -- Stateless helpers: no package-level mutable test state is introduced.
  type Initial_Intent_Receipt is record
    creates, shows, recovered_windows : Natural := 0;
    initial : Guiyom.Size := (0, 0);
  end record;

  -- Requires the real Reference consumer's completed pause rendezvous and no
  -- concurrent producer. The returned commands are owned and released here.
  procedure capture_initial_intents
    (session : in out Guiyom.Session.Context;
     receipt : out Initial_Intent_Receipt)
  is
    command : Guiyom.Display_Commands.Command_Access := null;
    found : Boolean;
  begin
    receipt := (others => <>);
    for turn in 1 .. 4 loop
      Guiyom.Session.Tester.publish_control_commands_for_test(session);
      loop
        Guiyom.Session.Tester.take_control_command_for_test
          (session, command, found);
        exit when not found;
        case command.kind is
          when Guiyom.Display_Commands.Create_Window =>
            receipt.creates := receipt.creates + 1;
            receipt.initial := command.create_window.initial_client_size;
          when Guiyom.Display_Commands.Show_Window =>
            receipt.shows := receipt.shows + 1;
          when Guiyom.Display_Commands.Snapshot_Recovery =>
            receipt.recovered_windows :=
              receipt.recovered_windows + command.system_snapshot.count;
          when others =>
            null;
        end case;
        Guiyom.Display_Commands.release(command);
      end loop;
      exit when not
        Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
    end loop;
    if Guiyom.Session.Tester.control_publication_is_pending_for_test(session) then
      raise Program_Error with "About intent fixture failed to drain staging";
    end if;
  exception
    when others =>
      Guiyom.Display_Commands.release(command);
      raise;
  end capture_initial_intents;

  function measured_about_height
    (dialog : Guiyom.Widget.Window.Handle) return Guiyom.Coord
  is
    window_widget, root : Guiyom.Widget.Widget_Access := null;
    result : Guiyom.Coord;
    procedure release_widgets is
    begin
      if root /= null then
        Guiyom.Widget.release_live(root);
        root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live(window_widget);
        window_widget := null;
      end if;
    end release_widgets;
  begin
    window_widget :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test(dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test(window_widget.all, 1);
    root.measure
      ((horizontal => (minimum => 0, maximum => (Guiyom.Finite, 420)),
        vertical => (minimum => 0,
                     maximum => (kind => Guiyom.Unbounded))));
    result := Guiyom.Coord(root.get_measure_result.preferred.height);
    release_widgets;
    return result;
  exception
    when others =>
      release_widgets;
      raise;
  end measured_about_height;

  -- A replacement starts with a real paused consumer, a supported fixed-size
  -- operation, and a deterministic source policy. This hook retains no state.
  procedure prepare_about_replacement_display
    (display : in out Guiyom.Display.Context'class) is
  begin
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (display, True);
    Guiyom.Display.Reference_Provider.set_initial_typography_for_test
      (display,
       (status => Guiyom.Display.Initial_Typography_Ready,
        text_scale_factor => (numerator => 3, denominator => 2)));
    Guiyom.Display.Reference_Provider.pause_control_processing(display);
  end prepare_about_replacement_display;

  procedure test_initial_typography_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    receipt : Initial_Intent_Receipt;
    observation : Guiyom.Display.Initial_Typography_Observation;
    observed : Guiyom.Display.Initial_Typography_Observation;
    rejected : Boolean;
    consumer_paused : Boolean := False;

    procedure cleanup is
    begin
      if consumer_paused then
        consumer_paused := False;
        Guiyom.Display.Reference_Provider.resume_control_processing
          (Guiyom.Session.Tester.get_display_for_test(fixture.session).all);
      end if;
      finalize(fixture);
    end cleanup;
  begin
    initialize(fixture, with_parent => False);
    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Tester.get_display_for_test(fixture.session).all);
    consumer_paused := True;
    capture_initial_intents(fixture.session, receipt);

    for test in 1 .. 3 loop
      case test is
        when 1 =>
          observation :=
            (status => Guiyom.Display.Initial_Typography_Not_Ready);
        when 2 =>
          observation :=
            (status => Guiyom.Display.Initial_Typography_Query_Failed);
        when 3 =>
          observation :=
            (status => Guiyom.Display.Initial_Typography_Unsupported);
      end case;
      Guiyom.Display.Reference_Provider.set_initial_typography_for_test
        (Guiyom.Session.Tester.get_display_for_test(fixture.session).all,
         observation);
      -- The typed observation must retain its distinction before admission
      -- translates unavailability into the existing external exception.
      observed := Guiyom.Session.Tester.get_display_for_test(fixture.session)
        .query_initial_typography;
      Clair.Test.Assertions.assert_true
        (reporter, observed.status = observation.status,
         "The backend must retain the explicit unavailable typography status");
      rejected := False;
      begin
        fixture.dialog := Guiyom.Widget.About_Dialog.create
          (context => fixture.session'unchecked_access,
           application_name => "Unavailable typography",
           modal => False);
        fixture.dialog_live := True;
      exception
        when Guiyom.Session.Display_Unavailable =>
          rejected := True;
      end;
      capture_initial_intents(fixture.session, receipt);
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then fixture.dialog.is_null and then
         receipt.creates = 0 and then receipt.shows = 0 and then
         receipt.recovered_windows = 0 and then
         Guiyom.Session.Tester.z_order_window_count(fixture.session) = 0,
         "Unavailable typography must publish no Create, Show or live snapshot");
      if not fixture.dialog.is_null then
        Guiyom.Widget.Window.destroy(fixture.dialog);
        fixture.dialog_live := False;
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test
          (fixture.session);
        Guiyom.Session.Tester.process_widget_gc_for_test(fixture.session);
        capture_initial_intents(fixture.session, receipt);
      end if;
    end loop;

    Guiyom.Display.Reference_Provider.set_initial_typography_for_test
      (Guiyom.Session.Tester.get_display_for_test(fixture.session).all,
       (status => Guiyom.Display.Initial_Typography_Ready,
        text_scale_factor => Guiyom.UNIT_SCALE));
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Tester.get_display_for_test(fixture.session).all, False);
    rejected := False;
    begin
      fixture.dialog := Guiyom.Widget.About_Dialog.create
        (context => fixture.session'unchecked_access,
         application_name => "Unsupported fixed size",
         modal => False);
      fixture.dialog_live := True;
    exception
      when Guiyom.Widget.About_Dialog.Unsupported_Fixed_Size =>
        rejected := True;
    end;
    capture_initial_intents(fixture.session, receipt);
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then fixture.dialog.is_null and then
       receipt.creates = 0 and then receipt.shows = 0 and then
       receipt.recovered_windows = 0 and then
       Guiyom.Session.Tester.z_order_window_count(fixture.session) = 0,
       "Unsupported fixed size must reject before the first Create intent");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_initial_typography_admission;

  procedure test_initial_typography_nonunit_height
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    receipt : Initial_Intent_Receipt;
    unit_height : Guiyom.Extent := 0;
    factor : Guiyom.Rational_Scale;
    scales : Guiyom.Scale_Set;
    consumer_paused : Boolean := False;
    procedure cleanup is
    begin
      if consumer_paused then
        consumer_paused := False;
        Guiyom.Display.Reference_Provider.resume_control_processing
          (Guiyom.Session.Tester.get_display_for_test(fixture.session).all);
      end if;
      finalize(fixture);
    end cleanup;
  begin
    initialize(fixture, with_parent => False);
    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Tester.get_display_for_test(fixture.session).all);
    consumer_paused := True;
    capture_initial_intents(fixture.session, receipt);

    for test in 1 .. 2 loop
      factor := (if test = 1 then Guiyom.UNIT_SCALE
                 else (numerator => 2, denominator => 1));
      Guiyom.Display.Reference_Provider.set_initial_typography_for_test
        (Guiyom.Session.Tester.get_display_for_test(fixture.session).all,
         (status => Guiyom.Display.Initial_Typography_Ready,
          text_scale_factor => factor));
      fixture.dialog := Guiyom.Widget.About_Dialog.create
        (context => fixture.session'unchecked_access,
         application_name => "Typography before a native Window",
         description => "A long description wraps using the captured logical " &
           "text factor before the sole native creation request is published.",
         modal => False);
      fixture.dialog_live := True;
      capture_initial_intents(fixture.session, receipt);
      scales := fixture.dialog.get_scales;
      Clair.Test.Assertions.assert_true
        (reporter, receipt.creates = 1 and then receipt.initial.width = 420 and then
         Guiyom.Coord(receipt.initial.height) =
           measured_about_height(fixture.dialog) and then
         scales.display_scale = Guiyom.UNIT_SCALE and then
         scales.text_scale_factor = factor and then scales.font_scale = factor,
         "Initial natural height must use the explicit logical text factor");
      if test = 1 then
        unit_height := receipt.initial.height;
      else
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Coord(receipt.initial.height) > Guiyom.Coord(unit_height),
           "Enlarged initial typography must increase actual content height");
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, not Guiyom.Widget.Window.Tester.has_native_size(fixture.dialog),
         "Initial measurement must not fabricate an observed native surface");
      if test = 2 then
        Guiyom.Widget.Window.Tester.set_realized_for_test(fixture.dialog, True);
        Guiyom.Widget.Window.Tester.clear_pending_work_for_test(fixture.dialog);
        declare
          ev : aliased Guiyom.Events.Event :=
            (kind => Guiyom.Events.Window_Resize,
             resize => (observation =>
               (source_generation => 0, rejected_show_revision => 0,
            sequence => 1, display_scale_numerator => 1,
                display_scale_denominator => 1,
                text_scale_factor_numerator => 1, text_scale_factor_denominator => 1,
                logical_extent_available => True, logical_width => 420,
                logical_height => Interfaces.Integer_64(receipt.initial.height),
                physical_extent_available => True, physical_width => 420,
                physical_height => Interfaces.Integer_64(receipt.initial.height),
                presentation_available => True, applied_size_control_revision => 0)),
             others => <>);
        begin
          Guiyom.Widget.Window.Tester.dispatch_event_for_test
            (fixture.dialog, Guiyom.Events.Window_Resize, ev'access);
        end;
        scales := fixture.dialog.get_scales;
        Clair.Test.Assertions.assert_true
          (reporter, scales.text_scale_factor = Guiyom.UNIT_SCALE and then
           Guiyom.Widget.Window.Tester.is_layout_pending(fixture.dialog),
           "First actual unit-scale surface replaces captured factor two and invalidates layout");
        capture_initial_intents(fixture.session, receipt);
        Clair.Test.Assertions.assert_true
          (reporter, receipt.creates = 0,
           "Actual surface takeover must not issue a second native Create");
      end if;
      Guiyom.Widget.Window.destroy(fixture.dialog);
      fixture.dialog_live := False;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test
        (fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test(fixture.session);
      capture_initial_intents(fixture.session, receipt);
    end loop;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_initial_typography_nonunit_height;

  procedure test_initial_typography_capture_races
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure run_case (replace_display : Boolean) is
      fixture : Test_Fixture;
      receipt : Initial_Intent_Receipt;
      baseline_size : Guiyom.Size;
      old_identity : Natural;
      initial_attempts : Natural;
      replacement_ready : Boolean := False;
      factor : constant Guiyom.Rational_Scale := (3, 2);
      scales : Guiyom.Scale_Set;
      type Construction_Outcome is
        (Created, Display_Rejected, Unexpected_Exception);
      outcome : Construction_Outcome := Unexpected_Exception;
      failure_detail : Ada.Strings.Unbounded.Unbounded_String;
      deadline : Ada.Real_Time.Time;

      procedure cleanup is
      begin
        if fixture.session_initialized then
          -- The setter itself is an unsynchronized test seam. Serialize its
          -- restoration against a possibly unfinished replacement attempt.
          Guiyom.Session.Tester.lock_display_recovery_for_test(fixture.session);
          begin
            Guiyom.Session.Tester.set_display_startup_hook(fixture.session, null);
          exception
            when others =>
              Guiyom.Session.Tester.unlock_display_recovery_for_test
                (fixture.session);
              raise;
          end;
          Guiyom.Session.Tester.unlock_display_recovery_for_test(fixture.session);
          Guiyom.Session.Tester.resume_window_construction_after_admission
            (fixture.session);
        end if;
        -- Consumer remains paused. Finalization stops/joins the actual current
        -- backend even while paused. Never resume or dereference the old source
        -- after replacement or during an uncertain recovery outcome.
        finalize(fixture);
      end cleanup;
    begin
      initialize(fixture, with_parent => False);
      Guiyom.Display.Reference_Provider.pause_control_processing
        (Guiyom.Session.Tester.get_display_for_test(fixture.session).all);
      Guiyom.Display.Reference_Provider.set_initial_typography_for_test
        (Guiyom.Session.Tester.get_display_for_test(fixture.session).all,
         (status => Guiyom.Display.Initial_Typography_Ready,
          text_scale_factor => factor));
      capture_initial_intents(fixture.session, receipt);
      -- Exact same-content baseline: no fixed host-font pixel expectation.
      fixture.dialog := Guiyom.Widget.About_Dialog.create
        (context => fixture.session'unchecked_access,
         application_name => "Captured typography",
         description => "The initial text factor belongs to one capture.",
         modal => False);
      fixture.dialog_live := True;
      capture_initial_intents(fixture.session, receipt);
      baseline_size := receipt.initial;
      Guiyom.Widget.Window.destroy(fixture.dialog);
      fixture.dialog_live := False;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test
        (fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test(fixture.session);
      capture_initial_intents(fixture.session, receipt);
      old_identity := Guiyom.Display.Reference_Provider.instance_identity
        (Guiyom.Session.Tester.get_display_for_test(fixture.session).all);
      initial_attempts :=
        Guiyom.Session.Tester.display_recovery_attempt_count(fixture.session);

      -- This inner master joins its dependent task before fixture teardown.
      -- Its result rendezvous transfers the only returned Handle to the main
      -- test task; neither task concurrently mutates fixture.dialog.
      declare
        started, collected : Boolean := False;
        task creator is
          entry start;
          entry collect
            (result : out Guiyom.Widget.Window.Handle;
             status : out Construction_Outcome);
        end creator;
        task body creator is
          created_result : Guiyom.Widget.Window.Handle :=
            Guiyom.Widget.Window.NULL_HANDLE;
          created_status : Construction_Outcome := Unexpected_Exception;
        begin
          select
            accept start;
          or
            terminate;
          end select;
          begin
            created_result := Guiyom.Widget.About_Dialog.create
              (context => fixture.session'unchecked_access,
               application_name => "Captured typography",
               description => "The initial text factor belongs to one capture.",
               modal => False);
            created_status := Created;
          exception
            when Guiyom.Session.Display_Unavailable =>
              created_status := Display_Rejected;
            when error : others =>
              failure_detail := Ada.Strings.Unbounded.to_unbounded_string
                (Ada.Exceptions.exception_information(error));
              created_status := Unexpected_Exception;
          end;
          accept collect
            (result : out Guiyom.Widget.Window.Handle;
             status : out Construction_Outcome)
          do
            result := created_result;
            status := created_status;
          end collect;
        end creator;

        procedure settle_creator is
        begin
          Guiyom.Session.Tester.resume_window_construction_after_admission
            (fixture.session);
          if started and then not collected then
            creator.collect(fixture.dialog, outcome);
            collected := True;
            fixture.dialog_live := not fixture.dialog.is_null;
          end if;
        end settle_creator;
      begin
        Guiyom.Session.Tester.pause_window_construction_after_admission
          (fixture.session);
        creator.start;
        started := True;
        if not Guiyom.Session.Tester.wait_for_window_construction_pause
          (fixture.session, timeout_secs => 3.0)
        then
          raise Program_Error with "About constructor did not reach capture gate";
        end if;

        if replace_display then
          Guiyom.Session.Tester.set_display_startup_hook
            (fixture.session, prepare_about_replacement_display'access);
          Guiyom.Display.Reference_Provider.crash_backend_for_test
            (Guiyom.Session.Tester.get_display_for_test(fixture.session).all);
          deadline := Ada.Real_Time.clock + Ada.Real_Time.to_time_span(5.0);
          loop
            Guiyom.Session.Tester.process_event_queue_opportunity_for_test
              (fixture.session);
            if Guiyom.Session.Tester.display_recovery_attempt_count
                 (fixture.session) > initial_attempts and then
               not Guiyom.Session.Tester.display_recovery_transition_is_active
                 (fixture.session) and then
               not Guiyom.Session.Tester.display_instance_is_absent_for_test
                 (fixture.session)
            then
              replacement_ready := True;
              exit;
            end if;
            exit when Ada.Real_Time.clock >= deadline;
            delay 0.005;
          end loop;
          if not replacement_ready then
            raise Program_Error with "About replacement Display did not settle";
          end if;
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Display.Reference_Provider.instance_identity
               (Guiyom.Session.Tester.get_display_for_test(fixture.session).all)
                 /= old_identity,
             "The race must replace the actual source Display instance");
          capture_initial_intents(fixture.session, receipt);
          Clair.Test.Assertions.assert_true
            (reporter, receipt.creates = 0 and then
             receipt.recovered_windows = 0,
             "A Constructing About must not appear in recovery snapshots");
        else
          Guiyom.Display.Reference_Provider.set_initial_typography_for_test
            (Guiyom.Session.Tester.get_display_for_test(fixture.session).all,
             (status => Guiyom.Display.Initial_Typography_Ready,
              text_scale_factor => (2, 1)));
        end if;
        settle_creator;
      exception
        when failure : others =>
          declare
            primary : Ada.Exceptions.Exception_Occurrence;
          begin
            Ada.Exceptions.save_occurrence(primary, failure);
            -- Do not reclaim Session/Runtime while the creator may still use
            -- them. The suite's process deadline bounds a genuine stuck task.
            settle_creator;
            Ada.Exceptions.reraise_occurrence(primary);
          end;
      end;

      -- The creator is terminated before this point, not merely "done".
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test
        (fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test(fixture.session);
      capture_initial_intents(fixture.session, receipt);
      if replace_display then
        -- Construction rollback is bounded maintenance, not synchronous free.
        for attempt in 1 .. 200 loop
          exit when Guiyom.Session.Tester.z_order_window_count(fixture.session) = 0;
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test(fixture.session);
          delay 0.001;
        end loop;
        capture_initial_intents(fixture.session, receipt);
        Clair.Test.Assertions.assert_true
          (reporter, outcome = Display_Rejected and then
           fixture.dialog.is_null and then receipt.creates = 0 and then
           receipt.shows = 0 and then receipt.recovered_windows = 0 and then
           Guiyom.Session.Tester.z_order_window_count(fixture.session) = 0,
           "Replacement must abort measured construction without native intent: " &
           Construction_Outcome'image(outcome) &
           " creates" & Natural'image(receipt.creates) &
           " shows" & Natural'image(receipt.shows) &
           " recovery" & Natural'image(receipt.recovered_windows) &
           " z" & Natural'image(Guiyom.Session.Tester.z_order_window_count(fixture.session)) &
           " " & Ada.Strings.Unbounded.to_string(failure_detail));
        if not fixture.dialog.is_null then
          -- Assertions record failures; an unexpected success must still be
          -- destroyed before the reuse witness overwrites the owned Handle.
          Guiyom.Widget.Window.destroy(fixture.dialog);
          fixture.dialog_live := False;
          Guiyom.Session.Tester.process_maintenance_opportunity_for_test
            (fixture.session);
          Guiyom.Session.Tester.process_widget_gc_for_test(fixture.session);
          capture_initial_intents(fixture.session, receipt);
        end if;
        -- The replacement is supported and independently usable, not a false
        -- positive caused by unsupported fixed-size capability on reconnect.
        fixture.dialog := Guiyom.Widget.About_Dialog.create
          (context => fixture.session'unchecked_access,
           application_name => "Captured typography",
           description => "The initial text factor belongs to one capture.",
           modal => False);
        fixture.dialog_live := True;
        capture_initial_intents(fixture.session, receipt);
        Clair.Test.Assertions.assert_true
          (reporter, receipt.creates = 1 and then
           receipt.initial = baseline_size,
           "The supported replacement must admit a later fresh About capture");
      else
        if not fixture.dialog.is_null then
          scales := fixture.dialog.get_scales;
        end if;
        Clair.Test.Assertions.assert_true
          (reporter, outcome = Created and then not fixture.dialog.is_null
           and then receipt.creates = 1 and then
           receipt.initial = baseline_size and then
           scales.text_scale_factor = factor and then
           Guiyom.Display.Reference_Provider.instance_identity
             (Guiyom.Session.Tester.get_display_for_test(fixture.session).all)
               = old_identity,
           "Same-source settings change must preserve capture-linearized size");
      end if;
      cleanup;
    exception
      when others =>
        cleanup;
        raise;
    end run_case;
  begin
    run_case(False);
    run_case(True);
  end test_initial_typography_capture_races;


  procedure run_native_height_probe is
    owner : Guiyom.Default_Runtime.Owner;
    session : aliased Guiyom.Session.Context;
    dialog : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    runtime_ready, session_ready : Boolean := False;
    status : Clair.Status.Code;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    surface : Guiyom.Window_Control.Surface_Configuration;
    procedure cleanup is
    begin
      if not dialog.is_null then Guiyom.Widget.Window.destroy(dialog); end if;
      if session_ready then
        Guiyom.Session.finalize(session);
        session_ready := False;
      end if;
      if runtime_ready then
        status := Guiyom.Default_Runtime.finalize(owner);
        if status /= Clair.Status.OK then
          raise Program_Error with "Native About Runtime cleanup failed";
        end if;
        runtime_ready := False;
      end if;
    end cleanup;
  begin
    status := Guiyom.Default_Runtime.initialize(owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Native About Runtime initialization failed";
    end if;
    runtime_ready := True;
    Guiyom.Session.initialize(session, Guiyom.Default_Runtime.get_runtime(owner).all);
    session_ready := True;
    Ada.Text_IO.put_line("Native About backend: " & Ada.Tags.expanded_name
      (Guiyom.Session.Tester.get_display_for_test(session).all'Tag));
    for full in Boolean loop
      dialog := Guiyom.Widget.About_Dialog.create
        (context => session'unchecked_access,
         application_name => "Native initial About height",
         logo_path => (if full then "assets/guiyom-logo.svg" else ""),
         version => (if full then "Version 2026.10" else ""),
         description => (if full then
           "The complete visible content is measured before native creation, " &
           "including this wrapping description and the copyright below." else ""),
         copyright_notice => (if full then
           "Copyright 2026. Natural height includes every optional visible row." else ""),
         website_text => (if full then "Project website" else ""),
         website_uri => (if full then "https://nimfsoft.com" else ""),
         license_text => (if full then "Separate scrolling license page." else ""),
         modal => False);
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test(dialog, snapshot);
      for attempt in 1 .. 3000 loop
        Guiyom.Session.Tester.publish_control_commands_for_test(session);
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        exit when Guiyom.Widget.Window.Tester.has_native_size(dialog);
        delay 0.001;
      end loop;
      Guiyom.Widget.Window.Tester.capture_surface_configuration_for_test(dialog, surface);
      if not surface.logical_client_size.present or else
         surface.logical_client_size.value /= snapshot.initial_client_size or else
         not surface.presentation_available or else dialog.is_resizable
      then
        raise Program_Error with "Native About did not realize the final initial extent";
      end if;
      Ada.Text_IO.put_line("Native About full=" & Boolean'image(full) &
        " initial=" & Guiyom.Extent'image(snapshot.initial_client_size.width) &
        "x" & Guiyom.Extent'image(snapshot.initial_client_size.height));
      Guiyom.Widget.Window.destroy(dialog);
      for attempt in 1 .. 200 loop
        exit when Guiyom.Session.Tester.z_order_window_count(session) = 0;
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        delay 0.001;
      end loop;
    end loop;
    cleanup;
    Ada.Text_IO.put_line("Native About initial-height probe PASS");
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.save_occurrence(primary, failure);
        cleanup;
        Ada.Exceptions.reraise_occurrence(primary);
      end;
  end run_native_height_probe;

  -- Insert before run; no additional context or use clauses are required.
  procedure test_wrapped_footer_natural_height
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    window_widget, root, normal_body, action_row :
      Guiyom.Widget.Widget_Access := null;
    buttons : array (Positive range 1 .. 3) of Guiyom.Widget.Widget_Access :=
      [others => null];
    expected : array (Positive range 1 .. 3) of Guiyom.Size;
    single_line : array (Positive range 1 .. 3) of Guiyom.Size;
    font_sizes : constant array (Positive range <>) of Guiyom.Coord := [32, 64];
    widths : constant array (Positive range <>) of Guiyom.Extent := [181, 180];
    gap : constant Guiyom.Extent := 12;
    padding : constant Guiyom.Extent := 12;
    unlimited : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));

    procedure release_widgets is
    begin
      for i in reverse buttons'range loop
        if buttons(i) /= null then
          Guiyom.Widget.release_live(buttons(i));
          buttons(i) := null;
        end if;
      end loop;
      if action_row /= null then
        Guiyom.Widget.release_live(action_row); action_row := null;
      end if;
      if normal_body /= null then
        Guiyom.Widget.release_live(normal_body); normal_body := null;
      end if;
      if root /= null then
        Guiyom.Widget.release_live(root); root := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live(window_widget); window_widget := null;
      end if;
    end release_widgets;
  begin
    initialize(fixture);
    open_about(fixture, license_text => "License content remains hidden.");
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    root := Guiyom.Widget.Tester.retain_child_for_test(window_widget.all, 1);
    normal_body := Guiyom.Widget.Tester.retain_child_for_test(root.all, 1);
    action_row := Guiyom.Widget.Tester.retain_child_for_test(root.all, 3);
    for i in buttons'range loop
      buttons(i) := Guiyom.Widget.Tester.retain_child_for_test(action_row.all, i);
    end loop;

    for font_size of font_sizes loop
      declare
        theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
      begin
        theme.typography.default_font.size := font_size;
        fixture.dialog.set_theme(theme);
      end;
      for width of widths loop
        declare
          available : constant Guiyom.Extent := width - 2 * padding;
          cap : constant Guiyom.Extent := (available - gap) / 2;
          button_constraints : constant Guiyom.Measure_Constraints :=
            (horizontal =>
               (minimum => 0, maximum => Guiyom.finite_limit(cap)),
             vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
          constraints : constant Guiyom.Measure_Constraints :=
            (horizontal =>
               (minimum => 0, maximum => Guiyom.finite_limit(width)),
             vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
          footer_height, widest, shared_width : Guiyom.Extent := 0;
          left_height : Guiyom.Extent;
          natural : Guiyom.Size;
          row_rect, left_rect, back_rect, right_rect : Guiyom.Rect;
          wrapped : Boolean := False;
        begin
          -- Independent oracle: ask the actual buttons to measure at the
          -- paired cap, rather than deriving expected height from Action_Row.
          for i in buttons'range loop
            buttons(i).measure(unlimited);
            single_line(i) := buttons(i).get_measure_result.preferred;
            buttons(i).measure(button_constraints);
            expected(i) := buttons(i).get_measure_result.preferred;
            footer_height := Guiyom.Extent'max
              (footer_height, expected(i).height);
            widest := Guiyom.Extent'max(widest, expected(i).width);
            wrapped := wrapped or else
              expected(i).height > single_line(i).height;
          end loop;
          shared_width := Guiyom.Extent'min(widest, cap);
          left_height := Guiyom.Extent'max
            (expected(1).height, expected(2).height);
          Clair.Test.Assertions.assert_true
            (reporter, wrapped,
             "Large-font footer fixture must actually wrap at paired width");

          -- Restore the complete tree's own measurement after the oracle.
          Guiyom.Widget.Window.Tester.measure_for_test
            (fixture.dialog, constraints);
          natural := root.get_measure_result.preferred;
          for i in buttons'range loop
            Clair.Test.Assertions.assert_true
              (reporter,
               buttons(i).get_measure_result.preferred = expected(i),
               "Every About action, including hidden Back, must be measured " &
               "at (available - ACTION_GAP) / 2");
          end loop;
          Clair.Test.Assertions.assert_true
            (reporter,
             action_row.get_measure_result.preferred.height = footer_height
             and then natural.height =
               normal_body.get_measure_result.preferred.height +
               footer_height + 2 * padding + gap,
             "Natural About height must include the actual wrapped footer " &
             "height, root insets and body/footer spacing");

          Guiyom.Widget.Window.Tester.arrange_for_test
            (fixture.dialog,
             (x => 0, y => 0, width => Guiyom.Coord(width),
              height => Guiyom.Coord(natural.height)));
          row_rect := action_row.get_geometry;
          left_rect := buttons(1).get_geometry;
          back_rect := buttons(2).get_geometry;
          right_rect := buttons(3).get_geometry;
          Clair.Test.Assertions.assert_true
            (reporter,
             row_rect.width = Guiyom.Coord(available) and then
             row_rect.height = Guiyom.Coord(footer_height) and then
             row_rect.y + row_rect.height + Guiyom.Coord(padding) =
               Guiyom.Coord(natural.height) and then
             left_rect = back_rect and then
             left_rect.width = Guiyom.Coord(shared_width) and then
             right_rect.width = left_rect.width and then
             left_rect.x = 0 and then
             right_rect.x + right_rect.width = row_rect.width and then
             right_rect.x - left_rect.width >= Guiyom.Coord(gap) and then
             left_rect.height = Guiyom.Coord(left_height) and then
             right_rect.height = Guiyom.Coord(expected(3).height) and then
             left_rect.y >= 0 and then right_rect.y >= 0 and then
             left_rect.y + left_rect.height <= row_rect.height and then
             right_rect.y + right_rect.height <= row_rect.height,
             "Natural-height arrangement must preserve equal nonoverlapping " &
             "License/Back/Close widths and the complete wrapped footer");

          -- Separate allocation-only witness. Matching-width measurement
          -- already clamps preferred widths to cap, so it cannot distinguish
          -- old available/2 arrangement from the corrected gap-aware cap.
          action_row.measure(unlimited);
          widest := 0;
          for i in buttons'range loop
            widest := Guiyom.Extent'max
              (widest, buttons(i).get_measure_result.preferred.width);
          end loop;
          Clair.Test.Assertions.assert_true
            (reporter, widest > cap,
             "Allocation-only witness must constrain wider measured actions");
          action_row.arrange
            ((x => 0, y => 0, width => Guiyom.Coord(available),
              height => Guiyom.Coord
                (action_row.get_measure_result.preferred.height)));
          left_rect := buttons(1).get_geometry;
          back_rect := buttons(2).get_geometry;
          right_rect := buttons(3).get_geometry;
          Clair.Test.Assertions.assert_true
            (reporter,
             left_rect = back_rect and then
             left_rect.width = Guiyom.Coord(cap) and then
             right_rect.width = Guiyom.Coord(cap) and then
             left_rect.x = 0 and then
             right_rect.x + right_rect.width = Guiyom.Coord(available) and then
             right_rect.x - left_rect.width =
               Guiyom.Coord(available - 2 * cap),
             "A narrower allocation must reserve ACTION_GAP before halving " &
             "the available width, including the odd-pixel remainder");
        end;
      end loop;
    end loop;
    release_widgets;
    finalize(fixture);
  exception
    when others =>
      release_widgets;
      finalize(fixture);
      raise;
  end test_wrapped_footer_natural_height;

  -- Add to run:
  -- Clair.Test.Reporter.run_scenario
  --   (reporter, "About wrapped footer natural height and paired width",
  --    test_wrapped_footer_natural_height'access);

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "About wrapped footer natural height and paired width",
       test_wrapped_footer_natural_height'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "About initial typography admission",
       test_initial_typography_admission'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "About initial nonunit typography height",
       test_initial_typography_nonunit_height'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "About initial typography source races",
       test_initial_typography_capture_races'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Initial About natural content height",
       test_initial_content_height'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "About context and independent transient admission",
       test_about_context_and_transient_admission'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Parentless About and reusable Session", test_parentless_about'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Generic Dialog construction contract",
       test_generic_dialog_construction_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Generic Dialog rejects invalid construction",
       test_generic_dialog_rejects_invalid_construction'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Fixed-size About unsupported rollback",
       test_fixed_size_unsupported_rolls_back'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Minimal About composition and optional rows",
       test_minimal_composition_and_optional_rows'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About logo failure atomicity",
       test_logo_failure_atomicity'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About logo layout across typography and constrained allocations",
       test_logo_layout_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About License view composition and toggle",
       test_license_view_composition_and_toggle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About website pair admission and Hyperlink composition",
       test_website_pair_admission_and_composition'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About website work survives Window retirement without a host loop",
       test_website_lifetime_without_host_loop'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About website queue pressure and Window recreation",
       test_website_queue_pressure_and_window_reuse'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About website shutdown joins pending work after Window retirement",
       test_website_shutdown_with_pending_activations'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About action layout is bounded and bottom aligned",
       test_action_layout_is_bounded_and_bottom_aligned'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About default initial Close focus indicator",
       test_default_initial_close_indicator'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About Close focus and parent focus return",
       test_close_focus_and_parent_focus_return'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About native close and repeated lifetime",
       test_native_close_and_repeated_lifetime'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About modal conflict rolls back second Window",
       test_modal_conflict_rolls_back_second_window'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "About rejects empty application name",
       test_empty_application_name_rejected'access);
  end run;

end Tests.About_Dialog;
