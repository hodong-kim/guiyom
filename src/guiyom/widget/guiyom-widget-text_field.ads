-- ============================================================================
-- guiyom-widget-text_field.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Strings.Unbounded;

with Cim.C.Text;

with Guiyom.Events;
with Guiyom.Theme;
with Guiyom.Text_Input;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;
private with Guiyom.Widget.Text_Input_Cim;
private with Guiyom.Render_Resources;
private with Guiyom.Boundary_Lifetime;
private with Interfaces;
private with Ada.Containers.Vectors;

package Guiyom.Widget.Text_Field is

  type Object is new Guiyom.Widget.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Text_Field_Access is access all Object;

  function create
    (initial_text : String := "";
     factory      : Guiyom.Text_Layout_Factory.Factory_Access := null)
  return Text_Field_Access;

  procedure set_text
    (self : in out Object;
     text : String);

  function get_text (self : in out Object) return String;

  procedure set_placeholder_text
    (self : in out Object;
     text : String);

  function get_placeholder_text (self : in out Object) return String;

  -- External input method integration.
  procedure commit_text
    (self : in out Object;
     text : String);

  procedure update_preedit
    (self       : in out Object;
     text       : String;
     cursor_pos : Natural);

  procedure clear_preedit (self : in out Object);

  procedure apply_text_transaction
    (self        : in out Object;
     transaction : Guiyom.Text_Input.Transaction;
     status      : out Guiyom.Text_Input.Status);

  procedure capture_text_snapshot
    (self     : in out Object;
     snapshot : out Guiyom.Text_Input.Snapshot;
     status   : out Guiyom.Text_Input.Status);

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

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure on_key_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure on_button_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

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

  -- Existing Prepared cache scope: intermediate ancestors only, excluding
  -- the Field and its exact root boundary. Capture/current must agree.
  MAX_PREPARED_ANCESTORS : constant Natural := 4;

  function build_cim_key_event
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent;

  function accept_generated_text
    (self : in out Object;
     text : String) return Boolean;

  procedure apply_text_transaction_internal
    (self          : in out Object;
     transaction   : Guiyom.Text_Input.Transaction;
     require_focus : Boolean;
     status        : out Guiyom.Text_Input.Status);

  procedure capture_text_snapshot_internal
    (self          : in out Object;
     require_focus : Boolean;
     snapshot      : out Guiyom.Text_Input.Snapshot;
     status        : out Guiyom.Text_Input.Status);

  -- Internal immutable prepared presentation. Geometry is bounded independently
  -- of the input text and attribute budgets. Only ownership tokens mutate during
  -- publication or final settlement; drawing consumes the resolved values.
  MAX_PRESENTATION_BOXES : constant Positive := 4_096;
  type Presentation_Box_Kind is
    (Selection_Box, Preedit_Highlight_Box, Preedit_Underline_Box);
  type Presentation_Box is record
    kind   : Presentation_Box_Kind := Selection_Box;
    bounds : Guiyom.Rect := (others => 0);
  end record;
  -- Geometry storage follows useful ranges within the existing snapshot owner.
  -- An empty visible snapshot allocates no box buffer. The aggregate bound is
  -- enforced before append; publication only transfers the snapshot pointer.
  package Presentation_Box_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Presentation_Box);

  type Presentation_Snapshot (has_geometry : Boolean := True) is limited record
    paragraph          : Guiyom.Render_Resources.Paragraph_Reference;
    extents            : Guiyom.Text_Layout.Extents := (0, 0);
    placeholder_extents : Guiyom.Text_Layout.Extents := (0, 0);
    theme              : Guiyom.Theme.Definition;
    theme_revision     : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales             : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    border             : Guiyom.Widget.Border_Policy;
    policy             : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    allocation         : Guiyom.Rect := (others => 0);
    scroll_offset      : Guiyom.Coord := 0;
    cursor_offset      : Float := 0.0;
    origin_x           : Guiyom.Coord := 0;
    text_y             : Guiyom.Extent := 0;
    text_height        : Guiyom.Extent := 0;
    -- Immutable numerical provenance, not currentness or geometry authority.
    -- Typography or qualified numeric capture supplies it; metadata-only does not.
    intrinsic_value_ready : Boolean := False;
    cursor_rect        : Guiyom.Rect := (others => 0);
    visible            : Boolean := False;
    local_visible      : Boolean := False;
    -- Closed caller-qualified ancestry scope; never a saved ancestor proof.
    complete_root_qualified : Boolean := False;
    parent             : Guiyom.Widget.Widget_Access := null;
    boundary_input_revision : Interfaces.Unsigned_64 := 0;
    enabled            : Boolean := True;
    focus_visible      : Boolean := False;
    cursor_visible     : Boolean := False;
    show_placeholder   : Boolean := False;
    boundary           : Guiyom.Widget.Widget_Access := null;
    generation         : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    input_revision     : Interfaces.Unsigned_64 := 0;
    editor_revision    : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    activation_epoch   : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    factory            : Guiyom.Text_Layout_Factory.Factory_Access := null;
    paragraph_release_attempted : Boolean := False;
    paragraph_release_failed    : Boolean := False;
    case has_geometry is
      when True => boxes : Presentation_Box_Vectors.Vector;
      when False => null;
    end case;
  end record;
  type Presentation_Access is access all Presentation_Snapshot;

  -- Private helper contracts consumed by Text_Field.Prepared.
  procedure require_layout_ownership_locked (self : Object);
  function prepared_cache_current_locked
    (self : in out Object;
     geometry_boundary : Guiyom.Widget.Widget_Access := null;
     published_root_revision : access constant Interfaces.Unsigned_64 := null) return Boolean;
  procedure release_presentation (value : in out Presentation_Access);
  procedure destroy_layout
    (factory : Guiyom.Text_Layout_Factory.Factory_Access;
     layout  : in out Guiyom.Text_Layout.Layout_Access);

  -- Expose these existing pure body helpers in the private specification.
  function horizontal_padding (theme : Guiyom.Theme.Definition)
  return Guiyom.Extent;
  function saturating_add_coord
    (left : Guiyom.Coord; right : Guiyom.Coord) return Guiyom.Coord;
  function saturating_subtract_coord
    (left : Guiyom.Coord; right : Guiyom.Coord) return Guiyom.Coord;
  function clamped_rounded_coord (value : Float) return Guiyom.Coord;
  function text_origin_x
    (padding : Guiyom.Extent; scroll_offset : Guiyom.Coord)
  return Guiyom.Coord;

  type Object is new Guiyom.Widget.Object with record
    prepared_mode : Boolean := False;
    prepared_cache_valid : Boolean := False;
    prepared_presentation : Presentation_Access := null;
    legacy_text_dirty : Boolean := False;
    layout_cleanup_failed : aliased Boolean := False;
    placeholder_cleanup_failed : aliased Boolean := False;
    pending_layout_cleanup_failed : aliased Boolean := False;
    pending_placeholder_cleanup_failed : aliased Boolean := False;
    layout             : Guiyom.Text_Layout.Layout_Access := null;
    placeholder_layout : Guiyom.Text_Layout.Layout_Access := null;
    layout_factory     :
      Guiyom.Text_Layout_Factory.Factory_Access := null;
    pending_layout : Guiyom.Text_Layout.Layout_Access := null;
    pending_placeholder_layout :
      Guiyom.Text_Layout.Layout_Access := null;
    pending_layout_factory :
      Guiyom.Text_Layout_Factory.Factory_Access := null;

    buffer           : Ada.Strings.Unbounded.Unbounded_String;
    placeholder_text : Ada.Strings.Unbounded.Unbounded_String;
    cursor_index     : Natural := 0;

    -- Text selection starting point.
    selection_anchor : Natural := 0;

    -- Cache UTF-16 logical indices to avoid O(N) scans on every draw.
    utf16_cursor_index      : Natural := 0;
    utf16_selection_anchor : Natural := 0;

    preedit_buffer             : Ada.Strings.Unbounded.Unbounded_String;
    preedit_replace_start      : Natural := 0;
    preedit_replace_end        : Natural := 0;
    preedit_cursor_byte_offset : Natural := 0;
    preedit_selection_anchor   : Natural := 0;
    preedit_attributes : Guiyom.Text_Input.Presentation_Vectors.Vector;
    is_composing               : Boolean := False;

    editor_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.INITIAL_REVISION;
    activation_epoch : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    next_activation_epoch : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.INITIAL_ACTIVATION;

    cim_context : Guiyom.Widget.Text_Input_Cim.Context;
    -- Reuse the cursor observation for every native text adapter. Store local
    -- logical coordinates; parent movement and display scale are applied only
    -- when capturing the observation under the current boundary.
    cursor_rect : Guiyom.Rect;
    cursor_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    cursor_size : Guiyom.Size;
    cursor_text_scale_factor : Guiyom.Rational_Scale := (1, 1);
    cim_cursor_rect_pending : Boolean := False;
    cim_provider_state : Guiyom.Widget.Text_Input_Provider_State
                       := Guiyom.Widget.Provider_Unreserved;

    is_cursor_visible : Boolean := False;

    -- Horizontal scroll offset in logical coordinates.
    scroll_offset : Guiyom.Coord := 0;

    theme_cache_valid    : Boolean := False;

    -- A committed text transaction owns one coalescing presentation obligation.
    -- The revision identifies the latest semantic commit that still needs its
    -- derived layout/cursor state and a durable paint publication.
    transaction_refresh_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    transaction_derived_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    transaction_refresh_failure_reported : Boolean := False;

    -- Narrow deterministic seams used only by Text_Field.Tester.
    fail_next_text_refresh_after_commit_for_test : Boolean := False;
    fail_next_text_repaint_after_commit_for_test : Boolean := False;
    pause_text_transaction_staging_for_test : Boolean := False;
    pragma atomic (pause_text_transaction_staging_for_test);
    text_transaction_staging_paused_for_test : Boolean := False;
    pragma atomic (text_transaction_staging_paused_for_test);

    theme_cache_boundary : Guiyom.Widget.Widget_Access := null;
    seen_theme_revision  : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
  end record;

  procedure notify_cursor_rect_to_cim (self : in out Object);

  procedure flush_cursor_rect_to_cim (self : in out Object);

  procedure apply_cim_text_transaction
    (self        : in out Object;
     transaction : Cim.C.Text.Transaction_Access;
     status      : out Cim.C.Text.Status);

  procedure capture_cim_text_snapshot
    (self     : in out Object;
     snapshot : Cim.C.Text.Snapshot_Access;
     status   : out Cim.C.Text.Status);

  overriding procedure invalidate_theme_cache_locked (self : in out Object);

  procedure delete_selection (self : in out Object);
  procedure rebuild_layout (self : in out Object);

  -- Scroll tracking helpers.
  procedure cursor_geometry_query_range
    (self      : Object;
     available : out Boolean;
     start_idx : out Natural;
     end_idx   : out Natural;
     is_at_end : out Boolean);
  function get_cursor_offset_as_float (self : in out Object) return Float;
  procedure update_scroll (self : in out Object);

  -- UTF-8 cursor navigation helpers.
  function get_next_cursor
    (self : Object;
     pos  : Natural)
  return Natural;

  function get_prev_cursor
    (self : Object;
     pos  : Natural)
  return Natural;

  overriding procedure on_finalize_owned_resources (self : in out Object);

end Guiyom.Widget.Text_Field;
