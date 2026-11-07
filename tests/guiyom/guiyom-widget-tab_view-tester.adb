-- ============================================================================
-- guiyom-widget-tab_view-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Text_Layout.Reference_Provider;

package body Guiyom.Widget.Tab_View.Tester is

  procedure capture_header_state_for_test
    (self : in out Object'class; index : Positive; state : out Header_State)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire(token);
    begin
      state := (self.pages(index).header_layout, self.pages(index).layout_factory,
        self.pages(index).header_cleanup_failed,
        self.pages(index).header_width, self.pages(index).header_height);
    exception when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end capture_header_state_for_test;

  procedure capture_strip_state_for_test
    (self : in out Object'class; state : out Strip_State)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire(token);
    begin
      state := (self.header_height, self.header_content_width,
        self.header_viewport_width, self.header_offset,
        self.first_visible_index, self.first_visible_start,
        self.selected_index, self.hovered_index, self.pressed_index);
    exception when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end capture_strip_state_for_test;


  function header_size_for_test
    (extents : Guiyom.Text_Layout.Extents;
     pad_x, pad_y, minimum : Guiyom.Extent) return Guiyom.Size is
    (header_size(extents, pad_x, pad_y, minimum));
  function selected_page_constraints_for_test
    (constraints : Guiyom.Measure_Constraints;
     header_height : Guiyom.Extent) return Guiyom.Measure_Constraints is
    (selected_page_constraints(constraints, header_height));
  function compose_measurement_for_test
    (selected_header_width, header_height : Guiyom.Extent;
     selected_page : Guiyom.Measure_Result) return Guiyom.Measure_Result is
    (compose_measurement(selected_header_width, header_height, selected_page));
  function selected_page_allocation_for_test
    (allocation : Guiyom.Rect;
     header_height : Guiyom.Extent) return Guiyom.Rect is
    (selected_page_allocation(allocation, header_height));

  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  type Boundary_Failure_Probe is new Guiyom.Widget.Object with record
    fail_next : Boolean := False;
  end record;

  overriding procedure invalidate_theme_cache_locked
    (self : in out Boundary_Failure_Probe);

  overriding procedure invalidate_theme_cache_locked
    (self : in out Boundary_Failure_Probe) is
  begin
    if self.fail_next then
      self.fail_next := False;
      raise Constraint_Error with "injected detached boundary invalidation";
    end if;
  end invalidate_theme_cache_locked;

  function create_boundary_failure_probe return Guiyom.Widget.Widget_Access is
  begin
    return new Boundary_Failure_Probe;
  end create_boundary_failure_probe;

  procedure fail_next_boundary_invalidation_for_test
    (self : in out Guiyom.Widget.Object'class)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      Boundary_Failure_Probe(self).fail_next := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end fail_next_boundary_invalidation_for_test;

  procedure capture_header_owner_for_test
    (self       : in out Object'class;
     index      : Positive;
     present    : out Boolean;
     failed     : out Boolean;
     factory    : out Guiyom.Text_Layout_Factory.Factory_Access)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      present := self.pages(index).header_layout /= null;
      failed := self.pages(index).header_cleanup_failed;
      factory := self.pages(index).layout_factory;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_header_owner_for_test;

  function admission_clear_for_test (self : in out Object'class) return Boolean
  is
    token : Guiyom.Widget.Lock_Token;
    clear : Boolean;
  begin
    self.acquire (token);
    clear := not self.pending_page_valid and then
      self.pending_detach_page = null;
    Guiyom.Widget.release (token);
    return clear;
  end admission_clear_for_test;

  procedure settle_reference_header_failure_for_test
    (self  : in out Object'class;
     index : Positive)
  is
    token : Guiyom.Widget.Lock_Token;
    diagnostics : constant
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot :=
        Guiyom.Text_Layout.Reference_Provider.diagnostics;
    proven : Boolean;
    consumed : Boolean;
  begin
    self.acquire (token);
    begin
      if self.pages(index).header_cleanup_failed then
        consumed := diagnostics.consumed_destroy_failures = 1 and then
          diagnostics.predestructive_destroy_failures = 0;
        proven := consumed or else
          (self.pages(index).header_layout /= null and then
           diagnostics.predestructive_destroy_failures = 1 and then
           diagnostics.consumed_destroy_failures = 0);
        if self.pages(index).layout_factory /=
          Guiyom.Text_Layout.Reference_Provider.get_factory or else not proven
        then
          raise Program_Error with "No proven reference header cleanup fault";
        end if;
        if consumed then
          -- By-copy in-out loses copy-back when either destruction layer
          -- raises. Proven consumption permits discard without dereference.
          self.pages(index).header_layout := null;
        end if;
        self.pages(index).header_cleanup_failed := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end settle_reference_header_failure_for_test;

end Guiyom.Widget.Tab_View.Tester;
