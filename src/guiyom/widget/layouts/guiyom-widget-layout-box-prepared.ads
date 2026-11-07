-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Ada.Containers.Vectors;
private with Guiyom.Widget.Label.Prepared;
private with Guiyom.Widget.Hyperlink.Prepared;
private with Guiyom.Widget.Image_Button.Prepared;
private with Guiyom.Widget.Image.Prepared;
private with Guiyom.Widget.Scroll_Bar.Prepared;
private with Guiyom.Widget.Progress_Bar.Prepared;
private with Guiyom.Widget.Switch.Prepared;
private with Guiyom.Widget.Button.Prepared;
private with Guiyom.Widget.Drag_Surface.Prepared;
private with Guiyom.Widget.Frame.Prepared;
private with Guiyom.Widget.Expander.Prepared;
private with Guiyom.Widget.Tab_View.Prepared;
private with Guiyom.Widget.Check_Box.Prepared;
private with Guiyom.Widget.Radio_Button.Prepared;
private with Guiyom.Widget.Combo_Box.Prepared;
private with Guiyom.Widget.Text_Field.Prepared;
private with Guiyom.Widget.Text_Editor.Prepared;
private with Guiyom.Widget.Layout.Box.Planning;
private with Guiyom.Widget.Layout.Grid.Prepared;
private with Guiyom.Widget.Layout.Stack.Prepared;
private with Guiyom.Widget.Layout.Flow.Prepared;
private with Guiyom.Widget.Split_Pane.Prepared;
private with Guiyom.Widget.Menu_Item_View.Prepared;
private with Guiyom.Widget.Menu_View.Prepared;

-- Internal, bounded composite. Direct Window and Form-owned Boxes retain
-- exact Frame/Label and immediate Row/Column candidates. Only the directly
-- Window-owned Box also admits a visible Frame -> Row/Column child with
-- one additional exclusive Box candidate, or an exact 2x3 Button Grid child.
-- Form-owned and nested Box stages cannot own these deeper children. The Window retains the original
-- root boundary until each uniquely owned resource/Widget hold has settled.
package Guiyom.Widget.Layout.Box.Prepared is
  -- Closed Menu_View-owned exact Column publication bridge. Caller holds the
  -- original root and proves both nodes and all rows current on that boundary.
  -- No child owner, layout solver, allocation, callback or authority acquisition.
  -- Begin before the first Menu child write; claim only after complete Menu,
  -- Column and row publication. Both Box mode caches remain invalid.
  procedure begin_menu_column_publication_locked
    (self : not null Box_Access; owner : not null Guiyom.Widget.Widget_Access);
  procedure claim_menu_column_publication_locked
    (self : not null Box_Access; owner : not null Guiyom.Widget.Widget_Access);
  function menu_column_publication_current_locked
    (self : not null Box_Access; owner : not null Guiyom.Widget.Widget_Access)
    return Boolean;
  -- Call only after fresh row membership and authority, before private row use.
  function menu_column_row_current_locked
    (self : not null Box_Access; index : Positive;
     row : not null Guiyom.Widget.Widget_Access) return Boolean;

  -- Local candidate arity is independent of the whole-root census budget.
  -- Caller has proved this Box current under the original root boundary.
  -- This scalar check grants no child topology or ownership capability.
  function child_count_supported_locked
    (self : not null Box_Access) return Boolean;

  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;
  -- Closed ten-child Menus page, including its exact three-row preview.
  -- Caller proves complete original-root authority before this shape query.
  function menu_page_shape_locked (self : not null Box_Access) return Boolean;

  -- Bounded Window-owned Menu/Row/sidebar-shell/Stack shape.
  function menu_main_area_shape_locked (self : not null Box_Access)
    return Boolean;
  -- This merely proves exact nested tags and positions. Window independently
  -- checks Scroll_Bar's live lease against the Viewport's vertical Context.
  function menu_sidebar_scroll_shape_locked (self : not null Box_Access)
    return Boolean;
  -- Exact eight-sibling Progress page, no Context authority. Hidden page
  -- roots are allowed only when an enclosing Stack explicitly requests it.
  function progress_scroll_page_shape_locked
    (self : not null Box_Access; allow_hidden : Boolean := False)
    return Boolean;
  -- Known page shape only; Window separately proves the actual Bar lease.
  function page_scroll_row_locked (self : not null Box_Access)
    return Guiyom.Widget.Widget_Access;
  -- Existing closed shallow capability, including empty content. Caller proves
  -- complete current subtree authority under the original root LCBS first.
  -- No nested Box/FrameBox, new family or page admission is enabled here.
  function shallow_content_topology_supported_locked
    (self : not null Box_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     complete_root_qualified : Boolean := False) return Boolean;
  -- Complete original-root proof precedes all page reads, including hidden
  -- pages. Only exact shallow Columns belong to this directed Tab route.
  function tab_content_topology_supported_locked
    (self, boundary : not null Guiyom.Widget.Widget_Access;
     complete_root_qualified : Boolean := False) return Boolean;
  -- Exact Frame-owned scalar Editor island; complete root proof precedes reads.
  function text_editor_content_shape_locked
    (self : not null Box_Access) return Boolean;
  function flat_labels_shape_locked
    (column : not null Guiyom.Widget.Widget_Access) return Boolean;
  function scroll_content_measurement_cache_current_locked
    (self : not null Box_Access;
     viewport, boundary : not null Guiyom.Widget.Widget_Access;
     allow_generic_content : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_expander : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
    return Boolean;
  -- Capture callers hold the original root LCBS continuously and have freshly
  -- admitted the complete bounded tree, including inactive descendants. Each
  -- direct child additionally proves that exact boundary before private reads;
  -- a retained lifetime alone is not logical authority. The enclosing root
  -- lease excludes final-unlock/reclamation during nested capture cleanup.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Box_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     orientation : Orientation_Kind;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     allow_menu_sidebar_scroll : Boolean := False;
     allow_progress_scroll : Boolean := False;
     allow_stack_scroll : Boolean := False);
  -- A Scroll_Viewport under the same Window boundary owns this Box as its
  -- direct content, including exact Form/Grid/Stack/Split siblings. Stage its
  -- intrinsic measure now, and defer its actual allocation until the Scroll
  -- candidate derives its content rectangle from both axes.
  -- Generic opt-in is separate from the special selected families. Its
  -- direct Expander grant requires settled endpoints and shallow content,
  -- including collapsed or locally inactive descendants.
  -- allow_external_form requires the enclosing View's complete flat Form
  -- qualification and exclusive Form owner. This Box only retains the direct
  -- Widget slot and copied scalars; nested/Stack wrappers keep it False.
  -- Caller proves the complete current subtree on the original root first.
  procedure capture_scroll_content_locked
    (item : in out Candidate;
     self : not null Box_Access;
     viewport, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     allow_direct_expander : Boolean := False;
     measurement_only : Boolean := False;
     allow_generic_content : Boolean := False;
     allow_external_form : Boolean := False);
  -- complete_root_qualified forwards only the existing Field ancestry scope.
  -- It requires the complete actual original-root tree proof, not merely this
  -- Box subtree. Default callers retain the four-ancestor Field limit. No
  -- owner, topology allowance, participation or root budget is added.
  -- Bounded exact builtin Column page with one nested Row/Column level.
  -- allow_page_scroll also admits an exact direct Stack Row(View, Bar) page,
  -- with locally visible children even when the Row itself is hidden. Window
  -- separately proves generic View content and the exact vertical axis lease;
  -- this Box owns only the Row/Bar and borrowed View scalar bridge.
  -- Caller holds the original root LCBS and has proved the complete current
  -- subtree's authority/factory/revisions before any borrowed logical read.
  -- Inactive descendants still require capability. The optional existing
  -- known Scroll bridge grants no independent axis/publication authority.
  function stack_page_topology_supported_locked
    (self : not null Box_Access;
     allow_page_scroll : Boolean := False;
     allow_flow : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_menu_page : Boolean := False;
     allow_direct_grid : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_expander : Boolean := False;
     complete_root_qualified : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_direct_tab : Boolean := False) return Boolean;
  -- allow_menu_page is a closed ten-child Menus page grant, not a generic
  -- Menu leaf switch. Capture/current/cache revalidate that exact Column or
  -- its sole ordinal-four preview Row under the complete original-root proof.
  -- Only this preview Row uses one Initial stage and deferred allocation;
  -- unrelated nested Boxes retain their existing three-stage protocol.
  -- Default-narrow cache queries reject previous Menu-qualified topology,
  -- including inactive slots. No Header/Menu_Bar/popup permission is implied.
  -- Inner Stack is a root generic-page exception of 2..12 exact Button pages,
  -- not recursive Column/View admission. Hidden owner permission excludes
  -- external Scrolls even when the enclosing page has other axis owners.
  -- Nested/FrameBox/Flow-tile callers keep allow_direct_stack False.
  -- Grid is a root generic-page exception with six unspanned Button cells;
  -- nested/FrameBox/Flow-tile callers keep allow_direct_grid False. Existing
  -- ordinary Grid stages are unchanged; intrinsic Grid uses one Initial pass.
  -- Split is a root generic-page container exception with two visible Buttons;
  -- nested/FrameBox/Flow-tile callers keep allow_direct_split False.
  -- Flow is a root generic-page exception consuming the nested allowance.
  -- Nested/FrameBox/shallow-owner callers keep allow_flow False. This opt-in
  -- requires the one-stage generic wrapper, never a staged Form/Box lane.
  -- Stack exclusively owns this Column candidate and its bounded nested Box.
  -- Hidden pages can be measured without Geometry. With allow_page_scroll,
  -- this stage can borrow a Scroll measurement, but Window must still own
  -- its paired-axis publication before any child may be committed.
  -- allow_direct_tab admits only an exact direct Tab with shallow Column
  -- pages. complete_root_qualified separately requires the complete original-
  -- root metadata/factory/lifecycle proof and qualifies only those page Fields.
  -- With Tab admission enabled, sibling Fields retain their narrow scope.
  -- This grant never widens unrelated sibling Field ancestry, nested owners,
  -- generic View/Form grammar or intrinsic Button-only Stack admission.
  -- Defaults remain False, including before inactive-child skips.
  -- The ordinary Stack grants direct settled Expander only to its Column
  -- page. This forwards the existing owner; defaults and nested owners remain
  -- narrow. The same grant is required by selected and intrinsic cache queries.
  procedure capture_stack_page_locked
    (item : in out Candidate;
     self : not null Box_Access;
     stack, boundary : not null Guiyom.Widget.Widget_Access;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean;
     allow_page_scroll : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_direct_expander : Boolean := False;
     allow_direct_tab : Boolean := False;
     complete_root_qualified : Boolean := False);

  -- Editor permission is separate from Field ancestry and existing families.
  -- allow_editor_frame is used only by an ordinary Stack page's existing Frame
  -- Box branch. It is consumed as allow_text_editor for the exact Column with
  -- one Editor child; neither flag propagates through arbitrary nested Boxes,
  -- Flow/Form/Expander, generic View content or intrinsic Button-only Stack.
  -- Default capture/cache queries reject the Editor island before inactive
  -- skipping. Complete original-root authority and closed topology precede use.
  -- Qualified Field scope follows already-owned bounded Box/Frame/Expander
  -- paths only. Separate Flow/Form/Stack owners retain their own scope rules.
  -- Cache queries reprove their requested scope even for inactive children;
  -- a previously qualified Field cache does not authorize a narrow caller.
  -- Form-cell capture separates the immediate parent from the root boundary.
  -- All inputs are captured once; a hidden ancestor suppresses provider work.
  -- Same original-root authority/admission premise as the direct capture.
  -- Inactive child slots retain only their direct Widget witness, never a
  -- child Candidate or borrowed external-owner bridge. Only the intrinsic
  -- page root is force-measured; descendant local visibility is respected.
  -- Intrinsic owners support Label/Button/Hyperlink/Field/Progress/Scroll_Bar
  -- and at most one nested Row/Column; known external View bridges remain
  -- independently admitted/owned. This does not expand Window/Stack admission.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Box_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     orientation : Orientation_Kind;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     allow_nested_box : Boolean := True;
     -- Never widen this on a staged Form/Box owner without proving constraints.
     allow_direct_grid : Boolean := False;
     allow_frame_box : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_menu_page : Boolean := False;
     allow_external_menu : Boolean := False;
     -- Only an exactly witnessed Row(Scroll_Viewport, Scroll_Bar). Window
     -- independently owns Scroll preparation and the eventual axis guard.
     allow_external_scroll : Boolean := False;
     -- Only qualified Scroll content admits direct settled groups. Their
     -- shallow content consumes no nested container permission.
     allow_direct_expander : Boolean := False;
     measure_hidden_stack_page : Boolean := False;
     allow_flow : Boolean := False;
     complete_root_qualified : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_text_editor : Boolean := False;
     allow_direct_tab : Boolean := False);
  -- Only the Window owns a direct Form child candidate. The Box owns its
  -- original child hold, scalar constraints, measure and allocation slot;
  -- no Form.Prepared dependency is permitted in this package.
  function external_form_constraints
    (item : Candidate; form : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Measure_Constraints;
  procedure supply_external_form_measure
    (item : in out Candidate;
     form : not null Guiyom.Widget.Widget_Access;
     measured : Guiyom.Measure_Result);
  function external_form_allocation
    (item : Candidate; form : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Rect;
  -- Window exclusively retains Menu_Bar; Box borrows its scalar measurement.
  function external_menu_constraints
    (item : Candidate; bar : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Measure_Constraints;
  procedure supply_external_menu_measure
    (item : in out Candidate;
     bar : not null Guiyom.Widget.Widget_Access;
     measured : Guiyom.Measure_Result);
  function external_menu_allocation
    (item : Candidate; bar : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Rect;

  -- The enclosing Window prepares the separate Scroll candidate and gives
  -- this Box ONLY the measured value. No Box -> Scroll.Prepared dependency,
  -- duplicated lifetime authority or implicit child publication.
  -- The existing viewport parameter names identify either a real View or an
  -- exact Frame-owned List; neither is represented by a fabricated View.
  -- Scalar-only borrowed Scroll slot lookup through Box/Frame/Stack candidates.
  -- No ownership, callback or axis mutation is delegated to Box or Stack.
  -- Complete original-root proof precedes this structural predicate. Exact
  -- Frame-owned Row(List, visible Bar); Window proves the live vertical lease.
  function list_frame_row_shape_locked (self : not null Box_Access)
    return Boolean;

  function contains_external_scroll
    (item : Candidate;
     viewport : not null Guiyom.Widget.Widget_Access) return Boolean;
  -- A borrowed Scroll under any captured Box/Stack subtree is never
  -- independently publishable before the Window's full axis batch.
  function has_external_scroll (item : Candidate) return Boolean;
  function external_scroll_constraints
    (item : Candidate;
     viewport : not null Guiyom.Widget.Widget_Access;
     parent_constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints;
  procedure supply_external_scroll_measure
    (item : in out Candidate;
     viewport : not null Guiyom.Widget.Widget_Access;
     measured : Guiyom.Measure_Result;
     measured_constraints : Guiyom.Measure_Constraints);
  function external_scroll_allocation
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Rect;
  procedure prepare (item : in out Candidate);
  -- Cell-only stages are ordered, once-only and precede final allocation.
  -- Each uses the whole inner Box width, not individual child rectangles.
  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);
  -- Before either current check, the Window must revalidate whole-tree exact
  -- tags, parentage, factory, Alive/reclaim state and boundary generations under
  -- this same root LCBS, including every hidden node. Local stamps supplement
  -- that fresh admission; they are not standalone traversal authority.
  function is_current_locked (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  -- Hidden Stack pages keep their Label measure but never change Geometry.
  procedure publish_stack_measurement_locked (item : in out Candidate);
  procedure publish_guarded_stack_measurement_locked
    (item : in out Candidate);
  -- Caller freshly admitted the complete current bounded subtree (including
  -- inactive nodes), its exact root authority/factory and intrinsic capability,
  -- under this uninterrupted original LCBS. The Stack caller separately proves
  -- its existing known-page grammar before this mode-correct cache query.
  -- A root-hidden Box allows one nested Row/Column level, never depth reset.
  -- Any external View remains independently validated by its actual Window
  -- owner/axis transaction; a manual intrinsic Bar creates no such owner.
  -- A nonnull published_root_revision is an immutable copy owned by Window's
  -- geometry-only preflight under this same root LCBS, after positive geometry
  -- epoch/configuration/topology proof. It is never retained or rewritten.
  -- Null preserves strict ordinary currentness; this proof does not authorize
  -- publication, drawing, or bypass any local/ancestor/resource witness.
  function stack_measurement_cache_current_locked
    (self : not null Box_Access;
     stack, boundary : not null Guiyom.Widget.Widget_Access;
     root_hidden : Boolean := True;
     allow_page_scroll : Boolean := False;
     allow_flow : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_direct_grid : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_direct_expander : Boolean := False;
     allow_direct_tab : Boolean := False;
     complete_root_qualified : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null) return Boolean;
  -- Window-only path after complete root and guarded axis preflight. Never
  -- invokes the external Scroll candidate or changes either Scroll Context.
  -- Complete scalar readiness, shared by Window's pre-axis preflight and
  -- guarded publication. Requires preceding full-root/current owner proof;
  -- never acquires a boundary or invokes a topology/cache callback.
  function guarded_publication_ready (item : Candidate) return Boolean;
  function direct_stack_scroll_shape_locked
    (self : not null Box_Access) return Boolean;
  procedure publish_guarded_scroll_row_locked (item : in out Candidate);
  function external_scroll_measurement
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Measure_Result;
  function cache_current_locked
    (self : not null Box_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     published_root_revision : access constant Interfaces.Unsigned_64 := null) return Boolean;
  function cache_current_locked
    (self : not null Box_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     allow_nested_box : Boolean := True;
     allow_direct_grid : Boolean := False;
     allow_frame_box : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_menu_page : Boolean := False;
     allow_external_menu : Boolean := False;
     allow_external_scroll : Boolean := False;
     allow_direct_expander : Boolean := False;
     allow_progress_scroll : Boolean := False;
     allow_flow : Boolean := False;
     complete_root_qualified : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_text_editor : Boolean := False;
     allow_direct_tab : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null) return Boolean;
  -- After whole-root publication, outside every root LCBS frame.
  procedure complete_publication (item : in out Candidate);
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Child_Slot is record
    box_candidate : Candidate_Access := null;
    grid_candidate : Guiyom.Widget.Layout.Grid.Prepared.Candidate_Access := null;
    stack_candidate : Guiyom.Widget.Layout.Stack.Prepared.Candidate_Access := null;
    split_candidate : Guiyom.Widget.Split_Pane.Prepared.Candidate_Access := null;
    menu_item_candidate : Guiyom.Widget.Menu_Item_View.Prepared.Candidate_Access := null;
    menu_view_candidate : Guiyom.Widget.Menu_View.Prepared.Candidate_Access := null;
    -- Frame owns scalar border/witness; this candidate owns Frame's Box tree.
    frame_box_candidate : Candidate_Access := null;
    -- Expander owns the title/animation metadata; Box owns its content
    -- Column candidate, and neither creates a second layout publisher.
    expander_candidate : Guiyom.Widget.Expander.Prepared.Candidate_Access := null;
    expander_box_candidate : Candidate_Access := null;
    -- Tab owns title resources; this Box owns its selected Column candidate.
    tab_candidate : Guiyom.Widget.Tab_View.Prepared.Candidate_Access := null;
    tab_box_candidate : Candidate_Access := null;
    -- No Form candidate here; Window owns it in the existing Form vector.
    external_menu : Boolean := False;
    menu_measure_ready : Boolean := False;
    menu_measure : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    menu_allocation : Guiyom.Rect := (others => 0);
    menu_allocation_ready : Boolean := False;
    external_scroll : Boolean := False;
    scroll_measure_ready : Boolean := False;
    scroll_measure : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    scroll_constraints : Guiyom.Measure_Constraints;
    scroll_allocation : Guiyom.Rect := (others => 0);
    scroll_allocation_ready : Boolean := False;
    external_form : Boolean := False;
    form_measure_ready : Boolean := False;
    form_measure : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    form_allocation : Guiyom.Rect := (others => 0);
    form_allocation_ready : Boolean := False;
    widget : Guiyom.Widget.Widget_Access := null;
    candidate : Guiyom.Widget.Label.Prepared.Candidate_Access := null;
    field_candidate : Guiyom.Widget.Text_Field.Prepared.Candidate_Access := null;
    editor_candidate : Guiyom.Widget.Text_Editor.Prepared.Candidate_Access := null;
    hyperlink_candidate :
      Guiyom.Widget.Hyperlink.Prepared.Candidate_Access := null;
    image_button_candidate : Guiyom.Widget.Image_Button.Prepared.Candidate_Access := null;
    image_candidate : Guiyom.Widget.Image.Prepared.Candidate_Access := null;
    flow_candidate : Guiyom.Widget.Layout.Flow.Prepared.Candidate_Access := null;
    scroll_bar_candidate : Guiyom.Widget.Scroll_Bar.Prepared.Candidate_Access := null;
    progress_bar_candidate : Guiyom.Widget.Progress_Bar.Prepared.Candidate_Access := null;
    switch_candidate : Guiyom.Widget.Switch.Prepared.Candidate_Access := null;
    button_candidate : Guiyom.Widget.Button.Prepared.Candidate_Access := null;
    drag_surface_candidate : Guiyom.Widget.Drag_Surface.Prepared.Candidate_Access := null;
    frame_candidate : Guiyom.Widget.Frame.Prepared.Candidate_Access := null;
    check_box_candidate : Guiyom.Widget.Check_Box.Prepared.Candidate_Access := null;
    radio_button_candidate : Guiyom.Widget.Radio_Button.Prepared.Candidate_Access := null;
    combo_candidate : Guiyom.Widget.Combo_Box.Prepared.Candidate_Access := null;
    revision : Interfaces.Unsigned_64 := 0;
    visible : Boolean := False;
    grow : Natural := 0;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
  package Child_Slot_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Child_Slot);
  -- Sized once before child ownership begins; never copy or resize populated
  -- slots. The limited Candidate owns the buffer until certain disposal.
  type Candidate is limited record
    widget : Box_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    parameters : Planning.Parameters;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    allocation : Guiyom.Rect := (others => 0);
    constraints : Guiyom.Measure_Constraints;
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    children : Child_Slot_Vectors.Vector;
    count : Natural := 0;
    visible : Boolean := False;
    measurement_only : Boolean := False;
    -- Private opt-in: only the generic Scroll entry initializes this
    -- before capture; its fresh nested Box candidates inherit it.
    intrinsic_field_values_allowed : Boolean := False;
    menu_page_scope : Boolean := False;
    guarded_shape : Boolean := False; -- captured role, not standalone authority
    staged : Boolean := True;
    defer_allocation : Boolean := False;
    measurement_attempted : Boolean := False;
    publication_attempted : Boolean := False;
    allocation_attempted : Boolean := False;
    allocation_ready : Boolean := False;
    settlement_started : Boolean := False;
    captured : Boolean := False;
    attempted : Boolean := False;
    prepared : Boolean := False;
    published : Boolean := False;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Layout.Box.Prepared;
