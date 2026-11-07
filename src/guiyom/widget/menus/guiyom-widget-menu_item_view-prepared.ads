-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Widget.Label.Prepared;
private with Guiyom.Text_Layout_Factory;
private with Guiyom.Widget.Menu_Item_View.Planning;

-- Internal exact built-in one-Label owner. This grants no Window/page admission.
-- Caller retains original root/runtime and proves the complete current tree;
-- this candidate owns only the item and its owned Label, not ancestor lifetimes.
-- Unique child publication and the enclosing constraint epoch remain obligations.
package Guiyom.Widget.Menu_Item_View.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Caller holds the shared exact boundary and has validated both nodes' live
  -- boundary/factory admission. The sole child is the existing owned Label;
  -- Menu item and Label each consume one whole-root admission node.
  function topology_supported_locked (self : not null Menu_Item_View_Access)
  return Boolean;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Menu_Item_View_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False);
  -- Intrinsic explicitly forces root participation, including locally hidden
  -- owned Labels as Legacy does. It grants no allocation or drawing authority.
  -- Ordinary ancestor_visible=False is inactive and also grants no draw authority.
  -- Capture/prepare failures are cleanup-only; neither phase is retried.
  procedure prepare (item : in out Candidate);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  -- Ordinary participating candidates receive final allocation once, no remeasure.
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);

  -- Fresh whole-root admission precedes validation under the same root LCBS,
  -- including hidden nodes. Publication contains no provider or virtual work.
  function is_current_locked (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  function cache_current_locked
    (self : not null Menu_Item_View_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean;

  -- All settlement runs after the last enclosing root LCBS frame has returned.
  -- Certain repeat is a no-op; uncertain repeat refuses before child cleanup.
  -- Dispose requires all obligations clear; no automatic finalizer retry.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Candidate is limited record
    widget : Menu_Item_View_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    parameters : Planning.Parameters;
    color : aliased Guiyom.Color_RGBA := Guiyom.COLOR_BLACK;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    allocation : Guiyom.Rect := (others => 0);
    constraints : Guiyom.Measure_Constraints;
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    label : Guiyom.Widget.Label.Label_Access := null;
    label_candidate : Guiyom.Widget.Label.Prepared.Candidate_Access := null;
    label_revision : Interfaces.Unsigned_64 := 0;
    label_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    measurement_only : Boolean := False;
    visible : Boolean := False;
    publication_attempted : Boolean := False;
    allocation_attempted : Boolean := False;
    allocation_ready : Boolean := False;
    settlement_started : Boolean := False;
    capture_attempted : Boolean := False;
    captured : Boolean := False;
    attempted : Boolean := False;
    prepared : Boolean := False;
    published : Boolean := False;
    label_release_attempted : Boolean := False;
    label_release_failed : Boolean := False;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Menu_Item_View.Prepared;
