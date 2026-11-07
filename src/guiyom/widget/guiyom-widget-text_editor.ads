-- ============================================================================
-- guiyom-widget-text_editor.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Guiyom.Render_Commands;
with Guiyom.Events;
with Guiyom.Render_Resources;
with Guiyom.Session;
with Guiyom.Text_Document;
with Guiyom.Text_Input;
private with Guiyom.Text_Input.Composition_Storage;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;
with Interfaces;
private with Guiyom.Theme;
private with Guiyom.Protocol.Pointer_Capture;
private with Ada.Exceptions;
private with Ada.Real_Time;
private with Guiyom.Text_Layout_Provider;
with Guiyom.Session_Internals;
private with Cim;
private with Cim.C.Text;
private with Guiyom.Widget.Text_Input_Cim;
private with Guiyom.Widget.Window.Presentation;
private with Guiyom.Boundary_Lifetime;

-- Implementation-only Text_Editor work. The package remains outside the
-- first-release Ada SDK allowlist until the Text Editor contract is complete.
package Guiyom.Widget.Text_Editor is

  type Object is new Guiyom.Widget.Object with private;
  type Text_Editor_Access is access all Object;

  -- Internal Window-owned pending selection callback; not an SDK surface.
  -- The caller claimed this Editor's inline node before releasing Window LCBS.
  procedure resume_selection_presentation
    (widget : not null Guiyom.Widget.Widget_Access;
     window : not null Guiyom.Widget.Widget_Access;
     session : not null Guiyom.Session.Context_Access;
     lease : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary_settled : not null access Boolean;
     credit : not null access Boolean;
     cancelled : Boolean);

  type Viewport_Status is
    (Presented,
     Pending,
     Closed,
     Not_Ready,
     Invalid_Range,
     Invalid_UTF8,
     Resource_Limited,
     Io_Failure,
     Unsupported,
     Stale,
     Limit_Exceeded);

  -- The document must be open. The Widget retains one independent document Hold
  -- and may outlive the Context that admitted it.
  function create
    (document : Guiyom.Text_Document.Context;
     factory  : Guiyom.Text_Layout_Factory.Factory_Access := null)
  return Text_Editor_Access;

  -- Stages the bounded read-only viewport whose first semantic logical-line
  -- anchor is `first_line_start`. `vertical_residual` is the logical extent
  -- already scrolled through that first line and must remain inside its shaped
  -- line height. Current arranged width/height qualify viewport geometry;
  -- vertical staging preserves the shared row horizontal residual and representation.
  -- Source reads, UTF-8 validation, paragraph construction, and shaping execute
  -- outside Widget LCBS. Publication revalidates request, geometry, document,
  -- factory, Theme, and lifecycle authority under the exact LCBS boundary.
  -- At most ten viewport/caret stages may be admitted concurrently per Editor.
  -- Saturation returns Resource_Limited before issuing a replacement request.
  -- Logical destruction defers resource finalization until admitted stages
  -- settle; ambiguous cleanup retains its exact slot and supplying lifetimes.
  procedure set_viewport_anchor
    (self              : in out Object;
     first_line_start  : Guiyom.Text_Document.Offset;
     vertical_residual : Guiyom.Extent;
     result            : out Viewport_Status);

  -- Moves the committed viewport by a bounded number of logical lines. Positive
  -- values move toward document end and negative values toward byte zero; zero
  -- is a no-op. One request is limited to MAX_VIEWPORT_PARAGRAPHS lines. A
  -- movement that crosses an undiscovered extremely long line returns Pending
  -- after one bounded document-discovery opportunity. Repeating the same line
  -- count resumes that exact request; a different request replaces the pending
  -- navigation from the still-committed viewport. Successful movement resets
  -- the first-line pixel residual to zero. BOF/EOF are clamped without creating
  -- fake whole-document pixel geometry.
  procedure move_viewport_lines
    (self   : in out Object;
     lines  : Integer;
     result : out Viewport_Status);

  -- Maps one Widget-local logical coordinate onto the currently committed
  -- bounded shaping segment and publishes a caret position/geometry only when
  -- that exact viewport, document revision, factory, Theme, geometry, and
  -- lifecycle authority remain current. Source reads and the temporary Layout
  -- live outside Widget LCBS and share the bounded staging admission above.
  -- The operation neither scrolls nor creates selection.
  procedure place_caret_at
    (self   : in out Object;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord;
     result : out Viewport_Status);

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure on_key_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch);

  overriding procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access);

  overriding function preflight_focus_state_locked
    (self    : in out Object;
     focused : Boolean)
  return Boolean;

  overriding procedure settle_focus_effects
    (self    : in out Object;
     effects : in out Guiyom.Widget.Focus_Effects);

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects);

private

  -- Shared scalar layout semantics. The caller proves current Widget/root
  -- authority; these helpers neither read the document nor invoke Providers.
  function layout_intrinsic_locked
    (self : Object; text_scale_factor : Guiyom.Rational_Scale)
    return Guiyom.Measure_Result;
  procedure apply_layout_allocation_locked
    (self : in out Object; allocated_rect : Guiyom.Rect);

  function make_restage_cleanup_failure_for_test
    (self : in out Object) return Guiyom.Session_Internals.Blocking_Work_Item_Access;
  procedure release_restage_cleanup_failure_for_test
    (self : in out Object;
     item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     independent_cleanup : out Boolean);

  function request_wheel_async
    (self : in out Object;
     session : not null Guiyom.Session.Context_Access;
     amount : Integer;
     unit : Guiyom.Events.Scroll_Unit := Guiyom.Events.Scroll_Lines;
     horizontal_amount : Integer := 0)
  return Boolean;

  function prepare_distance_work_for_test
    (self : in out Object;
     amount : Integer;
     horizontal : Integer := 0)
  return Guiyom.Session_Internals.Blocking_Work_Item_Access;
  procedure dispose_distance_work_for_test
    (item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access);

  overriding procedure on_mouse_wheel
    (self : in out Object;
     ev : access constant Guiyom.Events.Event);

  -- Shared private admission path for native input and deterministic tests.
  -- Session transfer precedes exact logical request/gesture publication.
  procedure request_caret_work_async
    (self     : in out Object;
     session  : not null Guiyom.Session.Context_Access;
     x        : Guiyom.Coord;
     y        : Guiyom.Coord;
     key      : Guiyom.Events.Standard_Key;
     accepted : out Boolean;
     extend_selection : Boolean := False;
     pointer_origin : Guiyom.Widget.Pointer_Context :=
       Guiyom.Widget.NO_POINTER_CONTEXT;
     drag_press : Boolean := False;
     drag_continue : Boolean := False;
     auto_scroll : Boolean := False);

  procedure request_caret_async
    (self    : in out Object;
     session  : not null Guiyom.Session.Context_Access;
     x        : Guiyom.Coord;
     y        : Guiyom.Coord;
     accepted : out Boolean);

  procedure request_caret_key_async
    (self     : in out Object;
     session  : not null Guiyom.Session.Context_Access;
     key      : Guiyom.Events.Standard_Key;
     accepted : out Boolean;
     extend_selection : Boolean := False);

  -- Pre-stages one presentation-neutral semantic text window from the document.
  -- Source I/O runs only on the Session blocking-work path; publication is
  -- generation- and document-revision-checked under Widget LCBS. Input revision
  -- and activation remain separate Text_Editor authority for the later Cim
  -- adapter and are deliberately not synthesized here.
  procedure request_input_window_async
    (self     : in out Object;
     session  : not null Guiyom.Session.Context_Access;
     selection : Guiyom.Text_Input.Selection;
     accepted : out Boolean);

  procedure request_current_input_window_async (self : in out Object);

  procedure capture_text_snapshot_internal
    (self          : in out Object;
     require_focus : Boolean;
     snapshot      : out Guiyom.Text_Input.Snapshot;
     status        : out Guiyom.Text_Input.Status);

  function accept_generated_text
    (self : in out Object;
     text : String) return Boolean;

  function build_cim_key_event
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent;

  procedure apply_cim_text_transaction
    (self        : in out Object;
     transaction : Cim.C.Text.Transaction_Access;
     status      : out Cim.C.Text.Status);

  procedure capture_cim_text_snapshot
    (self     : in out Object;
     snapshot : Cim.C.Text.Snapshot_Access;
     status   : out Cim.C.Text.Status);

  procedure apply_text_transaction_internal
    (self          : in out Object;
     transaction   : Guiyom.Text_Input.Transaction;
     require_focus : Boolean;
     status        : out Guiyom.Text_Input.Status);

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);

  overriding procedure on_button_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_button_release
    (self : in out Object; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  subtype Generation is Interfaces.Unsigned_64;
  INITIAL_GENERATION : constant Generation := 1;
  NO_GENERATION      : constant Generation := 0;

  -- TE-PC4 leaves the document 1 MiB read limit as the hard aggregate text
  -- ceiling. One shaping segment is intentionally smaller: 64 KiB, with three
  -- bytes reserved in the nominal grid for forward UTF-8 boundary correction.
  MAX_SEGMENT_BYTE_COUNT : constant := 65_536;
  MAX_UTF8_FORWARD_CORRECTION : constant := 3;
  MAX_SEGMENT_BYTES : constant Guiyom.Text_Document.Offset :=
    Guiyom.Text_Document.Offset(MAX_SEGMENT_BYTE_COUNT);
  SEGMENT_STRIDE : constant Guiyom.Text_Document.Offset :=
    Guiyom.Text_Document.Offset
      (MAX_SEGMENT_BYTE_COUNT - MAX_UTF8_FORWARD_CORRECTION);
  SEGMENT_READ_QUANTUM : constant Guiyom.Text_Document.Offset :=
    Guiyom.Text_Document.Offset(4_096);
  LINE_DISCOVERY_READ_QUANTUM : constant Guiyom.Text_Document.Offset :=
    Guiyom.Text_Document.Offset(4_096);

  MAX_VIEWPORT_PARAGRAPHS : constant Positive :=
    Guiyom.Text_Document.MAX_LINE_ANCHORS;
  MAX_VIEWPORT_STAGED_BYTES : constant Guiyom.Text_Document.Offset :=
    Guiyom.Text_Document.MAX_READ_BYTES;
  MAX_VIEWPORT_DISCOVERY_BYTES : constant Guiyom.Text_Document.Offset :=
    Guiyom.Text_Document.MAX_READ_BYTES;

  -- Read quanta limit one I/O call, not aggregate work. Count discarded
  -- promotion passes too: fixed policy keeps hostile lines from monopolizing
  -- the existing workers. Memory admission remains independently 1 MiB / 256
  -- paragraphs / 4096 spans. Reconsider a public choice only for demonstrated
  -- usage needs with owned continuation, cancellation and progress semantics.
  MAX_PLACEMENT_READ_BYTES : constant Guiyom.Text_Document.Offset :=
    Guiyom.Text_Document.Offset'(4_194_304);
  MAX_PLACEMENT_LAYOUTS : constant Positive := 2 * MAX_VIEWPORT_PARAGRAPHS;
  MAX_CARET_DISCOVERY_CALLS : constant Positive := 256;
  type Placement_Budget is record
    read_bytes : aliased Guiyom.Text_Document.Offset := MAX_PLACEMENT_READ_BYTES;
    layouts : aliased Natural := MAX_PLACEMENT_LAYOUTS;
    discovery_calls : Natural := MAX_CARET_DISCOVERY_CALLS;
  end record;


  -- Document coordinates are authoritative only when document_mapping_valid is
  -- True. Projected coordinates are presentation-local and must never be fed
  -- back into Text_Document or Text_Input semantic operations as document offsets.
  type Viewport_Line_State is record
    line_start    : Guiyom.Text_Document.Offset := 0;
    segment_start : Guiyom.Text_Document.Offset := 0;
    segment_end   : Guiyom.Text_Document.Offset := 0;
    projected_line_start    : Guiyom.Text_Input.Offset := 0;
    projected_segment_start : Guiyom.Text_Input.Offset := 0;
    projected_segment_end   : Guiyom.Text_Input.Offset := 0;
    document_mapping_valid  : Boolean := True;
    -- Source-order cells use measured integer widths as an Editor placement
    -- policy, not an ink envelope or a whole-line shaping/advance guarantee.
    x             : Guiyom.Coord := 0;
    width         : Guiyom.Extent := 0;
    row_end       : Boolean := False;
    y             : Guiyom.Coord := 0;
    height        : Guiyom.Extent := 0;
    selection_first_span : Natural := 0;
    selection_span_count : Natural := 0;
  end record;

  type Viewport_Line_Array is
    array (1 .. MAX_VIEWPORT_PARAGRAPHS) of Viewport_Line_State;

  -- Derived composition/selection presentation is bounded independently of transaction
  -- input. Geometry is staged outside Widget LCBS and published with the same
  -- viewport generation as its paragraph resources.
  MAX_VIEWPORT_PRESENTATION_SPANS : constant Positive := 4_096;

  type Viewport_Presentation_Kind is
    (Composition_Highlight, Composition_Underline, Committed_Selection, Selected_Line_Break);

  -- Selection/LF x is paragraph-local and uses the paragraph's cell origin.
  -- Composition x already includes that cell origin (unscrolled row-local).
  -- All y values are Widget-local. Composition consumers subtract H once.
  type Viewport_Presentation_Span is record
    kind        : Viewport_Presentation_Kind := Composition_Highlight;
    x           : Guiyom.Coord := 0;
    y           : Guiyom.Coord := 0;
    width       : Guiyom.Extent := 0;
    line_height : Guiyom.Extent := 0;
    color       : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
  end record;

  package Viewport_Presentation_Span_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Viewport_Presentation_Span);

  -- Derived geometry provenance only; input_selection remains authoritative.
  -- The full fingerprint also prevents input-revision restart from reviving
  -- geometry prepared for a different selection.
  type Selection_Presentation_State is record
    valid : Boolean := False;
    input_revision : Guiyom.Text_Input.Revision := Guiyom.Text_Input.NO_REVISION;
    document_revision : Guiyom.Text_Document.Revision := Guiyom.Text_Document.NO_REVISION;
    source_selection : Guiyom.Text_Input.Selection := (0, 0);
    background : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    foreground : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
  end record;

  -- Derived composition x is unscrolled row-local; y is Widget-local.
  type Composition_Caret_State is record
    valid       : Boolean := False;
    x           : Guiyom.Coord := 0;
    y           : Guiyom.Coord := 0;
    line_height : Guiyom.Extent := 0;
    color       : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
  end record;

  -- Visual vertical intent is independent of the derived viewport caret. Its
  -- x is unscrolled row geometry, independent of the shared horizontal
  -- residual. Provenance uses existing authority and contains no document offset.
  type Vertical_Goal_State is record
    valid : Boolean := False;
    x : Guiyom.Coord := 0;
    document_revision : Guiyom.Text_Document.Revision := Guiyom.Text_Document.NO_REVISION;
    input_revision : Guiyom.Text_Input.Revision := Guiyom.Text_Input.NO_REVISION;
    factory_generation : Generation := NO_GENERATION;
    theme_generation : Generation := NO_GENERATION;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    text_scale : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
    boundary : Guiyom.Widget.Widget_Access := null;
  end record;

  -- Published ordinary caret geometry is Widget-local on both axes.
  type Caret_State is record
    valid                : Boolean := False;
    position             : Guiyom.Text_Document.Offset := 0;
    affinity             : Guiyom.Text_Layout.Text_Affinity :=
      Guiyom.Text_Layout.Downstream;
    x                    : Guiyom.Coord := 0;
    y                    : Guiyom.Coord := 0;
    height               : Guiyom.Extent := 0;
    color                : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    request_generation   : Generation := NO_GENERATION;
    published_generation : Generation := NO_GENERATION;
    document_revision    : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
  end record;

  -- Concrete editor publication remains LCBS-owned. The shared storage type
  -- lets caller-owned focus tickets move exact retired resources off-lock.
  subtype Composition_State is Guiyom.Text_Input.Composition_Storage.State;
  subtype Composition_State_Access is
    Guiyom.Text_Input.Composition_Storage.State_Access;

  type Caret_Input_Authority is record
    captured : Boolean := False;
    focused : Boolean := False;
    activation : Guiyom.Text_Input.Activation_Epoch := Guiyom.Text_Input.NO_ACTIVATION;
    revision : Guiyom.Text_Input.Revision := Guiyom.Text_Input.NO_REVISION;
    selection : Guiyom.Text_Input.Selection;
  end record;
  NO_CARET_AUTHORITY : constant Caret_Input_Authority := (others => <>);

  -- An edge move publishes its semantic selection and viewport together.
  -- The accepted input authority and source geometry remain immutable while
  -- bounded discovery progresses through the Session continuation owner.
  type Caret_Reveal_Mode is
    (Reveal_Visual_Goal, Reveal_Exact_Offset, Reveal_Viewport_Bottom,
     Reveal_Viewport_Point);

  type Caret_Reveal_Intent is record
    enabled : Boolean := False;
    require_geometry : Boolean := True;
    pointer_request : Boolean := False;
    horizontal_reveal : Boolean := False;
    request_id : Generation := NO_GENERATION;
    authority : Caret_Input_Authority;
    -- Unscrolled row-local x; point mode resolves it after panning.
    goal_x : Guiyom.Coord := 0;
    -- Viewport-point reveal resolves this Widget-local point after panning.
    point_x : Guiyom.Coord := 0;
    point_y : Guiyom.Coord := 0;
    mode : Caret_Reveal_Mode := Reveal_Visual_Goal;
    target_offset : Guiyom.Text_Document.Offset := 0;
    extend_selection : Boolean := False;
    target_line_known : Boolean := False;
    target_line_start : Guiyom.Text_Document.Offset := 0;
    affinity_known : Boolean := False;
    target_affinity : Guiyom.Text_Layout.Text_Affinity := Guiyom.Text_Layout.Downstream;
    retain_vertical_goal : Boolean := False;
  end record;

  type Viewport_Stage_Requirements is record
    require_published_provenance : Boolean := False;
    require_input_provenance     : Boolean := False;
    require_measurement_provenance : Boolean := False;
    input_authority : Caret_Input_Authority;
    input_boundary_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    factory_generation : Generation := NO_GENERATION;
    theme_generation : Generation := NO_GENERATION;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    text_scale : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
    boundary : Guiyom.Widget.Widget_Access := null;
    published_generation         : Generation := NO_GENERATION;
    request_generation           : Generation := NO_GENERATION;
    document_revision            : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    viewport_width : Guiyom.Extent := 0;
    horizontal_residual : Guiyom.Extent := 0;
    complete_rows : Boolean := False;
    viewport_height              : Guiyom.Extent := 0;
    input_revision               : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    composition                  : Composition_State_Access := null;
    reveal : Caret_Reveal_Intent;
    horizontal_distance : Guiyom.Coord := 0;
  end record;

  NO_VIEWPORT_STAGE_REQUIREMENTS : constant Viewport_Stage_Requirements :=
    (others => <>);

  -- A settled gesture keeps only bounded value provenance. The optional
  -- work link borrows the Session-owned item under the editor LCBS boundary.
  type Pointer_Drag_State is record
    claim : Guiyom.Protocol.Pointer_Capture.Claim :=
      Guiyom.Protocol.Pointer_Capture.NO_CLAIM;
    established : Boolean := False;
    x, y : Guiyom.Coord := 0;
    next_at : Ada.Real_Time.Time := Ada.Real_Time.Time_Last;
    requirements : Viewport_Stage_Requirements;
    work : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
  end record;

  type Projection_Source_Kind is
    (Committed_Text, Composition_Text);

  type Projection_Span is record
    kind            : Projection_Source_Kind := Committed_Text;
    projected_start : Guiyom.Text_Input.Offset := 0;
    projected_end   : Guiyom.Text_Input.Offset := 0;
    source_start    : Guiyom.Text_Input.Offset := 0;
    source_end      : Guiyom.Text_Input.Offset := 0;
  end record;

  type Projection_Span_Array is array (1 .. 3) of Projection_Span;

  type Composition_Projection is record
    active           : Boolean := False;
    span_count       : Natural range 0 .. 3 := 0;
    projected_extent : Guiyom.Text_Input.Offset := 0;
    spans            : Projection_Span_Array;
  end record;

  procedure build_composition_projection
    (document_extent : Guiyom.Text_Input.Offset;
     composition     : Guiyom.Text_Input.Composition;
     projection      : out Composition_Projection;
     status          : out Guiyom.Text_Input.Status);

  procedure read_composition_projection
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     composition       : Guiyom.Text_Input.Composition;
     projection        : Composition_Projection;
     projected_start   : Guiyom.Text_Input.Offset;
     requested_bytes   : Guiyom.Text_Input.Offset;
     text              : out Ada.Strings.Unbounded.Unbounded_String;
     next_projected    : out Guiyom.Text_Input.Offset;
     complete          : out Boolean;
     result            : out Viewport_Status);

  type Input_Window_State is record
    valid              : Boolean := False;
    text               : Ada.Strings.Unbounded.Unbounded_String;
    text_start         : Guiyom.Text_Document.Offset := 0;
    document_extent    : Guiyom.Text_Document.Offset := 0;
    selection          : Guiyom.Text_Input.Selection;
    document_revision  : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    request_generation : Generation := NO_GENERATION;
  end record;

  -- Staging is bounded independently of caller thread count. Slots retain
  -- uncertain ownership and the call's Widget barrier after stack unwinding.
  -- Inline storage avoids per-keystroke allocation and bounds admission itself.
  MAX_STAGING_OWNERS : constant Positive := 10;
  type Staging_Owner is limited record
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    provider_acquired : Boolean := False;
    layout : aliased Guiyom.Text_Layout.Layout_Access := null;
    uncertain : Boolean := False;
    primary_failure : Ada.Exceptions.Exception_Occurrence;
    cleanup_failure : Ada.Exceptions.Exception_Occurrence;
    cleanup_failure_recorded : Boolean := False;
    document : Guiyom.Text_Document.Hold;
    resource : Guiyom.Render_Resources.Paragraph_Reference;
    resources : Guiyom.Render_Resources.Paragraph_Reference_List;
    composition : Composition_State_Access := null;
    composition_uncertain : Boolean := False;
    composition_release_fault_for_test : Natural range 0 .. 2 := 0;
    composition_release_attempts_for_test : Natural := 0;
  end record;
  type Staging_Owner_Access is access all Staging_Owner;
  type Staging_Slot is record
    owner : aliased Staging_Owner;
    occupied : Boolean := False;
    quarantined : Boolean := False;
  end record;
  type Staging_Slot_Array is array (1 .. MAX_STAGING_OWNERS) of Staging_Slot;

  type Wheel_Phase is (Wheel_Idle, Wheel_Reserving, Wheel_Active);
  subtype Wheel_Delta_Count is Long_Long_Integer range
    -Long_Long_Integer(Integer'Last) .. Long_Long_Integer(Integer'Last);
  pragma Compile_Time_Error
    (Long_Long_Integer(Integer'Last) >
       Long_Long_Integer(Guiyom.Coord'Last / Guiyom.DEFAULT_SCROLL_STEP),
     "Wheel aggregate does not fit logical tick distance");
  type Wheel_State is record
    phase : Wheel_Phase := Wheel_Idle;
    request_id : Generation := NO_GENERATION;
    remaining_y : Wheel_Delta_Count := 0;
    remaining_x : Wheel_Delta_Count := 0;
    direction_x : Integer range -1 .. 1 := 0;
    direction_y : Integer range -1 .. 1 := 0;
    unit : Guiyom.Events.Scroll_Unit := Guiyom.Events.Scroll_Lines;
    origin_request_generation : Generation := NO_GENERATION;
    origin_published_generation : Generation := NO_GENERATION;
    last_status : Viewport_Status := Not_Ready;
  end record;

  type Distance_Phase_Kind is (Consume_Distance, Discover_Adjacent, Measure_Adjacent);

  type Navigation_State is record
    owner_generation : Generation := NO_GENERATION;
    unit : Guiyom.Events.Scroll_Unit := Guiyom.Events.Scroll_Lines;
    distance_phase : Distance_Phase_Kind := Consume_Distance;
    remaining_distance : Natural := 0;
    consumed_distance : Natural := 0;
    distance_complete : Boolean := False;
    target_residual : Guiyom.Extent := 0;
    target_height : Guiyom.Extent := 0;
    target_segment_end : Guiyom.Text_Document.Offset := 0;
    origin_factory_generation : Generation := NO_GENERATION;
    origin_theme_generation : Generation := NO_GENERATION;
    origin_theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    origin_text_scale : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
    origin_boundary : Guiyom.Widget.Widget_Access := null;
    active                        : Boolean := False;
    in_flight                     : Boolean := False;
    requested_delta               : Integer := 0;
    origin_request_generation     : Generation := NO_GENERATION;
    origin_published_generation   : Generation := NO_GENERATION;
    origin_document_revision      : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    origin_viewport_width : Guiyom.Extent := 0;
    origin_horizontal_residual : Guiyom.Extent := 0;
    origin_complete_rows : Boolean := False;
    origin_viewport_height        : Guiyom.Extent := 0;
    target_line_start             : Guiyom.Text_Document.Offset := 0;
    search_cursor                 : Guiyom.Text_Document.Offset := 0;
    remaining_lines               : Natural := 0;
    moved_lines                   : Natural := 0;
  end record;

  type Viewport_Restage_Seed is tagged record
    valid : Boolean := False;
    anchor_hint : Guiyom.Text_Document.Offset := 0;
    vertical_residual : Guiyom.Extent := 0;
    request_generation : Generation := NO_GENERATION;
    viewport_width : Guiyom.Extent := 0;
    horizontal_residual : Guiyom.Extent := 0;
    complete_rows : Boolean := False;
    viewport_height : Guiyom.Extent := 0;
    expected_document_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    input_revision : Guiyom.Text_Input.Revision := Guiyom.Text_Input.NO_REVISION;
    authority : Caret_Input_Authority;
    boundary : Guiyom.Widget.Widget_Access := null;
    boundary_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    factory_generation : Generation := NO_GENERATION;
    theme_generation : Generation := NO_GENERATION;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    text_scale : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
    -- A valid seed with no stage is unresolved scalar demand, with no composition pointer.
    -- A captured pointer is borrowed only from this seed's existing stage.
    composition : Composition_State_Access := null;
    stage : aliased Staging_Owner_Access := null;
    boundary_settled : aliased Boolean := True;
  end record;

  type Object is new Guiyom.Widget.Object with record
    pending_restage : aliased Guiyom.Widget.Window.Presentation.Selection_Restage_Node;
    pending_restage_seed : Viewport_Restage_Seed;
    pause_stage_emitter_for_test : Boolean := False with Atomic;
    stage_emitter_paused_for_test : Boolean := False with Atomic;
    pause_stage_settlement_for_test : Boolean := False with Atomic;
    stage_settlement_paused_for_test : Boolean := False with Atomic;
    pause_initial_restage_reserve_for_test : Boolean := False with Atomic;
    initial_restage_reserve_paused_for_test : Boolean := False with Atomic;
    pause_initial_restage_submit_for_test : Boolean := False with Atomic;
    initial_restage_submit_paused_for_test : Boolean := False with Atomic;
    pause_restage_offer_for_test : Boolean := False with Atomic;
    restage_offer_paused_for_test : Boolean := False with Atomic;
    -- Bounded observation of the last attempted owner/admission result.
    restage_admission_status : Viewport_Status := Not_Ready;
    pause_restage_claim_for_test : Boolean := False with Atomic;
    restage_claim_paused_for_test : Boolean := False with Atomic;
    pause_restage_submit_for_test : Boolean := False with Atomic;
    restage_submit_paused_for_test : Boolean := False with Atomic;
    fail_restage_allocation_for_test : Boolean := False with Atomic;
    fail_seed_release_for_test : Natural range 0 .. 2 := 0 with Atomic;
    fail_restage_tail_for_test : Boolean := False with Atomic;
    document_hold : Guiyom.Text_Document.Hold;
    staging_slots : Staging_Slot_Array;
    staging_faulted : Boolean := False;
    staging_waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;

    -- Scalar evidence only. Parent Box publication/mode stamps provide cache
    -- authority; these values do not own viewport resources or grant reuse.
    prepared_layout_intrinsic : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    prepared_layout_measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));

    layout_factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    factory_generation : Generation := INITIAL_GENERATION;
    theme_generation   : Generation := INITIAL_GENERATION;
    request_generation       : Generation := NO_GENERATION;
    caret_issue_generation          : Generation := NO_GENERATION;
    caret_retired_generation        : Generation := NO_GENERATION;
    caret_request_generation        : Generation := NO_GENERATION;
    async_caret_generation          : Generation := NO_GENERATION;
    pointer_caret_generation        : Generation := NO_GENERATION;
    pointer_retired_generation      : Generation := NO_GENERATION;
    pointer_drag : Pointer_Drag_State;
    keyboard_caret_generation       : Generation := NO_GENERATION;
    input_window_issue_generation   : Generation := NO_GENERATION;
    input_window_request_generation : Generation := NO_GENERATION;

    input_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.INITIAL_REVISION;
    input_document_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    activation_epoch : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    next_activation_epoch : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.INITIAL_ACTIVATION;
    input_selection : Guiyom.Text_Input.Selection := (0, 0);
    composition     : Composition_State_Access := null;

    cim_context : Guiyom.Widget.Text_Input_Cim.Context;
    cim_cursor_rect_pending : Boolean := False;
    cim_provider_state : Guiyom.Widget.Text_Input_Provider_State
                       := Guiyom.Widget.Provider_Unreserved;

    -- One shared translation and bounded representation, committed together.
    -- Complete rows retain every segment, without cell-local clipping. Only a
    -- successful H=0 keyboard prefix candidate exits; failure preserves both.
    viewport_width : Guiyom.Extent := 0;
    horizontal_residual : Guiyom.Extent := 0;
    complete_rows : Boolean := False;
    viewport_height : Guiyom.Extent := 0;
    requested_first_line_start  : Guiyom.Text_Document.Offset := 0;
    requested_vertical_residual : Guiyom.Extent := 0;

    paragraph_resources : Guiyom.Render_Resources.Paragraph_Reference_List;
    published_lines     : Viewport_Line_Array;
    published_line_count : Natural := 0;
    published_staged_bytes : Guiyom.Text_Document.Offset := 0;
    published_presentation_spans :
      Viewport_Presentation_Span_Vectors.Vector;
    published_composition_caret : Composition_Caret_State;
    published_selection : Selection_Presentation_State;

    published_generation : Generation := NO_GENERATION;
    published_factory_generation : Generation := NO_GENERATION;
    published_theme_generation   : Generation := NO_GENERATION;
    published_text_scale_factor  : Guiyom.Rational_Scale :=
      Guiyom.UNIT_SCALE;
    published_document_revision  : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    published_input_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    -- While an exact current semantic revision has an admitted replacement
    -- stage in flight, the last complete frame may remain drawable until the
    -- atomic replacement publishes. Failure revokes its document provenance.
    presentation_transition_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    published_projection_active : Boolean := False;
    published_first_line_start  : Guiyom.Text_Document.Offset := 0;
    published_vertical_residual : Guiyom.Extent := 0;
    published_viewport_width : Guiyom.Extent := 0;
    published_viewport_height   : Guiyom.Extent := 0;

    navigation   : Navigation_State;
    wheel : Wheel_State;
    wheel_issue_generation : Generation := NO_GENERATION;
    caret        : Caret_State;
    vertical_goal : Vertical_Goal_State;
    input_window : Input_Window_State;

    -- Narrow deterministic seams used only by Text_Editor.Tester.
    pause_distance_publication_for_test : Boolean := False;
    pragma Atomic (pause_distance_publication_for_test);
    distance_publication_paused_for_test : Boolean := False;
    pragma Atomic (distance_publication_paused_for_test);

    pause_wheel_completion_for_test : Boolean := False;
    pragma Atomic (pause_wheel_completion_for_test);
    wheel_completion_paused_for_test : Boolean := False;
    pragma Atomic (wheel_completion_paused_for_test);

    pause_drag_retirement_for_test : Boolean := False;
    pragma Atomic (pause_drag_retirement_for_test);
    drag_retirement_paused_for_test : Boolean := False;
    pragma Atomic (drag_retirement_paused_for_test);

    filter_caret_admission_pause_for_test : Boolean := False;
    pragma Atomic (filter_caret_admission_pause_for_test);
    caret_admission_pause_x_for_test : Guiyom.Coord := 0;
    pragma Atomic (caret_admission_pause_x_for_test);
    pause_caret_admission_for_test : Boolean := False;
    pragma Atomic (pause_caret_admission_for_test);
    caret_admission_paused_for_test : Boolean := False;
    pragma Atomic (caret_admission_paused_for_test);

    pause_drag_placement_for_test : Boolean := False;
    pragma Atomic (pause_drag_placement_for_test);
    drag_placement_paused_for_test : Boolean := False;
    pragma Atomic (drag_placement_paused_for_test);

    pause_caret_staging_for_test : Boolean := False;
    pragma Atomic (pause_caret_staging_for_test);
    caret_staging_paused_for_test : Boolean := False;
    pragma Atomic (caret_staging_paused_for_test);

    pause_viewport_staging_for_test : Boolean := False;
    pragma Atomic (pause_viewport_staging_for_test);
    -- Latched test observation: only the next explicit pause arm clears it.
    -- Concurrent older staging cleanup must not revoke a witnessed pause.
    viewport_staging_paused_for_test : Boolean := False;
    pragma Atomic (viewport_staging_paused_for_test);

    pause_input_window_staging_for_test : Boolean := False;
    pragma Atomic (pause_input_window_staging_for_test);
    input_window_staging_paused_for_test : Boolean := False;
    pragma Atomic (input_window_staging_paused_for_test);
  end record;

  procedure reserve_staging
    (self : in out Object; owner_ref : not null access Staging_Owner_Access;
     result : out Viewport_Status);

  procedure finish_staging
    (self : in out Object; owner_ref : not null access Staging_Owner_Access;
     boundary_settled : access Boolean := null);
  function seed_boundary_fence_for_test (self : in out Object) return Boolean;

  function vertical_goal_is_current_locked
    (self : Object; boundary : Guiyom.Widget.Widget_Access;
     theme_revision : Guiyom.Theme.Revision;
     text_scale : Guiyom.Rational_Scale) return Boolean;

  procedure resolve_segment_bounds
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     document_extent   : Guiyom.Text_Document.Offset;
     line_start        : Guiyom.Text_Document.Offset;
     horizontal_anchor : Guiyom.Text_Document.Offset;
     segment_start     : out Guiyom.Text_Document.Offset;
     segment_end       : out Guiyom.Text_Document.Offset;
     result            : out Viewport_Status);

  overriding procedure on_pointer_repeat_tick
    (self : in out Object; context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_temporal_detached_locked (self : in out Object);

  overriding procedure invalidate_theme_cache_locked (self : in out Object);
  overriding function owned_resources_ready_for_finalize (self : in out Object) return Boolean;
  overriding procedure on_finalize_owned_resources (self : in out Object);

end Guiyom.Widget.Text_Editor;
