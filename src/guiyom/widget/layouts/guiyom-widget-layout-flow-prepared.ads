-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Ada.Containers.Vectors;
limited private with Guiyom.Widget.Layout.Box.Prepared;

-- Internal unique Flow owner. Caller supplies complete original-root authority,
-- shallow capability, ancestor freshness and the incoming constraint epoch.
-- Independent child Prepared publication is not part of this owner contract.
-- Caller keeps the original root alive through off-root work and all settlement
-- obligations; Candidate retains Flow/children, not that root. expected_parent is
-- an identity witness only, never dereferenced after capture. A held LCBS alone
-- is not the root lifetime obligation. Reparenting stales the Flow input revision.
package Guiyom.Widget.Layout.Flow.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;
  function topology_supported_locked
    (self : not null Flow_Access;
     boundary : not null Guiyom.Widget.Widget_Access) return Boolean;
  -- Explicit intrinsic participation forces only the Flow root, irrespective
  -- of the ordinary ancestor hint; locally inactive Columns remain skipped.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Flow_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False);
  procedure prepare (item : in out Candidate);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect);
  function is_current_locked (item : Candidate) return Boolean;
  function cache_current_locked
    (self : not null Flow_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean;
  -- Scalar only, after complete current proof; no Widget lease or callback.
  function publication_ready (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  -- Outside all root/axis guards. Successful repeated settlement is a no-op;
  -- uncertain settlement refuses before any child or release operation.
  procedure complete_publication (item : in out Candidate);
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Child_Slot is record
    box_candidate : access Guiyom.Widget.Layout.Box.Prepared.Candidate := null;
    widget : Guiyom.Widget.Widget_Access := null;
    revision : Interfaces.Unsigned_64 := 0;
    visible : Boolean := False;
    held : Boolean := False;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    allocation : Guiyom.Rect := (others => 0);
  end record;
  package Child_Vectors is new Ada.Containers.Vectors (Positive, Child_Slot);
  type Candidate is limited record
    widget : Flow_Access := null;
    parent, boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    spacing : Guiyom.Extent := 0;
    padding : Insets := ZERO_INSETS;
    constraints : Guiyom.Measure_Constraints;
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    allocation : Guiyom.Rect := (others => 0);
    children : Child_Vectors.Vector;
    count, active_count : Natural := 0;
    visible, measurement_only : Boolean := False;
    ancestor_visible : Boolean := True;
    captured, attempted, prepared : Boolean := False;
    allocation_attempted, allocation_ready : Boolean := False;
    publication_attempted, published : Boolean := False;
    settlement_started, release_attempted, release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Layout.Flow.Prepared;
