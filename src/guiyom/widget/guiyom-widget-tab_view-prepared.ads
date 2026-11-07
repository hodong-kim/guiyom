-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Ada.Strings.Unbounded;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Fonts;
private with Guiyom.Text_Layout;
private with Guiyom.Text_Layout_Factory;
private with Interfaces;

-- The enclosing Box exclusively owns the selected page's layout candidate.
-- This owner holds only the real Tab and its genuine title Layout resources.
package Guiyom.Widget.Tab_View.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Complete original-root metadata authority precedes this query. It checks
  -- Tab relationship/header ownership, not the enclosing owner's page grammar.
  function topology_supported_locked (self : not null Tab_View_Access)
    return Boolean;
  procedure capture_locked
    (item : in out Candidate;
     self : not null Tab_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False);
  function page_participates (item : Candidate) return Boolean;
  -- Borrowed captured identity only: fresh root membership or the selected Box
  -- hold is required before dereferencing it. This is not a second page owner.
  function selected_page (item : Candidate) return Guiyom.Widget.Widget_Access;
  procedure prepare_headers (item : in out Candidate);
  function page_constraints
    (item : Candidate; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints;
  -- Recompose scalar stages without repeating unwrapped header preparation.
  procedure supply_page_measure
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints;
     measured : Guiyom.Measure_Result);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect);
  function page_allocation (item : Candidate) return Guiyom.Rect;
  function is_current_locked (item : Candidate) return Boolean;
  -- One publication, in the mode fixed at capture. Caller has just preflighted
  -- the complete root under uninterrupted authority. No Provider or allocation.
  -- Intrinsic publication changes only measurement/receipt, never live headers.
  function guarded_publication_ready (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  function cache_current_locked
    (self : not null Tab_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean;
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Header_Slot is record
    page : Guiyom.Widget.Widget_Access := null;
    title : Ada.Strings.Unbounded.Unbounded_String;
    old_layout : Guiyom.Text_Layout.Layout_Access := null;
    old_factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    layout : Guiyom.Text_Layout.Layout_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    width, height : Guiyom.Extent := 0;
    release_attempted, release_failed : Boolean := False;
  end record;
  type Header_Array is array (Positive range <>) of Header_Slot;
  type Header_Array_Access is access Header_Array;
  type Candidate is limited record
    hold : Guiyom.Widget.Live_Hold;
    widget : Tab_View_Access := null;
    parent, boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    font : Guiyom.Fonts.Description;
    color : Guiyom.Color_RGBA := Guiyom.COLOR_BLACK;
    headers : Header_Array_Access := null;
    count, selected : Natural := 0;
    page : Guiyom.Widget.Widget_Access := null;
    pad_x, pad_y, minimum : Guiyom.Extent := 0;
    header_height, header_width, original_offset : Guiyom.Extent := 0;
    allocation, page_rect : Guiyom.Rect := (others => 0);
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    ancestor_visible : Boolean := True;
    visible, measurement_only : Boolean := False;
    capture_attempted, captured, headers_attempted, headers_prepared : Boolean := False;
    prepared, allocation_ready, allocation_attempted : Boolean := False;
    publication_attempted : Boolean := False;
    settlement_started, headers_release_attempted, headers_release_failed : Boolean := False;
    hold_release_attempted, hold_release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Tab_View.Prepared;
