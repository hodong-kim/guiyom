-- ============================================================================
-- guiyom-widget-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Guiyom.Render_Commands;
with Guiyom.Boundary_Lifetime;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Focus;
with Guiyom.Theme;

with Guiyom.Protocol.Pointer_Capture.Tester;

package body Guiyom.Widget.Tester is


  use type Ada.Tags.Tag;
  use type Ada.Task_Identification.Task_Id;
  use type Guiyom.Boundary_Lifetime.State;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Widget.Scroll.Context_Access;
  type Natural_Access is access all Natural;
  type Boolean_Access is access all Boolean;
  type Widget_Slot_Access is access all Guiyom.Widget.Widget_Access;

  type Waiter_Replacement_Probe is new Guiyom.Widget.Object with record
    tested_parent : Widget_Access := null;
    replacement : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;
    ready : Boolean := False;
  end record;
  type Waiter_Replacement_Probe_Access is access all Waiter_Replacement_Probe;
  overriding function owned_resources_ready_for_finalize
    (self : in out Waiter_Replacement_Probe) return Boolean;

  type Probe_Widget is new Guiyom.Widget.Object with record
    finalize_counter : Natural_Access := null;
    reclaim_counter  : Natural_Access := null;
    reclaim_hook : Reclaim_Probe_Hook := null;
    focus_activated : Natural_Access := null;
    focus_deactivated : Natural_Access := null;
    focus_destroy_slot : Widget_Slot_Access := null;
    projection_activation : Guiyom.Text_Input.Activation_Epoch
                          := Guiyom.Text_Input.NO_ACTIVATION;
    next_projection_activation : Guiyom.Text_Input.Activation_Epoch := 1;
    fail_projection_retirement : Boolean := False;
    fail_boundary_publication  : Boolean := False;
  end record;

  overriding procedure invalidate_theme_cache_locked
    (self : in out Probe_Widget);

  type Probe_Widget_Access is access all Probe_Widget'class;

  type Teardown_Admission_Probe is new Guiyom.Widget.Object with record
    finalize_counter   : Natural_Access := null;
    teardown_saw_alive : Boolean_Access := null;
  end record;

  type Teardown_Admission_Probe_Access is
    access all Teardown_Admission_Probe'class;

  overriding procedure on_destroying (self : in out Teardown_Admission_Probe);

  type Retrying_Finalize_Probe is new Guiyom.Widget.Object with record
    pre_count        : Natural_Access := null;
    post_count       : Natural_Access := null;
    fail_pre_once    : Boolean := False;
    fail_post_once   : Boolean := False;
    reenter_pre_once : Boolean := False;
  end record;

  type Retrying_Finalize_Probe_Access is
    access all Retrying_Finalize_Probe'class;

  overriding procedure on_destroying (self : in out Retrying_Finalize_Probe);
  overriding procedure on_finalize_owned_resources
    (self : in out Retrying_Finalize_Probe);

  type Finalize_Rejecting_Reclaim_Probe is
    new Guiyom.Widget.Object with record
      finalize_counter : Natural_Access := null;
      reclaim_counter  : Natural_Access := null;
    end record;

  type Finalize_Rejecting_Reclaim_Probe_Access is
    access all Finalize_Rejecting_Reclaim_Probe'class;

  overriding function on_measure
    (self        : in out Finalize_Rejecting_Reclaim_Probe;
     constraints : Guiyom.Measure_Constraints)
     return Guiyom.Measure_Result;

  overriding procedure finalize_impl
    (self : in out Finalize_Rejecting_Reclaim_Probe);

  overriding procedure on_storage_reclaim_for_test
    (self : in out Finalize_Rejecting_Reclaim_Probe);

  type Theme_Capture_Trap is new Guiyom.Widget.Object with record
    capture_counter : Natural_Access := null;
  end record;

  overriding procedure capture_theme_locked
    (self       : in out Theme_Capture_Trap;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision);

  type Theme_Capture_Trap_Access is access all Theme_Capture_Trap'class;

  type Theme_Activity_Probe is new Guiyom.Widget.Object with record
    cache_invalidation_counter : Natural_Access := null;
    measure_counter            : Natural_Access := null;
    arrange_counter            : Natural_Access := null;
    draw_counter               : Natural_Access := null;
    observation_counter        : Natural_Access := null;
  end record;

  overriding procedure invalidate_theme_cache_locked
    (self : in out Theme_Activity_Probe);

  overriding function on_measure
    (self        : in out Theme_Activity_Probe;
     constraints : Guiyom.Measure_Constraints)
     return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Theme_Activity_Probe;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Theme_Activity_Probe;
     batch : in out Guiyom.Render_Commands.Batch);

  type Theme_Activity_Probe_Access is access all Theme_Activity_Probe'class;

  type Layout_Failure is
    (No_Layout_Failure, Program_Layout_Failure, Constraint_Layout_Failure);

  type Root_Endpoint_Probe is
    new Guiyom.Widget.Object and Guiyom.Widget.Root_Endpoint with record
      layout_invalidation_counter : Natural_Access := null;
      paint_invalidation_counter  : Natural_Access := null;
      scale_observation_counter   : Natural_Access := null;
      temporal_request_counter    : Natural_Access := null;
      temporal_admission          : Boolean := False;
      paint_timestamp_samples     : Time_Sample_Array_Access := null;
      paint_timestamp_count       : Natural_Access := null;
      scales                      : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
      theme                       : Guiyom.Theme.Definition :=
        Guiyom.Theme.default_definition;
      theme_revision              : Guiyom.Theme.Revision :=
        Guiyom.Theme.INITIAL_REVISION;
      focus                       : Guiyom.Widget.Focus.Context;
      fail_next_layout : Layout_Failure := No_Layout_Failure;
      fail_next_scale  : Boolean := False;
      detach_scroll_on_layout : Guiyom.Widget.Scroll.Context_Access := null;
      layout_callback : Root_Layout_Callback := null;
    end record;

  type Root_Endpoint_Probe_Access is access all Root_Endpoint_Probe;

  overriding procedure root_set_visible
    (self  : in out Root_Endpoint_Probe;
     state : Boolean);

  overriding procedure root_invalidate
    (self       : in out Root_Endpoint_Probe;
     dirty_area : Guiyom.Rect);

  overriding procedure root_invalidate_layout
    (self : in out Root_Endpoint_Probe);

  overriding function root_request_animation_frames
    (self     : in out Root_Endpoint_Probe;
     span     : Duration) return Boolean;

  overriding function root_request_temporal_deadline
    (self     : in out Root_Endpoint_Probe;
     deadline : Ada.Real_Time.Time) return Boolean;

  overriding function root_get_scales
    (self : in out Root_Endpoint_Probe) return Guiyom.Scale_Set;

  overriding procedure capture_theme_locked
    (self       : in out Root_Endpoint_Probe;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision);

  overriding procedure capture_scales_locked
    (self   : in out Root_Endpoint_Probe;
     scales : out Guiyom.Scale_Set);

  overriding procedure root_request_widget_focus
    (self           : in out Root_Endpoint_Probe;
     target         : Guiyom.Widget.Widget_Access;
     transition     : in out Guiyom.Widget.Focus_Transition;
     indicator_policy : Guiyom.Widget.Focus_Indicator_Policy :=
       Guiyom.Widget.Show_Indicator;
     only_if_current : Boolean := False);

  overriding procedure root_redirect_focus_if_within
    (self              : in out Root_Endpoint_Probe;
     subtree           : Guiyom.Widget.Widget_Access;
     fallback          : Guiyom.Widget.Widget_Access;
     transition        : in out Guiyom.Widget.Focus_Transition;
     exact_target_only : Boolean := False);

  overriding procedure root_deliver_focus_transition
    (self       : in out Root_Endpoint_Probe;
     transition : in out Guiyom.Widget.Focus_Transition);

  overriding procedure root_reconcile_text_input_focus
    (self : in out Root_Endpoint_Probe);

  overriding procedure on_finalize_owned_resources (self : in out Probe_Widget);

  overriding procedure on_storage_reclaim_for_test (self : in out Probe_Widget);

  type Reclaim_Failure_Probe is new Probe_Widget with record
    injected_before_free : Boolean := False;
  end record;
  type Reclaim_Failure_Probe_Access is
    access all Reclaim_Failure_Probe'class;
  overriding procedure on_storage_reclaim_for_test
    (self : in out Reclaim_Failure_Probe);

  overriding procedure capture_theme_locked
    (self       : in out Theme_Capture_Trap;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision) is
  begin
    if self.capture_counter /= null then
      self.capture_counter.all := self.capture_counter.all + 1;
    end if;

    definition := Guiyom.Theme.default_definition;
    revision   := Guiyom.Theme.INITIAL_REVISION;
  end capture_theme_locked;

  procedure increment (counter : Natural_Access) is
  begin
    if counter /= null then
      counter.all := counter.all + 1;
    end if;
  end increment;

  overriding function on_measure
    (self        : in out Finalize_Rejecting_Reclaim_Probe;
     constraints : Guiyom.Measure_Constraints)
     return Guiyom.Measure_Result
  is
    pragma unreferenced (self, constraints);
  begin
    return
      (minimum   => (width => 80, height => 32),
       preferred => (width => 80, height => 32));
  end on_measure;

  overriding procedure finalize_impl
    (self : in out Finalize_Rejecting_Reclaim_Probe) is
  begin
    increment (self.finalize_counter);
    Guiyom.Widget.finalize_impl (Guiyom.Widget.Object(self));
    raise Program_Error with
      "Guiyom.Widget.Tester: injected post-finalize failure";
  end finalize_impl;

  overriding procedure on_storage_reclaim_for_test
    (self : in out Finalize_Rejecting_Reclaim_Probe) is
  begin
    increment (self.reclaim_counter);
  end on_storage_reclaim_for_test;

  overriding procedure invalidate_theme_cache_locked
    (self : in out Probe_Widget) is
  begin
    if self.fail_boundary_publication then
      self.fail_boundary_publication := False;
      raise Program_Error with
        "Guiyom.Widget.Tester: injected boundary publication failure";
    end if;
  end invalidate_theme_cache_locked;

  overriding procedure invalidate_theme_cache_locked
    (self : in out Theme_Activity_Probe) is
  begin
    increment (self.cache_invalidation_counter);
  end invalidate_theme_cache_locked;

  overriding function on_measure
    (self        : in out Theme_Activity_Probe;
     constraints : Guiyom.Measure_Constraints)
     return Guiyom.Measure_Result
  is
    definition : Guiyom.Theme.Definition;
    pragma unreferenced (constraints);
  begin
    increment (self.measure_counter);
    increment (self.observation_counter);
    definition :=
      Guiyom.Widget.get_theme (Guiyom.Widget.Object'class(self));
    Guiyom.Theme.validate (definition);

    return
      (minimum   => (width => 0, height => 0),
       preferred => (width => 0, height => 0));
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Theme_Activity_Probe;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (allocated_rect);
  begin
    increment (self.arrange_counter);
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Theme_Activity_Probe;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    pragma unreferenced (batch);
  begin
    increment (self.draw_counter);
  end on_draw;

  overriding procedure root_set_visible
    (self  : in out Root_Endpoint_Probe;
     state : Boolean)
  is
    changed : Boolean := False;
  begin
    Guiyom.Widget.set_visible_locked
      (Guiyom.Widget.Object(self), state, changed);
  end root_set_visible;

  overriding procedure root_invalidate
    (self       : in out Root_Endpoint_Probe;
     dirty_area : Guiyom.Rect)
  is
    pragma unreferenced (dirty_area);
  begin
    increment (self.paint_invalidation_counter);

    if self.paint_timestamp_samples /= null and then
       self.paint_timestamp_count /= null
    then
      if self.paint_timestamp_count.all =
           self.paint_timestamp_samples.all'length
      then
        raise Program_Error with
          "Guiyom.Widget.Tester: paint timestamp capacity exceeded";
      end if;

      self.paint_timestamp_count.all := self.paint_timestamp_count.all + 1;
      self.paint_timestamp_samples.all
        (self.paint_timestamp_samples.all'first +
           self.paint_timestamp_count.all - 1) := Ada.Real_Time.Clock;
    end if;
  end root_invalidate;

  overriding procedure root_invalidate_layout
    (self : in out Root_Endpoint_Probe) is
  begin
    increment (self.layout_invalidation_counter);
    declare
      failure : constant Layout_Failure := self.fail_next_layout;
    begin
      self.fail_next_layout := No_Layout_Failure;
      case failure is
        when No_Layout_Failure => null;
        when Program_Layout_Failure =>
          raise Program_Error with
            "Guiyom.Widget.Tester: injected root layout invalidation failure";
        when Constraint_Layout_Failure =>
          raise Constraint_Error with
            "Guiyom.Widget.Tester: injected root layout constraint failure";
      end case;
    end;
    if self.detach_scroll_on_layout /= null then
      declare
        context : constant Guiyom.Widget.Scroll.Context_Access :=
          self.detach_scroll_on_layout;
      begin
        self.detach_scroll_on_layout := null;
        context.detach
          (Guiyom.Widget.Widget_Access'(self'unchecked_access));
      end;
    end if;
    if self.layout_callback /= null then
      self.layout_callback.all;
    end if;
  end root_invalidate_layout;

  overriding function root_request_animation_frames
    (self     : in out Root_Endpoint_Probe;
     span     : Duration) return Boolean
  is
    pragma unreferenced (self, span);
  begin
    return False;
  end root_request_animation_frames;

  overriding function root_request_temporal_deadline
    (self     : in out Root_Endpoint_Probe;
     deadline : Ada.Real_Time.Time) return Boolean
  is
    pragma unreferenced (deadline);
  begin
    increment (self.temporal_request_counter);
    return self.temporal_admission;
  end root_request_temporal_deadline;

  overriding function root_get_scales
    (self : in out Root_Endpoint_Probe) return Guiyom.Scale_Set is
  begin
    increment (self.scale_observation_counter);
    if self.fail_next_scale then
      self.fail_next_scale := False;
      raise Program_Error with
        "Guiyom.Widget.Tester: injected root scale observation failure";
    end if;
    return self.scales;
  end root_get_scales;

  overriding procedure capture_theme_locked
    (self       : in out Root_Endpoint_Probe;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision) is
  begin
    definition := self.theme;
    revision   := self.theme_revision;
  end capture_theme_locked;

  overriding procedure capture_scales_locked
    (self   : in out Root_Endpoint_Probe;
     scales : out Guiyom.Scale_Set) is
  begin
    scales := self.scales;
  end capture_scales_locked;

  overriding procedure root_request_widget_focus
    (self           : in out Root_Endpoint_Probe;
     target         : Guiyom.Widget.Widget_Access;
     transition     : in out Guiyom.Widget.Focus_Transition;
     indicator_policy : Guiyom.Widget.Focus_Indicator_Policy :=
       Guiyom.Widget.Show_Indicator;
     only_if_current : Boolean := False) is
  begin
    if only_if_current then
      if target = null or else not self.focus.current_is_within_locked
        (target, Guiyom.Widget.Widget_Access'(self'unchecked_access),
         exact_target_only => True)
      then
        return;
      end if;
      if not target.is_focused or else not target.enabled or else
         not target.is_focusable
      then
        return;
      end if;
    end if;
    self.focus.prepare
      (target, transition, indicator_policy => indicator_policy,
       expected_boundary => Guiyom.Widget.Widget_Access'(
         self'unchecked_access));
  end root_request_widget_focus;

  overriding procedure root_redirect_focus_if_within
    (self              : in out Root_Endpoint_Probe;
     subtree           : Guiyom.Widget.Widget_Access;
     fallback          : Guiyom.Widget.Widget_Access;
     transition        : in out Guiyom.Widget.Focus_Transition;
     exact_target_only : Boolean := False)
  is
    root : constant Guiyom.Widget.Widget_Access := self'unchecked_access;
  begin
    if self.focus.current_is_within_locked
      (subtree, root, exact_target_only)
    then
      self.focus.prepare (fallback, transition, expected_boundary => root);
      if self.focus.current_is_within_locked
        (subtree, root, exact_target_only)
      then
        raise Program_Error with "focus probe fallback admission rejected";
      end if;
    end if;
  end root_redirect_focus_if_within;

  overriding procedure root_deliver_focus_transition
    (self       : in out Root_Endpoint_Probe;
     transition : in out Guiyom.Widget.Focus_Transition) is
  begin
    self.focus.deliver (transition);
  end root_deliver_focus_transition;

  overriding procedure root_reconcile_text_input_focus
    (self : in out Root_Endpoint_Probe) is
    pragma Unreferenced (self);
  begin
    null;
  end root_reconcile_text_input_focus;

  procedure request_focus_via_root_for_test
    (self   : not null Guiyom.Widget.Widget_Access;
     target : Guiyom.Widget.Widget_Access)
  is
    token : Guiyom.Widget.Lock_Token;
    transition : Guiyom.Widget.Focus_Transition;
  begin
    self.acquire (token);
    begin
      Guiyom.Widget.request_widget_focus_locked (self.all, target, transition);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.complete_focus_transition (transition);
  exception
    when others =>
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      raise;
  end request_focus_via_root_for_test;

  procedure prepare_root_probe_focus_for_test
    (self       : not null Guiyom.Widget.Widget_Access;
     target     : Guiyom.Widget.Widget_Access;
     transition : in out Guiyom.Widget.Focus_Transition)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    if self.all not in Root_Endpoint_Probe'class then
      raise Constraint_Error with
        "root focus probe requires Root_Endpoint_Probe";
    end if;
    self.acquire (token);
    begin
      root_request_widget_focus
        (Root_Endpoint_Probe(self.all), target, transition);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end prepare_root_probe_focus_for_test;

  procedure request_root_probe_focus_for_test
    (self           : not null Guiyom.Widget.Widget_Access;
     target         : Guiyom.Widget.Widget_Access;
     show_indicator : Boolean := True)
  is
    token : Guiyom.Widget.Lock_Token;
    transition : Guiyom.Widget.Focus_Transition;
  begin
    if not (self.all in Root_Endpoint_Probe'class) then
      raise Constraint_Error with
        "root focus probe requires Root_Endpoint_Probe";
    end if;

    self.all.acquire (token);
    begin
      root_request_widget_focus
        (Root_Endpoint_Probe(self.all), target, transition,
         (if show_indicator then Guiyom.Widget.Show_Indicator
          else Guiyom.Widget.Hide_Indicator));
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.complete_focus_transition (transition);
  exception
    when others =>
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      raise;
  end request_root_probe_focus_for_test;

  procedure item_surface_for_test
    (width, height : Guiyom.Extent; metrics : Guiyom.Theme.Metrics;
     bounds : out Guiyom.Rect; radius : out Guiyom.Extent)
  is
    value : constant Guiyom.Widget.Item_Surface_Geometry :=
      Guiyom.Widget.resolve_item_surface (width, height, metrics);
  begin
    bounds := value.bounds;
    radius := value.radius;
  end item_surface_for_test;

  function expand_focus_rectangle_for_test
    (target : Guiyom.Rect;
     offset : Guiyom.Extent) return Guiyom.Rect is
  begin
    return Guiyom.Widget.expand_focus_rectangle (target, offset);
  end expand_focus_rectangle_for_test;

  function focus_revision_for_test (self : in out Guiyom.Widget.Object'class)
  return Interfaces.Unsigned_64
  is
    token : Guiyom.Widget.Lock_Token;
    result : Interfaces.Unsigned_64;
  begin
    self.acquire (token);
    result := self.focus_revision;
    Guiyom.Widget.release (token);
    return result;
  end focus_revision_for_test;

  procedure set_focus_revision_for_test
    (self  : in out Guiyom.Widget.Object'class;
     value : Interfaces.Unsigned_64)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    self.focus_revision := value;
    Guiyom.Widget.release (token);
  end set_focus_revision_for_test;

  procedure set_focus_visible_for_test
    (self  : in out Guiyom.Widget.Object'class;
     state : Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.focus_visible := state;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_focus_visible_for_test;

  function create_root_endpoint_probe
    (layout_invalidation_counter : access Natural := null;
     paint_invalidation_counter  : access Natural := null;
     scale_observation_counter   : access Natural := null;
     temporal_request_counter    : access Natural := null;
     temporal_admission          : Boolean := False;
     paint_timestamp_samples     : Time_Sample_Array_Access := null;
     paint_timestamp_count       : access Natural := null;
     scales                      : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
     theme                       : Guiyom.Theme.Definition :=
       Guiyom.Theme.default_definition;
     layout_callback : Root_Layout_Callback := null)
     return Guiyom.Widget.Widget_Access
  is
    self : constant Root_Endpoint_Probe_Access := new Root_Endpoint_Probe;
  begin
    if layout_invalidation_counter /= null then
      self.layout_invalidation_counter :=
        layout_invalidation_counter.all'unchecked_access;
    end if;
    if paint_invalidation_counter /= null then
      self.paint_invalidation_counter :=
        paint_invalidation_counter.all'unchecked_access;
    end if;
    if scale_observation_counter /= null then
      self.scale_observation_counter :=
        scale_observation_counter.all'unchecked_access;
    end if;
    if temporal_request_counter /= null then
      self.temporal_request_counter :=
        temporal_request_counter.all'unchecked_access;
    end if;
    self.layout_callback := layout_callback;
    self.temporal_admission := temporal_admission;
    self.paint_timestamp_samples := paint_timestamp_samples;
    if paint_timestamp_count /= null then
      self.paint_timestamp_count :=
        paint_timestamp_count.all'unchecked_access;
    end if;
    Guiyom.validate (scales.display_scale);
    Guiyom.validate (scales.text_scale_factor);
    Guiyom.validate (scales.font_scale);
    Guiyom.Theme.validate (theme);
    self.scales := scales;
    self.theme  := theme;
    return Guiyom.Widget.Widget_Access(self);
  end create_root_endpoint_probe;

  procedure dispatch_captured_pointer_repeat_tick_for_test
    (self : not null Guiyom.Widget.Widget_Access) is
  begin
    self.dispatch_captured_pointer_repeat_tick;
  end dispatch_captured_pointer_repeat_tick_for_test;

  function root_probe
    (self : Guiyom.Widget.Widget_Access) return Root_Endpoint_Probe_Access is
  begin
    if self = null or else self.all not in Root_Endpoint_Probe'class then
      raise Program_Error with
        "Guiyom.Widget.Tester: widget is not a root endpoint probe";
    end if;
    return Root_Endpoint_Probe_Access(self);
  end root_probe;

  procedure fail_next_root_layout_invalidation_for_test
    (self : Guiyom.Widget.Widget_Access;
     constraint_failure : Boolean := False) is
  begin
    root_probe (self).fail_next_layout :=
      (if constraint_failure then Constraint_Layout_Failure
       else Program_Layout_Failure);
  end fail_next_root_layout_invalidation_for_test;

  procedure fail_next_root_scale_observation_for_test
    (self : Guiyom.Widget.Widget_Access) is
  begin
    root_probe (self).fail_next_scale := True;
  end fail_next_root_scale_observation_for_test;

  procedure set_root_scales_for_test
    (self   : Guiyom.Widget.Widget_Access;
     scales : Guiyom.Scale_Set)
  is
    root : constant Root_Endpoint_Probe_Access := root_probe (self);
  begin
    Guiyom.validate (scales.display_scale);
    Guiyom.validate (scales.text_scale_factor);
    Guiyom.validate (scales.font_scale);
    root.scales := scales;
  end set_root_scales_for_test;

  procedure set_root_theme_for_test
    (self  : Guiyom.Widget.Widget_Access;
     theme : Guiyom.Theme.Definition)
  is
    root         : constant Root_Endpoint_Probe_Access := root_probe (self);
    token        : Guiyom.Widget.Lock_Token;
    new_revision : Guiyom.Theme.Revision;
  begin
    Guiyom.Theme.validate (theme);

    root.all.acquire (token);
    begin
      new_revision := Guiyom.Theme.next_revision (root.theme_revision);
      root.theme          := theme;
      root.theme_revision := new_revision;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_root_theme_for_test;

  procedure detach_root_probe_from_scroll_on_layout_for_test
    (self    : Guiyom.Widget.Widget_Access;
     context : not null Guiyom.Widget.Scroll.Context_Access) is
  begin
    root_probe (self).detach_scroll_on_layout := context;
  end detach_root_probe_from_scroll_on_layout_for_test;

  procedure set_captured_widget_for_test
    (self  : in out Guiyom.Widget.Object'class;
     child : Guiyom.Widget.Widget_Access)
  is
    token     : Guiyom.Widget.Lock_Token;
    old_child : Guiyom.Widget.Widget_Access := null;
    retained  : Boolean := False;
    package Capture renames Guiyom.Protocol.Pointer_Capture;
    use type Capture.Outcome;
    child_claim, owner_claim, displaced : Capture.Claim;
    result : Capture.Outcome;
    child_token : Guiyom.Widget.Lock_Token;

    procedure ensure_claim (target : in out Guiyom.Widget.Object'class;
                            claim : out Capture.Claim) is
    begin
      if not Capture.initialized_locked (target.pointer_authority) then
        Capture.initialize_locked (target.pointer_authority, target'address);
      end if;
      claim := Capture.current_claim_locked (target.pointer_authority);
      if not Capture.held_locked (target.pointer_authority, claim) then
        Capture.begin_press_locked
          (target.pointer_authority, Guiyom.Events.Left, claim, displaced, result);
        if result /= Capture.Accepted then
          raise Program_Error with "Widget capture fixture exhausted authority";
        end if;
      end if;
    end ensure_claim;
  begin
    if child /= null then
      retained := Guiyom.Widget.retain_live (child);

      if not retained then
        raise Program_Error with
          "Guiyom.Widget.Tester: captured widget is not live";
      end if;
    end if;

    if child /= null then
      child.acquire (child_token);
      begin
        ensure_claim (child.all, child_claim);
      exception
        when others =>
          Guiyom.Widget.release (child_token);
          Guiyom.Widget.release_live (child);
          raise;
      end;
      Guiyom.Widget.release (child_token);
    end if;
    self.acquire (token);
    begin
      if child /= null then
        ensure_claim (self, owner_claim);
      end if;
      old_child            := self.captured_widget;
      self.captured_widget := child;
      self.captured_pointer_claim :=
        (if child = null then Capture.NO_CLAIM else child_claim);
      self.captured_owner_claim :=
        (if child = null then Capture.NO_CLAIM else owner_claim);
    exception
      when others =>
        Guiyom.Widget.release (token);

        if retained then
          Guiyom.Widget.release_live (child);
        end if;

        raise;
    end;
    Guiyom.Widget.release (token);

    if old_child /= null then
      Guiyom.Widget.release_live (old_child);
    end if;
  end set_captured_widget_for_test;

  function has_captured_widget_for_test
    (self : in out Guiyom.Widget.Object'class) return Boolean
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Boolean;
  begin
    self.acquire (token);
    begin
      result := self.captured_widget /= null;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return result;
  end has_captured_widget_for_test;

  procedure measure_retained_for_test
    (self        : in out Guiyom.Widget.Object'class;
     constraints : Guiyom.Measure_Constraints) is
  begin
    Guiyom.Widget.measure_retained (self, constraints);
  end measure_retained_for_test;

  overriding function owned_resources_ready_for_finalize
    (self : in out Waiter_Replacement_Probe) return Boolean
  is
    token : Lock_Token;
    ready : Boolean;
  begin
    self.acquire (token);
    ready := self.ready;
    if not ready then self.destroy_registered_waiter := self.destroy_waiter; end if;
    release (token);
    if not ready then
      -- Deterministically model the next Window claim replacing parent input
      -- after the child registered the earlier immutable claim.
      self.tested_parent.acquire (token);
      self.tested_parent.destroy_waiter := self.replacement;
      release (token);
    end if;
    return ready;
  end owned_resources_ready_for_finalize;

  function create_waiter_replacement_probe
    (parent : Guiyom.Widget.Widget_Access;
     replacement : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter) return Guiyom.Widget.Widget_Access
  is
    probe : constant Waiter_Replacement_Probe_Access := new Waiter_Replacement_Probe;
  begin
    probe.tested_parent := parent;
    probe.replacement := replacement;
    return Widget_Access(probe);
  end create_waiter_replacement_probe;
  procedure complete_waiter_probe_for_test (self : in out Guiyom.Widget.Object'Class) is
    token : Lock_Token;
  begin
    self.acquire (token);
    Waiter_Replacement_Probe(self).ready := True;
    release (token);
  end complete_waiter_probe_for_test;
  procedure set_destroy_waiter_for_test
    (self : in out Guiyom.Widget.Object'Class; waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter) is
    token : Lock_Token;
  begin
    self.acquire (token);
    self.destroy_waiter := waiter;
    release (token);
  end set_destroy_waiter_for_test;
  function registered_destroy_waiter_for_test
    (self : in out Guiyom.Widget.Object'Class) return Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter
  is
    token : Lock_Token;
    waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;
  begin
    self.acquire (token);
    waiter := self.destroy_registered_waiter;
    release (token);
    return waiter;
  end registered_destroy_waiter_for_test;

  function claim_finalizer_for_test (self : in out Guiyom.Widget.Object'Class) return Boolean is
  begin
    return claim_finalizer (Object(self));
  end claim_finalizer_for_test;
  procedure release_finalizer_for_test (self : in out Guiyom.Widget.Object'Class) is
  begin
    release_finalizer (Object(self));
  end release_finalizer_for_test;

  procedure begin_finalization_for_test
    (self : in out Guiyom.Widget.Object'class)
  is
    token          : Guiyom.Widget.Lock_Token;
    should_destroy : Boolean := False;
  begin
    self.acquire (token);
    begin
      Guiyom.Protocol.Widget_Lifecycle.begin_destroy_locked
        (lifecycle      => self.lifecycle_state,
         should_destroy => should_destroy);
      if not should_destroy then
        raise Program_Error with
          "Guiyom.Widget.Tester: finalization admission is already closed";
      end if;
      self.destroy_phase := Destroy_Common_Pending;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end begin_finalization_for_test;

  function tooltip_text_for_test
    (self : in out Guiyom.Widget.Object'class) return String
  is
    snapshot : Guiyom.Widget.Tooltip_Text_Snapshot;
  begin
    Guiyom.Widget.capture_tooltip_text (self, snapshot);
    if snapshot.length = 0 then
      return "";
    end if;
    return snapshot.bytes (1 .. snapshot.length);
  end tooltip_text_for_test;

  function has_tooltip_storage_for_test
    (self : in out Guiyom.Widget.Object'class) return Boolean
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Boolean;
  begin
    self.acquire (token);
    begin
      result := self.tooltip_text /= null;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end has_tooltip_storage_for_test;

  function tooltip_storage_address_for_test
    (self : in out Guiyom.Widget.Object'class) return System.Address
  is
    token  : Guiyom.Widget.Lock_Token;
    result : System.Address := System.NULL_ADDRESS;
  begin
    self.acquire (token);
    begin
      if self.tooltip_text /= null then
        result := self.tooltip_text.all'address;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end tooltip_storage_address_for_test;

  procedure set_tooltip_text_allocation_failure_for_test
    (self : in out Guiyom.Widget.Object'class;
     text : String) is
  begin
    Guiyom.Widget.set_tooltip_text_internal
      (self                      => self,
       text                      => text,
       inject_allocation_failure => True);
  end set_tooltip_text_allocation_failure_for_test;

  procedure set_pointer_epoch_while_idle_for_test
    (self : in out Guiyom.Widget.Object'class; value : Interfaces.Unsigned_64)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if not Guiyom.Protocol.Pointer_Capture.initialized_locked (self.pointer_authority) then
        Guiyom.Protocol.Pointer_Capture.initialize_locked (self.pointer_authority, self'address);
      end if;
      Guiyom.Protocol.Pointer_Capture.Tester.set_last_epoch_while_idle
        (self.pointer_authority, Guiyom.Protocol.Pointer_Capture.Epoch(value));
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end set_pointer_epoch_while_idle_for_test;

  function active_reference_count_for_test
    (self : in out Guiyom.Widget.Object'class) return Natural
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Natural;
  begin
    self.acquire (token);
    begin
      result := self.active_refs;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return result;
  end active_reference_count_for_test;

  function child_count_for_test (self : in out Guiyom.Widget.Object'class)
  return Natural
  is
    token  : Guiyom.Widget.Boundary_Lease;
    result : Natural;
  begin
    self.acquire (token);
    begin
      result := Natural(self.children.length);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end child_count_for_test;

  function retain_child_for_test
    (self  : in out Guiyom.Widget.Object'class;
     index : Positive) return Guiyom.Widget.Widget_Access
  is
    token    : Guiyom.Widget.Boundary_Lease;
    child    : Guiyom.Widget.Widget_Access := null;
    retained : Boolean := False;
  begin
    self.acquire (token);
    begin
      if not self.children.is_empty and then
         index in self.children.first_index .. self.children.last_index
      then
        child := self.children(index);
        if child /= null then
          retained := Guiyom.Widget.retain_live (child);
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not retained then
      return null;
    end if;
    return child;
  end retain_child_for_test;

  function has_child_for_test
    (self  : in out Guiyom.Widget.Object'class;
     child : Guiyom.Widget.Widget_Access) return Boolean
  is
    token  : Guiyom.Widget.Boundary_Lease;
    result : Boolean := False;
  begin
    self.acquire (token);

    begin
      if not self.children.is_empty then
        for item of self.children loop
          if item = child then
            result := True;
            exit;
          end if;
        end loop;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;

    Guiyom.Widget.release (token);
    return result;
  end has_child_for_test;

  procedure set_pending_listener_reclaim_for_test
    (self  : in out Guiyom.Widget.Object'class;
     state : Boolean)
  is
    token : Guiyom.Widget.Boundary_Lease;
  begin
    self.acquire (token);
    begin
      self.pending_listener_reclaim := state;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_pending_listener_reclaim_for_test;

  function projection_focus_callback
    (target              : Guiyom.Widget.Widget_Access;
     owner_boundary      : Guiyom.Widget.Widget_Access;
     action              : Guiyom.Widget.Text_Input_Focus_Action;
     expected_activation : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch
  is
    use type Guiyom.Text_Input.Activation_Epoch;
    self : constant Probe_Widget_Access := Probe_Widget_Access(target);
    slot : Widget_Slot_Access;
    pragma Unreferenced (owner_boundary);
  begin
    if action /= Guiyom.Widget.Retire_Provider_Focus then
      if self.projection_activation = Guiyom.Text_Input.NO_ACTIVATION then
        self.projection_activation      := self.next_projection_activation;
        self.next_projection_activation := self.next_projection_activation + 1;
        increment (self.focus_activated);
      end if;
      return self.projection_activation;
    end if;
    if expected_activation = Guiyom.Text_Input.NO_ACTIVATION or else
       expected_activation /= self.projection_activation
    then
      return Guiyom.Text_Input.NO_ACTIVATION;
    end if;
    increment (self.focus_deactivated);
    self.projection_activation := Guiyom.Text_Input.NO_ACTIVATION;
    slot                       := self.focus_destroy_slot;
    self.focus_destroy_slot    := null;
    if slot /= null and then slot.all /= null then
      Guiyom.Widget.destroy (slot.all);
    end if;
    if self.fail_projection_retirement then
      self.fail_projection_retirement := False;
      raise Program_Error with "injected post-provider-retirement failure";
    end if;
    return Guiyom.Text_Input.NO_ACTIVATION;
  end projection_focus_callback;

  function create_focus_projection_probe
    (finalize_counter     : access Natural;
     reclaim_counter      : access Natural;
     activated            : access Natural;
     deactivated          : access Natural;
     destroy_on_focus_out : access Guiyom.Widget.Widget_Access := null)
  return Guiyom.Widget.Widget_Access
  is
    self : constant Probe_Widget_Access := new Probe_Widget;
  begin
    self.finalize_counter  := finalize_counter.all'unchecked_access;
    self.reclaim_counter   := reclaim_counter.all'unchecked_access;
    self.focus_activated   := activated.all'unchecked_access;
    self.focus_deactivated := deactivated.all'unchecked_access;
    if destroy_on_focus_out /= null then
      self.focus_destroy_slot := destroy_on_focus_out.all'unchecked_access;
    end if;
    self.text_input_focus_handler := projection_focus_callback'access;
    self.set_focusable (True);
    return Guiyom.Widget.Widget_Access(self);
  end create_focus_projection_probe;

  procedure fail_next_projection_retirement_for_test
    (self : in out Guiyom.Widget.Object'class)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    Probe_Widget(self).fail_projection_retirement := True;
    Guiyom.Widget.release (token);
  end fail_next_projection_retirement_for_test;

  function projection_activation_for_test
    (self : in out Guiyom.Widget.Object'class)
  return Interfaces.Unsigned_64
  is
    token : Guiyom.Widget.Lock_Token;
    result : Interfaces.Unsigned_64;
  begin
    self.acquire (token);
    result := Interfaces.Unsigned_64(Probe_Widget(self).projection_activation);
    Guiyom.Widget.release (token);
    return result;
  end projection_activation_for_test;

  function reserve_text_focus_for_test
    (self           : not null Guiyom.Widget.Widget_Access;
     owner_boundary : Guiyom.Widget.Widget_Access)
  return Guiyom.Text_Input.Activation_Epoch is
  begin
    return self.text_input_focus_handler
      (self, owner_boundary, Guiyom.Widget.Reserve_Provider_Focus,
       Guiyom.Text_Input.NO_ACTIVATION);
  end reserve_text_focus_for_test;

  function activate_text_focus_for_test
    (self           : not null Guiyom.Widget.Widget_Access;
     owner_boundary : Guiyom.Widget.Widget_Access;
     activation     : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch is
  begin
    return self.text_input_focus_handler
      (self, owner_boundary, Guiyom.Widget.Activate_Provider_Focus, activation);
  end activate_text_focus_for_test;

  function invoke_text_focus_for_test
    (self                : not null Guiyom.Widget.Widget_Access;
     focused             : Boolean;
     expected_activation : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch
  is
    use type Guiyom.Text_Input.Activation_Epoch;
    activation : Guiyom.Text_Input.Activation_Epoch;
  begin
    if self.text_input_focus_handler = null then
      raise Program_Error with "text-focus fixture has no provider handler";
    end if;
    if focused then
      activation := self.text_input_focus_handler
        (self, self, Guiyom.Widget.Reserve_Provider_Focus,
         Guiyom.Text_Input.NO_ACTIVATION);
      if activation = Guiyom.Text_Input.NO_ACTIVATION then
        return activation;
      end if;
      return self.text_input_focus_handler
        (self, self, Guiyom.Widget.Activate_Provider_Focus, activation);
    end if;
    return self.text_input_focus_handler
      (self, null, Guiyom.Widget.Retire_Provider_Focus, expected_activation);
  end invoke_text_focus_for_test;

  procedure reconcile_text_focus_for_test
    (self : in out Guiyom.Widget.Object'class) is
  begin
    Guiyom.Widget.reconcile_text_input_focus (self);
  end reconcile_text_focus_for_test;

  function create_probe (finalize_counter : access Natural)
  return Guiyom.Widget.Widget_Access
  is
    self : constant Probe_Widget_Access := new Probe_Widget;
  begin
    self.finalize_counter := Natural_Access(finalize_counter);
    return Guiyom.Widget.Widget_Access(self);
  end create_probe;

  function create_teardown_admission_probe
    (finalize_counter   : access Natural;
     teardown_saw_alive : access Boolean)
     return Guiyom.Widget.Widget_Access
  is
    self : constant Teardown_Admission_Probe_Access :=
      new Teardown_Admission_Probe;
  begin
    self.finalize_counter   := finalize_counter.all'unchecked_access;
    self.teardown_saw_alive := teardown_saw_alive.all'unchecked_access;
    return Guiyom.Widget.Widget_Access(self);
  end create_teardown_admission_probe;

  function create_retrying_finalize_probe
    (pre_count        : access Natural;
     post_count       : access Natural;
     fail_pre_once    : Boolean;
     fail_post_once   : Boolean;
     reenter_pre_once : Boolean := False)
     return Guiyom.Widget.Widget_Access
  is
    self : constant Retrying_Finalize_Probe_Access :=
      new Retrying_Finalize_Probe;
  begin
    self.pre_count        := pre_count.all'unchecked_access;
    self.post_count       := post_count.all'unchecked_access;
    self.fail_pre_once    := fail_pre_once;
    self.fail_post_once   := fail_post_once;
    self.reenter_pre_once := reenter_pre_once;
    return Guiyom.Widget.Widget_Access(self);
  end create_retrying_finalize_probe;

  function create_reclaim_probe
    (finalize_counter : access Natural;
     reclaim_counter  : access Natural;
     reclaim_hook : Reclaim_Probe_Hook := null)
    return Guiyom.Widget.Widget_Access
  is
    self : constant Probe_Widget_Access := new Probe_Widget;
  begin
    -- Test-only lifetime contract: counters and any callback observations are
    -- owned by the enclosing fixture and outlive the probe's reclaim tail.
    self.finalize_counter := finalize_counter.all'unchecked_access;
    self.reclaim_counter  := reclaim_counter.all'unchecked_access;
    self.reclaim_hook := reclaim_hook;
    return Guiyom.Widget.Widget_Access(self);
  end create_reclaim_probe;

  function create_reclaim_failure_probe
    (finalize_counter : access Natural;
     reclaim_counter  : access Natural) return Guiyom.Widget.Widget_Access
  is
    self : constant Reclaim_Failure_Probe_Access := new Reclaim_Failure_Probe;
  begin
    self.finalize_counter := finalize_counter.all'unchecked_access;
    self.reclaim_counter := reclaim_counter.all'unchecked_access;
    return Guiyom.Widget.Widget_Access(self);
  end create_reclaim_failure_probe;

  function create_finalize_rejecting_reclaim_probe
    (finalize_counter : access Natural;
     reclaim_counter  : access Natural) return Guiyom.Widget.Widget_Access
  is
    self : constant Finalize_Rejecting_Reclaim_Probe_Access :=
      new Finalize_Rejecting_Reclaim_Probe;
  begin
    -- Test-only lifetime contract: both counters are owned by the enclosing
    -- scenario and outlive the probe through Window/Session teardown.
    -- Avoid an accessibility-level conversion from the anonymous access
    -- parameters to the heap-resident named access fields.
    self.finalize_counter := finalize_counter.all'unchecked_access;
    self.reclaim_counter  := reclaim_counter.all'unchecked_access;

    return Guiyom.Widget.Widget_Access(self);
  end create_finalize_rejecting_reclaim_probe;

  function create_theme_capture_trap (capture_counter : access Natural)
     return Guiyom.Widget.Widget_Access
  is
    self : constant Theme_Capture_Trap_Access := new Theme_Capture_Trap;
  begin
    self.capture_counter := Natural_Access(capture_counter);
    return Guiyom.Widget.Widget_Access(self);
  end create_theme_capture_trap;

  function create_theme_activity_probe
    (cache_invalidation_counter : access Natural;
     measure_counter            : access Natural;
     arrange_counter            : access Natural;
     draw_counter               : access Natural;
     observation_counter        : access Natural)
     return Guiyom.Widget.Widget_Access
  is
    self : constant Theme_Activity_Probe_Access :=
      new Theme_Activity_Probe;
  begin
    self.cache_invalidation_counter :=
      Natural_Access(cache_invalidation_counter);
    self.measure_counter     := Natural_Access(measure_counter);
    self.arrange_counter     := Natural_Access(arrange_counter);
    self.draw_counter        := Natural_Access(draw_counter);
    self.observation_counter := Natural_Access(observation_counter);
    return Guiyom.Widget.Widget_Access(self);
  end create_theme_activity_probe;

  procedure initialize_lock_boundary_for_test
    (self : in out Guiyom.Widget.Object'class) is
  begin
    Guiyom.Widget.initialize_lock_boundary (Guiyom.Widget.Object(self));
  end initialize_lock_boundary_for_test;

  procedure begin_boundary_acquire_for_test
    (self  : in out Guiyom.Widget.Object'class;
     lease : in out Guiyom.Widget.Boundary_Lease) is
  begin
    Guiyom.Widget.begin_boundary_acquire (self, lease);
  end begin_boundary_acquire_for_test;

  function layout_revision_for_test
    (self : in out Guiyom.Widget.Object'class) return Interfaces.Unsigned_64
  is
    token : Guiyom.Widget.Lock_Token;
    value : Interfaces.Unsigned_64;
  begin
    self.acquire (token);
    value := self.layout_input_revision;
    Guiyom.Widget.release (token);
    return value;
  end layout_revision_for_test;

  procedure set_layout_revision_for_test
    (self : in out Guiyom.Widget.Object'class; value : Interfaces.Unsigned_64)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    self.layout_input_revision := value;
    Guiyom.Widget.release (token);
  end set_layout_revision_for_test;

  function local_boundary_owned_by_current_task_for_test
    (self : Guiyom.Widget.Object'class) return Boolean is
  begin
    return self.lock_owner = Ada.Task_Identification.Current_Task;
  end local_boundary_owned_by_current_task_for_test;

  function boundary_owned_by_current_task_for_test
    (self : Guiyom.Widget.Object'class) return Boolean is
  begin
    -- Match the production effective-boundary rule, including a detached
    -- self-root. A null cached parent is not evidence that LCBS is unowned.
    if self.is_lock_boundary or else self.cached_lock_target = null then
      return self.lock_owner = Ada.Task_Identification.Current_Task;
    end if;
    return self.cached_lock_target.lock_owner =
      Ada.Task_Identification.Current_Task;
  end boundary_owned_by_current_task_for_test;

  function try_acquire_for_test (self : in out Guiyom.Widget.Object'class)
  return Boolean
  is
    lease    : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
  begin
    Guiyom.Widget.try_acquire (self, lease, acquired);
    if acquired then
      Guiyom.Widget.release (lease);
    end if;
    return acquired;
  end try_acquire_for_test;

  procedure try_complete_boundary_acquire_for_test
    (self        : in out Guiyom.Widget.Object'class;
     lease       : in out Guiyom.Widget.Boundary_Lease;
     committed   : out Boolean;
     fail_commit : Boolean := False) is
  begin
    Guiyom.Widget.try_complete_boundary_acquire
      (self, lease, committed, commit_allowed => not fail_commit);
  end try_complete_boundary_acquire_for_test;

  procedure abort_boundary_acquire_for_test
    (lease : in out Guiyom.Widget.Boundary_Lease) is
  begin
    Guiyom.Widget.abort_boundary_acquire (lease);
  end abort_boundary_acquire_for_test;

  function lease_state_for_test (lease : Guiyom.Widget.Boundary_Lease)
    return Guiyom.Protocol.Locking.Lease_State is
  begin
    return lease.state;
  end lease_state_for_test;

  function lease_is_empty_for_test (lease : Guiyom.Widget.Boundary_Lease)
    return Boolean is
  begin
    return lease.target = null and then
      lease.generation = Guiyom.Boundary_Lifetime.NULL_GENERATION;
  end lease_is_empty_for_test;

  function lease_target_for_test (lease : Guiyom.Widget.Boundary_Lease)
     return Guiyom.Widget.Widget_Access is
  begin
    return lease.target;
  end lease_target_for_test;

  procedure lifetime_snapshot
    (self             : in out Guiyom.Widget.Object'class;
     generation       : out Guiyom.Boundary_Lifetime.Generation;
     current_state    : out Guiyom.Boundary_Lifetime.State;
     publication_refs : out Natural;
     lease_pins       : out Natural;
     reclaim_holds    : out Natural) is
  begin
    Guiyom.Boundary_Lifetime.snapshot
      (control          => self.boundary_lifetime,
       target           => self'address,
       generation       => generation,
       current_state    => current_state,
       publication_refs => publication_refs,
       lease_pins       => lease_pins,
       reclaim_holds    => reclaim_holds);
  end lifetime_snapshot;

  procedure dispose_reclaim_failure_for_test
    (self : not null access Guiyom.Widget.Widget_Access)
  is
    procedure free_storage is new Ada.Unchecked_Deallocation
      (Object => Reclaim_Failure_Probe'class,
       Name   => Reclaim_Failure_Probe_Access);
    generation       : Guiyom.Boundary_Lifetime.Generation;
    current_state    : Guiyom.Boundary_Lifetime.State;
    publication_refs : Natural;
    lease_pins       : Natural;
    reclaim_holds    : Natural;
    owned            : Reclaim_Failure_Probe_Access;
  begin
    if self.all = null or else
       self.all.all'tag /= Reclaim_Failure_Probe'tag
    then
      raise Program_Error with "Tester: wrong failed-reclaim disposal type";
    end if;
    owned := Reclaim_Failure_Probe_Access (self.all);
    lifetime_snapshot
      (owned.all, generation, current_state, publication_refs,
       lease_pins, reclaim_holds);
    if not owned.injected_before_free or else
       current_state /= Guiyom.Boundary_Lifetime.Retired or else
       owned.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Destroyed or else
       publication_refs /= 0 or else lease_pins /= 0 or else
       reclaim_holds /= 0 or else owned.active_refs /= 0 or else
       owned.reclaim_queued or else
       owned.parent /= null or else not owned.children.is_empty or else
       owned.destroy_child_hold /= null or else
       owned.lock_count /= 0 or else
       owned.lock_owner /= Ada.Task_Identification.Null_Task_Id or else
       owned.text_layout_factory /= null or else
       owned.image_resource_factory /= null or else
       owned.captured_widget /= null or else
       owned.tooltip_text /= null or else owned.dispatch_depth /= 0
    then
      raise Program_Error with "Tester: failed-reclaim storage not disposable";
    end if;
    -- The concrete probe has no resources beyond its already-finalized base.
    -- This bypasses the deliberately throwing test hook, not production retry.
    self.all := null;
    free_storage (owned);
  end dispose_reclaim_failure_for_test;

  function boundary_lease_pin_count_for_test
    (self : in out Guiyom.Widget.Object'class) return Natural
  is
    generation       : Guiyom.Boundary_Lifetime.Generation;
    current_state    : Guiyom.Boundary_Lifetime.State;
    publication_refs : Natural;
    lease_pins       : Natural;
    reclaim_holds    : Natural;
  begin
    lifetime_snapshot
      (self,
       generation,
       current_state,
       publication_refs,
       lease_pins,
       reclaim_holds);
    return lease_pins;
  end boundary_lease_pin_count_for_test;

  function boundary_publication_count_for_test
    (self : in out Guiyom.Widget.Object'class) return Natural
  is
    generation       : Guiyom.Boundary_Lifetime.Generation;
    current_state    : Guiyom.Boundary_Lifetime.State;
    publication_refs : Natural;
    lease_pins       : Natural;
    reclaim_holds    : Natural;
  begin
    lifetime_snapshot
      (self,
       generation,
       current_state,
       publication_refs,
       lease_pins,
       reclaim_holds);
    return publication_refs;
  end boundary_publication_count_for_test;

  procedure exercise_boundary_address_reuse_for_test
    (first_generation  : out Interfaces.Unsigned_64;
     second_generation : out Interfaces.Unsigned_64;
     first_reclaimed   : out Boolean;
     second_reclaimed  : out Boolean)
  is
    target_anchor : aliased Natural := 0;
    target        : constant System.Address := target_anchor'address;

    procedure exercise_incarnation
      (generation : out Interfaces.Unsigned_64;
       reclaimed  : out Boolean)
    is
      control : Guiyom.Boundary_Lifetime.Control;
      token   : Guiyom.Boundary_Lifetime.Generation;
    begin
      Guiyom.Boundary_Lifetime.acquire_reclaim_hold
        (control, target, token);
      generation := Interfaces.Unsigned_64(token);
      Guiyom.Boundary_Lifetime.request_retire
        (control, target, token);
      Guiyom.Boundary_Lifetime.try_complete_reclaim
        (control, target, token, reclaimed);
    end exercise_incarnation;
  begin
    exercise_incarnation (first_generation, first_reclaimed);
    exercise_incarnation (second_generation, second_reclaimed);
  end exercise_boundary_address_reuse_for_test;

  procedure corrupt_cached_boundary_generation_for_test
    (self             : in out Guiyom.Widget.Object'class;
     saved_generation : out Interfaces.Unsigned_64) is
  begin
    self.boundary_publication_mutex.lock;
    begin
      saved_generation := Interfaces.Unsigned_64(self.cached_lock_generation);

      if self.cached_lock_generation =
         Guiyom.Boundary_Lifetime.Generation'last
      then
        self.cached_lock_generation := 1;
      else
        self.cached_lock_generation := self.cached_lock_generation + 1;
      end if;
    exception
      when others =>
        self.boundary_publication_mutex.unlock;
        raise;
    end;
    self.boundary_publication_mutex.unlock;
  end corrupt_cached_boundary_generation_for_test;

  procedure restore_cached_boundary_generation_for_test
    (self             : in out Guiyom.Widget.Object'class;
     saved_generation : Interfaces.Unsigned_64) is
  begin
    self.boundary_publication_mutex.lock;
    begin
      self.cached_lock_generation :=
        Guiyom.Boundary_Lifetime.Generation(saved_generation);
    exception
      when others =>
        self.boundary_publication_mutex.unlock;
        raise;
    end;
    self.boundary_publication_mutex.unlock;
  end restore_cached_boundary_generation_for_test;

  procedure set_gc_owner_address_for_test
    (self  : in out Guiyom.Widget.Object'class;
     owner : System.Address) is
  begin
    Guiyom.Widget.set_gc_owner (Guiyom.Widget.Object(self), owner);
  end set_gc_owner_address_for_test;

  function gc_owner_address_for_test
    (self : in out Guiyom.Widget.Object'class) return System.Address
  is
    token  : Guiyom.Widget.Lock_Token;
    result : System.Address;
  begin
    self.acquire (token);
    result := self.gc_owner;
    Guiyom.Widget.release (token);
    return result;
  end gc_owner_address_for_test;

  procedure fail_next_boundary_publication_for_test
    (self : in out Guiyom.Widget.Object'class)
  is
    probe : Probe_Widget renames Probe_Widget(self);
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    probe.fail_boundary_publication := True;
    Guiyom.Widget.release (token);
  end fail_next_boundary_publication_for_test;

  procedure set_parent_reference_only_for_test
    (self   : in out Guiyom.Widget.Object'class;
     parent : Guiyom.Widget.Widget_Access)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.parent := parent;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_parent_reference_only_for_test;

  function listener_dispatch_depth_limit_for_test return Positive is
  begin
    return MAX_LISTENER_DISPATCH_DEPTH;
  end listener_dispatch_depth_limit_for_test;

  overriding procedure on_destroying (self : in out Retrying_Finalize_Probe) is
  begin
    increment (self.pre_count);
    if self.reenter_pre_once then
      self.reenter_pre_once := False;
      Guiyom.Widget.finalize (self);
    end if;
    if self.fail_pre_once then
      self.fail_pre_once := False;
      raise Program_Error with
        "Guiyom.Widget.Tester: injected pre-child finalization failure";
    end if;
  end on_destroying;

  overriding procedure on_finalize_owned_resources
    (self : in out Retrying_Finalize_Probe) is
  begin
    increment (self.post_count);
    if self.fail_post_once then
      self.fail_post_once := False;
      raise Program_Error with
        "Guiyom.Widget.Tester: injected post-child finalization failure";
    end if;
  end on_finalize_owned_resources;

  overriding procedure on_destroying (self : in out Teardown_Admission_Probe) is
  begin
    if self.teardown_saw_alive /= null then
      self.teardown_saw_alive.all :=
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive;
    end if;

    increment (self.finalize_counter);
  end on_destroying;

  overriding procedure on_finalize_owned_resources (self : in out Probe_Widget)
  is
  begin
    if self.finalize_counter /= null then
      self.finalize_counter.all := self.finalize_counter.all + 1;
    end if;
  end on_finalize_owned_resources;

  overriding procedure on_storage_reclaim_for_test
    (self : in out Reclaim_Failure_Probe) is
  begin
    self.injected_before_free := True;
    increment (self.reclaim_counter);
    raise Program_Error with
      "Guiyom.Widget.Tester: injected post-reclaim failure";
  end on_storage_reclaim_for_test;

  overriding procedure on_storage_reclaim_for_test (self : in out Probe_Widget)
  is
  begin
    if self.reclaim_counter /= null then
      self.reclaim_counter.all := self.reclaim_counter.all + 1;
    end if;
    if self.reclaim_hook /= null then
      self.reclaim_hook.all;
    end if;
  end on_storage_reclaim_for_test;

end Guiyom.Widget.Tester;
