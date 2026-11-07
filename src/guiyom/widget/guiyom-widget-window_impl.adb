with Guiyom.Display_Channels;
with Guiyom.Widget.Menu_View.Prepared;
with Guiyom.Widget.Button_Base.Prepared;
with Guiyom.Widget.Menu_Item_View.Planning;
with Guiyom.Text_Layout.Numeric_Evidence;
with Guiyom.Menus.Snapshots;
with Guiyom.Window_Control;
-- ============================================================================
-- guiyom-widget-window_impl.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Renderer;
with Guiyom.Display_Commands;
with Ada.Containers.Vectors;
with Guiyom.Widget.Label.Prepared;
with Guiyom.Widget.List_View;
with Guiyom.Widget.List_View.Prepared;
with Guiyom.Widget.Text_Field.Prepared;
with Guiyom.Widget.Text_Editor.Prepared;
with Guiyom.Widget.Combo_Box.Prepared;
with Guiyom.Widget.Button.Prepared;
with Guiyom.Widget.Drag_Surface.Prepared;
with Guiyom.Widget.Frame.Prepared;
with Guiyom.Widget.Expander.Prepared;
with Guiyom.Widget.Tab_View;
with Guiyom.Widget.Switch.Prepared;
with Guiyom.Widget.Progress_Bar.Prepared;
with Guiyom.Widget.Scroll_Bar.Prepared;
with Guiyom.Widget.Image.Prepared;
with Guiyom.Widget.Image_Button.Prepared;
with Guiyom.Widget.Hyperlink.Prepared;
with Guiyom.Widget.Check_Box.Prepared;
with Guiyom.Widget.Radio_Button.Prepared;
with Guiyom.Widget.Layout.Box.Prepared;
with Guiyom.Widget.Layout.Form.Prepared;
with Guiyom.Widget.Layout.Stack;
with Guiyom.Widget.Layout.Stack.Prepared;
with Guiyom.Widget.Split_Pane;
with Guiyom.Widget.Split_Pane.Prepared;
with Guiyom.Widget.Layout.Grid;
with Guiyom.Widget.Layout.Grid.Prepared;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Viewport.Prepared;
with Guiyom.Widget.Menu_Bar.Prepared;
with Guiyom.Widget.Scroll.Prepared;
with Guiyom.Widget.Focus.Prepared;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Flow;
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Ada.Task_Identification;
with Guiyom.Image_Resource_Factory;
with Guiyom.Boundary_Lifetime;
with Guiyom.Protocol.Rendering;
with Guiyom.Protocol.Pointer_Capture;
with Guiyom.Text_Layout_Factory;
with Guiyom.Fonts;
with Guiyom.Text_Input;

with Guiyom.Display;
with Guiyom.DnD;
with Interfaces;

with Guiyom.Widget.Text_Editor;

package body Guiyom.Widget.Window_Impl is
  use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
  use type Guiyom.Display_Channels.Presentation_Key;

  use type Ada.Containers.Count_Type;

  use type Guiyom.Window_Control.Position_Target_Kind;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  use type Guiyom.Session_Internals.Window_Call_Lease_State;
  use type System.Address;
  use type Guiyom.Widget.Window.Presentation.Selection_Restage_Node_Access;
  use type Guiyom.Widget.Window.Presentation.Selection_Restage_State;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Progress_Notifier;
  package Selection_Presentation renames Guiyom.Widget.Window.Presentation;

  package Pointer_Capture renames Guiyom.Protocol.Pointer_Capture;
  use type Pointer_Capture.Claim;
  use type Pointer_Capture.Epoch;

  use type Ada.Real_Time.Time;
  use type Clair.Status.Code;
  use type Ada.Tags.Tag;
  use type Ada.Task_Identification.Task_Id;
  package Combo_Prepared renames Guiyom.Widget.Combo_Box.Prepared;
  use type Combo_Prepared.Candidate_Access;
  package Button_Prepared renames Guiyom.Widget.Button.Prepared;
  package Frame_Prepared renames Guiyom.Widget.Frame.Prepared;
  package Switch_Prepared renames Guiyom.Widget.Switch.Prepared;
  package Progress_Bar_Prepared renames Guiyom.Widget.Progress_Bar.Prepared;
  package Scroll_Bar_Prepared renames Guiyom.Widget.Scroll_Bar.Prepared;
  package Image_Prepared renames Guiyom.Widget.Image.Prepared;
  package Image_Button_Prepared renames Guiyom.Widget.Image_Button.Prepared;
  package Hyperlink_Prepared renames Guiyom.Widget.Hyperlink.Prepared;
  package Check_Box_Prepared renames Guiyom.Widget.Check_Box.Prepared;
  package Radio_Button_Prepared renames Guiyom.Widget.Radio_Button.Prepared;
  use type Button_Prepared.Candidate_Access;
  use type Frame_Prepared.Candidate_Access;
  use type Switch_Prepared.Candidate_Access;
  use type Progress_Bar_Prepared.Candidate_Access;
  use type Scroll_Bar_Prepared.Candidate_Access;
  use type Image_Prepared.Candidate_Access;
  use type Image_Button_Prepared.Candidate_Access;
  use type Hyperlink_Prepared.Candidate_Access;
  use type Check_Box_Prepared.Candidate_Access;
  use type Radio_Button_Prepared.Candidate_Access;
  package Label_Prepared renames Guiyom.Widget.Label.Prepared;
  use type Label_Prepared.Candidate_Access;
  package Field_Prepared renames Guiyom.Widget.Text_Field.Prepared;
  use type Field_Prepared.Candidate_Access;
  package Box_Prepared renames Guiyom.Widget.Layout.Box.Prepared;
  use type Box_Prepared.Candidate_Access;
  package Form_Prepared renames Guiyom.Widget.Layout.Form.Prepared;
  use type Form_Prepared.Candidate_Access;
  package Grid_Prepared renames Guiyom.Widget.Layout.Grid.Prepared;
  use type Grid_Prepared.Candidate_Access;
  package List_Prepared renames Guiyom.Widget.List_View.Prepared;
  use type List_Prepared.Candidate_Access;
  use type List_Prepared.Operation_Kind;
  use type Guiyom.Widget.Scroll.Prepared.Observation;
  package View_Prepared renames Guiyom.Widget.Scroll_Viewport.Prepared;
  package Menu_Prepared renames Guiyom.Widget.Menu_Bar.Prepared;
  use type Menu_Prepared.Candidate_Access;
  package Scroll_Prepared renames Guiyom.Widget.Scroll.Prepared;
  use type View_Prepared.Candidate_Access;
  use type Guiyom.Fonts.Description;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  use type Guiyom.Session.Context_Access;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Protocol.Locking.Lease_State;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Events.Event_Source;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result;
  use type Guiyom.Theme.Definition;
  use type Guiyom.Theme.Metrics;
  use type Guiyom.Theme.Typography;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Widget.Window.Presentation.Overlay_Id;
  use type Guiyom.Widget.Window.Presentation.Popup_After_Layout_Callback;
  use type Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
  use type Guiyom.Protocol.Window_Control.Configuration_Revision;
  use type Guiyom.Text_Input.Status;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Display.Native_Text_Target_Token;
  use type Guiyom.Events.Mouse_Button_Kind;

  subtype Overlay_Id is Guiyom.Widget.Window.Presentation.Overlay_Id;
  NULL_OVERLAY_ID : constant Overlay_Id :=
    Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;

  ANIMATION_FRAME_INTERVAL : constant Duration := 0.016;

  type Default_Handler is access function
    (self : access Object;
     ev   : access constant Guiyom.Events.Event) return Boolean;

  type Window_VTable is array (Guiyom.Events.Event_Type) of Default_Handler;
  type Window_VTable_Access is access constant Window_VTable;

  type Overlay_Entry is record
    id      : Overlay_Id := NULL_OVERLAY_ID;
    active  : Boolean := True;
    widget  : Guiyom.Widget.Widget_Access := null;
    owner   : Guiyom.Widget.Widget_Access := null;
    x       : Guiyom.Coord := 0;
    y       : Guiyom.Coord := 0;
    close_on_outside_press : Boolean := False;
    dismiss_on_owner_press : Boolean := True;
    consume_owner_press    : Boolean := True;
    widget_ownership_pending : Boolean := True;
    widget_retain_pending    : Boolean := True;
    owner_retain_pending     : Boolean := False;
    trap_tab                 : Boolean := False;
    follow_owner_layout      : Boolean := False;
    after_layout : Guiyom.Widget.Window.Presentation.Popup_After_Layout_Callback := null;
    focus_return_target      : Guiyom.Widget.Widget_Access := null;
    -- Optional receipt for this pane's intentional ancestor-to-null Focus
    -- convergence. Existing Focus owns the generation; this is not a counter.
    empty_focus_generation : Guiyom.Widget.Focus.Focus_Generation :=
      Guiyom.Widget.Focus.NO_GENERATION;
    focus_redirect_pending   : Boolean := False;
    restore_focus_on_cleanup : Boolean := False;
    cleanup_in_progress      : Boolean := False;
  end record;

  -- Window-owned continuation state for a removed overlay whose cleanup did
  -- not complete.  Each field is a distinct obligation so retry never repeats
  -- a cleanup step that already succeeded.
  type Overlay_Cleanup_Obligation is record
    owned_widget        : Guiyom.Widget.Widget_Access := null;
    widget_retain       : Guiyom.Widget.Widget_Access := null;
    owner_retain        : Guiyom.Widget.Widget_Access := null;
    focus_return_target : Guiyom.Widget.Widget_Access := null;
    focus_redirect_pending : Boolean := False;
    restore_focus        : Boolean := False;
  end record;

  function overlay_cleanup_is_empty (cleanup : Overlay_Cleanup_Obligation)
  return Boolean;

  function overlay_cleanup_is_empty (cleanup : Overlay_Cleanup_Obligation)
  return Boolean is
  begin
    return cleanup.owned_widget = null and then
      cleanup.widget_retain = null and then
      cleanup.owner_retain = null and then
      cleanup.focus_return_target = null and then
      not cleanup.focus_redirect_pending and then
      not cleanup.restore_focus;
  end overlay_cleanup_is_empty;

  package Overlay_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Overlay_Entry);

  subtype Popup_Chain_Index is Positive range
    1 .. Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH;
  type Popup_Chain_Id_Array is array (Popup_Chain_Index) of Overlay_Id;

  package Prepared_Combo_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Combo_Prepared.Candidate_Access);
  package Prepared_Button_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Button_Prepared.Candidate_Access);
  package Prepared_Frame_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Frame_Prepared.Candidate_Access);
  package Prepared_Switch_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Switch_Prepared.Candidate_Access);
  package Prepared_Progress_Bar_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Progress_Bar_Prepared.Candidate_Access);
  package Prepared_Scroll_Bar_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Scroll_Bar_Prepared.Candidate_Access);
  package Prepared_Image_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Image_Prepared.Candidate_Access);
  package Prepared_Image_Button_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Image_Button_Prepared.Candidate_Access);
  package Prepared_Hyperlink_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive,
     Element_Type => Hyperlink_Prepared.Candidate_Access);
  package Prepared_Check_Box_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Check_Box_Prepared.Candidate_Access);
  package Prepared_Radio_Button_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Radio_Button_Prepared.Candidate_Access);

  package Prepared_Label_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Label_Prepared.Candidate_Access);

  package Prepared_Field_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Field_Prepared.Candidate_Access);

  package Prepared_Box_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Box_Prepared.Candidate_Access);
  package Prepared_Form_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Form_Prepared.Candidate_Access);

  -- One ordered, non-owning root-child plan. The existing candidate slots
  -- exclusively retain Widgets and Provider resources; these borrowed links
  -- remain valid until those slots settle, and never release a resource.
  -- A separate Scroll guard remains mandatory for paired-axis publication.
  -- Mixed owner storage is distinct from the seven-pair Scroll API.
  MAX_SCROLL_OWNERS : constant := 8;
  subtype Scroll_Owner_Index is Positive range 1 .. MAX_SCROLL_OWNERS;
  subtype Optional_Scroll_Index is Natural range 0 .. MAX_SCROLL_OWNERS;
  type Scroll_Owner_Kind is
    (Standalone_View, Paired_Row_View, Direct_Stack_View, Paired_Stack_View,
     Framed_Stack_List);
  type Scroll_Owner_Slot is record
    candidate : View_Prepared.Candidate_Access := null;
    -- Same durable owner slot; precisely one pointer may be occupied.
    list_candidate : List_Prepared.Candidate_Access := null;
    widget, parent : Guiyom.Widget.Widget_Access := null;
    constraints : Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.unbounded_limit),
       vertical => (0, Guiyom.unbounded_limit));
    measurement_only : Boolean := False;
    direct_row : Boolean := False;
    kind : Scroll_Owner_Kind := Paired_Row_View;
    parent_position : Positive := 1;
    parent_constraints : Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.unbounded_limit),
       vertical => (0, Guiyom.unbounded_limit));
    parent_allocation : Guiyom.Rect := (others => 0);
  end record;
  type Scroll_Owner_Slots is array (Scroll_Owner_Index) of Scroll_Owner_Slot;
  type Container_Stage_Kind is
    (Box_Stage, Form_Stage, Grid_Stage, Scroll_Stage);
  type Container_Stage (kind : Container_Stage_Kind := Box_Stage) is record
    position : Positive := 1;
    widget : Guiyom.Widget.Widget_Access := null;
    revision : Interfaces.Unsigned_64 := 0;
    case kind is
      when Box_Stage =>
        box : Box_Prepared.Candidate_Access := null;
        -- Borrowed Window-owned Form candidate for exactly one immediate
        -- Box child. No candidate/resource is owned by this ordered plan.
        nested_form : Form_Prepared.Candidate_Access := null;
        nested_form_widget : Guiyom.Widget.Widget_Access := null;
        nested_menu : Menu_Prepared.Candidate_Access := null;
        nested_menu_widget : Guiyom.Widget.Widget_Access := null;
        -- Indices borrow the original Window's durable owners. A recapture
        -- replaces that same slot; no plan retains a stale candidate alias.
        first_scroll : Optional_Scroll_Index := 0;
        scroll_count : Optional_Scroll_Index := 0;
      when Form_Stage => form : Form_Prepared.Candidate_Access := null;
      when Grid_Stage => grid : Grid_Prepared.Candidate_Access := null;
      when Scroll_Stage => scroll_index : Optional_Scroll_Index := 0;
    end case;
  end record;
  package Container_Stage_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Container_Stage);

  -- Whole-tree admission and immediate-root revision storage have distinct
  -- scopes. Keep both existing limits until measured capacity tests justify
  -- independently changing either one.
  MAX_PREPARED_NODES : constant :=
    Guiyom.Widget.MAX_PREPARED_TREE_NODES;
  MAX_PREPARED_ROOT_CHILDREN : constant := 256;
  type Prepared_Revision_Array is array
    (Positive range 1 .. MAX_PREPARED_ROOT_CHILDREN)
    of Interfaces.Unsigned_64;

  type Theme_Definition_Access is access all Guiyom.Theme.Definition;

  function create_initial_theme return Theme_Definition_Access;

  type Object is new Guiyom.Widget.Object and Guiyom.Widget.Root_Endpoint with record
    selection_restage_head : Selection_Presentation.Selection_Restage_Node_Access := null;
    selection_restage_tail : Selection_Presentation.Selection_Restage_Node_Access := null;
    -- One intrusive list: ready prefix, then staging-waiting suffix.
    selection_restage_ready_tail : Selection_Presentation.Selection_Restage_Node_Access := null;
    context  : Guiyom.Session.Context_Access := null;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    vtable   : Window_VTable_Access := null;
    title    : Ada.Strings.Unbounded.Unbounded_String;
    creation_policy : Guiyom.Window_Creation_Policy :=
      Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
    ordinary_compact_failures_for_test : access Natural := null;
    ordinary_selection_hook_for_test : Ordinary_Selection_Test_Hook := null;
    ordinary_show_allocation_failure_for_test : Boolean := False;
    ordinary_hide_allocation_failure_for_test : Boolean := False;
    ordinary_attempt : Guiyom.Display_Channels.Presentation_Key;
    ordinary_control : Guiyom.Display_Channels.Ordinary_Presentation_Access := null;
    prepared_input_qualified : Boolean := False;
    focus    : Guiyom.Widget.Focus.Context;

    -- Opt-in finite root pane; the ordinary Window/hosted popup path is unchanged.
    -- The sole child remains the storage owner. This borrowed identity is only
    -- compared until membership has been validated under this Window LCBS.
    strict_panes : Boolean := False;
    compact_panes : Boolean := False;
    strict_root : Guiyom.Widget.Widget_Access := null;
    strict_after_layout : Strict_Root_After_Layout_Callback := null;
    strict_invalidate_layout : Strict_Root_Invalidate_Layout_Callback := null;
    -- Coalesced consumed opportunity, not a deadline or stored input claim.
    strict_repeat_deferred : Boolean := False;
    strict_root_extent : Guiyom.Size := (0, 0);
    strict_ready : Boolean := False;
    strict_layout_revision : Interfaces.Unsigned_64 := 0;
    strict_theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    strict_configuration_revision : Guiyom.Protocol.Window_Control.Configuration_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
    strict_popup_revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
      Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
    strict_hide_pending : Boolean := False;
    strict_suffix_pending : Natural := 0;
    strict_failed_chain : Popup_Chain_Id_Array := [others => NULL_OVERLAY_ID];
    strict_failed_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    strict_failed_layout : Interfaces.Unsigned_64 := 0;
    strict_failed_theme : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    strict_failed_configuration : Guiyom.Protocol.Window_Control.Configuration_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
    strict_failed_popup : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
      Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;

    -- Derived projection of the logical Focus.Context into the external text
    -- input provider. Focus.Context remains the sole LCBS focus authority.
    text_focus_published : Guiyom.Widget.Widget_Access := null;
    text_focus_published_activation : Guiyom.Text_Input.Activation_Epoch
                                   := Guiyom.Text_Input.NO_ACTIVATION;
    text_focus_dirty     : Boolean := False;
    text_focus_retire_required : Boolean := False;
    text_focus_flush_mutex : Guiyom.Mutex;
    text_focus_flush_owner : Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Null_Task_Id;
    pragma Atomic (text_focus_flush_owner);

    theme_definition : Theme_Definition_Access := create_initial_theme;
    theme_revision   : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;

    -- One root-font scalar result; no model/content scan or per-List worker.
    line_metric_requested : Boolean := False;
    line_metric_busy : Boolean := False;
    line_metric_key_valid : Boolean := False;
    line_metric_failed : Boolean := False;
    line_metric_height : Guiyom.Coord := 0;
    line_metric_font : Guiyom.Fonts.Description;
    line_metric_factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    -- Scratch ownership survives an uncertain release. The active Window call
    -- lease prevents typography cleanup while the off-LCBS operation is active.
    line_metric_layout : Guiyom.Text_Layout.Layout_Access := null;
    line_metric_cleanup_uncertain : Boolean := False;

    -- One bounded whole-root pass. Candidate slots remain durable until every
    -- release settles; quarantine prevents typography/runtime teardown.
    -- Immutable identity borrowed from the Registry-owned typography runtime.
    -- An arbitrary public Widget factory rebind is not covered by its lease.
    prepared_runtime_factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    prepared_labels : Prepared_Label_Vectors.Vector;
    prepared_hidden_labels : Prepared_Label_Vectors.Vector;
    prepared_fields : Prepared_Field_Vectors.Vector;
    prepared_boxes : Prepared_Box_Vectors.Vector;
    prepared_forms : Prepared_Form_Vectors.Vector;
    -- Borrowed, ordered root-container stages; candidate vectors/pointers
    -- above and below are the exclusive resource and lifetime owners.
    prepared_containers : Container_Stage_Vectors.Vector;
    -- Exactly one direct Window-owned bounded Grid may be admitted.
    prepared_grid : Grid_Prepared.Candidate_Access := null;
    -- One bounded collection owns every retained Viewport candidate. The
    -- existing admission predicates still admit only their proven shapes.
    prepared_scrolls : Scroll_Owner_Slots;
    prepared_scroll_count : Optional_Scroll_Index := 0;
    -- The sole Menu_Bar may be direct or the first child of an outer Column.
    prepared_menu_bar : Menu_Prepared.Candidate_Access := null;
    prepared_combos : Prepared_Combo_Vectors.Vector;
    prepared_buttons : Prepared_Button_Vectors.Vector;
    prepared_frames : Prepared_Frame_Vectors.Vector;
    prepared_switches : Prepared_Switch_Vectors.Vector;
    prepared_progress_bars : Prepared_Progress_Bar_Vectors.Vector;
    prepared_scroll_bars : Prepared_Scroll_Bar_Vectors.Vector;
    prepared_images : Prepared_Image_Vectors.Vector;
    prepared_image_buttons : Prepared_Image_Button_Vectors.Vector;
    prepared_hyperlinks : Prepared_Hyperlink_Vectors.Vector;
    prepared_check_boxes : Prepared_Check_Box_Vectors.Vector;
    prepared_radio_buttons : Prepared_Radio_Button_Vectors.Vector;
    prepared_child_count : Natural := 0;
    prepared_child_revisions : Prepared_Revision_Array := [others => 0];
    prepared_retired_batch : Guiyom.Render_Commands.Batch;
    prepared_retired_batch_pending : Boolean := False;
    prepared_retired_batch_attempted : Boolean := False;
    initial_composition_active : Boolean := False;
    initial_composition_owner : Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Null_Task_Id;
    quarantined_initial_child_hold : Guiyom.Widget.Widget_Access := null;
    construction_boundary_uncertain : Boolean := False;
    -- Terminal quarantine owns the exact parent call lease, without releasing
    -- it through Session locks while this child's LCBS ownership is uncertain.
    quarantined_transient_call : Guiyom.Session_Internals.Window_Call_Lease;
    initial_typography_active : Boolean := False;
    initial_text_factor : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
    prepared_layout_busy : Boolean := False;
    prepared_layout_quarantined : Boolean := False;
    pragma Atomic (prepared_layout_quarantined);
    -- Test-only owner-local fault at the shared post-child/pre-root commit
    -- boundary. No failure injection authority leaks outside this Window.
    test_fail_next_prepared_root_commit : Boolean := False;
    prepared_paint_required : Boolean := False;
    prepared_paint_deferred : Boolean := False;
    prepared_root_revision : Interfaces.Unsigned_64 := 0;
    -- Geometry seed is not paint or publication authority. Last is terminal.
    geometry_revision : Interfaces.Unsigned_64 := 0;
    prepared_geometry_revision : Interfaces.Unsigned_64 := 0;
    prepared_geometry_seed_valid : Boolean := False;
    pragma Atomic (prepared_geometry_seed_valid);
    prepared_theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    prepared_configuration_revision :
      Guiyom.Protocol.Window_Control.Configuration_Revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;

    cached_batch : Guiyom.Render_Commands.Batch;
    dirty_rect   : Guiyom.Rect := (0, 0, 0, 0);

    is_paint_pending    : Boolean := False;
    paint_rearm_pending : Boolean := False;
    is_layout_pending   : Boolean := True;
    animation_requested : Boolean := False;
    animation_next_at   : Ada.Real_Time.Time := Ada.Real_Time.Time_Last;
    pragma atomic (is_paint_pending);
    pragma atomic (is_layout_pending);

    is_realized : Boolean := False;
    surface_source_generation : Interfaces.Unsigned_64 := 0;
    strict_ready_attempt_revision : Guiyom.Window_Control.Control_Revision := 0;
    surface_configuration :
      Guiyom.Protocol.Window_Control.Surface_Configuration :=
        (revision =>
           Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION,
         scales => Guiyom.DEFAULT_SCALE,
         logical_client_size => (present => False),
         physical_render_size => (present => False),
         presentation_available => False);
    last_surface_observation_sequence :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence :=
        Guiyom.Protocol.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE;
    initial_client_size : Guiyom.Size := (width => 1, height => 1);
    pending_client_size :
      Guiyom.Protocol.Window_Control.Pending_Client_Size_Request;
    client_size_limits :
      Guiyom.Protocol.Window_Control.Client_Size_Limits :=
        Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS;
    resizable : Boolean := True;
    fixed_size_anchor :
      Guiyom.Protocol.Window_Control.Optional_Client_Size;
    size_control_revision :
      Guiyom.Protocol.Window_Control.Size_Control_Revision :=
        Guiyom.Protocol.Window_Control.INITIAL_SIZE_CONTROL_REVISION;

    position_target :
      Guiyom.Protocol.Window_Control.Optional_Position_Target;
    position_control_revision :
      Guiyom.Protocol.Window_Control.Position_Control_Revision :=
        Guiyom.Protocol.Window_Control.INITIAL_POSITION_CONTROL_REVISION;

    is_modal      : Boolean := False;
    dismissal_policy : Guiyom.Widget.Window.Dismissal_Policy :=
      Guiyom.Widget.Window.Destroy_On_Close;
    close_dispatch_active : Boolean := False;
    close_destroy_claimed : Boolean := False;
    parent_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
    control_revision :
      Guiyom.Protocol.Window_Control.Control_Revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;
    destroy_identity :
      Guiyom.Protocol.Window_Control.Command_Identity := (others => <>);
    destroy_identity_captured : Boolean := False;

    -- One Window LCBS hover authority shared by the ordinary tree and active
    -- overlays. A non-Window target owns one live retain while published here.
    hovered_widget : Guiyom.Widget.Widget_Access := null;

    -- DND-01 owns exactly one bounded same-Window logical transaction.  Source
    -- and target each own one retain while published here.  The payload is the
    -- fixed-size backend-neutral Offer; no borrowed application storage crosses
    -- event or lifetime boundaries.
    dnd_active     : Boolean := False;
    dnd_generation : Interfaces.Unsigned_64 := 0;
    dnd_source     : Guiyom.Widget.Widget_Access := null;
    dnd_root_claim : Pointer_Capture.Claim := Pointer_Capture.NO_CLAIM;
    dnd_source_claim : Pointer_Capture.Claim := Pointer_Capture.NO_CLAIM;
    dnd_target     : Guiyom.Widget.Widget_Access := null;
    dnd_offer      : Guiyom.DnD.Offer := Guiyom.DnD.EMPTY_OFFER;

    -- One Window-owned Tooltip presentation. The source owns one liveness
    -- retain only while logically active; the private view is allocated once
    -- on first use and remains owned by the Window overlay list until teardown.
    tooltip_source : Guiyom.Widget.Widget_Access := null;
    tooltip_trigger : Tooltip_Trigger_Kind := No_Tooltip_Trigger;
    active_tooltip_text : Guiyom.Widget.Tooltip_Text_Snapshot;
    tooltip_source_text_revision : Guiyom.Widget.Tooltip_Text_Revision :=
      Guiyom.Widget.INITIAL_TOOLTIP_TEXT_REVISION;
    tooltip_view : Tooltip_View_Access := null;
    tooltip_overlay_id : Overlay_Id := NULL_OVERLAY_ID;
    tooltip_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    tooltip_configuration_revision :
      Guiyom.Protocol.Window_Control.Configuration_Revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
    tooltip_window_size : Guiyom.Size := (width => 0, height => 0);
    tooltip_source_x : Guiyom.Coord := 0;
    tooltip_source_y : Guiyom.Coord := 0;
    tooltip_source_height : Guiyom.Extent := 0;
    fail_next_tooltip_construction_for_test : Boolean := False;

    destroy_requested : Boolean := False;
    pragma atomic (destroy_requested);

    overlays        : Overlay_Vectors.Vector;
    next_overlay_id : Overlay_Id := 1;
    overlay_dispatch_depth  : Natural := 0;
    overlay_pending_compact : Boolean := False;
    -- One bounded authoritative popup chain. Index 1 is the root; no parallel
    -- root-id mirror is maintained.
    popup_chain_ids : Popup_Chain_Id_Array := [others => NULL_OVERLAY_ID];
    popup_chain_depth : Natural range
      0 .. Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH := 0;
    popup_publication_revision :
      Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
        Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
    popup_owner : Guiyom.Widget.Widget_Access := null;
  end record;

  overriding function listener_dispatch_allowed (self : in out Object)
  return Boolean;

  overriding procedure capture_theme_locked
    (self       : in out Object;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision);

  overriding procedure capture_scales_locked
    (self   : in out Object;
     scales : out Guiyom.Scale_Set);

  overriding procedure root_set_visible
    (self  : in out Object;
     state : Boolean);

  overriding function root_get_scales
    (self : in out Object) return Guiyom.Scale_Set;

  overriding procedure finalize_impl (self : in out Object);
  overriding procedure on_destroying (self : in out Object);

  overriding procedure root_request_widget_focus
    (self           : in out Object;
     target         : Guiyom.Widget.Widget_Access;
     transition     : in out Guiyom.Widget.Focus_Transition;
     indicator_policy : Guiyom.Widget.Focus_Indicator_Policy :=
       Guiyom.Widget.Show_Indicator;
     only_if_current : Boolean := False);

  overriding procedure root_redirect_focus_if_within
    (self              : in out Object;
     subtree           : Guiyom.Widget.Widget_Access;
     fallback          : Guiyom.Widget.Widget_Access;
     transition        : in out Guiyom.Widget.Focus_Transition;
     exact_target_only : Boolean := False);

  overriding procedure root_deliver_focus_transition
    (self       : in out Object;
     transition : in out Guiyom.Widget.Focus_Transition);

  overriding procedure root_reconcile_text_input_focus
    (self : in out Object);

  procedure mark_text_input_focus_dirty_locked (self : Ref);
  procedure reconcile_external_text_focus (self : Ref);

  overriding procedure root_invalidate
    (self       : in out Object;
     dirty_area : Guiyom.Rect);

  overriding procedure root_invalidate_layout (self : in out Object);
  overriding procedure root_invalidate_scroll_arrangement
    (self : in out Object; handled : in out Boolean);
  overriding procedure root_note_geometry_change (self : in out Object);
  overriding procedure root_default_line_height
    (self : in out Object; height : in out Guiyom.Coord);


  overriding function root_request_animation_frames
    (self : in out Object;
     span : Duration) return Boolean;

  overriding function root_request_temporal_deadline
    (self     : in out Object;
     deadline : Ada.Real_Time.Time) return Boolean;

  procedure advance_animation_tick (self : in out Object'class);

  overriding procedure on_paint (self : in out Object);

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch);

  procedure dispatch_root_event
    (self  : Ref;
     ev_id : Guiyom.Events.Event_Type;
     ev    : access constant Guiyom.Events.Event);

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access);

  overriding procedure on_image_resource_factory_changed
    (self     : in out Object;
     previous : Guiyom.Image_Resource_Factory.Factory_Access;
     current  : Guiyom.Image_Resource_Factory.Factory_Access);

  overriding procedure on_image_resource_factory_refresh (self : in out Object);

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect);

  procedure retire_tooltip
    (self             : Ref;
     schedule_repaint : Boolean := True);

  procedure activate_tooltip
    (self             : Ref;
     source           : Guiyom.Widget.Widget_Access;
     trigger          : Tooltip_Trigger_Kind;
     schedule_repaint : Boolean := True);

  procedure activate_focus_tooltip (self : Ref);
  procedure reconcile_active_tooltip (self : Ref);

  function listener_dispatch_allowed (self : in out Object) return Boolean is
  begin
    return self.context /= null and then
      Guiyom.Session.Widget_Bridge.window_listener_dispatch_allowed
        (self.context.all,
         self.identity,
         Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access)));
  end listener_dispatch_allowed;

  type Theme_Change is
    (No_Theme_Change, Paint_Only, Measure_Changed);

  procedure free_theme_definition is new Ada.Unchecked_Deallocation
    (Object => Guiyom.Theme.Definition,
     Name   => Theme_Definition_Access);

  function classify_theme_change
    (current   : Guiyom.Theme.Definition;
     candidate : Guiyom.Theme.Definition)
  return Theme_Change is
  begin
    if current = candidate then
      return No_Theme_Change;
    elsif current.typography /= candidate.typography or else
          current.metrics /= candidate.metrics
    then
      return Measure_Changed;
    end if;

    return Paint_Only;
  end classify_theme_change;

  function create_initial_theme return Theme_Definition_Access
  is
    result : Theme_Definition_Access := null;
  begin
    result := new Guiyom.Theme.Definition'
      (Guiyom.Theme.default_definition);

    Guiyom.Theme.validate (result.all);
    return result;
  exception
    when others =>
      free_theme_definition (result);
      raise;
  end create_initial_theme;

  function create_tooltip_view return Tooltip_View_Access
  is
    view   : Tooltip_View_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
  begin
    view := new Tooltip_View;
    view.inner_label := Guiyom.Widget.Label.create ("");
    view.inner_label.set_hit_test_enabled (False);
    view.inner_label.set_visible (True);
    view.set_hit_test_enabled (False);
    view.set_focusable (False);
    view.set_visible (False);
    view.add_child (Guiyom.Widget.Widget_Access(view.inner_label));
    return view;
  exception
    when others =>
      if view /= null then
        widget := Guiyom.Widget.Widget_Access(view);
        Guiyom.Widget.destroy (widget);
      end if;
      raise;
  end create_tooltip_view;

  procedure set_tooltip_view_text
    (self : in out Tooltip_View;
     text : String) is
  begin
    if self.inner_label = null then
      raise Program_Error with
        "Guiyom.Widget.Window: Tooltip view has no Label";
    end if;
    self.inner_label.set_text (text);
  end set_tooltip_view_text;

  overriding function on_measure
    (self        : in out Tooltip_View;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    theme : constant Guiyom.Theme.Definition := self.get_theme;
    scale : constant Guiyom.Scale_Set := self.get_scales;
    padding_x : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (theme.metrics.control_padding_horizontal, scale.display_scale);
    padding_y : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (theme.metrics.control_padding_vertical, scale.display_scale);
    horizontal_inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (padding_x, 2);
    vertical_inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (padding_y, 2);
    child_result : Guiyom.Measure_Result;
  begin
    if self.inner_label = null then
      return
        (minimum   => (width => 0, height => 0),
         preferred => (width => 0, height => 0));
    end if;

    self.inner_label.measure
      (Guiyom.Widget.loose_constraints
         (constraints, horizontal_inset, vertical_inset));
    child_result := self.inner_label.get_measure_result;

    return
      (minimum =>
         (width => Guiyom.Widget.saturating_add
            (child_result.minimum.width, horizontal_inset),
          height => Guiyom.Widget.saturating_add
            (child_result.minimum.height, vertical_inset)),
       preferred =>
         (width => Guiyom.Widget.saturating_add
            (child_result.preferred.width, horizontal_inset),
          height => Guiyom.Widget.saturating_add
            (child_result.preferred.height, vertical_inset)));
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Tooltip_View;
     allocated_rect : Guiyom.Rect)
  is
    theme : constant Guiyom.Theme.Definition := self.get_theme;
    scale : constant Guiyom.Scale_Set := self.get_scales;
    width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.width);
    height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.height);
    requested_x : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (theme.metrics.control_padding_horizontal, scale.display_scale);
    requested_y : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (theme.metrics.control_padding_vertical, scale.display_scale);
    pad_x : constant Guiyom.Extent := Guiyom.Extent'min (requested_x, width);
    pad_y : constant Guiyom.Extent := Guiyom.Extent'min (requested_y, height);
    inset_x : constant Guiyom.Extent :=
      Guiyom.Extent'min (width, Guiyom.Widget.saturating_multiply (pad_x, 2));
    inset_y : constant Guiyom.Extent :=
      Guiyom.Extent'min (height, Guiyom.Widget.saturating_multiply (pad_y, 2));
  begin
    if self.inner_label /= null then
      self.inner_label.arrange
        ((x      => Guiyom.Coord(pad_x),
          y      => Guiyom.Coord(pad_y),
          width  => Guiyom.Coord(width - inset_x),
          height => Guiyom.Coord(height - inset_y)));
    end if;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Tooltip_View;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    theme : constant Guiyom.Theme.Definition := self.get_theme;
    scale : constant Guiyom.Scale_Set := self.get_scales;
    width : constant Guiyom.Extent := Guiyom.Widget.to_extent (self.get_width);
    height : constant Guiyom.Extent := Guiyom.Widget.to_extent (self.get_height);
    half_minor : constant Guiyom.Extent := Guiyom.Extent'min (width, height) / 2;
    border_width : constant Guiyom.Extent :=
      Guiyom.Extent'min
        (Guiyom.Widget.to_physical_extent
           (theme.metrics.control_border_width, scale.display_scale),
         half_minor);
    radius : constant Guiyom.Extent :=
      Guiyom.Extent'min
        (Guiyom.Widget.to_physical_extent
           (theme.metrics.control_corner_radius, scale.display_scale),
         half_minor);
  begin
    if width > 0 and then height > 0 then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action          => Guiyom.Render_Commands.Inset_Round_Rect,
            rrx             => 0,
            rry             => 0,
            rrw             => Guiyom.Coord(width),
            rrh             => Guiyom.Coord(height),
            rr_radius       => Guiyom.Coord(radius),
            rr_fill_color   => theme.palette.surface,
            rr_border_color => theme.palette.border,
            rr_border_width => Guiyom.Coord(border_width)));
    end if;

    self.draw_visible_children (batch);
  end on_draw;

  procedure capture_theme_locked
    (self       : in out Object;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision) is
  begin
    if self.lifecycle_state /=
       Guiyom.Protocol.Widget_Lifecycle.Alive
    then
      raise Program_Error with
        "Guiyom.Widget.Window: Theme boundary is not Alive";
    elsif self.theme_definition = null then
      raise Program_Error with
        "Guiyom.Widget.Window: missing owned Theme";
    end if;

    definition := self.theme_definition.all;
    revision   := self.theme_revision;
  end capture_theme_locked;

  function logical_typography_scales (self : Object) return Guiyom.Scale_Set is
  begin
    if self.initial_typography_active then
      return (display_scale => Guiyom.UNIT_SCALE,
              text_scale_factor => self.initial_text_factor,
              font_scale => self.initial_text_factor);
    end if;
    return self.surface_configuration.scales;
  end logical_typography_scales;

  procedure capture_scales_locked
    (self   : in out Object;
     scales : out Guiyom.Scale_Set) is
  begin
    if self.lifecycle_state /=
       Guiyom.Protocol.Widget_Lifecycle.Alive
    then
      raise Program_Error with
        "Guiyom.Widget.Window: Scale boundary is not Alive";
    end if;

    scales := logical_typography_scales(self);
  end capture_scales_locked;

  procedure release_owned_theme (self : in out Object)
  is
    definition : Theme_Definition_Access := null;
    lock_token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (lock_token);
    begin
      definition            := self.theme_definition;
      self.theme_definition := null;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    free_theme_definition (definition);
  end release_owned_theme;

  package Destroy_Vectors is new Ada.Containers.Vectors
    (index_type   => Positive,
     element_type => Guiyom.Widget.Widget_Access);

  -----------------------------------------------------------------------------
  -- Mark overlay for deferred removal.
  -----------------------------------------------------------------------------
  function popup_root_id_locked (self : Object) return Overlay_Id is
  begin
    if self.popup_chain_depth = 0 then
      return NULL_OVERLAY_ID;
    end if;
    return self.popup_chain_ids(1);
  end popup_root_id_locked;

  function popup_chain_depth_for_id_locked
    (self : Object;
     id   : Overlay_Id) return Natural is
  begin
    if id = NULL_OVERLAY_ID or else self.popup_chain_depth = 0 then
      return 0;
    end if;

    for depth in 1 .. self.popup_chain_depth loop
      if self.popup_chain_ids(Popup_Chain_Index(depth)) = id then
        return depth;
      end if;
    end loop;
    return 0;
  end popup_chain_depth_for_id_locked;

  -- The caller owns Window structural LCBS. Generic overlays can retain an
  -- independent boundary, whereas popup roots share the Window boundary.
  procedure acquire_overlay_boundary_locked
    (self : in out Object; target : Guiyom.Widget.Widget_Access;
     token : out Guiyom.Widget.Lock_Token; acquired : out Boolean)
  is
    shared : Boolean;
  begin
    acquired := False;
    target.boundary_publication_mutex.lock;
    shared := not target.is_lock_boundary and then
      target.cached_lock_target =
        Guiyom.Widget.Widget_Access'(self'unchecked_access) and then
      Guiyom.Boundary_Lifetime."="
        (target.cached_lock_generation,
         Guiyom.Boundary_Lifetime.current_generation
           (self.boundary_lifetime, self'address));
    target.boundary_publication_mutex.unlock;
    if not shared then
      target.acquire (token);
      acquired := True;
    end if;
  end acquire_overlay_boundary_locked;

  procedure release_overlay_boundary
    (token : in out Guiyom.Widget.Lock_Token; acquired : in out Boolean) is
  begin
    if acquired then
      acquired := False;
      Guiyom.Widget.release (token);
    end if;
  end release_overlay_boundary;

  procedure mark_overlay_entry_for_removal_locked
    (self : in out Object;
     id   : Overlay_Id) is
  begin
    if id = NULL_OVERLAY_ID or else self.overlays.is_empty then
      return;
    end if;

    for i in self.overlays.first_index .. self.overlays.last_index loop
      if self.overlays(i).id = id then
        if self.overlays(i).active and then self.overlays(i).widget /= null then
          declare
            token : Guiyom.Widget.Lock_Token;
            acquired : Boolean := False;
          begin
            acquire_overlay_boundary_locked
              (self, self.overlays(i).widget, token, acquired);
            begin
              Guiyom.Widget.invalidate_pointer_subtree_locked
                (self.overlays(i).widget.all,
                  (if self.strict_panes then Guiyom.Widget.All_Input
                   else Guiyom.Widget.Pointer_Input));
            exception
              when others =>
                release_overlay_boundary (token, acquired);
                raise;
            end;
            release_overlay_boundary (token, acquired);
          end;
        end if;
        self.overlays(i).active := False;
        self.overlays(i).empty_focus_generation := Guiyom.Widget.Focus.NO_GENERATION;
        self.overlay_pending_compact := True;
        return;
      end if;
    end loop;
  end mark_overlay_entry_for_removal_locked;

  procedure clear_popup_chain_from_depth_locked
    (self        : in out Object;
     first_depth : Positive)
  is
    old_depth : constant Natural := self.popup_chain_depth;
  begin
    if old_depth = 0 or else first_depth > old_depth then
      return;
    end if;

    for depth in reverse first_depth .. old_depth loop
      declare
        index : constant Popup_Chain_Index := Popup_Chain_Index(depth);
        id    : constant Overlay_Id := self.popup_chain_ids(index);
      begin
        mark_overlay_entry_for_removal_locked (self, id);
        self.popup_chain_ids(index) := NULL_OVERLAY_ID;
        self.popup_chain_depth := depth - 1;
      end;
    end loop;

    self.popup_chain_depth := first_depth - 1;
    if self.popup_chain_depth = 0 then
      self.popup_owner := null;
    end if;
  end clear_popup_chain_from_depth_locked;

  -----------------------------------------------------------------------------
  -- Mark overlay for deferred removal.
  -----------------------------------------------------------------------------
  procedure mark_overlay_for_removal
    (self : in out Object;
     id   : Overlay_Id)
  is
    depth : constant Natural := popup_chain_depth_for_id_locked (self, id);
  begin
    -- Removal may race with dispatch or another hide. A missing ID means that
    -- the requested logical removal has already completed.
    if id = NULL_OVERLAY_ID then
      return;
    end if;

    if depth /= 0 then
      clear_popup_chain_from_depth_locked (self, Positive(depth));
    else
      mark_overlay_entry_for_removal_locked (self, id);
    end if;
  end mark_overlay_for_removal;

  function presented_strict_pane_locked (self : Object)
    return Guiyom.Widget.Widget_Access is
  begin
    if self.children.length /= 1 or else
       self.children.first_element /= self.strict_root
    then return null; end if;
    if not self.compact_panes or else self.popup_chain_depth = 0 then
      return self.strict_root;
    end if;
    for item of self.overlays loop
      if item.active and then
         item.id = self.popup_chain_ids(Popup_Chain_Index(self.popup_chain_depth))
      then return item.widget; end if;
    end loop;
    return null;
  end presented_strict_pane_locked;

  function ordinary_input_current_locked (self : Object) return Boolean is
    (self.creation_policy.role /= Guiyom.Ordinary_Menu_Window or else
     (self.ordinary_control /= null and then
      self.ordinary_control.permits_input (self.ordinary_attempt)));

  function strict_root_current_locked (self : Object) return Boolean is
    (not self.strict_panes or else
     (self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
      self.strict_ready and then not self.is_layout_pending and then
       not self.strict_hide_pending and then self.strict_suffix_pending = 0 and then
      self.children.length = 1 and then
      self.children.first_element = self.strict_root and then
      self.strict_layout_revision = self.layout_input_revision and then
      self.strict_theme_revision = self.theme_revision and then
      self.strict_configuration_revision = self.surface_configuration.revision and then
      self.strict_popup_revision = self.popup_publication_revision));

  function complete_content_fits
    (measured : Guiyom.Measure_Result; available : Guiyom.Size) return Boolean is
    (available.width > 0 and then available.height > 0 and then
     measured.minimum.width <= available.width and then
     measured.minimum.height <= available.height and then
     measured.preferred.width <= available.width and then
     measured.preferred.height <= available.height and then
     measured.preferred.width < Guiyom.Extent(Guiyom.Coord'Last) and then
     measured.preferred.height < Guiyom.Extent(Guiyom.Coord'Last));

  function compact_content_fits
    (measured : Guiyom.Measure_Result; available : Guiyom.Size) return Boolean is
    (available.width > 0 and then available.height > 0 and then
     measured.minimum.width <= available.width and then
     measured.minimum.height <= available.height and then
     measured.preferred.width < Guiyom.Extent(Guiyom.Coord'Last) and then
     measured.preferred.height < Guiyom.Extent(Guiyom.Coord'Last));

  procedure reject_strict_layout_locked (self : in out Object) is
  begin
    self.strict_ready := False;
    self.strict_hide_pending := True;
    self.strict_suffix_pending := 0;
    self.strict_failed_control := self.control_revision;
    self.strict_failed_layout := self.layout_input_revision;
    self.strict_failed_theme := self.theme_revision;
    self.strict_failed_configuration := self.surface_configuration.revision;
    self.strict_failed_popup := self.popup_publication_revision;
    Guiyom.Widget.invalidate_pointer_subtree_locked
      (Guiyom.Widget.Object'Class(self), Guiyom.Widget.All_Input);
  end reject_strict_layout_locked;

  procedure reject_presented_layout_locked (self : in out Object) is
    pane : Guiyom.Widget.Widget_Access;
  begin
    if not self.compact_panes or else self.popup_chain_depth = 0 then
      reject_strict_layout_locked(self);
      return;
    end if;
    pane := presented_strict_pane_locked(self);
    self.strict_ready := False;
    self.strict_repeat_deferred := False;
    self.strict_suffix_pending := self.popup_chain_depth;
    self.strict_failed_chain := self.popup_chain_ids;
    self.strict_failed_control := self.control_revision;
    self.strict_failed_layout := self.layout_input_revision;
    self.strict_failed_theme := self.theme_revision;
    self.strict_failed_configuration := self.surface_configuration.revision;
    self.strict_failed_popup := self.popup_publication_revision;
    if pane /= null then
      Guiyom.Widget.invalidate_pointer_subtree_locked(pane.all, Guiyom.Widget.All_Input);
    end if;
  end reject_presented_layout_locked;

  function clamp_popup_position
    (requested        : Guiyom.Coord;
     container_extent : Guiyom.Extent;
     popup_extent     : Guiyom.Extent) return Guiyom.Coord
  is
    maximum_position : Guiyom.Extent;
  begin
    if popup_extent >= container_extent then
      return 0;
    end if;

    maximum_position := container_extent - popup_extent;
    if requested <= 0 then
      return 0;
    elsif requested >= Guiyom.Coord(maximum_position) then
      return Guiyom.Coord(maximum_position);
    end if;

    return requested;
  end clamp_popup_position;

  -- An unpublished overlay is not a root layout child. set_parent_reference
  -- nevertheless advances its parent revision once. Preserve a validated root
  -- only across that exact structural change, never across virtual reentry or
  -- additional layout work. Saturation refuses reuse.
  procedure set_popup_parent_locked
    (self : in out Object; popup : not null Guiyom.Widget.Widget_Access;
     parent : Guiyom.Widget.Widget_Access)
  is
    was_current : constant Boolean := self.strict_panes and then
      strict_root_current_locked (self);
    layout_before : constant Interfaces.Unsigned_64 := self.layout_input_revision;
    control_before : constant Guiyom.Protocol.Window_Control.Control_Revision :=
      self.control_revision;
    root_before : constant Guiyom.Widget.Widget_Access := self.strict_root;
    extent_before : constant Guiyom.Size := self.strict_root_extent;
  begin
    Guiyom.Widget.set_parent_reference (Guiyom.Widget.Object(popup.all), parent);
    if was_current then
      if layout_before < Interfaces.Unsigned_64'Last - 1 and then
        self.layout_input_revision = layout_before + 1 and then
        self.control_revision = control_before and then
        self.strict_ready and then not self.is_layout_pending and then
        not self.strict_hide_pending and then self.strict_suffix_pending = 0 and then
        self.children.length = 1 and then self.strict_root = root_before and then
        self.children.first_element = root_before and then
        self.strict_root_extent = extent_before and then
        self.strict_theme_revision = self.theme_revision and then
        self.strict_configuration_revision = self.surface_configuration.revision and then
        self.strict_popup_revision = self.popup_publication_revision
      then
        self.strict_layout_revision := self.layout_input_revision;
      else
        self.invalidate_layout;
      end if;
    end if;
  end set_popup_parent_locked;

  procedure rollback_popup_preparation
    (self       : in out Object;
     widget     : Guiyom.Widget.Widget_Access;
     transition : in out Guiyom.Widget.Focus_Transition)
  is
    root_token : Guiyom.Widget.Lock_Token;
    widget_token : Guiyom.Widget.Lock_Token;
    root_locked : Boolean := False;
    widget_locked : Boolean := False;
  begin
    if widget = null then
      return;
    end if;
    self.acquire (root_token);
    root_locked := True;
    Guiyom.Widget.try_acquire_on_boundary
      (widget.all, Guiyom.Widget.Widget_Access'(self'unchecked_access),
       widget_token, widget_locked);
    if not widget_locked then
      -- Generic overlays may keep their own boundary. Never acquire a foreign
      -- Window if staging reentry has already moved the candidate elsewhere.
      Guiyom.Widget.try_acquire_on_boundary
        (widget.all, widget, widget_token, widget_locked);
    end if;
    if widget_locked and then
       widget.parent = Guiyom.Widget.Widget_Access'(self'unchecked_access)
    then
      -- Virtual staging may have focused the attached candidate. Retire that
      -- exact owner before the candidate publishes an independent boundary.
      root_redirect_focus_if_within (self, widget, null, transition);
      widget.cancel_temporal_subtree_locked;
      set_popup_parent_locked (self, widget, null);
    end if;
    if widget_locked then
      widget_locked := False;
      Guiyom.Widget.release (widget_token);
    end if;
    root_locked := False;
    Guiyom.Widget.release (root_token);
  exception
    when others =>
      if widget_locked then
        widget_locked := False;
        begin
          Guiyom.Widget.release (widget_token);
        exception
          when others =>
            null;
        end;
      end if;
      if root_locked then
        root_locked := False;
        begin
          Guiyom.Widget.release (root_token);
        exception
          when others =>
            null;
        end;
      end if;
      raise;
  end rollback_popup_preparation;

  function popup_publication_is_current_locked
    (self     : in out Object;
     id       : Overlay_Id;
     popup    : Guiyom.Widget.Widget_Access;
     owner    : Guiyom.Widget.Widget_Access;
     revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
    return Boolean
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);

    function belongs_here (target : Guiyom.Widget.Widget_Access)
      return Boolean
    is
      token : Guiyom.Widget.Lock_Token;
      acquired, alive : Boolean := False;
    begin
      if target = null then return False; end if;
      Guiyom.Widget.try_acquire_on_boundary
        (target.all, self_ref, token, acquired);
      if not acquired then return False; end if;
      alive := target.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive;
      acquired := False;
      Guiyom.Widget.release (token);
      return alive;
    exception
      when failure : others =>
        if acquired then
          acquired := False;
          begin Guiyom.Widget.release (token); exception when others => null; end;
        end if;
        Ada.Exceptions.reraise_occurrence (failure);
    end belongs_here;
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       popup_root_id_locked (self) /= id or else
       self.popup_publication_revision /= revision or else
       self.popup_owner /= owner
    then
      return False;
    end if;

    -- Publication retains plus the traversal guard protect both pointers.
    -- Probe only this exact Window: an unfocused owner may have moved to
    -- another Window while the old popup still owns its close capability.
    if not belongs_here (owner) or else not belongs_here (popup) then
      return False;
    end if;
    if popup.parent /= self_ref then return False; end if;
    for item of self.overlays loop
      if item.id = id then
        return item.active and then item.widget = popup and then
          item.owner = owner;
      end if;
    end loop;
    return False;
  end popup_publication_is_current_locked;

  function popup_width_constraints
    (client_width : Guiyom.Extent;
     anchor_width : Guiyom.Extent) return Guiyom.Axis_Constraints is
    ((minimum => Guiyom.Extent'Min (anchor_width, client_width),
      maximum => Guiyom.finite_limit (client_width)));

  function capture_popup_anchor_locked
    (self  : in out Object;
     owner : not null Guiyom.Widget.Widget_Access) return Guiyom.Rect
  is
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    result : Guiyom.Rect;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (owner.all, Guiyom.Widget.Widget_Access'(self'unchecked_access),
       token, acquired);
    if not acquired then
      raise Program_Error with
        "Window: popup anchor requires the hosting boundary";
    end if;
    if owner.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with "Window: popup anchor must be alive";
    end if;
    result := owner.get_geometry;
    owner.get_absolute_position (result.x, result.y);
    acquired := False;
    Guiyom.Widget.release (token);
    return result;
  exception
    when failure : others =>
      if acquired then
        acquired := False;
        begin Guiyom.Widget.release (token); exception when others => null; end;
      end if;
      Ada.Exceptions.reraise_occurrence (failure);
  end capture_popup_anchor_locked;

  -- Clip the mathematical endpoint before adding, including Coord'First.
  function clipped_popup_edge
    (origin : Guiyom.Coord;
     extent : Guiyom.Extent;
     limit  : Guiyom.Extent) return Guiyom.Extent
  is
  begin
    if origin >= limit then
      return limit;
    elsif origin >= 0 then
      return origin + Guiyom.Extent'Min (extent, limit - origin);
    elsif extent <= -(origin + 1) then
      return 0;
    else
      return Guiyom.Extent'Min (limit, extent - (-(origin + 1)) - 1);
    end if;
  end clipped_popup_edge;

  procedure arrange_popup_geometry_locked
    (self       : in out Object;
     popup      : Guiyom.Widget.Widget_Access;
     client     : Guiyom.Size;
     x          : in out Guiyom.Coord;
     y          : in out Guiyom.Coord;
     completed  : out Boolean;
     follow_owner_layout : Boolean := False;
     anchor     : Guiyom.Rect := (0, 0, 0, 0);
     id         : Overlay_Id := NULL_OVERLAY_ID;
     owner      : Guiyom.Widget.Widget_Access := null;
     revision   : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
       Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION)
  is
    size : Guiyom.Size;
    next_x, next_y : Guiyom.Coord;
    above, below_start, below : Guiyom.Extent;

    function still_current return Boolean is
      (id = NULL_OVERLAY_ID or else
       popup_publication_is_current_locked (self, id, popup, owner, revision));
  begin
    completed := False;
    popup.measure
      ((horizontal =>
          (if follow_owner_layout then
             popup_width_constraints
               (client.width, Guiyom.Widget.to_extent (anchor.width))
           else (minimum => 0,
                 maximum => Guiyom.finite_limit (client.width))),
        vertical =>
          (minimum => 0, maximum => Guiyom.finite_limit (client.height))));
    if not still_current then return; end if;
    size := popup.get_measure_result.preferred;
    if follow_owner_layout then
      next_x := clamp_popup_position (anchor.x, client.width, size.width);
      above := clipped_popup_edge (anchor.y, 0, client.height);
      below_start := clipped_popup_edge
        (anchor.y, Guiyom.Widget.to_extent (anchor.height), client.height);
      below := client.height - below_start;
      if size.height <= below or else
         (size.height > above and then below >= above)
      then
        size.height := Guiyom.Extent'Min (size.height, below);
        next_y := below_start;
      else
        size.height := Guiyom.Extent'Min (size.height, above);
        next_y := above - size.height;
      end if;
    else
      next_x := clamp_popup_position (x, client.width, size.width);
      next_y := clamp_popup_position (y, client.height, size.height);
    end if;
    popup.arrange ((next_x, next_y, size.width, size.height));
    if not still_current then return; end if;
    x := next_x;
    y := next_y;
    completed := True;
  end arrange_popup_geometry_locked;

  type Pane_Fit_Result is (Pane_Fits, Pane_Unfit, Pane_Stale);

  function pane_contains_locked
    (pane, target : Guiyom.Widget.Widget_Access) return Boolean
  is
    current : Guiyom.Widget.Widget_Access := target;
  begin
    -- Menu rows have a short owned tree. Bound even malformed/custom trees.
    for depth in 1 .. 64 loop
      if current = null then return False; end if;
      if current = pane then return True; end if;
      if current.is_lock_boundary then return False; end if;
      current := current.parent;
    end loop;
    return False;
  end pane_contains_locked;

  function compact_target_current_locked
    (self : Object; target : Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return not self.compact_panes or else
      (strict_root_current_locked(self) and then
       pane_contains_locked(presented_strict_pane_locked(self), target));
  end compact_target_current_locked;

  type Compact_Input_Retirement is limited record
    pane, focused, hovered : Guiyom.Widget.Widget_Access := null;
    pane_reset, focus_reset, hover_reset : Guiyom.Widget.Pointer_Context;
  end record;

  procedure prepare_compact_retirement_locked
    (self : in out Object; old_pane : Guiyom.Widget.Widget_Access;
     token : Guiyom.Widget.Lock_Token;
     receipt : in out Compact_Input_Retirement) is
    repaint_needed : Boolean := False;
  begin
    if not self.compact_panes or else old_pane = null then return; end if;
    self.strict_repeat_deferred := False;
    if not Guiyom.Widget.retain_live_locked(old_pane, token) then
      raise Program_Error with "Window: compact prior pane lost lifetime";
    end if;
    receipt.pane := old_pane;
    receipt.focused := self.focus.get_focused_widget;
    if receipt.focused /= null and then
       not pane_contains_locked(old_pane, receipt.focused)
    then
      declare
        held : constant Guiyom.Widget.Widget_Access := receipt.focused;
      begin
        receipt.focused := null;
        Guiyom.Widget.release_live(held);
      end;
    end if;
    if self.hovered_widget /= null and then
       pane_contains_locked(old_pane, self.hovered_widget)
    then
      -- Transfer the already-owned hover retain, not a new borrowed pointer.
      receipt.hovered := self.hovered_widget;
      self.hovered_widget := null;
      if receipt.hovered.all in Guiyom.Widget.Button_Base.Object'Class then
        Guiyom.Widget.Button_Base.Prepared.retire_hover_locked
          (Guiyom.Widget.Button_Base.Object'Class(receipt.hovered.all),
           Guiyom.Widget.Widget_Access'(self'Unchecked_Access), repaint_needed);
        if repaint_needed then self.is_paint_pending := True; end if;
      end if;
      begin
        Guiyom.Widget.prepare_input_reset_locked
          (receipt.hovered.all, Guiyom.Widget.Pointer_Input, receipt.hover_reset);
      exception
        when others =>
          receipt.hover_reset := receipt.hovered.retired_pointer_context;
          raise;
      end;
    end if;
    begin
      Guiyom.Widget.prepare_input_reset_locked
        (old_pane.all, Guiyom.Widget.Pointer_Input, receipt.pane_reset);
    exception
      when others =>
        receipt.pane_reset := old_pane.retired_pointer_context;
        raise;
    end;
    -- Private deterministic fault after real partial input retirement. No
    -- external callback runs under LCBS; the test owns the counter lifetime.
    if self.ordinary_compact_failures_for_test /= null then
      self.ordinary_compact_failures_for_test.all :=
        self.ordinary_compact_failures_for_test.all + 1;
      raise Program_Error with "ordinary compact precommit fault after input retirement";
    end if;
    if receipt.focused /= null then
      begin
        Guiyom.Widget.prepare_input_reset_locked
          (receipt.focused.all, Guiyom.Widget.Keyboard_Input, receipt.focus_reset);
      exception
        when others =>
          receipt.focus_reset := receipt.focused.retired_pointer_context;
          raise;
      end;
    end if;
    mark_text_input_focus_dirty_locked(Ref'(self'Unchecked_Access));
  end prepare_compact_retirement_locked;

  procedure settle_compact_retirement
    (self : in out Object; receipt : in out Compact_Input_Retirement)
  is
    reset : aliased Guiyom.Events.Event := (kind => Guiyom.Events.Input_Reset, others => <>);
    failed : Boolean := False;
    primary : Ada.Exceptions.Exception_Occurrence;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        failed := True;
        Ada.Exceptions.Save_Occurrence(primary, error);
      elsif self.context /= null then
        begin
          Guiyom.Session.Widget_Bridge.note_lifecycle_failure
            (self.context.all, Clair.Status.INTERNAL_ERROR);
        exception
          when others => null; -- Preserve the first failure and settle all holds.
        end;
      end if;
    end remember;
    procedure deliver
      (held : in out Guiyom.Widget.Widget_Access;
       ticket : Guiyom.Widget.Pointer_Context)
    is
      target : constant Guiyom.Widget.Widget_Access := held;
    begin
      held := null;
      if target = null then return; end if;
      begin
        if ticket.target /= null then
          Guiyom.Widget.deliver_prepared_input_reset(target.all, reset'Access, ticket);
        end if;
      exception when error : others => remember(error); end;
      begin Guiyom.Widget.release_live(target);
      exception when error : others => remember(error); end;
    end deliver;
  begin
    -- Consume every local hold once, even if notification destroys/reopens.
    deliver(receipt.pane, receipt.pane_reset);
    deliver(receipt.focused, receipt.focus_reset);
    deliver(receipt.hovered, receipt.hover_reset);
    if failed then Ada.Exceptions.Reraise_Occurrence(primary); end if;
  end settle_compact_retirement;

  procedure arrange_strict_pane_locked
    (self : in out Object;
     popup, parent_pane, opening_row : Guiyom.Widget.Widget_Access;
     client : Guiyom.Size;
     x, y : in out Guiyom.Coord;
     outcome : out Pane_Fit_Result;
     require_focused : Boolean := False)
  is
    control : constant Guiyom.Protocol.Window_Control.Control_Revision :=
      self.control_revision;
    layout : constant Interfaces.Unsigned_64 := self.layout_input_revision;
    theme : constant Guiyom.Theme.Revision := self.theme_revision;
    config : constant Guiyom.Protocol.Window_Control.Configuration_Revision :=
      self.surface_configuration.revision;
    publication : constant
      Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
        self.popup_publication_revision;
    chain : constant Popup_Chain_Id_Array := self.popup_chain_ids;
    parent_found : Boolean := False;
    geometry, row_geometry : Guiyom.Rect;
    size : Guiyom.Size;
    measured : Guiyom.Measure_Result;
    right : Guiyom.Extent;

    function current return Boolean is
      (self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       self.strict_panes and then self.children.length = 1 and then
       self.children.first_element = self.strict_root and then
       self.control_revision = control and then self.layout_input_revision = layout and then
       self.theme_revision = theme and then
       self.surface_configuration.revision = config and then
       self.popup_publication_revision = publication and then
       self.popup_chain_ids = chain and then
       pane_contains_locked (parent_pane, opening_row) and then
       (not self.compact_panes or else
          parent_pane = presented_strict_pane_locked(self)) and then
       (not require_focused or else self.focus.current_is_within_locked
         (opening_row, Guiyom.Widget.Widget_Access'(self'Unchecked_Access),
          exact_target_only => True)));
  begin
    outcome := Pane_Stale;
    if popup = null or else parent_pane = null or else opening_row = null or else
       not current
    then return; end if;
    parent_found := parent_pane = self.strict_root;
    for depth in 1 .. self.popup_chain_depth loop
      for item of self.overlays loop
        if item.active and then item.id = chain(Popup_Chain_Index(depth)) and then
           item.widget = parent_pane
        then parent_found := True; end if;
      end loop;
    end loop;
    if not parent_found then return; end if;
    if self.compact_panes then
      outcome := Pane_Unfit;
      if not Guiyom.Widget.Menu_View.Prepared.is_compact_pane_locked
        (popup, Guiyom.Widget.Widget_Access'(self'Unchecked_Access))
      then return; end if;
      if self.strict_root_extent.width > client.width or else
         self.strict_root_extent.height > client.height
      then return; end if;
      begin
        popup.measure
          ((horizontal => (minimum => 0,
              maximum => Guiyom.finite_limit(Guiyom.Extent(Guiyom.Coord'Last))),
            vertical => (minimum => 0,
              maximum => Guiyom.finite_limit(Guiyom.Extent(Guiyom.Coord'Last)))));
      exception
        when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
          if not current then outcome := Pane_Stale; end if;
          return;
      end;
      if not current then outcome := Pane_Stale; return; end if;
      measured := popup.get_measure_result;
      if not compact_content_fits (measured, self.strict_root_extent)
      then return; end if;
      x := 0;
      y := 0;
      begin
        popup.arrange
          ((0, 0, Guiyom.Coord(self.strict_root_extent.width),
            Guiyom.Coord(self.strict_root_extent.height)));
      exception
        when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
          if not current then outcome := Pane_Stale; end if;
          return;
      end;
      if not current then outcome := Pane_Stale; return; end if;
      outcome := Pane_Fits;
      return;
    end if;
    geometry := parent_pane.get_geometry;
    row_geometry := capture_popup_anchor_locked (self, opening_row);
    if not current then return; end if;
    outcome := Pane_Unfit;
    if geometry.x < 0 or else geometry.width <= 0 or else
       Guiyom.Extent(geometry.x) > client.width or else
       Guiyom.Extent(geometry.width) > client.width - Guiyom.Extent(geometry.x)
    then return; end if;
    right := Guiyom.Extent(geometry.x) + Guiyom.Extent(geometry.width);
    popup.measure
      ((horizontal => (minimum => 0,
          maximum => Guiyom.finite_limit (Guiyom.Extent(Guiyom.Coord'Last))),
        vertical => (minimum => 0,
          maximum => Guiyom.finite_limit (Guiyom.Extent(Guiyom.Coord'Last)))));
    if not current then outcome := Pane_Stale; return; end if;
    measured := popup.get_measure_result;
    if not complete_content_fits
      (measured, (client.width - right, client.height))
    then return; end if;
    size := measured.preferred;
    if size.width = 0 or else size.height = 0 then return; end if;
    x := Guiyom.Coord(right);
    y := clamp_popup_position (row_geometry.y, client.height, size.height);
    popup.arrange ((x, y, Guiyom.Coord(size.width), Guiyom.Coord(size.height)));
    if not current then outcome := Pane_Stale; return; end if;
    outcome := Pane_Fits;
  end arrange_strict_pane_locked;

  procedure prepare_popup_locked
    (self             : in out Object;
     popup            : Guiyom.Widget.Widget_Access;
     x                : in out Guiyom.Coord;
     y                : in out Guiyom.Coord;
     candidate_token  : in out Guiyom.Widget.Lock_Token;
     rollback_focus   : in out Guiyom.Widget.Focus_Transition;
     anchor_owner     : Guiyom.Widget.Widget_Access := null;
     strict_parent    : Guiyom.Widget.Widget_Access := null;
     strict_row       : Guiyom.Widget.Widget_Access := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0)
  is
    fit : Pane_Fit_Result;
    candidate_locked : Boolean := True;
    anchor             : Guiyom.Rect := (0, 0, 0, 0);
    completed          : Boolean;
    attachment_started : Boolean := False;
    rollback_failed    : Boolean := False;
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "Guiyom.Widget.Window: popup Window must be alive";
    end if;

    if popup.is_lock_boundary then
      raise Program_Error with
        "Guiyom.Widget.Window: popup cannot own a lock boundary";
    end if;

    if popup.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "Guiyom.Widget.Window: popup widget must be alive";
    end if;

    if popup.parent /= null then
      raise Program_Error with
        "Guiyom.Widget.Window: popup widget already has a parent";
    end if;

    if expected_control /= 0 and then
      (self.control_revision /= expected_control or else
       self.popup_publication_revision /= expected_publication or else
       not self.is_visible or else strict_row = null or else
       not self.focus.current_is_within_locked
         (strict_row, Guiyom.Widget.Widget_Access'(self'Unchecked_Access),
          exact_target_only => True))
    then
      raise Guiyom.Widget.Window.Presentation.Popup_Not_Admitted;
    end if;
    attachment_started := True;
    set_popup_parent_locked
      (self, popup, Guiyom.Widget.Widget_Access'(self'Unchecked_Access));

    candidate_locked := False;
    Guiyom.Widget.release (candidate_token);

    if self.strict_panes then
      if not strict_root_current_locked (self) then
        raise Guiyom.Widget.Window.Presentation.Popup_Not_Admitted;
      end if;
      arrange_strict_pane_locked
        (self, popup, strict_parent, strict_row,
         (Guiyom.Widget.to_extent (self.width), Guiyom.Widget.to_extent (self.height)),
         x, y, fit, require_focused => expected_control /= 0);
      if fit /= Pane_Fits then
        raise Guiyom.Widget.Window.Presentation.Popup_Not_Admitted;
      end if;
      return;
    end if;
    if anchor_owner /= null then
      anchor := capture_popup_anchor_locked (self, anchor_owner);
    end if;
    arrange_popup_geometry_locked
      (self, popup,
       (Guiyom.Widget.to_extent (self.width),
        Guiyom.Widget.to_extent (self.height)),
       x, y, completed,
       follow_owner_layout => anchor_owner /= null,
       anchor => anchor);
  exception
    when others =>
      if attachment_started then
        begin
          rollback_popup_preparation (self, popup, rollback_focus);
        exception
          when others =>
            rollback_failed := True;
        end;
      end if;

      if candidate_locked then
        begin
          candidate_locked := False;
          Guiyom.Widget.release (candidate_token);
        exception
          when others =>
            rollback_failed := True;
        end;
      end if;

      if rollback_failed then
        raise Program_Error with
          "Guiyom.Widget.Window: popup preparation rollback failed";
      end if;
      raise;
  end prepare_popup_locked;

  procedure append_prepared_popup_locked
    (self                   : in out Object;
     popup                  : Guiyom.Widget.Widget_Access;
     owner                  : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     dismiss_on_owner_press : Boolean;
     trap_tab               : Boolean;
     restore_focus          : Boolean;
     focus_return_target    : Guiyom.Widget.Widget_Access;
     follow_owner_layout    : Boolean;
     after_layout           : Guiyom.Widget.Window.Presentation.Popup_After_Layout_Callback;
     id                     : out Overlay_Id)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "Guiyom.Widget.Window: cannot publish overlay on a dead window";
    end if;

    if popup.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       popup.parent /= self_ref
    then
      raise Program_Error with
        "Guiyom.Widget.Window: overlay candidate is not prepared";
    end if;

    if self.next_overlay_id = NULL_OVERLAY_ID or else
       self.next_overlay_id = Overlay_Id'last
    then
      raise Program_Error with
        "Guiyom.Widget.Window: overlay id space exhausted";
    end if;

    for item of self.overlays loop
      if item.id = self.next_overlay_id then
        raise Program_Error with
          "Guiyom.Widget.Window: duplicate overlay id publication";
      end if;
    end loop;

    id := self.next_overlay_id;

    -- Append is the only potentially allocating operation in the publication
    -- step. All authoritative popup state remains unchanged if it fails.
    self.overlays.append
      (Overlay_Entry'
         (id                       => id,
          active                   => True,
          widget                   => popup,
          owner                    => owner,
          x                        => x,
          y                        => y,
          close_on_outside_press   => True,
          dismiss_on_owner_press   => dismiss_on_owner_press,
          consume_owner_press      => True,
          widget_ownership_pending => True,
          widget_retain_pending    => True,
          owner_retain_pending     => owner /= null,
          trap_tab                 => trap_tab,
          follow_owner_layout      => follow_owner_layout,
          after_layout             => after_layout,
          focus_return_target      => focus_return_target,
          empty_focus_generation => Guiyom.Widget.Focus.NO_GENERATION,
          focus_redirect_pending   => True,
          restore_focus_on_cleanup => restore_focus,
          cleanup_in_progress      => False));

    self.next_overlay_id := Overlay_Id'succ (self.next_overlay_id);
  end append_prepared_popup_locked;

  function popup_widget_at_depth_locked
    (self  : Object;
     depth : Positive) return Guiyom.Widget.Widget_Access
  is
    id : Overlay_Id;
  begin
    if depth > self.popup_chain_depth then
      return null;
    end if;

    id := self.popup_chain_ids(Popup_Chain_Index(depth));
    if id = NULL_OVERLAY_ID or else self.overlays.is_empty then
      return null;
    end if;

    for item of self.overlays loop
      if item.id = id then
        if not item.active then
          return null;
        end if;
        return item.widget;
      end if;
    end loop;
    return null;
  end popup_widget_at_depth_locked;

  function popup_root_traps_tab_locked (self : Object) return Boolean
  is
    root_id : constant Overlay_Id := popup_root_id_locked (self);
  begin
    if root_id = NULL_OVERLAY_ID or else self.overlays.is_empty then
      return False;
    end if;

    for item of self.overlays loop
      if item.id = root_id then
        return item.active and then item.trap_tab;
      end if;
    end loop;
    return False;
  end popup_root_traps_tab_locked;

  function popup_chain_depth_for_widget_locked
    (self   : Object;
     widget : Guiyom.Widget.Widget_Access) return Natural is
  begin
    if widget = null or else self.popup_chain_depth = 0 then
      return 0;
    end if;

    for depth in 1 .. self.popup_chain_depth loop
      if popup_widget_at_depth_locked (self, Positive(depth)) = widget then
        return depth;
      end if;
    end loop;
    return 0;
  end popup_chain_depth_for_widget_locked;

  procedure validate_popup_state_locked (self : Object)
  is
    widget : Guiyom.Widget.Widget_Access;
  begin
    if self.popup_chain_depth = 0 then
      if self.popup_owner /= null then
        raise Program_Error with
          "Guiyom.Widget.Window: empty popup chain has root authority";
      end if;

      for id of self.popup_chain_ids loop
        if id /= NULL_OVERLAY_ID then
          raise Program_Error with
            "Guiyom.Widget.Window: empty popup chain retains an overlay id";
        end if;
      end loop;
      return;
    end if;

    if self.popup_chain_ids(1) = NULL_OVERLAY_ID then
      raise Program_Error with
        "Guiyom.Widget.Window: popup chain root identity is null";
    end if;

    if self.popup_publication_revision =
         Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION
    then
      raise Program_Error with
        "Guiyom.Widget.Window: current popup chain has no publication revision";
    end if;

    for depth in 1 .. self.popup_chain_depth loop
      if self.popup_chain_ids(Popup_Chain_Index(depth)) = NULL_OVERLAY_ID then
        raise Program_Error with
          "Guiyom.Widget.Window: popup chain contains a null node";
      end if;

      for prior in 1 .. depth - 1 loop
        if self.popup_chain_ids(Popup_Chain_Index(prior)) =
             self.popup_chain_ids(Popup_Chain_Index(depth))
        then
          raise Program_Error with
            "Guiyom.Widget.Window: popup chain contains a duplicate node";
        end if;
      end loop;

      widget := popup_widget_at_depth_locked (self, Positive(depth));
      if widget = null then
        raise Program_Error with
          "Guiyom.Widget.Window: popup chain node is missing";
      end if;

      if not self.overlays.is_empty then
        for item of self.overlays loop
          if item.id = self.popup_chain_ids(Popup_Chain_Index(depth)) then
            if depth = 1 then
              if item.owner /= self.popup_owner then
                raise Program_Error with
                  "Guiyom.Widget.Window: popup root owner is inconsistent";
              end if;
            elsif item.owner /= null then
              raise Program_Error with
                "Guiyom.Widget.Window: child popup unexpectedly owns root authority";
            end if;
            exit;
          end if;
        end loop;
      end if;
    end loop;

    if self.popup_chain_depth <
         Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH
    then
      for depth in self.popup_chain_depth + 1 ..
        Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH
      loop
        if self.popup_chain_ids(Popup_Chain_Index(depth)) /= NULL_OVERLAY_ID then
          raise Program_Error with
            "Guiyom.Widget.Window: popup chain retains a stale suffix id";
        end if;
      end loop;
    end if;
  end validate_popup_state_locked;

  procedure suppress_focus_restore_for_id_locked
    (self : in out Object;
     id   : Overlay_Id) is
  begin
    if id = NULL_OVERLAY_ID or else self.overlays.is_empty then
      return;
    end if;

    for i in self.overlays.first_index .. self.overlays.last_index loop
      if self.overlays(i).id = id then
        self.overlays(i).restore_focus_on_cleanup := False;
        return;
      end if;
    end loop;
  end suppress_focus_restore_for_id_locked;

  procedure replace_popup_locked
    (self                   : in out Object;
     popup                  : Guiyom.Widget.Widget_Access;
     owner                  : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     dismiss_on_owner_press : Boolean;
     trap_tab               : Boolean;
     restore_focus          : Boolean;
     focus_return_target    : Guiyom.Widget.Widget_Access;
     follow_owner_layout    : Boolean;
     after_layout           : Guiyom.Widget.Window.Presentation.Popup_After_Layout_Callback)
  is
    new_id       : Overlay_Id;
    old_ids      : constant Popup_Chain_Id_Array := self.popup_chain_ids;
    old_depth    : constant Natural := self.popup_chain_depth;
    new_revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
  begin
    validate_popup_state_locked (self);

    if self.popup_publication_revision =
         Guiyom.Widget.Window.Presentation.Popup_Publication_Revision'last
    then
      raise Program_Error with
        "Guiyom.Widget.Window: popup publication revision exhausted";
    end if;

    new_revision :=
      Guiyom.Widget.Window.Presentation.Popup_Publication_Revision'succ
        (self.popup_publication_revision);

    -- Append is the only allocating operation in the publication commit.
    -- No old chain authority changes unless it succeeds.
    append_prepared_popup_locked
      (self                   => self,
       popup                  => popup,
       owner                  => owner,
       x                      => x,
       y                      => y,
       dismiss_on_owner_press => dismiss_on_owner_press,
       trap_tab               => trap_tab,
       restore_focus          => restore_focus,
       focus_return_target    => focus_return_target,
       follow_owner_layout    => follow_owner_layout,
       after_layout           => after_layout,
       id                     => new_id);

    self.popup_chain_ids := [others => NULL_OVERLAY_ID];
    self.popup_chain_ids(1) := new_id;
    self.popup_chain_depth := 1;
    self.popup_publication_revision := new_revision;
    if self.strict_panes and then self.strict_ready and then not self.is_layout_pending then
      self.strict_popup_revision := new_revision;
    end if;
    self.popup_owner := owner;

    -- Retire the previous complete chain only after new root authority is
    -- committed. Cleanup is deferred outside the Window boundary.
    if old_depth /= 0 then
      suppress_focus_restore_for_id_locked (self, old_ids(1));
      for depth in reverse 1 .. old_depth loop
        mark_overlay_entry_for_removal_locked
          (self, old_ids(Popup_Chain_Index(depth)));
      end loop;
    end if;
  end replace_popup_locked;

  procedure replace_popup_child_locked
    (self         : in out Object;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : not null Guiyom.Widget.Widget_Access;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     opening_row  : Guiyom.Widget.Widget_Access := null)
  is
    parent_depth : Natural;
    child_depth  : Positive;
    new_id       : Overlay_Id;
    old_ids      : constant Popup_Chain_Id_Array := self.popup_chain_ids;
    old_depth    : constant Natural := self.popup_chain_depth;
    new_revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
  begin
    validate_popup_state_locked (self);
    parent_depth := popup_chain_depth_for_widget_locked (self, parent_popup);
    if parent_depth = 0 then
      raise Program_Error with
        "Guiyom.Widget.Window: child popup parent is not in the active chain";
    elsif parent_depth >=
          (if self.strict_panes then
             Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH - 1
           else Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH)
    then
      if self.strict_panes then
        raise Guiyom.Widget.Window.Presentation.Popup_Not_Admitted;
      end if;
      raise Constraint_Error with
        "Guiyom.Widget.Window: popup chain depth limit exceeded";
    end if;

    if self.popup_publication_revision =
         Guiyom.Widget.Window.Presentation.Popup_Publication_Revision'last
    then
      raise Program_Error with
        "Guiyom.Widget.Window: popup publication revision exhausted";
    end if;

    child_depth := Positive(parent_depth + 1);
    new_revision :=
      Guiyom.Widget.Window.Presentation.Popup_Publication_Revision'succ
        (self.popup_publication_revision);

    append_prepared_popup_locked
      (self                   => self,
       popup                  => popup,
       owner                  => null,
       x                      => x,
       y                      => y,
       dismiss_on_owner_press => True,
       trap_tab               => False,
       follow_owner_layout    => False,
       after_layout           => null,
       restore_focus          => opening_row /= null,
       focus_return_target    => opening_row,
       id                     => new_id);

    self.popup_chain_ids(Popup_Chain_Index(child_depth)) := new_id;
    if child_depth <
         (if self.strict_panes then
             Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH - 1
           else Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH)
    then
      for depth in child_depth + 1 ..
        Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH
      loop
        self.popup_chain_ids(Popup_Chain_Index(depth)) := NULL_OVERLAY_ID;
      end loop;
    end if;
    self.popup_chain_depth := Natural(child_depth);
    self.popup_publication_revision := new_revision;
    if self.strict_panes and then self.strict_ready and then not self.is_layout_pending then
      self.strict_popup_revision := new_revision;
    end if;

    if old_depth >= Natural(child_depth) then
      for depth in reverse Natural(child_depth) .. old_depth loop
        mark_overlay_entry_for_removal_locked
          (self, old_ids(Popup_Chain_Index(depth)));
      end loop;
    end if;
  end replace_popup_child_locked;

  function get_popup_publication_state
    (self  : in out Object;
     owner : Guiyom.Widget.Widget_Access)
     return Guiyom.Widget.Window.Presentation.Popup_Publication_State
  is
    result : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    token  : Guiyom.Widget.Lock_Token;
  begin
    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.Window: popup authority query requires an owner";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: popup Window must be alive";
      end if;

      result :=
        (revision => self.popup_publication_revision,
         is_current_owner =>
           self.popup_chain_depth /= 0 and then
           self.popup_owner = owner);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end get_popup_publication_state;

  procedure retain_popup_if_owned_by
    (self  : in out Object;
     owner : Guiyom.Widget.Widget_Access;
     popup : out Guiyom.Widget.Widget_Access;
     state : out Guiyom.Widget.Window.Presentation.Popup_Publication_State)
  is
    candidate : Guiyom.Widget.Widget_Access := null;
    retained  : Boolean := False;
    found     : Boolean := False;
    token     : Guiyom.Widget.Lock_Token;
  begin
    popup := null;
    state :=
      (revision =>
         Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION,
       is_current_owner => False);

    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.Window: popup retain query requires an owner";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: popup Window must be alive";
      end if;

      validate_popup_state_locked (self);
      state :=
        (revision => self.popup_publication_revision,
         is_current_owner =>
           self.popup_chain_depth /= 0 and then
           self.popup_owner = owner);

      if state.is_current_owner then
        candidate := popup_widget_at_depth_locked (self, 1);
        found := candidate /= null;

        if not found then
          raise Program_Error with
            "Guiyom.Widget.Window: current popup widget is missing";
        end if;

        retained := Guiyom.Widget.retain_live (candidate);
        if not retained then
          raise Program_Error with
            "Guiyom.Widget.Window: current popup widget is not alive";
        end if;
        popup := candidate;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        if retained then
          Guiyom.Widget.release_live (candidate);
        end if;
        raise;
    end;
    Guiyom.Widget.release (token);
  end retain_popup_if_owned_by;

  procedure retain_child_popup
    (self         : in out Object;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : out Guiyom.Widget.Widget_Access)
  is
    parent_depth : Natural;
    candidate    : Guiyom.Widget.Widget_Access := null;
    retained     : Boolean := False;
    token        : Guiyom.Widget.Lock_Token;
  begin
    popup := null;
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: popup Window must be alive";
      end if;

      validate_popup_state_locked (self);
      parent_depth := popup_chain_depth_for_widget_locked (self, parent_popup);
      if parent_depth = 0 then
        raise Program_Error with
          "Guiyom.Widget.Window: child popup parent is not in the active chain";
      end if;

      if parent_depth < self.popup_chain_depth then
        candidate := popup_widget_at_depth_locked
          (self, Positive(parent_depth + 1));
        if candidate = null then
          raise Program_Error with
            "Guiyom.Widget.Window: direct child popup is missing";
        end if;

        retained := Guiyom.Widget.retain_live (candidate);
        if not retained then
          raise Program_Error with
            "Guiyom.Widget.Window: direct child popup is not alive";
        end if;
        popup := candidate;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        if retained then
          Guiyom.Widget.release_live (candidate);
        end if;
        raise;
    end;
    Guiyom.Widget.release (token);
  end retain_child_popup;

  function popup_chain_depth_of
    (self  : in out Object;
     popup : not null Guiyom.Widget.Widget_Access) return Natural
  is
    result : Natural;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: popup Window must be alive";
      end if;
      validate_popup_state_locked (self);
      result := popup_chain_depth_for_widget_locked (self, popup);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end popup_chain_depth_of;

  procedure drain_overlay_cleanups (self : in out Object);

  procedure hide_child_popups
    (self         : in out Object;
     parent_popup : not null Guiyom.Widget.Widget_Access)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    parent_depth  : Natural := 0;
    changed       : Boolean := False;
    self_retained : Boolean := False;
    cleanup_failed : Boolean := False;
    token         : Guiyom.Widget.Lock_Token;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      return;
    end if;

    drain_overlay_cleanups (self);

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: popup Window must be alive";
      end if;

      validate_popup_state_locked (self);
      parent_depth := popup_chain_depth_for_widget_locked (self, parent_popup);
      if parent_depth = 0 then
        raise Program_Error with
          "Guiyom.Widget.Window: child-popup close parent is not in the active chain";
      end if;

      if parent_depth < self.popup_chain_depth then
        clear_popup_chain_from_depth_locked
          (self, Positive(parent_depth + 1));
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    drain_overlay_cleanups (self);
    if changed then
      self.repaint;
    end if;

    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if self_retained then
        begin
          self_retained := False;
          Guiyom.Widget.release_live (self_ref);
        exception
          when others =>
            cleanup_failed := True;
        end;
      end if;

      if cleanup_failed then
        raise Program_Error with
          "Guiyom.Widget.Window: child-popup close cleanup failed";
      end if;
      raise;
  end hide_child_popups;

  procedure clear_popup_locked
    (self : in out Object;
     id   : out Overlay_Id) is
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "Guiyom.Widget.Window: popup Window must be alive";
    end if;

    validate_popup_state_locked (self);
    id := popup_root_id_locked (self);
    mark_overlay_for_removal (self, id);
  end clear_popup_locked;

  procedure clear_popup_if_owner_locked
    (self              : in out Object;
     owner             : Guiyom.Widget.Widget_Access;
     expected_revision :
       Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
     id                : out Overlay_Id) is
  begin
    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.Window: conditional popup hide requires an owner";
    end if;

    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "Guiyom.Widget.Window: popup Window must be alive";
    end if;

    validate_popup_state_locked (self);

    if self.popup_chain_depth = 0 or else
       self.popup_owner /= owner or else
       (expected_revision /=
          Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION and then
        self.popup_publication_revision /= expected_revision)
    then
      id := NULL_OVERLAY_ID;
      return;
    end if;

    id := popup_root_id_locked (self);
    mark_overlay_for_removal (self, id);
  end clear_popup_if_owner_locked;

  procedure refresh_overlay_pending_locked (self : in out Object) is
  begin
    self.overlay_pending_compact := False;
    for item of self.overlays loop
      if not item.active then
        self.overlay_pending_compact := True;
        return;
      end if;
    end loop;
  end refresh_overlay_pending_locked;

  procedure claim_next_overlay_cleanup_locked
    (self    : in out Object;
     id      : out Overlay_Id;
     cleanup : out Overlay_Cleanup_Obligation;
     claimed : out Boolean)
  is
    i    : Overlay_Vectors.Extended_Index;
    item : Overlay_Entry;
  begin
    id      := NULL_OVERLAY_ID;
    cleanup := (others => <>);
    claimed := False;

    if self.overlay_dispatch_depth /= 0 or else self.overlays.is_empty then
      return;
    end if;

    i := self.overlays.first_index;
    while i <= self.overlays.last_index loop
      item := self.overlays(i);

      if not item.active and then not item.cleanup_in_progress then
        if not item.widget_ownership_pending and then
           not item.widget_retain_pending and then
           not item.owner_retain_pending and then
           not item.focus_redirect_pending and then
           item.focus_return_target = null and then
           not item.restore_focus_on_cleanup
        then
          self.overlays.delete (i);
        else
          self.overlays(i).cleanup_in_progress := True;
          id      := item.id;
          cleanup :=
            (owned_widget =>
               (if item.widget_ownership_pending then item.widget else null),
             widget_retain =>
               (if item.widget_retain_pending then item.widget else null),
             owner_retain =>
               (if item.owner_retain_pending then item.owner else null),
             focus_return_target => item.focus_return_target,
             focus_redirect_pending => item.focus_redirect_pending,
             restore_focus => item.restore_focus_on_cleanup);
          claimed := True;
          exit;
        end if;
      else
        i := i + 1;
      end if;
    end loop;

    refresh_overlay_pending_locked (self);
  end claim_next_overlay_cleanup_locked;

  procedure redirect_focus_from_retiring_overlay
    (self     : in out Object;
     subtree  : not null Guiyom.Widget.Widget_Access;
     fallback : Guiyom.Widget.Widget_Access)
  is
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    transition : Guiyom.Widget.Focus_Transition;
  begin
    self.acquire (token);
    locked := True;
    root_redirect_focus_if_within (self, subtree, fallback, transition);
    locked := False;
    Guiyom.Widget.release (token);
    Guiyom.Widget.complete_focus_transition (transition);
  exception
    when others =>
      if locked then
        locked := False;
        begin
          Guiyom.Widget.release (token);
        exception
          when others =>
            null;
        end;
      end if;
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      raise;
  end redirect_focus_from_retiring_overlay;

  procedure retire_hover_from_retiring_overlay
    (self    : in out Object;
     subtree : not null Guiyom.Widget.Widget_Access)
  is
    hovered : Guiyom.Widget.Widget_Access := null;
    current : Guiyom.Widget.Widget_Access := null;
    token   : Guiyom.Widget.Lock_Token;
  begin
    -- hovered_widget is one Window-owned LCBS authority with one retained
    -- descendant identity. Detach that authority before subtree destruction,
    -- then run the virtual Mouse_Leave transition outside the Window lock.
    self.acquire (token);
    begin
      current := self.hovered_widget;
      while current /= null loop
        if current = subtree then
          hovered := self.hovered_widget;
          self.hovered_widget := null;
          exit;
        end if;
        current := current.parent;
      end loop;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if hovered /= null then
      declare
        leave_ev : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Leave, others => <>);
      begin
        hovered.dispatch_event (Guiyom.Events.Mouse_Leave, leave_ev'access);
      exception
        when others =>
          -- The LCBS commit already consumed Window hover authority. Release
          -- its transferred retain exactly once even when callback dispatch
          -- fails; a cleanup retry therefore cannot double-release it.
          Guiyom.Widget.release_live (hovered);
          raise;
      end;
      Guiyom.Widget.release_live (hovered);
    end if;
  end retire_hover_from_retiring_overlay;

  procedure progress_overlay_cleanup
    (self      : in out Object;
     cleanup   : in out Overlay_Cleanup_Obligation;
     completed : out Boolean;
     failed    : out Boolean)
  is
    owned    : Guiyom.Widget.Widget_Access := null;
    retained : Guiyom.Widget.Widget_Access := null;
    subtree  : Guiyom.Widget.Widget_Access := null;
    fallback : Guiyom.Widget.Widget_Access := null;
  begin
    failed := False;

    subtree :=
      (if cleanup.owned_widget /= null then cleanup.owned_widget
       else cleanup.widget_retain);
    if subtree /= null then
      begin
        retire_hover_from_retiring_overlay (self, subtree);
      exception
        when others =>
          failed := True;
      end;
    end if;

    if cleanup.focus_redirect_pending then
      fallback :=
        (if cleanup.restore_focus then cleanup.focus_return_target else null);
      cleanup.focus_redirect_pending := False;
      cleanup.restore_focus := False;

      if subtree = null then
        failed := True;
      else
        begin
          redirect_focus_from_retiring_overlay (self, subtree, fallback);
        exception
          when others =>
            failed := True;
        end;
      end if;
    end if;

    if cleanup.focus_return_target /= null then
      retained := cleanup.focus_return_target;
      cleanup.focus_return_target := null;
      begin
        Guiyom.Widget.release_live (retained);
      exception
        when others =>
          failed := True;
      end;
    end if;

    if cleanup.owned_widget /= null then
      owned                := cleanup.owned_widget;
      cleanup.owned_widget := null;

      begin
        Guiyom.Widget.destroy (owned);
      exception
        when others =>
          failed := True;

          -- destroy has an in-out ownership value.  Restore only an access
          -- value that the failed call still returned as owned; null means
          -- the call consumed the ownership before raising.
          if owned /= null then
            cleanup.owned_widget := owned;
          end if;
      end;
    end if;

    if cleanup.widget_retain /= null then
      retained              := cleanup.widget_retain;
      cleanup.widget_retain := null;

      begin
        Guiyom.Widget.release_live (retained);
      exception
        when others =>
          -- release_live can decrement active_refs before a later reclaim or
          -- GC publication fails.  Its outcome is therefore not safely
          -- retryable.  Consume this release authority exactly once.
          failed := True;
      end;
    end if;

    if cleanup.owner_retain /= null then
      retained             := cleanup.owner_retain;
      cleanup.owner_retain := null;

      begin
        Guiyom.Widget.release_live (retained);
      exception
        when others =>
          failed := True;
      end;
    end if;

    completed := overlay_cleanup_is_empty (cleanup);
  end progress_overlay_cleanup;

  procedure commit_overlay_cleanup_locked
    (self    : in out Object;
     id      : Overlay_Id;
     cleanup : Overlay_Cleanup_Obligation)
  is
    i     : Overlay_Vectors.Extended_Index;
    found : Boolean := False;
  begin
    if id = NULL_OVERLAY_ID or else self.overlays.is_empty then
      raise Program_Error with
        "Guiyom.Widget.Window: overlay cleanup claim is missing";
    end if;

    i := self.overlays.first_index;
    while i <= self.overlays.last_index loop
      if self.overlays(i).id = id then
        if self.overlays(i).active or else
           not self.overlays(i).cleanup_in_progress
        then
          raise Program_Error with
            "Guiyom.Widget.Window: overlay cleanup claim is inconsistent";
        end if;

        self.overlays(i).widget_ownership_pending :=
          cleanup.owned_widget /= null;
        self.overlays(i).widget_retain_pending :=
          cleanup.widget_retain /= null;
        self.overlays(i).owner_retain_pending :=
          cleanup.owner_retain /= null;
        self.overlays(i).focus_return_target :=
          cleanup.focus_return_target;
        self.overlays(i).focus_redirect_pending :=
          cleanup.focus_redirect_pending;
        self.overlays(i).restore_focus_on_cleanup :=
          cleanup.restore_focus;

        if cleanup.owned_widget /= null then
          self.overlays(i).widget := cleanup.owned_widget;
        elsif cleanup.widget_retain = null then
          self.overlays(i).widget := null;
        end if;

        if cleanup.owner_retain = null then
          self.overlays(i).owner := null;
        end if;

        self.overlays(i).cleanup_in_progress := False;
        found := True;

        if not self.overlays(i).widget_ownership_pending and then
           not self.overlays(i).widget_retain_pending and then
           not self.overlays(i).owner_retain_pending and then
           not self.overlays(i).focus_redirect_pending and then
           self.overlays(i).focus_return_target = null and then
           not self.overlays(i).restore_focus_on_cleanup and then
           self.overlay_dispatch_depth = 0
        then
          self.overlays.delete (i);
        end if;
        exit;
      end if;

      i := i + 1;
    end loop;

    if not found then
      raise Program_Error with
        "Guiyom.Widget.Window: overlay cleanup entry disappeared";
    end if;

    refresh_overlay_pending_locked (self);
  end commit_overlay_cleanup_locked;

  procedure drain_overlay_cleanups (self : in out Object)
  is
    id        : Overlay_Id;
    cleanup   : Overlay_Cleanup_Obligation;
    claimed   : Boolean;
    completed : Boolean;
    failed    : Boolean;
    token     : Guiyom.Widget.Lock_Token;
  begin
    loop
      self.acquire (token);
      begin
        claim_next_overlay_cleanup_locked (self, id, cleanup, claimed);
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      exit when not claimed;

      progress_overlay_cleanup (self, cleanup, completed, failed);

      self.acquire (token);
      begin
        commit_overlay_cleanup_locked (self, id, cleanup);
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      if failed or else not completed then
        raise Program_Error with
          "Guiyom.Widget.Window: removed overlay cleanup failed";
      end if;
    end loop;
  end drain_overlay_cleanups;

  -----------------------------------------------------------------------------
  -- Overlay traversal guard helpers.
  -- Caller must hold self lock.
  -----------------------------------------------------------------------------
  procedure enter_overlay_traversal (self : in out Object) is
  begin
    self.overlay_dispatch_depth := self.overlay_dispatch_depth + 1;
  end enter_overlay_traversal;

  procedure leave_overlay_traversal (self : in out Object) is
  begin
    self.overlay_dispatch_depth := self.overlay_dispatch_depth - 1;
  end leave_overlay_traversal;

  function callback_set return Guiyom.Session.Widget_Bridge.Window_Callbacks;

  function construct_object
    (context             : not null Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy;
     transient_for       : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
     dismissal_policy    : Guiyom.Widget.Window.Dismissal_Policy :=
                             Guiyom.Widget.Window.Destroy_On_Close;
     compose_initial : access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) := null;
     transient_authority : access Guiyom.Session_Internals.Window_Call_Lease := null;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null;
     require_fixed_size : Boolean := True)
  return Ref
  is
    self          : Ref := null;
    widget        : Guiyom.Widget.Widget_Access := null;
    identity      : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    committed     : aliased Boolean := False;
    initial_typography : aliased Guiyom.Session.Widget_Bridge.Initial_Typography_Capture;

    procedure assign_handle (value : Guiyom.Window_Handle) is
    begin
      self.handle := value;
    end assign_handle;

    factory       : Guiyom.Text_Layout_Factory.Factory_Access := null;
    image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    attached      : Boolean := False;
  begin
    if not Guiyom.Session.Widget_Bridge.try_begin_window_construction
      (context.all, policy, identity, factory, image_factory,
       requires_transient => transient_for /= Guiyom.NULL_WINDOW_HANDLE,
       initial_typography => (if compose_initial = null then null else initial_typography'access),
       require_fixed_size => compose_initial /= null and then require_fixed_size,
       preparation => preparation)
    then
      raise Guiyom.Widget.Window.Unsupported_Creation_Policy with
        "Guiyom.Widget.Window: requested creation policy is unsupported";
    end if;

    self            := new Object;
    self.context    := context;
    self.identity   := identity;
    self.prepared_runtime_factory := factory;
    if transient_authority /= null then
      if transient_authority.state /= Guiyom.Session_Internals.Lease_Active or else
         transient_authority.owner /= Guiyom.Session.Widget_Bridge.to_address(context) or else
         transient_authority.object = null or else
         self.quarantined_transient_call.state /= Guiyom.Session_Internals.Lease_Released
      then
        raise Program_Error with "Invalid transient construction authority";
      end if;
    end if;
    if compose_initial /= null then
      self.initial_text_factor :=
        Guiyom.Session.Widget_Bridge.initial_text_scale(initial_typography);
      self.initial_typography_active := True;
    end if;
    self.parent_handle := transient_for;
    self.dismissal_policy := dismissal_policy;
    self.is_visible := False;

    Guiyom.Widget.set_gc_owner
      (Guiyom.Widget.Object(self.all),
       Guiyom.Session.Widget_Bridge.to_address (context));
    Guiyom.Widget.initialize_lock_boundary (Guiyom.Widget.Object(self.all));
    widget := Guiyom.Widget.Widget_Access(self);
    Guiyom.Session.Widget_Bridge.attach_window_object
      (context.all,
       identity,
       widget,
       callback_set);
    attached := True;

    -- Registry attachment transfers rollback ownership. Register immediately
    -- so all later resource failures use the ordinary Window cleanup path.
    Guiyom.Session.Widget_Bridge.register_window
      (context.all, identity, widget);

    Guiyom.Widget.bind_text_layout_factory
      (Guiyom.Widget.Object'class(self.all), factory);
    Guiyom.Widget.bind_image_resource_factory
      (Guiyom.Widget.Object'class(self.all), image_factory);

    self.title               :=
      Ada.Strings.Unbounded.to_unbounded_string (title);
    self.creation_policy     := policy;
    self.prepared_input_qualified := preparation /= null and then
      Guiyom.Display.Resource_Pool.requires_qualified_input(preparation.all);
    self.initial_client_size := initial_client_size;
    if policy.role = Guiyom.Non_Activating_Auxiliary_Window then
      self.activation_mode := Guiyom.No_Activate;
    end if;
    self.arrange
      ((x => 0, y => 0, width => 0, height => 0));

    if compose_initial /= null then
      self.initial_composition_owner := Ada.Task_Identification.Current_Task;
      self.initial_composition_active := True;
      begin
        compose_initial.all(widget, self.initial_client_size);
      exception
        when others =>
          self.initial_composition_active := False;
          self.initial_composition_owner := Ada.Task_Identification.Null_Task_Id;
          raise;
      end;
      self.initial_composition_active := False;
      self.initial_composition_owner := Ada.Task_Identification.Null_Task_Id;
      if not Guiyom.Protocol.Window_Control.is_valid_native_client_size
        (self.initial_client_size) or else
        self.initial_client_size.width > Guiyom.Extent(Integer'Last) or else
        self.initial_client_size.height > Guiyom.Extent(Integer'Last)
      then
        raise Constraint_Error with "About initial natural size is unrepresentable";
      end if;
      -- The callback's in-out size has now returned and any copy-back is
      -- settled. Strict prepared evidence must describe this exact client,
      -- not a smaller/larger extent which merely fits the final Window.
      if self.strict_panes and then
         self.strict_root_extent /= self.initial_client_size
      then
        raise Program_Error with "Window: strict initial content extent differs from client size";
      end if;
    end if;

    -- Keep native generation allocation, the Window handle field, DCTR
    -- publication and Registry commit coherent with Display replacement.
    -- Lengthy Widget/Theme initialization above deliberately runs outside DR.
    Guiyom.Session.Widget_Bridge.publish_window_creation
      (context.all, identity, widget, assign_handle'access,
       committed'access, self.title, self.initial_client_size,
       self.creation_policy,
       requires_transient => transient_for /= Guiyom.NULL_WINDOW_HANDLE,
       initial_typography => (if compose_initial = null then null else initial_typography'access),
       require_fixed_size => compose_initial /= null and then require_fixed_size,
       preparation => preparation);
    return self;
  exception
    when failure : others =>
      declare
        primary_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;

        procedure note_cleanup_failure
          (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.save_occurrence (cleanup_error, error);
            cleanup_failed := True;
          end if;
        end note_cleanup_failure;
      begin
        Ada.Exceptions.save_occurrence (primary_error, failure);
        if preparation /= null and then self /= null and then attached and then
           Guiyom.Display.Resource_Pool.owns_window(preparation.all, identity)
        then
          self.handle := Guiyom.Display.Resource_Pool.allocated_handle
            (preparation.all);
        end if;


        -- Reverse acquisition order: locally owned storage is released
        -- before its construction admission. Attached storage belongs to the
        -- Registry and is released by abort_window_construction.
        if self /= null and then not attached then
          declare
            owned : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(self);
          begin
            self.context  := null;
            self.identity := Guiyom.NULL_WINDOW_IDENTITY;
            begin
              Guiyom.Widget.destroy (owned);
            exception
              when error : others =>
                note_cleanup_failure (error);
            end;
          end;
        end if;

        if attached and then self.construction_boundary_uncertain then
          if transient_authority /= null then
            -- Proven Active/empty before composition; the exclusive outer
            -- constructor never exposes or mutates this lease meanwhile.
            -- Scalar move only: preserve Registry count and physical retain.
            self.quarantined_transient_call.owner := transient_authority.owner;
            self.quarantined_transient_call.identity := transient_authority.identity;
            self.quarantined_transient_call.object := transient_authority.object;
            self.quarantined_transient_call.callbacks := transient_authority.callbacks;
            self.quarantined_transient_call.state := transient_authority.state;
            transient_authority.owner := System.NULL_ADDRESS;
            transient_authority.identity := Guiyom.NULL_WINDOW_IDENTITY;
            transient_authority.object := null;
            transient_authority.callbacks := (others => <>);
            transient_authority.state := Guiyom.Session_Internals.Lease_Released;
          end if;
          begin
            Guiyom.Session.Widget_Bridge.quarantine_window_construction
              (context.all, identity, Guiyom.Widget.Widget_Access(self));
          exception
            when error : others => note_cleanup_failure(error);
          end;
          Ada.Exceptions.Reraise_Occurrence(primary_error);
        end if;

        if identity /= Guiyom.NULL_WINDOW_IDENTITY then
          begin
            if committed then
              -- A post-commit snapshot failure must retire the already-Live
              -- Window rather than pretending it is still Constructing.
              Guiyom.Session.Widget_Bridge.retire_window
                (context.all, identity);
            else
              Guiyom.Session.Widget_Bridge.abort_window_construction
                (context.all, identity, (if attached then widget else null));
            end if;
          exception
            when error : others =>
              note_cleanup_failure (error);
          end;
        end if;

        if cleanup_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "Guiyom.Widget.Window: construction cleanup failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
        end if;
        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end construct_object;

  function create_object
    (context             : Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy;
     transient_for       : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
     dismissal_policy    : Guiyom.Widget.Window.Dismissal_Policy :=
                             Guiyom.Widget.Window.Destroy_On_Close;
     compose_initial : access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) := null;
     transient_authority : access Guiyom.Session_Internals.Window_Call_Lease := null;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null;
     require_fixed_size : Boolean := True) return Ref
  is
  begin
    if context = null then
      raise Program_Error with "Guiyom.Widget.Window: null Session";
    end if;
    if not Guiyom.Protocol.Window_Control.is_valid_native_client_size
             (initial_client_size) or else
       initial_client_size.width > Guiyom.Extent(Integer'last) or else
       initial_client_size.height > Guiyom.Extent(Integer'last)
    then
      raise Constraint_Error with
        "Guiyom.Widget.Window: initial client size is outside the supported range";
    end if;

    return construct_object
      (context,
       initial_client_size,
       title,
       policy, transient_for, dismissal_policy, compose_initial, transient_authority,
       preparation, require_fixed_size);
  end create_object;

  function request_client_size
    (self : in out Object;
     size : Guiyom.Size) return Boolean
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    context      : Guiyom.Session.Context_Access;
    capabilities : Guiyom.Display.Native_Window_Capabilities;
    snapshot     : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    next_revision :
      Guiyom.Protocol.Window_Control.Size_Control_Revision;
    next_pending :
      Guiyom.Protocol.Window_Control.Pending_Client_Size_Request;
    next_anchor : Guiyom.Protocol.Window_Control.Optional_Client_Size;
    command    : Guiyom.Display_Commands.Command_Access;
    lock_token : Guiyom.Widget.Lock_Token;
    retained   : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Window: request_client_size requires an Alive window";
    end if;

    context := self.context;
    if context = null then
      raise Program_Error with
        "Guiyom.Widget.Window: Window has no Session";
    end if;

    capabilities := Guiyom.Session.Widget_Bridge.get_display (context.all)
      .get_native_window_capabilities;
    self.acquire (lock_token);
    begin
      next_revision := self.size_control_revision;
      next_pending  := self.pending_client_size;
      next_anchor   := self.fixed_size_anchor;

      Guiyom.Protocol.Window_Control.commit_client_size_request_locked
        (lifecycle    => self.lifecycle_state,
         handle       => self.handle,
         revision     => next_revision,
         pending      => next_pending,
         limits       => self.client_size_limits,
         resizable    => self.resizable,
         fixed_anchor => next_anchor,
         requested    => size,
         snapshot     => snapshot);

      if capabilities.client_size_request then
        self.size_control_revision := next_revision;
        self.pending_client_size   := next_pending;
        self.fixed_size_anchor     := next_anchor;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    if not capabilities.client_size_request then
      retained := False;
      Guiyom.Widget.release_live (self_ref);
      return False;
    end if;

    command := new Guiyom.Display_Commands.Command'
      (kind         => Guiyom.Display_Commands.Apply_Window_Size_Control,
       size_control => snapshot);
    Guiyom.Session.Widget_Bridge.append_command (context.all, command);

    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return True;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end request_client_size;

  procedure apply_visibility
    (self : in out Object; state : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit);

  function commit_anchor_target
    (self : in out Object; anchor : Guiyom.Desktop_Anchor;
     invalidate : Boolean) return Boolean
  is
    result : Guiyom.Session_Internals.Window_Visibility_Commit;
  begin
    if self.context = null then return False; end if;
    if not invalidate and then not Guiyom.Session.Widget_Bridge.anchor_is_current
      (self.context.all, anchor)
    then
      return False;
    end if;
    result.anchor_change := True;
    result.anchor := anchor;
    result.anchor_invalidated := invalidate;
    -- The callback captures current visibility, placement and both revisions
    -- under one Window LCBS while the existing Session Z owner is held.
    apply_visibility (self, False, result);
    return result.committed;
  end commit_anchor_target;

  function request_position
    (self : in out Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord) return Boolean
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    context      : Guiyom.Session.Context_Access;
    capabilities : Guiyom.Display.Native_Window_Capabilities;
    snapshot     : Guiyom.Protocol.Window_Control.Position_Control_Snapshot;
    next_revision : Guiyom.Protocol.Window_Control.Position_Control_Revision;
    next_target   : Guiyom.Protocol.Window_Control.Optional_Position_Target;
    command       : Guiyom.Display_Commands.Command_Access;
    lock_token    : Guiyom.Widget.Lock_Token;
    retained      : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Window: request_position requires an Alive window";
    end if;

    context := self.context;
    if context = null then
      raise Program_Error with
        "Guiyom.Widget.Window: Window has no Session";
    end if;

    capabilities := Guiyom.Session.Widget_Bridge.get_display (context.all)
      .get_native_window_capabilities;

    self.acquire (lock_token);
    begin
      if self.is_visible and then self.position_target.present and then
         self.position_target.value.kind /= Guiyom.Window_Control.Logical_Position
      then
        raise Program_Error with
          "Guiyom.Window: leaving anchored mode requires a hidden Window";
      end if;
      next_revision := self.position_control_revision;
      next_target   := self.position_target;

      Guiyom.Protocol.Window_Control.commit_position_request_locked
        (lifecycle => self.lifecycle_state,
         handle    => self.handle,
         revision  => next_revision,
         target    => next_target,
         x         => x,
         y         => y,
         snapshot  => snapshot);

      if capabilities.absolute_position_request then
        self.position_control_revision := next_revision;
        self.position_target           := next_target;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    if not capabilities.absolute_position_request then
      retained := False;
      Guiyom.Widget.release_live (self_ref);
      return False;
    end if;

    command := new Guiyom.Display_Commands.Command'
      (kind             => Guiyom.Display_Commands.Apply_Window_Position,
       position_control => snapshot);
    Guiyom.Session.Widget_Bridge.append_command (context.all, command);

    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return True;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end request_position;

  function set_size_limits
    (self   : in out Object;
     limits : Guiyom.Protocol.Window_Control.Client_Size_Limits) return Boolean
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    context      : Guiyom.Session.Context_Access;
    capabilities : Guiyom.Display.Native_Window_Capabilities;
    snapshot     : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    next_revision :
      Guiyom.Protocol.Window_Control.Size_Control_Revision;
    next_limits : Guiyom.Protocol.Window_Control.Client_Size_Limits;
    command    : Guiyom.Display_Commands.Command_Access;
    lock_token : Guiyom.Widget.Lock_Token;
    changed    : Boolean := False;
    retained   : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Window: set_size_limits requires an Alive window";
    end if;

    context := self.context;
    if context = null then
      raise Program_Error with
        "Guiyom.Widget.Window: Window has no Session";
    end if;

    capabilities := Guiyom.Session.Widget_Bridge.get_display (context.all)
      .get_native_window_capabilities;
    self.acquire (lock_token);
    begin
      next_revision := self.size_control_revision;
      next_limits   := self.client_size_limits;

      Guiyom.Protocol.Window_Control.commit_size_limits_locked
        (lifecycle    => self.lifecycle_state,
         handle       => self.handle,
         revision     => next_revision,
         pending      => self.pending_client_size,
         limits       => next_limits,
         resizable    => self.resizable,
         fixed_anchor => self.fixed_size_anchor,
         requested    => limits,
         snapshot     => snapshot,
         changed      => changed);

      if changed and then capabilities.size_limits then
        self.size_control_revision := next_revision;
        self.client_size_limits    := next_limits;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    if not capabilities.size_limits then
      retained := False;
      Guiyom.Widget.release_live (self_ref);
      return False;
    end if;

    if changed then
      command := new Guiyom.Display_Commands.Command'
      (kind         => Guiyom.Display_Commands.Apply_Window_Size_Control,
       size_control => snapshot);
      Guiyom.Session.Widget_Bridge.append_command (context.all, command);
    end if;

    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return True;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_size_limits;

  function get_size_limits (self : in out Object)
     return Guiyom.Protocol.Window_Control.Client_Size_Limits
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    result : Guiyom.Protocol.Window_Control.Client_Size_Limits;
    lock_token : Guiyom.Widget.Lock_Token;
    retained : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Window: get_size_limits requires an Alive window";
    end if;

    self.acquire (lock_token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: get_size_limits requires an Alive window";
      end if;
      result := self.client_size_limits;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return result;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end get_size_limits;

  function clear_size_limits (self : in out Object) return Boolean is
  begin
    return self.set_size_limits
      (Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS);
  end clear_size_limits;

  function set_resizable
    (self      : in out Object;
     resizable : Boolean) return Boolean
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    context      : Guiyom.Session.Context_Access;
    capabilities : Guiyom.Display.Native_Window_Capabilities;
    snapshot     : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    next_revision :
      Guiyom.Protocol.Window_Control.Size_Control_Revision;
    next_resizable : Boolean;
    next_anchor : Guiyom.Protocol.Window_Control.Optional_Client_Size;
    command    : Guiyom.Display_Commands.Command_Access;
    lock_token : Guiyom.Widget.Lock_Token;
    changed    : Boolean := False;
    retained   : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Window: set_resizable requires an Alive window";
    end if;

    context := self.context;
    if context = null then
      raise Program_Error with
        "Guiyom.Widget.Window: Window has no Session";
    end if;

    capabilities := Guiyom.Session.Widget_Bridge.get_display (context.all)
      .get_native_window_capabilities;
    self.acquire (lock_token);
    begin
      next_revision  := self.size_control_revision;
      next_resizable := self.resizable;
      next_anchor    := self.fixed_size_anchor;

      Guiyom.Protocol.Window_Control.commit_resizable_locked
        (lifecycle    => self.lifecycle_state,
         handle       => self.handle,
         revision     => next_revision,
         pending      => self.pending_client_size,
         observed     =>
           self.surface_configuration.logical_client_size,
         initial      => self.initial_client_size,
         limits       => self.client_size_limits,
         resizable    => next_resizable,
         fixed_anchor => next_anchor,
         requested    => resizable,
         snapshot     => snapshot,
         changed      => changed);

      if changed and then capabilities.resizable_control then
        self.size_control_revision := next_revision;
        self.resizable             := next_resizable;
        self.fixed_size_anchor     := next_anchor;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    if not capabilities.resizable_control then
      retained := False;
      Guiyom.Widget.release_live (self_ref);
      return False;
    end if;

    if changed then
      command := new Guiyom.Display_Commands.Command'
      (kind         => Guiyom.Display_Commands.Apply_Window_Size_Control,
       size_control => snapshot);
      Guiyom.Session.Widget_Bridge.append_command (context.all, command);
    end if;

    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return True;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_resizable;

  function is_resizable (self : in out Object) return Boolean
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    result : Boolean;
    lock_token : Guiyom.Widget.Lock_Token;
    retained : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Window: is_resizable requires an Alive window";
    end if;

    self.acquire (lock_token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: is_resizable requires an Alive window";
      end if;
      result := self.resizable;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return result;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end is_resizable;

  procedure get_observed_client_size
    (self      : in out Object;
     available : out Boolean;
     size      : out Guiyom.Size)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    lock_token : Guiyom.Widget.Lock_Token;
    retained : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Window: observed size requires an Alive window";
    end if;

    self.acquire (lock_token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: observed size requires an Alive window";
      end if;

      available :=
        self.surface_configuration.logical_client_size.present and then
        Guiyom.Protocol.Window_Control.is_valid_native_client_size
          (self.surface_configuration.logical_client_size.value);
      if available then
        size := self.surface_configuration.logical_client_size.value;
      else
        size := (width => 0, height => 0);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end get_observed_client_size;

  procedure set_theme
    (self       : in out Object;
     definition : Guiyom.Theme.Definition)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    candidate : Theme_Definition_Access :=
      new Guiyom.Theme.Definition'(definition);
    previous      : Theme_Definition_Access := null;
    change        : Theme_Change := No_Theme_Change;
    next_revision : Guiyom.Theme.Revision;
    lock_token : Guiyom.Widget.Lock_Token;
    retained   : Boolean := False;
  begin
    Guiyom.Theme.validate (candidate.all);

    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Window: set_theme requires an Alive window";
    end if;

    self.acquire (lock_token);
    begin
      if self.lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        raise Program_Error with
          "Guiyom.Widget.Window: set_theme requires an Alive window";
      elsif self.theme_definition = null then
        raise Program_Error with
          "Guiyom.Widget.Window: missing owned Theme";
      end if;

      change := classify_theme_change
        (self.theme_definition.all, candidate.all);

      if change /= No_Theme_Change then
        next_revision         :=
          Guiyom.Theme.next_revision (self.theme_revision);
        previous              := self.theme_definition;
        self.theme_definition := candidate;
        self.theme_revision   := next_revision;
        candidate             := null;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    free_theme_definition (previous);
    free_theme_definition (candidate);

    case change is
      when No_Theme_Change =>
        null;
      when Paint_Only =>
        self.repaint;
      when Measure_Changed =>
        self.invalidate_layout;
    end case;

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      free_theme_definition (previous);
      free_theme_definition (candidate);

      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_theme;

  function content_readiness_locked
    (self : Object) return Guiyom.Window_Control.Content_Readiness
  is
    result : Guiyom.Window_Control.Content_Readiness;
  begin
    result.required := self.strict_panes;
    if self.strict_panes and then strict_root_current_locked (self) and then
       self.surface_source_generation /= 0 and then
       self.last_surface_observation_sequence /= 0 and then
       Guiyom.Protocol.Window_Control.is_renderable (self.surface_configuration)
    then
      result.ready := True;
      result.source_generation := self.surface_source_generation;
      result.observation_sequence := self.last_surface_observation_sequence;
      result.configuration_revision := self.surface_configuration.revision;
      result.physical_extent := self.surface_configuration.physical_render_size.value;
    end if;
    return result;
  end content_readiness_locked;

  procedure commit_visibility_state
    (self : in out Object;
     state : Boolean;
     modal_available : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit;
     retire_input : access procedure (token : Guiyom.Widget.Lock_Token) := null)
  is
    lock_token : Guiyom.Widget.Lock_Token;
    next_revision : Guiyom.Protocol.Window_Control.Control_Revision;
    next_visible : Boolean;
    requested_visible : Boolean := state;
    next_position_revision : Guiyom.Protocol.Window_Control.Position_Control_Revision;
    next_position_target : Guiyom.Protocol.Window_Control.Optional_Position_Target;
    ordinary_accepted : Boolean := False;
    ordinary_refresh : Boolean := False;
  begin
    self.acquire (lock_token);
    begin
      if self.close_destroy_claimed then
        raise Program_Error with "Window close retirement already claimed";
      end if;
      if result.check_attempt and then
         (self.ordinary_attempt /= result.expected_attempt or else
          self.ordinary_control = null)
      then
        Guiyom.Widget.release (lock_token);
        return;
      end if;
      if not result.conditional or else
         (self.control_revision = result.expected_revision and then
          (result.expected_root = null or else
           (self.children.length = 1 and then
            self.children.first_element = result.expected_root)) and then
          (result.expected_focus = null or else
           self.focus.current_is_within_locked
             (result.expected_focus, Guiyom.Widget.Widget_Access'(self'Unchecked_Access),
              exact_target_only => True)) and then
          (not result.check_popup or else
           (Interfaces.Unsigned_64(self.popup_publication_revision) =
              result.expected_popup and then strict_root_current_locked (self) and then
            (result.expected_pane = result.expected_root or else
             popup_chain_depth_for_widget_locked (self, result.expected_pane) /= 0))) and then
          (not result.strict_snapshot or else
           (self.layout_input_revision = result.expected_layout and then
            Interfaces.Unsigned_64(self.theme_revision) = result.expected_theme and then
            Interfaces.Unsigned_64(self.surface_configuration.revision) =
              result.expected_configuration and then
            Interfaces.Unsigned_64(self.popup_publication_revision) =
              result.expected_popup)))
      then
      if result.require_content_ready and then
         (not self.is_visible or else not content_readiness_locked (self).ready)
      then
        Guiyom.Widget.release (lock_token);
        return;
      end if;
      next_position_revision := self.position_control_revision;
      next_position_target := self.position_target;
      if result.anchor_change then
        if self.creation_policy.role /= Guiyom.Non_Activating_Auxiliary_Window then
          raise Program_Error with "Guiyom.Window: anchors require an auxiliary Window";
        end if;
        requested_visible := self.is_visible and then not result.anchor_invalidated;
        Guiyom.Protocol.Window_Control.commit_anchor_request_locked
          (self.lifecycle_state, self.handle, next_position_revision,
           next_position_target, result.anchor, result.anchor_invalidated,
           result.position_control);
      end if;
      if requested_visible and then self.strict_panes and then
         self.layout_input_revision = Interfaces.Unsigned_64'Last
      then
        raise Program_Error with "Guiyom.Window: strict menu layout revision exhausted";
      end if;
      if requested_visible and then self.is_modal and then not modal_available then
        raise Program_Error with "another visible modal Window is already active";
      end if;
      if requested_visible and then next_position_target.present and then
         next_position_target.value.kind = Guiyom.Window_Control.Invalidated_Anchor
      then
        raise Program_Error with
          "Guiyom.Window: Show requires a fresh anchor after invalidation";
      end if;
      Guiyom.Protocol.Window_Control.capture_position_control_locked
        (self.lifecycle_state, self.handle, next_position_revision,
         next_position_target, result.position_control);
      next_revision := self.control_revision;
      next_visible := self.is_visible;
      Guiyom.Protocol.Window_Control.commit_visibility_locked
        (lifecycle => self.lifecycle_state, handle => self.handle,
         revision => next_revision, visible => next_visible,
         modal => self.is_modal, parent_handle => self.parent_handle,
         activation_mode => self.activation_mode, requested_visible => requested_visible,
         snapshot => result.snapshot, changed => result.changed);
      if result.ordinary then
        if result.ordinary_control = null then
          raise Program_Error with "ordinary visibility has no Session owner";
        end if;
        ordinary_refresh := requested_visible and then
          (result.require_content_ready or else result.anchor_change);
        if requested_visible and then not ordinary_refresh then
          result.ordinary_control.reserve
            (self.identity, self.handle, next_revision,
             result.ordinary_key, ordinary_accepted);
          if not ordinary_accepted then
            raise Guiyom.Widget.Window.Presentation_Unavailable with
              "ordinary presentation is occupied or its source is closed";
          end if;
          result.ordinary_reserved := True;
        else
          result.ordinary_key := self.ordinary_attempt;
          if ordinary_refresh and then not result.ordinary_control.permits_input
            (result.ordinary_key)
          then
            Guiyom.Widget.release (lock_token);
            return;
          end if;
        end if;
      end if;
      -- Both potentially overflowing protocol operations succeeded. Mandatory
      -- compact-tip preparation is still before authoritative control commit:
      -- failure leaves the old visibility/native intent, while safely retired
      -- claims remain retired and their caller settles receipts off Z.
      if retire_input /= null and then
         (result.changed or else result.anchor_change or else
          (next_position_target.present and then
           next_position_target.value.kind /= Guiyom.Window_Control.Logical_Position))
      then
        retire_input(lock_token);
      end if;
      -- Prepare every potentially fallible value before the terminal claim.
      result.content_readiness := content_readiness_locked (self);
      if result.ordinary and then not requested_visible and then
         self.ordinary_attempt.attempt /= 0
      then
        result.ordinary_control.claim_terminal
          (self.ordinary_attempt, result.selection_origin, ordinary_accepted);
        if not ordinary_accepted and then
           (result.selection_origin or else result.check_attempt)
        then
          Guiyom.Widget.release (lock_token);
          return;
        end if;
      end if;
      -- No callback/allocation occurs between terminal claim and publication.
      self.position_control_revision := next_position_revision;
      self.position_target := next_position_target;
      self.control_revision := next_revision;
      self.is_visible := next_visible;
      if result.ordinary_reserved then
        self.ordinary_attempt := result.ordinary_key;
        self.ordinary_control := result.ordinary_control;
      end if;
      self.strict_ready_attempt_revision :=
        (if next_visible and then result.content_readiness.ready
         then next_revision else 0);
      result.committed := True;
      if result.retire_popup_chain then
        clear_popup_chain_from_depth_locked (self, 1);
      end if;
      if result.changed or else result.anchor_change or else
         (next_position_target.present and then
          next_position_target.value.kind /= Guiyom.Window_Control.Logical_Position)
      then
        Guiyom.Widget.invalidate_pointer_subtree_locked
          (Guiyom.Widget.Object'class(self), Guiyom.Widget.All_Input);
      end if;
      end if;
    exception
      when failure : others =>
        declare primary : Ada.Exceptions.Exception_Occurrence; begin
          Ada.Exceptions.Save_Occurrence (primary, failure);
          begin Guiyom.Widget.release (lock_token);
          exception when others => null; end;
          Ada.Exceptions.Reraise_Occurrence (primary);
        end;
    end;
    Guiyom.Widget.release (lock_token);
  end commit_visibility_state;

  procedure apply_visibility
    (self : in out Object; state : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit)
  is
    command : Guiyom.Display_Commands.Command_Access;
    retirement : Compact_Input_Retirement;
    settled : Boolean := False;

    procedure retire_input (token : Guiyom.Widget.Lock_Token) is
      pane : constant Guiyom.Widget.Widget_Access :=
        presented_strict_pane_locked(self);
    begin
      -- The immutable compact mode and exact owned tip are resolved under
      -- the original commit token. Root-only input retains its existing path.
      if pane /= null and then pane /= self.strict_root then
        prepare_compact_retirement_locked(self, pane, token, retirement);
      end if;
    end retire_input;

    procedure settle is
    begin
      if not settled then
        settled := True;
        settle_compact_retirement(self, retirement);
      end if;
    end settle;
  begin
    result.ordinary := self.creation_policy.role = Guiyom.Ordinary_Menu_Window;
    if self.context = null then
      if self.compact_panes then
        commit_visibility_state(self, state, True, result, retire_input'Access);
      else
        commit_visibility_state(self, state, True, result);
      end if;
    elsif self.compact_panes then
      Guiyom.Session.Widget_Bridge.commit_window_visibility
        (self.context.all, self.identity,
         Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access)),
         state, result, retire_input'Access);
    else
      Guiyom.Session.Widget_Bridge.commit_window_visibility
        (self.context.all, self.identity,
         Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access)),
         state, result);
    end if;
    if not result.committed then settle; return; end if;
    if result.ordinary and then not result.snapshot.visible then
      Guiyom.Session.Widget_Bridge.wake_ordinary_presentation (self.context.all);
    end if;
    if self.context /= null then
      if result.ordinary then
        declare
          token : Guiyom.Widget.Lock_Token;
          fail : Boolean;
        begin
          self.acquire (token);
          fail := (if result.snapshot.visible then
                     self.ordinary_show_allocation_failure_for_test
                   else self.ordinary_hide_allocation_failure_for_test);
          if result.snapshot.visible then
            self.ordinary_show_allocation_failure_for_test := False;
          else
            self.ordinary_hide_allocation_failure_for_test := False;
          end if;
          Guiyom.Widget.release (token);
          if fail then
            raise Storage_Error with "ordinary visibility command allocation fault";
          end if;
        end;
      end if;
      if result.snapshot.visible then
        command := new Guiyom.Display_Commands.Command'
          (kind => Guiyom.Display_Commands.Show_Window,
           show_window =>
             (handle => result.snapshot.identity.handle,
              revision => result.snapshot.identity.revision,
              is_modal => result.snapshot.modal,
              parent_handle => result.snapshot.parent_handle,
              activation_mode => result.snapshot.activation_mode,
               position_control => result.position_control,
               content_readiness => result.content_readiness));
      else
        command := new Guiyom.Display_Commands.Command'
          (kind => Guiyom.Display_Commands.Hide_Window,
           hide_window =>
             (handle => result.snapshot.identity.handle,
              revision => result.snapshot.identity.revision));
      end if;
      Guiyom.Session.Widget_Bridge.append_command (self.context.all, command);
    end if;
    if result.changed then self.repaint; end if;
    -- Publish the committed command before callbacks can issue newer controls.
    -- Registry Z and Window LCBS are no longer held here.
    settle;
  exception
    when error : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence(primary, error);
        if result.ordinary and then result.committed and then result.snapshot.visible then
          result.ordinary_control.cancel_logical
            (result.ordinary_key, Guiyom.Display_Channels.Publication_Failed);
          -- The primary failure is still propagated; notification is best-effort
          -- only, never authority to discard the retained obligation.
          begin
            Guiyom.Session.Widget_Bridge.wake_ordinary_presentation (self.context.all);
          exception when others => null; end;
        end if;
        begin
          settle;
        exception
          when secondary : others =>
            declare
              function clipped (value : String) return String is
                (value(value'First .. value'First + Natural'Min(value'Length, 512) - 1));
              function combined_message return String is
              begin
                return clipped(Ada.Exceptions.Exception_Message(primary)) &
                  "; compact visibility settlement=" &
                  clipped(Ada.Exceptions.Exception_Name(secondary)) & ": " &
                  clipped(Ada.Exceptions.Exception_Message(secondary));
              exception
                when others =>
                  -- Diagnostic allocation must not replace the initiating
                  -- failure, particularly Storage_Error.
                  Ada.Exceptions.Reraise_Occurrence(primary);
              end combined_message;
            begin
              Ada.Exceptions.Raise_Exception
                (Ada.Exceptions.Exception_Identity(primary), combined_message);
            end;
        end;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end apply_visibility;

  procedure root_set_visible
    (self : in out Object; state : Boolean)
  is
    result : Guiyom.Session_Internals.Window_Visibility_Commit;
  begin
    apply_visibility (self, state, result);
  end root_set_visible;

  -- Internal runtime hook used by Guiyom.Session while the Session Z-order
  -- boundary is held. Application code must call set_modal instead.
  procedure commit_modal_state
    (self                    : in out Object;
     requested_modal : Boolean; active : out Boolean)
  is
    next_modal         : Boolean;
    changed            : Boolean;
    lock_token         : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (lock_token);
    begin
      next_modal         := self.is_modal;

      Guiyom.Protocol.Window_Control.commit_modal_locked
        (lifecycle               => self.lifecycle_state,
         visible                 => self.is_visible,
         modal                   => next_modal,
         requested_modal         => requested_modal,
         changed                 => changed);

      active := next_modal and then self.is_visible;
      if changed then
        self.is_modal      := next_modal;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);
  end commit_modal_state;

  procedure capture_recovery_snapshot
    (self : in out Object;
     item : out Guiyom.Snapshot.Window_Snapshot)
  is
    lock_token : Guiyom.Widget.Lock_Token;
    size_control :
      Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    position_control :
      Guiyom.Protocol.Window_Control.Position_Control_Snapshot;
    observed_client_size :
      Guiyom.Protocol.Window_Control.Optional_Client_Size;
  begin
    self.acquire (lock_token);
    begin
      -- All logical control fields and their revision are copied under the
      -- same Window boundary. This prevents a snapshot from pairing an older
      -- visibility value with a newer revision.
      Guiyom.Protocol.Window_Control.capture_size_control_locked
        (lifecycle    => self.lifecycle_state,
         handle       => self.handle,
         revision     => self.size_control_revision,
         pending      => self.pending_client_size,
         limits       => self.client_size_limits,
         resizable    => self.resizable,
         fixed_anchor => self.fixed_size_anchor,
         snapshot     => size_control);

      Guiyom.Protocol.Window_Control.capture_position_control_locked
        (lifecycle => self.lifecycle_state,
         handle    => self.handle,
         revision  => self.position_control_revision,
         target    => self.position_target,
         snapshot  => position_control);

      if self.surface_configuration.logical_client_size.present and then
         Guiyom.Protocol.Window_Control.is_valid_native_client_size
           (self.surface_configuration.logical_client_size.value)
      then
        observed_client_size :=
          (present => True,
           value => self.surface_configuration.logical_client_size.value);
      else
        observed_client_size := (present => False);
      end if;

      item :=
        (handle           => self.handle,
         owner_identity   => self.identity,
         initial_client_size  => self.initial_client_size,
         observed_client_size => observed_client_size,
         size_control         => size_control,
         position_control     => position_control,
         is_visible       => self.is_visible,
          content_readiness => content_readiness_locked (self),
         z_order          => 0,
         control_revision => self.control_revision,
         title            => self.title,
         creation_policy  => self.creation_policy,
         is_modal         => self.is_modal,
         parent_handle    => self.parent_handle);
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);
  end capture_recovery_snapshot;

  procedure set_modal
    (self : in out Object; state : Boolean)
  is
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
  begin
    -- The facade's exact Window Call Lease keeps this owner admitted.
    Guiyom.Session.Widget_Bridge.register_modal_window
      (self.context.all, self.identity, widget, state);
  end set_modal;

  function is_modal (self : Object) return Boolean is
  begin
    return self.is_modal;
  end is_modal;

  function get_title (self : Object)
  return Ada.Strings.Unbounded.Unbounded_String is
  begin
    return self.title;
  end get_title;

  function get_transient_for_handle (self : Object) return Guiyom.Window_Handle is
  begin
    return self.parent_handle;
  end get_transient_for_handle;

  procedure set_activation_mode
    (self : in out Object;
     mode : Guiyom.Activation_Mode)
  is
    changed    : Boolean;
    lock_token : Guiyom.Widget.Lock_Token;

    next_mode : Guiyom.Activation_Mode;
  begin
    self.acquire (lock_token);
    begin
      if self.creation_policy.role =
           Guiyom.Non_Activating_Auxiliary_Window
         and then mode = Guiyom.Activate
      then
        raise Program_Error with
          "Guiyom.Widget.Window: auxiliary Window cannot activate";
      end if;

      next_mode := self.activation_mode;

      Guiyom.Protocol.Window_Control.commit_activation_locked
        (lifecycle       => self.lifecycle_state,
         activation_mode => next_mode,
         requested_mode  => mode,
         changed         => changed);

      if changed then
        self.activation_mode := next_mode;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);
  end set_activation_mode;

  function get_activation_mode (self : Object) return Guiyom.Activation_Mode is
  begin
    return self.activation_mode;
  end get_activation_mode;

  function root_get_scales (self : in out Object) return Guiyom.Scale_Set
  is
    scales     : Guiyom.Scale_Set;
    lock_token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (lock_token);
    begin
      scales := logical_typography_scales(self);
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    return scales;
  end root_get_scales;

  function current_line_font (self : Object) return Guiyom.Fonts.Description is
  begin
    return Guiyom.Fonts.scale_description
      (self.theme_definition.typography.default_font,
       logical_typography_scales(self).text_scale_factor);
  end current_line_font;

  function line_metric_current (self : Object) return Boolean is
  begin
    return self.line_metric_key_valid and then
      self.line_metric_factory = self.text_layout_factory and then
      self.line_metric_font = current_line_font (self);
  end line_metric_current;

  procedure root_default_line_height
    (self : in out Object; height : in out Guiyom.Coord) is
  begin
    height := 0;
    if self.line_metric_cleanup_uncertain then
      raise Program_Error with "Window font metric cleanup is uncertain";
    end if;
    if line_metric_current (self) then
      if self.line_metric_failed then return; end if;
      if self.line_metric_height > 0 then height := self.line_metric_height; return; end if;
      if self.line_metric_busy then return; end if;
    end if;
    if self.text_layout_factory /= null then
      self.line_metric_requested := True;
      self.root_invalidate_layout;
    end if;
    return;
  end root_default_line_height;

  -- Entered only by visual_callback with an exact live Window call lease, and
  -- before its structural LCBS. One bounded paragraph supplies the default
  -- font's line box; it is unrelated to model count or displayed row strings.
  procedure prepare_default_line_height (self : in out Object) is
    token : Guiyom.Widget.Lock_Token;
    font : Guiyom.Fonts.Description;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    theme_revision : Guiyom.Theme.Revision;
    height : Guiyom.Coord := 0;
    status : Clair.Status.Code;
    admitted : Boolean := False;
    locked : Boolean := False;
    boundary_uncertain : Boolean := False;
    cleanup_attempted : Boolean := False;

    procedure unlock is
    begin
      locked := False;
      boundary_uncertain := True;
      Guiyom.Widget.release (token);
      boundary_uncertain := False;
    end unlock;

    procedure clear_scratch is
    begin
      if cleanup_attempted then
        raise Program_Error with "Window font metric cleanup cannot be retried";
      end if;
      if self.line_metric_layout /= null then
        cleanup_attempted := True;
        status := factory.destroy_layout (self.line_metric_layout);
        if status /= Clair.Status.OK or else self.line_metric_layout /= null then
          raise Program_Error with "Window font metric layout destruction failed";
        end if;
        cleanup_attempted := False;
      end if;
    end clear_scratch;
  begin
    self.acquire (token);
    locked := True;
    begin
      if self.line_metric_requested and then not self.line_metric_busy and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        self.text_layout_factory /= null
      then
        if self.line_metric_cleanup_uncertain then
          raise Program_Error with "Window font metric ownership is quarantined";
        end if;
        font := current_line_font (self);
        factory := self.text_layout_factory;
        theme_revision := self.theme_revision;
        self.line_metric_font := font;
        self.line_metric_factory := factory;
        self.line_metric_key_valid := True;
        self.line_metric_height := 0;
        self.line_metric_failed := False;
        self.line_metric_requested := False;
        self.line_metric_busy := True;
        admitted := True;
      end if;
    end;
    unlock;
    if not admitted then return; end if;

    status := factory.create_layout (self.line_metric_layout);
    if status /= Clair.Status.OK or else self.line_metric_layout = null then
      raise Program_Error with "Window font metric layout creation failed";
    end if;
    self.line_metric_layout.set_font_description (font);
    self.line_metric_layout.set_wrap_mode (Guiyom.Text_Layout.None);
    self.line_metric_layout.set_text ("Mg");
    height := self.line_metric_layout.get_extents.height;
    if height <= 0 or else self.line_metric_layout.get_line_count /= 1 then
      raise Program_Error with "Window font metric must be one positive line";
    end if;
    clear_scratch;

    self.acquire (token);
    locked := True;
    begin
      self.line_metric_busy := False;
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        self.theme_revision = theme_revision and then line_metric_current (self)
      then
        self.line_metric_height := height;
        self.line_metric_requested := False;
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.is_layout_pending := True;
      else
        self.line_metric_key_valid := False;
        if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
          self.line_metric_requested := True;
          self.root_invalidate_layout;
        end if;
      end if;
    end;
    unlock;
  exception
    when failure : others =>
      declare
        primary, secondary : Ada.Exceptions.Exception_Occurrence;
        secondary_present : Boolean := False;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not secondary_present then
            Ada.Exceptions.Save_Occurrence (secondary, error);
            secondary_present := True;
          end if;
        end remember;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        if not boundary_uncertain then
          if locked then
            begin unlock; exception when error : others => remember (error); end;
          end if;
          if admitted and then not boundary_uncertain then
            if not cleanup_attempted then
              begin clear_scratch;
              exception when error : others => remember (error); end;
            end if;
            begin
              self.acquire (token);
              locked := True;
              self.line_metric_cleanup_uncertain := cleanup_attempted;
              self.line_metric_busy := False;
              self.line_metric_failed := True;
              self.line_metric_requested := False;
              unlock;
            exception
              when error : others => remember (error);
            end;
          end if;
        end if;
        if secondary_present then
          Ada.Exceptions.Raise_Exception
            (Ada.Exceptions.Exception_Identity (primary),
             Ada.Exceptions.Exception_Message (primary) &
             "; font metric settlement=" & Ada.Exceptions.Exception_Name (secondary));
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end prepare_default_line_height;

  procedure on_destroying (self : in out Object) is
  begin
    -- A pre-Registry construction failure cannot have admitted input/DnD.
    -- Registry-owned Windows retire DnD in cleanup_interaction_state.
    self.animation_subtree_requested := False;
    self.animation_requested := False;
    self.animation_next_at := Ada.Real_Time.Time_Last;
    self.focus.clear
      (expected_boundary =>
         Guiyom.Widget.Widget_Access'(self'unchecked_access));
  end on_destroying;

  procedure finalize_impl (self : in out Object) is
  begin
    -- Registry-owned Windows are finalized through cleanup_step.  This
    -- fallback exists only for an allocation that failed before Registry
    -- attachment completed.
    if self.identity /= Guiyom.NULL_WINDOW_IDENTITY and then
       self.context /= null
    then
      Guiyom.Session.Widget_Bridge.retire_window (self.context.all, self.identity);
      return;
    end if;

    Guiyom.Widget.finalize_impl (Guiyom.Widget.Object(self));
    -- A pre-Registry allocation still owns any locally built batch. Batch
    -- tokens have no implicit finalizer and must be explicitly retired.
    Guiyom.Render_Commands.clear (self.cached_batch);
    release_owned_theme (self);
  end finalize_impl;

  procedure root_invalidate
    (self       : in out Object;
     dirty_area : Guiyom.Rect)
  is
    schedule_visual : Boolean := False;
    context         : Guiyom.Session.Context_Access := null;
    identity        : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    lock_token      : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (lock_token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        -- The Window owns the durable paint obligation. Session queue
        -- admission is only a processing opportunity and cannot revoke it.
        self.dirty_rect := Guiyom.union_rect (self.dirty_rect, dirty_area);
        schedule_visual :=
          Guiyom.Protocol.Rendering.request_window_paint_locked
            (self.is_paint_pending, self.paint_rearm_pending);
        context  := self.context;
        identity := self.identity;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    if schedule_visual and then
       context /= null and then
       identity /= Guiyom.NULL_WINDOW_IDENTITY
    then
      declare
        accepted : constant Boolean :=
          Guiyom.Session.Widget_Bridge.request_window_visual_opportunity
            (context.all, identity);
        pragma unreferenced (accepted);
      begin
        null;
      end;
    end if;
  end root_invalidate;

  function request_active_focus
    (self      : in out Object;
     timestamp : Long_Long_Integer := 0) return Boolean
  is
    context      : Guiyom.Session.Context_Access;
    handle       : Guiyom.Window_Handle;
    capabilities : Guiyom.Display.Native_Window_Capabilities;
    command      : Guiyom.Display_Commands.Command_Access;
    lock_token   : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (lock_token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: request_active_focus requires an Alive window";
      end if;

      if self.creation_policy.role =
           Guiyom.Non_Activating_Auxiliary_Window
      then
        raise Program_Error with
          "Guiyom.Widget.Window: auxiliary Window cannot request active focus";
      end if;

      context := self.context;
      handle  := self.handle;
      if context = null or else handle = Guiyom.NULL_WINDOW_HANDLE then
        raise Program_Error with
          "Guiyom.Widget.Window: request_active_focus requires a live native target";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    capabilities := Guiyom.Session.Widget_Bridge.get_display (context.all)
      .get_native_window_capabilities;
    if not capabilities.active_focus_request then
      return False;
    end if;

    command := new Guiyom.Display_Commands.Command'
      (kind  => Guiyom.Display_Commands.Request_Focus,
       focus => (handle => handle, timestamp => timestamp));
    Guiyom.Session.Widget_Bridge.append_command (context.all, command);
    return True;
  end request_active_focus;

  procedure retain_focus_completion_root_locked
    (self       : in out Object;
     transition : in out Guiyom.Widget.Focus_Transition)
  is
    root : constant Guiyom.Widget.Widget_Access := self'unchecked_access;
  begin
    -- Even an unchanged/rejected logical request must reconcile the existing
    -- external projection. Never turn a borrowed Closing root into an owner.
    if transition.root = null and then Guiyom.Widget.retain_live (root) then
      transition.root := root;
    end if;
  end retain_focus_completion_root_locked;

  procedure prepare_scoped_focus
    (self  : in out Object;
     scope : not null Guiyom.Widget.Widget_Access;
     dir   : Guiyom.Widget.Focus.Direction;
     expected : Guiyom.Protocol.Window_Control.Control_Revision;
     accepted : out Boolean;
     root : Guiyom.Widget.Widget_Access := null;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
     reveal_witness : access Boolean := null)
  is
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    transition : Guiyom.Widget.Focus_Transition;
    repaint : Guiyom.Rect := (0, 0, 0, 0);
    reveal_requested : Boolean := False;
  begin
    accepted := False;
    -- Public focus entry owns its complete outside-LCBS callback interval.
    -- Internal composite callers must use the explicit preparation carrier.
    if Ada.Task_Identification."="
      (self.lock_owner, Ada.Task_Identification.Current_Task)
    then
      raise Program_Error with
        "Guiyom.Widget.Window: public focus entry requires no pre-held " &
        "Window LCBS";
    end if;
    -- Scope admission owns the exact Window boundary during preparation only.
    scope.acquire (token);
    locked := True;
    if token.target = null or else
       token.target.all not in Object'class or else
       Ref(token.target) /= self'unchecked_access
    then
      raise Program_Error with
        "Guiyom.Widget.Window: focus scope does not belong to this Window";
    end if;
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "Guiyom.Widget.Window: focus Window must be alive";
    end if;
    if expected /= 0 and then
      (not self.is_visible or else self.control_revision /= expected or else
       self.children.length /= 1 or else
       self.children.first_element /= (if root = null then scope else root) or else
       (root /= null and then
        (not strict_root_current_locked (self) or else
         self.popup_publication_revision /= publication or else
         (if self.popup_chain_depth = 0 then scope /= root
          else popup_widget_at_depth_locked (self, Positive(self.popup_chain_depth)) /= scope))))
    then
      locked := False;
      Guiyom.Widget.release (token);
      return;
    end if;
    mark_text_input_focus_dirty_locked (Ref'(self'Unchecked_Access));
    if not self.destroy_requested then
      accepted := True;
      self.focus.prepare_advance
        (scope, dir, transition,
         expected_boundary =>
           Guiyom.Widget.Widget_Access'(self'unchecked_access));
      if reveal_witness /= null then
        reveal_witness.all := False;
        reveal_requested := True;
        repaint := (0, 0, self.width, self.height);
      end if;
    end if;
    retain_focus_completion_root_locked (self, transition);
    locked := False;
    Guiyom.Widget.release (token);
    if reveal_requested then self.invalidate(repaint); end if;
    Guiyom.Widget.complete_focus_transition (transition);
  exception
    when others =>
      if locked then
        locked := False;
        begin
          Guiyom.Widget.release (token);
        exception
          when others =>
            null;
        end;
      end if;
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      raise;
  end prepare_scoped_focus;

  procedure advance_focus_within
    (self : in out Object;
     scope : not null Guiyom.Widget.Widget_Access;
     dir : Guiyom.Widget.Focus.Direction)
  is
    accepted : Boolean;
  begin
    prepare_scoped_focus (self, scope, dir, 0, accepted);
  end advance_focus_within;

  function focus_is_within
    (self  : in out Object;
     scope : not null Guiyom.Widget.Widget_Access) return Boolean
  is
    focused : Guiyom.Widget.Widget_Access := null;
    current : Guiyom.Widget.Widget_Access := null;
    result  : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
  begin
    scope.acquire (token);
    begin
      if token.target = null or else
         token.target.all not in Object'class or else
         Ref(token.target) /= self'unchecked_access
      then
        raise Program_Error with
          "Guiyom.Widget.Window: focus scope does not belong to this Window";
      end if;

      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: focus Window must be alive";
      end if;

      focused := self.focus.get_focused_widget;
      current := focused;
      while current /= null loop
        if current = scope then
          result := True;
          exit;
        end if;
        current := current.parent;
      end loop;
    exception
      when others =>
        if focused /= null then
          Guiyom.Widget.release_live (focused);
        end if;
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if focused /= null then
      Guiyom.Widget.release_live (focused);
    end if;
    return result;
  end focus_is_within;

  procedure mark_text_input_focus_dirty_locked (self : Ref) is
  begin
    self.text_focus_dirty := True;
  end mark_text_input_focus_dirty_locked;

  procedure reconcile_external_text_focus (self : Ref)
  is

    me : constant Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Current_Task;
    token : Guiyom.Widget.Lock_Token;
    desired : Guiyom.Widget.Widget_Access := null;
    desired_owned : Boolean := False;
    dirty : Boolean := False;
    published_activation : Guiyom.Text_Input.Activation_Epoch
                         := Guiyom.Text_Input.NO_ACTIVATION;
    readiness_context : Guiyom.Session.Context_Access := null;
    readiness_status : Clair.Status.Code;

    procedure mark_retry is
      retry_token : Guiyom.Widget.Lock_Token;
    begin
      self.acquire (retry_token);
      self.text_focus_dirty := True;
      Guiyom.Widget.release (retry_token);
    end mark_retry;

    procedure release_desired
    is
      owned : constant Guiyom.Widget.Widget_Access
            := (if desired_owned then desired else null);
    begin
      desired       := null;
      desired_owned := False;
      if owned /= null then
        Guiyom.Widget.release_live (owned);
      end if;
    end release_desired;

    procedure retire_published
    is
      retired : constant Guiyom.Widget.Widget_Access
              := self.text_focus_published;
      retired_activation : constant Guiyom.Text_Input.Activation_Epoch
                         := self.text_focus_published_activation;
      remaining : Guiyom.Text_Input.Activation_Epoch;
    begin
      if retired = null then
        return;
      end if;
      if retired.text_input_focus_handler = null then
        raise Program_Error with
          "Guiyom.Widget.Window: published text focus lost its handler";
      end if;
      remaining := retired.text_input_focus_handler
        (retired, Guiyom.Widget.Widget_Access(self),
         Guiyom.Widget.Retire_Provider_Focus, retired_activation);
      if remaining /= Guiyom.Text_Input.NO_ACTIVATION then
        raise Program_Error with
          "Guiyom.Widget.Window: text focus-out remained externally active";
      end if;
      self.text_focus_published            := null;
      self.text_focus_published_activation := Guiyom.Text_Input.NO_ACTIVATION;
      self.text_focus_retire_required      := False;
      Guiyom.Widget.release_live (retired);
    end retire_published;
  begin
    -- Logical focus loss can retire editor input barriers while their storage
    -- work still runs. Wake readiness before serialized foreign deactivation,
    -- outside LCBS. The admitted Window operation or Session teardown owner
    -- keeps this Session and its Queue alive across reconciliation.
    self.acquire (token);
    begin
      dirty := self.text_focus_dirty;
      readiness_context := self.context;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    if dirty and then readiness_context /= null then
      readiness_status := Guiyom.Session.Widget_Bridge.notify_input_completion (readiness_context.all);
      if readiness_status /= Clair.Status.OK then
        raise Program_Error with "Window: input readiness notification failed";
      end if;
    end if;

    -- Reentrant focus changes on the same task are coalesced into the outer
    -- reconciliation. Other callers block here without holding LCBS.
    if self.text_focus_flush_owner = me then
      return;
    end if;

    self.text_focus_flush_mutex.lock;
    self.text_focus_flush_owner := me;
    begin
      loop
        self.acquire (token);
        begin
          dirty := self.text_focus_dirty;
          self.text_focus_dirty := False;
          desired := self.focus.get_focused_widget;
          desired_owned := desired /= null;

          if desired /= null and then
             (not Guiyom.Widget.Object(desired.all).is_focused or else
              desired.text_input_focus_handler = null or else
              not compact_target_current_locked(self.all, desired))
          then
            release_desired;
          end if;
        exception
          when others =>
            Guiyom.Widget.release (token);
            raise;
        end;
        Guiyom.Widget.release (token);

        if not dirty and then self.text_focus_published = null and then
           desired = null
        then
          exit;
        end if;

        if self.text_focus_published /= null and then
           (self.text_focus_published /= desired or else
            self.text_focus_retire_required)
        then
          retire_published;
        end if;

        if desired /= null then
          if self.text_focus_published = null then
            published_activation := desired.text_input_focus_handler
              (desired, Guiyom.Widget.Widget_Access(self),
               Guiyom.Widget.Reserve_Provider_Focus,
               Guiyom.Text_Input.NO_ACTIVATION);
            if published_activation /= Guiyom.Text_Input.NO_ACTIVATION then
              -- Transfer the existing desired retain before any foreign call.
              self.text_focus_published            := desired;
              self.text_focus_published_activation := published_activation;
              self.text_focus_retire_required      := True;
              desired_owned                       := False;
            end if;
          end if;

          if self.text_focus_published = desired then
            published_activation := desired.text_input_focus_handler
              (desired, Guiyom.Widget.Widget_Access(self),
               Guiyom.Widget.Activate_Provider_Focus,
               self.text_focus_published_activation);
            if published_activation = Guiyom.Text_Input.NO_ACTIVATION then
              retire_published;
            elsif published_activation /=
                  self.text_focus_published_activation
            then
              raise Program_Error with
                "Window: provider activation replaced its reservation";
            else
              self.text_focus_retire_required := False;
            end if;
          end if;
        end if;

        release_desired;

        self.acquire (token);
        begin
          dirty := self.text_focus_dirty;
        exception
          when others =>
            Guiyom.Widget.release (token);
            raise;
        end;
        Guiyom.Widget.release (token);
        exit when not dirty;
      end loop;
    exception
      when failure : others =>
        declare
          first_error : Ada.Exceptions.Exception_Occurrence;
          failures : Guiyom.Widget.Focus_Failure_Summary;
        begin
          Ada.Exceptions.Save_Occurrence (first_error, failure);
          if self.text_focus_retire_required then
            begin
              retire_published;
            exception
              when cleanup_failure : others =>
                -- Exact ownership stays published for a later retirement.
                Guiyom.Widget.note_focus_failure
                  (failures, Guiyom.Widget.Focus_Effects_Cleanup,
                   cleanup_failure);
            end;
          end if;
          -- Every obligation settles independently. A release can fail after
          -- decrementing its hold; it must not strand the flush mutex or
          -- replace the provider/notification failure that brought us here.
          begin
            release_desired;
          exception
            when cleanup_failure : others =>
              Guiyom.Widget.note_focus_failure
                (failures, Guiyom.Widget.Focus_Hold_Release, cleanup_failure);
          end;
          begin
            mark_retry;
          exception
            when cleanup_failure : others =>
              Guiyom.Widget.note_focus_failure
                (failures, Guiyom.Widget.Focus_Completion, cleanup_failure);
          end;
          self.text_focus_flush_owner := Ada.Task_Identification.Null_Task_Id;
          begin
            self.text_focus_flush_mutex.unlock;
          exception
            when cleanup_failure : others =>
              Guiyom.Widget.note_focus_failure
                (failures, Guiyom.Widget.Focus_Completion, cleanup_failure);
          end;
          Guiyom.Widget.report_focus_failures (failures);
          Ada.Exceptions.Reraise_Occurrence (first_error);
        end;
    end;

    self.text_focus_flush_owner := Ada.Task_Identification.Null_Task_Id;
    self.text_focus_flush_mutex.unlock;
  end reconcile_external_text_focus;

  overriding procedure root_reconcile_text_input_focus
    (self : in out Object) is
  begin
    reconcile_external_text_focus (Ref'(self'Unchecked_Access));
  end root_reconcile_text_input_focus;

  overriding procedure root_deliver_focus_transition
    (self       : in out Object;
     transition : in out Guiyom.Widget.Focus_Transition)
  is
    failed : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;
    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
      else
        Guiyom.Widget.note_focus_failure
          (transition.failures, Guiyom.Widget.Focus_Notification, failure);
      end if;
    end remember;
  begin
    -- The carrier retains this exact root through every callback and cleanup
    -- tail. Each independent obligation runs even if an earlier one failed.
    begin
      reconcile_external_text_focus (Ref'(self'Unchecked_Access));
    exception
      when failure : others =>
        remember (failure);
    end;
    begin
      self.focus.deliver (transition);
    exception
      when failure : others =>
        remember (failure);
    end;
    begin
      activate_focus_tooltip (self'unchecked_access);
    exception
      when failure : others =>
        remember (failure);
    end;
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    end if;
  end root_deliver_focus_transition;

  procedure request_widget_focus
    (self           : in out Object;
     target         : Guiyom.Widget.Widget_Access;
     show_indicator : Boolean := True)
  is
    lock_token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    transition : Guiyom.Widget.Focus_Transition;
  begin
    -- Public focus entry owns its complete outside-LCBS callback interval.
    -- Internal composite callers must use the explicit preparation carrier.
    if Ada.Task_Identification."="
      (self.lock_owner, Ada.Task_Identification.Current_Task)
    then
      raise Program_Error with
        "Guiyom.Widget.Window: public focus entry requires no pre-held " &
        "Window LCBS";
    end if;
    self.acquire (lock_token);
    locked := True;
    root_request_widget_focus
      (self, target, transition,
       (if show_indicator then Guiyom.Widget.Show_Indicator
        else Guiyom.Widget.Hide_Indicator));
    locked := False;
    Guiyom.Widget.release (lock_token);
    Guiyom.Widget.complete_focus_transition (transition);
  exception
    when others =>
      if locked then
        locked := False;
        begin
          Guiyom.Widget.release (lock_token);
        exception
          when others =>
            null;
        end;
      end if;
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      raise;
  end request_widget_focus;

  overriding procedure root_request_widget_focus
    (self           : in out Object;
     target         : Guiyom.Widget.Widget_Access;
     transition     : in out Guiyom.Widget.Focus_Transition;
     indicator_policy : Guiyom.Widget.Focus_Indicator_Policy :=
       Guiyom.Widget.Show_Indicator;
     only_if_current : Boolean := False) is
  begin
    -- The composite caller owns this root boundary and completes the carrier
    -- only after releasing its final enclosing lease. Teardown closes fresh
    -- focus admission before callbacks while retaining Alive native semantics.
    if self.destroy_requested and then target /= null then
      return;
    end if;
    if only_if_current then
      if target = null or else not self.focus.current_is_within_locked
        (target, Guiyom.Widget.Widget_Access'(self'unchecked_access),
         exact_target_only => True)
      then
        return;
      end if;
      if not target.is_focused or else not target.enabled or else
         not target.is_focusable
      then
        return;
      end if;
    else
      mark_text_input_focus_dirty_locked (Ref'(self'Unchecked_Access));
    end if;
    self.focus.prepare
      (target, transition, indicator_policy => indicator_policy,
       expected_boundary =>
         Guiyom.Widget.Widget_Access'(self'unchecked_access));
    retain_focus_completion_root_locked (self, transition);
  end root_request_widget_focus;

  procedure prepare_focus_return_locked
    (self : in out Object; fallback : Guiyom.Widget.Widget_Access;
     transition : in out Guiyom.Widget.Focus_Transition)
  is
    admitted_fallback : Guiyom.Widget.Widget_Access := null;
    fallback_token : Guiyom.Widget.Lock_Token;
    fallback_locked : Boolean := False;
  begin
    if fallback /= null and then not self.destroy_requested then
      Guiyom.Widget.try_acquire_on_boundary
        (fallback.all, Guiyom.Widget.Widget_Access'(self'unchecked_access),
         fallback_token, fallback_locked);
      if fallback_locked then
        if fallback.lifecycle_state =
             Guiyom.Protocol.Widget_Lifecycle.Alive and then
           fallback.enabled and then fallback.is_focusable and then
           Guiyom.Widget.preflight_focus_change_locked (fallback.all, True)
        then
          admitted_fallback := fallback;
        end if;
        fallback_locked := False;
        Guiyom.Widget.release (fallback_token);
      end if;
    end if;
    -- Structural repair is not a fresh explicit focus request. Resolve the
    -- retained intent under this boundary, including while native-inactive.
    mark_text_input_focus_dirty_locked (Ref'(self'unchecked_access));
    self.focus.prepare
      (admitted_fallback, transition,
       indicator_policy => Guiyom.Widget.Preserve_Current_Indicator,
       expected_boundary =>
         Guiyom.Widget.Widget_Access'(self'unchecked_access),
       preserve_activity => True);
    retain_focus_completion_root_locked (self, transition);
  exception
    when others =>
      if fallback_locked then
        fallback_locked := False;
        begin
          Guiyom.Widget.release (fallback_token);
        exception
          when others =>
            null;
        end;
      end if;
      raise;
  end prepare_focus_return_locked;

  overriding procedure root_redirect_focus_if_within
    (self              : in out Object;
     subtree           : Guiyom.Widget.Widget_Access;
     fallback          : Guiyom.Widget.Widget_Access;
     transition        : in out Guiyom.Widget.Focus_Transition;
     exact_target_only : Boolean := False)
  is
  begin
    -- Context already owns its target, including during Closing. An Alive-only
    -- retain here would lose the retirement when destroy precedes detach.
    if not self.focus.current_is_within_locked
      (subtree, Guiyom.Widget.Widget_Access'(self'unchecked_access),
       exact_target_only)
    then
      return;
    end if;
    prepare_focus_return_locked(self, fallback, transition);
    if self.focus.current_is_within_locked
      (subtree, Guiyom.Widget.Widget_Access'(self'unchecked_access),
       exact_target_only)
    then
      raise Program_Error with
        "Guiyom.Widget.Window: focus fallback admission rejected";
    end if;
  end root_redirect_focus_if_within;

  -- Admit exact Label/Combo/Button/Check_Box/Radio_Button/Hyperlink and
  -- Image_Button, Switch, childless Progress_Bar, Scroll_Bar and Image controls,
  -- Row/Column groups and Form cells
  -- containing those controls or one Row/Column group. Exact Text_Field leaves
  -- participate in the same bounded topology with owned staged presentation.
  -- Exact Frame with zero/one exact Label is admitted under Window or its
  -- direct Row/Column, direct Form cell, or a Form-owned Row/Column.
  -- Every descendant, including hidden nodes, consumes the same global budget
  -- and exact-parent check.
  -- Any unsupported node chooses whole legacy; this is not recursive admission.
  -- Exact bounded first Window composition. Both Widgets and the borrowed
  -- Scroll axis are still revalidated by their retained candidates later.
  -- Caller holds this original Window LCBS without interruption, and tree
  -- ownership keeps each borrowed Widget alive. The publication mutex proves
  -- exact boundary identity/generation before any logical Widget state read.
  -- This does not consume admission budget or acquire a foreign boundary.
  function prepared_widget_on_root_locked
    (self : Object; widget : Guiyom.Widget.Widget_Access) return Boolean
  is
    type Root_Access is access constant Guiyom.Widget.Object'Class;
    root : constant Root_Access := self'Unchecked_Access;
    shared : Boolean;
  begin
    if widget = null then return False; end if;
    widget.boundary_publication_mutex.lock;
    -- Short-circuit identity first: only the already-held root supplies the
    -- mutable lifetime control below; no unproved target is dereferenced.
    shared := not widget.is_lock_boundary and then
      widget.cached_lock_target /= null and then
      Root_Access(widget.cached_lock_target) = root and then
      Guiyom.Boundary_Lifetime."="
        (widget.cached_lock_generation,
         Guiyom.Boundary_Lifetime.current_generation
           (widget.cached_lock_target.boundary_lifetime, self'Address));
    widget.boundary_publication_mutex.unlock;
    return shared and then
      widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
      not widget.reclaim_requested;
  end prepared_widget_on_root_locked;

  function paired_scroll_row_shape_locked
    (self : Object; box : not null Guiyom.Widget.Widget_Access;
     allow_hidden_row : Boolean := False) return Boolean
  is
  begin
    if not prepared_widget_on_root_locked(self, box) or else
      box.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag or else
      (not allow_hidden_row and then not box.is_visible) or else
      Natural(box.children.length) /= 2 or else
      not prepared_widget_on_root_locked(self, box.children(1)) or else
      not prepared_widget_on_root_locked(self, box.children(2)) or else
      box.children(1).parent /= box or else
      box.children(2).parent /= box or else
      box.children(1).all'Tag /=
        Guiyom.Widget.Scroll_Viewport.Object'Tag or else
      box.children(2).all'Tag /= Guiyom.Widget.Scroll_Bar.Object'Tag or else
      not box.children(1).is_visible or else
      not box.children(2).is_visible
    then return False; end if;
    declare
      viewport : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
        Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(box.children(1));
      bar : constant Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access :=
        Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(box.children(2));
    begin
      return Scroll_Bar_Prepared.targets_context_locked
        (bar, viewport.get_vertical_scroll_context);
    end;
  end paired_scroll_row_shape_locked;

  -- Every direct root sibling must be an existing visible Scroll/Bar Row.
  -- The original Window owns all candidates and one bounded axis transaction;
  -- an arbitrary extra sibling or an eighth pair refuses the whole root.
  function sidebar_scroll_root_locked
    (self : Object; box : not null Guiyom.Widget.Widget_Access)
    return Boolean
  is
    count : constant Natural := Natural(self.children.length);
    found : Boolean := False;
  begin
    if count not in 1 .. Scroll_Prepared.MAX_GUARDED_VIEWPORTS then
      return False;
    end if;
    for child of self.children loop
      if not paired_scroll_row_shape_locked(self, child) then
        return False;
      end if;
      found := found or else child = box;
    end loop;
    return found;
  end sidebar_scroll_root_locked;

  -- Return the exact Scroll/Bar Row, never merely an equal-shaped nested
  -- tree. Its Bar must own a live lease on its sibling's vertical axis.
  -- The root still owns the one original Window LCBS and commit boundary.
  function sidebar_scroll_parent_locked
    (self : Object; root : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Widget.Widget_Access
  is
    shell : Guiyom.Widget.Widget_Access := null;
  begin
    if sidebar_scroll_root_locked(self, root) then
      return root;
    end if;
    if Natural(self.children.length) /= 1 or else
      self.children(1) /= root or else
      root.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
      not Box_Prepared.menu_sidebar_scroll_shape_locked
        (Guiyom.Widget.Layout.Box.Box_Access(root))
    then
      return null;
    end if;
    shell := root.children(2).children(1);
    declare
      viewport : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
        Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(shell.children(1));
      bar : constant Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access :=
        Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(shell.children(2));
    begin
      if Scroll_Bar_Prepared.targets_context_locked
        (bar, viewport.get_vertical_scroll_context)
      then
        return shell;
      end if;
    end;
    return null;
  end sidebar_scroll_parent_locked;

  -- The selected Progress/Scroll page is a sole Window-owned Column.
  -- Its exact child-eight Row supplies the only paired Scroll candidate;
  -- the standalone horizontal Bar remains an ordinary control.
  function progress_scroll_parent_locked
    (self : Object; root : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Widget.Widget_Access
  is
  begin
    if Natural(self.children.length) /= 1 or else
      self.children(1) /= root or else
      root.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
      not Box_Prepared.progress_scroll_page_shape_locked
        (Guiyom.Widget.Layout.Box.Box_Access(root)) or else
      not paired_scroll_row_shape_locked(self, root.children(8))
    then
      return null;
    end if;
    return root.children(8);
  end progress_scroll_parent_locked;

  -- Discovery borrows identities only. The original Window owns capture,
  -- preflight and publication; each candidate retains its own resources.
  function prepared_scroll_parent_locked
    (self : Object; root : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Widget.Widget_Access
  is
    sidebar : constant Guiyom.Widget.Widget_Access :=
      sidebar_scroll_parent_locked(self, root);
  begin
    if sidebar /= null then return sidebar; end if;
    return progress_scroll_parent_locked(self, root);
  end prepared_scroll_parent_locked;

  -- Phase-local borrowed discovery, never a candidate/resource owner.
  -- Complete current-tree authority and the uninterrupted original root LCBS
  -- must precede every use. Entries do not escape this locked phase.
  type Page_Scroll_Status is
    (No_Page_Scroll_Shell, Invalid_Page_Scroll_Shell, Valid_Page_Scroll_Shell);
  type Page_Scroll_Route is (No_Stack_Route, Menu_Stack_Route, Shallow_Stack_Route);
  type Page_Scroll_Entry is record
    -- row is the actual View parent: paired Row or direct-page Stack.
    page, row, viewport : Guiyom.Widget.Widget_Access := null;
    kind : Scroll_Owner_Kind := Paired_Row_View;
    parent_position : Positive := 1;
  end record;
  type Page_Scroll_Entries is array
    (Positive range 1 .. MAX_SCROLL_OWNERS) of Page_Scroll_Entry;
  type Page_Scroll_Plan is record
    status : Page_Scroll_Status := No_Page_Scroll_Shell;
    route : Page_Scroll_Route := No_Stack_Route;
    owner_base : Natural range 0 .. 1 := 0;
    sidebar : Guiyom.Widget.Widget_Access := null;
    count : Natural range 0 .. MAX_SCROLL_OWNERS := 0;
    entries : Page_Scroll_Entries;
  end record;

  procedure collect_stack_page_scrolls_locked
    (self : Object; plan : out Page_Scroll_Plan)
  is
    root, stack : Guiyom.Widget.Widget_Access;
    axis_count : Natural := 0;
    procedure append_page
      (page, parent, viewport : not null Guiyom.Widget.Widget_Access;
       kind : Scroll_Owner_Kind; parent_position : Positive;
       accepted : out Boolean) is
      required_axes : constant Positive :=
        (if kind = Framed_Stack_List then 1 else 2);
    begin
      accepted := False;
      if required_axes > Scroll_Prepared.MAX_GUARDED_AXES - axis_count or else
        plan.count = MAX_SCROLL_OWNERS - plan.owner_base or else
        (plan.sidebar /= null and then viewport = plan.sidebar.children(1))
      then return; end if;
      for index in 1 .. plan.count loop
        if plan.entries(index).viewport = viewport then return; end if;
      end loop;
      axis_count := axis_count + required_axes;
      plan.count := plan.count + 1;
      plan.entries(plan.count) :=
        (page => page, row => parent, viewport => viewport,
         kind => kind, parent_position => parent_position);
      accepted := True;
    end append_page;
  begin
    plan := (others => <>);
    if Natural(self.children.length) /= 1 then return; end if;
    root := self.children(1);
    if root.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag then return; end if;
    if Box_Prepared.menu_sidebar_scroll_shape_locked
      (Guiyom.Widget.Layout.Box.Box_Access(root))
    then
      plan.route := Menu_Stack_Route;
      plan.status := Invalid_Page_Scroll_Shell;
      plan.sidebar := sidebar_scroll_parent_locked(self, root);
      if plan.sidebar = null then return; end if;
      plan.owner_base := 1;
      axis_count := 2;
      stack := root.children(2).children(2);
    elsif Box_Prepared.direct_stack_scroll_shape_locked
      (Guiyom.Widget.Layout.Box.Box_Access(root))
    then
      plan.route := Shallow_Stack_Route;
      plan.status := Invalid_Page_Scroll_Shell;
      stack := root.children(1);
    else
      -- Legal ordinary Menu/content roots are not malformed Scroll shells.
      return;
    end if;
    if not Guiyom.Widget.Layout.Stack.Prepared.topology_supported_locked
      (Guiyom.Widget.Layout.Stack.Stack_Access(stack), allow_page_scroll => True)
    then return; end if;
    for position in 1 .. Natural(stack.children.length) loop
      declare
        page : constant Guiyom.Widget.Widget_Access := stack.children(position);
        accepted : Boolean;
      begin
        if page.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag or else
          page.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag
        then
          if page.parent /= stack then return; end if;
          declare
            paired : constant Boolean :=
              page.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag;
            viewport : Guiyom.Widget.Widget_Access := page;
          begin
            if paired then
              -- Only the page Row may be hidden. Its two local children
              -- retain the exact visible View/Bar and live axis binding.
              if not paired_scroll_row_shape_locked
                (self, page, allow_hidden_row => True)
              then return; end if;
              viewport := page.children(1);
            end if;
            if not View_Prepared.policy_supported_locked
              (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport),
               allow_generic_content => True) or else
              viewport.children(1) = null or else
              not viewport.children(1).is_visible or else
              viewport.children(1).all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
              viewport.children(1).children.is_empty or else
              not View_Prepared.generic_content_topology_supported_locked
                (viewport.children(1), root.cached_lock_target)
            then return; end if;
            append_page
              (page, (if paired then page else stack), viewport,
               (if paired then Paired_Stack_View else Direct_Stack_View),
               (if paired then 1 else position), accepted);
            if not accepted then return; end if;
          end;
        elsif page.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag then
          declare
            row : constant Guiyom.Widget.Widget_Access :=
              Box_Prepared.page_scroll_row_locked
                (Guiyom.Widget.Layout.Box.Box_Access(page));
          begin
            if row /= null then
              -- Known paired page bridges still belong only to the Menu shell.
              if plan.route /= Menu_Stack_Route or else
                not paired_scroll_row_shape_locked(self, row) or else
                row.parent /= page or else row = plan.sidebar
              then return; end if;
              append_page(page, row, row.children(1), Paired_Row_View, 1, accepted);
              if not accepted then return; end if;
            end if;
            for frame of page.children loop
              if frame.all'Tag = Guiyom.Widget.Frame.Object'Tag and then
                frame.children.length = 1 and then
                frame.children(1).all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
                Box_Prepared.list_frame_row_shape_locked
                  (Guiyom.Widget.Layout.Box.Box_Access(frame.children(1)))
              then
                declare
                  list_row : constant Guiyom.Widget.Widget_Access := frame.children(1);
                  list : constant Guiyom.Widget.List_View.List_View_Access :=
                    Guiyom.Widget.List_View.List_View_Access(list_row.children(1));
                begin
                  if frame.parent /= page or else list_row.parent /= frame or else
                    list_row.children(1).parent /= list_row or else
                    list_row.children(2).parent /= list_row or else
                    not Scroll_Bar_Prepared.targets_context_locked
                      (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(list_row.children(2)),
                       list.get_vertical_scroll_context)
                  then return; end if;
                  append_page(page, list_row, list_row.children(1),
                    Framed_Stack_List, 1, accepted);
                  if not accepted then return; end if;
                end;
              end if;
            end loop;
          end;
        end if;
      end;
    end loop;
    if plan.route = Shallow_Stack_Route and then plan.count = 0 then
      plan := (others => <>); -- unchanged ordinary Box/Stack path
    else
      plan.status := Valid_Page_Scroll_Shell;
    end if;
  end collect_stack_page_scrolls_locked;

  function contains_page_scroll_row
    (plan : Page_Scroll_Plan;
     row : not null Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return plan.status = Valid_Page_Scroll_Shell and then
      (for some index in 1 .. plan.count =>
        plan.entries(index).kind in Paired_Row_View | Paired_Stack_View and then
        plan.entries(index).row = row);
  end contains_page_scroll_row;

  type Prepared_Tree_Members is array (1 .. MAX_PREPARED_NODES)
    of Guiyom.Widget.Widget_Access;
  function prepared_tree_authority_current_locked
    (self : Object; descendant_count : out Natural;
     members : access Prepared_Tree_Members := null) return Boolean is
      type Parent_Access is access constant Guiyom.Widget.Object'Class;
      type Pending_Node is record
        widget : Guiyom.Widget.Widget_Access;
        parent : Parent_Access;
      end record;
      type Pending_Nodes is array (1 .. MAX_PREPARED_NODES) of Pending_Node;
      pending : Pending_Nodes;
      count : Natural range 0 .. MAX_PREPARED_NODES := 0;

      -- Parent is either the already-held root or a node proved below. Do
      -- not inspect a foreign node's children, even to discover its arity.
      function enqueue_children (parent : not null Parent_Access)
        return Boolean is
      begin
        if parent.children.length >
          Ada.Containers.Count_Type(MAX_PREPARED_NODES - count)
        then
          return False;
        end if;
        -- The capacity proof bounds this conversion; the original LCBS
        -- prevents vector mutation. Element copies only a borrowed pointer,
        -- without introducing a controlled iterator for every visited node.
        for index in 1 .. Natural(parent.children.length) loop
          count := count + 1;
          pending(count) :=
            (widget => parent.children.Element(index), parent => parent);
        end loop;
        return True;
      end enqueue_children;
    begin
      descendant_count := 0;
      if self.destroy_requested or else self.reclaim_requested or else
        self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
      then return False; end if;
      -- Root is excluded from the descendant budget, as before. The direct
      -- root-child capacity is independently checked by the caller below.
      if not enqueue_children(self'Unchecked_Access) then return False; end if;
      for position in pending'Range loop
        exit when position > count;
        declare
          node : Pending_Node renames pending(position);
        begin
          if not prepared_widget_on_root_locked(self, node.widget) or else
            Parent_Access(node.widget.parent) /= node.parent or else
            node.widget.text_layout_factory /= self.text_layout_factory or else
            node.widget.layout_input_revision = Interfaces.Unsigned_64'Last
          then
            return False;
          end if;
          if not enqueue_children(Parent_Access(node.widget)) then
            return False;
          end if;
          if members /= null then members(position) := node.widget; end if;
        end;
      end loop;
      descendant_count := count;
      return True;
  end prepared_tree_authority_current_locked;

  function observe_list_axis_locked
    (widget : not null Guiyom.Widget.Widget_Access)
    return Scroll_Prepared.Observation
  is
    list : constant Guiyom.Widget.List_View.List_View_Access :=
      Guiyom.Widget.List_View.List_View_Access(widget);
    axes : constant Scroll_Prepared.Contexts :=
      [1 => list.get_vertical_scroll_context];
    guard : Scroll_Prepared.Multi_Guard;
    result : Scroll_Prepared.Observation;
  begin
    -- Caller proved original-root authority first. Release the real axis
    -- before any List/Label private capture can acquire a Widget lease.
    Scroll_Prepared.acquire_axes(axes, guard);
    result := Scroll_Prepared.observe_axis(guard, 1);
    Scroll_Prepared.release_axes(guard);
    return result;
  end observe_list_axis_locked;

  function label_root_eligible_locked (self : in out Object) return Boolean is
    root : constant Guiyom.Widget.Widget_Access := self'unchecked_access;
    page_scrolls : Page_Scroll_Plan;
    descendant_count : Natural;
    -- Prove the complete current tree before any logical shape/discovery
    -- helper can inspect a later sibling or descendant. The original Window
    -- LCBS remains held throughout both passes. This queue borrows only from
    -- proved parents' owning child vectors; it retains no independent owner.


    -- Only after the complete authority pass, under the same uninterrupted
    -- root LCBS: all actual arguments below come from current child vectors.
    -- Logical shape validation retains its parent/membership checks, but
    -- must neither recount descendants nor restart the admission budget.
    function admitted_parent_matches
      (child : not null Guiyom.Widget.Widget_Access;
       parent : not null Guiyom.Widget.Widget_Access) return Boolean
    is
    begin
      return child.parent = parent;
    end admitted_parent_matches;
    function control_supported
      (child : not null Guiyom.Widget.Widget_Access) return Boolean
    is
    begin
      if child.all'tag = Guiyom.Widget.Label.Object'tag then
        return child.children.is_empty;
      elsif child.all'tag = Guiyom.Widget.Combo_Box.Object'tag then
        -- The complete pass proved the owned Label's authority and counted
        -- it even when hidden; retain the exact composition checks here.
        if Natural(child.children.length) /= 1 then return False; end if;
        if not admitted_parent_matches (child.children(1), child) then
          return False;
        end if;
        return Combo_Prepared.topology_supported_locked
          (Guiyom.Widget.Combo_Box.Combo_Box_Access(child));
      elsif child.all'tag = Guiyom.Widget.Button.Object'tag then
        -- The complete pass proved the owned Label's authority and counted
        -- it even when hidden; retain the exact composition checks here.
        if Natural(child.children.length) /= 1 then return False; end if;
        if not admitted_parent_matches (child.children(1), child) then
          return False;
        end if;
        return Button_Prepared.topology_supported_locked
          (Guiyom.Widget.Button.Button_Access(child));
      elsif child.all'tag = Guiyom.Widget.Switch.Object'tag then
        -- The complete pass proved the owned Label's authority and counted
        -- it even when hidden; retain the exact composition checks here.
        if Natural(child.children.length) /= 1 then return False; end if;
        if not admitted_parent_matches (child.children(1), child) then
          return False;
        end if;
        return Switch_Prepared.topology_supported_locked
          (Guiyom.Widget.Switch.Switch_Access(child));
      elsif child.all'tag = Guiyom.Widget.Progress_Bar.Object'tag then
        return Progress_Bar_Prepared.topology_supported_locked
          (Guiyom.Widget.Progress_Bar.Progress_Bar_Access(child));
      elsif child.all'tag = Guiyom.Widget.Scroll_Bar.Object'tag then
        return Scroll_Bar_Prepared.topology_supported_locked
          (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(child));
      elsif child.all'tag = Guiyom.Widget.Image.Object'tag then
        return Image_Prepared.topology_supported_locked
          (Guiyom.Widget.Image.Image_Access(child));
      elsif child.all'tag = Guiyom.Widget.Image_Button.Object'tag then
        -- The complete pass proved the owned Image's authority and counted
        -- it even when hidden; retain the exact composition checks here.
        if Natural(child.children.length) /= 1 then return False; end if;
        if not admitted_parent_matches (child.children(1), child) then
          return False;
        end if;
        return Image_Button_Prepared.topology_supported_locked
          (Guiyom.Widget.Image_Button.Image_Button_Access(child));
      elsif child.all'tag = Guiyom.Widget.Hyperlink.Object'tag then
        -- The complete pass proved the owned Label's authority and counted
        -- it even when hidden; retain the exact composition checks here.
        if Natural(child.children.length) /= 1 then return False; end if;
        if not admitted_parent_matches (child.children(1), child) then
          return False;
        end if;
        return Hyperlink_Prepared.topology_supported_locked
          (Guiyom.Widget.Hyperlink.Hyperlink_Access(child));
      elsif child.all'tag = Guiyom.Widget.Check_Box.Object'tag then
        -- The complete pass proved the owned Label's authority and counted
        -- it even when hidden; retain the exact composition checks here.
        if Natural(child.children.length) /= 1 then return False; end if;
        if not admitted_parent_matches (child.children(1), child) then
          return False;
        end if;
        return Check_Box_Prepared.topology_supported_locked
          (Guiyom.Widget.Check_Box.Check_Box_Access(child));
      elsif child.all'tag = Guiyom.Widget.Radio_Button.Object'tag then
        -- The complete pass proved the owned Label's authority and counted
        -- it even when hidden; retain the exact composition checks here.
        if Natural(child.children.length) /= 1 then return False; end if;
        if not admitted_parent_matches (child.children(1), child) then
          return False;
        end if;
        return Radio_Button_Prepared.topology_supported_locked
          (Guiyom.Widget.Radio_Button.Radio_Button_Access(child));
      elsif child.all'tag = Guiyom.Widget.Text_Field.Object'tag then
        return Field_Prepared.supported_locked
          (Guiyom.Widget.Text_Field.Text_Field_Access(child));
      end if;
      return False;
    end control_supported;
    -- A bounded subtree admission plan, not a second candidate owner.
    -- The authority pass has already proved every descendant (including
    -- hidden ones) against the original boundary/factory and one node budget.
    -- Actual Prepared candidates still own their own retained lifetimes.
    function admit_form_children
      (form : not null Guiyom.Widget.Widget_Access;
       allow_box_cells : Boolean := True) return Boolean;
    -- Complete original-root metadata precedes this exact Box-owned leaf
    -- proof. This is not part of the generic direct-Window control grammar.
    function admit_drag_surface_child
      (leaf, box : not null Guiyom.Widget.Widget_Access) return Boolean is
    begin
      if (box.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag and then
          box.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag) or else
        not admitted_parent_matches(leaf, box) or else
        leaf.all'Tag /= Guiyom.Widget.Drag_Surface.Object'Tag or else
        not Guiyom.Widget.Drag_Surface.Prepared.topology_supported_locked
          (Guiyom.Widget.Drag_Surface.Drag_Surface_Access(leaf))
      then return False; end if;
      for child of leaf.children loop
        if not admitted_parent_matches(child, leaf) then return False; end if;
      end loop;
      return True;
    end admit_drag_surface_child;

    function admit_stack_children
      (stack : not null Guiyom.Widget.Widget_Access) return Boolean;
    function admit_split_children
      (split : not null Guiyom.Widget.Widget_Access;
       allow_inactive_root : Boolean := False) return Boolean;
    function admit_menu_bar_children
      (bar : not null Guiyom.Widget.Widget_Access) return Boolean;
    function admit_scroll_children
      (viewport : not null Guiyom.Widget.Widget_Access) return Boolean;

    function admit_box_children
      (box : not null Guiyom.Widget.Widget_Access;
       allow_nested_box, allow_direct_grid, allow_frame_box,
       allow_external_form, allow_direct_stack,
       allow_direct_split : Boolean;
       allow_external_menu : Boolean := False;
       allow_external_scroll : Boolean := False;
       allow_text_editor : Boolean := False) return Boolean;

    function admit_frame_children
      (frame : not null Guiyom.Widget.Widget_Access;
       allow_box_child : Boolean := False;
       allow_inactive_frame : Boolean := False;
       allow_editor_content : Boolean := False) return Boolean
    is
    begin
      if Natural(frame.children.length) > 1 then return False; end if;
      for child of frame.children loop
        if not admitted_parent_matches (child, frame) then return False; end if;
        if child.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag or else
          child.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag
        then
          if not allow_box_child or else
            (not allow_inactive_frame and then not frame.is_visible) or else
            not child.is_visible or else
            not admit_box_children
              (child, False, False, False, False, False, False,
               allow_text_editor => allow_editor_content and then
                 Box_Prepared.text_editor_content_shape_locked
                   (Guiyom.Widget.Layout.Box.Box_Access(child)))
          then
            return False;
          end if;
        end if;
      end loop;
      return Frame_Prepared.topology_supported_locked
        (Guiyom.Widget.Frame.Frame_Access(frame), allow_box_child);
    end admit_frame_children;

    -- At most one nested Box level belongs to its immediate Box.Prepared
    -- owner. A nested Form or third Box level remains whole-root Legacy.
    function admit_grid_children
      (grid : not null Guiyom.Widget.Widget_Access) return Boolean;

    function admit_box_children
      (box : not null Guiyom.Widget.Widget_Access;
       allow_nested_box, allow_direct_grid, allow_frame_box,
       allow_external_form, allow_direct_stack,
       allow_direct_split : Boolean;
       allow_external_menu : Boolean := False;
       allow_external_scroll : Boolean := False;
       allow_text_editor : Boolean := False) return Boolean
    is
      form_count : Natural := 0;
      position : Natural := 0;
    begin
      if not Box_Prepared.child_count_supported_locked
        (Guiyom.Widget.Layout.Box.Box_Access(box))
      then return False; end if;
      for leaf of box.children loop
        position := position + 1;
        if not admitted_parent_matches (leaf, box) then return False; end if;
        if leaf.all'Tag = Guiyom.Widget.Text_Editor.Object'Tag then
          -- The complete root proof precedes this scalar-only leaf grant.
          -- Only a Stack-page Frame's exact owned Editor Column supplies it;
          -- the global direct-root control grammar remains unchanged.
          if not allow_text_editor or else
            not Guiyom.Widget.Text_Editor.Prepared.topology_supported_locked
              (Guiyom.Widget.Text_Editor.Text_Editor_Access(leaf))
          then return False; end if;
        elsif leaf.all'Tag = Guiyom.Widget.Split_Pane.Object'Tag then
          if not allow_direct_split or else not box.is_visible or else
            not leaf.is_visible or else not admit_split_children (leaf)
          then
            return False;
          end if;
        elsif leaf.all'Tag = Guiyom.Widget.Layout.Stack.Object'Tag then
          if not allow_direct_stack or else not box.is_visible or else
            not leaf.is_visible or else not admit_stack_children (leaf)
          then
            return False;
          end if;
        elsif leaf.all'Tag = Guiyom.Widget.Layout.Form.Object'Tag then
          form_count := form_count + 1;
          if not allow_external_form or else form_count /= 1 or else
            not box.is_visible or else not leaf.is_visible or else
            not admit_form_children (leaf, allow_box_cells => False)
          then
            return False;
          end if;
        elsif leaf.all'tag =
          Guiyom.Widget.Scroll_Viewport.Object'tag
        then
          if not allow_external_scroll or else position /= 1 or else
            (prepared_scroll_parent_locked(self, box) /= box and then
             prepared_scroll_parent_locked(self, self.children(1)) /= box and then
             not contains_page_scroll_row(page_scrolls, box))
            or else
            not admit_scroll_children (leaf)
          then return False; end if;
        elsif leaf.all'tag = Guiyom.Widget.Menu_Bar.Object'tag then
          if not allow_external_menu or else
            box.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
            Natural(self.children.length) /= 1 or else
            Natural(box.children.length) not in 1 .. 2 or else
            position /= 1 or else not box.is_visible or else
            not leaf.is_visible or else not admit_menu_bar_children(leaf)
          then return False; end if;
        elsif leaf.all'tag = Guiyom.Widget.Frame.Object'tag then
          if not admit_frame_children (leaf, allow_frame_box) then
            return False;
          end if;
        elsif (leaf.all'tag = Guiyom.Widget.Layout.Row.Object'tag or else
               leaf.all'tag = Guiyom.Widget.Layout.Column.Object'tag)
          and then allow_nested_box
        then
          declare
            main_area : constant Boolean :=
              allow_external_menu and then position = 2 and then
              Box_Prepared.menu_main_area_shape_locked
                (Guiyom.Widget.Layout.Box.Box_Access(box));
          begin
            if not admit_box_children
              (leaf, main_area, False, False, False, main_area, False,
               allow_external_scroll =>
                 prepared_scroll_parent_locked
                   (self, self.children(1)) = leaf)
            then
              return False;
            end if;
          end;
        elsif leaf.all'tag = Guiyom.Widget.Layout.Grid.Object'tag then
          -- Only an immediately Window-owned Box can exclusively own this
          -- exact bounded Grid stage. No nested/Form-owned Grid yet.
          if not allow_direct_grid or else not box.is_visible or else
            not leaf.is_visible or else not admit_grid_children (leaf)
          then
            return False;
          end if;
        elsif leaf.all'Tag = Guiyom.Widget.Drag_Surface.Object'Tag then
          if not admit_drag_surface_child(leaf, box) then return False; end if;
        elsif not control_supported (leaf) then
          return False;
        end if;
      end loop;
      return True;
    end admit_box_children;

    -- Direct Window, exact Scroll/Column and immediately Window-owned Box
    -- Grids share six-cell validation, with no descendant counted twice.
    function admit_grid_children
      (grid : not null Guiyom.Widget.Widget_Access) return Boolean
    is
    begin
      if Natural(grid.children.length) /= Grid_Prepared.MAX_DIRECT_CELLS
      then return False; end if;
      for button of grid.children loop
        if not admitted_parent_matches (button, grid) or else
          button.all'tag /= Guiyom.Widget.Button.Object'tag or else
          Natural(button.children.length) /= 1
        then return False; end if;
        if not admitted_parent_matches (button.children(1), button) or else
          button.children(1).all'tag /= Guiyom.Widget.Label.Object'tag or else
          not button.children(1).children.is_empty
        then return False; end if;
      end loop;
      return Grid_Prepared.topology_supported_locked
        (Guiyom.Widget.Layout.Grid.Grid_Access(grid));
    end admit_grid_children;

    -- Hidden Stack pages count toward the same Window-wide limit. Bounded
    -- Columns use Stack/Box intrinsic capability, including skipped slots.
    -- Known Scroll Rows and every content owner share Window authority.
    function admit_stack_children
      (stack : not null Guiyom.Widget.Widget_Access) return Boolean
    is
    begin
      if not Guiyom.Widget.Layout.Stack.Prepared.topology_supported_locked
        (Guiyom.Widget.Layout.Stack.Stack_Access(stack),
         allow_page_scroll => page_scrolls.count /= 0)
      then
        return False;
      end if;
      for child of stack.children loop
        if not admitted_parent_matches (child, stack) then return False; end if;
        if child.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag then
          if not Box_Prepared.child_count_supported_locked
            (Guiyom.Widget.Layout.Box.Box_Access(child))
          then return False; end if;
          for leaf of child.children loop
            if not admitted_parent_matches (leaf, child) then return False; end if;
            if leaf.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag or else
              leaf.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag
            then
              if not Box_Prepared.child_count_supported_locked
                (Guiyom.Widget.Layout.Box.Box_Access(leaf))
              then return False; end if;
              if contains_page_scroll_row(page_scrolls, leaf) then
                if not admitted_parent_matches(leaf.children(1), leaf) or else
                  not admitted_parent_matches(leaf.children(2), leaf) or else
                  not control_supported(leaf.children(2)) or else
                  not admit_scroll_children(leaf.children(1))
                then return False; end if;
              else
                for button of leaf.children loop
                  if not admitted_parent_matches (button, leaf) then
                    return False;
                  elsif button.all'Tag = Guiyom.Widget.Drag_Surface.Object'Tag then
                    if not admit_drag_surface_child(button, leaf) then return False; end if;
                  elsif button.all'Tag = Guiyom.Widget.Frame.Object'Tag then
                    -- Nested Box content cannot introduce another Box level.
                    if not admit_frame_children(button) then return False; end if;
                  elsif not control_supported(button) then
                    return False;
                  end if;
                end loop;
              end if;
            elsif leaf.all'Tag = Guiyom.Widget.Tab_View.Object'Tag then
              -- All actual pages, including hidden ones and owned Labels,
              -- were counted/proved by the complete original-root pass.
              if not Box_Prepared.tab_content_topology_supported_locked
                (leaf, root, complete_root_qualified => True)
              then return False; end if;
              for page of leaf.children loop
                if not admitted_parent_matches(page, leaf) or else
                  not admit_box_children(page, False, False, False, False, False, False)
                then return False; end if;
              end loop;
            elsif leaf.all'Tag = Guiyom.Widget.Expander.Object'Tag then
              -- The complete original-root census already proved and counted
              -- title, content and every inactive descendant. This is only a
              -- direct ordinary Stack Column-page grant, not a global leaf or
              -- permission for nested/derived/animating Expanders.
              if not Guiyom.Widget.Expander.Prepared.topology_supported_locked
                (Guiyom.Widget.Expander.Expander_Access(leaf)) or else
                not admitted_parent_matches(leaf.children(1), leaf) or else
                not admitted_parent_matches(leaf.children(2), leaf) or else
                not Box_Prepared.shallow_content_topology_supported_locked
                  (Guiyom.Widget.Layout.Box.Box_Access(leaf.children(2)), root)
              then return False; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Layout.Stack.Object'Tag then
              -- Inner Stack is Button-only even on a selected generic page.
              -- Do not recurse into outer Stack Column/View page admission.
              for button of leaf.children loop
                if not admitted_parent_matches(button, leaf) or else
                  button.all'Tag /= Guiyom.Widget.Button.Object'Tag or else
                  Natural(button.children.length) /= 1
                then return False; end if;
                if not admitted_parent_matches(button.children(1), button) or else
                  button.children(1).all'Tag /= Guiyom.Widget.Label.Object'Tag or else
                  not button.children(1).children.is_empty
                then return False; end if;
              end loop;
              if not Guiyom.Widget.Layout.Stack.Prepared.topology_supported_locked
                (Guiyom.Widget.Layout.Stack.Stack_Access(leaf), measurement_only => True)
              then return False; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Layout.Grid.Object'Tag then
              -- Root generic-page container only, including inactive slots.
              -- Complete original-root authority precedes private topology.
              if not admit_grid_children(leaf) then return False; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Split_Pane.Object'Tag then
              -- Root generic-page container, not a globally supported leaf.
              -- Inactive slots still require exact visible Button/Label topology.
              if not admit_split_children(leaf, allow_inactive_root => True) then
                return False;
              end if;
            elsif leaf.all'Tag = Guiyom.Widget.Layout.Flow.Object'Tag then
              -- Stack topology has already proved exact Flow -> shallow
              -- Columns under the complete authority pass. No depth reset.
              for column of leaf.children loop
                if not admitted_parent_matches(column, leaf) or else
                  not admit_box_children
                    (column, False, False, False, False, False, False)
                then return False; end if;
              end loop;
            elsif leaf.all'Tag = Guiyom.Widget.Frame.Object'Tag then
              -- Fresh Stack topology already proves the bounded intrinsic
              -- subtree. A locally inactive Frame is skipped, but its Box
              -- content must still be locally visible and structurally valid.
              if page_scrolls.status = Valid_Page_Scroll_Shell and then
                (for some index in 1 .. page_scrolls.count =>
                  page_scrolls.entries(index).kind = Framed_Stack_List and then
                  page_scrolls.entries(index).page = child and then
                  page_scrolls.entries(index).row.parent = leaf)
              then
                -- Discovery proved the exact Frame/Row/List/Bar composition;
                -- the metadata census counted every retained pooled row.
                null;
              elsif not admit_frame_children
                (leaf, allow_box_child => True, allow_inactive_frame => True,
                 allow_editor_content => True)
              then return False; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Drag_Surface.Object'Tag then
              if not admit_drag_surface_child(leaf, child) then return False; end if;
            elsif not control_supported(leaf) then
              return False;
            end if;
          end loop;
        elsif child.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag then
          -- Discovery already proved the generic View content under this
          -- same uninterrupted root authority. Check the exact shell
          -- here without applying the older navigation-only View grammar.
          if not (page_scrolls.status = Valid_Page_Scroll_Shell and then
            (for some index in 1 .. page_scrolls.count =>
              page_scrolls.entries(index).kind = Paired_Stack_View and then
              page_scrolls.entries(index).page = child and then
              page_scrolls.entries(index).row = child and then
              page_scrolls.entries(index).viewport = child.children(1))) or else
            not admitted_parent_matches(child.children(1), child) or else
            not admitted_parent_matches(child.children(2), child) or else
            not control_supported(child.children(2))
          then return False; end if;
        elsif child.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag then
          if not (page_scrolls.status = Valid_Page_Scroll_Shell and then
            (for some index in 1 .. page_scrolls.count =>
              page_scrolls.entries(index).kind = Direct_Stack_View and then
              page_scrolls.entries(index).row = stack and then
              page_scrolls.entries(index).viewport = child))
          then return False; end if;
        elsif not admitted_parent_matches(child.children(1), child) then
          return False;
        end if;
      end loop;
      return True;
    end admit_stack_children;

    -- Exact two visible Button panes, with each owned Label counted against
    -- the same hidden-inclusive whole-root descendant admission budget.
    function admit_split_children
      (split : not null Guiyom.Widget.Widget_Access;
       allow_inactive_root : Boolean := False) return Boolean
    is
    begin
      if not Guiyom.Widget.Split_Pane.Prepared.topology_supported_locked
        (Guiyom.Widget.Split_Pane.Split_Pane_Access(split),
         measurement_only => allow_inactive_root)
      then
        return False;
      end if;
      for button of split.children loop
        if not admitted_parent_matches (button, split) or else
          not admitted_parent_matches (button.children(1), button)
        then
          return False;
        end if;
      end loop;
      return True;
    end admit_split_children;

    -- Form cells compose already-supported leaves, Frames or one Box level.
    -- The same child-budget, parent and generation checks are used for every
    -- branch; Form-specific row roles remain Form.Prepared's authority.
    function admit_form_children
      (form : not null Guiyom.Widget.Widget_Access;
       allow_box_cells : Boolean := True) return Boolean
    is
    begin
      if not Form_Prepared.topology_supported_locked
        (Guiyom.Widget.Layout.Form.Form_Access(form))
      then return False; end if;
      for cell of form.children loop
        if not admitted_parent_matches (cell, form) then return False; end if;
        if cell.all'tag = Guiyom.Widget.Layout.Row.Object'tag or else
          cell.all'tag = Guiyom.Widget.Layout.Column.Object'tag
        then
          if not allow_box_cells or else
            not admit_box_children (cell, True, False, False, False, False, False)
          then
            return False;
          end if;
        elsif cell.all'tag = Guiyom.Widget.Frame.Object'tag then
          if not admit_frame_children (cell) then return False; end if;
        elsif not control_supported (cell) then
          return False;
        end if;
      end loop;
      return True;
    end admit_form_children;

    -- Menu_Bar is an owned eight-node composition, not a leaf. Its popup
    -- Window and menu Snapshot are deliberately not part of layout admission.
    function admit_menu_bar_children
      (bar : not null Guiyom.Widget.Widget_Access) return Boolean
    is
    begin
      if Natural(self.children.length) /= 1 or else
        not Menu_Prepared.topology_supported_locked
          (Guiyom.Widget.Menu_Bar.Menu_Bar_Access(bar))
      then
        return False;
      end if;
      declare
        row : constant Guiyom.Widget.Widget_Access := bar.children(1);
      begin
        if not admitted_parent_matches(row, bar) then return False; end if;
        for header of row.children loop
          if not admitted_parent_matches(header, row) or else
            not admitted_parent_matches(header.children(1), header)
          then
            return False;
          end if;
        end loop;
      end;
      return True;
    end admit_menu_bar_children;

    -- Scroll keeps its exact bounded shape until a complete candidate plan
    -- can own other nodes. Its Grid descendants use the same admission path
    -- as a Window-owned Grid; the title stays a distinct Label candidate.
    function admit_scroll_children
      (viewport : not null Guiyom.Widget.Widget_Access) return Boolean
    is
    begin
      if (Natural(self.children.length) /= 1 and then
          (viewport.parent = null or else
           not sidebar_scroll_root_locked(self, viewport.parent))) or else
        not viewport.is_visible or else
        not View_Prepared.policy_supported_locked
          (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport))
        or else Natural(viewport.children.length) /= 1
      then return False; end if;
      declare
        col : constant Guiyom.Widget.Widget_Access := viewport.children(1);
      begin
        if not admitted_parent_matches (col, viewport) or else not col.is_visible
        then return False; end if;
        if col.all'Tag = Guiyom.Widget.Label.Object'Tag then
          return col.children.is_empty and then control_supported(col);
        end if;
        if col.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag
        then return False; end if;
        if View_Prepared.flat_labels_shape_locked(col) then
          for label of col.children loop
            if not admitted_parent_matches(label, col) or else
              not control_supported(label)
            then return False; end if;
          end loop;
          return True;
        end if;
        if View_Prepared.layouts_shape_locked(col) then
          return admit_box_children
            (col, True, True, True, True, True, True);
        end if;
        if View_Prepared.navigation_shape_locked(col) then
          declare
            count : constant Natural := Natural(col.children.length);
            toggle : constant Guiyom.Widget.Widget_Access := col.children(count);
          begin
            for i in 1 .. count - 1 loop
              declare
                expander : constant Guiyom.Widget.Widget_Access :=
                  col.children(i);
                content : constant Guiyom.Widget.Widget_Access :=
                  expander.children(2);
              begin
                if not admitted_parent_matches(expander,col) or else
                  not admitted_parent_matches(expander.children(1),expander) or else
                  not admitted_parent_matches(content,expander)
                then return False; end if;
                for button of content.children loop
                  if not admitted_parent_matches(button,content) or else
                    not control_supported(button)
                  then return False; end if;
                end loop;
              end;
            end loop;
            return admitted_parent_matches(toggle,col) and then control_supported(toggle);
          end;
        end if;
        if Natural(col.children.length) not in 1 .. 2 then return False; end if;
        if Natural(col.children.length) = 2 then
          declare
            title : constant Guiyom.Widget.Widget_Access := col.children(1);
          begin
            if not admitted_parent_matches (title, col) or else
              title.all'tag /= Guiyom.Widget.Label.Object'tag or else
              not title.is_visible or else not title.children.is_empty
            then return False; end if;
          end;
        end if;
        declare
          grid : constant Guiyom.Widget.Widget_Access :=
            col.children(Natural(col.children.length));
        begin
          return admitted_parent_matches (grid, col) and then
            grid.is_visible and then
            grid.all'tag = Guiyom.Widget.Layout.Grid.Object'tag and then
            admit_grid_children (grid);
        end;
      end;
    end admit_scroll_children;
  begin
    if self.destroy_requested or else
      self.layout_input_revision = Interfaces.Unsigned_64'Last or else
      not self.overlays.is_empty or else self.text_layout_factory = null or else
      self.text_layout_factory /= self.prepared_runtime_factory
    then
      return False;
    end if;
    -- The direct-child witness has its own bounded capacity; never let
    -- whole-tree eligibility imply that an array index is in range.
    if self.children.length >
      Ada.Containers.Count_Type(MAX_PREPARED_ROOT_CHILDREN)
    then
      return False;
    end if;
    if not prepared_tree_authority_current_locked(self, descendant_count) then
      return False;
    end if;
    collect_stack_page_scrolls_locked(self, page_scrolls);
    if page_scrolls.status = Invalid_Page_Scroll_Shell then return False; end if;
    for child of self.children loop
      if not admitted_parent_matches (child, root) then return False; end if;
      if control_supported (child) then
        null;
      elsif child.all'tag = Guiyom.Widget.Frame.Object'tag then
        if not admit_frame_children (child) then return False; end if;
      elsif child.all'tag = Guiyom.Widget.Scroll_Viewport.Object'tag then
        if not admit_scroll_children (child) then return False; end if;
      elsif child.all'tag = Guiyom.Widget.Menu_Bar.Object'tag then
        if not admit_menu_bar_children (child) then return False; end if;
      elsif child.all'tag = Guiyom.Widget.Layout.Grid.Object'tag then
        if Natural(self.children.length) /= 1 or else
          not admit_grid_children (child)
        then return False; end if;
      elsif child.all'tag = Guiyom.Widget.Layout.Row.Object'tag or else
        child.all'tag = Guiyom.Widget.Layout.Column.Object'tag
      then
        if not admit_box_children
          (child, True, True, True, True, True, True, True,
           allow_external_scroll =>
             sidebar_scroll_parent_locked(self, child) = child)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Layout.Form.Object'tag then
        if not admit_form_children (child) then return False; end if;
      else
        return False;
      end if;
    end loop;
    return True;
  end label_root_eligible_locked;

  function prepared_root_children_current_locked
    (self : in out Object) return Boolean is
  begin
    if Natural(self.children.length) /= self.prepared_child_count then
      return False;
    end if;
    for i in 1 .. self.prepared_child_count loop
      if self.children(i).layout_input_revision /=
        self.prepared_child_revisions(i)
      then
        return False;
      end if;
    end loop;
    return True;
  end prepared_root_children_current_locked;

  -- One owner-local root provenance guard for both paint reuse and final
  -- publication. It must run with this Window's exact LCBS held; nested
  -- prepared candidates additionally validate their own retained witnesses.
  function captured_root_inputs_current_locked
    (self : in out Object) return Boolean is
  begin
    return self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
      self.layout_input_revision = self.prepared_root_revision and then
      self.theme_revision = self.prepared_theme_revision and then
      self.surface_configuration.revision =
        self.prepared_configuration_revision and then
      label_root_eligible_locked (self) and then
      prepared_root_children_current_locked (self);
  end captured_root_inputs_current_locked;

  function geometry_matches
    (actual, expected : Scroll_Prepared.Observation) return Boolean is
  begin
    return actual.revision /= Interfaces.Unsigned_64'Last and then
      expected.revision /= Interfaces.Unsigned_64'Last and then
      actual.value.viewport_extent = expected.value.viewport_extent and then
      actual.value.content_extent = expected.value.content_extent and then
      actual.value.line_step = expected.value.line_step;
  end geometry_matches;

  function prepared_root_current_locked
    (self : in out Object; geometry_only : Boolean := False) return Boolean is
    page_scrolls : Page_Scroll_Plan;
    published_revision : aliased constant Interfaces.Unsigned_64 :=
      self.prepared_root_revision;
    published_root_revision : access constant Interfaces.Unsigned_64 := null;
  begin
    if geometry_only then
      if not self.prepared_geometry_seed_valid or else
        self.geometry_revision = Interfaces.Unsigned_64'Last or else
        self.geometry_revision /= self.prepared_geometry_revision or else
        self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        self.theme_revision /= self.prepared_theme_revision or else
        self.surface_configuration.revision /= self.prepared_configuration_revision or else
        not label_root_eligible_locked(self) or else
        not prepared_root_children_current_locked(self)
      then return False; end if;
      -- Only this positive geometry proof may inspect receipts from the exact
      -- previous publication while the broad root revision has advanced.
      published_root_revision := published_revision'Access;
    elsif not captured_root_inputs_current_locked (self) then
      return False;
    end if;
    collect_stack_page_scrolls_locked(self, page_scrolls);
    if page_scrolls.status = Invalid_Page_Scroll_Shell then return False; end if;
    for child of self.children loop
      if child.all'tag = Guiyom.Widget.Label.Object'tag then
        if child.is_visible and then not Label_Prepared.cache_current_locked
          (Guiyom.Widget.Label.Label_Access(child))
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Text_Field.Object'tag then
        if not (if published_root_revision = null then
          Field_Prepared.cache_current_locked
            (Guiyom.Widget.Text_Field.Text_Field_Access(child))
        else
          Field_Prepared.geometry_cache_current_locked
            (Guiyom.Widget.Text_Field.Text_Field_Access(child),
             self'Unchecked_Access, published_root_revision))
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Combo_Box.Object'tag then
        if not Combo_Prepared.cache_current_locked
          (Guiyom.Widget.Combo_Box.Combo_Box_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Button.Object'tag then
        if not Button_Prepared.cache_current_locked
          (Guiyom.Widget.Button.Button_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Frame.Object'tag then
        if not Frame_Prepared.cache_current_locked
          (Guiyom.Widget.Frame.Frame_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Switch.Object'tag then
        if not Switch_Prepared.cache_current_locked
          (Guiyom.Widget.Switch.Switch_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Progress_Bar.Object'tag then
        if not Progress_Bar_Prepared.cache_current_locked
          (Guiyom.Widget.Progress_Bar.Progress_Bar_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Scroll_Bar.Object'tag then
        if not Scroll_Bar_Prepared.cache_current_locked
          (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Image.Object'tag then
        if not Image_Prepared.cache_current_locked
          (Guiyom.Widget.Image.Image_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Image_Button.Object'tag then
        if not Image_Button_Prepared.cache_current_locked
          (Guiyom.Widget.Image_Button.Image_Button_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Hyperlink.Object'tag then
        if not Hyperlink_Prepared.cache_current_locked
          (Guiyom.Widget.Hyperlink.Hyperlink_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Check_Box.Object'tag then
        if not Check_Box_Prepared.cache_current_locked
          (Guiyom.Widget.Check_Box.Check_Box_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Radio_Button.Object'tag then
        if not Radio_Button_Prepared.cache_current_locked
          (Guiyom.Widget.Radio_Button.Radio_Button_Access(child),
           self'unchecked_access, self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Scroll_Viewport.Object'tag then
        if not (if published_root_revision = null then
                    View_Prepared.cache_current_locked
          (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(child),
           self'unchecked_access)
                  else
                    View_Prepared.geometry_cache_current_locked
                      (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(child),
           self'unchecked_access,
                       published_root_revision => published_root_revision))
        then return False; end if;
      elsif child.all'tag = Guiyom.Widget.Menu_Bar.Object'tag then
        if not Menu_Prepared.cache_current_locked
          (Guiyom.Widget.Menu_Bar.Menu_Bar_Access(child),
           self'unchecked_access, self'unchecked_access)
        then return False; end if;
      elsif child.all'tag = Guiyom.Widget.Layout.Grid.Object'tag then
        if not Grid_Prepared.cache_current_locked
          (Guiyom.Widget.Layout.Grid.Grid_Access(child),
           self'unchecked_access)
        then
          return False;
        end if;
      elsif child.all'tag = Guiyom.Widget.Layout.Form.Object'tag then
        if not Form_Prepared.cache_current_locked
          (Guiyom.Widget.Layout.Form.Form_Access(child), self'unchecked_access)
        then
          return False;
        end if;
      else
        if prepared_scroll_parent_locked(self, child) /= null then
          -- One original root LCBS validates the actual Bar lease, the
          -- entire enclosing Box graph and the separate Scroll subtree.
          declare
            shell : constant Guiyom.Widget.Widget_Access :=
              prepared_scroll_parent_locked(self, child);
          begin
            if not Box_Prepared.cache_current_locked
                (Guiyom.Widget.Layout.Box.Box_Access(child),
                 expected_parent => self'unchecked_access,
                 boundary => self'unchecked_access,
                 allow_external_menu => shell /= child and then
                   sidebar_scroll_parent_locked(self, child) /= null,
                 allow_external_scroll => True,
                 allow_progress_scroll =>
                   progress_scroll_parent_locked(self, child) /= null,
                 published_root_revision => published_root_revision) or else
              not (if published_root_revision = null then
                    View_Prepared.cache_current_locked
                (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
                   (shell.children(1)),
                 self'unchecked_access, expected_parent => shell)
                  else
                    View_Prepared.geometry_cache_current_locked
                      (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
                   (shell.children(1)),
                 self'unchecked_access, expected_parent => shell,
                       published_root_revision => published_root_revision))
            then
              return False;
            end if;
          end;
        elsif page_scrolls.status = Valid_Page_Scroll_Shell and then
          page_scrolls.route = Shallow_Stack_Route
        then
          if not Box_Prepared.cache_current_locked
            (Guiyom.Widget.Layout.Box.Box_Access(child),
             expected_parent => self'unchecked_access,
             boundary => self'unchecked_access,
             allow_direct_stack => True, allow_external_scroll => True,
             published_root_revision => published_root_revision)
          then return False; end if;
        elsif not Box_Prepared.cache_current_locked
          (Guiyom.Widget.Layout.Box.Box_Access(child), self'unchecked_access,
             published_root_revision => published_root_revision)
        then
          return False;
        end if;
        for inner of child.children loop
          if inner.all'Tag = Guiyom.Widget.Menu_Bar.Object'Tag and then
            not Menu_Prepared.cache_current_locked
              (Guiyom.Widget.Menu_Bar.Menu_Bar_Access(inner), child,
               self'unchecked_access)
          then
            return False;
          end if;
          if inner.all'Tag = Guiyom.Widget.Layout.Form.Object'Tag and then
            not Form_Prepared.cache_current_locked
              (Guiyom.Widget.Layout.Form.Form_Access(inner), child,
               self'unchecked_access)
          then
            return False;
          end if;
        end loop;
      end if;
    end loop;
    if Natural(self.children.length) in
      2 .. Scroll_Prepared.MAX_GUARDED_VIEWPORTS and then
      sidebar_scroll_root_locked(self, self.children(1))
    then
      -- Sequential per-Viewport cache checks cannot authorize the whole root.
      -- Fence every cached value/revision pair in one ordered axis batch.
      declare
        subtype Pair_Index is Positive range 1 .. Natural(self.children.length);
        pairs : Scroll_Prepared.Context_Pairs(Pair_Index);
        expected : Scroll_Prepared.Pair_Observations(Pair_Index);
        guard : Scroll_Prepared.Multi_Guard;
        matched : Boolean;
      begin
        for i in Pair_Index loop
          declare
            view : constant
              Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
                Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
                  (self.children(i).children(1));
          begin
            pairs(i) :=
              (horizontal => view.get_horizontal_scroll_context,
               vertical => view.get_vertical_scroll_context);
            expected(i) := View_Prepared.cached_axes_locked(view);
          end;
        end loop;
        Scroll_Prepared.acquire_pairs(pairs, guard);
        if geometry_only then
          matched := True;
          for i in Pair_Index loop
            declare
              observed : constant Scroll_Prepared.Pair_Observation :=
                Scroll_Prepared.observe_pair(guard, i);
            begin
              matched := matched and then
                geometry_matches(observed.horizontal, expected(i).horizontal) and then
                geometry_matches(observed.vertical, expected(i).vertical);
            end;
          end loop;
        else
          matched := Scroll_Prepared.matches(guard, expected);
        end if;
        Scroll_Prepared.release_pairs(guard);
        return matched;
      end;
    elsif page_scrolls.status = Valid_Page_Scroll_Shell and then
      page_scrolls.count /= 0
    then
      declare
        axes : Scroll_Prepared.Contexts(1 .. Scroll_Prepared.MAX_GUARDED_AXES);
        expected : Scroll_Prepared.Observations(axes'Range);
        count : Natural;
        guard : Scroll_Prepared.Multi_Guard;
        matched : Boolean;
        procedure append_view
          (view : not null Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access)
        is
          pair : constant Scroll_Prepared.Pair_Observation :=
            View_Prepared.cached_axes_locked(view);
        begin
          axes(count + 1) := view.get_horizontal_scroll_context;
          axes(count + 2) := view.get_vertical_scroll_context;
          expected(count + 1) := pair.horizontal;
          expected(count + 2) := pair.vertical;
          count := count + 2;
        end append_view;
      begin
        count := 2 * page_scrolls.owner_base;
        for position in 1 .. page_scrolls.count loop
          declare
            required_axes : constant Positive :=
              (if page_scrolls.entries(position).kind = Framed_Stack_List then 1 else 2);
          begin
            if required_axes > Scroll_Prepared.MAX_GUARDED_AXES - count then
              return False;
            end if;
            count := count + required_axes;
          end;
        end loop;
        count := 0;
        if page_scrolls.owner_base = 1 then
          append_view(Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
            (page_scrolls.sidebar.children(1)));
        end if;
        for position in 1 .. page_scrolls.count loop
          declare
            descriptor : Page_Scroll_Entry renames page_scrolls.entries(position);
          begin
            if descriptor.kind = Framed_Stack_List then
              declare
                list : constant Guiyom.Widget.List_View.List_View_Access :=
                  Guiyom.Widget.List_View.List_View_Access(descriptor.viewport);
              begin
                if not List_Prepared.cache_current_locked
                  (list, descriptor.row, self'unchecked_access,
                   ancestor_visible => True,
                   measurement_only => not descriptor.page.is_visible or else
                     not descriptor.viewport.is_visible)
                then return False; end if;
                count := count + 1;
                axes(count) := list.get_vertical_scroll_context;
                expected(count) := List_Prepared.cached_axis_locked(list);
              end;
            else
              declare
                view : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
                  Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(descriptor.viewport);
              begin
                if (if descriptor.page.is_visible then
                      not (if published_root_revision = null then
                    View_Prepared.cache_current_locked
                        (view, self'unchecked_access, expected_parent => descriptor.row,
                         parent_position => descriptor.parent_position,
                         allow_generic_content =>
                           descriptor.kind in Direct_Stack_View | Paired_Stack_View)
                  else
                    View_Prepared.geometry_cache_current_locked
                      (view, self'unchecked_access, expected_parent => descriptor.row,
                         parent_position => descriptor.parent_position,
                         allow_generic_content =>
                           descriptor.kind in Direct_Stack_View | Paired_Stack_View,
                       published_root_revision => published_root_revision))
                    else
                      not (if published_root_revision = null then
                    View_Prepared.measurement_cache_current_locked
                        (view, self'unchecked_access, descriptor.row,
                         parent_position => descriptor.parent_position,
                         allow_generic_content =>
                           descriptor.kind in Direct_Stack_View | Paired_Stack_View)
                  else
                    View_Prepared.geometry_measurement_cache_current_locked
                      (view, self'unchecked_access, descriptor.row,
                         parent_position => descriptor.parent_position,
                         allow_generic_content =>
                           descriptor.kind in Direct_Stack_View | Paired_Stack_View,
                       published_root_revision => published_root_revision)))
                then return False; end if;
                append_view(view);
              end;
            end if;
          end;
        end loop;
        Scroll_Prepared.acquire_axes(axes(1 .. count), guard);
        if geometry_only then
          matched := True;
          for i in 1 .. count loop
            matched := matched and then geometry_matches
              (Scroll_Prepared.observe_axis(guard, i), expected(i));
          end loop;
        else
          matched := Scroll_Prepared.matches_axes(guard, expected(1 .. count));
        end if;
        Scroll_Prepared.release_axes(guard);
        return matched;
      end;
    end if;
    return True;
  end prepared_root_current_locked;

  procedure settle_prepared_labels
    (self : in out Object; preserve_bound_lists : Boolean := False) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      self.prepared_layout_quarantined := True;
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, error);
        failed := True;
      end if;
    end remember;
    procedure settle_labels (items : in out Prepared_Label_Vectors.Vector) is
      item : Label_Prepared.Candidate_Access;
    begin
      for i in items.first_index .. items.last_index loop
        item := items(i);
        if item /= null then
          begin
            Label_Prepared.settle (item.all);
            if Label_Prepared.is_settled (item.all) then
              Label_Prepared.dispose (item);
              items.replace_element (i, null);
            else
              raise Program_Error with "Window prepared Label did not settle";
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
      end loop;
    end settle_labels;
    item : Box_Prepared.Candidate_Access;
    form_item : Form_Prepared.Candidate_Access;
    grid_item : Grid_Prepared.Candidate_Access;
    scroll_item : View_Prepared.Candidate_Access;
    menu_item : Menu_Prepared.Candidate_Access;
    combo_item : Combo_Prepared.Candidate_Access;
    button_item : Button_Prepared.Candidate_Access;
    frame_item : Frame_Prepared.Candidate_Access;
    switch_item : Switch_Prepared.Candidate_Access;
    progress_bar_item : Progress_Bar_Prepared.Candidate_Access;
    scroll_bar_item : Scroll_Bar_Prepared.Candidate_Access;
    image_item : Image_Prepared.Candidate_Access;
    image_button_item : Image_Button_Prepared.Candidate_Access;
    hyperlink_item : Hyperlink_Prepared.Candidate_Access;
    check_box_item : Check_Box_Prepared.Candidate_Access;
    radio_button_item : Radio_Button_Prepared.Candidate_Access;
    field_item : Field_Prepared.Candidate_Access;
  begin
    -- The root plan owns no resources. Drop every borrowed candidate pointer
    -- *before* any exclusive owner can settle/dispose one. On ambiguous
    -- resource release the candidate slots, not dangling plan aliases, remain
    -- durable in this Window's terminal quarantine.
    self.prepared_containers.clear;
    -- Each independently owned slot is visited, including capture-only hidden
    -- Labels, hidden Fields and composite Box/Form slots. An ambiguous release
    -- remains durable.
    settle_labels (self.prepared_labels);
    settle_labels (self.prepared_hidden_labels);
    for i in self.prepared_fields.first_index .. self.prepared_fields.last_index loop
      field_item := self.prepared_fields(i);
      if field_item /= null then
        begin
          Field_Prepared.settle (field_item.all);
          if Field_Prepared.is_settled (field_item.all) then
            Field_Prepared.dispose (field_item);
            self.prepared_fields.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Text_Field did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_forms.first_index .. self.prepared_forms.last_index loop
      form_item := self.prepared_forms(i);
      if form_item /= null then
        begin
          Form_Prepared.settle (form_item.all);
          if Form_Prepared.is_settled (form_item.all) then
            Form_Prepared.dispose (form_item);
            self.prepared_forms.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Form did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    if (for some owned of self.prepared_forms => owned /= null) then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    end if;
    -- Menu's Label resources settle before its enclosing Box lifetime hold.
    -- Unknown consumption must retain both the Menu and parent Box authority.
    menu_item := self.prepared_menu_bar;
    if menu_item /= null then
      begin
        Menu_Prepared.settle(menu_item.all);
        if Menu_Prepared.is_settled(menu_item.all) then
          Menu_Prepared.dispose(menu_item);
          self.prepared_menu_bar := null;
        else
          raise Program_Error with "Window prepared Menu_Bar did not settle";
        end if;
      exception
        when error : others => remember(error);
      end;
    end if;
    if self.prepared_menu_bar /= null then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    end if;
    for i in self.prepared_boxes.first_index .. self.prepared_boxes.last_index loop
      item := self.prepared_boxes(i);
      if item /= null then
        begin
          Box_Prepared.settle (item.all);
          if Box_Prepared.is_settled (item.all) then
            Box_Prepared.dispose (item);
            self.prepared_boxes.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Box did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_combos.first_index ..
      self.prepared_combos.last_index
    loop
      combo_item := self.prepared_combos(i);
      if combo_item /= null then
        begin
          Combo_Prepared.settle (combo_item.all);
          if Combo_Prepared.is_settled (combo_item.all) then
            Combo_Prepared.dispose (combo_item);
            self.prepared_combos.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Combo did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_buttons.first_index ..
      self.prepared_buttons.last_index
    loop
      button_item := self.prepared_buttons(i);
      if button_item /= null then
        begin
          Button_Prepared.settle (button_item.all);
          if Button_Prepared.is_settled (button_item.all) then
            Button_Prepared.dispose (button_item);
            self.prepared_buttons.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Button did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_frames.first_index ..
      self.prepared_frames.last_index
    loop
      frame_item := self.prepared_frames(i);
      if frame_item /= null then
        begin
          Frame_Prepared.settle (frame_item.all);
          if Frame_Prepared.is_settled (frame_item.all) then
            Frame_Prepared.dispose (frame_item);
            self.prepared_frames.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Frame did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_switches.first_index ..
      self.prepared_switches.last_index
    loop
      switch_item := self.prepared_switches(i);
      if switch_item /= null then
        begin
          Switch_Prepared.settle (switch_item.all);
          if Switch_Prepared.is_settled (switch_item.all) then
            Switch_Prepared.dispose (switch_item);
            self.prepared_switches.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Switch did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_progress_bars.first_index ..
      self.prepared_progress_bars.last_index
    loop
      progress_bar_item := self.prepared_progress_bars(i);
      if progress_bar_item /= null then
        begin
          Progress_Bar_Prepared.settle (progress_bar_item.all);
          if Progress_Bar_Prepared.is_settled (progress_bar_item.all) then
            Progress_Bar_Prepared.dispose (progress_bar_item);
            self.prepared_progress_bars.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Progress_Bar did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_scroll_bars.first_index ..
      self.prepared_scroll_bars.last_index
    loop
      scroll_bar_item := self.prepared_scroll_bars(i);
      if scroll_bar_item /= null then
        begin
          Scroll_Bar_Prepared.settle (scroll_bar_item.all);
          if Scroll_Bar_Prepared.is_settled (scroll_bar_item.all) then
            Scroll_Bar_Prepared.dispose (scroll_bar_item);
            self.prepared_scroll_bars.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Scroll_Bar did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_images.first_index ..
      self.prepared_images.last_index
    loop
      image_item := self.prepared_images(i);
      if image_item /= null then
        begin
          Image_Prepared.settle (image_item.all);
          if Image_Prepared.is_settled (image_item.all) then
            Image_Prepared.dispose (image_item);
            self.prepared_images.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Image did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_image_buttons.first_index ..
      self.prepared_image_buttons.last_index
    loop
      image_button_item := self.prepared_image_buttons(i);
      if image_button_item /= null then
        begin
          Image_Button_Prepared.settle (image_button_item.all);
          if Image_Button_Prepared.is_settled (image_button_item.all) then
            Image_Button_Prepared.dispose (image_button_item);
            self.prepared_image_buttons.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Image_Button did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_hyperlinks.first_index ..
      self.prepared_hyperlinks.last_index
    loop
      hyperlink_item := self.prepared_hyperlinks(i);
      if hyperlink_item /= null then
        begin
          Hyperlink_Prepared.settle (hyperlink_item.all);
          if Hyperlink_Prepared.is_settled (hyperlink_item.all) then
            Hyperlink_Prepared.dispose (hyperlink_item);
            self.prepared_hyperlinks.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Hyperlink did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_check_boxes.first_index ..
      self.prepared_check_boxes.last_index
    loop
      check_box_item := self.prepared_check_boxes(i);
      if check_box_item /= null then
        begin
          Check_Box_Prepared.settle (check_box_item.all);
          if Check_Box_Prepared.is_settled (check_box_item.all) then
            Check_Box_Prepared.dispose (check_box_item);
            self.prepared_check_boxes.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Check_Box did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for i in self.prepared_radio_buttons.first_index ..
      self.prepared_radio_buttons.last_index
    loop
      radio_button_item := self.prepared_radio_buttons(i);
      if radio_button_item /= null then
        begin
          Radio_Button_Prepared.settle (radio_button_item.all);
          if Radio_Button_Prepared.is_settled (radio_button_item.all) then
            Radio_Button_Prepared.dispose (radio_button_item);
            self.prepared_radio_buttons.replace_element (i, null);
          else
            raise Program_Error with "Window prepared Radio_Button did not settle";
          end if;
        exception
          when error : others => remember (error);
        end;
      end if;
    end loop;
    for index in 1 .. self.prepared_scroll_count loop
      declare
        item : List_Prepared.Candidate_Access :=
          self.prepared_scrolls(index).list_candidate;
      begin
        if item /= null and then not
          (preserve_bound_lists and then List_Prepared.binding_complete(item.all))
        then
          begin
            List_Prepared.settle(item.all);
            if not List_Prepared.is_settled(item.all) then
              raise Program_Error with "Window prepared List did not settle";
            end if;
            List_Prepared.dispose(item);
            self.prepared_scrolls(index).list_candidate := null;
          exception when error : others => remember(error); end;
        end if;
      end;
      scroll_item := self.prepared_scrolls(index).candidate;
      if scroll_item /= null then
        begin
          View_Prepared.settle(scroll_item.all);
          if View_Prepared.is_settled(scroll_item.all) then
            View_Prepared.dispose(scroll_item);
            self.prepared_scrolls(index).candidate := null;
          else
            raise Program_Error with "Window prepared Scroll did not settle";
          end if;
        exception
          when error : others => remember(error);
        end;
      end if;
    end loop;
    grid_item := self.prepared_grid;
    if grid_item /= null then
      begin
        Grid_Prepared.settle(grid_item.all);
        if Grid_Prepared.is_settled(grid_item.all) then
          Grid_Prepared.dispose(grid_item);
          self.prepared_grid := null;
        else
          raise Program_Error with "Window prepared Grid did not settle";
        end if;
      exception
        when error : others => remember(error);
      end;
    end if;
    if failed then Ada.Exceptions.Reraise_Occurrence (first_error); end if;
    if not preserve_bound_lists then
      self.prepared_scrolls := [others => <>];
      self.prepared_scroll_count := 0;
    end if;
    self.prepared_fields.clear;
    self.prepared_combos.clear;
    self.prepared_buttons.clear;
    self.prepared_frames.clear;
    self.prepared_switches.clear;
    self.prepared_progress_bars.clear;
    self.prepared_scroll_bars.clear;
    self.prepared_images.clear;
    self.prepared_image_buttons.clear;
    self.prepared_hyperlinks.clear;
    self.prepared_check_boxes.clear;
    self.prepared_radio_buttons.clear;
    self.prepared_labels.clear;
    self.prepared_hidden_labels.clear;
    self.prepared_boxes.clear;
    self.prepared_forms.clear;
  end settle_prepared_labels;

  procedure prepare_initial_measurements
    (self : Ref;
     items : in out Initial_Measurement_Items;
     assemble : not null access function
       (values : Initial_Measurement_Items) return Guiyom.Size;
     size : out Guiyom.Size;
     menu_root : Guiyom.Widget.Widget_Access := null;
     expected_layout : Interfaces.Unsigned_64 := 0;
     expected_theme : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
     expected_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
     menu_column : Guiyom.Widget.Widget_Access := null;
     after_layout : Strict_Root_After_Layout_Callback := null;
     invalidate_layout : Strict_Root_Invalidate_Layout_Callback := null;
     compact : Boolean := False)
  is
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    uncertain : Boolean := False;
    settlement_attempted : Boolean := False;
    operation_owned : Boolean := False;
    revision : Interfaces.Unsigned_64;
    label_index, button_index, hyperlink_index : Natural := 0;
    current : Boolean := True;

    procedure unlock is
    begin
      locked := False;
      uncertain := True;
      Guiyom.Widget.release(token);
      uncertain := False;
    end unlock;
  begin
    if not self.initial_composition_active or else
       self.handle /= Guiyom.NULL_WINDOW_HANDLE or else
       self.prepared_runtime_factory = null or else
       (if menu_root = null then items'Length > 8 else
          items'Length > Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN +
            (if compact then 1 else 0)) or else self.prepared_layout_busy or else
       self.prepared_layout_quarantined or else
       not self.prepared_labels.is_empty or else
       not self.prepared_buttons.is_empty or else
       not self.prepared_hyperlinks.is_empty
    then
      raise Program_Error with "Initial measurement requires private construction";
    end if;
    self.acquire(token);
    locked := True;
    self.prepared_layout_busy := True;
    operation_owned := True;
    if menu_root /= null and then
      (self.children.length /= 1 or else self.children.first_element /= menu_root or else
       self.strict_panes or else self.is_visible or else
       self.layout_input_revision /= expected_layout or else
       self.theme_revision /= expected_theme or else self.get_scales /= expected_scales)
    then
      raise Program_Error with "Measured Menu requires one private root";
    end if;
    revision := self.layout_input_revision;
    if revision = Interfaces.Unsigned_64'Last then
      raise Program_Error with "Initial construction revision exhausted";
    end if;
    if menu_root = null then
      for i in items'Range loop
        for j in items'First .. i - 1 loop
          if items(i).widget = items(j).widget then
            raise Program_Error with "Duplicate initial measurement node";
          end if;
        end loop;
      end loop;
    else
      -- Distinct real child slots prove Label uniqueness in linear time.
      -- The Menu adapter already validates each row's exact built-in type.
      if menu_root.children.length /= (if compact then 2 else 1) or else menu_column = null then
        raise Program_Error with "Measured Menu requires its exact content column";
      end if;
      declare
        index : Natural := 0;
        column : constant Guiyom.Widget.Widget_Access := menu_column;
        cursor : Guiyom.Widget.Widget_Access := column;
      begin
        while cursor /= menu_root loop
          if cursor = null or else cursor.cached_lock_target /= Guiyom.Widget.Widget_Access(self) or else
             cursor.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
          then
            raise Program_Error with "Measured Menu content provenance mismatch";
          end if;
          cursor := cursor.parent;
        end loop;
        if column.children.length > Ada.Containers.Count_Type(Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN) then
          raise Program_Error with "Measured Menu row bound exceeded";
        end if;
        for row of column.children loop
          if row.children.length = 1 then
            index := index + 1;
            if index > items'Length or else items(items'First + index - 1).parent /= row or else
              items(items'First + index - 1).widget /= row.children.first_element
            then
              raise Program_Error with "Measured Menu label order mismatch";
            end if;
          elsif not row.children.is_empty then
            raise Program_Error with "Measured Menu row topology mismatch";
          end if;
        end loop;
        if compact then
          declare
            back : constant Guiyom.Widget.Widget_Access :=
              menu_root.children(menu_root.children.first_index + 1);
          begin
            if back = null or else back.all not in Guiyom.Widget.Menu_Item_View.Object'Class or else
               back.parent /= menu_root or else back.children.length /= 1
            then
              raise Program_Error with "Measured compact Menu requires exact Back chrome";
            end if;
            index := index + 1;
            if index > items'Length or else items(items'First + index - 1).parent /= back or else
               items(items'First + index - 1).widget /=
                 Guiyom.Widget.Menu_Item_View.Planning.owned_label_locked
                   (Guiyom.Widget.Menu_Item_View.Object(back.all))
            then
              raise Program_Error with "Measured compact Menu Back Label mismatch";
            end if;
          end;
        end if;
        if index /= items'Length then
          raise Program_Error with "Measured Menu label count mismatch";
        end if;
      end;
    end if;
    for item of items loop
      if item.widget = null or else item.widget.parent /= item.parent or else
         item.widget.cached_lock_target /= Guiyom.Widget.Widget_Access(self)
      then
        raise Program_Error with "Initial measurement ownership mismatch";
      end if;
      if menu_root /= null and then item.kind /= Initial_Label then
        raise Program_Error with "Measured Menu accepts Label leaves only";
      end if;
      case item.kind is
        when Initial_Label =>
          if item.widget.all'Tag /= Guiyom.Widget.Label.Object'Tag then
            raise Program_Error with "Initial measurement requires exact Label";
          end if;
          self.prepared_labels.append(Label_Prepared.Candidate_Access'(null));
          self.prepared_labels(self.prepared_labels.last_index) := Label_Prepared.create;
          Label_Prepared.capture_locked
            (self.prepared_labels.last_element.all,
             Guiyom.Widget.Label.Label_Access(item.widget), item.parent,
             Guiyom.Widget.Widget_Access(self), (others => 0), item.constraints);
        when Initial_Action =>
          self.prepared_buttons.append(Button_Prepared.Candidate_Access'(null));
          self.prepared_buttons(self.prepared_buttons.last_index) := Button_Prepared.create;
          Button_Prepared.capture_locked
            (self.prepared_buttons.last_element.all,
             Guiyom.Widget.Button.Button_Access(item.widget), item.parent,
             Guiyom.Widget.Widget_Access(self), (others => 0), item.constraints,
             ancestor_visible => True, measurement_only => True);
        when Initial_Website =>
          self.prepared_hyperlinks.append(Hyperlink_Prepared.Candidate_Access'(null));
          self.prepared_hyperlinks(self.prepared_hyperlinks.last_index) := Hyperlink_Prepared.create;
          Hyperlink_Prepared.capture_locked
            (self.prepared_hyperlinks.last_element.all,
             Guiyom.Widget.Hyperlink.Hyperlink_Access(item.widget), item.parent,
             Guiyom.Widget.Widget_Access(self), (others => 0), item.constraints,
             ancestor_visible => True, measurement_only => True,
             expected_tag => item.expected_tag);
      end case;
    end loop;
    unlock;
    -- Observation begins after composition/attachment and the final capture
    -- unlock. Legacy attachment binding is not part of this prepared phase.
    if menu_root = null then
      Guiyom.Session.Widget_Bridge.observe_initial_about_construction_for_test
        (self.context.all, Guiyom.Widget.Widget_Access(self), self.identity);
    end if;
    -- All provider work and scalar composition run outside the exact Window
    -- boundary. Existing durable slots keep resources owned even on failure.
    for item of items loop
      case item.kind is
        when Initial_Label =>
          label_index := label_index + 1;
          Label_Prepared.prepare(self.prepared_labels(label_index).all);
          item.measurement := Label_Prepared.prepared_measurement
            (self.prepared_labels(label_index).all);
          Label_Prepared.query_numeric_bound
            (self.prepared_labels(label_index).all, item.numeric_bound,
             item.paragraph_extents);
        when Initial_Action =>
          button_index := button_index + 1;
          Button_Prepared.prepare(self.prepared_buttons(button_index).all);
          item.measurement := Button_Prepared.prepared_measurement
            (self.prepared_buttons(button_index).all);
        when Initial_Website =>
          hyperlink_index := hyperlink_index + 1;
          Hyperlink_Prepared.prepare(self.prepared_hyperlinks(hyperlink_index).all);
          item.measurement := Hyperlink_Prepared.prepared_measurement
            (self.prepared_hyperlinks(hyperlink_index).all);
      end case;
    end loop;
    size := assemble(items);
    if not Guiyom.Protocol.Window_Control.is_valid_native_client_size(size) or else
       size.width > Guiyom.Extent(Integer'Last) or else
       size.height > Guiyom.Extent(Integer'Last)
    then
      raise Constraint_Error with "Initial natural size is outside native range";
    end if;
    self.acquire(token);
    locked := True;
    current := self.layout_input_revision = revision and then
      (menu_root = null or else
       (self.theme_revision = expected_theme and then self.get_scales = expected_scales));
    for item of self.prepared_labels loop
      current := Label_Prepared.is_current_locked(item.all) and then current;
    end loop;
    for item of self.prepared_buttons loop
      current := Button_Prepared.is_current_locked(item.all) and then current;
    end loop;
    for item of self.prepared_hyperlinks loop
      current := Hyperlink_Prepared.is_current_locked(item.all) and then current;
    end loop;
    if not current then
      raise Program_Error with "Initial measurement became stale";
    end if;
    for item of self.prepared_labels loop
      Label_Prepared.publish_measurement_locked(item.all);
    end loop;
    for item of self.prepared_buttons loop
      Button_Prepared.publish_locked(item.all);
    end loop;
    for item of self.prepared_hyperlinks loop
      Hyperlink_Prepared.publish_locked(item.all);
    end loop;
    if menu_root /= null then
      if self.children.length /= 1 or else self.children.first_element /= menu_root then
        raise Program_Error with "Measured Menu root changed during preparation";
      end if;
      self.strict_panes := True;
      self.compact_panes := compact;
      self.strict_root := menu_root;
      self.strict_after_layout := after_layout;
      self.strict_invalidate_layout := invalidate_layout;
      self.strict_root_extent := size;
      self.strict_ready := False;
      self.is_layout_pending := True;
    end if;
    unlock;
    settlement_attempted := True;
    settle_prepared_labels(self.all);
    self.prepared_layout_busy := False;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
        use type Ada.Exceptions.Exception_Id;
      begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        if not operation_owned then
          Ada.Exceptions.Reraise_Occurrence(primary);
        end if;
        if locked then
          begin unlock; exception when others => null; end;
        end if;
        if uncertain then
          self.construction_boundary_uncertain := True;
          self.prepared_layout_quarantined := True;
        elsif not settlement_attempted then
          settlement_attempted := True;
          begin settle_prepared_labels(self.all);
          exception when others => self.prepared_layout_quarantined := True; end;
        end if;
        self.prepared_layout_busy := False;
        if Ada.Exceptions.Exception_Identity(primary) =
             Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result'Identity and then
           (self.construction_boundary_uncertain or else self.prepared_layout_quarantined)
        then
          raise Program_Error with
            "Numeric admission rejected; initial candidate cleanup is quarantined";
        end if;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end prepare_initial_measurements;

  procedure prepare_about_measurements
    (self : Ref; items : in out Initial_Measurement_Items;
     assemble : not null access function
       (values : Initial_Measurement_Items) return Guiyom.Size;
     size : out Guiyom.Size) is
  begin
    prepare_initial_measurements(self, items, assemble, size);
  end prepare_about_measurements;

  procedure prepare_menu_measurements
    (self : Ref; root, column : not null Guiyom.Widget.Widget_Access;
     expected_layout : Interfaces.Unsigned_64;
     expected_theme : Guiyom.Theme.Revision;
     expected_scales : Guiyom.Scale_Set;
     items : in out Initial_Measurement_Items;
     assemble : not null access function
       (values : Initial_Measurement_Items) return Guiyom.Size;
     size : out Guiyom.Size;
     after_layout : Strict_Root_After_Layout_Callback := null;
     invalidate_layout : Strict_Root_Invalidate_Layout_Callback := null;
     compact : Boolean := False) is
  begin
    prepare_initial_measurements
      (self, items, assemble, size, root, expected_layout, expected_theme, expected_scales,
       column, after_layout, invalidate_layout, compact);
  end prepare_menu_measurements;

  function test_quarantined_transient_matches
    (self : Ref; context : Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity; object : Guiyom.Widget.Widget_Access)
  return Boolean is
    use type Guiyom.Session_Internals.Window_Callbacks;
  begin
    return self.construction_boundary_uncertain and then
      self.lock_owner = Ada.Task_Identification.Current_Task and then
      self.quarantined_transient_call.state = Guiyom.Session_Internals.Lease_Active and then
      self.quarantined_transient_call.owner =
        Guiyom.Session.Widget_Bridge.to_address(context) and then
      self.quarantined_transient_call.identity = identity and then
      self.quarantined_transient_call.object = object and then
      self.quarantined_transient_call.callbacks = callback_set;
  end test_quarantined_transient_matches;

  procedure require_initial_composition (self : Ref) is
  begin
    if self = null or else
       self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       not self.initial_composition_active or else
       self.initial_composition_owner /= Ada.Task_Identification.Current_Task or else
       self.handle /= Guiyom.NULL_WINDOW_HANDLE or else
       self.prepared_runtime_factory = null or else not self.initial_typography_active or else
       self.construction_boundary_uncertain or else self.prepared_layout_quarantined or else
       self.prepared_layout_busy or else self.quarantined_initial_child_hold /= null
    then
      raise Program_Error with "Window: exact initial composition required";
    end if;
  end require_initial_composition;

  function test_initial_child_quarantine_matches
    (self : Ref; child : Guiyom.Widget.Widget_Access) return Boolean is
  begin
    -- Read-only scalar observation under the caller's independently retained,
    -- constructor-exclusive or frozen-quarantine owner. No boundary acquire.
    return self /= null and then child /= null and then
      self.quarantined_initial_child_hold = child and then
      self.construction_boundary_uncertain and then
      self.prepared_layout_quarantined;
  end test_initial_child_quarantine_matches;

  procedure quarantine_initial_child_hold
    (self : Ref; child : in out Guiyom.Widget.Widget_Access) is
  begin
    if not self.initial_composition_active or else child = null or else
      self.quarantined_initial_child_hold /= null
    then
      raise Program_Error with "Invalid initial child hold transfer";
    end if;
    self.quarantined_initial_child_hold := child;
    child := null;
    self.construction_boundary_uncertain := True;
    self.prepared_layout_quarantined := True;
  end quarantine_initial_child_hold;

  procedure quarantine_about_construction (self : Ref) is
  begin
    self.construction_boundary_uncertain := True;
    self.prepared_layout_quarantined := True;
  end quarantine_about_construction;

  procedure settle_prepared_batch (self : in out Object) is
  begin
    if not self.prepared_retired_batch_pending then return; end if;
    if self.prepared_retired_batch_attempted then
      raise Program_Error with "Window prepared batch cleanup cannot be retried";
    end if;
    self.prepared_retired_batch_attempted := True;
    begin
      Guiyom.Render_Commands.clear (self.prepared_retired_batch);
    exception
      when others =>
        self.prepared_layout_quarantined := True;
        raise;
    end;
    self.prepared_retired_batch_pending := False;
    self.prepared_retired_batch_attempted := False;
  end settle_prepared_batch;

  -- The Window alone publishes the final root measure, Geometry and pending
  -- bit, for every admitted prepared shape. The caller already holds LCBS and
  -- has completed every candidate and extra-owner preflight (including the
  -- paired Scroll guard where present). No Provider work or resource release
  -- is permitted between the first child write and this final root commit.
  procedure publish_prepared_root_locked
    (self : in out Object; size : Guiyom.Size; allocation : Guiyom.Rect) is
  begin
    if self.test_fail_next_prepared_root_commit then
      self.test_fail_next_prepared_root_commit := False;
      raise Program_Error with
        "Window tester: injected post-child root publication failure";
    end if;
    self.measure_result := (minimum => size, preferred => size);
    Guiyom.Widget.commit_geometry
      (Guiyom.Widget.Object(self), allocation);
    self.is_layout_pending := False;
  end publish_prepared_root_locked;

  function stage_scroll_index
    (stage : Container_Stage; position : Scroll_Owner_Index)
    return Optional_Scroll_Index is
  begin
    if stage.kind /= Box_Stage then
      raise Program_Error with "Window: non-Box Scroll range";
    end if;
    if position > stage.scroll_count then return 0; end if;
    if stage.first_scroll = 0 or else
      stage.scroll_count > Scroll_Owner_Index'Last - stage.first_scroll + 1
    then
      raise Program_Error with "Window: invalid Scroll plan range";
    end if;
    return stage.first_scroll + position - 1;
  end stage_scroll_index;

  function scroll_owner_ready (owner : Scroll_Owner_Slot) return Boolean is
  begin
    return owner.widget /= null and then
      (if owner.kind = Framed_Stack_List then
         owner.list_candidate /= null and then owner.candidate = null
       else owner.candidate /= null and then owner.list_candidate = null);
  end scroll_owner_ready;

  function scroll_candidate
    (self : Object; index : Optional_Scroll_Index)
    return View_Prepared.Candidate_Access is
  begin
    if index = 0 then return null; end if;
    if index > self.prepared_scroll_count then
      raise Program_Error with "Window: Scroll plan index outside owner";
    end if;
    return self.prepared_scrolls(index).candidate;
  end scroll_candidate;

  function append_scroll_owner
    (self : in out Object;
     widget, parent : not null Guiyom.Widget.Widget_Access;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean := False;
     direct_row : Boolean := False;
     parent_allocation : Guiyom.Rect := (others => 0);
     kind : Scroll_Owner_Kind := Paired_Row_View;
     parent_position : Positive := 1;
     reuse_index : Optional_Scroll_Index := 0)
    return Scroll_Owner_Index
  is
    index : Scroll_Owner_Index;
  begin
    if reuse_index /= 0 then
      index := reuse_index;
      if index > self.prepared_scroll_count or else
        self.prepared_scrolls(index).kind /= kind or else
        self.prepared_scrolls(index).widget /= widget or else
        self.prepared_scrolls(index).parent /= parent or else
        self.prepared_scrolls(index).parent_position /= parent_position or else
        self.prepared_scrolls(index).candidate /= null
      then raise Program_Error with "Window: changed recaptured Scroll owner"; end if;
      self.prepared_scrolls(index).constraints := constraints;
      self.prepared_scrolls(index).measurement_only := measurement_only;
      self.prepared_scrolls(index).direct_row := direct_row;
      self.prepared_scrolls(index).parent_constraints := constraints;
      self.prepared_scrolls(index).parent_allocation := parent_allocation;
      if kind = Framed_Stack_List then
        if self.prepared_scrolls(index).list_candidate = null then
          self.prepared_scrolls(index).list_candidate := List_Prepared.create;
        end if;
      else
        if self.prepared_scrolls(index).list_candidate /= null then
          raise Program_Error with "Window: mixed Scroll owner pointers";
        end if;
        self.prepared_scrolls(index).candidate := View_Prepared.create;
      end if;
      return index;
    end if;
    if self.prepared_scroll_count = Scroll_Owner_Index'Last then
      raise Program_Error with "Window: Scroll owner capacity exhausted";
    end if;
    index := self.prepared_scroll_count + 1;
    if self.prepared_scrolls(index).candidate /= null or else
      self.prepared_scrolls(index).list_candidate /= null
    then
      raise Program_Error with "Window: occupied Scroll owner slot";
    end if;
    self.prepared_scrolls(index) :=
      (candidate => null, list_candidate => null, widget => widget, parent => parent,
       constraints => constraints, measurement_only => measurement_only,
       direct_row => direct_row, kind => kind, parent_position => parent_position,
       parent_constraints => constraints,
       parent_allocation => parent_allocation);
    -- Reserve the durable slot before the fallible allocator/capture. A
    -- failure leaves a null reserved slot, or the exact candidate to settle.
    self.prepared_scroll_count := index;
    if kind = Framed_Stack_List then
      self.prepared_scrolls(index).list_candidate := List_Prepared.create;
    else
      self.prepared_scrolls(index).candidate := View_Prepared.create;
    end if;
    return index;
  end append_scroll_owner;

  -- A single ordered staging path for the existing Box/Form/Grid/Scroll
  -- candidate owners. The plan borrows their pointers but never settles or
  -- replaces ownership. Every stage is once-only and runs outside root LCBS.
  procedure prepare_container_stage
    (self : in out Object; stage : Container_Stage) is
  begin
    case stage.kind is
      when Box_Stage =>
        if stage.nested_menu /= null then
          Menu_Prepared.prepare(stage.nested_menu.all);
          Box_Prepared.supply_external_menu_measure
            (stage.box.all, stage.nested_menu_widget,
             Menu_Prepared.prepared_measurement(stage.nested_menu.all));
        end if;
        if stage.nested_form /= null then
          Form_Prepared.prepare_measurement (stage.nested_form.all);
          Box_Prepared.supply_external_form_measure
            (stage.box.all, stage.nested_form_widget,
             Form_Prepared.prepared_measurement (stage.nested_form.all));
        end if;
        for position in 1 .. stage.scroll_count loop
          declare
            index : constant Scroll_Owner_Index := stage_scroll_index(stage, position);
            owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
          begin
            if not scroll_owner_ready(owner) then
              raise Program_Error with "Window: incomplete Scroll owner";
            end if;
            if owner.kind = Framed_Stack_List then
              Box_Prepared.supply_external_scroll_measure
                (stage.box.all, owner.widget,
                 List_Prepared.prepared_measurement(owner.list_candidate.all),
                 owner.constraints);
            else
              View_Prepared.prepare_nested(owner.candidate.all);
              Box_Prepared.supply_external_scroll_measure
                (stage.box.all, owner.widget,
                 View_Prepared.measured_viewport(owner.candidate.all),
                 owner.constraints);
            end if;
          end;
        end loop;
        Box_Prepared.prepare (stage.box.all);
        if scroll_candidate(self, stage_scroll_index(stage, 1)) /= null and then
          self.prepared_scrolls(stage_scroll_index(stage, 1)).direct_row
        then
          -- The root Row uses its original staged Box pass. An outer Menu
          -- Column already completes all three nested Box levels as part of
          -- its ordinary root-owned preparation.
          Box_Prepared.prepare_measurement
            (stage.box.all, self.prepared_scrolls(stage_scroll_index(stage, 1)).parent_constraints);
          Box_Prepared.prepare_publication
            (stage.box.all, self.prepared_scrolls(stage_scroll_index(stage, 1)).parent_constraints);
          Box_Prepared.set_allocation
            (stage.box.all, self.prepared_scrolls(stage_scroll_index(stage, 1)).parent_allocation);
        end if;
        if stage.nested_menu /= null then
          Menu_Prepared.set_allocation
            (stage.nested_menu.all,
             Box_Prepared.external_menu_allocation
               (stage.box.all, stage.nested_menu_widget));
        end if;
        if stage.nested_form /= null then
          Form_Prepared.set_allocation
            (stage.nested_form.all,
             Box_Prepared.external_form_allocation
               (stage.box.all, stage.nested_form_widget));
        end if;
      when Form_Stage =>
        Form_Prepared.prepare (stage.form.all);
      when Grid_Stage =>
        Grid_Prepared.prepare_child_measurements (stage.grid.all);
        Grid_Prepared.prepare_grid_measurement (stage.grid.all);
        Grid_Prepared.prepare_cell_allocations (stage.grid.all);
      when Scroll_Stage =>
        View_Prepared.prepare_nested (scroll_candidate(self, stage.scroll_index).all);
    end case;
  end prepare_container_stage;

  -- Admission supplies the Window's common bounded tree, while this borrowed
  -- plan verifies exact root position/identity/revision plus each owner's
  -- retained candidate. A stage never substitutes for a candidate witness.
  function container_stage_current_locked
    (self : Object; stage : Container_Stage) return Boolean
  is
    function owner_current (owner : Scroll_Owner_Slot) return Boolean is
    begin
      if not scroll_owner_ready(owner) then return False; end if;
      if owner.kind = Framed_Stack_List then
        return List_Prepared.is_current_locked(owner.list_candidate.all) and then
          List_Prepared.guarded_publication_ready(owner.list_candidate.all) and then
          (owner.measurement_only or else List_Prepared.matches_allocation
            (owner.list_candidate.all,
             Box_Prepared.external_scroll_allocation(stage.box.all, owner.widget))) and then
          List_Prepared.prepared_measurement(owner.list_candidate.all) =
            Box_Prepared.external_scroll_measurement(stage.box.all, owner.widget);
      end if;
      return View_Prepared.nested_ready_locked(owner.candidate.all) and then
        (owner.measurement_only or else View_Prepared.matches_allocation
          (owner.candidate.all,
           Box_Prepared.external_scroll_allocation(stage.box.all, owner.widget))) and then
        View_Prepared.measured_viewport(owner.candidate.all) =
          Box_Prepared.external_scroll_measurement(stage.box.all, owner.widget);
    end owner_current;
  begin
    if stage.widget = null or else
      stage.position > Natural (self.children.length) or else
      self.children(stage.position) /= stage.widget or else
      stage.widget.layout_input_revision /= stage.revision
    then
      return False;
    end if;
    if stage.kind = Box_Stage then
      if (if stage.scroll_count = 0 then stage.first_scroll /= 0
          else stage.first_scroll = 0 or else
            stage.first_scroll > self.prepared_scroll_count or else
            stage.scroll_count >
              self.prepared_scroll_count - stage.first_scroll + 1)
      then return False; end if;
      for position in 1 .. stage.scroll_count loop
        if not scroll_owner_ready
          (self.prepared_scrolls(stage_scroll_index(stage, position))) then
          return False;
        end if;
      end loop;
    elsif stage.kind = Scroll_Stage and then
      (stage.scroll_index = 0 or else
       stage.scroll_index > self.prepared_scroll_count)
    then
      return False;
    end if;
    case stage.kind is
      when Box_Stage =>
        return stage.box /= null and then
          Box_Prepared.is_current_locked (stage.box.all) and then
          (stage.scroll_count = 0 or else
           (stage.nested_form = null and then
            Box_Prepared.guarded_publication_ready(stage.box.all))) and then
          (for all position in 1 .. stage.scroll_count =>
            owner_current(self.prepared_scrolls(stage_scroll_index(stage, position))))
          and then
          (stage.nested_form = null or else
            (stage.nested_form_widget /= null and then
             Form_Prepared.is_current_locked (stage.nested_form.all))) and then
          (stage.nested_menu = null or else
            (stage.nested_menu_widget /= null and then
             Menu_Prepared.is_current_locked (stage.nested_menu.all)));
      when Form_Stage =>
        return stage.form /= null and then
          Form_Prepared.is_current_locked (stage.form.all);
      when Grid_Stage =>
        return stage.grid /= null and then
          Grid_Prepared.is_publishable_locked (stage.grid.all);
      when Scroll_Stage =>
        return scroll_candidate(self, stage.scroll_index) /= null and then
          View_Prepared.nested_ready_locked (scroll_candidate(self, stage.scroll_index).all);
    end case;
  end container_stage_current_locked;

  -- Ordinary containers need only Window LCBS. Scroll publication still
  -- requires its separate paired-axis guard and is never routed here.
  procedure publish_unpaired_container_stage_locked
    (stage : Container_Stage) is
  begin
    case stage.kind is
      when Box_Stage =>
        if stage.scroll_count /= 0
        then
          raise Program_Error with
            "Window: nested Scroll Box requires whole-root guarded commit";
        end if;
        if stage.nested_menu /= null then
          Menu_Prepared.publish_locked(stage.nested_menu.all);
        end if;
        if stage.nested_form /= null then
          Form_Prepared.publish_locked (stage.nested_form.all);
        end if;
        Box_Prepared.publish_locked (stage.box.all);
      when Form_Stage =>
        Form_Prepared.publish_locked (stage.form.all);
      when Grid_Stage =>
        Grid_Prepared.publish_locked (stage.grid.all);
      when Scroll_Stage =>
        raise Program_Error with
          "Window: Scroll stage requires the paired-axis publication guard";
    end case;
  end publish_unpaired_container_stage_locked;

  -- The same ordered plan finishes post-publication obligations outside LCBS;
  -- it never assumes ownership of resources created by a nested candidate.
  procedure complete_container_stage
    (self : in out Object; stage : Container_Stage) is
  begin
    case stage.kind is
      when Box_Stage =>
        for position in 1 .. stage.scroll_count loop
          declare
            owner : Scroll_Owner_Slot renames
              self.prepared_scrolls(stage_scroll_index(stage, position));
          begin
            if owner.kind = Framed_Stack_List then
              List_Prepared.complete_publication(owner.list_candidate.all);
            else
              View_Prepared.complete_publication(owner.candidate.all);
            end if;
          end;
        end loop;
        if stage.nested_form /= null then
          Form_Prepared.complete_publication (stage.nested_form.all);
        end if;
        Box_Prepared.complete_publication (stage.box.all);
      when Form_Stage =>
        Form_Prepared.complete_publication (stage.form.all);
      when Grid_Stage =>
        null;
      when Scroll_Stage =>
        View_Prepared.complete_publication(scroll_candidate(self, stage.scroll_index).all);
    end case;
  end complete_container_stage;

  procedure prepare_label_root_layout
    (self : in out Object; prepared, deferred : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    boundary_uncertain : Boolean := False;
    admitted : Boolean := False;
    settlement_attempted : Boolean := False;
    publication_started : Boolean := False;
    previous_prepared : Boolean := False;
    seed_geometry : Boolean := False;
    current : Boolean := True;
    staged_scroll_current : Boolean := True;
    size : Guiyom.Size;
    allocation : Guiyom.Rect;
    constraints : Guiyom.Measure_Constraints;
    capture_page_scrolls : Page_Scroll_Plan;
    recapture_plan : Boolean := False;
    reuse_cursor : Optional_Scroll_Index := 0;
    procedure unlock is
    begin
      capture_page_scrolls := (others => <>);
      locked := False;
      boundary_uncertain := True;
      Guiyom.Widget.release (token);
      boundary_uncertain := False;
    end unlock;

    -- This is authorization for bounded independent root Rows and the existing
    -- nested shapes, not generic graph admission or arbitrary owner capacity.
    function nested_scroll_shape_current return Boolean is
      count : constant Natural := Natural(self.children.length);
      next_owner : Natural := 1;
      page_scrolls : Page_Scroll_Plan;
    begin
      if self.prepared_scroll_count = 0 or else
        self.prepared_containers.is_empty
      then return False; end if;
      -- Every stage borrows one contiguous range from this Window. Prove a
      -- complete, ordered partition before any axis lock or publication.
      for stage of self.prepared_containers loop
        if stage.kind /= Box_Stage or else stage.box = null or else
          stage.scroll_count = 0 or else
          next_owner > self.prepared_scroll_count or else
          stage.first_scroll /= next_owner or else
          stage.scroll_count > self.prepared_scroll_count - next_owner + 1
        then return False; end if;
        next_owner := next_owner + stage.scroll_count;
      end loop;
      if next_owner /= self.prepared_scroll_count + 1 then
        return False;
      end if;
      for index in 1 .. self.prepared_scroll_count loop
        if not scroll_owner_ready(self.prepared_scrolls(index))
        then return False; end if;
      end loop;
      collect_stack_page_scrolls_locked(self, page_scrolls);
      if page_scrolls.status = Invalid_Page_Scroll_Shell then return False; end if;
      if page_scrolls.status = Valid_Page_Scroll_Shell then
        if count /= 1 or else Natural(self.prepared_containers.length) /= 1
          or else self.prepared_scroll_count /= page_scrolls.count + page_scrolls.owner_base
        then return False; end if;
        declare
          stage : constant Container_Stage :=
            self.prepared_containers(self.prepared_containers.first_index);
        begin
          if stage.widget /= self.children(1) or else stage.nested_form /= null or else
            stage.first_scroll /= 1 or else
            stage.scroll_count /= self.prepared_scroll_count or else
            (if page_scrolls.route = Menu_Stack_Route then stage.nested_menu = null
             else stage.nested_menu /= null)
          then return False; end if;
          if page_scrolls.owner_base = 1 and then
            (self.prepared_scrolls(1).parent /= page_scrolls.sidebar or else
             self.prepared_scrolls(1).widget /= page_scrolls.sidebar.children(1) or else
             self.prepared_scrolls(1).kind /= Paired_Row_View or else
             self.prepared_scrolls(1).measurement_only)
          then return False; end if;
          for position in 1 .. page_scrolls.count loop
            declare
              descriptor : Page_Scroll_Entry renames page_scrolls.entries(position);
              index : constant Scroll_Owner_Index := position + page_scrolls.owner_base;
              owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
            begin
              if stage_scroll_index(stage, index) /= index or else
                owner.parent /= descriptor.row or else owner.widget /= descriptor.viewport
                or else owner.kind /= descriptor.kind or else
                owner.parent_position /= descriptor.parent_position or else
                owner.measurement_only /=
                  (not descriptor.page.is_visible or else
                   (descriptor.kind = Framed_Stack_List and then
                    not descriptor.viewport.is_visible))
              then return False; end if;
            end;
          end loop;
          return True;
        end;
      elsif self.prepared_scroll_count = 1 then
        if count /= 1 or else
          Natural(self.prepared_containers.length) /= 1
        then return False; end if;
        declare
          stage : constant Container_Stage :=
            self.prepared_containers(self.prepared_containers.first_index);
          parent : constant Guiyom.Widget.Widget_Access :=
            prepared_scroll_parent_locked(self, self.children(1));
        begin
          return parent /= null and then
            stage.widget = self.children(1) and then
            stage_scroll_index(stage, 1) = 1 and then
            self.prepared_scrolls(1).parent = parent and then
            not self.prepared_scrolls(1).measurement_only;
        end;
      elsif count in 2 .. Scroll_Prepared.MAX_GUARDED_VIEWPORTS then
        if self.prepared_scroll_count /= count or else
          Natural(self.prepared_containers.length) /= count
        then return False; end if;
        for index in 1 .. count loop
          declare
            stage : constant Container_Stage :=
              self.prepared_containers(index);
          begin
            if stage.widget /= self.children(index) or else
              stage_scroll_index(stage, 1) /= index or else
              self.prepared_scrolls(index).parent /= self.children(index) or else
              not sidebar_scroll_root_locked(self, self.children(index)) or else
              self.prepared_scrolls(index).widget /=
                self.children(index).children(1) or else
              self.prepared_scrolls(index).measurement_only
            then return False; end if;
          end;
        end loop;
        return True;
      end if;
      return False;
    end nested_scroll_shape_current;

    procedure publish_mixed_scroll_batch is
      axes : Scroll_Prepared.Contexts(1 .. Scroll_Prepared.MAX_GUARDED_AXES);
      expected : Scroll_Prepared.Observations(axes'Range);
      updates : Scroll_Prepared.Axis_Updates(axes'Range);
      changed : Scroll_Prepared.Axis_Changes(axes'Range);
      first_axis : array(Scroll_Owner_Index) of Positive;
      count : Natural := 0;
      guard : Scroll_Prepared.Multi_Guard;
    begin
      -- Prove the retained descriptor budget before private readiness work
      -- or any indexed axis write. Owner capacity does not imply axis capacity.
      for index in 1 .. self.prepared_scroll_count loop
        declare
          required_axes : constant Positive :=
            (if self.prepared_scrolls(index).kind = Framed_Stack_List then 1 else 2);
        begin
          if required_axes > Scroll_Prepared.MAX_GUARDED_AXES - count then
            current := False;
            return;
          end if;
          count := count + required_axes;
        end;
      end loop;
      count := 0;
      -- All private readiness and Widget lease work precedes the one axis
      -- acquisition. A List contributes its real vertical axis, never a dummy.
      for index in 1 .. self.prepared_scroll_count loop
        declare
          owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
        begin
          if not scroll_owner_ready(owner) then current := False; return; end if;
          first_axis(index) := count + 1;
          if owner.kind = Framed_Stack_List then
            if not List_Prepared.is_current_locked(owner.list_candidate.all) or else
              not List_Prepared.guarded_publication_ready(owner.list_candidate.all)
            then current := False; return; end if;
            count := count + 1;
            axes(count) := Guiyom.Widget.List_View.List_View_Access
              (owner.widget).get_vertical_scroll_context;
            expected(count) := List_Prepared.expected_axis(owner.list_candidate.all);
            updates(count) := List_Prepared.axis_update(owner.list_candidate.all);
          else
            declare
              view : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
                Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(owner.widget);
              pair : constant Scroll_Prepared.Pair_Observation :=
                View_Prepared.expected_axes(owner.candidate.all);
              frozen : constant View_Prepared.Frozen_Inputs :=
                View_Prepared.frozen(owner.candidate.all);
              projected : constant View_Prepared.Projection :=
                View_Prepared.prepared_projection(owner.candidate.all);
            begin
              if not (if owner.measurement_only then
                View_Prepared.nested_ready_locked(owner.candidate.all)
                else View_Prepared.batch_nested_ready(owner.candidate.all))
              then current := False; return; end if;
              axes(count + 1) := view.get_horizontal_scroll_context;
              axes(count + 2) := view.get_vertical_scroll_context;
              expected(count + 1) := pair.horizontal;
              expected(count + 2) := pair.vertical;
              for axis in count + 1 .. count + 2 loop
                updates(axis) :=
                  (viewport => Guiyom.Coord(expected(axis).value.viewport_extent),
                   content => Guiyom.Coord(expected(axis).value.content_extent),
                   offset => Guiyom.Coord(expected(axis).value.offset),
                   line_step => Guiyom.Coord(expected(axis).value.line_step));
              end loop;
              if not owner.measurement_only then
                updates(count + 1).viewport := frozen.allocation.width;
                updates(count + 1).content := projected.content.width;
                updates(count + 2).viewport := frozen.allocation.height;
                updates(count + 2).content := projected.content.height;
              end if;
              count := count + 2;
            end;
          end if;
        end;
      end loop;
      Scroll_Prepared.acquire_axes(axes(1 .. count), guard);
      if Scroll_Prepared.matches_axes(guard, expected(1 .. count)) and then
        Scroll_Prepared.updates_admissible(guard, updates(1 .. count))
      then
        publication_started := True;
        Scroll_Prepared.set_updates(guard, updates(1 .. count), changed(1 .. count));
        for stage of self.prepared_containers loop
          if stage.nested_menu /= null then
            Menu_Prepared.publish_locked(stage.nested_menu.all);
          end if;
          Box_Prepared.publish_guarded_scroll_row_locked(stage.box.all);
          for position in 1 .. stage.scroll_count loop
            declare
              index : constant Scroll_Owner_Index := stage_scroll_index(stage, position);
              owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
              axis : constant Positive := first_axis(index);
            begin
              if owner.kind = Framed_Stack_List then
                if owner.measurement_only then
                  List_Prepared.publish_measurement_locked(owner.list_candidate.all);
                else
                  List_Prepared.publish_after_axis_locked
                    (owner.list_candidate.all, Scroll_Prepared.observe_axis(guard, axis));
                end if;
              elsif owner.measurement_only then
                View_Prepared.publish_measurement_locked(owner.candidate.all);
              else
                View_Prepared.publish_nested_after_axes_locked
                  (owner.candidate.all,
                   (horizontal => Scroll_Prepared.observe_axis(guard, axis),
                    vertical => Scroll_Prepared.observe_axis(guard, axis + 1)));
              end if;
            end;
          end loop;
        end loop;
        publish_prepared_root_locked(self, size, allocation);
      else
        current := False;
      end if;
      Scroll_Prepared.release_axes(guard);
    end publish_mixed_scroll_batch;

    procedure publish_nested_scroll_batch is
    begin
      if not nested_scroll_shape_current then
        current := False;
        return;
      end if;
      if (for some index in 1 .. self.prepared_scroll_count =>
        self.prepared_scrolls(index).kind = Framed_Stack_List)
      then
        publish_mixed_scroll_batch;
        return;
      end if;
      declare
        subtype Pair_Index is Positive range 1 .. self.prepared_scroll_count;
        pairs : Scroll_Prepared.Context_Pairs(Pair_Index);
        expected : Scroll_Prepared.Pair_Observations(Pair_Index);
        geometry : Scroll_Prepared.Pair_Geometries(Pair_Index);
        guard : Scroll_Prepared.Multi_Guard;
      begin
        -- The original Window LCBS and candidate holds are still authoritative.
        -- No Widget boundary acquisition may occur after acquiring the axes.
        for index in Pair_Index loop
          declare
            owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
            view : constant
              Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
                Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(owner.widget);
            frozen : constant View_Prepared.Frozen_Inputs :=
              View_Prepared.frozen(owner.candidate.all);
            projected : constant View_Prepared.Projection :=
              View_Prepared.prepared_projection(owner.candidate.all);
          begin
            if not
              (if owner.measurement_only then
                 View_Prepared.nested_ready_locked(owner.candidate.all)
               else View_Prepared.batch_nested_ready(owner.candidate.all))
            then
              current := False;
              return;
            end if;
            pairs(index) :=
              (horizontal => view.get_horizontal_scroll_context,
               vertical => view.get_vertical_scroll_context);
            expected(index) := View_Prepared.expected_axes(owner.candidate.all);
            geometry(index) :=
              (if owner.measurement_only then
                 -- Hidden owners participate in revision/ABA validation, but
                 -- preserve both axes exactly, including saturated revisions.
                 (h_viewport =>
                    Guiyom.Coord(expected(index).horizontal.value.viewport_extent),
                  h_content =>
                    Guiyom.Coord(expected(index).horizontal.value.content_extent),
                  v_viewport =>
                    Guiyom.Coord(expected(index).vertical.value.viewport_extent),
                  v_content =>
                    Guiyom.Coord(expected(index).vertical.value.content_extent))
               else
                 (h_viewport => frozen.allocation.width,
                  h_content => projected.content.width,
                  v_viewport => frozen.allocation.height,
                  v_content => projected.content.height));
          end;
        end loop;
        Scroll_Prepared.acquire_pairs(pairs, guard);
        if Scroll_Prepared.matches(guard, expected) and then
          Scroll_Prepared.geometries_admissible(guard, geometry)
        then
          publication_started := True;
          if self.prepared_scroll_count > 1 then
            -- Preserve the existing multi-owner axes-before-Widget order.
            Scroll_Prepared.set_geometries(guard, geometry);
          end if;
          for stage of self.prepared_containers loop
            if stage.nested_menu /= null then
              Menu_Prepared.publish_locked(stage.nested_menu.all);
            end if;
            Box_Prepared.publish_guarded_scroll_row_locked(stage.box.all);
            for position in 1 .. stage.scroll_count loop
              declare
                index : constant Scroll_Owner_Index :=
                  stage_scroll_index(stage, position);
                owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
              begin
                if owner.measurement_only then
                  View_Prepared.publish_measurement_locked(owner.candidate.all);
                elsif self.prepared_scroll_count = 1 then
                  -- Preserve single-owner Menu/Box-before-axes order and its
                  -- existing guarded recheck before the one axis update.
                  View_Prepared.publish_nested_locked(owner.candidate.all, guard);
                else
                  View_Prepared.publish_nested_after_axes_locked
                    (owner.candidate.all,
                     Scroll_Prepared.observe_pair(guard, index));
                end if;
              end;
            end loop;
          end loop;
          publish_prepared_root_locked(self, size, allocation);
        else
          current := False;
        end if;
        Scroll_Prepared.release_pairs(guard);
      end;
    end publish_nested_scroll_batch;
    function reserve_scroll_owner
      (target : in out Object;
       widget, parent : not null Guiyom.Widget.Widget_Access;
       constraints : Guiyom.Measure_Constraints;
       measurement_only : Boolean := False;
       direct_row : Boolean := False;
       parent_allocation : Guiyom.Rect := (others => 0);
       kind : Scroll_Owner_Kind := Paired_Row_View;
       parent_position : Positive := 1) return Scroll_Owner_Index
    is
    begin
      if recapture_plan then
        if reuse_cursor = target.prepared_scroll_count then
          raise Program_Error with "Window: recaptured extra Scroll owner";
        end if;
        reuse_cursor := reuse_cursor + 1;
      end if;
      return append_scroll_owner(target, widget, parent, constraints,
        measurement_only, direct_row, parent_allocation, kind, parent_position,
        reuse_index => reuse_cursor);
    end reserve_scroll_owner;

    procedure capture_plan_locked is
      function nested_view_allocation
        (viewport, parent : not null Guiyom.Widget.Widget_Access;
         limits : Guiyom.Measure_Constraints;
         measurement_only : Boolean := False) return Guiyom.Rect
      is
      begin
        -- This callback-free read is under the admitted root LCBS.  The
        -- rectangle is only a provisional shaping input, never old authority.
        -- With two finite external maxima, View's exported minimum/preferred
        -- measurement is independent of its content measurement and allocation.
        -- The fresh parent plan and exact correction path still decide placement.
        if not measurement_only and then
          limits.horizontal.maximum.kind = Guiyom.Finite and then
          limits.vertical.maximum.kind = Guiyom.Finite and then
          viewport.parent = parent and then
          viewport.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
          not viewport.reclaim_requested and then
          viewport.width > 0 and then viewport.height > 0 and then
          Guiyom.Extent(viewport.width) <= limits.horizontal.maximum.value and then
          Guiyom.Extent(viewport.height) <= limits.vertical.maximum.value
        then
          return (viewport.x, viewport.y, viewport.width, viewport.height);
        end if;
        return allocation;
      end nested_view_allocation;
    begin
      size := self.surface_configuration.logical_client_size.value;
      if size.width > Guiyom.Extent(Integer'last) or else
        size.height > Guiyom.Extent(Integer'last)
      then
        raise Program_Error with "Window prepared allocation exceeds layout range";
      end if;
      allocation := (0, 0, Guiyom.Coord(size.width), Guiyom.Coord(size.height));
      constraints :=
        (horizontal => (minimum => 0, maximum => Guiyom.finite_limit(size.width)),
         vertical => (minimum => 0, maximum => Guiyom.finite_limit(size.height)));
      self.prepared_root_revision := self.layout_input_revision;
      self.prepared_geometry_revision := self.geometry_revision;
      self.prepared_theme_revision := self.theme_revision;
      self.prepared_configuration_revision := self.surface_configuration.revision;
      self.prepared_child_count := Natural(self.children.length);
      collect_stack_page_scrolls_locked(self, capture_page_scrolls);
      if capture_page_scrolls.status = Invalid_Page_Scroll_Shell then
        raise Program_Error with "Window: invalid captured Scroll plan";
      end if;
      for i in 1 .. self.prepared_child_count loop
        declare
          child : constant Guiyom.Widget.Widget_Access := self.children(i);
        begin
          self.prepared_child_revisions(i) := child.layout_input_revision;
          if child.all'tag = Guiyom.Widget.Label.Object'tag then
            if child.is_visible then
              self.prepared_labels.append (Label_Prepared.Candidate_Access'(null));
              self.prepared_labels(self.prepared_labels.last_index) := Label_Prepared.create;
              Label_Prepared.capture_locked
                (self.prepared_labels.last_element.all,
                 Guiyom.Widget.Label.Label_Access(child), self'unchecked_access,
                 self'unchecked_access, allocation, constraints);
            else
              self.prepared_hidden_labels.append
                (Label_Prepared.Candidate_Access'(null));
              self.prepared_hidden_labels(self.prepared_hidden_labels.last_index) :=
                Label_Prepared.create;
              Label_Prepared.capture_locked
                (self.prepared_hidden_labels.last_element.all,
                 Guiyom.Widget.Label.Label_Access(child), self'unchecked_access,
                 self'unchecked_access, allocation, constraints);
            end if;
          elsif child.all'tag = Guiyom.Widget.Text_Field.Object'tag then
            self.prepared_fields.append (Field_Prepared.Candidate_Access'(null));
            self.prepared_fields(self.prepared_fields.last_index) :=
              Field_Prepared.create;
            Field_Prepared.capture_locked
              (self.prepared_fields.last_element.all,
               Guiyom.Widget.Text_Field.Text_Field_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints);
          elsif child.all'tag = Guiyom.Widget.Combo_Box.Object'tag then
            self.prepared_combos.append (Combo_Prepared.Candidate_Access'(null));
            self.prepared_combos(self.prepared_combos.last_index) :=
              Combo_Prepared.create;
            Combo_Prepared.capture_locked
              (self.prepared_combos.last_element.all,
               Guiyom.Widget.Combo_Box.Combo_Box_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Button.Object'tag then
            self.prepared_buttons.append (Button_Prepared.Candidate_Access'(null));
            self.prepared_buttons(self.prepared_buttons.last_index) :=
              Button_Prepared.create;
            Button_Prepared.capture_locked
              (self.prepared_buttons.last_element.all,
               Guiyom.Widget.Button.Button_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Frame.Object'tag then
            self.prepared_frames.append (Frame_Prepared.Candidate_Access'(null));
            self.prepared_frames(self.prepared_frames.last_index) :=
              Frame_Prepared.create;
            Frame_Prepared.capture_locked
              (self.prepared_frames.last_element.all,
               Guiyom.Widget.Frame.Frame_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Switch.Object'tag then
            self.prepared_switches.append (Switch_Prepared.Candidate_Access'(null));
            self.prepared_switches(self.prepared_switches.last_index) :=
              Switch_Prepared.create;
            Switch_Prepared.capture_locked
              (self.prepared_switches.last_element.all,
               Guiyom.Widget.Switch.Switch_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Progress_Bar.Object'tag then
            self.prepared_progress_bars.append (Progress_Bar_Prepared.Candidate_Access'(null));
            self.prepared_progress_bars(self.prepared_progress_bars.last_index) :=
              Progress_Bar_Prepared.create;
            Progress_Bar_Prepared.capture_locked
              (self.prepared_progress_bars.last_element.all,
               Guiyom.Widget.Progress_Bar.Progress_Bar_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Scroll_Bar.Object'tag then
            self.prepared_scroll_bars.append (Scroll_Bar_Prepared.Candidate_Access'(null));
            self.prepared_scroll_bars(self.prepared_scroll_bars.last_index) :=
              Scroll_Bar_Prepared.create;
            Scroll_Bar_Prepared.capture_locked
              (self.prepared_scroll_bars.last_element.all,
               Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Image.Object'tag then
            self.prepared_images.append (Image_Prepared.Candidate_Access'(null));
            self.prepared_images(self.prepared_images.last_index) :=
              Image_Prepared.create;
            Image_Prepared.capture_locked
              (self.prepared_images.last_element.all,
               Guiyom.Widget.Image.Image_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Image_Button.Object'tag then
            self.prepared_image_buttons.append (Image_Button_Prepared.Candidate_Access'(null));
            self.prepared_image_buttons(self.prepared_image_buttons.last_index) :=
              Image_Button_Prepared.create;
            Image_Button_Prepared.capture_locked
              (self.prepared_image_buttons.last_element.all,
               Guiyom.Widget.Image_Button.Image_Button_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Hyperlink.Object'tag then
            self.prepared_hyperlinks.append
              (Hyperlink_Prepared.Candidate_Access'(null));
            self.prepared_hyperlinks(self.prepared_hyperlinks.last_index) :=
              Hyperlink_Prepared.create;
            Hyperlink_Prepared.capture_locked
              (self.prepared_hyperlinks.last_element.all,
               Guiyom.Widget.Hyperlink.Hyperlink_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Check_Box.Object'tag then
            self.prepared_check_boxes.append (Check_Box_Prepared.Candidate_Access'(null));
            self.prepared_check_boxes(self.prepared_check_boxes.last_index) :=
              Check_Box_Prepared.create;
            Check_Box_Prepared.capture_locked
              (self.prepared_check_boxes.last_element.all,
               Guiyom.Widget.Check_Box.Check_Box_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Radio_Button.Object'tag then
            self.prepared_radio_buttons.append (Radio_Button_Prepared.Candidate_Access'(null));
            self.prepared_radio_buttons(self.prepared_radio_buttons.last_index) :=
              Radio_Button_Prepared.create;
            Radio_Button_Prepared.capture_locked
              (self.prepared_radio_buttons.last_element.all,
               Guiyom.Widget.Radio_Button.Radio_Button_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints, ancestor_visible => True);
          elsif child.all'tag = Guiyom.Widget.Menu_Bar.Object'tag then
            if self.prepared_menu_bar /= null then
              raise Program_Error with "Window Menu_Bar candidate already exists";
            end if;
            self.prepared_menu_bar := Menu_Prepared.create;
            Menu_Prepared.capture_locked
              (self.prepared_menu_bar.all,
               Guiyom.Widget.Menu_Bar.Menu_Bar_Access(child),
               self'unchecked_access, self'unchecked_access,
               allocation, constraints);
          elsif child.all'tag = Guiyom.Widget.Scroll_Viewport.Object'tag then
            if self.prepared_scrolls(1).candidate /= null then
              raise Program_Error with "Window Scroll candidate already exists";
            end if;
            declare
              index : constant Scroll_Owner_Index := reserve_scroll_owner
                (self, child, self'unchecked_access, constraints, kind => Standalone_View);
            begin
            View_Prepared.capture_locked
              (scroll_candidate(self, index).all,
               Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(child),
               self'unchecked_access, allocation, constraints);
            self.prepared_containers.append
              (Container_Stage'(kind => Scroll_Stage, position => i, widget => child,
                revision => child.layout_input_revision,
                scroll_index => index));
            end;
          elsif child.all'tag = Guiyom.Widget.Layout.Grid.Object'tag then
            if self.prepared_grid /= null then
              raise Program_Error with "Window Grid candidate already exists";
            end if;
            self.prepared_grid := Grid_Prepared.create;
            Grid_Prepared.capture_locked
              (self.prepared_grid.all,
               Guiyom.Widget.Layout.Grid.Grid_Access(child),
               self'unchecked_access, allocation, constraints);
            self.prepared_containers.append
              (Container_Stage'(kind => Grid_Stage, position => i, widget => child,
                revision => child.layout_input_revision,
                grid => self.prepared_grid));
          elsif child.all'tag = Guiyom.Widget.Layout.Form.Object'tag then
            self.prepared_forms.append (Form_Prepared.Candidate_Access'(null));
            self.prepared_forms(self.prepared_forms.last_index) := Form_Prepared.create;
            Form_Prepared.capture_locked
              (self.prepared_forms.last_element.all,
               Guiyom.Widget.Layout.Form.Form_Access(child), self'unchecked_access,
               allocation, constraints);
            self.prepared_containers.append
              (Container_Stage'(kind => Form_Stage, position => i, widget => child,
                revision => child.layout_input_revision,
                form => self.prepared_forms.last_element));
          else
            self.prepared_boxes.append (Box_Prepared.Candidate_Access'(null));
            self.prepared_boxes(self.prepared_boxes.last_index) := Box_Prepared.create;
            declare
              scroll_parent : constant Guiyom.Widget.Widget_Access :=
                prepared_scroll_parent_locked(self, child);
              sidebar : constant Boolean := scroll_parent = child;
              progress_page : constant Boolean :=
                progress_scroll_parent_locked(self, child) /= null;
              nested_main : constant Boolean :=
                not progress_page and then
                scroll_parent /= null and then scroll_parent /= child;
            begin
              if sidebar then
                Box_Prepared.capture_locked
                  (self.prepared_boxes.last_element.all,
                   Guiyom.Widget.Layout.Box.Box_Access(child),
                   expected_parent => self'unchecked_access,
                   boundary => self'unchecked_access,
                   orientation => Guiyom.Widget.Layout.Box.Horizontal,
                   allocation => allocation, constraints => constraints,
                   ancestor_visible => True, allow_nested_box => False,
                   allow_external_scroll => True);
              else
                Box_Prepared.capture_locked
                  (self.prepared_boxes.last_element.all,
                   Guiyom.Widget.Layout.Box.Box_Access(child),
                   self'unchecked_access,
                   (if child.all'tag = Guiyom.Widget.Layout.Row.Object'tag
                    then Guiyom.Widget.Layout.Box.Horizontal
                    else Guiyom.Widget.Layout.Box.Vertical),
                   allocation, constraints,
                   allow_menu_sidebar_scroll => nested_main,
                   allow_progress_scroll => progress_page,
                   allow_stack_scroll =>
                     capture_page_scrolls.status = Valid_Page_Scroll_Shell and then
                     capture_page_scrolls.route = Shallow_Stack_Route);
              end if;
            end;
            declare
              nested_form : Form_Prepared.Candidate_Access := null;
              nested_widget : Guiyom.Widget.Widget_Access := null;
              nested_menu : Menu_Prepared.Candidate_Access := null;
              nested_menu_widget : Guiyom.Widget.Widget_Access := null;
              nested_scroll : View_Prepared.Candidate_Access := null;
              first_index : Optional_Scroll_Index := 0;
              nested_scroll_widget : Guiyom.Widget.Widget_Access := null;
              nested_scroll_parent : Guiyom.Widget.Widget_Access := null;
              scroll_constraints : Guiyom.Measure_Constraints := constraints;
              page_scrolls : Page_Scroll_Plan renames capture_page_scrolls;
            begin
              for inner of child.children loop
                if inner.all'Tag =
                  Guiyom.Widget.Scroll_Viewport.Object'Tag
                then
                  if not sidebar_scroll_root_locked(self, child) or else
                    (not recapture_plan and then
                     self.prepared_scroll_count = Scroll_Owner_Index'Last)
                  then
                    raise Program_Error with
                      "Window: unsupported nested Scroll pair count";
                  end if;
                  nested_scroll_widget := inner;
                  nested_scroll_parent := child;
                  scroll_constraints :=
                    Box_Prepared.external_scroll_constraints
                      (self.prepared_boxes.last_element.all, inner,
                       constraints);
                  first_index := reserve_scroll_owner
                    (self, inner, child, scroll_constraints,
                     direct_row => True, parent_allocation => allocation);
                  self.prepared_scrolls(first_index).parent_constraints := constraints;
                  nested_scroll := scroll_candidate(self, first_index);
                  View_Prepared.capture_locked
                    (nested_scroll.all,
                     Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(inner),
                     self'unchecked_access,
                     nested_view_allocation(inner, child, scroll_constraints),
                     scroll_constraints, expected_parent => child);
                elsif inner.all'Tag = Guiyom.Widget.Menu_Bar.Object'Tag then
                  if self.prepared_menu_bar /= null then
                    raise Program_Error with
                      "Window nested Menu_Bar candidate already exists";
                  end if;
                  nested_menu_widget := inner;
                  self.prepared_menu_bar := Menu_Prepared.create;
                  nested_menu := self.prepared_menu_bar;
                  Menu_Prepared.capture_locked
                    (nested_menu.all,
                     Guiyom.Widget.Menu_Bar.Menu_Bar_Access(inner),
                     expected_parent => child, boundary => self'unchecked_access,
                     allocation => allocation,
                     constraints => Box_Prepared.external_menu_constraints
                       (self.prepared_boxes.last_element.all, inner),
                     defer_allocation => True);
                elsif inner.all'Tag = Guiyom.Widget.Layout.Form.Object'Tag then
                  nested_widget := inner;
                  self.prepared_forms.append
                    (Form_Prepared.Candidate_Access'(null));
                  self.prepared_forms(self.prepared_forms.last_index) :=
                    Form_Prepared.create;
                  nested_form := self.prepared_forms.last_element;
                  Form_Prepared.capture_locked
                    (nested_form.all,
                     Guiyom.Widget.Layout.Form.Form_Access(inner),
                     expected_parent => child, boundary => self'unchecked_access,
                     allocation => allocation,
                     constraints => Box_Prepared.external_form_constraints
                       (self.prepared_boxes.last_element.all, inner));
                end if;
              end loop;
              -- One exact nested sidebar or Progress/Scroll Row borrows the
              -- outer Box measurement/allocation plan, without a second root.
              if prepared_scroll_parent_locked(self, child) /= null and then
                prepared_scroll_parent_locked(self, child) /= child
              then
                if self.prepared_scrolls(1).candidate /= null then
                  raise Program_Error with
                    "Window: multiple Scroll candidates in nested root";
                end if;
                nested_scroll_parent :=
                  prepared_scroll_parent_locked(self, child);
                nested_scroll_widget := nested_scroll_parent.children(1);
                scroll_constraints :=
                  Box_Prepared.external_scroll_constraints
                    (self.prepared_boxes.last_element.all,
                     nested_scroll_widget, constraints);
                first_index := reserve_scroll_owner
                  (self, nested_scroll_widget, nested_scroll_parent,
                   scroll_constraints, parent_allocation => allocation);
                self.prepared_scrolls(first_index).parent_constraints := constraints;
                nested_scroll := scroll_candidate(self, first_index);
                View_Prepared.capture_locked
                  (nested_scroll.all,
                   Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
                     (nested_scroll_widget),
                   self'unchecked_access,
                   nested_view_allocation
                     (nested_scroll_widget, nested_scroll_parent, scroll_constraints),
                   scroll_constraints, expected_parent => nested_scroll_parent);
              end if;
              if page_scrolls.status = Invalid_Page_Scroll_Shell then
                raise Program_Error with "Window: invalid page Scroll discovery";
              end if;
              if page_scrolls.status = Valid_Page_Scroll_Shell then
                if page_scrolls.owner_base = 1 and then
                  (first_index = 0 or else nested_scroll = null or else
                   self.prepared_scrolls(first_index).parent /= page_scrolls.sidebar)
                then
                  raise Program_Error with "Window: missing page sidebar owner";
                end if;
                for position in 1 .. page_scrolls.count loop
                  declare
                    descriptor : Page_Scroll_Entry renames page_scrolls.entries(position);
                    hidden : constant Boolean := not descriptor.page.is_visible or else
                      (descriptor.kind = Framed_Stack_List and then
                       not descriptor.viewport.is_visible);
                    child_constraints : constant Guiyom.Measure_Constraints :=
                      Box_Prepared.external_scroll_constraints
                        (self.prepared_boxes.last_element.all, descriptor.viewport, constraints);
                    index : Scroll_Owner_Index;
                  begin
                    index := reserve_scroll_owner
                      (self, descriptor.viewport, descriptor.row, child_constraints,
                       measurement_only => hidden, kind => descriptor.kind,
                       parent_position => descriptor.parent_position);
                    if first_index = 0 then first_index := index; end if;
                    if index /= first_index + page_scrolls.owner_base + position - 1 then
                      raise Program_Error with "Window: noncontiguous Scroll owner range";
                    end if;
                    if descriptor.kind = Framed_Stack_List then
                      if List_Prepared.binding_complete
                        (self.prepared_scrolls(index).list_candidate.all)
                      then
                        List_Prepared.recapture_locked
                          (self.prepared_scrolls(index).list_candidate.all,
                           descriptor.row, self'unchecked_access, child_constraints,
                           observe_list_axis_locked(descriptor.viewport),
                           ancestor_visible => True);
                      else
                        List_Prepared.capture_locked
                          (self.prepared_scrolls(index).list_candidate.all,
                           Guiyom.Widget.List_View.List_View_Access(descriptor.viewport),
                           descriptor.row, self'unchecked_access, child_constraints,
                           observe_list_axis_locked(descriptor.viewport),
                           ancestor_visible => True, measurement_only => hidden);
                      end if;
                    else
                      View_Prepared.capture_locked
                        (self.prepared_scrolls(index).candidate.all,
                         Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(descriptor.viewport),
                         self'unchecked_access,
                         nested_view_allocation
                           (descriptor.viewport, descriptor.row, child_constraints,
                            measurement_only => hidden),
                         child_constraints,
                         expected_parent => descriptor.row, measurement_only => hidden,
                         parent_position => descriptor.parent_position,
                         allow_generic_content =>
                           descriptor.kind in Direct_Stack_View | Paired_Stack_View);
                    end if;
                  end;
                end loop;
              end if;
              self.prepared_containers.append
                (Container_Stage'
                  (kind => Box_Stage, position => i, widget => child,
                   revision => child.layout_input_revision,
                   box => self.prepared_boxes.last_element,
                   nested_form => nested_form, nested_form_widget => nested_widget,
                   nested_menu => nested_menu,
                   nested_menu_widget => nested_menu_widget,
                   first_scroll => first_index,
                   scroll_count => (if first_index = 0 then 0 else
                     self.prepared_scroll_count - first_index + 1)));
            end;
          end if;
        end;
      end loop;
        if recapture_plan and then reuse_cursor /= self.prepared_scroll_count then
          raise Program_Error with "Window: recaptured missing Scroll owner";
        end if;
    end capture_plan_locked;

    procedure prepare_plan is
    begin
      for item of self.prepared_labels loop
        Label_Prepared.prepare (item.all);
      end loop;
      for item of self.prepared_fields loop
        Field_Prepared.prepare (item.all);
      end loop;
      for item of self.prepared_combos loop
        Combo_Prepared.prepare (item.all);
        Combo_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_buttons loop
        Button_Prepared.prepare (item.all);
        Button_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_frames loop
        Frame_Prepared.prepare (item.all);
        Frame_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_switches loop
        Switch_Prepared.prepare (item.all);
        Switch_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_progress_bars loop
        Progress_Bar_Prepared.prepare (item.all);
        Progress_Bar_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_scroll_bars loop
        Scroll_Bar_Prepared.prepare (item.all);
        Scroll_Bar_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_images loop
        Image_Prepared.prepare (item.all);
        Image_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_image_buttons loop
        Image_Button_Prepared.prepare (item.all);
        Image_Button_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_hyperlinks loop
        Hyperlink_Prepared.prepare (item.all);
        Hyperlink_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_check_boxes loop
        Check_Box_Prepared.prepare (item.all);
        Check_Box_Prepared.set_allocation (item.all, allocation);
      end loop;
      for item of self.prepared_radio_buttons loop
        Radio_Button_Prepared.prepare (item.all);
        Radio_Button_Prepared.set_allocation (item.all, allocation);
      end loop;
      for stage of self.prepared_containers loop
        prepare_container_stage (self, stage);
      end loop;
      -- The enclosing Box/Stack computes both nested allocations. A changed
      -- child width invalidates the first candidate's typography witness:
      -- release and recapture exclusively under the same Window owner.
      for i in self.prepared_containers.first_index ..
        self.prepared_containers.last_index
      loop
        declare
          stage : constant Container_Stage := self.prepared_containers(i);
          procedure correct_scroll (index : Scroll_Owner_Index) is
            owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
            retired : View_Prepared.Candidate_Access := owner.candidate;
            rect : constant Guiyom.Rect :=
              Box_Prepared.external_scroll_allocation(stage.box.all, owner.widget);
          begin
            if index > self.prepared_scroll_count or else owner.candidate = null then
              raise Program_Error with "Window: unowned nested Scroll candidate";
            end if;
            if not View_Prepared.matches_allocation(owner.candidate.all, rect) then
              begin
                View_Prepared.settle(owner.candidate.all);
                if not View_Prepared.is_settled(owner.candidate.all) then
                  raise Program_Error with
                    "Window nested Scroll first stage did not settle";
                end if;
                -- Keep the durable identity until disposal has certainly
                -- succeeded; an ambiguous release must retain its owner slot.
                View_Prepared.dispose(retired);
                owner.candidate := null;
              exception
                when others =>
                  self.prepared_layout_quarantined := True;
                  raise;
              end;
              self.acquire(token);
              locked := True;
              if captured_root_inputs_current_locked(self) then
                owner.candidate := View_Prepared.create;
                View_Prepared.capture_locked
                  (owner.candidate.all,
                   Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(owner.widget),
                   self'unchecked_access, rect, owner.constraints,
                   expected_parent => owner.parent,
                   parent_position => owner.parent_position,
                   allow_generic_content =>
                     owner.kind in Direct_Stack_View | Paired_Stack_View);
              else
                staged_scroll_current := False;
              end if;
              unlock;
              if staged_scroll_current then
                View_Prepared.prepare_nested(owner.candidate.all);
              end if;
            end if;
            if staged_scroll_current and then
              View_Prepared.measured_viewport(owner.candidate.all) /=
                Box_Prepared.external_scroll_measurement(stage.box.all, owner.widget)
            then
              staged_scroll_current := False;
            end if;
          end correct_scroll;
        begin
          if stage.kind = Box_Stage then
            for position in 1 .. stage.scroll_count loop
              exit when not staged_scroll_current;
              declare
                index : constant Scroll_Owner_Index := stage_scroll_index(stage, position);
              begin
                if not self.prepared_scrolls(index).measurement_only then
                  if self.prepared_scrolls(index).kind = Framed_Stack_List then
                    List_Prepared.set_allocation
                      (self.prepared_scrolls(index).list_candidate.all,
                       Box_Prepared.external_scroll_allocation
                         (stage.box.all, self.prepared_scrolls(index).widget));
                  else
                    correct_scroll(index);
                  end if;
                end if;
              end;
            end loop;
          end if;
        end;
      end loop;
      if self.prepared_menu_bar /= null and then
        self.prepared_containers.is_empty
      then
        Menu_Prepared.prepare(self.prepared_menu_bar.all);
      end if;
    end prepare_plan;

    function retained_owners_current_locked
      (descendants : out Natural) return Boolean
    is
      members : aliased Prepared_Tree_Members;
    begin
      if not prepared_tree_authority_current_locked
        (self, descendants, members'Access)
      then return False; end if;
      -- After certain old-plan settlement, a descriptor may have lost its
      -- candidate's Widget hold. Never dereference that borrowed address.
      -- First find it by identity in this fresh root-owned census; only the
      -- matched current member supplies lifetime and logical read authority.
      -- Disposed View/inactive-List descriptors match a structural route ONLY:
      -- none of their old input/resource/cache authority survives settlement.
      -- Fresh capture may use a new current member at the same address; this
      -- is not a claim of old-object identity continuity. A bound List alone
      -- retains its original candidate hold and independently checked stamps.
      for index in 1 .. self.prepared_scroll_count loop
        declare
          owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
          member : Guiyom.Widget.Widget_Access := null;
        begin
          for position in 1 .. descendants loop
            if members(position) = owner.widget then
              member := members(position);
              exit;
            end if;
          end loop;
          if member = null or else member.parent /= owner.parent then
            return False;
          end if;
          owner.widget := member;
          owner.parent := member.parent;
        end;
      end loop;
      return True;
    end retained_owners_current_locked;

    function recapture_owners_current_locked
      (descendants : out Natural) return Boolean is
    begin
      if not retained_owners_current_locked(descendants) or else
        not label_root_eligible_locked(self)
      then return False; end if;
      declare
        plan : Page_Scroll_Plan;
      begin
        collect_stack_page_scrolls_locked(self, plan);
        if plan.status /= Valid_Page_Scroll_Shell or else
          self.prepared_scroll_count /= plan.count + plan.owner_base
        then return False; end if;
        if plan.owner_base = 1 and then
          (self.prepared_scrolls(1).kind /= Paired_Row_View or else
           self.prepared_scrolls(1).parent /= plan.sidebar or else
           self.prepared_scrolls(1).widget /= plan.sidebar.children(1))
        then return False; end if;
        for position in 1 .. plan.count loop
          declare
            descriptor : Page_Scroll_Entry renames plan.entries(position);
            owner : Scroll_Owner_Slot renames
              self.prepared_scrolls(position + plan.owner_base);
          begin
            if owner.kind /= descriptor.kind or else
              owner.widget /= descriptor.viewport or else owner.parent /= descriptor.row or else
              owner.parent_position /= descriptor.parent_position or else
              owner.measurement_only /=
                (not descriptor.page.is_visible or else
                 (descriptor.kind = Framed_Stack_List and then not descriptor.viewport.is_visible))
            then return False; end if;
          end;
        end loop;
      end;
      return True;
    end recapture_owners_current_locked;

    procedure prepare_list_rows is
      descendants : Natural;
      have_active_list : Boolean := False;
    begin
      for index in 1 .. self.prepared_scroll_count loop
        if self.prepared_scrolls(index).kind = Framed_Stack_List and then
          not self.prepared_scrolls(index).measurement_only
        then have_active_list := True; end if;
      end loop;
      if not have_active_list or else not staged_scroll_current then return; end if;
      self.acquire(token);
      locked := True;
      staged_scroll_current := captured_root_inputs_current_locked(self) and then
        retained_owners_current_locked(descendants);
      for index in 1 .. self.prepared_scroll_count loop
        exit when not staged_scroll_current;
        declare
          owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
        begin
          if owner.kind = Framed_Stack_List and then not owner.measurement_only then
            if observe_list_axis_locked(owner.widget) /=
              List_Prepared.expected_axis(owner.list_candidate.all)
            then staged_scroll_current := False; exit; end if;
            -- Count existing/surplus/hidden rows in the one root budget before
            -- authorizing adapter creation. Every callback returns to a fresh
            -- full metadata proof; no old topology/candidate validates itself.
            List_Prepared.begin_preflight_locked
              (owner.list_candidate.all, MAX_PREPARED_NODES - descendants);
            for step in 1 .. 2 * MAX_PREPARED_NODES + 2 loop
              declare
                operation : constant List_Prepared.Operation_Kind :=
                  List_Prepared.next_operation_locked(owner.list_candidate.all);
              begin
                exit when operation = List_Prepared.Finished;
                -- A previous callback may have added unrelated root nodes.
                -- Recheck the fresh whole-tree count BEFORE create_widget,
                -- not only before adoption of its returned row.
                if operation = List_Prepared.Create_Row and then
                  descendants = MAX_PREPARED_NODES
                then staged_scroll_current := False; exit; end if;
              end;
              unlock;
              List_Prepared.perform_operation(owner.list_candidate.all);
              self.acquire(token);
              locked := True;
              staged_scroll_current := retained_owners_current_locked(descendants);
              exit when not staged_scroll_current;
              List_Prepared.finish_operation_locked
                (owner.list_candidate.all, staged_scroll_current);
              exit when not staged_scroll_current;
              if List_Prepared.has_pending_adoption(owner.list_candidate.all) then
                if descendants = MAX_PREPARED_NODES then
                  staged_scroll_current := False;
                  exit;
                end if;
                List_Prepared.adopt_pending_row_locked(owner.list_candidate.all);
                staged_scroll_current := retained_owners_current_locked(descendants);
                exit when not staged_scroll_current;
              end if;
            end loop;
            if staged_scroll_current and then not
              List_Prepared.binding_complete(owner.list_candidate.all)
            then
              raise Program_Error with "Window: List preflight exceeded bounded steps";
            end if;
          end if;
        end;
      end loop;
      if staged_scroll_current then
        staged_scroll_current := recapture_owners_current_locked(descendants);
      end if;
      unlock;
      if not staged_scroll_current then return; end if;
      -- Keep the bound List in its existing durable slot; all old outer and
      -- View plans must settle certainly before the only fresh root capture.
      settle_prepared_labels(self, preserve_bound_lists => True);
      self.acquire(token);
      locked := True;
      staged_scroll_current := recapture_owners_current_locked(descendants);
      if staged_scroll_current then
        recapture_plan := True;
        reuse_cursor := 0;
        capture_plan_locked;
      end if;
      unlock;
      if not staged_scroll_current then return; end if;
      prepare_plan;
      self.acquire(token);
      locked := True;
      staged_scroll_current := staged_scroll_current and then
        captured_root_inputs_current_locked(self) and then
        retained_owners_current_locked(descendants);
      if staged_scroll_current then
        for index in 1 .. self.prepared_scroll_count loop
          declare
            owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
          begin
            if owner.kind = Framed_Stack_List and then not owner.measurement_only then
              if not List_Prepared.capture_rows_locked
                (owner.list_candidate.all, observe_list_axis_locked(owner.widget))
              then staged_scroll_current := False; exit; end if;
            end if;
          end;
        end loop;
      end if;
      unlock;
      if staged_scroll_current then
        for index in 1 .. self.prepared_scroll_count loop
          declare
            owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
          begin
            if owner.kind = Framed_Stack_List and then not owner.measurement_only then
              List_Prepared.prepare_rows(owner.list_candidate.all);
            end if;
          end;
        end loop;
      end if;
    end prepare_list_rows;
  begin
    prepared := False;
    deferred := False;
    -- A recursive acquire/release would leave the caller's LCBS held. Never
    -- enter provider preparation from that enclosing authority frame.
    if self.lock_owner = Ada.Task_Identification.Current_Task then
      deferred := True;
      return;
    end if;
    self.acquire (token);
    locked := True;
    if self.destroy_requested or else self.prepared_layout_busy then
      deferred := True;
      unlock;
      return;
    end if;
    if self.prepared_layout_quarantined then
      raise Program_Error with "Window prepared layout ownership is quarantined";
    end if;
    previous_prepared := self.prepared_paint_required;
    self.prepared_paint_required := False;
    self.prepared_paint_deferred := False;
    if not self.is_paint_pending or else not self.is_realized or else
      self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
      not Guiyom.Protocol.Window_Control.is_renderable (self.surface_configuration)
    then
      -- A formerly prepared tree explicitly rebuilds through legacy measure
      -- when admission closes, even after a paint-only invalidation.
      if previous_prepared then self.is_layout_pending := True; end if;
      unlock;
      return;
    end if;
    if not self.is_layout_pending and then prepared_root_current_locked (self) then
      self.prepared_layout_busy := True;
      admitted := True;
      self.prepared_paint_required := True;
      prepared := True;
      Guiyom.Render_Commands.swap
        (self.cached_batch, self.prepared_retired_batch);
      self.prepared_retired_batch_pending := True;
      unlock;
      settle_prepared_batch (self);
      return;
    end if;
    -- The warm cache check already validates the whole root topology and
    -- provenance under this exact Window LCBS.  Avoid traversing every
    -- child again before that same cache check; a miss still requires full
    -- admission before any candidate is captured or Provider work begins.
    if not label_root_eligible_locked (self) then
      if previous_prepared then self.is_layout_pending := True; end if;
      unlock;
      return;
    end if;
    seed_geometry := prepared_root_current_locked(self, geometry_only => True);
    self.prepared_geometry_seed_valid := False;
    size := self.surface_configuration.logical_client_size.value;
    if size.width > Guiyom.Extent(Integer'last) or else
      size.height > Guiyom.Extent(Integer'last)
    then
      raise Program_Error with "Window prepared allocation exceeds layout range";
    end if;
    allocation := (0, 0, Guiyom.Coord(size.width), Guiyom.Coord(size.height));
    constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit(size.width)),
       vertical => (minimum => 0, maximum => Guiyom.finite_limit(size.height)));
    self.prepared_layout_busy := True;
    admitted := True;
    prepared := True;
    self.prepared_paint_required := True;
    -- Retire the old batch once; a bounded second capture does not swap it back.
    Guiyom.Render_Commands.swap(self.cached_batch, self.prepared_retired_batch);
    self.prepared_retired_batch_pending := True;
    capture_plan_locked;
    if seed_geometry then
      -- Axis mutation does not require root LCBS. Bind EVERY fresh captured
      -- axis to the published non-offset witness proved before capture.
      -- Capture does not modify these Widget-owned publication caches.
      for index in 1 .. self.prepared_scroll_count loop
        declare
          owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
        begin
          if owner.kind = Framed_Stack_List then
            seed_geometry := geometry_matches
              (List_Prepared.expected_axis(owner.list_candidate.all),
               List_Prepared.cached_axis_locked
                 (Guiyom.Widget.List_View.List_View_Access(owner.widget)));
          else
            declare
              captured : constant Scroll_Prepared.Pair_Observation :=
                View_Prepared.expected_axes(owner.candidate.all);
              published : constant Scroll_Prepared.Pair_Observation :=
                View_Prepared.cached_axes_locked
                  (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(owner.widget));
            begin
              seed_geometry :=
                geometry_matches(captured.horizontal, published.horizontal) and then
                geometry_matches(captured.vertical, published.vertical);
            end;
          end if;
          exit when not seed_geometry;
        end;
      end loop;
    end if;
    if seed_geometry then
      declare
        active_list : Boolean := False;
      begin
        for index in 1 .. self.prepared_scroll_count loop
          declare
            owner : Scroll_Owner_Slot renames self.prepared_scrolls(index);
          begin
            if owner.kind = Framed_Stack_List and then not owner.measurement_only then
              List_Prepared.set_allocation
                (owner.list_candidate.all, owner.widget.get_geometry);
              active_list := True;
            end if;
          end;
        end loop;
        seed_geometry := active_list;
      end;
    end if;
    unlock;
    settle_prepared_batch(self);
    if not seed_geometry then prepare_plan; end if;
    prepare_list_rows;
    self.acquire (token);
    locked := True;
    current := staged_scroll_current and then
      captured_root_inputs_current_locked (self);
    if current then
      for item of self.prepared_labels loop
        if not Label_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
    end if;
    if current then
      for item of self.prepared_fields loop
        if not Field_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
    end if;
    if current then
      for item of self.prepared_combos loop
        if not Combo_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_buttons loop
        if not Button_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_frames loop
        if not Frame_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_switches loop
        if not Switch_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_progress_bars loop
        if not Progress_Bar_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_scroll_bars loop
        if not Scroll_Bar_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_images loop
        if not Image_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_image_buttons loop
        if not Image_Button_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_hyperlinks loop
        if not Hyperlink_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_check_boxes loop
        if not Check_Box_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
      for item of self.prepared_radio_buttons loop
        if not Radio_Button_Prepared.is_current_locked (item.all) then
          current := False;
          exit;
        end if;
      end loop;
    end if;
    if current then
      for stage of self.prepared_containers loop
        if not container_stage_current_locked (self, stage) then
          current := False;
          exit;
        end if;
      end loop;
    end if;
    if current and then self.prepared_menu_bar /= null then
      current := Menu_Prepared.is_current_locked(self.prepared_menu_bar.all);
    end if;
    if current and then self.prepared_scroll_count /= 0 then
      if self.prepared_scroll_count = 1 and then
        self.prepared_scrolls(1).kind = Standalone_View and then
        Natural(self.children.length) = 1 and then
        self.children(1).all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag and then
        self.prepared_scrolls(1).widget = self.children(1)
      then
        -- The direct standalone Viewport retains its existing Pair_Guard path.
        declare
          guard : Scroll_Prepared.Pair_Guard;
          view : constant
            Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
              Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
                (self.children(1));
        begin
          Scroll_Prepared.acquire_pair
            (view.get_horizontal_scroll_context.all,
             view.get_vertical_scroll_context.all, guard);
          if View_Prepared.can_publish_pair(self.prepared_scrolls(1).candidate.all, guard) then
            publication_started := True;
            View_Prepared.publish_locked(self.prepared_scrolls(1).candidate.all, guard);
            publish_prepared_root_locked (self, size, allocation);
          else
            current := False;
          end if;
          Scroll_Prepared.release_pair(guard);
        end;
      else
        publish_nested_scroll_batch;
      end if;
    end if;
    if current and then self.prepared_scroll_count = 0 then
      -- This is a single Window-owned commit, just like the paired Scroll
      -- branch. Unexpected failure after its first child write is uncertain
      -- publication, not a preflight rejection that may be retried.
      publication_started := True;
      for item of self.prepared_fields loop
        Field_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_combos loop
        Combo_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_buttons loop
        Button_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_frames loop
        Frame_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_switches loop
        Switch_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_progress_bars loop
        Progress_Bar_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_scroll_bars loop
        Scroll_Bar_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_images loop
        Image_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_image_buttons loop
        Image_Button_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_hyperlinks loop
        Hyperlink_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_check_boxes loop
        Check_Box_Prepared.publish_locked (item.all);
      end loop;
      for item of self.prepared_radio_buttons loop
        Radio_Button_Prepared.publish_locked (item.all);
      end loop;
      for stage of self.prepared_containers loop
        publish_unpaired_container_stage_locked (stage);
      end loop;
      if self.prepared_menu_bar /= null and then
        self.prepared_containers.is_empty
      then
        Menu_Prepared.publish_locked(self.prepared_menu_bar.all);
      end if;
      for item of self.prepared_labels loop
        Label_Prepared.publish_locked (item.all);
      end loop;
      publish_prepared_root_locked (self, size, allocation);
    elsif not current then
      -- A failed seeded attempt cannot select the same seed again.
      self.prepared_geometry_seed_valid := False;
      self.is_layout_pending := True;
      self.prepared_paint_deferred := True;
      deferred := True;
    end if;
    -- All successful publication routes share this captured geometry witness.
    if current then
      self.prepared_geometry_seed_valid :=
        self.geometry_revision /= Interfaces.Unsigned_64'Last and then
        self.geometry_revision = self.prepared_geometry_revision;
    end if;
    unlock;
    if current then
      for item of self.prepared_fields loop
        Field_Prepared.complete_publication (item.all);
      end loop;
      for stage of self.prepared_containers loop
        complete_container_stage (self, stage);
      end loop;
    end if;
    settlement_attempted := True;
    settle_prepared_labels (self);
  exception
    when failure : others =>
      self.prepared_geometry_seed_valid := False;
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        if locked then
          begin unlock; exception when others => null; end;
        end if;
        if publication_started then
          -- A failed partial Widget commit is uncertain for direct children
          -- just as it is for the Scroll/Widget pair. Do not settle acquired
          -- publication resources and then retry as ordinary stale work.
          self.prepared_layout_quarantined := True;
        end if;
        if admitted and then not boundary_uncertain and then
          not publication_started and then
          not self.prepared_layout_quarantined
        then
          if not self.prepared_retired_batch_attempted then
            begin settle_prepared_batch (self); exception when others => null; end;
          end if;
          if not settlement_attempted then
            settlement_attempted := True;
            begin settle_prepared_labels (self); exception when others => null; end;
          end if;
          begin
            self.acquire (token);
            locked := True;
            self.prepared_layout_busy := False;
            self.is_layout_pending := True;
            unlock;
          exception
            when others =>
              self.prepared_layout_quarantined := True;
          end;
        elsif admitted then
          self.prepared_layout_quarantined := True;
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end prepare_label_root_layout;

  procedure finish_prepared_layout (self : in out Object) is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    self.prepared_layout_busy := False;
    Guiyom.Widget.release (token);
  end finish_prepared_layout;

  procedure rearm_prepared_layout (self : in out Object) is
    accepted : Boolean;
  begin
    if not self.destroy_requested and then self.context /= null and then
      self.identity /= Guiyom.NULL_WINDOW_IDENTITY
    then
      accepted := Guiyom.Session.Widget_Bridge.request_window_visual_opportunity
        (self.context.all, self.identity);
      if not accepted then
        raise Program_Error with "Window prepared layout lost visual readiness";
      end if;
    end if;
  end rearm_prepared_layout;

  procedure resolve_pending_layout
    (self : in out Object;
     size : Guiyom.Size)
  is
    -- Observed size is the exact root allocation. Window.on_measure loosens
    -- these constraints before measuring direct children.
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal =>
         (minimum => size.width,
          maximum => Guiyom.finite_limit (size.width)),
       vertical =>
         (minimum => size.height,
          maximum => Guiyom.finite_limit (size.height)));
    allocated_rect : constant Guiyom.Rect :=
      (x      => 0,
       y      => 0,
       width  => Guiyom.Coord(size.width),
       height => Guiyom.Coord(size.height));
  begin
    if not self.is_layout_pending then
      return;
    end if;

    -- Consume only the request admitted before these virtual hooks. A newer
    -- invalidation remains pending, and a failed pass restores this obligation.
    self.is_layout_pending := False;
    begin
      self.measure (constraints);
      self.arrange (allocated_rect);
    exception
      when others =>
        self.is_layout_pending := True;
        raise;
    end;
  end resolve_pending_layout;

  procedure begin_paint_attempt_locked (self : in out Object) is
  begin
    -- Invalidations already coalesced before this snapshot are consumed by the
    -- current paint.  Only invalidations arriving after this point need rearm.
    self.paint_rearm_pending := False;
  end begin_paint_attempt_locked;

  procedure complete_submitted_paint_locked
    (self                   : in out Object;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     reschedule_paint       : out Boolean) is
  begin
    reschedule_paint :=
      self.paint_rearm_pending or else
      self.surface_configuration.revision /= configuration_revision;

    if not reschedule_paint then
      self.dirty_rect := (0, 0, 0, 0);
    end if;
    self.paint_rearm_pending := False;
    self.is_paint_pending    := False;
  end complete_submitted_paint_locked;

  procedure on_paint (self : in out Object)
  is
    use Guiyom.Render_Commands;

    package Snapshot_Vectors is new Ada.Containers.Vectors
      (Index_Type   => Positive,
       Element_Type => Overlay_Entry);

    snapshot : Snapshot_Vectors.Vector;

    job           : Guiyom.Renderer.Render_Job;
    observed_size : Guiyom.Size;
    render_target : Guiyom.Physical_Size;
    configuration : Guiyom.Protocol.Window_Control.Surface_Configuration;
    lock_token    : Guiyom.Widget.Lock_Token;
    reschedule_paint : Boolean := False;
    strict_paint_suppressed : Boolean := False;
    submitted        : Boolean;
    paint_pane : Guiyom.Widget.Widget_Access := null;
    paint_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    paint_layout : Interfaces.Unsigned_64 := 0;
    paint_theme : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    paint_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
    compact_stale : Boolean := False;
    compact_rearm : Boolean := False;
    cancel_context   : Guiyom.Session.Context_Access := null;
    cancel_handle    : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
  begin
    self.acquire (lock_token);
    if not self.is_paint_pending then
      Guiyom.Widget.release (lock_token);
      return;
    end if;
    if self.prepared_paint_required and then
      (self.is_layout_pending or else not prepared_root_current_locked (self))
    then
      self.is_layout_pending := True;
      self.prepared_paint_deferred := True;
      Guiyom.Widget.release (lock_token);
      return;
    end if;
    begin_paint_attempt_locked (self);

    begin
      enter_overlay_traversal (self);

      configuration := self.surface_configuration;

      if not self.is_realized or else
         not Guiyom.Protocol.Window_Control.is_renderable (configuration)
      then
        cancel_context           := self.context;
        cancel_handle            := self.handle;
        self.paint_rearm_pending := False;
        self.is_paint_pending    := False;
        begin
          leave_overlay_traversal (self);
        exception
          when others =>
            Guiyom.Widget.release (lock_token);
            raise;
        end;
        Guiyom.Widget.release (lock_token);
        drain_overlay_cleanups (self);

        if cancel_context /= null and then
           cancel_handle /= Guiyom.NULL_WINDOW_HANDLE
        then
          Guiyom.Session.Widget_Bridge.cancel_deferred_render
            (cancel_context.all, cancel_handle);
        end if;
        return;
      end if;

      observed_size := configuration.logical_client_size.value;
      render_target := configuration.physical_render_size.value;

      if observed_size.width > Guiyom.Extent(Integer'last) or else
         observed_size.height > Guiyom.Extent(Integer'last)
      then
        raise Program_Error with
          "Guiyom.Widget.Window: observed size exceeds layout range";
      elsif render_target.width >
              Guiyom.Physical_Extent(Integer'last) or else
            render_target.height >
              Guiyom.Physical_Extent(Integer'last)
      then
        raise Program_Error with
          "Guiyom.Widget.Window: render target exceeds render-job range";
      end if;

      resolve_pending_layout (self, observed_size);
      strict_paint_suppressed :=
        self.strict_panes and then not strict_root_current_locked (self);
      if strict_paint_suppressed then
        if self.strict_hide_pending or else self.strict_suffix_pending /= 0 then
          -- A stable unfit layout has one outside-LCBS Hide obligation.
          self.paint_rearm_pending := False;
          self.is_paint_pending := False;
        else
          -- A virtual hook invalidated this pass. Preserve the newer demand;
          -- never paint or clear its request using the stale measurement.
          self.is_layout_pending := True;
          self.prepared_paint_deferred := True;
        end if;
      else
      clear (self.cached_batch);
      if self.compact_panes then
        paint_pane := presented_strict_pane_locked(self);
        paint_control := self.control_revision;
        paint_layout := self.layout_input_revision;
        paint_theme := self.theme_revision;
        paint_publication := self.popup_publication_revision;
      end if;
      self.draw (self.cached_batch);
      if not self.compact_panes or else paint_pane = self.strict_root then
        self.draw_visible_children (self.cached_batch);
      end if;

      for item of self.overlays loop
        if item.active and then
           item.widget /= null and then
           item.widget.is_visible and then
           (not self.compact_panes or else item.widget = paint_pane)
        then
          snapshot.append (item);
        end if;
      end loop;

      job.target_handle          := self.handle;
      job.target_width           := Integer(render_target.width);
      job.target_height          := Integer(render_target.height);
      job.configuration_revision := configuration.revision;

      Guiyom.Render_Commands.swap (job.batch, self.cached_batch);
      end if;

    exception
      when others =>
        begin
          leave_overlay_traversal (self);
        exception
          when others =>
            Guiyom.Widget.release (lock_token);
            raise;
        end;
        Guiyom.Widget.release (lock_token);
        drain_overlay_cleanups (self);
        raise;
    end;

    if strict_paint_suppressed then
      -- Settle traversal and lock ownership outside the paint exception scope.
      -- Cleanup failures cannot re-enter that scope and release either twice.
      begin
        leave_overlay_traversal (self);
      exception
        when others => Guiyom.Widget.release (lock_token); raise;
      end;
      Guiyom.Widget.release (lock_token);
      drain_overlay_cleanups (self);
      return;
    end if;
    Guiyom.Widget.release (lock_token);

    begin
      for item of snapshot loop
        job.batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action => Guiyom.Render_Commands.Save));

        job.batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action => Guiyom.Render_Commands.Translate,
              tx     => item.x,
              ty     => item.y));

        item.widget.draw (job.batch);

        job.batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action => Guiyom.Render_Commands.Restore));
      end loop;
    exception
      when others =>
        self.acquire (lock_token);
        begin
          leave_overlay_traversal (self);
        exception
          when others =>
            Guiyom.Widget.release (lock_token);
            raise;
        end;
        Guiyom.Widget.release (lock_token);
        drain_overlay_cleanups (self);
        raise;
    end;

    self.acquire (lock_token);
    begin
      leave_overlay_traversal (self);
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);
    drain_overlay_cleanups (self);
    -- Cleanup may invoke application code and replace the presented pane.
    -- Qualify the completed batch only after that callback boundary.
    -- This is submission admission, not cancellation of an admitted batch.
    -- A later API mutation rearms the existing Window paint obligation;
    -- Session serializes visual callbacks, so its successor batch follows
    -- this one. Render_Job's configuration stamp is not a popup stamp.
    if self.compact_panes then
    self.acquire(lock_token);
    begin
      if self.compact_panes then
        compact_stale := not self.is_visible or else
          self.control_revision /= paint_control or else
          self.layout_input_revision /= paint_layout or else
          self.theme_revision /= paint_theme or else
          self.surface_configuration.revision /= configuration.revision or else
          self.popup_publication_revision /= paint_publication or else
          presented_strict_pane_locked(self) /= paint_pane or else
          not strict_root_current_locked(self);
        if compact_stale then
          -- The current targeted opportunity has been consumed. Hidden work
          -- suspends paint (not dirty geometry); a later Show creates a fresh
          -- obligation. Visible stale work needs an explicit new opportunity,
          -- not repaint's already-pending coalescing path.
          compact_rearm := self.is_visible;
          self.is_paint_pending := compact_rearm;
          self.paint_rearm_pending := compact_rearm;
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release(lock_token); raise;
    end;
    Guiyom.Widget.release(lock_token);
    end if;
    if compact_stale then
      clear(job.batch);
      if compact_rearm then rearm_prepared_layout(self); end if;
      return;
    end if;

    if self.context /= null then
      Guiyom.Session.Widget_Bridge.submit_render (self.context.all, job, submitted);

      self.acquire (lock_token);
      begin
        Guiyom.Render_Commands.swap (self.cached_batch, job.batch);
        if submitted then
          complete_submitted_paint_locked
            (self, job.configuration_revision, reschedule_paint);
        end if;
      exception
        when others =>
          Guiyom.Widget.release (lock_token);
          raise;
      end;
      Guiyom.Widget.release (lock_token);

      if reschedule_paint then
        self.repaint;
      end if;
    else
      self.acquire (lock_token);
      begin
        self.dirty_rect          := (0, 0, 0, 0);
        self.paint_rearm_pending := False;
        self.is_paint_pending    := False;
      exception
        when others =>
          Guiyom.Widget.release (lock_token);
          raise;
      end;
      Guiyom.Widget.release (lock_token);
    end if;

  end on_paint;

  procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    batch.commands.append (Guiyom.Render_Commands.Command'
                             (action      => Guiyom.Render_Commands.Clear,
                              clear_color => self.get_theme.palette.Background));

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action => Guiyom.Render_Commands.Scale,
          scales => self.get_scales));
  end on_draw;

  function route_generated_text
    (self : in out Object;
     text : String) return Boolean
  is
    target   : Guiyom.Widget.Widget_Access := null;
    token    : Guiyom.Widget.Lock_Token;
    accepted : Boolean := False;
  begin
    if text'length = 0 then
      return False;
    end if;

    self.acquire (token);
    begin
      if self.is_focused then
        target := self.focus.get_focused_widget;
        if target /= null and then not compact_target_current_locked(self, target) then
          Guiyom.Widget.release_live(target);
          target := null;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if target = null then
      return False;
    end if;

    begin
      if target.generated_text_handler /= null then
        accepted := target.generated_text_handler (target, text);
      end if;
    exception
      when others =>
        Guiyom.Widget.release_live (target);
        raise;
    end;
    Guiyom.Widget.release_live (target);
    return accepted;
  end route_generated_text;

  function capture_text_target
    (self              : in out Object;
     target_generation : out Guiyom.Display.Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status
  is
    target : Guiyom.Widget.Widget_Access := null;
    token  : Guiyom.Widget.Lock_Token;
    status : Guiyom.Text_Input.Status := Guiyom.Text_Input.Stale_Activation;
  begin
    target_generation := Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
    snapshot          := (others => <>);

    self.acquire (token);
    begin
      if self.is_focused then
        self.focus.capture_focused_widget (target, target_generation);
        if target /= null and then not compact_target_current_locked(self, target) then
          Guiyom.Widget.release_live(target);
          target := null;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if target = null then
      target_generation := Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
      return status;
    end if;

    begin
      if target.text_snapshot_handler /= null then
        target.text_snapshot_handler (target, snapshot, status);
      end if;
    exception
      when others =>
        Guiyom.Widget.release_live (target);
        raise;
    end;
    Guiyom.Widget.release_live (target);

    if status /= Guiyom.Text_Input.Applied then
      target_generation := Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
      snapshot          := (others => <>);
      return status;
    end if;

    if snapshot.revision = Guiyom.Text_Input.NO_REVISION or else
       snapshot.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION or else
       not Guiyom.Text_Input.snapshot_mapping_valid (snapshot)
    then
      raise Program_Error with
        "Guiyom.Widget.Window_Impl: accepted text snapshot violates contract";
    end if;
    return Guiyom.Text_Input.Applied;
  end capture_text_target;

  function apply_text_transaction
    (self              : in out Object;
     target_generation : Guiyom.Display.Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status
  is
    target : Guiyom.Widget.Widget_Access := null;
    current_generation : Guiyom.Display.Native_Text_Target_Token :=
      Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
    token  : Guiyom.Widget.Lock_Token;
    status : Guiyom.Text_Input.Status := Guiyom.Text_Input.Stale_Activation;
  begin
    if target_generation = Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN then
      return Guiyom.Text_Input.Stale_Activation;
    end if;

    self.acquire (token);
    begin
      if self.is_focused then
        self.focus.capture_focused_widget (target, current_generation);
        if target /= null and then not compact_target_current_locked(self, target) then
          Guiyom.Widget.release_live(target);
          target := null;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if target = null or else current_generation /= target_generation then
      if target /= null then
        Guiyom.Widget.release_live (target);
      end if;
      return Guiyom.Text_Input.Stale_Activation;
    end if;

    begin
      if target.text_transaction_handler /= null then
        target.text_transaction_handler (target, transaction, status);
      end if;
    exception
      when others =>
        Guiyom.Widget.release_live (target);
        raise;
    end;
    Guiyom.Widget.release_live (target);
    return status;
  end apply_text_transaction;

  procedure release_dnd_widget
    (widget : in out Guiyom.Widget.Widget_Access)
  is
    owned : constant Guiyom.Widget.Widget_Access := widget;
  begin
    widget := null;
    if owned /= null then
      Guiyom.Widget.release_live (owned);
    end if;
  end release_dnd_widget;

  function dnd_widget_on_boundary_locked
    (self : Ref; widget : Guiyom.Widget.Widget_Access) return Boolean
  is
    shared : Boolean;
  begin
    if widget = null then
      return False;
    end if;
    widget.boundary_publication_mutex.lock;
    shared := not widget.is_lock_boundary and then
      widget.cached_lock_target = as_widget (self) and then
      Guiyom.Boundary_Lifetime."="
        (widget.cached_lock_generation,
         Guiyom.Boundary_Lifetime.current_generation
           (self.boundary_lifetime, self.all'address));
    widget.boundary_publication_mutex.unlock;
    return shared;
  end dnd_widget_on_boundary_locked;

  -- Window LCBS protects the ordinary captured route. A nested Window is a
  -- separate DnD owner and is never traversed under this Window's boundary.
  function dnd_capture_source_locked
    (self : Ref; context : Guiyom.Widget.Pointer_Context;
     source_claim : out Pointer_Capture.Claim)
  return Guiyom.Widget.Widget_Access
  is
    current : Guiyom.Widget.Widget_Access := as_widget (self);
    child : Guiyom.Widget.Widget_Access;
    expected : Pointer_Capture.Claim := context.claim;
    local_context : Guiyom.Widget.Pointer_Context;
  begin
    source_claim := Pointer_Capture.NO_CLAIM;
    if self.destroy_requested or else
       context.mode not in Press_Action | Held_Motion or else
       not pointer_context_current_locked (self.all, context)
    then
      return null;
    end if;
    loop
      local_context := (target => current, claim => expected,
                        mode => Held_Motion, others => <>);
      if current.reclaim_requested or else
         not pointer_context_current_locked (current.all, local_context)
      then
        return null;
      end if;
      child := current.captured_widget;
      if child = null then
        if current = as_widget (self) then
          return null;
        end if;
        source_claim := expected;
        return current;
      end if;
      if current.captured_owner_claim /= expected or else
         not dnd_widget_on_boundary_locked (self, child) or else
         child.parent /= current or else not has_child_locked (current.all, child)
      then
        return null;
      end if;
      expected := current.captured_pointer_claim;
      current := child;
    end loop;
  end dnd_capture_source_locked;

  function dnd_context_current_locked
    (self : Ref; generation : Interfaces.Unsigned_64;
     context : Guiyom.Widget.Pointer_Context) return Boolean
  is
    source : constant Guiyom.Widget.Widget_Access := self.dnd_source;
  begin
    if generation = 0 or else self.destroy_requested or else
       not self.dnd_active or else
       self.dnd_generation /= generation or else
       self.dnd_root_claim /= context.claim or else
       context.mode not in Held_Motion | Completed_Release or else
       not pointer_context_current_locked (self.all, context) or else
       not dnd_widget_on_boundary_locked (self, source) or else
       source.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       source.reclaim_requested or else not source.enabled or else not source.is_visible
    then
      return False;
    end if;
    if context.mode = Completed_Release then
      -- Ordinary release records an exact completion witness. Administrative
      -- retirement revokes it even when the numeric epoch cannot advance.
      return Pointer_Capture.completed_locked
        (source.pointer_authority, self.dnd_source_claim);
    end if;
    return Pointer_Capture.held_locked
      (source.pointer_authority, self.dnd_source_claim);
  end dnd_context_current_locked;

  function dnd_leaf_at_retained
    (self : Ref; x, y : Guiyom.Coord) return Guiyom.Widget.Widget_Access
  is
    current : Guiyom.Widget.Widget_Access := as_widget (self);
    current_hold : Guiyom.Widget.Widget_Access := null;
    next : Guiyom.Widget.Widget_Access := null;
    local_x : Guiyom.Coord := x;
    local_y : Guiyom.Coord := y;
    geom : Guiyom.Rect;
  begin
    loop
      next := current.find_child_at_retained (local_x, local_y);
      exit when next = null;
      geom := next.get_geometry;
      local_x := local_x - geom.x;
      local_y := local_y - geom.y;
      release_dnd_widget (current_hold);
      current := next;
      current_hold := next;
      next := null;
    end loop;
    declare
      result : constant Guiyom.Widget.Widget_Access := current_hold;
    begin
      current_hold := null;
      return result;
    end;
  exception
    when failure : others =>
      declare
        first_error : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        begin
          release_dnd_widget (next);
        exception
          when others => null;
        end;
        begin
          release_dnd_widget (current_hold);
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end;
  end dnd_leaf_at_retained;

  function dnd_participant_is_enabled
    (widget : Guiyom.Widget.Widget_Access) return Boolean
  is
    admission : Guiyom.Widget.Widget_Access := null;
    enabled : Boolean;
  begin
    if widget = null or else not Guiyom.Widget.retain_live (widget) then
      return False;
    end if;
    admission := widget;
    enabled := admission.is_enabled;
    release_dnd_widget (admission);
    return enabled;
  exception
    when failure : others =>
      declare
        first_error : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        begin
          release_dnd_widget (admission);
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end;
  end dnd_participant_is_enabled;

  procedure take_dnd_target_if_current
    (self       : Ref;
     generation : Interfaces.Unsigned_64;
     target     : Guiyom.Widget.Widget_Access;
     removed    : out Guiyom.Widget.Widget_Access)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    removed := null;
    self.acquire (token);
    begin
      if self.dnd_active and then
         self.dnd_generation = generation and then
         self.dnd_target = target
      then
        removed         := self.dnd_target;
        self.dnd_target := null;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end take_dnd_target_if_current;

  procedure notify_dnd_target_leave
    (target : Guiyom.Widget.Widget_Access)
  is
    admission : Guiyom.Widget.Widget_Access := null;
  begin
    if target = null or else not Guiyom.Widget.retain_live (target) then
      return;
    end if;
    admission := target;
    admission.on_drag_leave;
    release_dnd_widget (admission);
  exception
    when failure : others =>
      declare
        first_error : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        begin
          release_dnd_widget (admission);
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end;
  end notify_dnd_target_leave;

  procedure retire_dnd
    (self                : Ref;
     result              : Guiyom.DnD.Terminal_Result;
     notify_source       : Boolean;
     notify_target       : Boolean := True;
     expected_generation : Interfaces.Unsigned_64 := 0)
  is
    source : Guiyom.Widget.Widget_Access := null;
    target : Guiyom.Widget.Widget_Access := null;
    source_admission : Guiyom.Widget.Widget_Access := null;
    token : Guiyom.Widget.Lock_Token;

    procedure cleanup is
      first_error : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure release_one (owned : in out Guiyom.Widget.Widget_Access) is
      begin
        release_dnd_widget (owned);
      exception
        when failure : others =>
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_error, failure);
            failed := True;
          end if;
      end release_one;
    begin
      release_one (source_admission);
      release_one (target);
      release_one (source);
      if failed then
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end if;
    end cleanup;
  begin
    self.acquire (token);
    begin
      if self.dnd_active and then
         (expected_generation = 0 or else
          self.dnd_generation = expected_generation)
      then
        source := self.dnd_source;
        target := self.dnd_target;
        self.dnd_active := False;
        self.dnd_source := null;
        self.dnd_root_claim := Pointer_Capture.NO_CLAIM;
        self.dnd_source_claim := Pointer_Capture.NO_CLAIM;
        self.dnd_target := null;
        self.dnd_offer := Guiyom.DnD.EMPTY_OFFER;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if notify_target and then target /= null then
      notify_dnd_target_leave (target);
    end if;
    if notify_source and then source /= null and then
       Guiyom.Widget.retain_live (source)
    then
      source_admission := source;
      source_admission.on_drag_finished (result);
      release_dnd_widget (source_admission);
    end if;
    cleanup;
  exception
    when failure : others =>
      declare
        first_error : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end;
  end retire_dnd;

  procedure maybe_start_dnd
    (self : Ref; ev : access constant Guiyom.Events.Event;
     context : Guiyom.Widget.Pointer_Context)
  is
    candidate : Guiyom.Widget.Widget_Access := null;
    verification : Guiyom.Widget.Widget_Access;
    source_claim, verified_claim : Pointer_Capture.Claim;
    offer : Guiyom.DnD.Offer := Guiyom.DnD.EMPTY_OFFER;
    baseline : Interfaces.Unsigned_64 := 0;
    token : Guiyom.Widget.Lock_Token;
  begin
    if ev.kind /= Guiyom.Events.Mouse_Button_Press or else
       ev.button.which /= Guiyom.Events.Left or else context.mode /= Press_Action
    then
      return;
    end if;
    self.acquire (token);
    begin
      if not self.dnd_active then
        baseline := self.dnd_generation;
        verification := dnd_capture_source_locked (self, context, source_claim);
        if verification /= null and then Guiyom.Widget.retain_live (verification) then
          candidate := verification;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    if candidate = null then
      return;
    end if;

    offer := candidate.on_drag_start;
    if Guiyom.DnD.is_present (offer) then
      if not Guiyom.DnD.is_valid (offer) then
        raise Program_Error with
          "Guiyom.Widget.Window: DnD source produced an invalid offer";
      end if;
      self.acquire (token);
      begin
        verification := dnd_capture_source_locked (self, context, verified_claim);
        if not self.dnd_active and then self.dnd_generation = baseline and then
           verification = candidate and then verified_claim = source_claim
        then
          if self.dnd_generation = Interfaces.Unsigned_64'Last then
            raise Program_Error with "Guiyom.Widget.Window: DnD generation exhausted";
          end if;
          self.dnd_generation := self.dnd_generation + 1;
          self.dnd_active := True;
          self.dnd_source := candidate;
          self.dnd_root_claim := context.claim;
          self.dnd_source_claim := source_claim;
          self.dnd_target := null;
          self.dnd_offer := offer;
          candidate := null;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    end if;
    release_dnd_widget (candidate);
  exception
    when others =>
      begin
        release_dnd_widget (candidate);
      exception
        when others => null;
      end;
      raise;
  end maybe_start_dnd;

  procedure update_dnd_target
    (self : Ref;
     x, y : Guiyom.Coord;
     expected_generation : Interfaces.Unsigned_64;
     context : Guiyom.Widget.Pointer_Context)
  is
    generation : Interfaces.Unsigned_64 := 0;
    offer : Guiyom.DnD.Offer := Guiyom.DnD.EMPTY_OFFER;
    source : Guiyom.Widget.Widget_Access := null;
    current_target : Guiyom.Widget.Widget_Access := null;
    window_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    candidate : Guiyom.Widget.Widget_Access := null;
    candidate_admission : Guiyom.Widget.Widget_Access := null;
    verification : Guiyom.Widget.Widget_Access := null;
    old_target : Guiyom.Widget.Widget_Access := null;
    enter_target : Guiyom.Widget.Widget_Access := null;
    enter_admission : Guiyom.Widget.Widget_Access := null;
    removed_target : Guiyom.Widget.Widget_Access := null;
    active, accepted, committed : Boolean := False;
    enter_callback_started : Boolean := False;
    target_alive : Boolean := False;
    token : Guiyom.Widget.Lock_Token;

    function transaction_current
      (target : Guiyom.Widget.Widget_Access := null) return Boolean
    is
      check_token : Guiyom.Widget.Lock_Token;
      current : Boolean;
    begin
      self.acquire (check_token);
      begin
        current := dnd_context_current_locked (self, generation, context)
          and then (target = null or else self.dnd_target = target);
      exception
        when others =>
          Guiyom.Widget.release (check_token);
          raise;
      end;
      Guiyom.Widget.release (check_token);
      return current;
    end transaction_current;

    procedure cleanup is
      first_error : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure release_one (owned : in out Guiyom.Widget.Widget_Access) is
      begin
        release_dnd_widget (owned);
      exception
        when failure : others =>
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_error, failure);
            failed := True;
          end if;
      end release_one;
    begin
      -- Each variable owns one distinct retain, even when addresses coincide.
      release_one (candidate);
      release_one (candidate_admission);
      release_one (verification);
      release_one (old_target);
      release_one (enter_admission);
      release_one (enter_target);
      release_one (removed_target);
      release_one (source);
      if failed then
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end if;
    end cleanup;

    procedure run is
    begin
      self.acquire (token);
      begin
        generation := expected_generation;
        active := dnd_context_current_locked (self, generation, context);
        if active then
          offer := self.dnd_offer;
          if Guiyom.Widget.retain_live (self.dnd_source) then
            source := self.dnd_source;
          else
            active := False;
          end if;
          current_target := self.dnd_target;
          window_handle := self.handle;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
      if not active then
        return;
      end if;

      candidate := dnd_leaf_at_retained (self, x, y);
      if candidate = current_target then
        if candidate = null or else dnd_participant_is_enabled (candidate) then
          return;
        end if;
        release_dnd_widget (candidate);
      end if;

      if candidate /= null and then candidate.is_enabled and then
         transaction_current
      then
        accepted := candidate.on_drag_accept (offer);
        if accepted and then Guiyom.Widget.retain_live (candidate) then
          candidate_admission := candidate;
        end if;
      end if;

      -- Hit admission and post-callback readmission are separate owners. If
      -- either release raises after decrement, cleanup never retries that hold.
      release_dnd_widget (candidate);
      candidate := candidate_admission;
      candidate_admission := null;
      accepted := candidate /= null;
      if accepted then
        accepted := candidate.is_enabled;
        verification := dnd_leaf_at_retained (self, x, y);
        accepted := accepted and then verification = candidate;
        release_dnd_widget (verification);
        if accepted and then Guiyom.Widget.retain_live (candidate) then
          enter_target := candidate;
        else
          accepted := False;
          release_dnd_widget (candidate);
        end if;
      end if;

      self.acquire (token);
      begin
        if dnd_context_current_locked (self, generation, context) and then
           self.dnd_target = current_target
        then
          old_target := self.dnd_target;
          self.dnd_target := candidate;
          candidate := null;
          committed := True;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
      if not committed then
        return;
      end if;

      if old_target /= null then
        notify_dnd_target_leave (old_target);
        release_dnd_widget (old_target);
      end if;
      if enter_target = null or else not transaction_current (enter_target) then
        return;
      end if;

      if Guiyom.Widget.retain_live (enter_target) then
        enter_admission := enter_target;
        target_alive := enter_target.is_enabled and then
          enter_target.get_window_handle = window_handle;
        if not target_alive or else not transaction_current (enter_target) then
          release_dnd_widget (enter_admission);
        end if;
      end if;
      if enter_admission = null then
        take_dnd_target_if_current
          (self, generation, enter_target, removed_target);
        release_dnd_widget (removed_target);
        return;
      end if;

      enter_callback_started := True;
      enter_admission.on_drag_enter;
      release_dnd_widget (enter_admission);
      if not transaction_current then
        return;
      end if;

      target_alive := dnd_participant_is_enabled (enter_target);
      if target_alive then
        target_alive := enter_target.get_window_handle = window_handle;
      end if;
      if target_alive then
        verification := dnd_leaf_at_retained (self, x, y);
        target_alive := verification = enter_target;
        release_dnd_widget (verification);
      end if;
      if not target_alive then
        take_dnd_target_if_current
          (self, generation, enter_target, removed_target);
        if removed_target /= null then
          notify_dnd_target_leave (removed_target);
          release_dnd_widget (removed_target);
        end if;
      end if;
    end run;
  begin
    run;
    if generation /= 0 and then (not active or else not transaction_current) then
      retire_dnd (self, Guiyom.DnD.Cancelled, notify_source => True,
                  expected_generation => generation);
    end if;
    cleanup;
  exception
    when failure : others =>
      declare
        first_error : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        if generation /= 0 then
          begin
            retire_dnd
              (self, Guiyom.DnD.Cancelled, notify_source => False,
               notify_target => enter_callback_started,
               expected_generation => generation);
          exception
            when others => null;
          end;
        end if;
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end;
  end update_dnd_target;

  procedure finish_dnd
    (self : Ref; expected_generation : Interfaces.Unsigned_64;
     context : Guiyom.Widget.Pointer_Context)
  is
    source : Guiyom.Widget.Widget_Access := null;
    target : Guiyom.Widget.Widget_Access := null;
    source_admission : Guiyom.Widget.Widget_Access := null;
    target_admission : Guiyom.Widget.Widget_Access := null;
    source_claim : Pointer_Capture.Claim := Pointer_Capture.NO_CLAIM;
    offer : Guiyom.DnD.Offer := Guiyom.DnD.EMPTY_OFFER;
    window_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    result : Guiyom.DnD.Terminal_Result := Guiyom.DnD.Rejected;
    dropped : Boolean := False;
    token : Guiyom.Widget.Lock_Token;

    function completion_current return Boolean is
      check_token : Guiyom.Widget.Lock_Token;
      current : Boolean;
    begin
      self.acquire (check_token);
      begin
        -- The transaction now belongs to this stack. Consult its saved claims,
        -- never a newer Window transaction installed by the leave callback.
        current := not self.destroy_requested and then
          self.dnd_generation = expected_generation and then
          context.mode = Completed_Release and then
          pointer_context_current_locked (self.all, context) and then
          dnd_widget_on_boundary_locked (self, source) and then
          source.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
          not source.reclaim_requested and then source.enabled and then
          source.is_visible and then
          Pointer_Capture.completed_locked
            (source.pointer_authority, source_claim);
      exception
        when others =>
          Guiyom.Widget.release (check_token);
          raise;
      end;
      Guiyom.Widget.release (check_token);
      return current;
    end completion_current;

    procedure cleanup is
      first_error : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure release_one (owned : in out Guiyom.Widget.Widget_Access) is
      begin
        release_dnd_widget (owned);
      exception
        when failure : others =>
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_error, failure);
            failed := True;
          end if;
      end release_one;
    begin
      release_one (target_admission);
      release_one (source_admission);
      release_one (target);
      release_one (source);
      if failed then
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end if;
    end cleanup;
  begin
    self.acquire (token);
    begin
      if context.mode = Completed_Release and then
         dnd_context_current_locked (self, expected_generation, context)
      then
        source := self.dnd_source;
        source_claim := self.dnd_source_claim;
        target := self.dnd_target;
        offer := self.dnd_offer;
        window_handle := self.handle;
        self.dnd_active := False;
        self.dnd_source := null;
        self.dnd_root_claim := Pointer_Capture.NO_CLAIM;
        self.dnd_source_claim := Pointer_Capture.NO_CLAIM;
        self.dnd_target := null;
        self.dnd_offer := Guiyom.DnD.EMPTY_OFFER;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    if source = null and then target = null then
      return;
    end if;

    if target /= null then
      notify_dnd_target_leave (target);
    end if;
    if not completion_current then
      result := Guiyom.DnD.Cancelled;
    elsif target /= null and then Guiyom.Widget.retain_live (target) then
      target_admission := target;
      if target.is_enabled and then target.get_window_handle = window_handle then
        -- Leave and target admission run outside LCBS. Revalidate both exact
        -- completion witnesses immediately before admitting the drop callback.
        if completion_current then
          dropped := target_admission.on_drag_drop (offer);
        else
          result := Guiyom.DnD.Cancelled;
        end if;
      end if;
      release_dnd_widget (target_admission);
    end if;
    if dropped then
      result := Guiyom.DnD.Dropped;
    end if;

    -- Old terminal notification remains owed even when reentry creates a newer
    -- gesture; no further mutation of the Window's transaction occurs here.
    if source /= null and then Guiyom.Widget.retain_live (source) then
      source_admission := source;
      source_admission.on_drag_finished (result);
      release_dnd_widget (source_admission);
    end if;
    cleanup;
  exception
    when failure : others =>
      declare
        first_error : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end;
  end finish_dnd;

  procedure dispatch_root_event
    (self  : Ref;
     ev_id : Guiyom.Events.Event_Type;
     ev    : access constant Guiyom.Events.Event)
  is
    ctx : Object renames self.all;
    focused_target : Guiyom.Widget.Widget_Access := null;
    pointer_context : Guiyom.Widget.Pointer_Context;
    entry_pointer_context : Guiyom.Widget.Pointer_Context;
    observes_pointer : constant Boolean :=
      ev_id in Guiyom.Events.Mouse_Button_Press |
        Guiyom.Events.Mouse_Button_Release | Guiyom.Events.Mouse_Motion |
        Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave |
        Guiyom.Events.Mouse_Cancel | Guiyom.Events.Input_Reset;
    preceding_dnd_generation : Interfaces.Unsigned_64 := 0;
    input_admitted : Boolean := True;
    dirty_release : Boolean := False;
    dirty_release_reset : Guiyom.Widget.Pointer_Context;
    reset_target : Guiyom.Widget.Widget_Access := null;
    -- A compact overlay is not in the Window's captured child chain.
    -- Keep its exact lifetime across off-lock reset delivery.
    procedure retain_reset_target_locked (token : Guiyom.Widget.Lock_Token) is
    begin
      if ctx.compact_panes then
        reset_target := presented_strict_pane_locked(ctx);
        if reset_target = null or else
           not Guiyom.Widget.retain_live_locked(reset_target, token)
        then
          reset_target := null;
          raise Program_Error with "Window: compact reset target unavailable";
        end if;
      end if;
    end retain_reset_target_locked;
    function reset_owner return Guiyom.Widget.Widget_Access is
      (if reset_target = null then Guiyom.Widget.Widget_Access(self) else reset_target);

    dirty_cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel, others => <>);

    function input_current_locked (require_ready : Boolean := True) return Boolean is
    begin
      if ctx.creation_policy.role = Guiyom.Ordinary_Menu_Window and then
         ev_id in Guiyom.Events.Key_Press | Guiyom.Events.Key_Release |
           Guiyom.Events.Mouse_Button_Press | Guiyom.Events.Mouse_Button_Release |
           Guiyom.Events.Mouse_Wheel | Guiyom.Events.Mouse_Motion |
           Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave and then
         not ordinary_input_current_locked (ctx)
      then return False; end if;
      if require_ready and then ctx.strict_panes and then
         ev_id in Guiyom.Events.Key_Press | Guiyom.Events.Key_Release |
           Guiyom.Events.Mouse_Button_Press | Guiyom.Events.Mouse_Button_Release |
           Guiyom.Events.Mouse_Wheel | Guiyom.Events.Mouse_Motion |
           Guiyom.Events.Mouse_Enter
        and then not strict_root_current_locked (ctx)
      then return False; end if;
      if ev = null or else ev.source /= Guiyom.Events.Native_Input or else
         ev_id not in Guiyom.Events.Key_Press | Guiyom.Events.Key_Release |
           Guiyom.Events.Mouse_Button_Press | Guiyom.Events.Mouse_Button_Release |
           Guiyom.Events.Mouse_Wheel | Guiyom.Events.Mouse_Motion |
           Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave
      then return True; end if;
      if ev.presentation_revision = 0 and then
         ctx.creation_policy.role /= Guiyom.Ordinary_Menu_Window and then
         not ctx.prepared_input_qualified and then
         (not ctx.position_target.present or else
          ctx.position_target.value.kind = Guiyom.Window_Control.Logical_Position)
      then return True; end if;
      return ctx.is_visible and then
        ctx.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        ev.presentation_revision /= 0 and then
        ev.presentation_revision = ctx.control_revision and then
        (ctx.creation_policy.role = Guiyom.Ordinary_Menu_Window or else
         ctx.prepared_input_qualified or else
         (ctx.position_target.present and then
          ctx.position_target.value.kind = Guiyom.Window_Control.Anchored_Position));
    end input_current_locked;

    function input_current return Boolean is
      token : Guiyom.Widget.Lock_Token;
      current : Boolean;
    begin
      ctx.acquire (token);
      current := input_current_locked;
      Guiyom.Widget.release (token);
      return current;
    end input_current;


    procedure retire_preceding_dnd (notify_source : Boolean := True)
    is
      claimed : constant Interfaces.Unsigned_64 := preceding_dnd_generation;
    begin
      preceding_dnd_generation := 0;
      if claimed /= 0 then
        retire_dnd (self, Guiyom.DnD.Cancelled, notify_source => notify_source,
                    expected_generation => claimed);
      end if;
    end retire_preceding_dnd;

    procedure retire_settled_dnd is
      token : Guiyom.Widget.Lock_Token;
      retired : Boolean := False;
    begin
      if preceding_dnd_generation = 0 then
        return;
      end if;
      ctx.acquire (token);
      begin
        retired := ctx.dnd_active and then
          ctx.dnd_generation = preceding_dnd_generation and then
          not Pointer_Capture.held_locked
            (ctx.pointer_authority, ctx.dnd_root_claim) and then
          not Pointer_Capture.closing_locked
            (ctx.pointer_authority, ctx.dnd_root_claim);
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
      if retired then
        retire_preceding_dnd;
      end if;
    end retire_settled_dnd;

    type Overlay_Route_Result is
      (Not_Routed,
       Routed_Consumed,
       Routed_Closed_Overlay);

    procedure update_hover_target
      (root : not null Guiyom.Widget.Widget_Access;
       x    : Guiyom.Coord;
       y    : Guiyom.Coord)
    is
      self_widget : constant Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(self);
      curr_x      : Guiyom.Coord := x;
      curr_y      : Guiyom.Coord := y;
      curr_w      : Guiyom.Widget.Widget_Access := root;
      next_w       : Guiyom.Widget.Widget_Access;
      old_w        : Guiyom.Widget.Widget_Access;
      enter_target : Guiyom.Widget.Widget_Access := null;
      curr_owned   : Boolean := False;
      same_target  : Boolean := False;
      enter_retained : Boolean := False;
      geom         : Guiyom.Rect;
      token        : Guiyom.Widget.Lock_Token;
    begin
      -- Base-tree routing starts at the Window itself, whose Window call lease
      -- already keeps it alive. Overlay routing needs an independent retain
      -- because the route retain is released after the current pointer event.
      if curr_w /= self_widget then
        curr_owned := Guiyom.Widget.retain_live (curr_w);
        if not curr_owned then
          return;
        end if;
      end if;

      loop
        next_w := curr_w.find_child_at_retained (curr_x, curr_y);
        exit when next_w = null;
        geom   := next_w.get_geometry;
        curr_x := curr_x - geom.x;
        curr_y := curr_y - geom.y;

        if curr_owned then
          curr_owned := False;
          Guiyom.Widget.release_live (curr_w);
        end if;

        curr_w     := next_w;
        curr_owned := True;
      end loop;

      ctx.acquire (token);
      begin
        same_target := ctx.hovered_widget = curr_w;
        if not same_target then
          old_w              := ctx.hovered_widget;
          ctx.hovered_widget := curr_w;
          -- Transfer the resolved candidate retain to Window hover authority.
          curr_owned := False;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      if same_target then
        if curr_owned then
          curr_owned := False;
          Guiyom.Widget.release_live (curr_w);
        end if;
        return;
      end if;

      if old_w /= null then
        declare
          leave_ev : aliased Guiyom.Events.Event :=
            (kind => Guiyom.Events.Mouse_Leave, others => <>);
        begin
          old_w.dispatch_event (Guiyom.Events.Mouse_Leave, leave_ev'access);
        exception
          when others =>
            if old_w /= self_widget then
              Guiyom.Widget.release_live (old_w);
            end if;
            raise;
        end;

        if old_w /= self_widget then
          Guiyom.Widget.release_live (old_w);
        end if;
      end if;

      -- Mouse_Leave listeners may retire or replace an overlay. Re-snapshot
      -- the authoritative hover target under LCBS before delivering Enter.
      ctx.acquire (token);
      begin
        enter_target := ctx.hovered_widget;
        if enter_target /= null then
          if enter_target /= self_widget then
            enter_retained := Guiyom.Widget.retain_live (enter_target);
          else
            enter_retained := True;
          end if;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      if enter_retained then
        declare
          enter_ev : aliased Guiyom.Events.Event :=
            (kind => Guiyom.Events.Mouse_Enter, others => <>);
        begin
          enter_target.dispatch_event
            (Guiyom.Events.Mouse_Enter, enter_ev'access);
        exception
          when others =>
            if enter_target /= self_widget then
              enter_retained := False;
              Guiyom.Widget.release_live (enter_target);
            end if;
            raise;
        end;

        if enter_target /= self_widget then
          enter_retained := False;
          Guiyom.Widget.release_live (enter_target);
        end if;
      end if;
    exception
      when others =>
        if enter_retained and then enter_target /= self_widget then
          Guiyom.Widget.release_live (enter_target);
        end if;
        if curr_owned then
          Guiyom.Widget.release_live (curr_w);
        end if;
        raise;
    end update_hover_target;

    procedure retain_hover_target
      (target   : out Guiyom.Widget.Widget_Access;
       retained : out Boolean)
    is
      self_widget : constant Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(self);
      token : Guiyom.Widget.Lock_Token;
    begin
      retained := False;

      ctx.acquire (token);
      begin
        target := ctx.hovered_widget;
        if target /= null and then target /= self_widget then
          retained := Guiyom.Widget.retain_live (target);
          if not retained then
            target := null;
          end if;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    end retain_hover_target;

    procedure set_pointer_position
      (target_ev : in out Guiyom.Events.Event;
       x         : Guiyom.Coord;
       y         : Guiyom.Coord) is
    begin
      case ev_id is
        when Guiyom.Events.Mouse_Button_Press |
             Guiyom.Events.Mouse_Button_Release =>
          target_ev.button.x := x;
          target_ev.button.y := y;

        when Guiyom.Events.Mouse_Motion =>
          target_ev.motion.x := x;
          target_ev.motion.y := y;

        when Guiyom.Events.Mouse_Wheel =>
          target_ev.wheel.x := x;
          target_ev.wheel.y := y;

        when others =>
          null;
      end case;
    end set_pointer_position;

    function route_to_overlay return Overlay_Route_Result
    is
      item     : Overlay_Entry;
      px       : Guiyom.Coord;
      py       : Guiyom.Coord;
      pw       : Guiyom.Coord;
      ph       : Guiyom.Coord;
      root_x   : Guiyom.Coord;
      root_y   : Guiyom.Coord;
      local_ev : aliased Guiyom.Events.Event := ev.all;
      close_id : Overlay_Id := NULL_OVERLAY_ID;
      target   : Guiyom.Widget.Widget_Access := null;
      target_id : Overlay_Id := NULL_OVERLAY_ID;
      target_expected : Guiyom.Widget.Pointer_Context;
      target_context : Guiyom.Widget.Pointer_Context;
      consumed : Boolean := False;
      lock_token : Guiyom.Widget.Lock_Token;
    begin
      if not (ev_id in Guiyom.Events.Mouse_Button_Press |
                       Guiyom.Events.Mouse_Button_Release |
                       Guiyom.Events.Mouse_Motion |
                       Guiyom.Events.Mouse_Wheel or else
              (ctx.compact_panes and then ev_id in
                 Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave |
                 Guiyom.Events.Mouse_Cancel))
      then
        return Not_Routed;
      end if;

      ctx.acquire (lock_token);
      begin
        enter_overlay_traversal (ctx);

        case ev_id is
          when Guiyom.Events.Mouse_Motion =>
            root_x := ev.motion.x;
            root_y := ev.motion.y;

          when Guiyom.Events.Mouse_Wheel =>
            root_x := ev.wheel.x;
            root_y := ev.wheel.y;

          when Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave |
               Guiyom.Events.Mouse_Cancel =>
            root_x := 0;
            root_y := 0;
          when others =>
            root_x := ev.button.x;
            root_y := ev.button.y;
        end case;

        if not ctx.overlays.is_empty then
          declare
            last_index : constant Overlay_Vectors.Extended_Index :=
              ctx.overlays.last_index;
          begin
            for i in reverse ctx.overlays.first_index .. last_index loop
              item := ctx.overlays(i);

              if item.active and then item.widget /= null and then
                 (not ctx.compact_panes or else
                  item.widget = presented_strict_pane_locked(ctx))
              then
                declare
                  candidate : Guiyom.Widget.Widget_Access := null;
                begin
                  if Guiyom.Widget.retain_live (item.widget) then
                    candidate := item.widget;

                    if candidate.is_visible and then
                       candidate.is_hit_test_enabled
                    then
                      px := root_x - item.x;
                      py := root_y - item.y;

                      pw := candidate.get_width;
                      ph := candidate.get_height;

                      if (ctx.compact_panes and then ev_id in
                            Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave |
                            Guiyom.Events.Mouse_Cancel) or else
                         (px >= 0 and then px < pw and then py >= 0 and then py < ph)
                      then
                        if ev_id not in Guiyom.Events.Mouse_Enter |
                          Guiyom.Events.Mouse_Leave | Guiyom.Events.Mouse_Cancel
                        then set_pointer_position (local_ev, px, py); end if;
                        target    := candidate;
                        candidate := null;
                        target_id := item.id;
                        consumed  := True;
                        if observes_pointer then
                          declare
                            target_token : Guiyom.Widget.Lock_Token;
                            acquired : Boolean := False;
                          begin
                            acquire_overlay_boundary_locked
                              (ctx, target, target_token, acquired);
                            begin
                              Guiyom.Widget.capture_pointer_observation_locked
                                (target.all, target_expected);
                            exception
                              when others =>
                                release_overlay_boundary (target_token, acquired);
                                raise;
                            end;
                            release_overlay_boundary (target_token, acquired);
                          end;
                        end if;
                      end if;
                    end if;
                  end if;

                  if candidate /= null then
                    declare
                      temp_candidate : constant Guiyom.Widget.Widget_Access :=
                        candidate;
                    begin
                      candidate := null;
                      Guiyom.Widget.release_live (temp_candidate);
                    end;
                  end if;
                exception
                  when others =>
                    if candidate /= null then
                      Guiyom.Widget.release_live (candidate);
                    end if;
                    raise;
                end;

                exit when target /= null;
              end if;
            end loop;
          end;
        end if;

        if not ctx.compact_panes and then target = null and then
           ev_id = Guiyom.Events.Mouse_Button_Press and then
           not ctx.overlays.is_empty
        then
          for i in reverse ctx.overlays.first_index ..
                            ctx.overlays.last_index
          loop
            item := ctx.overlays(i);

            if item.active and then item.close_on_outside_press and then
               popup_chain_depth_for_id_locked (ctx, item.id) <= 1
            then
              close_id := item.id;
              consumed := False;

              if item.owner /= null then
                declare
                  abs_x : Guiyom.Coord;
                  abs_y : Guiyom.Coord;
                  geom         : Guiyom.Rect;
                  owner_ref    : Guiyom.Widget.Widget_Access := null;
                begin
                  if Guiyom.Widget.retain_live (item.owner) then
                    owner_ref := item.owner;
                    owner_ref.get_absolute_position (abs_x, abs_y);
                    geom := owner_ref.get_geometry;
                  end if;

                  if owner_ref /= null and then
                     ev.button.x >= abs_x and then
                     ev.button.x < abs_x + geom.width and then
                     ev.button.y >= abs_y and then
                     ev.button.y < abs_y + geom.height
                  then
                    if item.dismiss_on_owner_press then
                      consumed := item.consume_owner_press;
                    else
                      close_id := NULL_OVERLAY_ID;
                      consumed := False;
                    end if;
                  end if;

                  if owner_ref /= null then
                    declare
                      temp_owner : constant Guiyom.Widget.Widget_Access :=
                        owner_ref;
                    begin
                      owner_ref := null;
                      Guiyom.Widget.release_live (temp_owner);
                    end;
                  end if;
                exception
                  when others =>
                    if owner_ref /= null then
                      Guiyom.Widget.release_live (owner_ref);
                    end if;
                    raise;
                end;
              end if;

              if close_id /= NULL_OVERLAY_ID then
                if popup_chain_depth_for_id_locked (ctx, close_id) /= 0 then
                  mark_overlay_for_removal (ctx, popup_root_id_locked (ctx));
                else
                  mark_overlay_for_removal (ctx, close_id);
                end if;
              end if;
              exit;
            end if;
          end loop;
        end if;
      exception
        when others =>
          begin
            leave_overlay_traversal (ctx);
          exception
            when others =>
              if target /= null then
                Guiyom.Widget.release_live (target);
              end if;

              Guiyom.Widget.release (lock_token);
              raise;
          end;
          Guiyom.Widget.release (lock_token);
          drain_overlay_cleanups (ctx);

          if target /= null then
            Guiyom.Widget.release_live (target);
          end if;

          raise;
      end;
      Guiyom.Widget.release (lock_token);

      begin
        if target /= null then
          if ev_id = Guiyom.Events.Mouse_Motion then
            update_hover_target
              (target, local_ev.motion.x, local_ev.motion.y);
          end if;
          if observes_pointer then
            declare
              published : Boolean := False;
            begin
              ctx.acquire (lock_token);
              begin
                if pointer_context_current_locked (ctx, entry_pointer_context) then
                  for overlay of ctx.overlays loop
                    if overlay.id = target_id and then overlay.active and then
                       overlay.widget = target and then
                       (not ctx.compact_panes or else
                        target = presented_strict_pane_locked(ctx))
                    then
                      published := True;
                      exit;
                    end if;
                  end loop;
                end if;
                if not published then
                  target_expected.mode := Observer_Only;
                end if;
              exception
                when others =>
                  Guiyom.Widget.release (lock_token);
                  raise;
              end;
              Guiyom.Widget.release (lock_token);
            end;
            -- Target authority is checked again by core admission. Logical
            -- overlay removal revokes this stamp before publishing inactivity.
            Guiyom.Widget.dispatch_event_with_context
              (target.all, ev_id, local_ev'access, target_context,
               expected => target_expected);
          else
            target.dispatch_event (ev_id, local_ev'access);
          end if;
        end if;
      exception
        when others =>
          ctx.acquire (lock_token);
          begin
            leave_overlay_traversal (ctx);
          exception
            when others =>
              if target /= null then
                Guiyom.Widget.release_live (target);
              end if;

              Guiyom.Widget.release (lock_token);
              raise;
          end;
          Guiyom.Widget.release (lock_token);
          drain_overlay_cleanups (ctx);

          if target /= null then
            Guiyom.Widget.release_live (target);
          end if;

          raise;
      end;

      ctx.acquire (lock_token);
      begin
        leave_overlay_traversal (ctx);
      exception
        when others =>
          if target /= null then
            Guiyom.Widget.release_live (target);
          end if;

          Guiyom.Widget.release (lock_token);
          raise;
      end;
      Guiyom.Widget.release (lock_token);
      drain_overlay_cleanups (ctx);

      if target /= null then
        Guiyom.Widget.release_live (target);
      end if;

      if close_id /= NULL_OVERLAY_ID then
        ctx.repaint;
      end if;

      if not consumed and then ctx.compact_panes then
        ctx.acquire(lock_token);
        consumed := ctx.popup_chain_depth /= 0;
        Guiyom.Widget.release(lock_token);
      end if;
      if consumed then
        return Routed_Consumed;
      elsif close_id /= NULL_OVERLAY_ID then
        return Routed_Closed_Overlay;
      else
        return Not_Routed;
      end if;
    end route_to_overlay;

  begin
    if ctx.destroy_requested then
      return;
    end if;

    if ev_id = Guiyom.Events.Window_Redraw_Needed then
      -- Native redraw is an observation that creates a Window-local paint
      -- obligation. It is not itself the paint execution authority.
      ctx.repaint;
      return;
    end if;

    -- Capture the pre-event transaction before any overlay, hover, focus or
    -- application callback can replace it. Zero never means wildcard cleanup.
    declare
      token : Guiyom.Widget.Lock_Token;
    begin
      ctx.acquire (token);
      begin
        input_admitted := input_current_locked;
        dirty_release := not input_admitted and then
          ctx.strict_invalidate_layout /= null and then
          ev_id = Guiyom.Events.Mouse_Button_Release and then ev /= null and then
          ev.button.which = Guiyom.Events.Left and then
          not strict_root_current_locked(ctx) and then
          input_current_locked(require_ready => False);
        if dirty_release then
          -- The terminal fact may retire ownership, never hit-test stale
          -- geometry or activate content. Native control qualification remains.
          ctx.strict_repeat_deferred := False;
          retain_reset_target_locked(token);
          Guiyom.Widget.prepare_input_reset_locked
            (reset_owner.all, Pointer_Input, dirty_release_reset);
        end if;
        if (input_admitted or else dirty_release) and then ctx.dnd_active then
          preceding_dnd_generation := ctx.dnd_generation;
        end if;
        if input_admitted and then observes_pointer then
          Guiyom.Widget.capture_pointer_observation_locked
            (Guiyom.Widget.Object'class(ctx), entry_pointer_context);
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    end;

    if dirty_release then
      begin
        Guiyom.Widget.deliver_prepared_input_reset
          (reset_owner.all, dirty_cancel'access, dirty_release_reset);
      exception
        when failure : others =>
          declare
            primary : Ada.Exceptions.Exception_Occurrence;
          begin
            Ada.Exceptions.Save_Occurrence(primary, failure);
            begin retire_preceding_dnd; exception when others => null; end;
            Ada.Exceptions.Reraise_Occurrence(primary);
          end;
      end;
      release_dnd_widget(reset_target);
      retire_preceding_dnd;
      return;
    end if;
    if not input_admitted then return; end if;

    case route_to_overlay is
      when Routed_Consumed |
           Routed_Closed_Overlay =>
        if ev_id = Guiyom.Events.Mouse_Button_Press then
          retire_preceding_dnd;
        end if;
        return;

      when Not_Routed =>
        null;
    end case;

    if not input_current then return; end if;
    if ev_id = Guiyom.Events.Mouse_Motion then
      declare
        hover_target   : Guiyom.Widget.Widget_Access := null;
        hover_retained : Boolean := False;
      begin
        update_hover_target
          (Guiyom.Widget.Widget_Access(self), ev.motion.x, ev.motion.y);
        if not input_current then return; end if;
        retain_hover_target (hover_target, hover_retained);
        begin
          activate_tooltip
            (self, hover_target, Pointer_Tooltip_Trigger);
        exception
          when others =>
            if hover_retained then
              Guiyom.Widget.release_live (hover_target);
            end if;
            raise;
        end;

        if hover_retained then
          Guiyom.Widget.release_live (hover_target);
        end if;
      end;
    elsif ev_id = Guiyom.Events.Mouse_Button_Press then
      retire_tooltip (self);
    end if;

    if not input_current then return; end if;
    if ev_id = Guiyom.Events.Mouse_Button_Press and then
      ctx.creation_policy.role = Guiyom.Ordinary_Window and then
      not ctx.is_focused and then
      ev.source = Guiyom.Events.Native_Input
    then
      declare
        accepted : constant Boolean := ctx.request_active_focus (ev.timestamp);
        pragma unreferenced (accepted);
      begin
        null;
      end;
    end if;

    if ev_id = Guiyom.Events.Window_Realized then
      ctx.is_realized := True;
      ctx.invalidate_layout;
      return;
    end if;

    if ev_id = Guiyom.Events.Window_Resize then
      declare
        self_ref : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(self);
        accepted             : Boolean := False;
        layout_changed       : Boolean := False;
        configuration_changed : Boolean := False;
        display_configuration_advanced : Boolean := False;
        publish_display_configuration : Boolean := False;
        publication_configuration :
          Guiyom.Protocol.Window_Control.Surface_Configuration := (others => <>);
        publication_context : Guiyom.Session.Context_Access := null;
        publication_handle  : Guiyom.Window_Handle :=
          Guiyom.NULL_WINDOW_HANDLE;
        retained             : Boolean := False;
        token                : Guiyom.Widget.Lock_Token;
        expected_source : Interfaces.Unsigned_64 := 0;
        source_changed : Boolean := False;
        retry_presentation : Boolean := False;
        candidate_sequence : Guiyom.Window_Surface_Observation_Sequence;
      begin
        if ctx.context /= null then
          expected_source := Guiyom.Session.Widget_Bridge.current_display_generation
            (ctx.context.all);
        end if;
        if ev.resize.observation.source_generation /= 0 and then
           ev.resize.observation.source_generation /= expected_source
        then return; end if;
        if ev.source = Guiyom.Events.Native_Input and then
           ev.resize.observation.source_generation = 0
        then return; end if;
        retained := Guiyom.Widget.retain_live (self_ref);
        if not retained then
          return;
        end if;

        ctx.acquire (token);
        begin
          if ev.resize.observation.source_generation /= 0 and then
             ev.resize.observation.source_generation < ctx.surface_source_generation
          then
            Guiyom.Widget.release (token);
            retained := False;
            Guiyom.Widget.release_live (self_ref);
            return;
          end if;
          source_changed := ev.resize.observation.source_generation /= 0 and then
            ev.resize.observation.source_generation /= ctx.surface_source_generation;
          candidate_sequence :=
            (if source_changed then 0 else ctx.last_surface_observation_sequence);
          Guiyom.Protocol.Window_Control.commit_surface_observation_locked
            (lifecycle             => ctx.lifecycle_state,
             current               => ctx.surface_configuration,
             last_sequence         =>
               candidate_sequence,
             current_size_control_revision =>
               ctx.size_control_revision,
             pending               => ctx.pending_client_size,
             observation           => ev.resize.observation,
             accepted              => accepted,
             configuration_changed => configuration_changed,
             layout_changed        => layout_changed);

          if accepted then
            ctx.last_surface_observation_sequence := candidate_sequence;
            if source_changed then
              ctx.surface_source_generation := ev.resize.observation.source_generation;
              ctx.strict_ready_attempt_revision := 0;
            end if;
            retry_presentation := ctx.strict_panes and then ctx.is_visible and then
              ev.resize.observation.rejected_show_revision /= 0 and then
              ev.resize.observation.rejected_show_revision =
                Interfaces.Unsigned_64(ctx.control_revision);
            if retry_presentation then ctx.strict_ready_attempt_revision := 0; end if;
            layout_changed := layout_changed or else source_changed or else
              (ctx.strict_panes and then configuration_changed);
          end if;

          if accepted and then ctx.initial_typography_active then
            layout_changed := layout_changed or else
              ctx.initial_text_factor /= ctx.surface_configuration.scales.text_scale_factor;
            ctx.initial_typography_active := False;
          end if;

          -- Capture publication inputs under LCBS, but keep Display publication
          -- and resource-lease work outside the Window lock.
          if accepted and then
             ctx.surface_configuration.revision /=
               Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION
          then
            publish_display_configuration := True;
            publication_configuration := ctx.surface_configuration;
            publication_context      := ctx.context;
            publication_handle       := ctx.handle;
          end if;
        exception
          when others =>
            Guiyom.Widget.release (token);
            raise;
        end;
        Guiyom.Widget.release (token);

        -- Every accepted observation re-publishes the complete Window-owned
        -- Surface configuration to the active generated Display handle. This
        -- is required after Display recovery even when native configuration is
        -- equal to the Window's already-committed configuration.
        if publish_display_configuration then
          if publication_context = null or else
             publication_handle = Guiyom.NULL_WINDOW_HANDLE
          then
            raise Program_Error with
              "Guiyom.Widget.Window: committed Surface has no Display owner";
          end if;

          declare
            display : constant access Guiyom.Display.Context'class :=
              Guiyom.Session.Widget_Bridge.get_display (publication_context.all);
          begin
            if display = null then
              raise Program_Error with
                "Guiyom.Widget.Window: committed Surface has no Display";
            end if;

            display.publish_surface_configuration
              (publication_handle,
               publication_configuration,
               display_configuration_advanced);
          end;
        end if;

        if accepted then
          if layout_changed then
            -- Window.invalidate_layout schedules the coalesced repaint.
            ctx.invalidate_layout;
          elsif configuration_changed or else display_configuration_advanced or else
                retry_presentation then
            ctx.repaint;
          end if;
        end if;

        retained := False;
        Guiyom.Widget.release_live (self_ref);
      exception
        when others =>
          if retained then
            Guiyom.Widget.release_live (self_ref);
          end if;
          raise;
      end;
      return;
    end if;

    if ev_id in Guiyom.Events.Focus_In | Guiyom.Events.Focus_Out then
      declare
        self_ref : constant Guiyom.Widget.Widget_Access
                 := Guiyom.Widget.Widget_Access(self);
        token : Guiyom.Widget.Lock_Token;
        locked : Boolean := False;
        retained : Boolean := False;
        transition : Guiyom.Widget.Focus_Transition;
        failed : Boolean := False;
        first_error : Ada.Exceptions.Exception_Occurrence;
        procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_error, failure);
            failed := True;
          end if;
        end remember;
      begin
        retained := Guiyom.Widget.retain_live (self_ref);
        if not retained then
          if ev_id = Guiyom.Events.Focus_Out then
            retire_preceding_dnd;
          end if;
          return;
        end if;

        begin
          ctx.acquire (token);
          locked         := True;
          ctx.is_focused := ev_id = Guiyom.Events.Focus_In;
          mark_text_input_focus_dirty_locked (self);
          ctx.focus.prepare_native
            (ev => ev, ticket => transition, expected_boundary => self_ref);
          retain_focus_completion_root_locked (ctx, transition);
          locked := False;
          Guiyom.Widget.release (token);
        exception
          when failure : others =>
            remember (failure);
            if locked then
              locked := False;
              begin
                Guiyom.Widget.release (token);
              exception
                when cleanup_failure : others =>
                  remember (cleanup_failure);
              end;
            end if;
        end;

        -- Native receipts carry the original event through exact preparation.
        -- Root completion reconciles Cim before application notifications.
        begin
          Guiyom.Widget.complete_focus_transition (transition);
        exception
          when failure : others =>
            remember (failure);
        end;
        if ev_id = Guiyom.Events.Focus_Out then
          begin
            retire_tooltip (self);
          exception
            when failure : others =>
              remember (failure);
          end;
          begin
            retire_preceding_dnd;
          exception
            when failure : others =>
              remember (failure);
          end;
        end if;
        begin
          ctx.repaint;
        exception
          when failure : others =>
            remember (failure);
        end;
        if failed then
          begin
            retire_preceding_dnd (notify_source => False);
          exception
            when failure : others =>
              remember (failure);
          end;
        end if;

        -- The event obligations have settled. Do not let outer exception
        -- cleanup revisit this root after the operation's final release.
        preceding_dnd_generation := 0;
        retained                 := False;
        begin
          Guiyom.Widget.release_live (self_ref);
        exception
          when failure : others =>
            remember (failure);
        end;
        if failed then
          Ada.Exceptions.Reraise_Occurrence (first_error);
        end if;
      exception
        when others =>
          if retained then
            if locked then
              locked := False;
              begin
                Guiyom.Widget.release (token);
              exception
                when others =>
                  null;
              end;
            end if;
            Guiyom.Widget.complete_focus_transition
              (transition, suppress_failure => True);
            begin
              retire_preceding_dnd (notify_source => False);
            exception
              when others =>
                null;
            end;
            preceding_dnd_generation := 0;
            retained                 := False;
            begin
              Guiyom.Widget.release_live (self_ref);
            exception
              when others =>
                null;
            end;
          end if;
          raise;
      end;
      return;
    end if;

    if ev_id in Guiyom.Events.Key_Press |
                Guiyom.Events.Key_Release |
                Guiyom.Events.Key_Cancel
    then
      if ev_id = Guiyom.Events.Key_Press then
        retire_tooltip (self);
      end if;

      declare
        token : Guiyom.Widget.Lock_Token;
        locked : Boolean := False;
        transition : Guiyom.Widget.Focus_Transition;
      begin
        ctx.acquire (token);
        locked := True;
        if input_current_locked and then ev_id = Guiyom.Events.Key_Press and then
           not ev.text_service_consumed and then
           Guiyom.Events.is_standard_key (ev.key, Guiyom.Events.Standard_Tab)
        then
          declare
            scope : Guiyom.Widget.Widget_Access
                  := Guiyom.Widget.Widget_Access(self);
          begin
            if ctx.compact_panes then
              scope := presented_strict_pane_locked(ctx);
              if scope = null then
                raise Program_Error with "Window: compact focus scope is missing";
              end if;
            elsif ctx.popup_chain_depth /= 0 and then
               popup_root_traps_tab_locked (ctx)
            then
              scope := popup_widget_at_depth_locked
                (ctx, Positive(ctx.popup_chain_depth));
              if scope = null then
                raise Program_Error with
                  "Guiyom.Widget.Window: trapped popup focus scope is missing";
              end if;
            end if;
            mark_text_input_focus_dirty_locked (Ref'(ctx'Unchecked_Access));
            if not ctx.destroy_requested then
              ctx.focus.prepare_advance
                (root => scope,
                 dir =>
                   (if Guiyom.Events.is_standard_modifier_active
                         (ev.key.modifiers, Guiyom.Events.STANDARD_MOD_SHIFT)
                    then Guiyom.Widget.Focus.Previous
                    else Guiyom.Widget.Focus.Next),
                 ticket => transition,
                 expected_boundary =>
                   Guiyom.Widget.Widget_Access'(ctx'unchecked_access));
            end if;
            retain_focus_completion_root_locked (ctx, transition);
          end;
        end if;
        locked := False;
        Guiyom.Widget.release (token);
        Guiyom.Widget.complete_focus_transition (transition);

        -- The admitted Window call owns ctx across completion. Focus callbacks
        -- may redirect, so resolve the actual key recipient only afterward.
        ctx.acquire (token);
        locked         := True;
        if input_current_locked then
          focused_target := ctx.focus.get_focused_widget;
          if focused_target /= null and then
             not compact_target_current_locked(ctx, focused_target)
          then
            Guiyom.Widget.release_live(focused_target);
            focused_target := null;
          end if;
        end if;
        locked         := False;
        Guiyom.Widget.release (token);
      exception
        when others =>
          if locked then
            locked := False;
            begin
              Guiyom.Widget.release (token);
            exception
              when others =>
                null;
            end;
          end if;
          Guiyom.Widget.complete_focus_transition
            (transition, suppress_failure => True);
          begin
            release_dnd_widget (focused_target);
          exception
            when others =>
              null;
          end;
          raise;
      end;

      if focused_target /= null then
        begin
          focused_target.dispatch_event (ev_id, ev);
        exception
          when others =>
            Guiyom.Widget.release_live (focused_target);
            raise;
        end;

        Guiyom.Widget.release_live (focused_target);
      end if;
      return;
    end if;

    if ev_id = Guiyom.Events.Input_Reset then
      declare
        token : Guiyom.Widget.Lock_Token;
        focus_token : Guiyom.Widget.Lock_Token;
        root_reset, focus_reset : Guiyom.Widget.Pointer_Context;
        first_error : Ada.Exceptions.Exception_Occurrence;
        failed : Boolean := False;

        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_error, error);
            failed := True;
          end if;
        end remember;
      begin
        ctx.acquire (token);
        begin
          focused_target := ctx.focus.get_focused_widget;
          retain_reset_target_locked(token);
          begin
            Guiyom.Widget.prepare_input_reset_locked
              (reset_owner.all, Pointer_Input, root_reset);
          exception
            when error : others =>
              root_reset := (if reset_target = null then ctx.retired_pointer_context
                else reset_target.retired_pointer_context);
              remember (error);
          end;
          if focused_target /= null then
            begin
              focused_target.acquire (focus_token);
              begin
                Guiyom.Widget.prepare_input_reset_locked
                  (focused_target.all, All_Input, focus_reset);
              exception
                when error : others =>
                  focus_reset := focused_target.retired_pointer_context;
                  remember (error);
              end;
              Guiyom.Widget.release (focus_token);
            exception
              when error : others => remember (error);
            end;
          end if;
        exception
          when others =>
            Guiyom.Widget.release (token);
            raise;
        end;
        Guiyom.Widget.release (token);

        -- Logical retirement of both original owners is complete. Deliver
        -- the original source fact through exact one-shot tickets; a focused
        -- captured owner consumes its ticket only once, without Key_Cancel.
        begin
          Guiyom.Widget.deliver_prepared_input_reset
            (reset_owner.all, ev, root_reset);
        exception
          when error : others => remember (error);
        end;
        begin release_dnd_widget(reset_target);
        exception when error : others => remember(error); end;
        if focused_target /= null then
          begin
            Guiyom.Widget.deliver_prepared_input_reset
              (focused_target.all, ev, focus_reset);
          exception
            when error : others => remember (error);
          end;
          begin
            release_dnd_widget (focused_target);
          exception
            when error : others => remember (error);
          end;
        end if;
        begin
          retire_preceding_dnd;
        exception
          when error : others => remember (error);
        end;
        if failed then
          Ada.Exceptions.Reraise_Occurrence (first_error);
        end if;
      end;
      return;
    end if;

    if not input_current then return; end if;
    Guiyom.Widget.dispatch_event_with_context
      (Guiyom.Widget.Object(ctx), ev_id, ev, pointer_context,
               expected => entry_pointer_context);

    if not input_current then
      retire_settled_dnd;
      return;
    end if;

    -- Ordinary pointer dispatch runs first so existing press/capture/release
    -- semantics remain authoritative.  DnD then observes the same root-space
    -- event without changing native input or child event routing.
    case ev_id is
      when Guiyom.Events.Mouse_Button_Press =>
        retire_preceding_dnd;
        if ev.button.which = Guiyom.Events.Left then
          maybe_start_dnd (self, ev, pointer_context);
        end if;

      when Guiyom.Events.Mouse_Motion =>
        if pointer_context.mode = Held_Motion then
          update_dnd_target
            (self, ev.motion.x, ev.motion.y,
             preceding_dnd_generation, pointer_context);
        end if;

      when Guiyom.Events.Mouse_Button_Release =>
        if ev.button.which = Guiyom.Events.Left and then
           pointer_context.mode = Completed_Release
        then
          -- Re-evaluate the release coordinate after ordinary pointer dispatch.
          -- Tree mutation, target disablement, or a release without an
          -- intervening motion cannot reuse stale target authority.
          update_dnd_target
            (self, ev.button.x, ev.button.y,
             preceding_dnd_generation, pointer_context);
          finish_dnd (self, preceding_dnd_generation, pointer_context);
          -- A callback may revoke the release without starting another DnD.
          retire_preceding_dnd;
        end if;
        -- Invalidated completion may no longer return a usable observation;
        -- exact old transaction still owes retain cleanup.
        retire_settled_dnd;

      when Guiyom.Events.Mouse_Cancel =>
        retire_preceding_dnd;

      when others =>
        null;
    end case;
  exception
    when failure : others =>
      declare
        first_error : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        begin release_dnd_widget(reset_target);
        exception
          when others =>
            if ctx.context /= null then
              begin Guiyom.Session.Widget_Bridge.note_lifecycle_failure
                (ctx.context.all, Clair.Status.INTERNAL_ERROR);
              exception when others => null; end;
            end if;
        end;

        begin
          retire_preceding_dnd (notify_source => False);
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end;
  end dispatch_root_event;

  function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    child_constraints : constant Guiyom.Measure_Constraints :=
      Guiyom.Widget.loose_constraints (constraints);
    result : Guiyom.Measure_Result :=
      (minimum   => (width => 0, height => 0),
       preferred => (width => 0, height => 0));
    layout_revision : constant Interfaces.Unsigned_64 := self.layout_input_revision;
    numeric_control : constant Guiyom.Protocol.Window_Control.Control_Revision := self.control_revision;
    pane : Guiyom.Widget.Widget_Access := null;
    numeric_root : constant Guiyom.Widget.Widget_Access := self.strict_root;
    theme_revision : constant Guiyom.Theme.Revision := self.theme_revision;
    configuration_revision : constant
      Guiyom.Protocol.Window_Control.Configuration_Revision :=
        self.surface_configuration.revision;
    popup_revision : constant
      Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
        self.popup_publication_revision;
  begin
    if self.strict_panes then
      self.strict_ready := False;
      if self.layout_input_revision = Interfaces.Unsigned_64'Last then
        reject_strict_layout_locked (self);
        return result;
      end if;
      if self.children.length /= 1 or else
         self.children.first_element /= self.strict_root
      then
        reject_strict_layout_locked (self);
        return result;
      end if;
      pane := presented_strict_pane_locked (self);
      if pane = null then
        reject_strict_layout_locked (self);
        return result;
      end if;
      begin
        pane.measure
          ((horizontal => (minimum => 0,
              maximum => Guiyom.finite_limit (Guiyom.Extent(Guiyom.Coord'Last))),
            vertical => (minimum => 0,
              maximum => Guiyom.finite_limit (Guiyom.Extent(Guiyom.Coord'Last)))));
      exception
        when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
          if self.children.length = 1 and then
             self.children.first_element = numeric_root and then self.strict_root = numeric_root and then
             self.control_revision = numeric_control and then
             self.layout_input_revision = layout_revision and then
             self.theme_revision = theme_revision and then
             self.surface_configuration.revision = configuration_revision and then
             self.popup_publication_revision = popup_revision
          then
            reject_presented_layout_locked(self);
            -- Last is never an admissible layout witness. Invalidate the old
            -- successful measurement receipt so Arrange cannot reuse it.
            self.strict_layout_revision := Interfaces.Unsigned_64'Last;
          else
            -- A stale observation cannot retire input or hide the new request.
            self.is_layout_pending := True;
          end if;
          return result;
      end;
      if self.layout_input_revision = Interfaces.Unsigned_64'Last then
        reject_strict_layout_locked (self);
        return result;
      end if;
      if self.children.length /= 1 or else
         self.children.first_element /= self.strict_root or else
         self.layout_input_revision /= layout_revision or else
         self.theme_revision /= theme_revision or else
         self.surface_configuration.revision /= configuration_revision or else
         self.popup_publication_revision /= popup_revision
      then
        self.is_layout_pending := True;
        return result;
      end if;
      result := pane.get_measure_result;
      self.strict_layout_revision := layout_revision;
      self.strict_theme_revision := theme_revision;
      self.strict_configuration_revision := configuration_revision;
      self.strict_popup_revision := popup_revision;
      return result;
    end if;
    for child of self.children loop
      if child.is_visible then
        child.measure (child_constraints);

        declare
          child_result : constant Guiyom.Measure_Result :=
            child.get_measure_result;
        begin
          result.minimum.width := Guiyom.Extent'max
            (result.minimum.width, child_result.minimum.width);
          result.minimum.height := Guiyom.Extent'max
            (result.minimum.height, child_result.minimum.height);
          result.preferred.width := Guiyom.Extent'max
            (result.preferred.width, child_result.preferred.width);
          result.preferred.height := Guiyom.Extent'max
            (result.preferred.height, child_result.preferred.height);
        end;
      end if;
    end loop;

    return result;
  end on_measure;

  procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access)
  is
    changed_overlays : Destroy_Vectors.Vector;
    rollback_failed : Boolean := False;
  begin
    begin
      for item of self.overlays loop
        if item.active and then item.widget /= null then
          changed_overlays.append (item.widget);
          Guiyom.Widget.bind_text_layout_factory
            (item.widget.all, current);
        end if;
      end loop;
    exception
      when others =>
        if not changed_overlays.is_empty then
          for i in reverse changed_overlays.first_index ..
            changed_overlays.last_index
          loop
            begin
              Guiyom.Widget.bind_text_layout_factory
                (changed_overlays.element (i).all, previous);
            exception
              when others =>
                rollback_failed := True;
            end;
          end loop;
        end if;

        if rollback_failed then
          raise Program_Error with
            "Guiyom.Widget.Window: overlay factory rollback failed";
        end if;
        raise;
    end;
  end on_text_layout_factory_changed;

  procedure on_image_resource_factory_changed
    (self     : in out Object;
     previous : Guiyom.Image_Resource_Factory.Factory_Access;
     current  : Guiyom.Image_Resource_Factory.Factory_Access)
  is
    changed_overlays : Destroy_Vectors.Vector;
    rollback_failed  : Boolean := False;
  begin
    begin
      for item of self.overlays loop
        if item.active and then item.widget /= null then
          changed_overlays.append (item.widget);
          Guiyom.Widget.bind_image_resource_factory_state (item.widget.all, current);
        end if;
      end loop;
    exception
      when others =>
        if not changed_overlays.is_empty then
          for i in reverse changed_overlays.first_index ..
            changed_overlays.last_index
          loop
            begin
              Guiyom.Widget.bind_image_resource_factory_state
                (changed_overlays.element (i).all, previous);
            exception
              when others =>
                rollback_failed := True;
            end;
          end loop;
        end if;

        if rollback_failed then
          raise Program_Error with
            "Guiyom.Widget.Window: overlay image factory rollback failed";
        end if;
        raise;
    end;
  end on_image_resource_factory_changed;

  overriding procedure on_image_resource_factory_refresh (self : in out Object)
  is
    snapshot : Destroy_Vectors.Vector;
    token    : Guiyom.Widget.Lock_Token;

    procedure release_snapshot is
      cleanup_failed : Boolean := False;
      first_cleanup  : Ada.Exceptions.Exception_Occurrence;
    begin
      while not snapshot.is_empty loop
        declare
          widget : constant Guiyom.Widget.Widget_Access := snapshot.last_element;
        begin
          snapshot.delete_last;
          begin
            Guiyom.Widget.release_live (widget);
          exception
            when error : others =>
              if not cleanup_failed then
                Ada.Exceptions.save_occurrence (first_cleanup, error);
                cleanup_failed := True;
              end if;
          end;
        end;
      end loop;

      if cleanup_failed then
        Ada.Exceptions.reraise_occurrence (first_cleanup);
      end if;
    end release_snapshot;
  begin
    self.acquire (token);
    begin
      for item of self.overlays loop
        if item.active and then item.widget /= null and then
           Guiyom.Widget.retain_live (item.widget)
        then
          snapshot.append (item.widget);
        end if;
      end loop;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    for widget of snapshot loop
      Guiyom.Widget.refresh_image_resource_factory_resources (widget.all);
    end loop;

    release_snapshot;
  exception
    when failure : others =>
      declare
        primary_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
      begin
        Ada.Exceptions.save_occurrence (primary_error, failure);
        begin
          release_snapshot;
        exception
          when error : others =>
            Ada.Exceptions.save_occurrence (cleanup_error, error);
            cleanup_failed := True;
        end;

        if cleanup_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "Guiyom.Widget.Window: image refresh retain cleanup failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
        end if;
        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end on_image_resource_factory_refresh;

  procedure refresh_popup_layout_locked
    (self : in out Object; client : Guiyom.Size)
  is
    id : constant Overlay_Id := popup_root_id_locked (self);
    revision : constant
      Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
        self.popup_publication_revision;
    popup, owner : Guiyom.Widget.Widget_Access := null;
    x, y : Guiyom.Coord;
    geometry : Guiyom.Rect;
    completed : Boolean;
    traversing : Boolean := False;
    chain : constant Popup_Chain_Id_Array := self.popup_chain_ids;
    parent_pane : Guiyom.Widget.Widget_Access := self.strict_root;
    fit : Pane_Fit_Result;
  begin
    if id = NULL_OVERLAY_ID then return; end if;
    if self.strict_panes then
      enter_overlay_traversal (self);
      traversing := True;
      for depth in 1 .. self.popup_chain_depth loop
        popup := null;
        owner := null;
        for item of self.overlays loop
          if item.active and then item.id = chain(Popup_Chain_Index(depth)) then
            popup := item.widget;
            owner := item.focus_return_target;
            x := item.x;
            y := item.y;
            exit;
          end if;
        end loop;
        if popup = null or else owner = null then
          raise Program_Error with "Window: strict pane lost its opening row";
        end if;
        arrange_strict_pane_locked
          (self, popup, parent_pane, owner, client, x, y, fit);
        if fit = Pane_Stale then
          self.is_layout_pending := True;
          exit;
        elsif fit = Pane_Unfit then
          self.strict_ready := False;
          self.strict_suffix_pending := depth;
          self.strict_failed_chain := chain;
          self.strict_failed_control := self.control_revision;
          self.strict_failed_layout := self.layout_input_revision;
          self.strict_failed_theme := self.theme_revision;
          self.strict_failed_configuration := self.surface_configuration.revision;
          self.strict_failed_popup := self.popup_publication_revision;
          exit;
        end if;
        for i in self.overlays.first_index .. self.overlays.last_index loop
          if self.overlays(i).id = chain(Popup_Chain_Index(depth)) then
            self.overlays(i).x := x;
            self.overlays(i).y := y;
            exit;
          end if;
        end loop;
        parent_pane := popup;
      end loop;
      traversing := False;
      leave_overlay_traversal (self);
      return;
    end if;
    for item of self.overlays loop
      if item.id = id and then item.active and then item.follow_owner_layout then
        popup := item.widget;
        owner := item.owner;
        exit;
      end if;
    end loop;
    if popup = null then return; end if;

    enter_overlay_traversal (self);
    traversing := True;
    if popup_publication_is_current_locked (self, id, popup, owner, revision) then
      geometry := capture_popup_anchor_locked (self, owner);
      x := geometry.x;
      y := geometry.y;
      arrange_popup_geometry_locked
        (self, popup, client, x, y, completed,
         follow_owner_layout => True, anchor => geometry,
         id => id, owner => owner, revision => revision);
      if completed then
        -- Re-find the exact publication after all virtual hooks. An old
        -- frame must never write through a callback's replacement entry.
        for i in self.overlays.first_index .. self.overlays.last_index loop
          if self.overlays(i).id = id then
            self.overlays(i).x := x;
            self.overlays(i).y := y;
            exit;
          end if;
        end loop;
      end if;
    end if;
    traversing := False;
    leave_overlay_traversal (self);
  exception
    when failure : others =>
      if traversing then
        traversing := False;
        begin leave_overlay_traversal (self); exception when others => null; end;
      end if;
      Ada.Exceptions.reraise_occurrence (failure);
  end refresh_popup_layout_locked;

  procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    child_rect : Guiyom.Rect;
    pane : Guiyom.Widget.Widget_Access;
  begin
    if self.strict_panes then
      self.strict_ready := False;
      if self.layout_input_revision = Interfaces.Unsigned_64'Last then
        reject_strict_layout_locked (self);
        return;
      end if;
      if self.is_layout_pending or else
         self.strict_layout_revision /= self.layout_input_revision or else
         self.strict_theme_revision /= self.theme_revision or else
         self.strict_configuration_revision /= self.surface_configuration.revision or else
         self.strict_popup_revision /= self.popup_publication_revision
      then
        self.is_layout_pending := True;
        return;
      end if;
      pane := presented_strict_pane_locked(self);
      if pane = null or else self.children.length /= 1 or else
        self.children.first_element /= self.strict_root or else
        self.strict_root_extent.width > Guiyom.Widget.to_extent(allocated_rect.width) or else
        self.strict_root_extent.height > Guiyom.Widget.to_extent(allocated_rect.height) or else
        not (if self.compact_panes then
          compact_content_fits(pane.get_measure_result, self.strict_root_extent)
        else complete_content_fits(pane.get_measure_result, self.strict_root_extent))
      then
        reject_presented_layout_locked (self);
        return;
      end if;
    end if;
    if self.compact_panes then
      pane := presented_strict_pane_locked(self);
      if pane = null then reject_strict_layout_locked(self); return; end if;
      declare
        control : constant Guiyom.Protocol.Window_Control.Control_Revision :=
          self.control_revision;
        publication : constant Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
          self.popup_publication_revision;
      begin
        pane.arrange
          ((0, 0, Guiyom.Coord(self.strict_root_extent.width),
            Guiyom.Coord(self.strict_root_extent.height)));
      exception
        when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
          if self.control_revision = control and then
             self.popup_publication_revision = publication and then
             presented_strict_pane_locked(self) = pane and then
             self.strict_layout_revision = self.layout_input_revision and then
             self.strict_theme_revision = self.theme_revision and then
             self.strict_configuration_revision = self.surface_configuration.revision
          then
            reject_presented_layout_locked(self);
          else
            self.is_layout_pending := True;
          end if;
          return;
      end;
    else
    for child of self.children loop
      if child.is_visible then
        child_rect :=
          (x => 0, y => 0,
           width => (if self.strict_panes then
             Guiyom.Coord(self.strict_root_extent.width) else allocated_rect.width),
           height => (if self.strict_panes then
             Guiyom.Coord(self.strict_root_extent.height) else allocated_rect.height));
        child.arrange (child_rect);
      end if;
    end loop;
    refresh_popup_layout_locked
      (self, (Guiyom.Widget.to_extent (allocated_rect.width),
              Guiyom.Widget.to_extent (allocated_rect.height)));
    end if;
    if self.strict_panes then
      if self.layout_input_revision = Interfaces.Unsigned_64'Last then
        reject_strict_layout_locked (self);
        return;
      end if;
      self.strict_ready := self.strict_suffix_pending = 0 and then
        not self.is_layout_pending and then
        self.children.length = 1 and then
        self.children.first_element = self.strict_root and then
        self.strict_layout_revision = self.layout_input_revision and then
        self.strict_theme_revision = self.theme_revision and then
        self.strict_configuration_revision = self.surface_configuration.revision and then
        self.strict_popup_revision = self.popup_publication_revision;
      if self.strict_ready then
        self.strict_hide_pending := False;
      elsif self.strict_suffix_pending = 0 then
        self.is_layout_pending := True;
      end if;
    end if;
  end on_arrange;

  procedure root_note_geometry_change (self : in out Object) is
  begin
    if self.geometry_revision < Interfaces.Unsigned_64'Last then
      self.geometry_revision := self.geometry_revision + 1;
    end if;
    self.prepared_geometry_seed_valid := False;
  end root_note_geometry_change;

  procedure invalidate_root_layout
    (self : in out Object; geometry_changed : Boolean)
  is
    geometry   : Guiyom.Rect;
    lock_token : Guiyom.Widget.Lock_Token;

    function retire_composition return Boolean is
      focused : Guiyom.Widget.Widget_Access := self.focus.get_focused_widget;
      result : Boolean;
      procedure settle is
        held : constant Guiyom.Widget.Widget_Access := focused;
      begin
        focused := null;
        if held /= null then Guiyom.Widget.release_live(held); end if;
      end settle;
    begin
      -- Focus keeps its existing owner hold. This extra synchronous hold cannot
      -- be the last release: the built-in hook may not mutate focus or reenter.
      result := self.strict_invalidate_layout(presented_strict_pane_locked(self), focused);
      settle;
      return result;
    exception
      when failure : others =>
        declare
          primary : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence(primary, failure);
          begin settle;
          exception when others => self.prepared_layout_quarantined := True; end;
          Ada.Exceptions.Reraise_Occurrence(primary);
        end;
    end retire_composition;
  begin
    self.acquire (lock_token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        Guiyom.Widget.advance_layout_revision_locked
          (self, geometry_changed => geometry_changed);
        self.is_layout_pending := True;
        if self.strict_panes then
          declare
            was_ready : constant Boolean := self.strict_ready;
            narrowed : Boolean := False;
          begin
            self.strict_ready := False;
            -- Repeated invalidations must also qualify independent controls:
            -- a metric change can follow an offset-only dirty transition.
            if self.strict_invalidate_layout /= null and then
               presented_strict_pane_locked(self) /= null and then
               self.strict_root /= null and then self.children.length = 1 and then
               self.children.first_element = self.strict_root and then
               self.strict_root.parent = self'unchecked_access and then
               self.strict_root.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
            then
              begin
                narrowed := retire_composition;
              exception
                when failure : others =>
                  declare
                    primary : Ada.Exceptions.Exception_Occurrence;
                  begin
                    Ada.Exceptions.Save_Occurrence(primary, failure);
                    self.strict_repeat_deferred := False;
                    begin
                      Guiyom.Widget.invalidate_pointer_subtree_locked
                        (Guiyom.Widget.Object'Class(self), Guiyom.Widget.All_Input);
                    exception
                      when others => self.prepared_layout_quarantined := True;
                    end;
                    Ada.Exceptions.Reraise_Occurrence(primary);
                  end;
              end;
            end if;
            if not narrowed and then
               (was_ready or else self.strict_invalidate_layout /= null)
            then
              self.strict_repeat_deferred := False;
              Guiyom.Widget.invalidate_pointer_subtree_locked
                (Guiyom.Widget.Object'Class(self), Guiyom.Widget.All_Input);
            end if;
          end;
        end if;
        geometry               :=
          (x      => self.x,
           y      => self.y,
           width  => self.width,
           height => self.height);
        self.invalidate ((0, 0, geometry.width, geometry.height));
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);
  end invalidate_root_layout;

  procedure root_invalidate_layout (self : in out Object) is
  begin
    invalidate_root_layout(self, geometry_changed => True);
  end root_invalidate_layout;

  procedure root_invalidate_scroll_arrangement
    (self : in out Object; handled : in out Boolean) is
  begin
    invalidate_root_layout(self, geometry_changed => False);
    handled := True;
  end root_invalidate_scroll_arrangement;

  function root_request_animation_frames
    (self : in out Object;
     span : Duration) return Boolean
  is
    use Ada.Real_Time;

    now        : constant Time := Clock;
    frame_span : constant Duration :=
      Duration'Min (span, ANIMATION_FRAME_INTERVAL);
    requested_deadline : constant Time :=
      now + To_Time_Span (frame_span);
    deadline   : Time := Time_Last;
    context    : Guiyom.Session.Context_Access := null;
    identity   : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    lock_token : Guiyom.Widget.Lock_Token;
  begin
    if span <= 0.0 then
      return False;
    end if;

    -- Publish the complete LCBS animation path before publishing a Session
    -- deadline. Multiple animations in one Window share one earliest Window
    -- deadline; each animated owner still computes presentation from elapsed
    -- monotonic time.
    self.acquire (lock_token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        context  := self.context;
        identity := self.identity;
        if context /= null and then identity /= Guiyom.NULL_WINDOW_IDENTITY then
          self.animation_subtree_requested := True;
          if not self.animation_requested or else
             self.animation_next_at = Time_Last or else
             requested_deadline < self.animation_next_at
          then
            self.animation_next_at := requested_deadline;
          end if;
          self.animation_requested := True;
          deadline := self.animation_next_at;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    if context = null or else
       identity = Guiyom.NULL_WINDOW_IDENTITY or else
       deadline = Time_Last
    then
      return False;
    end if;

    return Guiyom.Session.Widget_Bridge.request_window_temporal_deadline
      (context.all, identity, deadline);
  end root_request_animation_frames;

  function root_request_temporal_deadline
    (self     : in out Object;
     deadline : Ada.Real_Time.Time) return Boolean
  is
    context    : Guiyom.Session.Context_Access := null;
    identity   : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    lock_token : Guiyom.Widget.Lock_Token;
  begin
    if deadline = Ada.Real_Time.Time_Last then
      return False;
    end if;

    -- Publish only immutable Session identity/deadline data after releasing LCBS.
    -- The scheduler never retains this Window or becomes GUI authority.
    self.acquire (lock_token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        context  := self.context;
        identity := self.identity;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    if context = null or else identity = Guiyom.NULL_WINDOW_IDENTITY then
      return False;
    end if;

    return Guiyom.Session.Widget_Bridge.request_window_temporal_deadline
      (context.all, identity, deadline);
  end root_request_temporal_deadline;

  procedure advance_animation_tick (self : in out Object'class)
  is
    use Ada.Real_Time;

    now             : constant Time := Clock;
    active          : Boolean := False;
    rearm           : Boolean := False;
    schedule_visual : Boolean := False;
    geometry        : Guiyom.Rect;
    deadline        : Time := Time_Last;
    context         : Guiyom.Session.Context_Access := null;
    identity        : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    lock_token      : Guiyom.Widget.Lock_Token;

    procedure settle_after_schedule_failure is
      settle_visual : Boolean := False;
      settle_context : Guiyom.Session.Context_Access := null;
      settle_identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
      settle_geometry : Guiyom.Rect;
      settle_token : Guiyom.Widget.Lock_Token;
    begin
      self.acquire (settle_token);
      begin
        if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
           self.animation_requested
        then
          self.settle_animation_subtree_locked;
          self.animation_requested := False;
          self.animation_next_at := Time_Last;
          self.is_layout_pending := True;
          settle_geometry :=
            (x      => self.x,
             y      => self.y,
             width  => self.width,
             height => self.height);
          self.dirty_rect := Guiyom.union_rect
            (self.dirty_rect,
             (0, 0, settle_geometry.width, settle_geometry.height));
          settle_visual :=
            Guiyom.Protocol.Rendering.request_window_paint_locked
              (self.is_paint_pending, self.paint_rearm_pending);
          settle_context  := self.context;
          settle_identity := self.identity;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (settle_token);
          raise;
      end;
      Guiyom.Widget.release (settle_token);

      if settle_visual and then
         settle_context /= null and then
         settle_identity /= Guiyom.NULL_WINDOW_IDENTITY
      then
        declare
          accepted : constant Boolean :=
            Guiyom.Session.Widget_Bridge.request_window_visual_opportunity
              (settle_context.all, settle_identity);
          pragma unreferenced (accepted);
        begin
          null;
        end;
      end if;
    end settle_after_schedule_failure;
  begin
    self.acquire (lock_token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
         self.animation_requested
      then
        context  := self.context;
        identity := self.identity;
        deadline := self.animation_next_at;

        if deadline = Time_Last then
          raise Program_Error with
            "Guiyom.Widget.Window: active animation without deadline";
        elsif now < deadline then
          -- Another Window-local temporal purpose woke this Window first.
          -- Preserve the animation's own later frame deadline.
          rearm := True;
        else
          active := Guiyom.Widget.advance_animation_subtree
            (Guiyom.Widget.Object'class(self));
          self.animation_requested := active;
          self.is_layout_pending := True;
          geometry :=
            (x      => self.x,
             y      => self.y,
             width  => self.width,
             height => self.height);
          self.dirty_rect := Guiyom.union_rect
            (self.dirty_rect, (0, 0, geometry.width, geometry.height));
          schedule_visual :=
            Guiyom.Protocol.Rendering.request_window_paint_locked
              (self.is_paint_pending, self.paint_rearm_pending);

          if active then
            declare
              cadence_deadline : constant Time :=
                deadline + To_Time_Span (ANIMATION_FRAME_INTERVAL);
            begin
              self.animation_next_at :=
                (if cadence_deadline <= now
                 then now + To_Time_Span (ANIMATION_FRAME_INTERVAL)
                 else cadence_deadline);
              deadline := self.animation_next_at;
              rearm := True;
            end;
          else
            self.animation_next_at := Time_Last;
            deadline := Time_Last;
          end if;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    if schedule_visual and then
       context /= null and then
       identity /= Guiyom.NULL_WINDOW_IDENTITY
    then
      declare
        accepted : constant Boolean :=
          Guiyom.Session.Widget_Bridge.request_window_visual_opportunity
            (context.all, identity);
        pragma unreferenced (accepted);
      begin
        null;
      end;
    end if;

    if rearm and then
       context /= null and then
       identity /= Guiyom.NULL_WINDOW_IDENTITY and then
       not Guiyom.Session.Widget_Bridge.request_window_temporal_deadline
         (context.all, identity, deadline)
    then
      settle_after_schedule_failure;
    end if;
  end advance_animation_tick;

  function add_overlay
    (self                    : in out Object;
     widget                  : Guiyom.Widget.Widget_Access;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     owner                   : Guiyom.Widget.Widget_Access := null;
     close_on_outside_press  : Boolean := False;
     consume_owner_press     : Boolean := True)
  return Overlay_Id
  is
    id                    : Overlay_Id;
    self_ref : constant Guiyom.Widget.Widget_Access
             := Guiyom.Widget.Widget_Access'(self'unchecked_access);
    self_retained         : Boolean := False;
    candidate_token       : Guiyom.Widget.Lock_Token;
    candidate_locked      : Boolean := False;
    rollback_focus        : Guiyom.Widget.Focus_Transition;
    lock_token            : Guiyom.Widget.Lock_Token;
    owner_ref             : Guiyom.Widget.Widget_Access := owner;
    previous_image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    widget_retained       : Boolean := False;
    owner_retained        : Boolean := False;
    binding_prepared      : Boolean := False;
    parent_published      : Boolean := False;
    ownership_transferred : Boolean := False;
    cleanup_failed        : Boolean := False;
    first_failure         : Ada.Exceptions.Exception_Occurrence;
    cleanup_error         : Ada.Exceptions.Exception_Occurrence;
  begin
    if widget = null then
      return NULL_OVERLAY_ID;
    end if;

    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      return NULL_OVERLAY_ID;
    end if;

    -- Compact is immutable after private construction. This composition
    -- admits only its qualified popup-chain panes, never unrelated overlays.
    -- Reject before binding, adoption, or acquiring a candidate owner.
    if self.compact_panes then
      self_retained := False;
      Guiyom.Widget.release_live(self_ref);
      return NULL_OVERLAY_ID;
    end if;

    widget_retained := Guiyom.Widget.retain_live (widget);
    if not widget_retained then
      self_retained := False;
      Guiyom.Widget.release_live (self_ref);
      return NULL_OVERLAY_ID;
    end if;

    widget.acquire (candidate_token);
    candidate_locked := True;
    if widget.parent /= null then
      raise Program_Error with
        "Guiyom.Widget.Window: overlay widget already has a parent";
    end if;
    candidate_locked := False;
    Guiyom.Widget.release (candidate_token);

    if owner_ref /= null then
      owner_retained := Guiyom.Widget.retain_live (owner_ref);
      if not owner_retained then
        owner_ref := null;
      end if;
    end if;

    previous_image_factory := Guiyom.Widget.get_image_resource_factory (widget.all);
    Guiyom.Widget.bind_image_resource_factory
      (widget.all,
       Guiyom.Widget.get_image_resource_factory
         (Guiyom.Widget.Object'class(self)));
    binding_prepared := True;

    widget.acquire (candidate_token);
    candidate_locked := True;
    if widget.parent /= null or else
       widget.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
    then
      raise Program_Error with
        "Guiyom.Widget.Window: overlay candidate attachment is no longer valid";
    end if;
    self.acquire (lock_token);
    begin
      if self.next_overlay_id = NULL_OVERLAY_ID or else
         self.next_overlay_id = Overlay_Id'last
      then
        raise Program_Error with
          "Guiyom.Widget.Window: overlay id space exhausted";
      end if;

      id                   := self.next_overlay_id;
      self.next_overlay_id := Overlay_Id'succ (self.next_overlay_id);

      Guiyom.Widget.set_parent_reference
        (Guiyom.Widget.Object(widget.all),
         Guiyom.Widget.Widget_Access'(self'unchecked_access));
      parent_published := True;
      candidate_locked := False;
      Guiyom.Widget.release (candidate_token);

      widget.arrange
        ((x      => x,
          y      => y,
          width  => widget.get_width,
          height => widget.get_height));

      self.overlays.append
        (Overlay_Entry'
           (id     => id,
            active => True,
            widget => widget,
            owner  => owner_ref,
            x      => x,
            y      => y,
            close_on_outside_press   => close_on_outside_press,
            dismiss_on_owner_press   => True,
            consume_owner_press      => consume_owner_press,
            widget_ownership_pending => True,
            widget_retain_pending    => True,
            owner_retain_pending     => owner_ref /= null,
            trap_tab                 => False,
            follow_owner_layout      => False,
            after_layout             => null,
            focus_return_target      => null,
          empty_focus_generation => Guiyom.Widget.Focus.NO_GENERATION,
            focus_redirect_pending   => False,
            restore_focus_on_cleanup => False,
            cleanup_in_progress      => False));
      ownership_transferred := True;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    -- The overlay now owns the retained Widget/owner references.
    widget_retained := False;
    owner_retained  := False;
    self.repaint;
    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
    return id;
  exception
    when failure : others =>
      Ada.Exceptions.save_occurrence (first_failure, failure);
      if candidate_locked then
        candidate_locked := False;
        begin
          Guiyom.Widget.release (candidate_token);
        exception
          when others =>
            null;
        end;
      end if;

      if not ownership_transferred then
        if parent_published then
          begin
            rollback_popup_preparation (self, widget, rollback_focus);
          exception
            when cleanup_failure : others =>
              if not cleanup_failed then
                Ada.Exceptions.save_occurrence (cleanup_error, cleanup_failure);
                cleanup_failed := True;
              end if;
          end;
        end if;

        Guiyom.Widget.complete_focus_transition
          (rollback_focus, suppress_failure => True);

        if binding_prepared then
          begin
            Guiyom.Widget.bind_image_resource_factory
              (widget.all, previous_image_factory);
          exception
            when cleanup_failure : others =>
              if not cleanup_failed then
                Ada.Exceptions.save_occurrence (cleanup_error, cleanup_failure);
                cleanup_failed := True;
              end if;
          end;
        end if;

        if owner_retained and then owner_ref /= null then
          begin
            Guiyom.Widget.release_live (owner_ref);
          exception
            when cleanup_failure : others =>
              if not cleanup_failed then
                Ada.Exceptions.save_occurrence (cleanup_error, cleanup_failure);
                cleanup_failed := True;
              end if;
          end;
        end if;

        if widget_retained then
          begin
            Guiyom.Widget.release_live (widget);
          exception
            when cleanup_failure : others =>
              if not cleanup_failed then
                Ada.Exceptions.save_occurrence (cleanup_error, cleanup_failure);
                cleanup_failed := True;
              end if;
          end;
        end if;
      end if;

      if self_retained then
        self_retained := False;
        begin
          Guiyom.Widget.release_live (self_ref);
        exception
          when cleanup_failure : others =>
            if not cleanup_failed then
              Ada.Exceptions.save_occurrence (cleanup_error, cleanup_failure);
              cleanup_failed := True;
            end if;
        end;
      end if;

      if cleanup_failed then
        Ada.Exceptions.raise_exception
          (Ada.Exceptions.exception_identity (first_failure),
           "Guiyom.Widget.Window: overlay failure cleanup failed; primary=" &
           Ada.Exceptions.exception_name (first_failure) &
           ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
      end if;
      Ada.Exceptions.reraise_occurrence (first_failure);
  end add_overlay;

  function tooltip_snapshot_text
    (snapshot : Guiyom.Widget.Tooltip_Text_Snapshot) return String is
  begin
    if snapshot.length = 0 then
      return "";
    end if;
    return snapshot.bytes (1 .. snapshot.length);
  end tooltip_snapshot_text;

  function tooltip_overlay_index_locked
    (self : Object) return Natural is
  begin
    if self.tooltip_overlay_id = NULL_OVERLAY_ID or else self.overlays.is_empty then
      return 0;
    end if;

    for index in self.overlays.first_index .. self.overlays.last_index loop
      if self.overlays(index).id = self.tooltip_overlay_id then
        return Natural(index);
      end if;
    end loop;
    return 0;
  end tooltip_overlay_index_locked;

  function tooltip_overlay_active_locked (self : Object) return Boolean
  is
    index : constant Natural := tooltip_overlay_index_locked (self);
  begin
    return index /= 0 and then
      self.overlays(Positive(index)).active and then
      self.tooltip_view /= null and then
      Guiyom.Widget.Object(self.tooltip_view.all).is_visible;
  end tooltip_overlay_active_locked;

  function saturating_add_coord
    (left  : Guiyom.Coord;
     right : Guiyom.Coord) return Guiyom.Coord is
  begin
    if right > 0 and then left > Guiyom.Coord'last - right then
      return Guiyom.Coord'last;
    elsif right < 0 and then left < Guiyom.Coord'first - right then
      return Guiyom.Coord'first;
    end if;
    return left + right;
  end saturating_add_coord;

  function capture_tooltip_source_metadata_locked
    (root             : Guiyom.Widget.Widget_Access;
     source           : Guiyom.Widget.Widget_Access;
     require_hit_test : Boolean;
     text_revision    : out Guiyom.Widget.Tooltip_Text_Revision;
     anchor_x         : out Guiyom.Coord;
     anchor_y         : out Guiyom.Coord;
     source_height    : out Guiyom.Extent) return Boolean
  is
    current     : Guiyom.Widget.Widget_Access := source;
    text_length : Natural := 0;
  begin
    text_revision := Guiyom.Widget.INITIAL_TOOLTIP_TEXT_REVISION;
    anchor_x      := 0;
    anchor_y      := 0;
    source_height := 0;

    if root = null or else source = null then
      return False;
    end if;

    declare
      source_item : Guiyom.Widget.Object renames Guiyom.Widget.Object(source.all);
    begin
      if source_item.tooltip_text = null or else
         source_item.height < 0 or else
         (require_hit_test and then not source_item.hit_test_enabled)
      then
        return False;
      end if;

      text_length := source_item.tooltip_text.all'length;
      if text_length = 0 or else
         text_length > Guiyom.Widget.MAX_TOOLTIP_TEXT_BYTES
      then
        return False;
      end if;

      text_revision := source_item.tooltip_revision;
      source_height := Guiyom.Extent(source_item.height);
    end;

    loop
      if current = null then
        return False;
      end if;

      declare
        item : Guiyom.Widget.Object renames Guiyom.Widget.Object(current.all);
      begin
        if item.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
           not item.is_visible
        then
          return False;
        end if;

        exit when current = root;
        anchor_x := saturating_add_coord (anchor_x, item.x);
        anchor_y := saturating_add_coord (anchor_y, item.y);
        current  := item.parent;
      end;
    end loop;

    return True;
  end capture_tooltip_source_metadata_locked;

  procedure copy_tooltip_source_text_locked
    (source   : not null Guiyom.Widget.Widget_Access;
     snapshot : out Guiyom.Widget.Tooltip_Text_Snapshot)
  is
    source_item : Guiyom.Widget.Object renames Guiyom.Widget.Object(source.all);
  begin
    if source_item.tooltip_text = null or else
       source_item.tooltip_text.all'length = 0 or else
       source_item.tooltip_text.all'length > Guiyom.Widget.MAX_TOOLTIP_TEXT_BYTES
    then
      raise Program_Error with
        "Guiyom.Widget.Window: Tooltip metadata changed under LCBS";
    end if;

    snapshot.length := source_item.tooltip_text.all'length;
    snapshot.bytes (1 .. snapshot.length) := source_item.tooltip_text.all;
  end copy_tooltip_source_text_locked;

  function focus_source_matches_locked
    (self           : Object;
     source         : Guiyom.Widget.Widget_Access;
     retained_focus : out Guiyom.Widget.Widget_Access) return Boolean is
  begin
    retained_focus := null;
    if not self.is_focused then
      return False;
    end if;

    retained_focus := self.focus.get_focused_widget;
    return retained_focus = source and then
      Guiyom.Widget.Object(source.all).focus_visible;
  end focus_source_matches_locked;

  function try_acquire_tooltip_source
    (source : Guiyom.Widget.Widget_Access;
     token  : in out Guiyom.Widget.Lock_Token) return Boolean
  is
    committed : Boolean := False;
  begin
    if source = null then
      return False;
    end if;

    begin
      Guiyom.Widget.begin_boundary_acquire (source.all, token);
    exception
      when Program_Error =>
        -- A logically retiring source can retain storage after its cached LCBS
        -- boundary has already become stale. Treat that as ineligible rather
        -- than converting a normal destroy race into input-dispatch failure.
        return False;
    end;

    Guiyom.Widget.try_complete_boundary_acquire
      (source.all, token, committed);
    return committed;
  exception
    when others =>
      if token.state = Guiyom.Protocol.Locking.Acquiring then
        Guiyom.Widget.abort_boundary_acquire (token);
      elsif token.state = Guiyom.Protocol.Locking.Active then
        Guiyom.Widget.release (token);
      end if;
      raise;
  end try_acquire_tooltip_source;

  procedure capture_tooltip_window_state
    (self                   : in out Object;
     size                   : out Guiyom.Size;
     theme                  : out Guiyom.Theme.Definition;
     theme_revision         : out Guiyom.Theme.Revision;
     configuration_revision : out
       Guiyom.Protocol.Window_Control.Configuration_Revision)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         self.theme_definition = null
      then
        size := (width => 0, height => 0);
        theme := Guiyom.Theme.default_definition;
        theme_revision := Guiyom.Theme.INITIAL_REVISION;
        configuration_revision :=
          Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
      else
        size :=
          (width  => (if self.width > 0 then Guiyom.Extent(self.width) else 0),
           height => (if self.height > 0 then Guiyom.Extent(self.height) else 0));
        theme := self.theme_definition.all;
        theme_revision := self.theme_revision;
        configuration_revision := self.surface_configuration.revision;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_tooltip_window_state;

  procedure destroy_unpublished_tooltip_view
    (view     : in out Tooltip_View_Access;
     retained : in out Boolean)
  is
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(view);
    hold   : constant Guiyom.Widget.Widget_Access := widget;
  begin
    if view = null then
      retained := False;
      return;
    end if;

    begin
      Guiyom.Widget.destroy (widget);
    exception
      when others =>
        if retained and then hold /= null then
          retained := False;
          Guiyom.Widget.release_live (hold);
        end if;
        raise;
    end;

    view := null;
    if retained and then hold /= null then
      retained := False;
      Guiyom.Widget.release_live (hold);
    end if;
  end destroy_unpublished_tooltip_view;

  procedure ensure_tooltip_view
    (self : in out Object;
     view : out Tooltip_View_Access)
  is
    candidate        : Tooltip_View_Access := null;
    candidate_widget : Guiyom.Widget.Widget_Access := null;
    retained         : Boolean := False;
    transferred      : Boolean := False;
    inject_failure   : Boolean := False;
    id               : Overlay_Id := NULL_OVERLAY_ID;
    token            : Guiyom.Widget.Lock_Token;
  begin
    view := null;

    self.acquire (token);
    begin
      if self.tooltip_view /= null then
        if tooltip_overlay_index_locked (self) = 0 then
          raise Program_Error with
            "Guiyom.Widget.Window: Tooltip view lost overlay ownership";
        end if;
        view := self.tooltip_view;
      elsif self.fail_next_tooltip_construction_for_test then
        self.fail_next_tooltip_construction_for_test := False;
        inject_failure := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if inject_failure then
      raise Storage_Error with
        "Guiyom.Widget.Window: injected Tooltip construction failure";
    elsif view /= null then
      return;
    end if;

    candidate := create_tooltip_view;
    candidate_widget := Guiyom.Widget.Widget_Access(candidate);
    Guiyom.Widget.set_parent_reference
      (Guiyom.Widget.Object(candidate.all),
       Guiyom.Widget.Widget_Access'(self'unchecked_access));

    retained := Guiyom.Widget.retain_live (candidate_widget);
    if not retained then
      destroy_unpublished_tooltip_view (candidate, retained);
      raise Program_Error with
        "Guiyom.Widget.Window: Tooltip view could not be retained";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget.Window: Tooltip publication requires an Alive Window";
      elsif self.tooltip_view /= null then
        view := self.tooltip_view;
      else
        if self.next_overlay_id = NULL_OVERLAY_ID or else
           self.next_overlay_id = Overlay_Id'last
        then
          raise Program_Error with
            "Guiyom.Widget.Window: overlay id space exhausted";
        end if;

        id := self.next_overlay_id;
        self.overlays.append
          (Overlay_Entry'
             (id     => id,
              -- Overlay active denotes cleanup ownership. Tooltip visual
              -- visibility is carried by the private Widget itself so this one
              -- entry can be reused instead of destroyed on every retirement.
              active => True,
              widget => candidate_widget,
              owner  => null,
              x      => 0,
              y      => 0,
              close_on_outside_press   => False,
              dismiss_on_owner_press   => True,
              consume_owner_press      => False,
              widget_ownership_pending => True,
              widget_retain_pending    => True,
              owner_retain_pending     => False,
              trap_tab                 => False,
             follow_owner_layout      => False,
             after_layout             => null,
              focus_return_target      => null,
          empty_focus_generation => Guiyom.Widget.Focus.NO_GENERATION,
              focus_redirect_pending   => False,
              restore_focus_on_cleanup => False,
              cleanup_in_progress      => False));
        self.next_overlay_id := Overlay_Id'succ (id);
        self.tooltip_view       := candidate;
        self.tooltip_overlay_id := id;
        view                    := candidate;
        transferred             := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        destroy_unpublished_tooltip_view (candidate, retained);
        raise;
    end;
    Guiyom.Widget.release (token);

    if transferred then
      candidate := null;
      retained  := False;
    else
      destroy_unpublished_tooltip_view (candidate, retained);
    end if;
  end ensure_tooltip_view;

  function prepare_tooltip_view
    (self                   : in out Object;
     snapshot               : Guiyom.Widget.Tooltip_Text_Snapshot;
     source_x               : Guiyom.Coord;
     source_y               : Guiyom.Coord;
     source_height          : Guiyom.Extent;
     view                   : not null Tooltip_View_Access;
     x                      : out Guiyom.Coord;
     y                      : out Guiyom.Coord;
     window_size            : out Guiyom.Size;
     theme_revision         : out Guiyom.Theme.Revision;
     configuration_revision : out
       Guiyom.Protocol.Window_Control.Configuration_Revision) return Boolean
  is
    before_size      : Guiyom.Size;
    after_size       : Guiyom.Size;
    before_theme     : Guiyom.Theme.Definition;
    after_theme      : Guiyom.Theme.Definition;
    before_revision  : Guiyom.Theme.Revision;
    after_revision   : Guiyom.Theme.Revision;
    before_config    : Guiyom.Protocol.Window_Control.Configuration_Revision;
    after_config     : Guiyom.Protocol.Window_Control.Configuration_Revision;
    result           : Guiyom.Measure_Result;
    wrap_width       : Guiyom.Extent;
    spacing          : Guiyom.Extent;
    below_y          : Guiyom.Coord;
    above_y          : Guiyom.Coord;
    popup_height     : Guiyom.Coord;
    window_height    : Guiyom.Coord;
  begin
    x := 0;
    y := 0;
    window_size := (width => 0, height => 0);
    theme_revision := Guiyom.Theme.INITIAL_REVISION;
    configuration_revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;

    capture_tooltip_window_state
      (self, before_size, before_theme, before_revision, before_config);
    if before_size.width = 0 or else before_size.height = 0 then
      return False;
    end if;

    set_tooltip_view_text (view.all, tooltip_snapshot_text (snapshot));
    wrap_width := Guiyom.Extent'min (320, before_size.width);
    view.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.finite_limit (wrap_width)),
        vertical =>
          (minimum => 0, maximum => Guiyom.unbounded_limit)));
    result := view.get_measure_result;

    if result.preferred.width = 0 or else result.preferred.height = 0 or else
       result.preferred.width > before_size.width or else
       result.preferred.height > before_size.height
    then
      return False;
    end if;

    capture_tooltip_window_state
      (self, after_size, after_theme, after_revision, after_config);
    if before_size.width /= after_size.width or else
       before_size.height /= after_size.height or else
       before_revision /= after_revision or else
       before_config /= after_config
    then
      return False;
    end if;

    spacing := after_theme.metrics.control_spacing;
    x := clamp_popup_position
      (source_x, after_size.width, result.preferred.width);

    declare
      below_offset : constant Guiyom.Extent :=
        Guiyom.Widget.saturating_add (source_height, spacing);
      above_offset : constant Guiyom.Extent :=
        Guiyom.Widget.saturating_add (spacing, result.preferred.height);

      function add_saturated
        (value  : Guiyom.Coord;
         amount : Guiyom.Extent) return Guiyom.Coord
      is
        amount_coord : constant Guiyom.Coord := Guiyom.Coord(amount);
      begin
        if value > Guiyom.Coord'last - amount_coord then
          return Guiyom.Coord'last;
        end if;
        return value + amount_coord;
      end add_saturated;

      function subtract_saturated
        (value  : Guiyom.Coord;
         amount : Guiyom.Extent) return Guiyom.Coord
      is
        amount_coord : constant Guiyom.Coord := Guiyom.Coord(amount);
      begin
        if value < Guiyom.Coord'first + amount_coord then
          return Guiyom.Coord'first;
        end if;
        return value - amount_coord;
      end subtract_saturated;
    begin
      below_y       := add_saturated (source_y, below_offset);
      above_y       := subtract_saturated (source_y, above_offset);
      popup_height  := Guiyom.Coord(result.preferred.height);
      window_height := Guiyom.Coord(after_size.height);
    end;

    if below_y >= 0 and then below_y <= window_height - popup_height then
      y := below_y;
    elsif above_y >= 0 and then above_y <= window_height - popup_height then
      y := above_y;
    else
      y := clamp_popup_position
        (below_y, after_size.height, result.preferred.height);
    end if;

    view.arrange
      ((x      => x,
        y      => y,
        width  => Guiyom.Coord(result.preferred.width),
        height => Guiyom.Coord(result.preferred.height)));

    window_size            := after_size;
    theme_revision         := after_revision;
    configuration_revision := after_config;
    return True;
  end prepare_tooltip_view;

  procedure retire_tooltip
    (self             : Ref;
     schedule_repaint : Boolean := True)
  is
    old_source : Guiyom.Widget.Widget_Access := null;
    changed    : Boolean := False;
    index      : Natural := 0;
    token      : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      old_source := self.tooltip_source;
      changed := old_source /= null or else tooltip_overlay_active_locked (self.all);

      self.tooltip_source  := null;
      self.tooltip_trigger := No_Tooltip_Trigger;
      self.active_tooltip_text.length := 0;
      self.tooltip_source_text_revision :=
        Guiyom.Widget.INITIAL_TOOLTIP_TEXT_REVISION;
      self.tooltip_theme_revision := Guiyom.Theme.INITIAL_REVISION;
      self.tooltip_configuration_revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
      self.tooltip_window_size   := (width => 0, height => 0);
      self.tooltip_source_x      := 0;
      self.tooltip_source_y      := 0;
      self.tooltip_source_height := 0;

      index := tooltip_overlay_index_locked (self.all);
      if index /= 0 and then self.tooltip_view /= null then
        Guiyom.Widget.Object(self.tooltip_view.all).is_visible := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if old_source /= null then
      Guiyom.Widget.release_live (old_source);
    end if;

    if changed and then schedule_repaint then
      self.repaint;
    end if;
  end retire_tooltip;

  procedure activate_tooltip
    (self             : Ref;
     source           : Guiyom.Widget.Widget_Access;
     trigger          : Tooltip_Trigger_Kind;
     schedule_repaint : Boolean := True)
  is
    snapshot            : Guiyom.Widget.Tooltip_Text_Snapshot;
    source_revision     : Guiyom.Widget.Tooltip_Text_Revision :=
      Guiyom.Widget.INITIAL_TOOLTIP_TEXT_REVISION;
    verification_revision : Guiyom.Widget.Tooltip_Text_Revision :=
      Guiyom.Widget.INITIAL_TOOLTIP_TEXT_REVISION;
    view                : Tooltip_View_Access := null;
    source_retained     : Boolean := False;
    source_token        : Guiyom.Widget.Lock_Token;
    focus_check         : Guiyom.Widget.Widget_Access := null;
    no_change           : Boolean := False;
    eligible            : Boolean := False;
    committed           : Boolean := False;
    source_locked       : Boolean := False;
    overlay_index       : Natural := 0;
    source_x            : Guiyom.Coord := 0;
    source_y            : Guiyom.Coord := 0;
    source_height       : Guiyom.Extent := 0;
    verification_x      : Guiyom.Coord := 0;
    verification_y      : Guiyom.Coord := 0;
    verification_height : Guiyom.Extent := 0;
    x                   : Guiyom.Coord := 0;
    y                   : Guiyom.Coord := 0;
    prepared_size       : Guiyom.Size := (width => 0, height => 0);
    prepared_theme      : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    prepared_config     : Guiyom.Protocol.Window_Control.Configuration_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
  begin
    if source = null or else trigger = No_Tooltip_Trigger then
      retire_tooltip (self, schedule_repaint);
      return;
    end if;

    source_retained := Guiyom.Widget.retain_live (source);
    if not source_retained then
      retire_tooltip (self, schedule_repaint);
      return;
    end if;

    for attempt in 1 .. 2 loop
      no_change       := False;
      eligible        := False;
      committed       := False;
      source_locked   := False;
      focus_check     := null;
      snapshot.length    := 0;
      source_revision    := Guiyom.Widget.INITIAL_TOOLTIP_TEXT_REVISION;

      source_locked := try_acquire_tooltip_source (source, source_token);
      if not source_locked then
        retire_tooltip (self, schedule_repaint);
        source_retained := False;
        Guiyom.Widget.release_live (source);
        return;
      end if;

      begin
        eligible :=
          source_token.target /= null and then
          source_token.target.all in Object'class and then
          Ref(source_token.target) = self and then
          self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
          not self.compact_panes and then self.popup_chain_depth = 0;

        if eligible then
          eligible := capture_tooltip_source_metadata_locked
            (root             => source_token.target,
             source           => source,
             require_hit_test => trigger = Pointer_Tooltip_Trigger,
             text_revision    => source_revision,
             anchor_x         => source_x,
             anchor_y         => source_y,
             source_height    => source_height);
        end if;

        if eligible and then trigger = Focus_Tooltip_Trigger then
          eligible := focus_source_matches_locked (self.all, source, focus_check);
        end if;

        if eligible and then trigger = Focus_Tooltip_Trigger and then
           self.tooltip_trigger = Pointer_Tooltip_Trigger and then
           self.tooltip_source /= null
        then
          eligible  := False;
          no_change := True;
        elsif eligible and then
              self.tooltip_source = source and then
              self.tooltip_trigger = trigger and then
              self.tooltip_source_text_revision = source_revision and then
              self.tooltip_theme_revision = self.theme_revision and then
              self.tooltip_configuration_revision =
                self.surface_configuration.revision and then
              self.tooltip_window_size.width =
                (if self.width > 0 then Guiyom.Extent(self.width) else 0) and then
              self.tooltip_window_size.height =
                (if self.height > 0 then Guiyom.Extent(self.height) else 0) and then
              self.tooltip_source_x = source_x and then
              self.tooltip_source_y = source_y and then
              self.tooltip_source_height = source_height and then
              tooltip_overlay_active_locked (self.all)
        then
          no_change := True;
        end if;

        if eligible and then not no_change then
          copy_tooltip_source_text_locked (source, snapshot);
        end if;
      exception
        when others =>
          Guiyom.Widget.release (source_token);
          source_locked := False;
          if focus_check /= null then
            Guiyom.Widget.release_live (focus_check);
            focus_check := null;
          end if;
          raise;
      end;
      Guiyom.Widget.release (source_token);
      source_locked := False;
      if focus_check /= null then
        Guiyom.Widget.release_live (focus_check);
        focus_check := null;
      end if;

      if no_change then
        source_retained := False;
        Guiyom.Widget.release_live (source);
        return;
      elsif not eligible then
        retire_tooltip (self, schedule_repaint);
        source_retained := False;
        Guiyom.Widget.release_live (source);
        return;
      end if;

      retire_tooltip (self, schedule_repaint);
      ensure_tooltip_view (self.all, view);

      if not prepare_tooltip_view
        (self.all,
         snapshot,
         source_x,
         source_y,
         source_height,
         view,
         x,
         y,
         prepared_size,
         prepared_theme,
         prepared_config)
      then
        source_retained := False;
        Guiyom.Widget.release_live (source);
        return;
      end if;

      verification_revision := Guiyom.Widget.INITIAL_TOOLTIP_TEXT_REVISION;
      source_locked := try_acquire_tooltip_source (source, source_token);
      if source_locked then
        begin
          eligible :=
            source_token.target /= null and then
            source_token.target.all in Object'class and then
            Ref(source_token.target) = self and then
            self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
            self.popup_chain_depth = 0;

          if eligible then
            eligible := capture_tooltip_source_metadata_locked
              (root             => source_token.target,
               source           => source,
               require_hit_test => trigger = Pointer_Tooltip_Trigger,
               text_revision    => verification_revision,
               anchor_x         => verification_x,
               anchor_y         => verification_y,
               source_height    => verification_height) and then
              verification_revision = source_revision and then
              verification_x = source_x and then
              verification_y = source_y and then
              verification_height = source_height and then
              self.theme_revision = prepared_theme and then
              self.surface_configuration.revision = prepared_config and then
              self.width = Guiyom.Coord(prepared_size.width) and then
              self.height = Guiyom.Coord(prepared_size.height);
          end if;

          if eligible and then trigger = Focus_Tooltip_Trigger then
            eligible := focus_source_matches_locked (self.all, source, focus_check);
          end if;

          if eligible and then trigger = Focus_Tooltip_Trigger and then
             self.tooltip_trigger = Pointer_Tooltip_Trigger and then
             self.tooltip_source /= null
          then
            eligible := False;
          end if;

          overlay_index := tooltip_overlay_index_locked (self.all);
          if eligible and then overlay_index /= 0 and then self.tooltip_view = view then
            self.overlays(Positive(overlay_index)).x := x;
            self.overlays(Positive(overlay_index)).y := y;
            Guiyom.Widget.Object(view.all).is_visible := True;
            self.tooltip_source                 := source;
            self.tooltip_trigger                := trigger;
            self.active_tooltip_text            := snapshot;
            self.tooltip_source_text_revision   := source_revision;
            self.tooltip_theme_revision         := prepared_theme;
            self.tooltip_configuration_revision := prepared_config;
            self.tooltip_window_size            := prepared_size;
            self.tooltip_source_x               := source_x;
            self.tooltip_source_y               := source_y;
            self.tooltip_source_height          := source_height;
            committed := True;
          end if;
        exception
          when others =>
            Guiyom.Widget.release (source_token);
            source_locked := False;
            if focus_check /= null then
              Guiyom.Widget.release_live (focus_check);
              focus_check := null;
            end if;
            raise;
        end;
        Guiyom.Widget.release (source_token);
        source_locked := False;
        if focus_check /= null then
          Guiyom.Widget.release_live (focus_check);
          focus_check := null;
        end if;
      else
        eligible := False;
      end if;

      if committed then
        source_retained := False;
        if schedule_repaint then
          self.repaint;
        end if;
        return;
      elsif attempt = 2 then
        exit;
      end if;
    end loop;

    source_retained := False;
    Guiyom.Widget.release_live (source);
  exception
    when others =>
      if source_locked then
        Guiyom.Widget.release (source_token);
      end if;
      if focus_check /= null then
        Guiyom.Widget.release_live (focus_check);
      end if;
      if source_retained then
        Guiyom.Widget.release_live (source);
      end if;
      raise;
  end activate_tooltip;

  procedure activate_focus_tooltip (self : Ref)
  is
    target         : Guiyom.Widget.Widget_Access := null;
    pointer_active : Boolean := False;
    window_focused : Boolean := False;
    token          : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      window_focused := self.is_focused;
      pointer_active :=
        self.tooltip_trigger = Pointer_Tooltip_Trigger and then
        self.tooltip_source /= null;
      if window_focused and then not pointer_active then
        target := self.focus.get_focused_widget;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        if target /= null then
          Guiyom.Widget.release_live (target);
        end if;
        raise;
    end;
    Guiyom.Widget.release (token);

    if pointer_active then
      return;
    elsif not window_focused or else target = null then
      retire_tooltip (self);
      return;
    end if;

    begin
      activate_tooltip (self, target, Focus_Tooltip_Trigger);
    exception
      when others =>
        Guiyom.Widget.release_live (target);
        raise;
    end;
    Guiyom.Widget.release_live (target);
  end activate_focus_tooltip;

  procedure reconcile_active_tooltip (self : Ref)
  is
    source         : Guiyom.Widget.Widget_Access := null;
    trigger        : Tooltip_Trigger_Kind := No_Tooltip_Trigger;
    stale_source   : Boolean := False;
    boundary_probe : Guiyom.Widget.Boundary_Lease;
    token          : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.tooltip_source /= null then
        source := self.tooltip_source;

        -- The active Window retain keeps source storage valid while this LCBS
        -- boundary is held. Probe its cached boundary before taking a second
        -- liveness retain so cross-Window reparenting never nests the new root
        -- LCBS under this old Window LCBS.
        begin
          Guiyom.Widget.begin_boundary_acquire (source.all, boundary_probe);
        exception
          when Program_Error =>
            source       := null;
            stale_source := True;
        end;

        if not stale_source then
          if boundary_probe.target = Guiyom.Widget.Widget_Access(self) then
            Guiyom.Widget.abort_boundary_acquire (boundary_probe);
            if Guiyom.Widget.retain_live (source) then
              trigger := self.tooltip_trigger;
            else
              source       := null;
              stale_source := True;
            end if;
          else
            Guiyom.Widget.abort_boundary_acquire (boundary_probe);
            source       := null;
            stale_source := True;
          end if;
        end if;
      end if;
    exception
      when others =>
        if boundary_probe.state = Guiyom.Protocol.Locking.Acquiring then
          Guiyom.Widget.abort_boundary_acquire (boundary_probe);
        end if;
        Guiyom.Widget.release (token);
        if source /= null and then trigger /= No_Tooltip_Trigger then
          Guiyom.Widget.release_live (source);
        end if;
        raise;
    end;
    Guiyom.Widget.release (token);

    if stale_source then
      retire_tooltip (self, schedule_repaint => False);
    elsif source /= null then
      begin
        activate_tooltip
          (self, source, trigger, schedule_repaint => False);
      exception
        when others =>
          Guiyom.Widget.release_live (source);
          raise;
      end;
      Guiyom.Widget.release_live (source);
    end if;
  end reconcile_active_tooltip;

  procedure remove_overlay
    (self : in out Object;
     id   : Overlay_Id)
  is
    lock_token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (lock_token);
    begin
      mark_overlay_for_removal (self, id);
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);
    drain_overlay_cleanups (self);

    self.repaint;
  end remove_overlay;

  procedure show_popup
    (self                   : in out Object;
     popup                  : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     owner                  : Guiyom.Widget.Widget_Access := null;
     dismiss_on_owner_press : Boolean := True;
     trap_tab               : Boolean := False;
     restore_focus          : Boolean := False;
     focus_return_target    : Guiyom.Widget.Widget_Access := null;
     follow_owner_layout    : Boolean := False;
     after_layout           : Guiyom.Widget.Window.Presentation.Popup_After_Layout_Callback := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    owner_ref             : constant Guiyom.Widget.Widget_Access := owner;
    retirement : Compact_Input_Retirement;
    previous_pane : Guiyom.Widget.Widget_Access := null;
    popup_x               : Guiyom.Coord := x;
    popup_y               : Guiyom.Coord := y;
    lock_token            : Guiyom.Widget.Lock_Token;
    candidate_token       : Guiyom.Widget.Lock_Token;
    candidate_locked      : Boolean := False;
    self_retained         : Boolean := False;
    popup_retained        : Boolean := False;
    owner_retained        : Boolean := False;
    focus_return_hold     : Guiyom.Widget.Widget_Access := null;
    focus_return_retained : Boolean := False;
    focus_token           : Guiyom.Widget.Lock_Token;
    rollback_focus        : Guiyom.Widget.Focus_Transition;
    candidate_prepared    : Boolean := False;
    ownership_transferred : Boolean := False;
    rollback_failed       : Boolean := False;
    binding_prepared      : Boolean := False;
    previous_image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
  begin
    if popup = null then
      return;
    end if;
    if follow_owner_layout and then owner_ref = null then
      raise Program_Error with
        "Guiyom.Widget.Window: live popup layout requires an owner";
    end if;
    if after_layout /= null and then owner_ref = null then
      raise Program_Error with
        "Guiyom.Widget.Window: popup after-layout callback requires an owner";
    end if;

    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Widget.Window: popup Window must be alive";
    end if;

    drain_overlay_cleanups (self);

    popup_retained := Guiyom.Widget.retain_live (popup);
    if not popup_retained then
      raise Program_Error with
        "Guiyom.Widget.Window: popup widget must be alive";
    end if;

    if owner_ref /= null then
      owner_retained := Guiyom.Widget.retain_live (owner_ref);
      if not owner_retained then
        raise Program_Error with
          "Guiyom.Widget.Window: popup owner must be alive";
      end if;
    end if;

    if restore_focus then
      if focus_return_target /= null then
        focus_return_retained :=
          Guiyom.Widget.retain_live (focus_return_target);
        if not focus_return_retained then
          raise Program_Error with
            "Guiyom.Widget.Window: popup focus-return target must be alive";
        end if;
        focus_return_hold := focus_return_target;

        focus_return_hold.acquire (focus_token);
        begin
          if focus_token.target = null or else
             focus_token.target.all not in Object'class or else
             Ref(focus_token.target) /= self'unchecked_access
          then
            raise Program_Error with
              "Guiyom.Widget.Window: popup focus-return target belongs to another Window";
          end if;
        exception
          when others =>
            Guiyom.Widget.release (focus_token);
            raise;
        end;
        Guiyom.Widget.release (focus_token);
      else
        self.acquire (lock_token);
        begin
          focus_return_hold := self.focus.get_focused_widget;
        exception
          when others =>
            Guiyom.Widget.release (lock_token);
            raise;
        end;
        Guiyom.Widget.release (lock_token);
        focus_return_retained := focus_return_hold /= null;
      end if;
    end if;

    previous_image_factory := Guiyom.Widget.get_image_resource_factory (popup.all);
    Guiyom.Widget.bind_image_resource_factory
      (popup.all,
       Guiyom.Widget.get_image_resource_factory
         (Guiyom.Widget.Object'class(self)));
    binding_prepared := True;

    popup.acquire (candidate_token);
    candidate_locked := True;
    self.acquire (lock_token);
    begin
      -- Transfer the release obligation before a possibly raising call.
      -- A scalar in-out flag does not copy back on an Ada exception.
      candidate_locked := False;
      prepare_popup_locked
        (self             => self,
         popup            => popup,
         x                => popup_x,
         y                => popup_y,
         candidate_token  => candidate_token,
         rollback_focus   => rollback_focus,
         anchor_owner     => (if follow_owner_layout then owner_ref else null),
         strict_parent    => (if self.strict_panes then self.strict_root else null),
         strict_row       => owner_ref,
         expected_control => expected_control,
         expected_publication => expected_publication);
      candidate_prepared := True;

      -- Linearization point: publication of the prepared entry, popup
      -- bookkeeping replacement, and previous-entry invalidation are observed
      -- under one Window boundary acquisition.
      previous_pane := presented_strict_pane_locked(self);
      replace_popup_locked
        (self                   => self,
         popup                  => popup,
         owner                  => owner_ref,
         x                      => popup_x,
         y                      => popup_y,
         dismiss_on_owner_press => dismiss_on_owner_press,
         trap_tab               => trap_tab,
         restore_focus          => restore_focus,
         focus_return_target    => focus_return_hold,
         follow_owner_layout    => follow_owner_layout,
         after_layout           => after_layout);
      ownership_transferred := True;
      focus_return_hold := null;
      focus_return_retained := False;
      prepare_compact_retirement_locked(self, previous_pane, lock_token, retirement);
    exception
      when others =>
        if candidate_prepared and then not ownership_transferred then
          begin
            rollback_popup_preparation (self, popup, rollback_focus);
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;

        Guiyom.Widget.release (lock_token);
        if rollback_failed then
          raise Program_Error with
            "Guiyom.Widget.Window: popup commit rollback failed";
        end if;
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    settle_compact_retirement(self, retirement);

    -- An interactive popup owns the transient interaction surface. Retire any
    -- Tooltip only after popup publication has linearized so a rejected popup
    -- leaves the previous Tooltip presentation unchanged.
    retire_tooltip (self'unchecked_access, schedule_repaint => False);

    -- Ownership transfer linearized under the Window boundary above.
    -- Anything that fails from this point onward must not look like a
    -- pre-publication failure to callers that still hold the candidate access.
    begin
      drain_overlay_cleanups (self);
      self.repaint;
    exception
      when others =>
        raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
          "Guiyom.Widget.Window: popup post-publication work failed";
    end;

    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      begin settle_compact_retirement(self, retirement);
      exception when others => rollback_failed := True; end;
      if candidate_locked then
        begin
          candidate_locked := False;
          Guiyom.Widget.release (candidate_token);
        exception
          when others =>
            rollback_failed := True;
        end;
      end if;

      Guiyom.Widget.complete_focus_transition
        (rollback_focus, suppress_failure => True);

      if not ownership_transferred then
        if binding_prepared then
          begin
            Guiyom.Widget.bind_image_resource_factory
              (popup.all, previous_image_factory);
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;

        if focus_return_retained and then focus_return_hold /= null then
          begin
            focus_return_retained := False;
            Guiyom.Widget.release_live (focus_return_hold);
            focus_return_hold := null;
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;

        if owner_retained then
          begin
            Guiyom.Widget.release_live (owner_ref);
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;
        if popup_retained then
          begin
            Guiyom.Widget.release_live (popup);
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;
      end if;

      if self_retained then
        begin
          Guiyom.Widget.release_live (self_ref);
        exception
          when others =>
            rollback_failed := True;
        end;
      end if;

      if ownership_transferred then
        raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
          "Guiyom.Widget.Window: popup failed after ownership transfer";
      end if;

      if rollback_failed then
        raise Program_Error with
          "Guiyom.Widget.Window: popup failure cleanup failed";
      end if;
      raise;
  end show_popup;

  procedure show_child_popup
    (self         : in out Object;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : not null Guiyom.Widget.Widget_Access;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     opening_row  : Guiyom.Widget.Widget_Access := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    retirement : Compact_Input_Retirement;
    previous_pane : Guiyom.Widget.Widget_Access := null;
    popup_x               : Guiyom.Coord := x;
    popup_y               : Guiyom.Coord := y;
    parent_depth          : Natural := 0;
    lock_token            : Guiyom.Widget.Lock_Token;
    candidate_token       : Guiyom.Widget.Lock_Token;
    candidate_locked      : Boolean := False;
    self_retained         : Boolean := False;
    parent_retained       : Boolean := False;
    row_retained          : Boolean := False;
    popup_retained        : Boolean := False;
    rollback_focus        : Guiyom.Widget.Focus_Transition;
    candidate_prepared    : Boolean := False;
    ownership_transferred : Boolean := False;
    rollback_failed       : Boolean := False;
    binding_prepared      : Boolean := False;
    previous_image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Widget.Window: popup Window must be alive";
    end if;

    parent_retained := Guiyom.Widget.retain_live (parent_popup);
    if not parent_retained then
      raise Program_Error with
        "Guiyom.Widget.Window: child popup parent must be alive";
    end if;

    if opening_row /= null then
      row_retained := Guiyom.Widget.retain_live (opening_row);
      if not row_retained then
        raise Program_Error with "Window: child opening row is not alive";
      end if;
    end if;
    -- Reject depth exhaustion and stale parent authority before touching the
    -- candidate. Commit revalidates both facts after candidate preparation.
    self.acquire (lock_token);
    begin
      validate_popup_state_locked (self);
      parent_depth := popup_chain_depth_for_widget_locked (self, parent_popup);
      if parent_depth = 0 then
        raise Program_Error with
          "Guiyom.Widget.Window: child popup parent is not in the active chain";
      elsif parent_depth >=
            (if self.strict_panes then
               Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH - 1
             else Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH)
      then
        if self.strict_panes then
          raise Guiyom.Widget.Window.Presentation.Popup_Not_Admitted;
        end if;
        raise Constraint_Error with
          "Guiyom.Widget.Window: popup chain depth limit exceeded";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    drain_overlay_cleanups (self);

    popup_retained := Guiyom.Widget.retain_live (popup);
    if not popup_retained then
      raise Program_Error with
        "Guiyom.Widget.Window: child popup widget must be alive";
    end if;

    previous_image_factory := Guiyom.Widget.get_image_resource_factory (popup.all);
    Guiyom.Widget.bind_image_resource_factory
      (popup.all,
       Guiyom.Widget.get_image_resource_factory
         (Guiyom.Widget.Object'class(self)));
    binding_prepared := True;

    popup.acquire (candidate_token);
    candidate_locked := True;
    self.acquire (lock_token);
    begin
      -- Transfer the release obligation before a possibly raising call.
      -- A scalar in-out flag does not copy back on an Ada exception.
      candidate_locked := False;
      prepare_popup_locked
        (self             => self,
         popup            => popup,
         x                => popup_x,
         y                => popup_y,
         candidate_token  => candidate_token,
         rollback_focus   => rollback_focus,
         strict_parent    => parent_popup,
         strict_row       => opening_row,
         expected_control => expected_control,
         expected_publication => expected_publication);
      candidate_prepared := True;

      previous_pane := presented_strict_pane_locked(self);
      replace_popup_child_locked
        (self         => self,
         parent_popup => parent_popup,
         popup        => popup,
         x            => popup_x,
         y            => popup_y,
         opening_row  => opening_row);
      ownership_transferred := True;
      row_retained := False;
      prepare_compact_retirement_locked(self, previous_pane, lock_token, retirement);
    exception
      when others =>
        if candidate_prepared and then not ownership_transferred then
          begin
            rollback_popup_preparation (self, popup, rollback_focus);
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;

        Guiyom.Widget.release (lock_token);
        if rollback_failed then
          raise Program_Error with
            "Guiyom.Widget.Window: child popup commit rollback failed";
        end if;
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    settle_compact_retirement(self, retirement);

    -- Interactive popup chains supersede Tooltip presentation, but only after
    -- child publication has linearized.
    retire_tooltip (self'unchecked_access, schedule_repaint => False);

    begin
      drain_overlay_cleanups (self);
      self.repaint;
    exception
      when others =>
        raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
          "Guiyom.Widget.Window: child popup post-publication work failed";
    end;

    parent_retained := False;
    Guiyom.Widget.release_live (parent_popup);
    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      begin settle_compact_retirement(self, retirement);
      exception when others => rollback_failed := True; end;
      if candidate_locked then
        begin
          candidate_locked := False;
          Guiyom.Widget.release (candidate_token);
        exception
          when others =>
            rollback_failed := True;
        end;
      end if;

      Guiyom.Widget.complete_focus_transition
        (rollback_focus, suppress_failure => True);

      if not ownership_transferred then
        if binding_prepared then
          begin
            Guiyom.Widget.bind_image_resource_factory
              (popup.all, previous_image_factory);
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;

        if popup_retained then
          begin
            Guiyom.Widget.release_live (popup);
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;
      end if;

      if row_retained then
        begin
          row_retained := False;
          Guiyom.Widget.release_live (opening_row);
        exception when others => rollback_failed := True; end;
      end if;
      if parent_retained then
        begin
          parent_retained := False;
          Guiyom.Widget.release_live (parent_popup);
        exception
          when others =>
            rollback_failed := True;
        end;
      end if;

      if self_retained then
        begin
          self_retained := False;
          Guiyom.Widget.release_live (self_ref);
        exception
          when others =>
            rollback_failed := True;
        end;
      end if;

      if ownership_transferred then
        raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
          "Guiyom.Widget.Window: child popup failed after ownership transfer";
      end if;

      if rollback_failed then
        raise Program_Error with
          "Guiyom.Widget.Window: child popup failure cleanup failed";
      end if;
      raise;
  end show_child_popup;

  procedure hide_popup
    (self              : in out Object;
     expected_owner    : Guiyom.Widget.Widget_Access := null;
     expected_revision :
       Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
         Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Ref'(self'unchecked_access));
    id             : Overlay_Id;
    lock_token     : Guiyom.Widget.Lock_Token;
    self_retained  : Boolean := False;
    cleanup_failed : Boolean := False;
    transition     : Guiyom.Widget.Focus_Transition;
    old_chain      : Popup_Chain_Id_Array := [others => NULL_OVERLAY_ID];

    procedure prepare_return_locked is
      fallback : Guiyom.Widget.Widget_Access := null;
    begin
      if id = NULL_OVERLAY_ID then
        return;
      end if;

      for item of self.overlays loop
        if item.id = id and then item.restore_focus_on_cleanup then
          fallback := item.focus_return_target;
          exit;
        end if;
      end loop;

      -- Child popups are Window children, not descendants of the root popup.
      -- Only the exact retired chain can authorize this one semantic return.
      for old_id of old_chain loop
        exit when old_id = NULL_OVERLAY_ID;
        for item of self.overlays loop
          if item.id = old_id and then item.widget /= null and then
             self.focus.current_is_within_locked
               (item.widget,
                Guiyom.Widget.Widget_Access'(self'unchecked_access))
          then
            root_redirect_focus_if_within
              (self, item.widget, fallback, transition);
            suppress_focus_restore_for_id_locked (self, id);
            return;
          end if;
        end loop;
      end loop;
      suppress_focus_restore_for_id_locked (self, id);
    end prepare_return_locked;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      -- Window destruction already retires every overlay under the same
      -- boundary.  A concurrent or recursive hide cannot publish new state
      -- and is therefore complete once the Window is no longer live.
      return;
    end if;

    drain_overlay_cleanups (self);

    self.acquire (lock_token);
    begin
      old_chain := self.popup_chain_ids;
      if expected_owner = null then
        clear_popup_locked (self, id);
      else
        clear_popup_if_owner_locked
          (self, expected_owner, expected_revision, id);
      end if;
      prepare_return_locked;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    -- Semantic retirement settles before an Action can reenter. Traversal
    -- still pins physical popup storage until its existing cleanup barrier.
    -- Cleanup keeps its redirection obligation (without a second restoration)
    -- so reentry cannot leave focus on a physically retiring subtree.
    Guiyom.Widget.complete_focus_transition (transition);
    drain_overlay_cleanups (self);

    if id /= NULL_OVERLAY_ID then
      self.repaint;
    end if;

    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      if self_retained then
        begin
          self_retained := False;
          Guiyom.Widget.release_live (self_ref);
        exception
          when others =>
            cleanup_failed := True;
        end;
      end if;

      if cleanup_failed then
        raise Program_Error with
          "Guiyom.Widget.Window: popup hide cleanup failed";
      end if;
      raise;
  end hide_popup;

  function from_widget (widget : Guiyom.Widget.Widget_Access) return Ref is
  begin
    if widget = null or else widget.all not in Object'class then
      raise Program_Error with "Guiyom.Widget.Window: object is not a Window";
    end if;
    return Ref(widget);
  end from_widget;

  function as_widget (self : Ref) return Guiyom.Widget.Widget_Access is
  begin
    if self = null then
      return null;
    end if;
    return Guiyom.Widget.Widget_Access(self);
  end as_widget;

  function object_address (self : Ref) return System.Address is
  begin
    if self = null then
      return System.NULL_ADDRESS;
    end if;
    return self.all'address;
  end object_address;

  function retain_live (self : Ref) return Boolean is
  begin
    return Guiyom.Widget.retain_live (as_widget (self));
  end retain_live;

  procedure release_live (self : Ref) is
  begin
    Guiyom.Widget.release_live (as_widget (self));
  end release_live;

  procedure require_lease
    (self  : Ref;
     lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    if self = null then
      raise Program_Error with "Guiyom.Widget.Window: null implementation Ref";
    end if;
    Guiyom.Session.Widget_Bridge.validate_window_call_lease (lease, as_widget (self));
  end require_lease;

  procedure link_selection_restage_locked
    (self : Ref; node : not null Selection_Presentation.Selection_Restage_Node_Access)
  is
    after : Selection_Presentation.Selection_Restage_Node_Access;
  begin
    if node.ready then
      after := self.selection_restage_ready_tail;
    else
      after := self.selection_restage_tail;
    end if;
    node.previous := after;
    if after = null then
      node.next := self.selection_restage_head;
      self.selection_restage_head := node;
    else
      node.next := after.next;
      after.next := node;
    end if;
    if node.next = null then
      self.selection_restage_tail := node;
    else
      node.next.previous := node;
    end if;
    if node.ready then self.selection_restage_ready_tail := node; end if;
  end link_selection_restage_locked;

  procedure append_selection_restage_locked
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     node : not null Selection_Presentation.Selection_Restage_Node_Access;
     accepted : out Boolean) is
  begin
    require_lease (self, lease);
    accepted := False;
    if boundary.target /= as_widget (self) or else
       node.window /= as_widget (self) or else node.identity /= self.identity or else
       node.state /= Selection_Presentation.Queued or else node.next /= null or else
       node.previous /= null
    then
      raise Program_Error with "Window: invalid selection restage publication";
    elsif self.destroy_requested or else
          self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
    then
      return;
    end if;
    node.session := self.context;
    link_selection_restage_locked (self, node);
    accepted := True;
  end append_selection_restage_locked;

  procedure set_selection_restage_ready_locked
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     node : not null Selection_Presentation.Selection_Restage_Node_Access;
     ready : Boolean) is
  begin
    require_lease (self, lease);
    if boundary.target /= as_widget (self) or else
       node.window /= as_widget (self) or else node.identity /= self.identity or else
       node.state /= Selection_Presentation.Queued
    then
      raise Program_Error with "Window: invalid selection staging readiness";
    end if;
    if node.ready = ready then return; end if;
    -- Move between the ready prefix and waiting suffix in constant time.
    if self.selection_restage_ready_tail = node then
      self.selection_restage_ready_tail := node.previous;
    end if;
    if node.previous = null then
      self.selection_restage_head := node.next;
    else
      node.previous.next := node.next;
    end if;
    if node.next = null then
      self.selection_restage_tail := node.previous;
    else
      node.next.previous := node.previous;
    end if;
    node.ready := ready;
    link_selection_restage_locked (self, node);
  end set_selection_restage_ready_locked;

  procedure process_selection_restage
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     credit : not null access Boolean; cancelled : Boolean;
     more : out Boolean;
     waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter :=
       Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER;
     waiting : access Boolean := null)
  is
    token : Guiyom.Widget.Lock_Token;
    node : Selection_Presentation.Selection_Restage_Node_Access := null;
    emitter_blocked : Boolean := False;
    resume_boundary_settled : aliased Boolean := True;
    editor : Guiyom.Widget.Widget_Access := null;
  begin
    self.acquire (token);
    begin
      if cancelled or else self.selection_restage_ready_tail /= null then
        node := self.selection_restage_head;
      end if;
      if node /= null then
        node.mutex.lock;
        begin
          if node.state /= Selection_Presentation.Queued or else
             node.window /= as_widget (self) or else node.identity /= self.identity or else
             node.editor = null
          then
            raise Program_Error with "Window: invalid owned selection restage node";
          end if;
          if node.emitter_failed then
            raise Program_Error with "Window: selection staging emitter is quarantined";
          elsif node.emitter_active then
            emitter_blocked := True;
            if waiter.notify /= null then
              node.emitter_waiter := waiter;
              if waiting = null then
                raise Program_Error with "Window: emitter cleanup lost wait result";
              end if;
              waiting.all := True;
            end if;
          else
            self.selection_restage_head := node.next;
            if self.selection_restage_head = null then
              self.selection_restage_tail := null;
            else
              self.selection_restage_head.previous := null;
            end if;
            if self.selection_restage_ready_tail = node then
              self.selection_restage_ready_tail := null;
            end if;
            node.previous := null;
            node.next := null;
            node.state := Selection_Presentation.Claimed;
            editor := node.editor;
          end if;
        exception
          when others => node.mutex.unlock; raise;
        end;
        node.mutex.unlock;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    -- Claimed owns the original retain across this unlocked, possibly
    -- reparented interval. Never acquire a different Editor root under Window.
    if editor /= null then
      begin
        Guiyom.Widget.Text_Editor.resume_selection_presentation
          (editor, as_widget (self), self.context, lease, resume_boundary_settled'Access, credit, cancelled);
      exception
        when failure : others =>
          -- This node was already claimed. An isolated failed attempt must
          -- not strand independent nodes behind it in the same Window.
          if not cancelled and then resume_boundary_settled then
            begin
              self.acquire(token);
              more := self.selection_restage_ready_tail /= null;
              Guiyom.Widget.release(token);
              if more then
                declare
                  requested : constant Boolean :=
                    Guiyom.Session.Widget_Bridge.request_window_blocking_credit
                      (self.context.all, self.identity);
                begin
                  if not requested then
                    raise Program_Error with "Window: pending restage lost readiness after failure";
                  end if;
                end;
              end if;
            exception
              when others =>
                begin
                  Guiyom.Session.Widget_Bridge.note_lifecycle_failure
                    (self.context.all, Clair.Status.INTERNAL_ERROR);
                exception when others => null; end;
            end;
          end if;
          Ada.Exceptions.Reraise_Occurrence(failure);
      end;
    end if;
    self.acquire (token);
    more := not emitter_blocked and then
      (if cancelled then self.selection_restage_head /= null
       else self.selection_restage_ready_tail /= null);
    Guiyom.Widget.release (token);
  end process_selection_restage;


  function try_get_identity
    (widget   : Guiyom.Widget.Widget_Access;
     context  : out Guiyom.Session.Context_Access;
     identity : out Guiyom.Window_Identity) return Boolean
  is
    retained : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    context  := null;
    identity := Guiyom.NULL_WINDOW_IDENTITY;
    if widget = null or else widget.all not in Object'class then
      return False;
    end if;
    retained := Guiyom.Widget.retain_live (widget);
    if not retained then
      return False;
    end if;
    declare
      window : constant Ref := Ref(widget);
    begin
      window.acquire (token);
      begin
        context  := window.context;
        identity := window.identity;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    end;
    retained := False;
    Guiyom.Widget.release_live (widget);
    return context /= null and then identity /= Guiyom.NULL_WINDOW_IDENTITY;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end try_get_identity;

  function find_owning_window_identity
    (widget   : Guiyom.Widget.Widget_Access;
     context  : out Guiyom.Session.Context_Access;
     identity : out Guiyom.Window_Identity) return Boolean
  is
    current       : Guiyom.Widget.Widget_Access := null;
    next          : Guiyom.Widget.Widget_Access := null;
    current_owned : Boolean := False;
    next_owned    : Boolean := False;
  begin
    context  := null;
    identity := Guiyom.NULL_WINDOW_IDENTITY;

    if widget = null or else not Guiyom.Widget.retain_live (widget) then
      return False;
    end if;

    current       := widget;
    current_owned := True;

    loop
      if current.all in Object'class then
        declare
          window : constant Ref := Ref(current);
          token  : Guiyom.Widget.Lock_Token;
        begin
          window.acquire (token);
          begin
            context  := window.context;
            identity := window.identity;
          exception
            when others =>
              Guiyom.Widget.release (token);
              raise;
          end;
          Guiyom.Widget.release (token);
        end;

        current_owned := False;
        Guiyom.Widget.release_live (current);
        current := null;
        return context /= null and then
          identity /= Guiyom.NULL_WINDOW_IDENTITY;
      end if;

      next       := current.get_parent_retained;
      next_owned := next /= null;

      -- Clear the local authority before release_live.  If release_live raises
      -- after decrementing the active retain, its outcome is unknown and this
      -- traversal must never attempt a second release of the same retain.
      current_owned := False;
      Guiyom.Widget.release_live (current);
      current       := next;
      current_owned := next_owned;
      next          := null;
      next_owned    := False;

      exit when current = null;
    end loop;

    return False;
  exception
    when others =>
      if next_owned and then next /= null then
        next_owned := False;
        Guiyom.Widget.release_live (next);
      end if;
      if current_owned and then current /= null then
        current_owned := False;
        Guiyom.Widget.release_live (current);
      end if;
      raise;
  end find_owning_window_identity;


  procedure dispatch_event_internal
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     ev_id : Guiyom.Events.Event_Type;
     ev : access constant Guiyom.Events.Event)
  is
    token : Guiyom.Widget.Lock_Token;
    revision : Guiyom.Protocol.Window_Control.Control_Revision;
    policy : Guiyom.Widget.Window.Dismissal_Policy;
    consumed : aliased Boolean := False;
    context : Guiyom.Widget.Pointer_Context;
    active : Boolean := False;
    destroy_claim : Boolean := False;
    boundary_uncertain : Boolean := False;
    visibility : Guiyom.Session_Internals.Window_Visibility_Commit;

    procedure release_boundary is
    begin
      boundary_uncertain := True;
      Guiyom.Widget.release (token);
      boundary_uncertain := False;
    end release_boundary;

    procedure settle_dispatch is
    begin
      if active then
        self.acquire (token);
        self.close_dispatch_active := False;
        active := False;
        release_boundary;
      end if;
    end settle_dispatch;
  begin
    require_lease (self, lease);
    if ev_id /= Guiyom.Events.Window_Close then
      dispatch_root_event (self, ev_id, ev);
      return;
    end if;
    self.acquire (token);
    if self.close_dispatch_active or else self.close_destroy_claimed then
      release_boundary;
      return;
    end if;
    self.close_dispatch_active := True;
    active := True;
    revision := self.control_revision;
    policy := self.dismissal_policy;
    release_boundary;
    Guiyom.Widget.dispatch_event_with_context
      (Guiyom.Widget.Object(self.all), ev_id, ev, context,
       consumed => consumed'access);
    if not consumed and then self.listener_dispatch_allowed then
      case policy is
        when Guiyom.Widget.Window.Hide_On_Close =>
          visibility.conditional := True;
          visibility.expected_revision := revision;
          apply_visibility (self.all, False, visibility);
        when Guiyom.Widget.Window.Destroy_On_Close =>
          self.acquire (token);
          if self.control_revision = revision and then
             self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
          then
            self.close_destroy_claimed := True;
            destroy_claim := True;
          end if;
          release_boundary;
          if destroy_claim then
            Guiyom.Session.Widget_Bridge.retire_window
              (self.context.all, self.identity, already_retiring_ok => True);
          end if;
      end case;
    end if;
    settle_dispatch;
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        if not boundary_uncertain then
          begin settle_dispatch; exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end dispatch_event_internal;

  procedure capture_recovery_snapshot
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     item  : out Guiyom.Snapshot.Window_Snapshot) is
  begin
    require_lease (self, lease);
    capture_recovery_snapshot (self.all, item);
  end capture_recovery_snapshot;

  function has_unsettled_prepared_ownership (self : Object) return Boolean is
  begin
    -- Busy is the exclusive off-LCBS owner receipt; never inspect its vectors.
    return
      self.prepared_layout_busy
        or else self.prepared_layout_quarantined
        or else self.prepared_retired_batch_pending
        or else not self.prepared_labels.is_empty
        or else not self.prepared_hidden_labels.is_empty
        or else not self.prepared_fields.is_empty
        or else self.prepared_scroll_count /= 0
        or else not self.prepared_boxes.is_empty
        or else not self.prepared_forms.is_empty
        or else not self.prepared_combos.is_empty
        or else not self.prepared_buttons.is_empty
        or else not self.prepared_switches.is_empty
        or else not self.prepared_progress_bars.is_empty
        or else not self.prepared_scroll_bars.is_empty
        or else not self.prepared_images.is_empty
        or else not self.prepared_image_buttons.is_empty
        or else not self.prepared_hyperlinks.is_empty
        or else not self.prepared_check_boxes.is_empty
        or else not self.prepared_radio_buttons.is_empty;
  end has_unsettled_prepared_ownership;

  procedure clear_typography_layout_binding
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      -- Busy precedes vector inspection: its exclusive off-LCBS owner may
      -- still be settling slots. Window retirement closes visual admission.
      if self.line_metric_cleanup_uncertain or else self.line_metric_layout /= null
        or else self.line_metric_busy or else has_unsettled_prepared_ownership(self.all)
      then
        raise Program_Error with "Window typography ownership is not settled";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.bind_text_layout_factory
      (Guiyom.Widget.Object'class(self.all), null);
    Guiyom.Widget.bind_image_resource_factory
      (Guiyom.Widget.Object'class(self.all), null);
  end clear_typography_layout_binding;

  procedure commit_modal_state
    (self                    : Ref;
     requested_modal : Boolean; active : out Boolean) is
  begin
    if self = null then
      raise Program_Error with "Guiyom.Widget.Window: null implementation Ref";
    end if;
    commit_modal_state (self.all, requested_modal, active);
  end commit_modal_state;

  procedure add_child
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     child : Guiyom.Widget.Widget_Access) is
  begin
    require_lease (self, lease);
    self.all.add_child (child);
  end add_child;

  procedure remove_child
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     child : Guiyom.Widget.Widget_Access) is
  begin
    require_lease (self, lease);
    self.all.remove_child (child);
  end remove_child;

  procedure add_listener
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.Event_Handler;
     user_data : System.Address) is
  begin
    require_lease (self, lease);
    self.all.add_listener (event, handler, user_data);
  end add_listener;

  function add_listener
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.Event_Handler;
     user_data : System.Address)
  return Guiyom.Widget.Listener_Id is
  begin
    require_lease (self, lease);
    return self.all.add_listener (event, handler, user_data);
  end add_listener;

  function add_c_listener
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.C_Event_Handler;
     user_data : System.Address)
  return Guiyom.Widget.Listener_Id is
  begin
    require_lease (self, lease);
    return self.all.add_c_listener (event, handler, user_data);
  end add_c_listener;

  procedure remove_listener
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     event : Guiyom.Events.Event_Type;
     id    : Guiyom.Widget.Listener_Id) is
  begin
    require_lease (self, lease);
    self.all.remove_listener (event, id);
  end remove_listener;

  function request_client_size
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     size  : Guiyom.Size) return Boolean is
  begin
    require_lease (self, lease);
    return request_client_size (self.all, size);
  end request_client_size;

  function request_anchor
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     anchor : Guiyom.Desktop_Anchor) return Boolean is
  begin
    require_lease (self, lease);
    return commit_anchor_target (self.all, anchor, False);
  end request_anchor;

  procedure invalidate_anchor
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    accepted : Boolean;
  begin
    require_lease (self, lease);
    accepted := commit_anchor_target (self.all, Guiyom.NO_DESKTOP_ANCHOR, True);
    if not accepted then
      raise Program_Error with "Guiyom.Window: anchor invalidation lacks Session";
    end if;
  end invalidate_anchor;

  function request_position
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     x     : Guiyom.Coord;
     y     : Guiyom.Coord) return Boolean is
  begin
    require_lease (self, lease);
    return request_position (self.all, x, y);
  end request_position;

  function set_size_limits
    (self   : Ref;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     limits : Guiyom.Protocol.Window_Control.Client_Size_Limits)
  return Boolean is
  begin
    require_lease (self, lease);
    return set_size_limits (self.all, limits);
  end set_size_limits;

  function get_size_limits
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Protocol.Window_Control.Client_Size_Limits is
  begin
    require_lease (self, lease);
    return get_size_limits (self.all);
  end get_size_limits;

  function clear_size_limits
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean is
  begin
    require_lease (self, lease);
    return clear_size_limits (self.all);
  end clear_size_limits;

  function set_resizable
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     resizable : Boolean) return Boolean is
  begin
    require_lease (self, lease);
    return set_resizable (self.all, resizable);
  end set_resizable;

  function is_resizable
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean is
  begin
    require_lease (self, lease);
    return is_resizable (self.all);
  end is_resizable;

  function get_observed_client_size
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Protocol.Window_Control.Optional_Client_Size
  is
    available : Boolean;
    size      : Guiyom.Size;
  begin
    require_lease (self, lease);
    get_observed_client_size (self.all, available, size);
    if available then
      return (present => True, value => size);
    end if;
    return (present => False);
  end get_observed_client_size;

  procedure set_size_policy
    (self   : Ref;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     policy : Guiyom.Size_Policy) is
  begin
    require_lease (self, lease);
    self.all.set_size_policy (policy);
  end set_size_policy;

  function get_size_policy
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Size_Policy is
  begin
    require_lease (self, lease);
    return self.all.get_size_policy;
  end get_size_policy;

  procedure clear_size_policy
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    require_lease (self, lease);
    self.all.clear_size_policy;
  end clear_size_policy;

  procedure set_theme
    (self       : Ref;
     lease      : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     definition : Guiyom.Theme.Definition) is
  begin
    require_lease (self, lease);
    set_theme (self.all, definition);
  end set_theme;

  function capture_visible_revision
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root : Guiyom.Widget.Widget_Access := null)
    return Guiyom.Protocol.Window_Control.Control_Revision
  is
    token : Guiyom.Widget.Lock_Token;
    result : Guiyom.Protocol.Window_Control.Control_Revision := 0;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
        and then self.is_visible and then not self.destroy_requested
        and then (root = null or else
          (self.children.length = 1 and then self.children.first_element = root))
      then
        result := self.control_revision;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end capture_visible_revision;

  function observe_menu_focus_locked
    (boundary, pane : not null Guiyom.Widget.Widget_Access;
     target : out Guiyom.Widget.Widget_Access;
     generation : out Guiyom.Widget.Focus.Focus_Generation) return Boolean
  is
    self : constant Ref :=
      (if boundary.all in Object'Class then Ref(boundary) else NULL_REF);
  begin
    target := null;
    generation := Guiyom.Widget.Focus.NO_GENERATION;
    if self = NULL_REF then return False; end if;
    if self.lock_owner /= Ada.Task_Identification.Current_Task then
      raise Program_Error with "Window: menu observation requires its exact LCBS";
    end if;
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.destroy_requested or else not self.is_visible or else
       self.children.length /= 1 or else
       (if self.compact_panes then presented_strict_pane_locked(self.all) /= pane
        else self.popup_chain_depth /= 0 or else self.children.first_element /= pane) or else
       not strict_root_current_locked(self.all) or else
       not ordinary_input_current_locked(self.all)
    then
      return False;
    end if;
    Guiyom.Widget.Focus.Prepared.observe_locked
      (self.focus, Guiyom.Widget.Widget_Access(self), target, generation);
    return True;
  end observe_menu_focus_locked;

  procedure capture_menu_scope
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root : not null Guiyom.Widget.Widget_Access;
     scope : out Guiyom.Widget.Widget_Access;
     control : out Guiyom.Protocol.Window_Control.Control_Revision;
     publication : out Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
     allow_cancellation : Boolean := False)
  is
    token : Guiyom.Widget.Lock_Token;
    candidate : Guiyom.Widget.Widget_Access;
  begin
    require_lease (self, lease);
    scope := null;
    control := 0;
    publication := 0;
    self.acquire (token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
         not self.destroy_requested and then self.is_visible and then
         self.children.length = 1 and then
         self.children.first_element = root and then
         strict_root_current_locked (self.all) and then
         (allow_cancellation or else ordinary_input_current_locked (self.all))
      then
        candidate := (if self.popup_chain_depth = 0 then root
          else popup_widget_at_depth_locked (self.all, Positive(self.popup_chain_depth)));
        if candidate /= null and then Guiyom.Widget.retain_live (candidate) then
          scope := candidate;
          control := self.control_revision;
          publication := self.popup_publication_revision;
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end capture_menu_scope;

  function menu_scope_is_current_locked
    (self : Ref; lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root, pane : not null Guiyom.Widget.Widget_Access;
     control : Guiyom.Protocol.Window_Control.Control_Revision;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
     return Boolean
  is
  begin
    require_lease (self, lease);
    if self.lock_owner /= Ada.Task_Identification.Current_Task then
      raise Program_Error with "Window: menu scope requires its exact LCBS";
    end if;
    return ordinary_input_current_locked (self.all) and then control /= 0 and then
      self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
      not self.destroy_requested and then self.is_visible and then
      self.control_revision = control and then
      self.popup_publication_revision = publication and then
      self.children.length = 1 and then self.children.first_element = root and then
      strict_root_current_locked (self.all) and then
      (if self.popup_chain_depth = 0 then pane = root
       else popup_widget_at_depth_locked
         (self.all, Positive(self.popup_chain_depth)) = pane);
  end menu_scope_is_current_locked;

  function advance_focus_at_revision
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     scope : not null Guiyom.Widget.Widget_Access;
     dir : Guiyom.Widget.Focus.Direction;
     expected : Guiyom.Protocol.Window_Control.Control_Revision;
     root : Guiyom.Widget.Widget_Access := null;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
     reveal_witness : access Boolean := null)
     return Boolean
  is
    accepted : Boolean := False;
    current_scope : Guiyom.Widget.Widget_Access := null;
    current_control : Guiyom.Protocol.Window_Control.Control_Revision;
    current_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
  begin
    require_lease (self, lease);
    if expected = 0 then return False; end if;
    prepare_scoped_focus (self.all, scope, dir, expected, accepted, root, publication, reveal_witness);
    if not accepted then return False; end if;
    if root = null then
      return capture_visible_revision (self, lease, scope) = expected;
    end if;
    capture_menu_scope
      (self, lease, root, current_scope, current_control, current_publication);
    accepted := current_scope = scope and then current_control = expected and then
      current_publication = publication;
    if current_scope /= null then Guiyom.Widget.release_live (current_scope); end if;
    return accepted;
  end advance_focus_at_revision;

  function configure_strict_root
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root : not null Guiyom.Widget.Widget_Access;
     extent : Guiyom.Size) return Boolean
  is
    token : Guiyom.Widget.Lock_Token;
    accepted : Boolean := False;
    layout_revision : Interfaces.Unsigned_64;
    theme_revision : Guiyom.Theme.Revision;
    configuration_revision : Guiyom.Protocol.Window_Control.Configuration_Revision;
    popup_revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      if self.is_visible or else self.strict_panes or else
        self.children.length /= 1 or else self.children.first_element /= root
      then
        raise Program_Error with "Window: strict root requires one hidden owned child";
      end if;
      if self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        extent.width > 0 and then extent.height > 0 and then
        extent.width <= self.initial_client_size.width and then
        extent.height <= self.initial_client_size.height
      then
        layout_revision := self.layout_input_revision;
        theme_revision := self.theme_revision;
        configuration_revision := self.surface_configuration.revision;
        popup_revision := self.popup_publication_revision;
        root.measure
          ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (Guiyom.Extent(Guiyom.Coord'Last))),
            vertical => (minimum => 0,
              maximum => Guiyom.finite_limit (Guiyom.Extent(Guiyom.Coord'Last)))));
        accepted := self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
          not self.is_visible and then not self.strict_panes and then
          self.children.length = 1 and then self.children.first_element = root and then
          self.layout_input_revision = layout_revision and then
          self.theme_revision = theme_revision and then
          self.surface_configuration.revision = configuration_revision and then
          self.popup_publication_revision = popup_revision;
        if accepted then
          accepted := complete_content_fits (root.get_measure_result, extent);
        end if;
        if accepted then
          self.strict_panes := True;
          self.strict_root := root;
          self.strict_root_extent := extent;
          self.strict_ready := False;
          self.is_layout_pending := True;
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return accepted;
  end configure_strict_root;


  procedure configure_ordinary_visibility_test
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     before_selection : Ordinary_Selection_Test_Hook := null;
     fail_show_allocation : Boolean := False;
     fail_hide_allocation : Boolean := False;
     compact_failures : access Natural := null)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    self.ordinary_compact_failures_for_test :=
      (if compact_failures = null then null else compact_failures.all'Unchecked_Access);
    self.ordinary_selection_hook_for_test := before_selection;
    self.ordinary_show_allocation_failure_for_test := fail_show_allocation;
    self.ordinary_hide_allocation_failure_for_test := fail_hide_allocation;
    Guiyom.Widget.release (token);
  end configure_ordinary_visibility_test;

  function hide_at_revision
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     expected : Guiyom.Protocol.Window_Control.Control_Revision;
     root : Guiyom.Widget.Widget_Access := null;
     focused : Guiyom.Widget.Widget_Access := null;
     pane : Guiyom.Widget.Widget_Access := null;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
     selection_origin : Boolean := False)
     return Boolean
  is
    result : Guiyom.Session_Internals.Window_Visibility_Commit;
    token : Guiyom.Widget.Lock_Token;
    hook : Ordinary_Selection_Test_Hook := null;
  begin
    require_lease (self, lease);
    if expected = 0 then return False; end if;
    if selection_origin then
      self.acquire (token);
      hook := self.ordinary_selection_hook_for_test;
      self.ordinary_selection_hook_for_test := null;
      Guiyom.Widget.release (token);
      -- Exact one-shot test seam after semantic precheck, before any recovery,
      -- Z or LCBS visibility transaction. Never an application callback path.
      if hook /= null then hook.all; end if;
    end if;
    result.selection_origin := selection_origin;
    result.expected_root := root;
    result.expected_focus := focused;
    result.expected_pane := pane;
    result.check_popup := pane /= null;
    result.expected_popup := Interfaces.Unsigned_64(publication);
    result.retire_popup_chain := pane /= null;
    result.conditional := True;
    result.expected_revision := expected;
    begin
      apply_visibility (self.all, False, result);
    exception
      when failure : others =>
        declare primary : Ada.Exceptions.Exception_Occurrence; begin
          Ada.Exceptions.Save_Occurrence (primary, failure);
          begin drain_overlay_cleanups (self.all); exception when others => null; end;
          Ada.Exceptions.Reraise_Occurrence (primary);
        end;
    end;
    drain_overlay_cleanups (self.all);
    return result.committed;
  end hide_at_revision;

  procedure set_visible
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     state : Boolean) is
  begin
    require_lease (self, lease);
    Guiyom.Widget.set_visible (self.all, state);
  end set_visible;

  function is_visible
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean is
  begin
    require_lease (self, lease);
    return self.all.is_visible;
  end is_visible;

  procedure set_modal
    (self         : Ref;
     lease        : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     state        : Boolean) is
  begin
    require_lease (self, lease);
    set_modal (self.all, state);
  end set_modal;

  function is_modal
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean is
  begin
    require_lease (self, lease);
    return is_modal (self.all);
  end is_modal;

  function get_title
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Ada.Strings.Unbounded.Unbounded_String is
  begin
    require_lease (self, lease);
    return get_title (self.all);
  end get_title;

  function get_transient_for_handle
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Window_Handle is
  begin
    require_lease (self, lease);
    return get_transient_for_handle (self.all);
  end get_transient_for_handle;

  procedure set_activation_mode
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     mode  : Guiyom.Activation_Mode) is
  begin
    require_lease (self, lease);
    set_activation_mode (self.all, mode);
  end set_activation_mode;

  function get_activation_mode
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Activation_Mode is
  begin
    require_lease (self, lease);
    return get_activation_mode (self.all);
  end get_activation_mode;

  function request_active_focus
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     timestamp : Long_Long_Integer) return Boolean is
  begin
    require_lease (self, lease);
    return request_active_focus (self.all, timestamp);
  end request_active_focus;

  procedure request_widget_focus
    (self           : Ref;
     lease          : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     target         : Guiyom.Widget.Widget_Access;
     show_indicator : Boolean := True) is
  begin
    require_lease (self, lease);
    request_widget_focus
      (self.all, target, show_indicator);
  end request_widget_focus;

  procedure repaint
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    require_lease (self, lease);
    self.all.repaint;
  end repaint;

  procedure invalidate
    (self       : Ref;
     lease      : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     dirty_area : Guiyom.Rect) is
  begin
    require_lease (self, lease);
    self.all.invalidate (dirty_area);
  end invalidate;

  procedure invalidate_layout
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    require_lease (self, lease);
    self.all.invalidate_layout;
  end invalidate_layout;

  procedure measure
    (self        : Ref;
     lease       : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     constraints : Guiyom.Measure_Constraints) is
  begin
    require_lease (self, lease);
    self.all.measure (constraints);
  end measure;

  procedure arrange
    (self           : Ref;
     lease          : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     allocated_rect : Guiyom.Rect) is
  begin
    require_lease (self, lease);
    self.all.arrange (allocated_rect);
  end arrange;

  procedure draw
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    require_lease (self, lease);
    self.all.draw (batch);
  end draw;

  function get_width
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Coord is
  begin
    require_lease (self, lease);
    return self.all.get_width;
  end get_width;
  function get_height
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Coord is
  begin
    require_lease (self, lease);
    return self.all.get_height;
  end get_height;
  function get_x
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Coord is
  begin
    require_lease (self, lease);
    return self.all.get_x;
  end get_x;
  function get_y
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Coord is
  begin
    require_lease (self, lease);
    return self.all.get_y;
  end get_y;
  function get_handle
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Window_Handle is
  begin
    require_lease (self, lease);
    return self.all.get_handle;
  end get_handle;
  function get_geometry
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Rect is
  begin
    require_lease (self, lease);
    return self.all.get_geometry;
  end get_geometry;
  function get_measure_result
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Measure_Result is
  begin
    require_lease (self, lease);
    return self.all.get_measure_result;
  end get_measure_result;
  function get_scales
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Scale_Set is
  begin
    require_lease (self, lease);
    return Guiyom.Widget.get_scales (self.all);
  end get_scales;

  function add_overlay
    (self                   : Ref;
     lease                  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     widget                 : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     owner                  : Guiyom.Widget.Widget_Access;
     close_on_outside_press : Boolean;
     consume_owner_press    : Boolean)
  return Guiyom.Widget.Window.Presentation.Overlay_Id is
  begin
    require_lease (self, lease);
    return add_overlay
      (self.all, widget, x, y, owner,
       close_on_outside_press, consume_owner_press);
  end add_overlay;

  procedure remove_overlay
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     id    : Guiyom.Widget.Window.Presentation.Overlay_Id) is
  begin
    require_lease (self, lease);
    remove_overlay (self.all, id);
  end remove_overlay;

  procedure show_popup
    (self                   : Ref;
     lease                  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     popup                  : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     owner                  : Guiyom.Widget.Widget_Access;
     dismiss_on_owner_press : Boolean;
     trap_tab               : Boolean := False;
     restore_focus          : Boolean := False;
     focus_return_target    : Guiyom.Widget.Widget_Access := null;
     follow_owner_layout    : Boolean := False;
     after_layout           : Guiyom.Widget.Window.Presentation.Popup_After_Layout_Callback := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0) is
  begin
    require_lease (self, lease);
    show_popup
      (self.all,
       popup,
       x,
       y,
       owner,
       dismiss_on_owner_press,
       trap_tab,
       restore_focus,
       focus_return_target,
       follow_owner_layout,
       after_layout, expected_control, expected_publication);
  end show_popup;

  procedure show_child_popup
    (self         : Ref;
     lease        : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : not null Guiyom.Widget.Widget_Access;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     opening_row  : Guiyom.Widget.Widget_Access := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0) is
  begin
    require_lease (self, lease);
    show_child_popup (self.all, parent_popup, popup, x, y, opening_row, expected_control, expected_publication);
  end show_child_popup;

  procedure retain_child_popup
    (self         : Ref;
     lease        : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : out Guiyom.Widget.Widget_Access) is
  begin
    require_lease (self, lease);
    retain_child_popup (self.all, parent_popup, popup);
  end retain_child_popup;

  function popup_chain_depth_of
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     popup : not null Guiyom.Widget.Widget_Access) return Natural is
  begin
    require_lease (self, lease);
    return popup_chain_depth_of (self.all, popup);
  end popup_chain_depth_of;

  procedure hide_child_popups
    (self         : Ref;
     lease        : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     parent_popup : not null Guiyom.Widget.Widget_Access) is
  begin
    require_lease (self, lease);
    hide_child_popups (self.all, parent_popup);
  end hide_child_popups;

  procedure advance_focus_within
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     scope : not null Guiyom.Widget.Widget_Access;
     dir   : Guiyom.Widget.Focus.Direction) is
  begin
    require_lease (self, lease);
    advance_focus_within (self.all, scope, dir);
  end advance_focus_within;

  function focus_is_within
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     scope : not null Guiyom.Widget.Widget_Access) return Boolean is
  begin
    require_lease (self, lease);
    return focus_is_within (self.all, scope);
  end focus_is_within;

  procedure hide_popup
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    require_lease (self, lease);
    hide_popup (self.all);
  end hide_popup;

  function get_popup_publication_state
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     owner : Guiyom.Widget.Widget_Access)
  return Guiyom.Widget.Window.Presentation.Popup_Publication_State is
  begin
    require_lease (self, lease);
    return get_popup_publication_state (self.all, owner);
  end get_popup_publication_state;

  procedure retain_popup_if_owned_by
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     owner : Guiyom.Widget.Widget_Access;
     popup : out Guiyom.Widget.Widget_Access;
     state : out Guiyom.Widget.Window.Presentation.Popup_Publication_State) is
  begin
    require_lease (self, lease);
    retain_popup_if_owned_by (self.all, owner, popup, state);
  end retain_popup_if_owned_by;

  procedure hide_popup_if_owned_by
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     owner : Guiyom.Widget.Widget_Access) is
  begin
    require_lease (self, lease);
    hide_popup (self.all, owner);
  end hide_popup_if_owned_by;

  procedure hide_popup_if_owned_by
    (self                 : Ref;
     lease                : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     owner                : Guiyom.Widget.Widget_Access;
     publication_revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision) is
  begin
    require_lease (self, lease);
    hide_popup (self.all, owner, publication_revision);
  end hide_popup_if_owned_by;

  procedure request_widget_focus_by_identity
    (context : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity;
     target : Guiyom.Widget.Widget_Access)
  is
    object : Guiyom.Widget.Widget_Access;
    lease  : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    Guiyom.Session.Widget_Bridge.acquire_window_call (context.all, identity, object, lease);
    begin
      request_widget_focus (from_widget (object), lease, target);
    exception
      when others =>
        Guiyom.Session.Widget_Bridge.release_window_call (lease);
        raise;
    end;
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  end request_widget_focus_by_identity;

  procedure show_popup_by_identity
    (context  : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity;
     popup    : Guiyom.Widget.Widget_Access;
     x        : Guiyom.Coord;
     y        : Guiyom.Coord;
     owner    : Guiyom.Widget.Widget_Access)
  is
    object : Guiyom.Widget.Widget_Access;
    lease  : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    Guiyom.Session.Widget_Bridge.acquire_window_call (context.all, identity, object, lease);
    begin
      show_popup
        (from_widget (object), lease, popup, x, y, owner,
         dismiss_on_owner_press => True);
    exception
      when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
    end;
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  end show_popup_by_identity;

  procedure hide_popup_by_identity
    (context : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity)
  is
    object : Guiyom.Widget.Widget_Access;
    lease  : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    Guiyom.Session.Widget_Bridge.acquire_window_call (context.all, identity, object, lease);
    begin
      hide_popup (from_widget (object), lease);
    exception
      when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
    end;
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  end hide_popup_by_identity;

  procedure cleanup_interaction_state (self : Ref)
  is
    hovered_to_release : Guiyom.Widget.Widget_Access := null;
    lock_token         : Guiyom.Widget.Lock_Token;
  begin
    -- DnD source/target retains are Window-owned interaction state.  Teardown
    -- releases them before child destruction and does not reenter application
    -- callbacks after Window retirement has begun.
    retire_dnd
      (self, Guiyom.DnD.Cancelled,
       notify_source => False, notify_target => False);

    -- Retire the Window-owned Tooltip source before overlay destruction so its
    -- independent liveness retain cannot outlive Window interaction teardown.
    -- The actual release runs outside the Window LCBS boundary.
    retire_tooltip (self, schedule_repaint => False);

    -- Finish a Window-owned cleanup obligation before taking the Window LCBS
    -- for the remaining interaction teardown.  destroy/release_live must not
    -- execute while this procedure holds the Window boundary.
    drain_overlay_cleanups (self.all);

    self.acquire (lock_token);
    begin
      if self.hovered_widget /= as_widget (self) then
        hovered_to_release := self.hovered_widget;
      end if;
      self.hovered_widget := null;
      if not self.overlays.is_empty then
        for index in self.overlays.first_index .. self.overlays.last_index loop
          self.overlays (index).active := False;
          self.overlays (index).restore_focus_on_cleanup := False;
        end loop;
        self.overlay_pending_compact := True;
      end if;

      self.popup_chain_ids    := [others => NULL_OVERLAY_ID];
      self.popup_chain_depth  := 0;
      self.popup_owner        := null;
      self.tooltip_view       := null;
      self.tooltip_overlay_id := NULL_OVERLAY_ID;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);

    if hovered_to_release /= null then
      Guiyom.Widget.release_live (hovered_to_release);
    end if;

    drain_overlay_cleanups (self.all);

    self.acquire (lock_token);
    begin
      if not self.overlays.is_empty then
        raise Program_Error with
          "Guiyom.Widget.Window: overlay cleanup is not quiescent";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lock_token);
        raise;
    end;
    Guiyom.Widget.release (lock_token);
  end cleanup_interaction_state;

  procedure cleanup_step
    (self     : Ref;
     phase    : in out Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase;
     result   : out Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result;
     identity : out Guiyom.Protocol.Window_Control.Command_Identity;
     waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter)
  is
    captured : Guiyom.Widget.Widget_Access := null;

    token    : Guiyom.Widget.Lock_Token;
    cancel_context : Guiyom.Session.Context_Access := null;
    cancel_handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
  begin
    if self = null then
      result   := Guiyom.Protocol.Window_Lifecycle.Terminal_Failure;
      identity := (others => <>);
      return;
    end if;

    identity := (others => <>);
    if has_unsettled_prepared_ownership(self.all) then
      -- Registry retirement owns the exact Window. Preserve all unresolved
      -- slots before focus, children, factory or storage can be destroyed.
      -- Never retry a potentially consumed provider release here.
      result := Guiyom.Protocol.Window_Lifecycle.Terminal_Failure;
      return;
    end if;
    result   := Guiyom.Protocol.Window_Lifecycle.Step_Completed;

    case phase is
      when Guiyom.Protocol.Window_Lifecycle.Destroy_Not_Started =>
        -- External text focus-out may synchronously reenter the focused Widget
        -- through the Cim provider. Retire semantic and external focus while
        -- the Window Widget is still Alive so those callbacks retain their
        -- ordinary Theme/scale/layout contract. Registry call admission is
        -- already closed by retirement, so no new public Window call is
        -- admitted during this step.
        declare
          failed : Boolean := False;
          first_error : Ada.Exceptions.Exception_Occurrence;
          procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
          begin
            if not failed then
              Ada.Exceptions.Save_Occurrence (first_error, failure);
              failed := True;
            end if;
          end remember;
        begin
          begin
            self.acquire (token);
            self.destroy_requested := True;
            Guiyom.Widget.release (token);
            Guiyom.Session.Widget_Bridge.cancel_window_blocking_credit
              (self.context.all, self.identity);
            -- Registry cleanup already owns this Window's lifetime. Use the
            -- same prepared transition as public focus changes so provider
            -- retirement precedes application notification.
            request_widget_focus (self.all, null);
          exception
            when failure : others =>
              remember (failure);
          end;
          begin
            reconcile_external_text_focus (self);
          exception
            when failure : others =>
              remember (failure);
          end;
          if failed then
            Ada.Exceptions.Reraise_Occurrence (first_error);
          end if;
        end;
        phase := Guiyom.Protocol.Window_Lifecycle.Focus_Cleared;

      when Guiyom.Protocol.Window_Lifecycle.Focus_Cleared =>
        if not self.destroy_identity_captured then
          Guiyom.Widget.begin_destroy_for_window
            (Guiyom.Widget.Object(self.all));
          self.destroy_requested := True;

          self.acquire (token);
          begin
            if self.handle /= Guiyom.NULL_WINDOW_HANDLE then
              Guiyom.Protocol.Window_Control.capture_destroy_locked
                (lifecycle => self.lifecycle_state,
                 handle    => self.handle,
                 revision  => self.control_revision,
                 identity  => self.destroy_identity);
              self.destroy_identity_captured := True;
              identity                       := self.destroy_identity;
            end if;
            cancel_context := self.context;
            cancel_handle  := self.destroy_identity.handle;
          exception
            when others => Guiyom.Widget.release (token); raise;
          end;
          Guiyom.Widget.release (token);
        else
          identity       := self.destroy_identity;
          cancel_context := self.context;
          cancel_handle  := self.destroy_identity.handle;
        end if;

        if cancel_context /= null and then
           cancel_handle /= Guiyom.NULL_WINDOW_HANDLE
        then
          Guiyom.Session.Widget_Bridge.cancel_deferred_render
            (cancel_context.all, cancel_handle);
        end if;
        phase := Guiyom.Protocol.Window_Lifecycle.Destroying_Entered;

      when Guiyom.Protocol.Window_Lifecycle.Destroying_Entered =>
        Guiyom.Widget.detach_parent_for_window_destroy
          (Guiyom.Widget.Object(self.all));
        phase := Guiyom.Protocol.Window_Lifecycle.Parent_Detached;

      when Guiyom.Protocol.Window_Lifecycle.Parent_Detached =>
        Guiyom.Widget.clear_transient_for_window_destroy
          (Guiyom.Widget.Object(self.all), captured);
        if captured /= null then
          Guiyom.Widget.release_live (captured);
        end if;
        phase := Guiyom.Protocol.Window_Lifecycle.Transient_State_Cleared;

      when Guiyom.Protocol.Window_Lifecycle.Transient_State_Cleared =>
        phase := Guiyom.Protocol.Window_Lifecycle.Destroy_Identity_Captured;

      when Guiyom.Protocol.Window_Lifecycle.Destroy_Identity_Captured =>
        if self.context /= null then
          Guiyom.Session.Widget_Bridge.clear_modal_window (self.context.all, self.identity);
        end if;
        phase := Guiyom.Protocol.Window_Lifecycle.Modal_State_Cleared;

      when Guiyom.Protocol.Window_Lifecycle.Modal_State_Cleared =>
        if self.context /= null then
          Guiyom.Session.Widget_Bridge.unregister_window
            (self.context.all, self.identity, as_widget (self));
        end if;
        phase := Guiyom.Protocol.Window_Lifecycle.Z_Order_Unregistered;

      when Guiyom.Protocol.Window_Lifecycle.Z_Order_Unregistered =>
        phase := Guiyom.Protocol.Window_Lifecycle.
          Native_Handle_Retirement_Disposition_Completed;

      when Guiyom.Protocol.Window_Lifecycle.
        Native_Handle_Retirement_Disposition_Completed =>
        phase := Guiyom.Protocol.Window_Lifecycle.
          Destroy_Command_Disposition_Completed;

      when Guiyom.Protocol.Window_Lifecycle.
        Destroy_Command_Disposition_Completed =>
        self.acquire (token);
        begin
          self.handle                    := Guiyom.NULL_WINDOW_HANDLE;
          self.destroy_identity          := (others => <>);
          self.destroy_identity_captured := False;
        exception
          when others => Guiyom.Widget.release (token); raise;
        end;
        Guiyom.Widget.release (token);
        phase := Guiyom.Protocol.Window_Lifecycle.Native_Identity_Cleared;

      when Guiyom.Protocol.Window_Lifecycle.Native_Identity_Cleared =>
        cleanup_interaction_state (self);
        phase := Guiyom.Protocol.Window_Lifecycle.Interaction_State_Drained;

      when Guiyom.Protocol.Window_Lifecycle.Interaction_State_Drained =>
        declare
          credit : aliased Boolean := False;
          lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
          more : Boolean;
          pending : Boolean;
          waiting : aliased Boolean := False;
        begin
          self.acquire (token);
          pending := self.selection_restage_head /= null;
          Guiyom.Widget.release (token);
          if pending then
            process_selection_restage
              (self, lease, credit'Access, True, more, waiter, waiting'Access);
            if waiting then
              result := Guiyom.Protocol.Window_Lifecycle.Waiting_For_Progress;
            end if;
            return;
          end if;
        end;
        case Guiyom.Widget.destroy_child_step (Guiyom.Widget.Object(self.all), waiter) is
          when Guiyom.Widget.Children_Done =>
            phase := Guiyom.Protocol.Window_Lifecycle.Children_Destroyed;
          when Guiyom.Widget.Child_Completed =>
            null;
          when Guiyom.Widget.Child_Pending =>
            result := Guiyom.Protocol.Window_Lifecycle.Retryable_Failure;
          when Guiyom.Widget.Child_Waiting =>
            result := Guiyom.Protocol.Window_Lifecycle.Waiting_For_Progress;
        end case;

      when Guiyom.Protocol.Window_Lifecycle.Children_Destroyed =>
        -- A coalesced/unsent repaint may have returned a complete batch to
        -- the Window's cache. Its paragraph/image tokens pin their concrete
        -- Providers independently of Widget and Renderer lifetimes. Retire
        -- these tokens after child cleanup and before final Window commit.
        -- No Widget lock is held while the last token runs native cleanup.
        Guiyom.Render_Commands.clear (self.cached_batch);
        Guiyom.Widget.commit_window_destroy_without_children
          (Guiyom.Widget.Object(self.all));
        phase := Guiyom.Protocol.Window_Lifecycle.Logical_Destroy_Completed;

      when Guiyom.Protocol.Window_Lifecycle.Logical_Destroy_Completed =>
        release_owned_theme (self.all);
        phase := Guiyom.Protocol.Window_Lifecycle.Theme_Released;

      when Guiyom.Protocol.Window_Lifecycle.Theme_Released =>
        phase := Guiyom.Protocol.Window_Lifecycle.Reclaim_Deferral_Decided;

      when Guiyom.Protocol.Window_Lifecycle.Reclaim_Deferral_Decided =>
        phase  := Guiyom.Protocol.Window_Lifecycle.Reclaim_Execution_Deferred;
        result := Guiyom.Protocol.Window_Lifecycle.Cleanup_Completed;

      when Guiyom.Protocol.Window_Lifecycle.Reclaim_Execution_Deferred =>
        result := Guiyom.Protocol.Window_Lifecycle.Cleanup_Completed;
    end case;
  exception
    when others =>
      result := Guiyom.Protocol.Window_Lifecycle.Terminal_Failure;
  end cleanup_step;

  procedure request_storage_reclaim
    (self   : Ref;
     result : out Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result)
  is
    owned : Guiyom.Widget.Widget_Access := as_widget (self);
  begin
    if self = null then
      result := Guiyom.Protocol.Window_Lifecycle.Terminal_Failure;
      return;
    end if;
    Guiyom.Widget.destroy (owned);
    result := Guiyom.Protocol.Window_Lifecycle.Cleanup_Completed;
  exception
    when others =>
      result := Guiyom.Protocol.Window_Lifecycle.Terminal_Failure;
  end request_storage_reclaim;

  function release_owned_theme_for_cleanup (self : Ref) return Boolean is
  begin
    if self = null then
      return False;
    end if;
    release_owned_theme (self.all);
    return True;
  exception
    when others => return False;
  end release_owned_theme_for_cleanup;

  function test_is_realized
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) return Boolean is
  begin
    require_lease (self, lease);
    return self.is_realized;
  end test_is_realized;

  procedure test_set_realized
    (self  : ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     state : Boolean) is
  begin
    require_lease (self, lease);
    self.is_realized := state;
  end test_set_realized;

  function test_is_layout_pending
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean is
  begin
    require_lease (self, lease);
    return self.is_layout_pending;
  end test_is_layout_pending;

  function test_is_paint_pending
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean is
  begin
    require_lease (self, lease);
    return self.is_paint_pending;
  end test_is_paint_pending;

  procedure test_arm_prepared_root_commit_failure
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      if self.prepared_layout_busy or else self.prepared_layout_quarantined then
        raise Program_Error with "Window tester: root commit is not quiescent";
      end if;
      self.test_fail_next_prepared_root_commit := True;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end test_arm_prepared_root_commit_failure;

  function test_prepared_layout_quarantined
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean is
  begin
    require_lease (self, lease);
    return self.prepared_layout_quarantined;
  end test_prepared_layout_quarantined;

  procedure test_begin_paint_attempt
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      self.is_paint_pending := True;
      begin_paint_attempt_locked (self.all);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end test_begin_paint_attempt;

  function test_complete_submitted_paint
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean
  is
    token      : Guiyom.Widget.Lock_Token;
    reschedule : Boolean;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      complete_submitted_paint_locked
        (self.all, self.surface_configuration.revision, reschedule);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return reschedule;
  end test_complete_submitted_paint;

  procedure test_clear_pending_work
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    require_lease (self, lease);
    self.is_layout_pending   := False;
    self.paint_rearm_pending := False;
    self.is_paint_pending    := False;
  end test_clear_pending_work;

  function test_has_native_size
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean
  is
    available : Boolean;
    size      : Guiyom.Physical_Size;
  begin
    test_capture_render_target (self, lease, available, size);
    return available;
  end test_has_native_size;

  procedure test_resolve_pending_layout
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     size  : Guiyom.Size) is
  begin
    require_lease (self, lease);
    resolve_pending_layout (self.all, size);
  end test_resolve_pending_layout;

  procedure test_capture_render_target
    (self      : Ref;
     lease     : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     available : out Boolean;
     size      : out Guiyom.Physical_Size)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      available := self.surface_configuration.physical_render_size.present;
      size      := (if available then
                 self.surface_configuration.physical_render_size.value
               else (width => 0, height => 0));
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end test_capture_render_target;

  procedure test_capture_surface_configuration
    (self          : Ref;
     lease         : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     configuration : out Guiyom.Protocol.Window_Control.Surface_Configuration)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      configuration := self.surface_configuration;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end test_capture_surface_configuration;

  function test_popup_overlay_id
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Widget.Window.Presentation.Overlay_Id
  is
    value : Guiyom.Widget.Window.Presentation.Overlay_Id;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    value := popup_root_id_locked (self.all);
    Guiyom.Widget.release (token);
    return value;
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_popup_overlay_id;

  function test_popup_geometry
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Rect
  is
    value : Guiyom.Rect := (0, 0, 0, 0);
    id : Overlay_Id;
    found : Boolean := False;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      id := popup_root_id_locked (self.all);
      for item of self.overlays loop
        if item.id = id and then item.active then
          value := item.widget.get_geometry;
          value.x := item.x;
          value.y := item.y;
          found := True;
          exit;
        end if;
      end loop;
      if not found then
        raise Program_Error with "Window.Tester: no active popup geometry";
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return value;
  end test_popup_geometry;

  function test_popup_owner
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Widget.Widget_Access
  is
    value : Guiyom.Widget.Widget_Access;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    value := self.popup_owner;
    Guiyom.Widget.release (token);
    return value;
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_popup_owner;

  function test_popup_chain_depth
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Natural
  is
    value : Natural;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      validate_popup_state_locked (self.all);
      value := self.popup_chain_depth;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return value;
  end test_popup_chain_depth;

  function test_popup_overlay_id_at_depth
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     depth : Positive)
  return Guiyom.Widget.Window.Presentation.Overlay_Id
  is
    value : Overlay_Id := NULL_OVERLAY_ID;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      validate_popup_state_locked (self.all);
      if depth <= self.popup_chain_depth then
        value := self.popup_chain_ids(Popup_Chain_Index(depth));
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return value;
  end test_popup_overlay_id_at_depth;

  function test_overlay_count
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Natural
  is
    value : Natural;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    value := Natural(self.overlays.length);
    Guiyom.Widget.release (token);
    return value;
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_overlay_count;

  function test_active_overlay_count
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Natural
  is
    value : Natural := 0;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    for item of self.overlays loop
      if item.active then value := value + 1; end if;
    end loop;
    Guiyom.Widget.release (token);
    return value;
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_active_overlay_count;

  function test_tooltip_active
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean
  is
    value : Boolean;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    value := self.tooltip_source /= null and then
      tooltip_overlay_active_locked (self.all);
    Guiyom.Widget.release (token);
    return value;
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_tooltip_active;

  function test_tooltip_pointer_trigger
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Boolean
  is
    value : Boolean;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    value := self.tooltip_source /= null and then
      self.tooltip_trigger = Pointer_Tooltip_Trigger and then
      tooltip_overlay_active_locked (self.all);
    Guiyom.Widget.release (token);
    return value;
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_tooltip_pointer_trigger;

  function test_tooltip_source_address
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return System.Address
  is
    value : System.Address := System.NULL_ADDRESS;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    if self.tooltip_source /= null then
      value := self.tooltip_source.all'address;
    end if;
    Guiyom.Widget.release (token);
    return value;
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_tooltip_source_address;

  function test_tooltip_view_address
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return System.Address
  is
    value : System.Address := System.NULL_ADDRESS;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    if self.tooltip_view /= null then
      value := self.tooltip_view.all'address;
    end if;
    Guiyom.Widget.release (token);
    return value;
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_tooltip_view_address;

  function test_tooltip_text
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return String
  is
    snapshot : Guiyom.Widget.Tooltip_Text_Snapshot;
    token    : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    snapshot := self.active_tooltip_text;
    Guiyom.Widget.release (token);
    return tooltip_snapshot_text (snapshot);
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_tooltip_text;

  procedure test_capture_tooltip_geometry
    (self   : Ref;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     active : out Boolean;
     rect   : out Guiyom.Rect)
  is
    index : Natural := 0;
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    active := False;
    rect   := (0, 0, 0, 0);

    self.acquire (token);
    index  := tooltip_overlay_index_locked (self.all);
    active := index /= 0 and then tooltip_overlay_active_locked (self.all);
    if active and then self.tooltip_view /= null then
      rect :=
        (x      => self.overlays(Positive(index)).x,
         y      => self.overlays(Positive(index)).y,
         width  => self.tooltip_view.width,
         height => self.tooltip_view.height);
    end if;
    Guiyom.Widget.release (token);
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_capture_tooltip_geometry;

  procedure test_reconcile_tooltip
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    require_lease (self, lease);
    reconcile_active_tooltip (self);
  end test_reconcile_tooltip;

  procedure test_fail_next_tooltip_construction
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    self.fail_next_tooltip_construction_for_test := True;
    Guiyom.Widget.release (token);
  exception
    when others => Guiyom.Widget.release (token); raise;
  end test_fail_next_tooltip_construction;

  procedure test_set_next_overlay_id
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     value : Guiyom.Widget.Window.Presentation.Overlay_Id)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      self.next_overlay_id := value;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end test_set_next_overlay_id;

  function test_lifecycle_state
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Protocol.Widget_Lifecycle.State is
  begin
    require_lease (self, lease);
    return self.lifecycle_state;
  end test_lifecycle_state;

  function test_control_revision
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Guiyom.Protocol.Window_Control.Control_Revision is
  begin
    require_lease (self, lease);
    return self.control_revision;
  end test_control_revision;

  procedure test_capture_size_control
    (self     : Ref;
     lease    : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     snapshot : out Guiyom.Protocol.Window_Control.Size_Control_Snapshot)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      Guiyom.Protocol.Window_Control.capture_size_control_locked
        (lifecycle => self.lifecycle_state,
         handle => self.handle,
         revision => self.size_control_revision,
         pending => self.pending_client_size,
         limits => self.client_size_limits,
         resizable => self.resizable,
         fixed_anchor => self.fixed_size_anchor,
         snapshot => snapshot);
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end test_capture_size_control;

  procedure test_capture_theme
    (self       : Ref;
     lease      : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      if self.theme_definition = null then
        raise Program_Error with "Window has no Theme";
      end if;
      definition := self.theme_definition.all;
      revision   := self.theme_revision;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end test_capture_theme;

  procedure test_set_theme_revision
    (self     : Ref;
     lease    : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     revision : Guiyom.Theme.Revision)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    self.theme_revision := revision;
    Guiyom.Widget.release (token);
  exception
      when others => Guiyom.Widget.release (token); raise;
  end test_set_theme_revision;

  procedure test_capture_retained_control_state
    (self            : Ref;
     lifecycle       : out Guiyom.Protocol.Widget_Lifecycle.State;
     handle          : out Guiyom.Window_Handle;
     revision        : out Guiyom.Protocol.Window_Control.Control_Revision;
     visible         : out Boolean;
     modal           : out Boolean;
     parent_handle   : out Guiyom.Window_Handle;
     activation_mode : out Guiyom.Activation_Mode;
     active_refs     : out Natural;
     reclaim_pending : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    if self = null then
      raise Program_Error with "Window Tester: null retained Window";
    end if;

    self.acquire (token);
    begin
      if self.active_refs = 0 then
        raise Program_Error with "Window Tester: Window is not retained";
      end if;

      lifecycle       := self.lifecycle_state;
      handle          := self.handle;
      revision        := self.control_revision;
      visible         := self.is_visible;
      modal           := self.is_modal;
      parent_handle   := self.parent_handle;
      activation_mode := self.activation_mode;
      active_refs     := self.active_refs;
      reclaim_pending := self.reclaim_requested;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end test_capture_retained_control_state;

  procedure dispatch_callback
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     ev_id  : Guiyom.Events.Event_Type;
     ev     : access constant Guiyom.Events.Event)
  is
    self : constant Ref := from_widget (object);
    token : Guiyom.Widget.Lock_Token;
    admitted : Boolean;
  begin
    require_lease (self, lease);
    case ev_id is
      when Guiyom.Events.Mouse_Button_Press | Guiyom.Events.Mouse_Button_Release |
           Guiyom.Events.Mouse_Wheel | Guiyom.Events.Mouse_Motion |
           Guiyom.Events.Mouse_Enter | Guiyom.Events.Key_Press |
           Guiyom.Events.Key_Release | Guiyom.Events.Focus_In =>
        -- Admission linearizes here. Already admitted callbacks may finish
        -- across a concurrent Hide; cleanup/lifecycle events remain routable.
        self.acquire (token);
        admitted := self.is_visible and then
          self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive;
        Guiyom.Widget.release (token);
        if not admitted then return; end if;
      when others => null;
    end case;
    dispatch_event_internal (self, lease, ev_id, ev);
  end dispatch_callback;

  procedure dispatch_ready_pointer_repeat
    (self : Ref; temporal_opportunity : Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
    dispatch : Boolean := False;
    pane : Guiyom.Widget.Widget_Access := null;
  begin
    self.acquire(token);
    begin
      if self.strict_invalidate_layout = null then
        -- Preserve the existing generic targeted-opportunity contract. The
        -- control's exact claim/deadline remains its own admission authority;
        -- only the opt-in scrolling composition acquires a readiness deferral.
        dispatch := temporal_opportunity;
        self.strict_repeat_deferred := False;
      elsif self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         not self.is_visible
      then
        self.strict_repeat_deferred := False;
      elsif self.strict_panes and then not strict_root_current_locked(self.all) then
        if temporal_opportunity and then self.strict_invalidate_layout /= null then
          self.strict_repeat_deferred := True;
        end if;
      else
        dispatch := temporal_opportunity or else self.strict_repeat_deferred;
        self.strict_repeat_deferred := False;
      end if;
      if dispatch and then self.compact_panes then
        pane := presented_strict_pane_locked(self.all);
        if pane = null or else not Guiyom.Widget.retain_live_locked(pane, token) then
          pane := null;
          dispatch := False;
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    if dispatch then
      -- Existing exact claims and control-owned monotonic deadlines qualify
      -- this one opportunity. No catch-up loop or dirty-layout timer polling.
      if pane /= null then
        begin
          Guiyom.Widget.dispatch_captured_pointer_repeat_tick(pane.all);
        exception
          when error : others =>
            declare
              primary : Ada.Exceptions.Exception_Occurrence;
            begin
              Ada.Exceptions.Save_Occurrence(primary, error);
              begin release_dnd_widget(pane);
              exception
                when others =>
                  if self.context /= null then
                    begin Guiyom.Session.Widget_Bridge.note_lifecycle_failure
                      (self.context.all, Clair.Status.INTERNAL_ERROR);
                    exception when others => null; end;
                  end if;
              end;
              Ada.Exceptions.Reraise_Occurrence(primary);
            end;
        end;
        release_dnd_widget(pane);
      else
        Guiyom.Widget.dispatch_captured_pointer_repeat_tick
          (Guiyom.Widget.Object'Class(self.all));
      end if;
    end if;
  end dispatch_ready_pointer_repeat;

  procedure temporal_callback
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    self : constant Ref := from_widget (object);
  begin
    require_lease (self, lease);

    -- This is private Window-targeted temporal work, not an Event dispatch:
    -- each logical owner checks its own monotonic deadline and rearms if still
    -- active. No overlay routing, public listener callbacks, global Z
    -- traversal, or paint execution is implied by the opportunity itself.
    self.advance_animation_tick;
    dispatch_ready_pointer_repeat(self, temporal_opportunity => True);
  end temporal_callback;

  procedure deliver_strict_root_after_layout
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    root, focused : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Widget.Focus.Focus_Generation;
    callback : Strict_Root_After_Layout_Callback := null;
    transition : Guiyom.Widget.Focus_Transition;
    completion_pending : Boolean := False;
    converged : Boolean := False;
    convergence_pane, convergence_focus : Guiyom.Widget.Widget_Access := null;
    convergence_generation : Guiyom.Widget.Focus.Focus_Generation;
    convergence_control : Guiyom.Protocol.Window_Control.Control_Revision;
    convergence_layout : Interfaces.Unsigned_64;
    convergence_theme : Guiyom.Theme.Revision;
    convergence_configuration : Guiyom.Protocol.Window_Control.Configuration_Revision;
    convergence_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
    expected_control : Guiyom.Protocol.Window_Control.Control_Revision;
    expected_layout : Interfaces.Unsigned_64;
    expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
    function observation_current return Boolean is
    begin
      if self.lock_owner /= Ada.Task_Identification.Current_Task then
        raise Program_Error with "Window: strict observation requires its exact LCBS";
      end if;
      return self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        self.is_visible and then self.control_revision = expected_control and then
        self.layout_input_revision = expected_layout and then
        presented_strict_pane_locked(self.all) = root and then
        self.popup_publication_revision = expected_publication and then
        strict_root_current_locked(self.all) and then
        self.focus.observation_current_locked(focused, generation);
    end observation_current;
    failure : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence(failure, error);
        failed := True;
      elsif self.context /= null then
        begin Guiyom.Session.Widget_Bridge.note_lifecycle_failure
          (self.context.all, Clair.Status.INTERNAL_ERROR);
        exception when others => null; end;
      end if;
    end remember;
    procedure settle (held : in out Guiyom.Widget.Widget_Access) is
      captured : constant Guiyom.Widget.Widget_Access := held;
    begin
      held := null;
      if captured /= null then
        begin Guiyom.Widget.release_live(captured);
        exception when error : others => remember(error); end;
      end if;
    end settle;
    function focus_from_suppressed_ancestor return Boolean is
      current_token : Guiyom.Widget.Lock_Token;
      acquired : Boolean := False;
      result : Boolean := False;
      ancestor : Guiyom.Widget.Widget_Access;
    begin
      if convergence_focus = null or else convergence_pane = null then
        return False;
      end if;
      -- Context retains storage, but does not grant a foreign/reparented
      -- target this Window's mutation authority.
      Guiyom.Widget.try_acquire_on_boundary
        (convergence_focus.all, Guiyom.Widget.Widget_Access(self),
         current_token, acquired);
      if not acquired then return False; end if;
      begin
        if convergence_focus.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
           not pane_contains_locked(convergence_pane, convergence_focus)
        then
          result := pane_contains_locked(self.strict_root, convergence_focus);
          if not result then
            for depth in 1 .. self.popup_chain_depth - 1 loop
              ancestor := popup_widget_at_depth_locked(self.all, Positive(depth));
              if ancestor /= null and then pane_contains_locked(ancestor, convergence_focus) then
                result := True;
                exit;
              end if;
            end loop;
          end if;
        end if;
      exception
        when others => Guiyom.Widget.release(current_token); raise;
      end;
      Guiyom.Widget.release(current_token);
      return result;
    end focus_from_suppressed_ancestor;
  begin
    require_lease(self, lease);
    if self.lock_owner = Ada.Task_Identification.Current_Task then
      raise Program_Error with "Window: strict-root callback requires off-LCBS caller";
    end if;
    begin
      if self.compact_panes then
      self.acquire(token); locked := True;
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
         self.popup_chain_depth /= 0 and then
         self.is_visible and then not self.destroy_requested and then
         strict_root_current_locked(self.all)
      then
        convergence_pane := presented_strict_pane_locked(self.all);
        Guiyom.Widget.Focus.Prepared.observe_locked
          (self.focus, Guiyom.Widget.Widget_Access(self),
           convergence_focus, convergence_generation);
        if focus_from_suppressed_ancestor then
          convergence_control := self.control_revision;
          convergence_layout := self.layout_input_revision;
          convergence_theme := self.theme_revision;
          convergence_configuration := self.surface_configuration.revision;
          convergence_publication := self.popup_publication_revision;
          completion_pending := True;
          mark_text_input_focus_dirty_locked(self);
          self.focus.prepare_advance
            (convergence_pane, Guiyom.Widget.Focus.First, transition,
             Guiyom.Widget.Widget_Access(self));
          -- No eligible row leaves First's carrier empty. Retire the old
          -- ancestor focus once; null Focus is not an automatic rescan demand.
          if not self.focus.current_is_within_locked
            (convergence_pane, Guiyom.Widget.Widget_Access(self))
          then
            self.focus.prepare
              (null, transition,
               expected_boundary => Guiyom.Widget.Widget_Access(self));
          end if;
          Guiyom.Widget.Focus.Prepared.observe_locked
            (self.focus, Guiyom.Widget.Widget_Access(self),
             convergence_focus, convergence_generation);
          if convergence_focus = null and then
             self.popup_publication_revision = convergence_publication and then
             presented_strict_pane_locked(self.all) = convergence_pane
          then
            -- Record only this successful owned clear, never an arbitrary
            -- empty observation captured later by Back or after callbacks.
            for index in self.overlays.first_index .. self.overlays.last_index loop
              if self.overlays(index).active and then
                 self.overlays(index).id =
                   self.popup_chain_ids(Popup_Chain_Index(self.popup_chain_depth)) and then
                 self.overlays(index).widget = convergence_pane
              then
                self.overlays(index).empty_focus_generation := convergence_generation;
                exit;
              end if;
            end loop;
          end if;
          retain_focus_completion_root_locked(self.all, transition);
          converged := True;
        end if;
      end if;
      locked := False; Guiyom.Widget.release(token);
      if completion_pending then
        completion_pending := False;
        Guiyom.Widget.complete_focus_transition(transition);
      end if;
      end if;
      self.acquire(token); locked := True;
      if converged and then
        (self.control_revision /= convergence_control or else
         self.layout_input_revision /= convergence_layout or else
         self.theme_revision /= convergence_theme or else
         self.surface_configuration.revision /= convergence_configuration or else
         self.popup_publication_revision /= convergence_publication or else
         presented_strict_pane_locked(self.all) /= convergence_pane or else
         not strict_root_current_locked(self.all) or else
         not self.focus.observation_current_locked
           (convergence_focus, convergence_generation))
      then
        locked := False; Guiyom.Widget.release(token);
        return;
      end if;
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
         self.strict_panes and then self.strict_after_layout /= null and then
         self.strict_root /= null and then self.children.length = 1 and then
         self.children.first_element = self.strict_root and then
         self.strict_root.parent = Guiyom.Widget.Widget_Access(self) and then
         self.strict_root.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        root := presented_strict_pane_locked(self.all);
        if root /= null and then Guiyom.Widget.retain_live_locked(root, token) then
          callback := self.strict_after_layout;
          expected_control := self.control_revision;
          expected_layout := self.layout_input_revision;
          expected_publication := self.popup_publication_revision;
          self.focus.capture_focused_widget(focused, generation);
        else
          root := null;
        end if;
      end if;
      locked := False; Guiyom.Widget.release(token);
      if root /= null then callback(root, focused, Guiyom.Widget.Widget_Access(self), generation, observation_current'Access); end if;
    exception
      when error : others =>
        remember(error);
        if locked then
          locked := False;
          begin Guiyom.Widget.release(token);
          exception when cleanup : others => remember(cleanup); end;
        end if;
    end;
    if completion_pending then
      completion_pending := False;
      begin Guiyom.Widget.complete_focus_transition(transition);
      exception when error : others => remember(error); end;
    end if;
    settle(focused);
    settle(root);
    if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
  end deliver_strict_root_after_layout;

  procedure deliver_popup_after_layout
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    callback : Guiyom.Widget.Window.Presentation.Popup_After_Layout_Callback := null;
    popup, owner, popup_hold, owner_hold : Guiyom.Widget.Widget_Access := null;
    id : Overlay_Id := NULL_OVERLAY_ID;
    revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
      Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
    context : Guiyom.Session.Context_Access := null;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    failed : Boolean := False;
    primary : Ada.Exceptions.Exception_Occurrence;

    procedure note_failure (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.save_occurrence (primary, failure);
        failed := True;
      elsif context /= null then
        begin
          Guiyom.Session.Widget_Bridge.note_lifecycle_failure
            (context.all, Clair.Status.INTERNAL_ERROR);
        exception when others => null; end;
      end if;
    end note_failure;

    procedure settle_hold (hold : in out Guiyom.Widget.Widget_Access) is
      captured : constant Guiyom.Widget.Widget_Access := hold;
    begin
      hold := null;
      if captured /= null then
        begin
          Guiyom.Widget.release_live (captured);
        exception
          when failure : others => note_failure (failure);
        end;
      end if;
    end settle_hold;
  begin
    require_lease (self, lease);
    if Ada.Task_Identification."="
      (self.lock_owner, Ada.Task_Identification.Current_Task)
    then
      raise Program_Error with "Window: popup callback requires no pre-held LCBS";
    end if;

    begin
      self.acquire (token);
      locked := True;
      context := self.context;
      identity := self.identity;
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        id := popup_root_id_locked (self.all);
        revision := self.popup_publication_revision;
        for item of self.overlays loop
          if item.id = id and then item.active then
            callback := item.after_layout;
            popup := item.widget;
            owner := item.owner;
            exit;
          end if;
        end loop;
        if callback /= null and then
           popup_publication_is_current_locked (self.all, id, popup, owner, revision)
        then
          -- The predicate admitted both operands on this exact Window.
          -- Retaining directly under its token never acquires a foreign root.
          if Guiyom.Widget.retain_live_locked (popup, token) then
            popup_hold := popup;
          end if;
          if Guiyom.Widget.retain_live_locked (owner, token) then
            owner_hold := owner;
          end if;
        end if;
      end if;
      locked := False;
      Guiyom.Widget.release (token);

      if popup_hold /= null and then owner_hold /= null then
        callback (context, identity, popup_hold, owner_hold, id, revision);
      end if;
    exception
      when failure : others =>
        note_failure (failure);
        if locked then
          locked := False;
          begin
            Guiyom.Widget.release (token);
          exception
            when cleanup_failure : others => note_failure (cleanup_failure);
          end;
        end if;
    end;

    settle_hold (popup_hold);
    settle_hold (owner_hold);
    if failed then Ada.Exceptions.reraise_occurrence (primary); end if;
  end deliver_popup_after_layout;

  function popup_publication_is_current_locked
    (self     : Ref;
     lease    : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     popup    : not null Guiyom.Widget.Widget_Access;
     owner    : not null Guiyom.Widget.Widget_Access;
     id       : Guiyom.Widget.Window.Presentation.Overlay_Id;
     revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
    return Boolean
  is
  begin
    require_lease (self, lease);
    if boundary.state /= Guiyom.Protocol.Locking.Active or else
       boundary.target /= as_widget (self) or else self.lock_count = 0 or else
       not Ada.Task_Identification."="
         (self.lock_owner, Ada.Task_Identification.Current_Task)
    then
      raise Program_Error with "Window: popup query requires exact current LCBS";
    end if;
    Guiyom.Boundary_Lifetime.validate_pin
      (self.boundary_lifetime, self.all'address, boundary.generation);
    return popup_publication_is_current_locked (self.all, id, popup, owner, revision);
  end popup_publication_is_current_locked;

  procedure capture_root_popup_width_locked
    (self        : Ref;
     lease       : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     boundary    : Guiyom.Widget.Boundary_Lease;
     popup       : not null Guiyom.Widget.Widget_Access;
     owner       : not null Guiyom.Widget.Widget_Access;
     id          : Guiyom.Widget.Window.Presentation.Overlay_Id;
     revision    : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
     constraints : out Guiyom.Axis_Constraints;
     current     : out Boolean)
  is
  begin
    current := False;
    constraints := (minimum => 0, maximum => Guiyom.finite_limit (0));
    if not popup_publication_is_current_locked
      (self, lease, boundary, popup, owner, id, revision)
    then
      return;
    end if;
    for item of self.overlays loop
      if item.id = id and then item.follow_owner_layout then
        constraints := popup_width_constraints
          (Guiyom.Widget.to_extent (self.width),
           Guiyom.Widget.to_extent (owner.get_geometry.width));
        current := True;
        return;
      end if;
    end loop;
  end capture_root_popup_width_locked;

  procedure settle_strict_failure
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    token : Guiyom.Widget.Lock_Token;
    result : Guiyom.Session_Internals.Window_Visibility_Commit;
    pending : Boolean := False;
    suffix : Natural := 0;
    transition : Guiyom.Widget.Focus_Transition;
    fallback : Guiyom.Widget.Widget_Access := null;
    empty_return_generation : Guiyom.Widget.Focus.Focus_Generation :=
      Guiyom.Widget.Focus.NO_GENERATION;
    changed : Boolean := False;
    rearm_attempted : Boolean := False;

    function failed_snapshot_current return Boolean is
      (self.control_revision = self.strict_failed_control and then
       self.layout_input_revision = self.strict_failed_layout and then
       self.theme_revision = self.strict_failed_theme and then
       self.surface_configuration.revision = self.strict_failed_configuration and then
       self.popup_publication_revision = self.strict_failed_popup);

    procedure finish_hide_attempt is
    begin
      self.acquire (token);
      -- Never clear a newer rejection published by a reentrant callback.
      if self.strict_hide_pending and then
         self.strict_failed_control = result.expected_revision and then
         self.strict_failed_layout = result.expected_layout and then
         self.strict_root = result.expected_root and then
         Interfaces.Unsigned_64(self.strict_failed_theme) = result.expected_theme and then
         Interfaces.Unsigned_64(self.strict_failed_configuration) =
           result.expected_configuration and then
         Interfaces.Unsigned_64(self.strict_failed_popup) = result.expected_popup
      then
        if result.committed and then self.popup_chain_depth /= 0 and then
           self.control_revision = result.snapshot.identity.revision
        then
          -- Logical Hide committed, but suffix retirement failed partway.
          -- Keep the exact remaining obligation under the new control tuple.
          self.strict_failed_control := self.control_revision;
        else
          self.strict_hide_pending := False;
        end if;
      end if;
      Guiyom.Widget.release (token);
    end finish_hide_attempt;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      if self.strict_panes and then self.is_visible and then
         self.layout_input_revision = Interfaces.Unsigned_64'Last
      then
        reject_strict_layout_locked (self.all);
      end if;
      pending := self.strict_hide_pending;
      if pending then
        result.conditional := True;
        result.strict_snapshot := True;
        result.expected_root := self.strict_root;
        result.expected_revision := self.strict_failed_control;
        result.expected_layout := self.strict_failed_layout;
        result.expected_theme := Interfaces.Unsigned_64(self.strict_failed_theme);
        result.expected_configuration :=
          Interfaces.Unsigned_64(self.strict_failed_configuration);
        result.expected_popup := Interfaces.Unsigned_64(self.strict_failed_popup);
        result.retire_popup_chain := True;
      elsif self.strict_suffix_pending /= 0 then
        suffix := self.strict_suffix_pending;
        if failed_snapshot_current and then
           self.popup_chain_ids = self.strict_failed_chain and then
           suffix <= self.popup_chain_depth
        then
          for item of self.overlays loop
            if item.id = self.strict_failed_chain(Popup_Chain_Index(suffix)) then
              fallback := item.focus_return_target;
              if self.compact_panes and then suffix = self.popup_chain_depth then
                empty_return_generation := item.empty_focus_generation;
              end if;
              exit;
            end if;
          end loop;
          -- One semantic return from the old suffix, never via intermediate
          -- panes that are about to retire. Existing Focus.Context owns it.
          if empty_return_generation /= Guiyom.Widget.Focus.NO_GENERATION and then
             self.focus.observation_current_locked(null, empty_return_generation)
          then
            prepare_focus_return_locked(self.all, fallback, transition);
          else
          for depth in suffix .. self.popup_chain_depth loop
            for item of self.overlays loop
              if item.id = self.strict_failed_chain(Popup_Chain_Index(depth)) and then
                 item.widget /= null and then
                 self.focus.current_is_within_locked
                   (item.widget, as_widget (self))
              then
                root_redirect_focus_if_within
                  (self.all, item.widget, fallback, transition);
                exit;
              end if;
            end loop;
          end loop;
          end if;
          for depth in suffix .. self.popup_chain_depth loop
            suppress_focus_restore_for_id_locked
              (self.all, self.strict_failed_chain(Popup_Chain_Index(depth)));
          end loop;
          clear_popup_chain_from_depth_locked (self.all, Positive(suffix));
          changed := True;
          self.is_layout_pending := True;
        end if;
        self.strict_suffix_pending := 0;
      end if;
    exception
      when others =>
        if suffix /= 0 and then failed_snapshot_current then
          declare same_prefix : Boolean := True; begin
            for depth in 1 .. self.popup_chain_depth loop
              same_prefix := same_prefix and then
                self.popup_chain_ids(Popup_Chain_Index(depth)) =
                  self.strict_failed_chain(Popup_Chain_Index(depth));
            end loop;
            if same_prefix then
              -- Reverse retirement may have settled a tail before failing.
              -- Keep only the exact still-owned prefix for the next attempt.
              changed := self.popup_chain_ids /= self.strict_failed_chain;
              self.strict_failed_chain := self.popup_chain_ids;
              if self.popup_chain_depth < suffix then
                self.strict_suffix_pending := 0;
                self.is_layout_pending := True;
              end if;
            end if;
          end;
        end if;
        Guiyom.Widget.release (token);
        Guiyom.Widget.complete_focus_transition (transition, suppress_failure => True);
        raise;
    end;
    Guiyom.Widget.release (token);
    if changed then
      rearm_attempted := True;
      self.invalidate_layout;
    end if;
    Guiyom.Widget.complete_focus_transition (transition);
    if pending then
      begin
        -- Session Z -> Window ordering, never while holding Window LCBS.
        apply_visibility (self.all, False, result);
      exception
        when failure : others =>
          declare primary : Ada.Exceptions.Exception_Occurrence; begin
            Ada.Exceptions.Save_Occurrence (primary, failure);
            -- A failed precommit keeps its original obligation. A committed
            -- Hide must independently settle already registered cleanup.
            if result.committed then
              begin finish_hide_attempt; exception when others => null; end;
            end if;
            begin drain_overlay_cleanups (self.all); exception when others => null; end;
            Ada.Exceptions.Reraise_Occurrence (primary);
          end;
      end;
      finish_hide_attempt;
    end if;
    drain_overlay_cleanups (self.all);
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        if changed and then not rearm_attempted then
          rearm_attempted := True;
          -- A partial retirement still owns the captured layout stamp.
          -- Rearm delivery without changing that stamp; successful settlement
          -- above schedules the new layout only after the suffix is gone.
          begin self.repaint; exception when others => null; end;
        end if;
        Guiyom.Widget.complete_focus_transition (transition, suppress_failure => True);
        begin drain_overlay_cleanups (self.all); exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end settle_strict_failure;

  function leave_menu_scope
    (self : Ref; lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     root, pane : not null Guiyom.Widget.Widget_Access;
     control : Guiyom.Protocol.Window_Control.Control_Revision;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
     return Boolean
  is
    token : Guiyom.Widget.Lock_Token;
    accepted : Boolean := False;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      if self.strict_panes and then self.is_visible and then
         strict_root_current_locked (self.all) and then
         self.strict_root = root and then self.control_revision = control and then
         self.popup_publication_revision = publication and then
         self.popup_chain_depth /= 0 and then
         popup_widget_at_depth_locked (self.all, Positive(self.popup_chain_depth)) = pane
      then
        self.strict_ready := False;
        self.strict_repeat_deferred := False;
        self.strict_suffix_pending := self.popup_chain_depth;
        self.strict_failed_chain := self.popup_chain_ids;
        self.strict_failed_control := control;
        self.strict_failed_layout := self.layout_input_revision;
        self.strict_failed_theme := self.theme_revision;
        self.strict_failed_configuration := self.surface_configuration.revision;
        self.strict_failed_popup := publication;
        accepted := True;
      end if;
    exception when others => Guiyom.Widget.release (token); raise; end;
    Guiyom.Widget.release (token);
    if accepted then settle_strict_failure (self, lease); end if;
    return accepted;
  end leave_menu_scope;

  procedure publish_ready_presentation (self : in out Object) is
    token : Guiyom.Widget.Lock_Token;
    result : Guiyom.Session_Internals.Window_Visibility_Commit;
    required : Boolean := False;
  begin
    self.acquire (token);
    begin
      required := self.strict_panes and then self.is_visible and then
        self.strict_ready_attempt_revision /= self.control_revision and then
        content_readiness_locked (self).ready;
      if required then
        result.conditional := True;
        result.expected_revision := self.control_revision;
        result.require_content_ready := True;
        result.strict_snapshot := True;
        result.expected_layout := self.layout_input_revision;
        result.expected_theme := Interfaces.Unsigned_64(self.theme_revision);
        result.expected_configuration :=
          Interfaces.Unsigned_64(self.surface_configuration.revision);
        result.expected_popup := Interfaces.Unsigned_64(self.popup_publication_revision);
      end if;
    exception when others => Guiyom.Widget.release (token); raise; end;
    Guiyom.Widget.release (token);
    if required then apply_visibility (self, True, result); end if;
  end publish_ready_presentation;

  procedure visual_callback
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     credit : not null access Boolean;
     blocking_closed : Boolean)
  is
    self : constant Ref := from_widget (object);
    more : Boolean := False;
    requested : Boolean;
    prepared, deferred : Boolean := False;
    function terminal_strict_layout return Boolean is
      token : Guiyom.Widget.Lock_Token;
      terminal : Boolean;
    begin
      self.acquire (token);
      terminal := self.strict_panes and then
        self.layout_input_revision = Interfaces.Unsigned_64'Last and then
        not self.is_visible and then not self.strict_hide_pending;
      if terminal then
        -- Permanent admission closure is not a stale-layout retry demand.
        -- The existing conditional settlement has retired visibility first.
        self.strict_ready := False;
        self.is_layout_pending := False;
        self.is_paint_pending := False;
        self.paint_rearm_pending := False;
        self.prepared_paint_deferred := False;
      end if;
      Guiyom.Widget.release (token);
      return terminal;
    end terminal_strict_layout;
  begin
    require_lease (self, lease);
    if self.destroy_requested then return; end if;
    -- The default metric and Label preparation both require an outermost
    -- visual entry, not merely one recursive LCBS token released below.
    if self.lock_owner = Ada.Task_Identification.Current_Task then
      rearm_prepared_layout (self.all);
      return;
    end if;
    settle_strict_failure (self, lease);
    if terminal_strict_layout then return; end if;
    if credit.all or else blocking_closed then
      process_selection_restage (self, lease, credit, blocking_closed, more);
      if more then
        requested := Guiyom.Session.Widget_Bridge.request_window_blocking_credit
          (self.context.all, self.identity);
        if not requested then
          raise Program_Error with "Window: live selection restage lost Session readiness";
        end if;
      end if;
    end if;
    prepare_default_line_height (self.all);
    prepare_label_root_layout (self.all, prepared, deferred);
    if deferred then
      if prepared then finish_prepared_layout (self.all); end if;
      settle_strict_failure (self, lease);
      if terminal_strict_layout then return; end if;
      rearm_prepared_layout (self.all);
      return;
    end if;
    begin
      self.on_paint;
    exception
      when failure : others =>
        declare
          primary : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence (primary, failure);
          if prepared then
            begin
              finish_prepared_layout (self.all);
            exception
              when others => self.prepared_layout_quarantined := True;
            end;
          end if;
          Ada.Exceptions.Reraise_Occurrence (primary);
        end;
    end;
    if prepared then finish_prepared_layout (self.all); end if;
    settle_strict_failure (self, lease);
    if terminal_strict_layout then return; end if;
    if self.prepared_paint_deferred then
      rearm_prepared_layout (self.all);
      return;
    end if;
    deliver_strict_root_after_layout(self, lease);
    publish_ready_presentation (self.all);
    deliver_popup_after_layout (self, lease);
    dispatch_ready_pointer_repeat(self, temporal_opportunity => False);
  end visual_callback;

  procedure test_paint_stale_prepared_layout
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      if not self.prepared_paint_required or else
        (not self.is_layout_pending and then prepared_root_current_locked (self.all))
      then
        raise Program_Error with "Window test requires a stale prepared paint";
      end if;
      -- Hold the same root frame so admission cannot become fresh between
      -- this guard and the real paint gate. That gate returns before rendering.
      self.on_paint;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end test_paint_stale_prepared_layout;

  procedure test_cache_label_batch
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_lease (self, lease);
    self.acquire (token);
    begin
      if not self.cached_batch.commands.is_empty then
        raise Program_Error with "Window test batch must initially be empty";
      end if;
      self.draw_visible_children (self.cached_batch);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end test_cache_label_batch;

  function test_cached_batch_command_count
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  return Natural
  is
    token : Guiyom.Widget.Lock_Token;
    result : Natural;
  begin
    require_lease (self, lease);
    self.acquire (token);
    result := Natural(self.cached_batch.commands.length);
    Guiyom.Widget.release (token);
    return result;
  end test_cached_batch_command_count;

  procedure test_prepare_label_root_layout
    (self : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     prepared, deferred : out Boolean) is
  begin
    require_lease (self, lease);
    prepare_label_root_layout (self.all, prepared, deferred);
    if prepared then finish_prepared_layout (self.all); end if;
  end test_prepare_label_root_layout;

  procedure test_dispatch_visual
    (self  : Ref;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    credit : aliased Boolean := False;
  begin
    require_lease (self, lease);
    visual_callback (as_widget (self), lease, credit'access, False);
  end test_dispatch_visual;

  function text_commit_callback
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     text   : String) return Boolean
  is
    self : constant Ref := from_widget (object);
  begin
    require_lease (self, lease);
    return route_generated_text (self.all, text);
  end text_commit_callback;

  function text_target_capture_callback
    (object            : Guiyom.Widget.Widget_Access;
     lease             : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     target_generation : out Guiyom.Display.Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status
  is
    self : constant Ref := from_widget (object);
  begin
    require_lease (self, lease);
    return capture_text_target (self.all, target_generation, snapshot);
  end text_target_capture_callback;

  function text_transaction_callback
    (object            : Guiyom.Widget.Widget_Access;
     lease             : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     target_generation : Guiyom.Display.Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status
  is
    self : constant Ref := from_widget (object);
  begin
    require_lease (self, lease);
    return apply_text_transaction (self.all, target_generation, transaction);
  end text_transaction_callback;

  procedure snapshot_callback
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     item   : out Guiyom.Snapshot.Window_Snapshot) is
  begin
    capture_recovery_snapshot (from_widget (object), lease, item);
  end snapshot_callback;

  procedure clear_binding_callback
    (object : Guiyom.Widget.Widget_Access;
     lease  : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    clear_typography_layout_binding (from_widget (object), lease);
  end clear_binding_callback;

  procedure cleanup_callback
    (object   : Guiyom.Widget.Widget_Access;
     phase    : in out Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase;
     result   : out Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result;
     identity : out Guiyom.Protocol.Window_Control.Command_Identity;
     waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter) is
  begin
    cleanup_step (from_widget (object), phase, result, identity, waiter);
  end cleanup_callback;

  procedure reclaim_callback
    (object : Guiyom.Widget.Widget_Access;
     result : out Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result) is
  begin
    request_storage_reclaim (from_widget (object), result);
  end reclaim_callback;

  procedure commit_modal_callback
    (object        : Guiyom.Widget.Widget_Access;
     modal         : Boolean; active : out Boolean) is
  begin
    commit_modal_state (from_widget (object).all, modal, active);
  end commit_modal_callback;

  procedure commit_visibility_callback
    (object : Guiyom.Widget.Widget_Access;
     visible : Boolean; modal_available : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit;
     retire_input : access procedure (token : Guiyom.Widget.Lock_Token) := null) is
  begin
    commit_visibility_state
      (from_widget (object).all, visible, modal_available, result, retire_input);
  end commit_visibility_callback;

  procedure cancel_presentation_callback
    (object : Guiyom.Widget.Widget_Access;
     lease : in out Guiyom.Session_Internals.Window_Call_Lease;
     key : Guiyom.Display_Channels.Presentation_Key)
  is
    result : Guiyom.Session_Internals.Window_Visibility_Commit;
    self : constant Ref := from_widget (object);
  begin
    require_lease (self, lease);
    result.check_attempt := True;
    result.expected_attempt := key;
    result.retire_popup_chain := True;
    apply_visibility (self.all, False, result);
    drain_overlay_cleanups (self.all);
  end cancel_presentation_callback;

  function callback_set return Guiyom.Session.Widget_Bridge.Window_Callbacks is
  begin
    return
      (cancel_presentation => cancel_presentation_callback'access,
       dispatch_event       => dispatch_callback'access,
       dispatch_temporal    => temporal_callback'access,
       dispatch_visual      => visual_callback'access,
       commit_text          => text_commit_callback'access,
       capture_text_target  => text_target_capture_callback'access,
       apply_text_transaction => text_transaction_callback'access,
       capture_snapshot     => snapshot_callback'access,
       clear_binding      => clear_binding_callback'access,
       cleanup_step       => cleanup_callback'access,
       request_reclaim    => reclaim_callback'access,
       commit_modal_state => commit_modal_callback'access,
       commit_visibility => commit_visibility_callback'access);
  end callback_set;

  function create
    (context             : not null Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy;
     transient_for       : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
     dismissal_policy    : Guiyom.Widget.Window.Dismissal_Policy :=
                             Guiyom.Widget.Window.Destroy_On_Close;
     compose_initial : access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) := null;
     transient_authority : access Guiyom.Session_Internals.Window_Call_Lease := null;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null;
     require_fixed_size : Boolean := True)
  return Guiyom.Window_Identity
  is
    self : constant Ref :=
      create_object (context, initial_client_size, title, policy, transient_for, dismissal_policy, compose_initial, transient_authority,
       preparation, require_fixed_size);
  begin
    return self.identity;
  end create;

end Guiyom.Widget.Window_Impl;
