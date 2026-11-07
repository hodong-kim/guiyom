-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Widget.Button.Prepared;
private with Guiyom.Widget.Split_Pane.Planning;

-- Internal exact two-visible-Button owner. Existing ordinary callers remain
-- unchanged; intrinsic mode is an owner capability, not broader admission.
-- Caller proves complete current-tree authority under the original root LCBS
-- before topology/cache queries and currentness before publication. The caller
-- keeps that original root alive across off-root work and settlement; this
-- candidate retains Split and Button candidates, not the root or parent.
-- Parent is an identity witness. The existing unique-owner/constraint-epoch
-- premise applies; arbitrary independent descendant publishers are not promised.
-- Split_Pane.Planning remains the sole measurement/geometry arithmetic.
package Guiyom.Widget.Split_Pane.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  function topology_supported_locked
    (self : not null Split_Pane_Access;
     measurement_only : Boolean := False) return Boolean;
  procedure capture_locked
    (item : in out Candidate;
     self : not null Split_Pane_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean := False);
  procedure prepare (item : in out Candidate);
  function prepared_measurement
    (item : Candidate) return Guiyom.Measure_Result;
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);
  function is_current_locked (item : Candidate) return Boolean;
  function cache_current_locked
    (self : not null Split_Pane_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean := False) return Boolean;
  procedure publish_locked (item : in out Candidate);
  -- Off root/axes. Existing policy rejects every second settle entry,
  -- including an already successful one; never retry uncertain cleanup.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Button_Slot is record
    candidate : Guiyom.Widget.Button.Prepared.Candidate_Access := null;
    widget : Guiyom.Widget.Widget_Access := null; -- borrowed from candidate
    revision, label_revision : Interfaces.Unsigned_64 := 0;
  end record;
  type Button_Slots is array (Positive range 1 .. 2) of Button_Slot;
  type Candidate is limited record
    widget : Split_Pane_Access := null;
    parent, boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    orientation : Orientation_Kind := Horizontal;
    preferred_split : Guiyom.Extent := 0;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    constraints : Guiyom.Measure_Constraints;
    allocation : Guiyom.Rect := (others => 0);
    measurement : Guiyom.Measure_Result :=
      (minimum => (0,0), preferred => (0,0));
    plan : Guiyom.Widget.Split_Pane.Planning.Allocation_Result;
    children : Button_Slots;
    measurement_only : Boolean := False;
    captured, attempted, prepared, allocation_attempted : Boolean := False;
    allocation_ready, published, settlement_started : Boolean := False;
    release_attempted, release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Split_Pane.Prepared;
