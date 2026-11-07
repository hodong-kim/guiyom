-- ============================================================================
-- tests-window_overlay_bounds.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Test.Assertions;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Theme;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;

package body Tests.Window_Overlay_Bounds is

  use type Guiyom.Session.Context_Access;
  use type Guiyom.Window_Identity;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Coord;
  use type Guiyom.Rect;
  use type Guiyom.Axis_Constraints;
  use type Guiyom.Widget.Window.Presentation.Overlay_Id;
  use type Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;

  type Owner_Layout is new Guiyom.Widget.Object with record
    owner : Guiyom.Widget.Widget_Access := null;
    owner_rect : Guiyom.Rect := (20, 30, 40, 25);
  end record;
  type Owner_Layout_Access is access all Owner_Layout;
  overriding procedure on_arrange
    (self : in out Owner_Layout; allocated_rect : Guiyom.Rect);

  type Callback_Probe is record
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    calls : Natural := 0;
    context_valid, outside_lock, authority_valid : Boolean := False;
    retire_before_query : Boolean := False;
    follow_layout : Boolean := True;
    fail_callback, close_popup, replace_popup : Boolean := False;
    popup_references, owner_references : Natural := 0;
  end record;
  type Callback_Probe_Access is access all Callback_Probe;

  type Live_Popup is new Guiyom.Widget.Object with record
    preferred : Guiyom.Size := (80, 40);
    completion_probe : Callback_Probe_Access := null;
    measure_count : Natural := 0;
    arrange_count : Natural := 0;
    fail_measure : Boolean := False;
    fail_arrange : Boolean := False;
    invalidate_during_arrange : Boolean := False;
    invalidate_during_measure : Boolean := False;
    hook_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    reenter_measure, reenter_arrange : Boolean := False;
    replacement, replacement_owner : Guiyom.Widget.Widget_Access := null;
  end record;
  type Live_Popup_Access is access all Live_Popup;
  overriding function on_measure
    (self : in out Live_Popup; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;
  overriding procedure on_arrange
    (self : in out Live_Popup; allocated_rect : Guiyom.Rect);

  overriding procedure on_arrange
    (self : in out Owner_Layout; allocated_rect : Guiyom.Rect)
  is
    pragma Unreferenced (allocated_rect);
  begin
    if self.owner /= null then self.owner.arrange (self.owner_rect); end if;
  end on_arrange;

  procedure popup_after_layout
    (context  : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity;
     popup    : not null Guiyom.Widget.Widget_Access;
     owner    : not null Guiyom.Widget.Widget_Access;
     id       : Guiyom.Widget.Window.Presentation.Overlay_Id;
     revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
  is
    probe : constant Callback_Probe_Access := Live_Popup(popup.all).completion_probe;
  begin
    probe.calls := probe.calls + 1;
    probe.context_valid :=
      context = probe.window.get_session and then
      identity = Guiyom.Widget.Window.Tester.identity_for_test (probe.window) and then
      id = Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (probe.window) and then
      revision = Guiyom.Widget.Window.Presentation.get_popup_publication_state
        (probe.window, owner).revision;
    -- This public operation rejects a pre-held Window LCBS even on this task.
    probe.window.request_widget_focus (owner);
    probe.outside_lock := True;
    if probe.retire_before_query then
      Guiyom.Widget.Window.Presentation.hide_popup (probe.window);
    end if;
    declare
      object : Guiyom.Widget.Widget_Access;
      lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
      token, inactive : Guiyom.Widget.Boundary_Lease;
      locked : Boolean := False;
      current, stale, inactive_rejected, released_rejected : Boolean := False;
      width_current, width_valid, width_rejected : Boolean := False;
      width_constraints : Guiyom.Axis_Constraints;
    begin
      if not Guiyom.Session.Widget_Bridge.try_acquire_window_dispatch
        (context.all, identity, object, lease)
      then
        raise Program_Error with "callback checker test lost its Window";
      end if;
      object.acquire (token);
      locked := True;
      current := Guiyom.Widget.Window.Presentation.popup_publication_is_current_locked
        (lease, token, popup, owner, id, revision);
      stale := Guiyom.Widget.Window.Presentation.popup_publication_is_current_locked
        (lease, token, popup, owner,
         Guiyom.Widget.Window.Presentation.Overlay_Id'succ (id), revision);
      Guiyom.Widget.Window.Presentation.capture_root_popup_width_locked
        (lease, token, popup, owner, id, revision,
         width_constraints, width_current);
      width_valid :=
        width_current = (current and then probe.follow_layout)
        and then width_constraints =
          (if width_current then
             (minimum => Guiyom.Extent'Min
                (owner.get_geometry.width, object.get_geometry.width),
              maximum => Guiyom.finite_limit (object.get_geometry.width))
           else (minimum => 0, maximum => Guiyom.finite_limit (0)));
      Guiyom.Widget.Window.Presentation.capture_root_popup_width_locked
        (lease, token, popup, owner,
         Guiyom.Widget.Window.Presentation.Overlay_Id'succ (id), revision,
         width_constraints, width_current);
      width_valid := width_valid and then not width_current
        and then width_constraints =
          (minimum => 0, maximum => Guiyom.finite_limit (0));
      begin
        Guiyom.Widget.Window.Presentation.capture_root_popup_width_locked
          (lease, inactive, popup, owner, id, revision,
           width_constraints, width_current);
      exception
        when Program_Error => width_rejected := True;
      end;
      width_valid := width_valid and then width_rejected;
      begin
        stale := Guiyom.Widget.Window.Presentation.popup_publication_is_current_locked
          (lease, inactive, popup, owner, id, revision);
      exception
        when Program_Error => inactive_rejected := True;
      end;
      locked := False;
      Guiyom.Widget.release (token);
      begin
        stale := Guiyom.Widget.Window.Presentation.popup_publication_is_current_locked
          (lease, token, popup, owner, id, revision);
      exception
        when Program_Error => released_rejected := True;
      end;
      width_rejected := False;
      begin
        Guiyom.Widget.Window.Presentation.capture_root_popup_width_locked
          (lease, token, popup, owner, id, revision,
           width_constraints, width_current);
      exception
        when Program_Error => width_rejected := True;
      end;
      probe.authority_valid :=
        (if probe.retire_before_query then not current else current) and then
        not stale and then inactive_rejected and then released_rejected
        and then width_valid and then width_rejected;
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
    exception
      when others =>
        if locked then Guiyom.Widget.release (token); end if;
        Guiyom.Session.Widget_Bridge.release_window_call (lease);
        raise;
    end;
    probe.popup_references :=
      Guiyom.Widget.Tester.active_reference_count_for_test (popup.all);
    probe.owner_references :=
      Guiyom.Widget.Tester.active_reference_count_for_test (owner.all);
    if probe.close_popup then
      Guiyom.Widget.Window.Presentation.hide_popup (probe.window);
    end if;
    if probe.replace_popup then
      declare
        replacement : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access'(new Live_Popup);
      begin
        Guiyom.Widget.Window.Presentation.show_popup
          (probe.window, replacement, 5, 6, owner => owner);
      end;
    end if;
    if probe.fail_callback then
      raise Program_Error with "popup after-layout callback failure";
    end if;
  end popup_after_layout;

  procedure reenter_popup (self : in out Live_Popup) is
    candidate : constant Guiyom.Widget.Widget_Access := self.replacement;
  begin
    self.reenter_measure := False;
    self.reenter_arrange := False;
    if candidate = null then
      Guiyom.Widget.Window.Presentation.hide_popup (self.hook_window);
    else
      Guiyom.Widget.Window.Presentation.show_popup
        (self.hook_window, candidate, 7, 9, owner => self.replacement_owner);
      self.replacement := null;
    end if;
  end reenter_popup;

  overriding function on_measure
    (self : in out Live_Popup; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    pragma Unreferenced (constraints);
    theme : constant Guiyom.Theme.Definition := self.get_theme;
  begin
    self.measure_count := self.measure_count + 1;
    if self.fail_measure then
      raise Program_Error with "live popup measure failure";
    end if;
    if self.invalidate_during_measure then
      self.invalidate_during_measure := False;
      self.invalidate_layout;
    end if;
    if self.reenter_measure then reenter_popup (self); end if;
    return
      (minimum => (0, 0),
       preferred =>
         (self.preferred.width,
          self.preferred.height + Guiyom.Extent(theme.typography.default_font.size)));
  end on_measure;

  overriding procedure on_arrange
    (self : in out Live_Popup; allocated_rect : Guiyom.Rect)
  is
    pragma Unreferenced (allocated_rect);
  begin
    self.arrange_count := self.arrange_count + 1;
    if self.fail_arrange then
      raise Program_Error with "live popup arrange failure";
    end if;
    if self.reenter_arrange then reenter_popup (self); end if;
    if self.invalidate_during_arrange then
      self.invalidate_during_arrange := False;
      self.invalidate_layout;
    end if;
  end on_arrange;

  use type Guiyom.Widget.Button.Button_Access;

  procedure test_generic_overlay_id_exhaustion_rejects_before_adoption
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    candidate : Guiyom.Widget.Button.Button_Access := null;
    candidate_widget : Guiyom.Widget.Widget_Access := null;
    rejected : Boolean := False;
    session_initialized : Boolean := False;

    procedure cleanup is
    begin
      if candidate /= null then
        Guiyom.Widget.Button.destroy (candidate);
        candidate_widget := null;
      end if;

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;

      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others =>
        null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Generic Overlay Id Exhaustion");

    candidate := Guiyom.Widget.Button.create ("Candidate");
    candidate_widget := Guiyom.Widget.Widget_Access(candidate);

    Guiyom.Widget.Window.Tester.set_next_overlay_id_for_test
      (window, Guiyom.Widget.Window.Presentation.Overlay_Id'Last);

    begin
      declare
        ignored : constant Guiyom.Widget.Window.Presentation.Overlay_Id :=
          Guiyom.Widget.Window.Presentation.add_overlay (window, candidate_widget, 10, 10);
        pragma unreferenced (ignored);
      begin
        -- A successful add transfers child ownership to the Window. Preserve
        -- that ownership on an unexpected test failure instead of double-freeing.
        candidate        := null;
        candidate_widget := null;
      end;
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0,
       "overlay id exhaustion must reject before publishing an overlay.");

    Clair.Test.Assertions.assert_true
      (reporter,
       candidate_widget /= null and then
       candidate_widget.get_parent = null and then
       Guiyom.Widget.Tester.active_reference_count_for_test
         (candidate.all) = 0,
       "overlay id exhaustion must not adopt or retain the candidate Widget.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_generic_overlay_id_exhaustion_rejects_before_adoption;

  procedure test_popup_position_clamps_to_window
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    candidate        : Guiyom.Widget.Button.Button_Access := null;
    candidate_widget : Guiyom.Widget.Widget_Access := null;
    candidate_held   : Boolean := False;
    window_owns      : Boolean := False;
    session_initialized : Boolean := False;

    procedure clear_candidate is
    begin
      if window_owns and then not window.is_null then
        Guiyom.Widget.Window.Presentation.hide_popup (window);
        window_owns := False;
      end if;

      if candidate_held and then candidate_widget /= null then
        candidate_held := False;
        Guiyom.Widget.release_live (candidate_widget);
      end if;

      if candidate /= null then
        Guiyom.Widget.Button.destroy (candidate);
      end if;
      candidate_widget := null;
    end clear_candidate;

    procedure create_candidate (label : String) is
    begin
      candidate := Guiyom.Widget.Button.create (label);
      candidate.set_visible (True);
      candidate_widget := Guiyom.Widget.Widget_Access(candidate);
      candidate_held := Guiyom.Widget.retain_live (candidate_widget);
      if not candidate_held then
        raise Program_Error with "popup clamp candidate retain failed";
      end if;
    end create_candidate;

    procedure publish
      (x : Guiyom.Coord;
       y : Guiyom.Coord) is
    begin
      Guiyom.Widget.Window.Presentation.show_popup
        (window,
         popup => candidate_widget,
         x     => x,
         y     => y,
         owner => null);
      window_owns := True;
      candidate := null;
    end publish;

    procedure cleanup is
    begin
      clear_candidate;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others =>
        null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Popup bounds");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 240));

    create_candidate ("Negative edge");
    publish (-50, -40);
    declare
      geometry : constant Guiyom.Rect := candidate_widget.get_geometry;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         geometry.x = 0 and then geometry.y = 0 and then
         geometry.width <= 320 and then geometry.height <= 240,
         "Popup placement must clamp negative requested coordinates to the Window origin.");
    end;
    clear_candidate;

    create_candidate ("Positive edge");
    publish (315, 235);
    declare
      geometry : constant Guiyom.Rect := candidate_widget.get_geometry;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         geometry.x >= 0 and then geometry.y >= 0 and then
         geometry.x + geometry.width <= 320 and then
         geometry.y + geometry.height <= 240,
         "Popup placement must clamp its complete rectangle inside Window bounds.");
    end;
    clear_candidate;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_popup_position_clamps_to_window;

  procedure test_live_popup_layout
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    layout : Owner_Layout_Access := null;
    popup : Live_Popup_Access := null;
    popup_widget : Guiyom.Widget.Widget_Access := null;
    popup_held, window_owns, initialized : Boolean := False;
    original_id : Guiyom.Widget.Window.Presentation.Overlay_Id;
    original_state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;

    procedure check_geometry (expected : Guiyom.Rect; message : String) is
    begin
      Clair.Test.Assertions.assert_true
        (reporter, popup_widget.get_geometry = expected
         and then Guiyom.Widget.Window.Tester.popup_geometry_for_test (window) = expected,
         message);
    end check_geometry;

    procedure resolve (width : Guiyom.Extent; height : Guiyom.Extent) is
    begin
      popup_widget.invalidate_layout;
      Guiyom.Widget.Window.Tester.resolve_pending_layout_for_test
        (window, (width, height));
    end resolve;

    procedure cleanup is
    begin
      if window_owns then
        Guiyom.Widget.Window.Presentation.hide_popup (window);
        window_owns := False;
      end if;
      if popup_held then
        popup_held := False;
        Guiyom.Widget.release_live (popup_widget);
        popup_widget := null;
        popup := null;
      elsif popup_widget /= null then
        Guiyom.Widget.destroy (popup_widget);
        popup := null;
      end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (320, 240), title => "Live popup layout");
    layout := new Owner_Layout;
    layout.set_visible (True);
    layout.owner := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Button.create ("Owner"));
    layout.owner.set_visible (True);
    layout.add_child (layout.owner);
    window.add_child (Guiyom.Widget.Widget_Access(layout));
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 320, 240));

    layout.owner_rect := (20, 180, 40, 25);
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 320, 240));
    popup := new Live_Popup;
    popup.set_visible (True);
    popup_widget := Guiyom.Widget.Widget_Access(popup);
    popup_held := Guiyom.Widget.retain_live (popup_widget);
    Guiyom.Widget.Window.Presentation.show_popup
      (window, popup_widget, 20, 55, owner => layout.owner,
       follow_owner_layout => True);
    window_owns := True;
    original_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    original_state := Guiyom.Widget.Window.Presentation.get_popup_publication_state
      (window, layout.owner);
    check_geometry ((20, 126, 80, 54), "Initial popup fits above the current anchor even with stale requested coordinates.");

    popup.preferred := (130, 70);
    layout.owner_rect := (250, 180, 50, 30);
    resolve (320, 240);
    check_geometry
      ((190, 96, 130, 84), "Live popup fits above the owner without crossing its anchor.");

    resolve (100, 60);
    check_geometry
      ((0, 0, 100, 60), "Live popup uses incoming client extent before root commit.");

    resolve (500, 400);
    check_geometry
      ((250, 210, 130, 84), "Growing client restores unclamped below-owner anchor.");

    Guiyom.Widget.Window.Tester.capture_theme_for_test (window, theme, revision);
    theme.typography.default_font.size := 28;
    window.set_theme (theme);
    Guiyom.Widget.Window.Tester.resolve_pending_layout_for_test (window, (500, 400));
    check_geometry
      ((250, 210, 130, 98), "An open popup remeasures the hosting Window Theme.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = original_id
       and then
       Guiyom.Widget.Window.Presentation.get_popup_publication_state
         (window, layout.owner).revision = original_state.revision,
       "Live layout preserves popup identity and publication revision.");

    -- Side selection is based on the complete desired height before clipping.
    popup.preferred := (80, 26); -- Theme font 28 gives desired height 54.
    layout.owner_rect := (20, 26, 40, 20);
    resolve (160, 100);
    check_geometry ((20, 46, 80, 54), "An exact below fit keeps the below side.");
    layout.owner_rect := (20, 54, 40, 20);
    resolve (160, 100);
    check_geometry ((20, 0, 80, 54), "An exact above fit chooses the above side.");
    popup.preferred := (80, 72); -- Desired height 100.
    layout.owner_rect := (20, 60, 40, 20);
    resolve (160, 100);
    check_geometry ((20, 0, 80, 60), "Neither fit uses and caps to the larger above room.");
    layout.owner_rect := (20, 20, 40, 20);
    resolve (160, 100);
    check_geometry ((20, 40, 80, 60), "Neither fit uses and caps to the larger below room.");
    layout.owner_rect := (20, 40, 40, 20);
    resolve (160, 100);
    check_geometry ((20, 60, 80, 40), "Equal insufficient rooms choose below.");
    layout.owner_rect := (140, 0, 120, 20);
    resolve (160, 100);
    check_geometry ((40, 20, 120, 80), "Owner width is a floor and leading placement clamps horizontally.");
    layout.owner_rect := (20, 0, 200, 20);
    resolve (160, 100);
    check_geometry ((0, 20, 160, 80), "Client width caps an oversized owner floor.");
    layout.owner_rect := (20, -10, 40, 120);
    resolve (160, 100);
    check_geometry ((20, 100, 80, 0), "An anchor spanning the client leaves no interactive height.");
    layout.owner_rect := (20, 10, 40, 20);
    resolve (0, 100);
    check_geometry ((0, 30, 0, 70), "Zero client width leaves no interactive width.");
    resolve (160, 0);
    check_geometry ((20, 0, 80, 0), "Zero client height leaves no interactive height.");
    layout.owner_rect := (20, Guiyom.Coord'Last - 10, 40, 20);
    resolve (160, 100);
    check_geometry ((20, 0, 80, 100), "Off-client anchor endpoints are clipped before addition can overflow.");
    layout.owner_rect :=
      (20, Guiyom.Coord'First, 40, Guiyom.Coord'Last);
    resolve (160, 100);
    check_geometry
      ((20, 0, 80, 100),
       "The minimum signed anchor endpoint clips without negation overflow.");
    popup.preferred := (130, 70);
    layout.owner_rect := (250, 180, 50, 30);
    resolve (500, 400);

    popup.invalidate_during_arrange := True;
    resolve (500, 400);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Widget.Window.Tester.is_layout_pending (window),
       "A newer layout invalidation during popup arrangement remains pending.");
    Guiyom.Widget.Window.Tester.resolve_pending_layout_for_test (window, (500, 400));
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Widget.Window.Tester.is_layout_pending (window),
       "A successful stable pass consumes the pending layout.");

    for failure_phase in 1 .. 2 loop
      declare
        old_geometry : constant Guiyom.Rect := popup_widget.get_geometry;
        old_root : constant Guiyom.Rect :=
          Guiyom.Widget.Window.Tester.geometry_for_test (window);
        failed : Boolean := False;
      begin
        popup.preferred := (160, 100);
        popup.fail_measure := failure_phase = 1;
        popup.fail_arrange := failure_phase = 2;
        begin
          resolve (450, 350);
        exception
          when error : Program_Error =>
            failed := Ada.Exceptions.exception_message (error) =
              (if failure_phase = 1 then "live popup measure failure"
               else "live popup arrange failure");
        end;
        Clair.Test.Assertions.assert_true
          (reporter, failed and then popup_widget.get_geometry = old_geometry
           and then Guiyom.Widget.Window.Tester.popup_geometry_for_test (window) = old_geometry
           and then Guiyom.Widget.Window.Tester.geometry_for_test (window) = old_root
           and then Guiyom.Widget.Window.Tester.is_layout_pending (window),
           "Popup failure preserves first cause, committed geometry and pending layout.");
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = original_id
           and then Guiyom.Widget.Window.Presentation.get_popup_publication_state
             (window, layout.owner).revision = original_state.revision,
           "Popup failure preserves publication ownership and revision.");
        popup.fail_measure := False;
        popup.fail_arrange := False;
        Guiyom.Widget.Window.Tester.resolve_pending_layout_for_test (window, (500, 400));
      end;
    end loop;

    popup.invalidate_during_measure := True;
    resolve (500, 400);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Widget.Window.Tester.is_layout_pending (window),
       "A newer layout invalidation during popup measurement remains pending.");
    Guiyom.Widget.Window.Tester.resolve_pending_layout_for_test (window, (500, 400));

    declare
      other : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.create
        (context => session'unchecked_access,
         initial_client_size => (200, 100), title => "Foreign popup owner");
      old_owner : constant Guiyom.Widget.Widget_Access := layout.owner;
      old_geometry : constant Guiyom.Rect := popup_widget.get_geometry;
      count : constant Natural := popup.measure_count;
    begin
      layout.owner := null;
      other.add_child (old_owner);
      resolve (500, 400);
      Clair.Test.Assertions.assert_true
        (reporter, popup.measure_count = count
         and then popup_widget.get_geometry = old_geometry
         and then Guiyom.Widget.Window.Presentation.get_popup_publication_state
           (window, old_owner).is_current_owner,
         "Cross-Window owner migration skips refresh and preserves old close authority.");
      Guiyom.Widget.Window.Presentation.hide_popup (window);
      window_owns := False;
      Guiyom.Widget.Window.destroy (other);
    exception
      when others =>
        if not other.is_null then Guiyom.Widget.Window.destroy (other); end if;
        raise;
    end;

    cleanup;
  exception
    when others => cleanup; raise;
  end test_live_popup_layout;

  procedure test_live_popup_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    owner, other_owner : Guiyom.Widget.Widget_Access := null;
    popup : Live_Popup_Access := null;
    popup_widget : Guiyom.Widget.Widget_Access := null;
    replacement : Live_Popup_Access;
    initialized, held : Boolean := False;
    old_id : Guiyom.Widget.Window.Presentation.Overlay_Id;

    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.Presentation.hide_popup (window); end if;
      if held then
        held := False;
        Guiyom.Widget.release_live (popup_widget);
        popup_widget := null;
        popup := null;
      end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (320, 240), title => "Live popup reentry");
    owner := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Owner"));
    other_owner := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Other"));
    window.add_child (owner);
    window.add_child (other_owner);
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 320, 240));

    for phase in 1 .. 2 loop
      for action in 1 .. 3 loop
        popup := new Live_Popup;
        popup.set_visible (True);
        popup.hook_window := window;
        popup_widget := Guiyom.Widget.Widget_Access(popup);
        held := Guiyom.Widget.retain_live (popup_widget);
        Guiyom.Widget.Window.Presentation.show_popup
          (window, popup_widget, 20, 30, owner => owner,
           follow_owner_layout => True);
        old_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
        replacement := null;
        if action /= 1 then
          replacement := new Live_Popup;
          replacement.set_visible (True);
          popup.replacement := Guiyom.Widget.Widget_Access(replacement);
          popup.replacement_owner := (if action = 2 then owner else other_owner);
        end if;
        popup.reenter_measure := phase = 1;
        popup.reenter_arrange := phase = 2;
        popup_widget.invalidate_layout;
        Guiyom.Widget.Window.Tester.resolve_pending_layout_for_test (window, (320, 240));

        Clair.Test.Assertions.assert_true
          (reporter, popup.measure_count = 2
           and then popup.arrange_count = (if phase = 1 then 1 else 2),
           "Removed/replaced publication stops old layout after the current virtual hook.");
        if action = 1 then
          Clair.Test.Assertions.assert_true
            (reporter, Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0,
             "Hook-time removal remains authoritative.");
        else
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) /= old_id
             and then Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1
             and then replacement.get_geometry = (7, 9, 80, 54)
             and then Guiyom.Widget.Window.Tester.popup_geometry_for_test (window) =
               (7, 9, 80, 54)
             and then replacement.measure_count = 1
             and then replacement.arrange_count = 1,
             "Hook-time same/different-owner replacement keeps its own geometry and publication.");
        end if;
        Guiyom.Widget.Window.Presentation.hide_popup (window);
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0
           and then Guiyom.Widget.Tester.active_reference_count_for_test (popup.all) = 1,
           "Reentrant cleanup drains traversal ownership and preserves only the test retain.");
        held := False;
        Guiyom.Widget.release_live (popup_widget);
        popup_widget := null;
        popup := null;
      end loop;
    end loop;
    cleanup;
  exception
    when others => cleanup; raise;
  end test_live_popup_reentry;

  procedure test_popup_layout_opt_out
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    owner : Guiyom.Widget.Widget_Access;
    popup, child, generic_overlay : Live_Popup_Access;
    generic_id : Guiyom.Widget.Window.Presentation.Overlay_Id;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (320, 240), title => "Popup layout opt out");
    owner := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Owner"));
    window.add_child (owner);
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 320, 240));
    popup := new Live_Popup;
    popup.set_visible (True);
    Guiyom.Widget.Window.Presentation.show_popup
      (window, Guiyom.Widget.Widget_Access(popup), 20, 30, owner => owner);
    declare
      candidate : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access'(new Live_Popup);
      original_id : constant Guiyom.Widget.Window.Presentation.Overlay_Id :=
        Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
      original_state : constant
        Guiyom.Widget.Window.Presentation.Popup_Publication_State :=
          Guiyom.Widget.Window.Presentation.get_popup_publication_state
            (window, owner);
      rejected : Boolean := False;
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_popup
          (window, candidate, 0, 0, follow_owner_layout => True);
        -- On unexpected success, the Window owns the candidate.
        candidate := null;
      exception
        when error : Program_Error =>
          rejected := Ada.Exceptions.exception_message (error) =
            "Guiyom.Widget.Window: live popup layout requires an owner";
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then candidate /= null
         and then candidate.get_parent = null
         and then Guiyom.Widget.Tester.active_reference_count_for_test
           (candidate.all) = 0,
         "Live popup null-owner rejection preserves caller ownership and retain count.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = original_id
         and then Guiyom.Widget.Window.Presentation.get_popup_publication_state
           (window, owner).revision = original_state.revision
         and then Guiyom.Widget.Window.Presentation.get_popup_publication_state
           (window, owner).is_current_owner,
         "Live popup admission failure preserves the existing popup authority.");
      rejected := False;
      begin
        Guiyom.Widget.Window.Presentation.show_popup
          (window, candidate, 0, 0, after_layout => popup_after_layout'access);
        candidate := null;
      exception
        when error : Program_Error =>
          rejected := Ada.Exceptions.exception_message (error) =
            "Guiyom.Widget.Window: popup after-layout callback requires an owner";
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then candidate /= null
         and then candidate.get_parent = null
         and then Guiyom.Widget.Tester.active_reference_count_for_test
           (candidate.all) = 0
         and then Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = original_id,
         "A callback without an owner rejects before candidate transfer or authority change.");
      Guiyom.Widget.destroy (candidate);
    exception
      when others =>
        if candidate /= null then Guiyom.Widget.destroy (candidate); end if;
        raise;
    end;

    child := new Live_Popup;
    child.set_visible (True);
    Guiyom.Widget.Window.Presentation.show_child_popup
      (window, Guiyom.Widget.Widget_Access(popup),
       Guiyom.Widget.Widget_Access(child), 110, 30);
    generic_overlay := new Live_Popup;
    generic_overlay.set_visible (True);
    generic_overlay.arrange ((0, 0, 40, 20));
    generic_id := Guiyom.Widget.Window.Presentation.add_overlay
      (window, Guiyom.Widget.Widget_Access(generic_overlay), 3, 4);
    popup.preferred := (180, 100);
    child.preferred := (180, 100);
    generic_overlay.preferred := (180, 100);
    owner.invalidate_layout;
    Guiyom.Widget.Window.Tester.resolve_pending_layout_for_test (window, (100, 60));
    Clair.Test.Assertions.assert_true
      (reporter, popup.get_geometry = (20, 30, 80, 54)
       and then child.get_geometry = (110, 30, 80, 54)
       and then popup.measure_count = 1 and then child.measure_count = 1,
       "Default root and child popup placement remain publication-time only.");
    Clair.Test.Assertions.assert_true
      (reporter, generic_overlay.get_geometry = (3, 4, 40, 20)
       and then generic_overlay.measure_count = 0,
       "Generic overlays do not adopt popup content sizing or owner anchoring.");
    Guiyom.Widget.Window.Presentation.remove_overlay (window, generic_id);
    cleanup;
  exception
    when others => cleanup; raise;
  end test_popup_layout_opt_out;

  procedure test_popup_after_layout_opportunity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    owner : Guiyom.Widget.Widget_Access := null;
    popup : Live_Popup_Access := null;
    popup_widget : Guiyom.Widget.Widget_Access := null;
    probe : aliased Callback_Probe;
    held, initialized : Boolean := False;
    popup_baseline, owner_baseline : Natural;
    failed : Boolean := False;

    procedure clear_popup is
    begin
      Guiyom.Widget.Window.Presentation.hide_popup (window);
      if held then
        held := False;
        Guiyom.Widget.release_live (popup_widget);
      end if;
      popup := null;
      popup_widget := null;
    end clear_popup;

    procedure publish
      (with_callback : Boolean := True; follow_layout : Boolean := True) is
    begin
      probe.follow_layout := follow_layout;
      popup := new Live_Popup;
      popup.completion_probe := probe'unchecked_access;
      popup.set_visible (True);
      popup_widget := Guiyom.Widget.Widget_Access(popup);
      held := Guiyom.Widget.retain_live (popup_widget);
      Guiyom.Widget.Window.Presentation.show_popup
        (window, popup_widget, 20, 30, owner => owner,
         follow_owner_layout => follow_layout,
         after_layout =>
           (if with_callback then popup_after_layout'access else null));
    end publish;

    procedure cleanup is
    begin
      if not window.is_null then
        clear_popup;
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (320, 240), title => "Popup layout completion");
    probe.window := window;
    owner := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Owner"));
    owner.set_visible (True);
    window.add_child (owner);
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 320, 240));
    publish;
    popup_baseline := Guiyom.Widget.Tester.active_reference_count_for_test (popup.all);
    owner_baseline := Guiyom.Widget.Tester.active_reference_count_for_test (owner.all);
    Clair.Test.Assertions.assert_true
      (reporter, probe.calls = 0
       and then Guiyom.Widget.Window.Tester.is_paint_pending (window),
       "Root popup publication schedules repaint without invoking its completion hook.");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 320, 240));
    Clair.Test.Assertions.assert_true
      (reporter, probe.calls = 0,
       "Direct root arrangement never delivers a popup's off-lock completion hook.");
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter, probe.calls = 1 and then probe.context_valid and then probe.outside_lock
       and then probe.authority_valid,
       "The first popup visual opportunity invokes its authoritative hook outside LCBS.");
    Clair.Test.Assertions.assert_true
      (reporter, probe.popup_references >= popup_baseline + 1
       and then probe.owner_references >= owner_baseline + 1
       and then Guiyom.Widget.Tester.active_reference_count_for_test (popup.all) =
         popup_baseline,
       "The visual callback owns and then releases an independent popup and owner hold.");
    owner_baseline := Guiyom.Widget.Tester.active_reference_count_for_test (owner.all);
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter, probe.calls = 2
       and then Guiyom.Widget.Tester.active_reference_count_for_test (owner.all) =
         owner_baseline,
       "One visual opportunity invokes the root hook once and returns its owner hold.");

    probe.fail_callback := True;
    begin
      Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    exception
      when error : Program_Error =>
        failed := Ada.Exceptions.exception_message (error) =
          "popup after-layout callback failure";
    end;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then probe.calls = 3
       and then Guiyom.Widget.Tester.active_reference_count_for_test (popup.all) =
         popup_baseline
       and then Guiyom.Widget.Tester.active_reference_count_for_test (owner.all) =
         owner_baseline,
       "A failing callback preserves its first error and releases both independent holds.");
    probe.fail_callback := False;

    clear_popup;
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter, probe.calls = 3, "A root closed before the visual opportunity receives no hook.");

    publish;
    declare
      replacement : constant Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access'(new Live_Popup);
    begin
      Guiyom.Widget.Window.Presentation.show_popup
        (window, replacement, 7, 9, owner => owner);
    end;
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter, probe.calls = 3,
       "A callback-free replacement cannot receive its retired predecessor's hook.");
    clear_popup;

    publish (follow_layout => False);
    probe.close_popup := True;
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter, probe.calls = 4 and then probe.authority_valid
       and then Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0
       and then Guiyom.Widget.Tester.active_reference_count_for_test (popup.all) = 1,
       "Callback-time popup closure keeps storage pinned until the captured holds settle.");
    clear_popup;
    publish;
    probe.close_popup := False;
    probe.retire_before_query := True;
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter, probe.calls = 5 and then probe.authority_valid
       and then Guiyom.Widget.Tester.active_reference_count_for_test (popup.all) = 1,
       "A captured callback receipt becomes stale after closure without losing its storage holds.");
    clear_popup;
    publish;
    probe.retire_before_query := False;
    probe.replace_popup := True;
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter, probe.calls = 6
       and then Guiyom.Widget.Window.Tester.popup_geometry_for_test (window) = (5, 6, 80, 54)
       and then Guiyom.Widget.Tester.active_reference_count_for_test (popup.all) = 1,
       "Callback replacement preserves the new root and settles the old captured holds once.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_popup_after_layout_opportunity;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Popup after-layout opportunity", test_popup_after_layout_opportunity'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live root popup layout", test_live_popup_layout'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live popup callback reentry", test_live_popup_reentry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Popup layout opt out", test_popup_layout_opt_out'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Generic overlay id exhaustion rejects before adoption",
       test_generic_overlay_id_exhaustion_rejects_before_adoption'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Popup placement clamps to Window bounds",
       test_popup_position_clamps_to_window'access);
  end run;

end Tests.Window_Overlay_Bounds;
