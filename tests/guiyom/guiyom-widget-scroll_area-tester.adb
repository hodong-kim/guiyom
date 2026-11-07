-- ============================================================================
-- guiyom-widget-scroll_area-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;

package body Guiyom.Widget.Scroll_Area.Tester is

  type Precommit_Fault_Area is new Object with record
    fail_index : Natural := 0;
  end record;
  type Precommit_Fault_Area_Access is access all Precommit_Fault_Area'class;

  overriding procedure prepare_child_detachment_locked
    (self  : in out Precommit_Fault_Area;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced (child);
  begin
    if self.fail_index = index then
      self.fail_index := 0;
      raise Constraint_Error with
        "Guiyom.Scroll_Area.Tester: injected pre-commit detach failure";
    end if;
  end prepare_child_detachment_locked;

  function create_precommit_fault_area return Scroll_Area_Access
  is
    self : Precommit_Fault_Area_Access := null;
    pending : Guiyom.Widget.Widget_Access := null;
  begin
    -- Construct the same three components, retaining all standard
    -- Scroll_Area / Widget LCBS and teardown implementations.
    self := new Precommit_Fault_Area;
    self.set_focusable (False);
    self.set_visible (True);

    pending := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Scroll_Viewport.create);
    self.add_child (pending);
    self.viewport := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
      (pending);
    pending := null;

    pending := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Scroll_Bar.create
        (Guiyom.Widget.Scroll_Bar.Horizontal,
         self.viewport.get_horizontal_scroll_context));
    self.add_child (pending);
    self.horizontal_bar := Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access
      (pending);
    pending := null;
    self.horizontal_bar.set_visible (False);

    pending := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Scroll_Bar.create
        (Guiyom.Widget.Scroll_Bar.Vertical,
         self.viewport.get_vertical_scroll_context));
    self.add_child (pending);
    self.vertical_bar := Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access
      (pending);
    pending := null;
    self.vertical_bar.set_visible (False);

    self.constructing := False;
    return Scroll_Area_Access(self);
  exception
    when others =>
      if pending /= null and then pending.get_parent = null then
        Guiyom.Widget.destroy (pending);
      end if;
      if self /= null then
        declare
          owner : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(self);
        begin
          Guiyom.Widget.destroy (owner);
        end;
      end if;
      raise;
  end create_precommit_fault_area;

  procedure fail_next_precommit_detach_for_test
    (self  : in out Object'class;
     index : Positive)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    if self not in Precommit_Fault_Area'class then
      raise Program_Error with
        "Guiyom.Scroll_Area.Tester: requires derived fault Area";
    end if;
    self.acquire (token);
    begin
      Precommit_Fault_Area(self).fail_index := index;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end fail_next_precommit_detach_for_test;

  function capture_retired
    (captured : in out Guiyom.Widget.Widget_Access) return Boolean
  is
    still_alive : Boolean;
  begin
    if captured = null then
      return False;
    end if;

    still_alive := Guiyom.Widget.retain_live (captured);
    if still_alive then
      Guiyom.Widget.release_live (captured);
    end if;
    -- Drop the original observer pin only after inspecting its lifetime.
    Guiyom.Widget.release_live (captured);
    captured := null;
    return not still_alive;
  end capture_retired;

  function exercise_construction_failure
    (point : Failure_Point) return Failure_Result
  is
    observation : Failure_Result;
    captured : aliased Fault_Capture;
    created : Scroll_Area_Access := null;
    destroyable : Guiyom.Widget.Widget_Access;
    stage : constant Construction_Fault :=
      (case point is
       when Viewport_Pending => Pending_Viewport,
       when Viewport_Adopted => Adopted_Viewport,
       when Horizontal_Pending => Pending_Horizontal,
       when Horizontal_Adopted => Adopted_Horizontal,
       when Vertical_Pending => Pending_Vertical,
       when Vertical_Adopted => Adopted_Vertical);
  begin
    begin
      created := create_internal
        (Automatic, Automatic,
         Guiyom.Widget.Scroll_Viewport.Scrollable,
         Guiyom.Widget.Scroll_Viewport.Scrollable,
         0, stage, captured'access);
    exception
      when failure : Storage_Error =>
        observation.original_storage_error :=
          Ada.Exceptions.Exception_Message (failure) =
            "Guiyom.Scroll_Area: injected construction failure";
    end;

    if created /= null then
      destroyable := Guiyom.Widget.Widget_Access(created);
      Guiyom.Widget.destroy (destroyable);
    end if;
    observation.pending_retired := capture_retired (captured.pending);
    observation.area_retired := capture_retired (captured.area);
    return observation;
  exception
    when others =>
      if captured.pending /= null then
        Guiyom.Widget.release_live (captured.pending);
      end if;
      if captured.area /= null then
        Guiyom.Widget.release_live (captured.area);
      end if;
      raise;
  end exercise_construction_failure;

end Guiyom.Widget.Scroll_Area.Tester;
