-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Ada.Containers.Vectors;
private with Guiyom.Widget.Menu_Item_View.Prepared;
private with Guiyom.Widget.Layout.Box.Planning;
private with Guiyom.Text_Layout_Factory;

-- Internal ordinary Reject_Overflow owner; not Menu page/Window admission.
-- Caller retains the original root/runtime, proves the complete current tree
-- within 256 nodes, and owns the unique child-publication/constraint epoch.
package Guiyom.Widget.Menu_View.Prepared is
  -- Existing compact admission contract is unchanged.
  function is_compact_pane_locked
    (pane : Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access) return Boolean;

  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;
  -- Full root proof precedes this shape query, including locally hidden rows.
  function topology_supported_locked (self : not null Menu_View_Access)
    return Boolean;
  procedure capture_locked
    (item : in out Candidate; self : not null Menu_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect; constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean; measurement_only : Boolean := False);
  -- Intrinsic forces View and its owned Column, not locally hidden rows.
  -- Ordinary inactive ancestors suppress child work and grant no draw authority.
  -- Capture/prepare/publication attempts are terminal on failure.
  procedure prepare (item : in out Candidate);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect);
  function is_current_locked (item : Candidate) return Boolean;
  -- Caller has freshly validated the complete tree and this candidate. No
  -- Provider work, virtual dispatch, allocation or new root authority here.
  procedure publish_locked (item : in out Candidate);
  function cache_current_locked
    (self : not null Menu_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True; measurement_only : Boolean := False)
    return Boolean;
  -- Outside the root LCBS. First pass attempts independent rows; certain repeat
  -- is a no-op, uncertain repeat refuses before any child cleanup retry.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Row_Slot is record
    widget : Guiyom.Widget.Widget_Access := null;
    candidate : Guiyom.Widget.Menu_Item_View.Prepared.Candidate_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    separator : Boolean := False;
    visible : Boolean := False;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    input : Guiyom.Widget.Layout.Box.Planning.Child_Input;
    allocation : Guiyom.Rect := (others => 0);
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
  package Row_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Row_Slot);
  type Candidate is limited record
    widget : Menu_View_Access := null;
    column : Guiyom.Widget.Layout.Box.Box_Access := null;
    parent, boundary : Guiyom.Widget.Widget_Access := null;
    generation, column_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision, column_revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    policy, column_policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    parameters : Guiyom.Widget.Layout.Box.Planning.Parameters;
    constraints, column_constraints, row_constraints : Guiyom.Measure_Constraints;
    allocation, column_allocation : Guiyom.Rect := (others => 0);
    measurement, column_measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    rows : Row_Vectors.Vector;
    count : Natural := 0;
    visible, measurement_only : Boolean := False;
    capture_attempted, captured, attempted, prepared : Boolean := False;
    allocation_attempted, allocation_ready : Boolean := False;
    publication_attempted, published : Boolean := False;
    settlement_started : Boolean := False;
    column_release_attempted, column_release_failed : Boolean := False;
    release_attempted, release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Menu_View.Prepared;
