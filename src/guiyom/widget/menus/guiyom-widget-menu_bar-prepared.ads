-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
private with Guiyom.Widget.Menu_Bar.Planning;
private with Guiyom.Widget.Menu_Item_View.Prepared;
private with Guiyom.Widget.Layout.Box.Planning;
private with Guiyom.Widget.Label;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;
private with Guiyom.Text_Layout_Factory;

-- One exact Menu_Bar -> Row -> 3 Menu_Item_View -> Label composition.
-- No popup/Window child or menu Snapshot is retained by this layout stage.
package Guiyom.Widget.Menu_Bar.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;
  function topology_supported_locked (self : not null Menu_Bar_Access)
    return Boolean;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Menu_Bar_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     defer_allocation : Boolean := False);
  procedure prepare (item : in out Candidate);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect);
  function is_current_locked (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  function cache_current_locked
    (self : not null Menu_Bar_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access)
    return Boolean;

  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Header_Slot is record
    header : Guiyom.Widget.Widget_Access := null;
    label : Guiyom.Widget.Label.Label_Access := null;
    -- The Item owns its real Label and foreground receipt. The two pointers
    -- above are comparison aliases, never independent lifetime obligations.
    item_stage : Guiyom.Widget.Menu_Item_View.Prepared.Candidate_Access := null;
    header_revision, label_revision : Interfaces.Unsigned_64 := 0;
    grow : Natural := 0;
    measurement : Guiyom.Measure_Result :=
      (minimum => (0,0), preferred => (0,0));
    dispose_failed : Boolean := False;
  end record;
  type Header_Slots is array (Positive range 1 .. 3) of Header_Slot;

  type Candidate is limited record
    widget : Menu_Bar_Access := null;
    row : Guiyom.Widget.Widget_Access := null;
    parent, boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision, row_revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    bar_parameters : Guiyom.Widget.Menu_Bar.Planning.Parameters;
    row_parameters : Guiyom.Widget.Layout.Box.Planning.Parameters;
    bar_policy, row_policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    constraints : Guiyom.Measure_Constraints;
    allocation : Guiyom.Rect := (others => 0);
    bar_measure, row_measure : Guiyom.Measure_Result :=
      (minimum => (0,0), preferred => (0,0));
    row_allocation : Guiyom.Rect := (others => 0);
    headers : Header_Slots;
    captured, attempted, prepared, published : Boolean := False;
    publication_attempted : Boolean := False;
    defer_allocation, allocation_attempted, allocation_ready : Boolean := False;
    settlement_started : Boolean := False;
    row_release_attempted, row_release_failed : Boolean := False;
    bar_release_attempted, bar_release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Menu_Bar.Prepared;
