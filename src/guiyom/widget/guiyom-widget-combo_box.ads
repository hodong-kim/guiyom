-- ============================================================================
-- guiyom-widget-combo_box.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Widget.Label;
with Guiyom.Widget.Window;
private with Guiyom.Widget.Window.Presentation;
with Interfaces;
with Ada.Strings.Unbounded;
with Ada.Containers.Vectors;
with Guiyom.Widget.Button_Base;
with Guiyom.Adapters;
with Guiyom.Events;
private with Guiyom.Protocol.Widget_Initialization;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Combo_Box is

  type Object is new Guiyom.Widget.Button_Base.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Combo_Box_Access is access all Object'class;

  --! Initializes an already allocated Combo_Box.  Initialization is a
  --! single-attempt operation; a failed attempt must be finalized or destroyed
  --! rather than retried on the same instance.
  procedure initialize (self : in out Object'class);

  function create return Combo_Box_Access;
  procedure destroy (self : in out Combo_Box_Access);

  procedure add_item
    (self : in out Object;
     text : String);
  procedure clear_items (self : in out Object);

  -- Zero clears selection and 1 .. item_count selects one item.  A direct
  -- request above the current item count raises Program_Error before committed
  -- selection state changes.
  procedure set_selected_index
    (self  : in out Object;
     index : Natural);

  -- Applies the same selection transaction, but returns False instead of
  -- raising for a requested index above the current item count.
  function try_set_selected_index
    (self  : in out Object;
     index : Natural)
  return Boolean;

  function get_selected_index (self : in out Object) return Natural;
  function get_selected_text (self : in out Object) return String;
  function get_item_count (self : in out Object) return Natural;

  -- Called once after each semantic selection change and after internal
  -- layout/paint/popup work for that change has completed.  The effective LCBS
  -- boundary is not held while the callback runs.  The callback may reenter or
  -- destroy the Combo_Box; no new logical work may use the prior admission
  -- after the callback returns.
  procedure on_selection_changed (self : in out Object) is null;

  function is_expanded (self : in out Object) return Boolean;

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

  overriding procedure on_clicked (self : in out Object);

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure capture_input_cleanup_locked
    (self : in out Object; cleanup : in out Guiyom.Widget.Input_Retirement_Cleanup);
  overriding procedure settle_input_cleanup
    (self : in out Object; cleanup : Guiyom.Widget.Input_Retirement_Cleanup);

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects);

private

  use type Ada.Strings.Unbounded.Unbounded_String;

  package String_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Ada.Strings.Unbounded.Unbounded_String);

  type String_Vectors_Access is access all String_Vectors.Vector;

  -- Adapter bridge used by the popup List_View.
  type Combo_Adapter is new Guiyom.Adapters.List_Adapter with record
    owner : Combo_Box_Access := null;
  end record;

  -- Shared scalar layout arithmetic. These values contain no Widget or
  -- provider references and preserve the legacy collapsed-control geometry.
  type Layout_Parameters is record
    padding_horizontal : Guiyom.Extent := 0;
    horizontal_inset : Guiyom.Extent := 0;
    vertical_inset : Guiyom.Extent := 0;
    minimum_height : Guiyom.Extent := 0;
  end record;
  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Layout_Parameters;
  function intrinsic_measurement
    (parameters : Layout_Parameters;
     label_result : Guiyom.Measure_Result) return Guiyom.Measure_Result;
  function label_allocation
    (parameters : Layout_Parameters;
     allocation : Guiyom.Rect;
     label_size : Guiyom.Size) return Guiyom.Rect;

  type Object is new Guiyom.Widget.Button_Base.Object with record
    init_state : Guiyom.Protocol.Widget_Initialization.State
               := Guiyom.Protocol.Widget_Initialization.Uninitialized;
    items          : String_Vectors_Access := null;
    selected_index : Natural := 0;
    content_revision : Interfaces.Unsigned_64 := 0;
    popup_window : Guiyom.Widget.Window.Handle
                 := Guiyom.Widget.Window.NULL_HANDLE;
    popup_publication_revision :
      Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
        Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;

    popup_sync_request : Interfaces.Unsigned_64 := 0;
    popup_sync_applied : Interfaces.Unsigned_64 := 0;
    is_expanded   : Boolean := False;
    inner_label   : Guiyom.Widget.Label.Label_Access := null;
    popup_adapter : aliased Combo_Adapter;
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_label_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    -- Compare nonowning cache stamps only after fresh whole-tree admission.
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_label_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
  end record;

  overriding procedure retain  (self : in out Combo_Adapter);
  overriding procedure release (self : in out Combo_Adapter);

  overriding function get_item_count (self : Combo_Adapter) return Natural;

  overriding function create_widget (self : Combo_Adapter)
  return Guiyom.Widget.Widget_Access;

  overriding procedure bind_widget
    (self   : Combo_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive);

  overriding procedure on_destroying (self : in out Object);
  overriding procedure on_finalize_owned_resources (self : in out Object);

end Guiyom.Widget.Combo_Box;
