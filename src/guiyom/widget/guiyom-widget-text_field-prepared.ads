-- ============================================================================
-- guiyom-widget-text_field-prepared.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Fonts;

-- Internal exact builtin control integration, not an alternate public Widget API.
-- The Window durably owns each candidate before capture and pins its exact
-- factory/runtime lifetime until settlement, including ambiguous-failure holds.
package Guiyom.Widget.Text_Field.Prepared is

  type Candidate is limited private;
  type Candidate_Access is access all Candidate;

  function create return Candidate_Access;

  -- Pure bounded admission under the root LCBS, before any candidate prepares.
  -- An unsupported leaf makes the entire root use the legacy path.
  function supported_locked (self : not null Text_Field_Access) return Boolean;

  -- Bounded ancestry capability, independent of local participation or mode.
  -- Caller already proved self and the complete current ancestor chain on
  -- this exact original root LCBS. No lease, resource or Provider work occurs.
  -- This does not replace supported_locked or root/ancestor revision proof.
  -- True selects the existing whole-tree work bound only after the caller has
  -- proved every actual Widget in that bounded original-root tree. It is scope
  -- provenance, not proof or permission to inspect unproved foreign ancestors.
  -- Every old caller remains in the default four-ancestor scope.
  function ancestry_supported_locked
    (self : not null Text_Field_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     complete_root_qualified : Boolean := False) return Boolean;

  type Intrinsic_Value is record
    available : Boolean := False;
    size : Guiyom.Size := (0, 0);
  end record;

  -- Numeric typography only. Caller freshly proves the complete current tree
  -- and exact parent/self authority under the uninterrupted original LCBS.
  -- No old root revision, retained resource or presentation authority escapes.
  -- A normal miss permits ordinary fresh preparation; ownership failures raise.
  function hidden_intrinsic_value_locked
    (self : not null Text_Field_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     complete_root_qualified : Boolean := False) return Intrinsic_Value;

  -- Caller establishes layout participation separately from visibility.
  -- Intrinsic capture requires a locally visible participating Field whose
  -- effective visibility is hidden within the existing bounded ancestor scope.
  -- It does not authorize measuring an inactive ordinary Box subtree.
  -- Use staged => True for intrinsic-only preparation; no allocation follows.
  -- complete_root_qualified has the same full-tree precondition as the query.
  -- The caller retains the original root/runtime through all off-root phases;
  -- this candidate retains only self. Fresh chain metadata/visibility is still
  -- checked at capture/current/cache/draw/caret, not replaced by a root epoch.
  -- Qualified ordinary participation must equal actual effective visibility;
  -- intrinsic still requires local visibility and effective hidden ancestry.
  -- Unique ownership and the caller constraint/root epoch remain prerequisites;
  -- this does not add standalone unpublished ancestor-ABA detection.
  -- reuse_hidden_intrinsic is only for staged, measurement-only, whole-root
  -- capture. A qualified scalar hit still builds a fresh owned receipt; it
  -- never borrows old resources or changes the previous publication stamp.
  procedure capture_locked
    (item              : in out Candidate;
     self              : not null Text_Field_Access;
     expected_parent   : not null Guiyom.Widget.Widget_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     allocation        : Guiyom.Rect;
     constraints       : Guiyom.Measure_Constraints;
     ancestor_visible  : Boolean := True;
     staged            : Boolean := False;
     measurement_only  : Boolean := False;
     complete_root_qualified : Boolean := False;
     reuse_hidden_intrinsic : Boolean := False);

  -- All caller LCBS frames must have returned. Visible candidates build
  -- layouts and intrinsic presentation from captured values. Staged candidates
  -- assign geometry once through set_allocation. A locally hidden leaf is
  -- only a witness; a participating locally visible leaf under proven hidden
  -- ancestry may prepare intrinsic measurement, never Geometry/caret or native
  -- delivery. Original-root/container preflight still owns ancestor ABA proof.
  procedure prepare (item : in out Candidate);

  -- Unwrapped typography is prepared once. Named Form stages only compose
  -- captured intrinsic size with their complete constraints; no provider replay.
  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);

  function is_current_locked (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  -- Geometry preflight only, under the same uninterrupted root LCBS after
  -- Window has proved its published geometry epoch/configuration and topology.
  -- The receipt must belong to this exact boundary and its exact last successful
  -- publication. This does not authorize drawing/caret access or publication.
  function geometry_cache_current_locked
    (self : not null Text_Field_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     published_root_revision : not null access constant Interfaces.Unsigned_64)
    return Boolean;

  function cache_current_locked
    (self : not null Text_Field_Access) return Boolean;

  -- Once, off every caller LCBS, after successful whole-root publication and
  -- before settlement releases the widget hold. No hidden/stale cursor delivery.
  procedure complete_publication (item : in out Candidate);

  -- Independent owned releases are attempted once each. Any ambiguous failure
  -- keeps this candidate, its widget hold and the owner's factory lifetime.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);

private

  type Captured_Attributes is array
    (Positive range 1 .. Guiyom.Text_Input.MAX_PREEDIT_ATTRIBUTES)
    of Guiyom.Text_Input.Presentation;

  type Candidate is limited record
    widget          : Text_Field_Access := null;
    parent          : Guiyom.Widget.Widget_Access := null;
    boundary        : Guiyom.Widget.Widget_Access := null;
    generation      : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    boundary_input_revision : Interfaces.Unsigned_64 := 0;
    input_revision  : Interfaces.Unsigned_64 := 0;
    editor_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    activation_epoch : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    theme           : Guiyom.Theme.Definition;
    theme_revision  : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales          : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    font            : Guiyom.Fonts.Description;
    text            : Ada.Strings.Unbounded.Unbounded_String;
    placeholder     : Ada.Strings.Unbounded.Unbounded_String;
    preedit         : Ada.Strings.Unbounded.Unbounded_String;
    display_text    : Ada.Strings.Unbounded.Unbounded_String;
    cursor          : Natural := 0;
    anchor          : Natural := 0;
    replace_start   : Natural := 0;
    replace_end     : Natural := 0;
    preedit_cursor  : Natural := 0;
    preedit_anchor  : Natural := 0;
    attributes      : Captured_Attributes;
    attribute_count : Natural range 0 .. Guiyom.Text_Input.MAX_PREEDIT_ATTRIBUTES
      := 0;
    composing       : Boolean := False;
    visible         : Boolean := False;
    measurement_only : Boolean := False;
    complete_root_qualified : Boolean := False;
    local_visible   : Boolean := False;
    enabled         : Boolean := True;
    focused         : Boolean := False;
    focus_visible   : Boolean := False;
    cursor_visible  : Boolean := False;
    scroll_offset   : Guiyom.Coord := 0;
    border          : Guiyom.Widget.Border_Policy;
    allocation      : Guiyom.Rect := (others => 0);
    constraints     : Guiyom.Measure_Constraints;
    policy          : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    measurement     : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    factory         : Guiyom.Text_Layout_Factory.Factory_Access := null;
    layout          : Guiyom.Text_Layout.Layout_Access := null;
    placeholder_layout : Guiyom.Text_Layout.Layout_Access := null;
    presentation    : Presentation_Access := null;
    intrinsic_size  : Guiyom.Size := (0, 0);
    -- Copied under the same authority as semantic capture. Final preflight
    -- revalidates the numerical source as well as all ordinary captured inputs.
    reused_intrinsic : Intrinsic_Value;
    reused_text_height : Guiyom.Extent := 0;
    staged          : Boolean := False;
    measurement_attempted : Boolean := False;
    publication_attempted : Boolean := False;
    allocation_attempted : Boolean := False;
    allocation_ready : Boolean := False;
    captured        : Boolean := False;
    prepare_attempted : Boolean := False;
    prepared        : Boolean := False;
    published       : Boolean := False;
    completion_attempted : Boolean := False;
    settlement_started : Boolean := False;
    presentation_release_attempted : Boolean := False;
    presentation_release_failed : Boolean := False;
    layout_release_attempted : Boolean := False;
    layout_release_failed : Boolean := False;
    placeholder_release_attempted : Boolean := False;
    placeholder_release_failed : Boolean := False;
    hold_release_attempted : Boolean := False;
    hold_release_failed : Boolean := False;
  end record;

end Guiyom.Widget.Text_Field.Prepared;
