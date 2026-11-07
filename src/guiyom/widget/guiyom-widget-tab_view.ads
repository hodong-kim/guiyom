-- ============================================================================
-- guiyom-widget-tab_view.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with System;
private with Ada.Containers.Vectors;
private with Guiyom.Boundary_Lifetime;
private with Interfaces;
private with Ada.Strings.Unbounded;
private with Guiyom.Text_Layout;
private with Guiyom.Text_Layout_Factory;

package Guiyom.Widget.Tab_View is

  type Object is new Guiyom.Widget.Object with private;
  type Tab_View_Access is access all Object'class;

  type Selection_Changed_Handler is access procedure
    (sender    : access Object'class;
     user_data : System.Address);

  function create return Tab_View_Access;

  -- Registers a borrowed callback for the default on_selection_changed hook.
  -- Requires an Alive Tab_View.  A null handler clears the registration.
  -- Registration neither emits a notification nor invalidates layout.
  -- Callback and user_data must remain valid through every in-flight call:
  -- replacing or clearing the registration does not drain a captured callback.
  procedure set_selection_changed_handler
    (self      : in out Object;
     handler   : Selection_Changed_Handler;
     user_data : System.Address := System.Null_Address);

  -- Attaches one currently unattached page.  Tab_View owns the page after
  -- successful return.  Empty titles and already attached pages are rejected
  -- before Tab_View ownership changes.
  procedure add_page
    (self  : in out Object;
     title : String;
     page  : not null Guiyom.Widget.Widget_Access);

  -- Detaches one page and transfers its live Widget back to the caller.
  function detach_page
    (self  : in out Object;
     index : Positive) return Guiyom.Widget.Widget_Access;

  function get_page_count (self : in out Object) return Natural;
  function get_selected_index (self : in out Object) return Natural;

  procedure set_selected_index
    (self  : in out Object;
     index : Positive);

  procedure set_page_title
    (self  : in out Object;
     index : Positive;
     title : String);

  function get_page_title
    (self  : in out Object;
     index : Positive) return String;

  -- Called after a semantic selected-page change is committed and layout
  -- invalidation has been scheduled.  The Tab_View boundary is not held while
  -- application code runs.
  -- The default implementation snapshots the callback/context under the
  -- boundary while Alive, then invokes it after release.  An override replaces
  -- this behavior; it must explicitly call the base hook to use registration.
  -- Normal selection notifications retain the sender through the call.  They
  -- permit reentry and propagate callback failure after the semantic commit,
  -- without rolling back or retrying that notification.
  procedure on_selection_changed (self : in out Object);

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

  overriding procedure on_button_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_mouse_wheel
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects);

private

  -- Pure scalar equations shared by Legacy layout and private child users.
  -- Inputs are resolved metric extents; no Widget or Provider is accessed.
  function header_size
    (extents : Guiyom.Text_Layout.Extents;
     pad_x, pad_y, minimum : Guiyom.Extent) return Guiyom.Size;

  function selected_page_constraints
    (constraints : Guiyom.Measure_Constraints;
     header_height : Guiyom.Extent) return Guiyom.Measure_Constraints;

  function compose_measurement
    (selected_header_width, header_height : Guiyom.Extent;
     selected_page : Guiyom.Measure_Result) return Guiyom.Measure_Result;

  function selected_page_allocation
    (allocation : Guiyom.Rect;
     header_height : Guiyom.Extent) return Guiyom.Rect;

  type Page_Entry is record
    widget         : Guiyom.Widget.Widget_Access := null;
    title          : Ada.Strings.Unbounded.Unbounded_String;
    header_layout  : Guiyom.Text_Layout.Layout_Access := null;
    layout_factory :
      Guiyom.Text_Layout_Factory.Factory_Access := null;
    header_cleanup_failed : Boolean := False;
    header_width   : Guiyom.Extent := 0;
    header_height  : Guiyom.Extent := 0;
  end record;

  package Page_Vectors is new Ada.Containers.Vectors
    (index_type   => Positive,
     element_type => Page_Entry);

  -- Scalar-only reveal after a complete-root Prepared publication preflight.
  procedure ensure_selected_visible_locked (self : in out Object);

  type Prepared_Cache_Mode is (Invalid_Cache, Ordinary_Cache, Intrinsic_Cache);

  type Object is new Guiyom.Widget.Object with record
    prepared_mode : Prepared_Cache_Mode := Invalid_Cache;
    prepared_parent, prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_participates : Boolean := False;
    selection_handler    : Selection_Changed_Handler := null;
    selection_data       : System.Address := System.Null_Address;
    pages                : Page_Vectors.Vector;
    selected_index        : Natural := 0;
    header_height         : Guiyom.Extent := 0;
    header_content_width  : Guiyom.Extent := 0;
    header_viewport_width : Guiyom.Extent := 0;
    header_offset         : Guiyom.Extent := 0;
    first_visible_index   : Natural := 0;
    first_visible_start   : Guiyom.Extent := 0;
    hovered_index         : Natural := 0;
    pressed_index         : Natural := 0;

    -- Specialized structural admission/removal tokens.  Generic add/remove of
    -- live pages is rejected so title metadata cannot diverge from topology.
    pending_page        : Page_Entry;
    pending_page_valid  : Boolean := False;
    pending_detach_page : Guiyom.Widget.Widget_Access := null;
  end record;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access);

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding procedure prepare_child_detachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access);

  overriding procedure on_destroying (self : in out Object);

end Guiyom.Widget.Tab_View;
