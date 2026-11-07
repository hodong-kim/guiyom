-- ============================================================================
-- guiyom-widget-label.ads
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
private with Guiyom.Boundary_Lifetime;
with Guiyom.Render_Commands;
with Guiyom.Render_Resources;
with Ada.Strings.Unbounded;
with Guiyom.Theme;
with Guiyom.Fonts;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;

package Guiyom.Widget.Label is

  type Horizontal_Alignment is (Leading, Center, Trailing);

  type Object is new Guiyom.Widget.Object with private;
  type Label_Access is access all Object;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch);

  function create
    (text    : String;
     factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
     wrap    : Guiyom.Text_Layout.Wrap_Mode := Guiyom.Text_Layout.Word)
  return Label_Access;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect);

  -- Word is the default. None disables soft wrapping but preserves explicit
  -- line breaks; it does not shorten text or promise ellipsis/normalization.
  -- A changed intent invalidates layout and Prepared receipts; equal is a no-op.
  procedure set_wrap_mode
    (self : in out Object; wrap : Guiyom.Text_Layout.Wrap_Mode);

  procedure set_text
    (self : in out Object;
     text  : String);

  --! summary: Replaces the retained size request with a positive logical size.
  --! contract: Requires a live Label. Text scale is applied after resolution.
  procedure set_font_size
    (self : in out Object'class;
     size : Guiyom.Coord);

  --! summary: Retains a size name resolved against the current Window Theme.
  --! contract: Requires a live Label. An identical request is a strict no-op.
  procedure set_font_size
    (self : in out Object'class;
     size : Guiyom.Fonts.Semantic_Size);

  --! summary: Restores Theme-default size without changing other overrides.
  --! contract: Requires a live Label.
  procedure reset_font_size (self : in out Object'class);

  --! summary: Returns the retained default, named or numeric size request.
  --! contract: Requires a live Label; performs no text layout work.
  function get_font_size_request (self : in out Object'class)
  return Guiyom.Fonts.Size_Request;

  --! summary: Resolves the request from one coherent Theme observation.
  --! contract: Requires a live Label; returns logical size before text scale
  --! and performs no text layout work.
  function get_resolved_font_size (self : in out Object'class)
  return Guiyom.Coord;

  -- Overrides only the weight of the current Theme default font.
  procedure set_font_weight
    (self   : in out Object;
     weight : Guiyom.Fonts.Weight);

  -- Overrides the Theme foreground for the complete Label string.
  procedure set_text_color
    (self  : in out Object;
     color : Guiyom.Color_RGBA);

  -- Applies underline decoration to the complete Label string.
  procedure set_underline
    (self  : in out Object;
     state : Boolean);

  -- Positions the shaped paragraph within positive horizontal surplus.
  -- Forced allocations narrower than the paragraph keep the origin at zero.
  procedure set_horizontal_alignment
    (self      : in out Object;
     alignment : Horizontal_Alignment);

  overriding procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access);

private

  type Object is new Guiyom.Widget.Object with record
    text           : Ada.Strings.Unbounded.Unbounded_String;
    wrap_mode      : Guiyom.Text_Layout.Wrap_Mode := Guiyom.Text_Layout.Word;
    -- Private construction-only opt-in; immutable after Window publication.
    numeric_evidence_required : Boolean := False;
    layout         : Guiyom.Text_Layout.Layout_Access := null;
    layout_factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    pending_layout : Guiyom.Text_Layout.Layout_Access := null;
    pending_layout_factory :
      Guiyom.Text_Layout_Factory.Factory_Access := null;
    -- Failed destruction leaves ambiguous ownership in the exact slot.
    -- Neither slot may be reused or destructively retried after its failure.
    layout_cleanup_failed         : Boolean := False;
    pending_layout_cleanup_failed : Boolean := False;

    -- Prepared publication owns an immutable paragraph independently of the
    -- mutable legacy layout. Invalid prepared caches never shape during draw.
    prepared_mode            : Boolean := False;
    prepared_cache_valid     : Boolean := False;
    prepared_measurement_only_valid : Boolean := False;
    prepared_input_revision  : Interfaces.Unsigned_64 := 0;
    prepared_scales          : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_generation      : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_extents         : Guiyom.Text_Layout.Extents := (0, 0);
    prepared_paragraph       : Guiyom.Render_Resources.Paragraph_Reference;
    paragraph_cleanup_failed : Boolean := False;
    legacy_text_dirty        : Boolean := False;

    theme_cache_valid    : Boolean := False;
    theme_cache_boundary : Guiyom.Widget.Widget_Access := null;
    seen_theme_revision  : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;

    font_size_request : Guiyom.Fonts.Size_Request :=
      (mode => Guiyom.Fonts.Theme_Default);
    font_weight_override_present : Boolean := False;
    font_weight_override         : Guiyom.Fonts.Weight := Guiyom.Fonts.Normal;
    text_color_override_present  : Boolean := False;
    text_color_override          : Guiyom.Color_RGBA := Guiyom.COLOR_BLACK;
    -- Observations of the existing input revision, not a separate counter.
    -- Only a contiguous successful owned-foreground projection run preserves
    -- its first geometry witness. Every other raw mutation breaks the run.
    owned_color_base_revision : Interfaces.Unsigned_64 := 0;
    owned_color_last_revision : Interfaces.Unsigned_64 := 0;
    underline                    : Boolean := False;
    alignment                    : Horizontal_Alignment := Leading;
  end record;

  function configured_font_locked
    (self   : Object;
     theme  : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Guiyom.Fonts.Description;

  function configured_text_color_locked
    (self  : Object;
     theme : Guiyom.Theme.Definition) return Guiyom.Color_RGBA;

  procedure destroy_layout
    (factory : Guiyom.Text_Layout_Factory.Factory_Access;
     layout  : in out Guiyom.Text_Layout.Layout_Access);
  procedure require_layout_ownership_locked (self : Object'class);
  procedure require_live_locked (self : Object'class);
  function prepared_cache_current_locked (self : Object) return Boolean;

  procedure project_text_color
    (self : in out Object; color : Guiyom.Color_RGBA);

  overriding procedure invalidate_theme_cache_locked (self : in out Object);
  overriding procedure on_finalize_owned_resources (self : in out Object);

end Guiyom.Widget.Label;
