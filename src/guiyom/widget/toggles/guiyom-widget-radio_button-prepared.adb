-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
package body Guiyom.Widget.Radio_Button.Prepared is
  function create return Candidate_Access is (new Candidate);

  function topology_supported_locked (self : not null Radio_Button_Access)
  return Boolean is (Engine.topology_supported_locked (self));

  procedure capture_locked
    (item : in out Candidate;
     self : not null Radio_Button_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False) is
  begin
    Engine.capture_locked
      (item.value, self, expected_parent, boundary, allocation,
       constraints, ancestor_visible, measurement_only);
  end capture_locked;

  procedure prepare (item : in out Candidate) is
  begin
    Engine.prepare (item.value);
  end prepare;

  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    Engine.prepare_measurement (item.value, constraints);
  end prepare_measurement;

  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    Engine.prepare_publication (item.value, constraints);
  end prepare_publication;

  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result
  is (Engine.prepared_measurement (item.value));

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect) is
  begin
    Engine.set_allocation (item.value, allocation);
  end set_allocation;

  function is_current_locked (item : Candidate) return Boolean
  is (Engine.is_current_locked (item.value));

  procedure publish_locked (item : in out Candidate) is
  begin
    Engine.publish_locked (item.value);
  end publish_locked;

  function cache_current_locked
    (self : not null Radio_Button_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean
  is (Engine.cache_current_locked
        (self, expected_parent, boundary, ancestor_visible, measurement_only));

  procedure settle (item : in out Candidate) is
  begin
    Engine.settle (item.value);
  end settle;

  function is_settled (item : Candidate) return Boolean
  is (Engine.is_settled (item.value));

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with "Guiyom.Widget.Radio_Button.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Radio_Button.Prepared;
