-- ============================================================================
-- guiyom-widget-scroll_bar-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Ada.Real_Time;
with Ada.Exceptions;
with Guiyom.Widget.Scroll.Prepared;
with Guiyom.Theme;
with Guiyom.Events;

package body Guiyom.Widget.Scroll_Bar.Tester is

  use type Ada.Real_Time.Time;

  procedure exercise_conditional_commit_for_test
    (self : in out Object'class;
     interaction : Commit_Interaction;
     mutation : Commit_Mutation;
     accepted : out Boolean;
     claim_current : out Boolean;
     before, after : out Guiyom.Coord)
  is
    package Prepared renames Guiyom.Widget.Scroll.Prepared;
    token : Guiyom.Widget.Lock_Token;
    context, reset_context : Guiyom.Widget.Pointer_Context;
    observed : Prepared.Observation;
    allocation : Guiyom.Rect;
    metrics : Guiyom.Theme.Metrics;
    scales : Guiyom.Scale_Set;
    region : Interaction_Region;
    dragging : Boolean;
    start_v, start_p, major, minor : Guiyom.Coord;
    locked : Boolean := False;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (which => Guiyom.Events.Left, x => 0, y => 0, others => <>),
       others => <>);
    reset_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
  begin
    allocation := self.get_geometry;
    metrics := self.get_theme.metrics;
    press.button.x := allocation.width / 2;
    press.button.y :=
      (if interaction = Drag_Interaction then
         Guiyom.Coord(metrics.scroll_bar_extent +
           Guiyom.Extent'max(1, metrics.scroll_bar_minimum_thumb_extent / 2))
       else allocation.height - 3);
    Guiyom.Widget.dispatch_event_with_context
      (self, press.kind, press'Access, context);
    Guiyom.Widget.acquire_pointer_context(self, context, token, locked);
    if not locked then
      raise Program_Error with "Scroll Bar commit fixture failed to admit its pointer claim";
    end if;
    allocation := self.get_geometry;
    metrics := self.get_theme.metrics;
    scales := self.get_scales;
    observed := Prepared.observe(self.scroll_lease);
    region := self.pressed_region;
    dragging := self.is_dragging;
    start_v := self.drag_start_v; start_p := self.drag_start_p;
    major := self.repeat_pointer_major; minor := self.repeat_pointer_minor;
    if (interaction = Drag_Interaction and then not dragging) or else
       (interaction = Repeat_Interaction and then not self.repeat_active) or else
       region = No_Region
    then
      raise Program_Error with "Scroll Bar commit fixture did not arm the requested interaction";
    end if;
    locked := False; Guiyom.Widget.release(token);

    case mutation is
      when Keep_Current | Hold_Boundary => null;
      when Retire_Claim =>
        self.acquire(token); locked := True;
        Guiyom.Widget.prepare_input_reset_locked
          (self, Guiyom.Widget.Pointer_Input, reset_context);
        locked := False; Guiyom.Widget.release(token);
        Guiyom.Widget.deliver_prepared_input_reset(self, reset_event'Access, reset_context);
      when Change_Allocation =>
        self.arrange((allocation.x, allocation.y, allocation.width + 1, allocation.height));
    end case;
    self.acquire(token); locked := True;
    claim_current := Guiyom.Widget.pointer_context_current_locked(self, context);
    locked := False; Guiyom.Widget.release(token);
    before := Guiyom.Widget.Scroll.get_snapshot(self.scroll_lease).offset;
    if mutation = Hold_Boundary then self.acquire(token); locked := True; end if;
    begin
      accepted := commit_pointer_offset
        (Object(self), context, observed.value, observed.revision,
         allocation, metrics, scales, before + 5, region, dragging,
         start_v, start_p, repeating => interaction = Repeat_Interaction,
         major => major, minor => minor);
      if mutation = Hold_Boundary then
        raise Program_Error with "Scroll Bar fixture: preheld boundary was not rejected";
      end if;
    exception
      when failure : Program_Error =>
        if mutation /= Hold_Boundary or else
          Ada.Exceptions.Exception_Message(failure) /=
            "Guiyom.Scroll_Bar: scalar commit requires off-LCBS caller"
        then
          raise;
        end if;
        if token.target = null or else token.target.lock_count /= 1 then
          raise Program_Error with "Scroll Bar fixture: helper consumed the caller boundary";
        end if;
        accepted := False;
    end;
    if locked then locked := False; Guiyom.Widget.release(token); end if;
    after := Guiyom.Widget.Scroll.get_snapshot(self.scroll_lease).offset;
  exception
    when others =>
      if locked then Guiyom.Widget.release(token); end if;
      raise;
  end exercise_conditional_commit_for_test;

  procedure set_repeat_deadline_offset_for_test
    (self   : in out Object'class;
     offset : Duration)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.repeat_next_at :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (offset);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_repeat_deadline_offset_for_test;

  function schedule_repeat_deadline_for_test
    (self   : in out Object'class;
     offset : Duration) return Boolean
  is
    deadline : Ada.Real_Time.Time;
    token    : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      deadline :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (offset);
      self.repeat_next_at := deadline;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return self.request_temporal_deadline (deadline);
  end schedule_repeat_deadline_for_test;

  procedure arm_leading_arrow_repeat_for_test
    (self          : in out Object'class;
     pointer_major : Guiyom.Coord;
     pointer_minor : Guiyom.Coord)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.pressed_region        := Leading_Arrow;
      self.hover_region          := Leading_Arrow;
      self.repeat_active         := True;
      self.repeat_pointer_valid  := True;
      self.repeat_pointer_major  := pointer_major;
      self.repeat_pointer_minor  := pointer_minor;
      self.repeat_next_at        :=
        Ada.Real_Time.Clock - Ada.Real_Time.To_Time_Span (0.001);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end arm_leading_arrow_repeat_for_test;

  function initial_repeat_delay_for_test return Duration is
    (INITIAL_REPEAT_DELAY);

  function repeat_interval_for_test return Duration is
    (REPEAT_INTERVAL);

  procedure capture_repeat_state_for_test
    (self          : in out Object'class;
     active        : out Boolean;
     pointer_valid : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      active        := self.repeat_active;
      pointer_valid := self.repeat_pointer_valid;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_repeat_state_for_test;

end Guiyom.Widget.Scroll_Bar.Tester;
