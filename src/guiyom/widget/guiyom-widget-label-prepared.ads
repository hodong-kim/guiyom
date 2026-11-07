-- ============================================================================
-- guiyom-widget-label-prepared.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
private with Guiyom.Boundary_Lifetime;

-- Internal Window integration. This is not an alternate public Widget API.
-- The owner stores each candidate durably before capture and holds its factory
-- lifetime through settlement, including quarantine after ambiguous cleanup.
package Guiyom.Widget.Label.Prepared is

  type Candidate is limited private;
  type Candidate_Access is access all Candidate;

  function create return Candidate_Access;

  -- Internal immutable-adapter staging, not layout preparation. The owner
  -- retains the exact row and Window factory/runtime through adoption and
  -- any uncertain cleanup. Adapter callbacks run after all LCBS frames exit.
  -- Only intent setters are permitted during binding, not measurement, draw,
  -- arrangement or factory/resource mutation. No resource is created here.
  -- Caller holds uninterrupted original-root authority and has proved the
  -- complete metadata, parent, factory and lifecycle inventory. Its actual
  -- row hold protects lifetime only; it does not replace that authority.
  procedure stage_binding_locked
    (self : not null Label_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access);

  -- Exclusive new built-in leaf only; all resource slots must be empty.
  -- This scalar transition acquires the row's own detached authority; it does
  -- not call Provider code and does not require an off-all-LCBS phase.
  -- Factories are borrowed, already validated identities from the retained
  -- target Window. Adoption must revalidate exact equality under root+row
  -- authority; a changed target is refusal, never implicit legacy rebinding.
  procedure stage_detached_binding
    (self : not null Label_Access;
     text_factory : Guiyom.Text_Layout_Factory.Factory_Access;
     image_factory : Guiyom.Image_Resource_Factory.Factory_Access);

  -- Caller holds expected_boundary's exact LCBS and owns both the immediate
  -- parent and boundary lifetimes. The exact built-in Label leaf must share
  -- that boundary. No provider work occurs here.
  -- A composition may supply a resolved presentation color, copied here only.
  -- The owner revalidates it; Label semantic overrides remain unchanged.
  procedure capture_locked
    (item            : in out Candidate;
     self            : not null Label_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     allocation      : Guiyom.Rect;
     constraints     : Guiyom.Measure_Constraints;
     color_override  : access constant Guiyom.Color_RGBA := null);

  -- Must run after every ancestor LCBS frame has returned.
  procedure prepare (item : in out Candidate);

  -- Optional bounded Form stages, using the same immutable captured inputs.
  -- Measurement follows prepare; publication follows measurement. Each call is
  -- allowed once, even if it fails, and precedes set_allocation. Identical
  -- complete constraints reuse an earlier successful stage; otherwise each
  -- stage owns a distinct layout.
  -- The selected successful stage supplies measurement and publication.
  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);

  -- The immutable Box solver reads the prepared result and supplies the final
  -- allocation before publication, without repeating provider work. Both
  -- operations require an unpublished candidate whose settlement has not begun.
  -- The allocation may be replaced at most once; direct leaves keep capture's
  -- allocation without calling the setter.
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  -- Pure copied observation from the selected, already prepared Layout.
  -- No additional resource owner or cached scalar is introduced.
  procedure query_numeric_bound
    (item : Candidate; bound : out Guiyom.Coord;
     paragraph_extents : out Guiyom.Text_Layout.Extents);
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);

  -- Caller holds the captured boundary's LCBS. A bounded exact-boundary attempt
  -- rejects reparenting, destruction, input changes and Theme/scale changes.
  function is_current_locked (item : Candidate) return Boolean;

  -- All candidates in a Window pass must be validated before any publication.
  -- Moves pointers/tokens and precomputed scalar values only.
  procedure publish_locked (item : in out Candidate);

  -- Initial construction may adopt the prepared Layout and its measurement
  -- without committing Geometry or claiming a prepared presentation cache.
  procedure publish_measurement_locked (item : in out Candidate);

  function cache_current_locked (self : not null Label_Access) return Boolean;
  function measurement_cache_current_locked
    (self : not null Label_Access) return Boolean;

  -- Outside LCBS, attempt each owned release at most once. A failed candidate
  -- remains owned by the Window, including factory/runtime lifetime and hold.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);

private

  type Stage_Kind is (Initial_Stage, Measurement_Stage, Publication_Stage);
  type Stage_Result is limited record
    constraints     : Guiyom.Measure_Constraints;
    measurement     : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    extents         : Guiyom.Text_Layout.Extents := (0, 0);
    layout          : Guiyom.Text_Layout.Layout_Access := null;
    paragraph       : Guiyom.Render_Resources.Paragraph_Reference;
    attempted       : Boolean := False;
    prepared        : Boolean := False;
    layout_release_attempted    : Boolean := False;
    paragraph_release_attempted : Boolean := False;
    layout_release_failed       : Boolean := False;
    paragraph_release_failed    : Boolean := False;
  end record;
  type Stage_Results is array (Stage_Kind) of Stage_Result;

  type Candidate is limited record
    numeric_evidence_required : Boolean := False;
    widget          : Label_Access := null;
    parent          : Guiyom.Widget.Widget_Access := null;
    boundary        : Guiyom.Widget.Widget_Access := null;
    generation      : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    input_revision  : Interfaces.Unsigned_64 := 0;
    theme_revision  : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales          : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    text            : Ada.Strings.Unbounded.Unbounded_String;
    font            : Guiyom.Fonts.Description;
    color           : Guiyom.Color_RGBA := Guiyom.COLOR_BLACK;
    underline       : Boolean := False;
    wrap_mode       : Guiyom.Text_Layout.Wrap_Mode := Guiyom.Text_Layout.Word;
    allocation      : Guiyom.Rect := (others => 0);
    constraints     : Guiyom.Measure_Constraints;
    policy          : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    factory         : Guiyom.Text_Layout_Factory.Factory_Access := null;
    stages          : Stage_Results;
    selected        : Stage_Kind := Initial_Stage;
    measurement_attempted : Boolean := False;
    publication_attempted : Boolean := False;
    settlement_started    : Boolean := False;
    captured        : Boolean := False;
    prepared        : Boolean := False;
    published       : Boolean := False;
    allocation_updated : Boolean := False;
    prepare_attempted : Boolean := False;
    hold_release_attempted      : Boolean := False;
    hold_release_failed         : Boolean := False;
  end record;

end Guiyom.Widget.Label.Prepared;
