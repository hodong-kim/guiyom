-- ============================================================================
-- guiyom-c.ads
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Interfaces.C;
with Interfaces.C.Strings;
with System;

package Guiyom.C is

  -- FFI contract:
  -- This layer does not normalize invalid ownership/lifetime violations.
  -- APIs with an existing failure sentinel may reject malformed foreign
  -- scalars or missing required callback pointers before entering Ada semantic
  -- state.  The Size Policy and Box child-grow APIs validate foreign values,
  -- contain every Ada exception, and report failure with C false.  Listener
  -- registration returns listener ID 0 for a null handler or invalid event tag,
  -- and List_View adapter construction returns null when a required callback is
  -- missing.  These rules do not introduce a process-global or thread-local
  -- last-error facility.
  -- The Combo_Box selected-index setter is additionally required to reject
  -- invalid foreign indices without allowing Ada range or indexed-selection
  -- exceptions to cross the C ABI boundary.

  -- Handle ownership:
  -- Widget, Context, Radio_Group, and Adapter are opaque handles for
  -- foreign callers.  Unless a specific API states otherwise, these values are
  -- not owned by the caller and must not be deallocated or modified outside the
  -- corresponding Guiyom API.

  type Widget      is new System.Address;
  type Context     is new System.Address;
  type Window      is new System.Address;
  type Radio_Group is new System.Address;
  type Adapter     is new System.Address;

  NULL_WIDGET  : constant Widget  := Widget(System.Null_Address);
  NULL_CONTEXT : constant Context := Context(System.Null_Address);
  NULL_WINDOW  : constant Window  := Window(System.Null_Address);

  type Context_Access is access all Context
  with convention => c;

  type Window_Access is access all Window
  with convention => c;

  type C_Bool_Access is access all Interfaces.C.C_bool
  with convention => c;

  subtype C_Status is Interfaces.Integer_32;
  C_STATUS_OK                 : constant C_Status := 0;
  C_STATUS_INVALID_ARGUMENT   : constant C_Status := 1;
  C_STATUS_INVALID_HANDLE     : constant C_Status := 2;
  C_STATUS_INVALID_STATE      : constant C_Status := 3;
  C_STATUS_CONTRACT_VIOLATION : constant C_Status := 4;
  C_STATUS_OUT_OF_MEMORY      : constant C_Status := 5;
  C_STATUS_EXTERNAL_FAILURE   : constant C_Status := 6;
  C_STATUS_INTERNAL_ERROR     : constant C_Status := 7;

  -- Opaque listener handle returned to foreign callers.
  -- The value is owned by the widget listener registry and must be passed back
  -- unchanged to guiyom_widget_remove_listener.
  subtype Listener_Id is Interfaces.Unsigned_64;
  type Listener_Id_Access is access all Listener_Id
  with convention => c;

  subtype C_Event_Type is Interfaces.Integer_32;
  C_EVENT_NONE                 : constant C_Event_Type := 0;
  C_EVENT_WINDOW_REALIZED      : constant C_Event_Type := 1;
  C_EVENT_WINDOW_REDRAW_NEEDED : constant C_Event_Type := 2;
  C_EVENT_WINDOW_CLOSE         : constant C_Event_Type := 3;
  C_EVENT_WINDOW_RESIZE        : constant C_Event_Type := 4;
  C_EVENT_MOUSE_BUTTON_PRESS   : constant C_Event_Type := 5;
  C_EVENT_MOUSE_BUTTON_RELEASE : constant C_Event_Type := 6;
  C_EVENT_MOUSE_WHEEL          : constant C_Event_Type := 7;
  C_EVENT_MOUSE_MOTION         : constant C_Event_Type := 8;
  C_EVENT_MOUSE_ENTER          : constant C_Event_Type := 9;
  C_EVENT_MOUSE_LEAVE          : constant C_Event_Type := 10;
  C_EVENT_MOUSE_CANCEL         : constant C_Event_Type := 11;
  C_EVENT_KEY_PRESS            : constant C_Event_Type := 12;
  C_EVENT_KEY_RELEASE          : constant C_Event_Type := 13;
  C_EVENT_KEY_CANCEL           : constant C_Event_Type := 14;
  C_EVENT_FOCUS_IN             : constant C_Event_Type := 15;
  C_EVENT_FOCUS_OUT            : constant C_Event_Type := 16;
  C_EVENT_INPUT_RESET          : constant C_Event_Type := 17;
  C_EVENT_RECOVERY_TICK        : constant C_Event_Type := 18;
  C_EVENT_SYSTEM_ERROR         : constant C_Event_Type := 19;

  subtype C_String is Interfaces.C.Strings.chars_ptr;
  subtype C_Int64 is Interfaces.Integer_64;
  subtype C_UInt32 is Interfaces.Unsigned_32;
  subtype C_UInt64 is Interfaces.Unsigned_64;

  subtype C_Window_Creation_Role is C_UInt32;
  C_WINDOW_CREATION_ROLE_ORDINARY :
    constant C_Window_Creation_Role := 0;
  C_WINDOW_CREATION_ROLE_NON_ACTIVATING_AUXILIARY :
    constant C_Window_Creation_Role := 1;

  subtype C_Usable_Area_Query_Status is C_UInt32;
  C_USABLE_AREA_AVAILABLE   : constant C_Usable_Area_Query_Status := 0;
  C_USABLE_AREA_UNAVAILABLE : constant C_Usable_Area_Query_Status := 1;
  C_USABLE_AREA_UNSUPPORTED : constant C_Usable_Area_Query_Status := 2;
  C_USABLE_AREA_FAILED      : constant C_Usable_Area_Query_Status := 3;

  type C_Usable_Area_Query_Result is record
    status   : C_Usable_Area_Query_Status := C_USABLE_AREA_UNSUPPORTED;
    reserved : C_UInt32 := 0;
    x        : C_Int64 := 0;
    y        : C_Int64 := 0;
    width    : C_Int64 := 0;
    height   : C_Int64 := 0;
  end record
  with convention => c;

  for C_Usable_Area_Query_Result use record
    status   at 0  range 0 .. 31;
    reserved at 4  range 0 .. 31;
    x        at 8  range 0 .. 63;
    y        at 16 range 0 .. 63;
    width    at 24 range 0 .. 63;
    height   at 32 range 0 .. 63;
  end record;
  for C_Usable_Area_Query_Result'size use 40 * System.Storage_Unit;

  type C_Usable_Area_Query_Result_Access is
    access all C_Usable_Area_Query_Result
  with convention => c;

  C_DEFAULT_USABLE_AREA_QUERY_RESULT : constant C_Usable_Area_Query_Result :=
    (status   => C_USABLE_AREA_UNSUPPORTED,
     reserved => 0,
     x        => 0,
     y        => 0,
     width    => 0,
     height   => 0);

  subtype C_Font_Weight is C_UInt32;
  C_FONT_WEIGHT_THIN        : constant C_Font_Weight := 100;
  C_FONT_WEIGHT_EXTRA_LIGHT : constant C_Font_Weight := 200;
  C_FONT_WEIGHT_LIGHT       : constant C_Font_Weight := 300;
  C_FONT_WEIGHT_NORMAL      : constant C_Font_Weight := 400;
  C_FONT_WEIGHT_MEDIUM      : constant C_Font_Weight := 500;
  C_FONT_WEIGHT_SEMI_BOLD   : constant C_Font_Weight := 600;
  C_FONT_WEIGHT_BOLD        : constant C_Font_Weight := 700;
  C_FONT_WEIGHT_EXTRA_BOLD  : constant C_Font_Weight := 800;
  C_FONT_WEIGHT_BLACK       : constant C_Font_Weight := 900;

  subtype C_Font_Style is C_UInt32;
  C_FONT_STYLE_NORMAL  : constant C_Font_Style := 0;
  C_FONT_STYLE_ITALIC  : constant C_Font_Style := 1;
  C_FONT_STYLE_OBLIQUE : constant C_Font_Style := 2;

  subtype C_Font_Stretch is C_UInt32;
  C_FONT_STRETCH_ULTRA_CONDENSED : constant C_Font_Stretch := 1;
  C_FONT_STRETCH_EXTRA_CONDENSED : constant C_Font_Stretch := 2;
  C_FONT_STRETCH_CONDENSED       : constant C_Font_Stretch := 3;
  C_FONT_STRETCH_SEMI_CONDENSED  : constant C_Font_Stretch := 4;
  C_FONT_STRETCH_NORMAL          : constant C_Font_Stretch := 5;
  C_FONT_STRETCH_SEMI_EXPANDED   : constant C_Font_Stretch := 6;
  C_FONT_STRETCH_EXPANDED        : constant C_Font_Stretch := 7;
  C_FONT_STRETCH_EXTRA_EXPANDED  : constant C_Font_Stretch := 8;
  C_FONT_STRETCH_ULTRA_EXPANDED  : constant C_Font_Stretch := 9;

  C_DEFAULT_FONT_SIZE : constant C_Int64 := 14;

  type C_Font_Description is record
    family  : C_String       := Interfaces.C.Strings.Null_Ptr;
    size    : C_Int64        := C_DEFAULT_FONT_SIZE;
    weight  : C_Font_Weight  := C_FONT_WEIGHT_NORMAL;
    style   : C_Font_Style   := C_FONT_STYLE_NORMAL;
    stretch : C_Font_Stretch := C_FONT_STRETCH_NORMAL;
  end record
  with convention => c;

  C_OPTIONAL_EXTENT_UNSPECIFIED : constant C_UInt32 := 0;
  C_OPTIONAL_EXTENT_FINITE      : constant C_UInt32 := 1;
  C_POLICY_MAXIMUM_UNSPECIFIED  : constant C_UInt32 := 0;
  C_POLICY_MAXIMUM_FINITE       : constant C_UInt32 := 1;
  C_POLICY_MAXIMUM_UNBOUNDED    : constant C_UInt32 := 2;

  type C_Axis_Size_Policy is record
    minimum_kind    : C_UInt32 := C_OPTIONAL_EXTENT_UNSPECIFIED;
    preferred_kind  : C_UInt32 := C_OPTIONAL_EXTENT_UNSPECIFIED;
    maximum_kind    : C_UInt32 := C_POLICY_MAXIMUM_UNSPECIFIED;
    reserved        : C_UInt32 := 0;
    minimum_value   : C_Int64 := 0;
    preferred_value : C_Int64 := 0;
    maximum_value   : C_Int64 := 0;
  end record
  with convention => c;

  for C_Axis_Size_Policy use record
    minimum_kind    at 0  range 0 .. 31;
    preferred_kind  at 4  range 0 .. 31;
    maximum_kind    at 8  range 0 .. 31;
    reserved        at 12 range 0 .. 31;
    minimum_value   at 16 range 0 .. 63;
    preferred_value at 24 range 0 .. 63;
    maximum_value   at 32 range 0 .. 63;
  end record;
  for C_Axis_Size_Policy'size use 40 * System.Storage_Unit;

  type C_Size_Policy is record
    horizontal : C_Axis_Size_Policy;
    vertical   : C_Axis_Size_Policy;
  end record
  with convention => c;

  for C_Size_Policy use record
    horizontal at 0  range 0 .. 319;
    vertical   at 40 range 0 .. 319;
  end record;
  for C_Size_Policy'size use 80 * System.Storage_Unit;

  type C_Size_Policy_Access is access all C_Size_Policy
  with convention => c;

  C_DEFAULT_AXIS_SIZE_POLICY : constant C_Axis_Size_Policy :=
    (minimum_kind    => C_OPTIONAL_EXTENT_UNSPECIFIED,
     preferred_kind  => C_OPTIONAL_EXTENT_UNSPECIFIED,
     maximum_kind    => C_POLICY_MAXIMUM_UNSPECIFIED,
     reserved        => 0,
     minimum_value   => 0,
     preferred_value => 0,
     maximum_value   => 0);

  C_DEFAULT_SIZE_POLICY : constant C_Size_Policy :=
    (horizontal => C_DEFAULT_AXIS_SIZE_POLICY,
     vertical   => C_DEFAULT_AXIS_SIZE_POLICY);

  -- Fixed in-process border intent. RGBA is packed as 0xRRGGBBAA.
  type C_Border_Policy is record
    display      : C_UInt32 := 0;
    width_source : C_UInt32 := 0;
    color_source : C_UInt32 := 0;
    rgba         : C_UInt32 := 0;
    width        : C_Int64 := 0;
  end record
  with convention => c;
  for C_Border_Policy use record
    display      at 0  range 0 .. 31;
    width_source at 4  range 0 .. 31;
    color_source at 8  range 0 .. 31;
    rgba         at 12 range 0 .. 31;
    width        at 16 range 0 .. 63;
  end record;
  for C_Border_Policy'size use 24 * System.Storage_Unit;
  type C_Border_Policy_Access is access all C_Border_Policy
  with convention => c;
  type C_UInt32_Access is access all C_UInt32
  with convention => c;

  type C_Event_Handler is access function
    (sender    : System.Address;
     event     : System.Address;
     user_data : System.Address)
  return Interfaces.C.C_bool
  with convention => c;

  -- [Core & Events]

  function context_create (result : Context_Access) return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_context_create";

  function context_destroy (handle : Context_Access) return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_context_destroy";

  function context_iterate
    (handle         : Context;
     timeout_ms     : C_Int64;
     dispatched_out : C_Bool_Access)
  return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_context_iterate";

  function context_query_usable_area
    (handle     : Context;
     x          : C_Int64;
     y          : C_Int64;
     result_out : C_Usable_Area_Query_Result_Access)
  return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_context_query_usable_area";

  procedure string_free (text : C_String);
  pragma export (c, string_free, "guiyom_string_free");

  function window_create
    (host_context : Context;
     width        : Interfaces.C.int;
     height       : Interfaces.C.int;
     title        : C_String;
     role         : C_Window_Creation_Role;
     accepted_out : C_Bool_Access;
     result       : Window_Access)
  return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_window_create";

  function window_destroy (handle : Window_Access) return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_window_destroy";

  function window_add_child
    (handle                    : Window;
     child                     : Widget;
     ownership_transferred_out : C_Bool_Access)
  return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_window_add_child";

  function window_set_visible
    (handle : Window;
     state  : Interfaces.C.C_bool)
  return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_window_set_visible";

  function window_request_client_size
    (handle       : Window;
     width        : C_Int64;
     height       : C_Int64;
     accepted_out : C_Bool_Access)
  return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_window_request_client_size";

  function window_request_position
    (handle       : Window;
     x            : C_Int64;
     y            : C_Int64;
     accepted_out : C_Bool_Access)
  return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_window_request_position";

  function window_add_listener
    (handle     : Window;
     event_type : C_Event_Type;
     handler    : C_Event_Handler;
     user_data  : System.Address;
     result     : Listener_Id_Access)
  return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_window_add_listener";

  function window_remove_listener
    (handle     : Window;
     event_type : C_Event_Type;
     id         : Listener_Id)
  return C_Status
  with export        => True,
       convention    => c,
       external_name => "guiyom_window_remove_listener";

  -- The callback and user_data are borrowed and retained exactly as supplied.
  -- A true callback result consumes the event.  Null handler or an invalid
  -- event tag is rejected with listener ID 0 before registration.
  function widget_add_listener
    (handle     : Widget;
     event_type : C_Event_Type;
     handler    : C_Event_Handler;
     user_data  : System.Address)
  return Listener_Id;
  pragma export (c, widget_add_listener,
                 "guiyom_widget_add_listener");

  procedure widget_remove_listener
    (handle     : Widget;
     event_type : C_Event_Type;
     id         : Listener_Id);
  pragma export (c, widget_remove_listener,
                 "guiyom_widget_remove_listener");

  -- [Base Widget]

  function widget_add_child
    (parent                    : Widget;
     child                     : Widget;
     ownership_transferred_out : C_Bool_Access)
  return C_Status;
  pragma export (c, widget_add_child, "guiyom_widget_add_child");

  procedure widget_destroy (handle : Widget);
  pragma export (c, widget_destroy, "guiyom_widget_destroy");

  procedure widget_set_visible
    (handle : Widget;
     state  : Interfaces.C.C_bool);
  pragma export (c, widget_set_visible, "guiyom_widget_set_visible");

  function widget_set_border_policy
    (handle : Widget;
     policy : C_Border_Policy_Access) return C_Status
  with export => True, convention => c,
       external_name => "guiyom_widget_set_border_policy";
  function widget_get_border_policy
    (handle : Widget;
     policy_out : C_Border_Policy_Access) return C_Status
  with export => True, convention => c,
       external_name => "guiyom_widget_get_border_policy";
  function widget_reset_border_policy (handle : Widget) return C_Status
  with export => True, convention => c,
       external_name => "guiyom_widget_reset_border_policy";
  function widget_get_border_surface
    (handle : Widget;
     surface_out : C_UInt32_Access) return C_Status
  with export => True, convention => c,
       external_name => "guiyom_widget_get_border_surface";

  function widget_set_size_policy
    (handle : Widget;
     policy : C_Size_Policy_Access)
  return Interfaces.C.C_bool;
  pragma export (c, widget_set_size_policy,
                 "guiyom_widget_set_size_policy");

  function widget_get_size_policy
    (handle     : Widget;
     policy_out : C_Size_Policy_Access)
  return Interfaces.C.C_bool;
  pragma export (c, widget_get_size_policy,
                 "guiyom_widget_get_size_policy");

  function widget_clear_size_policy (handle : Widget)
  return Interfaces.C.C_bool;
  pragma export (c, widget_clear_size_policy,
                 "guiyom_widget_clear_size_policy");

  -- [Toggles & Buttons]

  function widget_button_create (text : C_String) return Widget;
  pragma export (c, widget_button_create,
                 "guiyom_widget_button_create");

  procedure widget_button_set_text
    (btn  : Widget;
     text : C_String);
  pragma export (c, widget_button_set_text,
                 "guiyom_widget_button_set_text");

  function widget_switch_create (text : C_String) return Widget;
  pragma export (c, widget_switch_create,
                 "guiyom_widget_switch_create");

  function widget_check_box_create (text : C_String) return Widget;
  pragma export (c, widget_check_box_create,
                 "guiyom_widget_check_box_create");

  function radio_group_create return Radio_Group;
  pragma export (c, radio_group_create,
                 "guiyom_radio_group_create");

  function radio_group_ref (group : Radio_Group) return Radio_Group;
  pragma export (c, radio_group_ref, "guiyom_radio_group_ref");

  procedure radio_group_unref (group : Radio_Group);
  pragma export (c, radio_group_unref, "guiyom_radio_group_unref");

  function widget_radio_button_create
    (text  : C_String;
     group : Radio_Group)
  return Widget;
  pragma export (c, widget_radio_button_create,
                 "guiyom_widget_radio_button_create");

  function widget_toggle_is_checked (toggle : Widget)
  return Interfaces.C.C_bool;
  pragma export (c, widget_toggle_is_checked,
                 "guiyom_widget_toggle_is_checked");

  procedure widget_toggle_set_checked
    (toggle : Widget;
     state  : Interfaces.C.C_bool);
  pragma export (c, widget_toggle_set_checked,
                 "guiyom_widget_toggle_set_checked");

  -- [ComboBox]

  function widget_combo_box_create return Widget;
  pragma export (c, widget_combo_box_create,
                 "guiyom_widget_combo_box_create");

  procedure widget_combo_box_add_item
    (combo : Widget;
     text  : C_String);
  pragma export (c, widget_combo_box_add_item,
                 "guiyom_widget_combo_box_add_item");

  procedure widget_combo_box_clear_items (combo : Widget);
  pragma export (c, widget_combo_box_clear_items,
                 "guiyom_widget_combo_box_clear_items");

  procedure widget_combo_box_set_selected_index
    (combo : Widget;
     index : Interfaces.C.int);
  pragma export (c, widget_combo_box_set_selected_index,
                 "guiyom_widget_combo_box_set_selected_index");

  function widget_combo_box_get_selected_index (combo : Widget)
  return Interfaces.C.int;
  pragma export (c, widget_combo_box_get_selected_index,
                 "guiyom_widget_combo_box_get_selected_index");

  function widget_combo_box_get_selected_text (combo : Widget) return C_String;
  pragma export (c, widget_combo_box_get_selected_text,
                 "guiyom_widget_combo_box_get_selected_text");

  -- [TextField]

  function widget_text_field_create (text : C_String) return Widget;
  pragma export (c, widget_text_field_create,
                 "guiyom_widget_text_field_create");

  procedure widget_text_field_set_text
    (tf   : Widget;
     text : C_String);
  pragma export (c, widget_text_field_set_text,
                 "guiyom_widget_text_field_set_text");

  function widget_text_field_get_text (tf : Widget) return C_String;
  pragma export (c, widget_text_field_get_text,
                 "guiyom_widget_text_field_get_text");

  -- [Expander]

  function widget_expander_create (title : C_String) return Widget;
  pragma export (c, widget_expander_create,
                 "guiyom_widget_expander_create");

  function widget_expander_set_content
    (expander                  : Widget;
     child                     : Widget;
     ownership_transferred_out : C_Bool_Access)
  return C_Status;
  pragma export (c, widget_expander_set_content,
                 "guiyom_widget_expander_set_content");

  procedure widget_expander_set_expanded
    (expander : Widget;
     state    : Interfaces.C.C_bool);
  pragma export (c, widget_expander_set_expanded,
                 "guiyom_widget_expander_set_expanded");

  function widget_expander_is_expanded (expander : Widget)
  return Interfaces.C.C_bool;
  pragma export (c, widget_expander_is_expanded,
                 "guiyom_widget_expander_is_expanded");

  -- [Scroll Viewport & Layouts]

  function widget_frame_create return Widget;
  pragma export (c, widget_frame_create, "guiyom_widget_frame_create");

  function widget_scroll_area_create return Widget;
  pragma export (c, widget_scroll_area_create,
                 "guiyom_widget_scroll_area_create");

  function widget_scroll_area_set_content
    (area : Widget;
     child : Widget;
     ownership_transferred_out : C_Bool_Access)
  return C_Status;
  pragma export (c, widget_scroll_area_set_content,
                 "guiyom_widget_scroll_area_set_content");

  function widget_scroll_area_set_policies
    (area : Widget;
     horizontal : Interfaces.C.int;
     vertical   : Interfaces.C.int)
  return C_Status;
  pragma export (c, widget_scroll_area_set_policies,
                 "guiyom_widget_scroll_area_set_policies");

  function widget_scroll_viewport_create return Widget;
  pragma export (c, widget_scroll_viewport_create,
                 "guiyom_widget_scroll_viewport_create");

  function widget_layout_row_create return Widget;
  pragma export (c, widget_layout_row_create,
                 "guiyom_widget_layout_row_create");

  function widget_layout_column_create return Widget;
  pragma export (c, widget_layout_column_create,
                 "guiyom_widget_layout_column_create");

  function widget_layout_form_create return Widget;
  pragma export (c, widget_layout_form_create,
    "guiyom_widget_layout_form_create");

  C_FORM_LABEL_CELL : constant C_UInt32 := 0;
  C_FORM_VALUE_CELL : constant C_UInt32 := 1;
  function widget_layout_form_add_cell
    (layout : Widget; child : Widget; row : C_UInt32; role : C_UInt32;
     ownership_transferred_out : C_Bool_Access) return C_Status;
  pragma export (c, widget_layout_form_add_cell,
    "guiyom_widget_layout_form_add_cell");
  function widget_layout_form_set_spacing
    (layout : Widget; spacing : C_Int64) return C_Status;
  pragma export (c, widget_layout_form_set_spacing,
    "guiyom_widget_layout_form_set_spacing");
  function widget_layout_form_set_padding
    (layout : Widget; left, top, right, bottom : C_Int64) return C_Status;
  pragma export (c, widget_layout_form_set_padding,
    "guiyom_widget_layout_form_set_padding");

  procedure widget_layout_box_set_spacing
    (layout  : Widget;
     spacing : C_Int64);
  pragma export (c, widget_layout_box_set_spacing,
                 "guiyom_widget_layout_box_set_spacing");

  function widget_layout_box_set_child_grow_weight
    (layout : Widget;
     child  : Widget;
     weight : C_UInt64)
  return Interfaces.C.C_bool;
  pragma export (c, widget_layout_box_set_child_grow_weight,
                 "guiyom_widget_layout_box_set_child_grow_weight");

  function widget_layout_box_get_child_grow_weight
    (layout     : Widget;
     child      : Widget;
     weight_out : access C_UInt64)
  return Interfaces.C.C_bool;
  pragma export (c, widget_layout_box_get_child_grow_weight,
                 "guiyom_widget_layout_box_get_child_grow_weight");

  -- [Virtual List View]

  type C_List_View_Get_Count is access function
    (user_data : System.Address) return Interfaces.C.int
    with convention => c;

  type C_List_View_Create_Widget is access function
    (user_data : System.Address) return Widget
    with convention => c;

  type C_List_View_Bind_Widget is access procedure
    (item      : Widget;
     index     : Interfaces.C.int;
     user_data : System.Address)
    with convention => c;

  -- Returns a newly allocated adapter with an initial reference count of 1.
  -- All three callbacks are required; a missing callback returns null.  The
  -- callback pointers and user_data are borrowed through the adapter lifetime
  -- and are never freed by Guiyom.  get_count must return a non-negative count;
  -- create_widget must return a non-null, transferable Widget; bind_widget
  -- receives a borrowed Widget and a one-based index.  Foreign callbacks must
  -- return normally rather than unwind an exception across the C ABI.
  function list_view_adapter_create
    (get_count_cb     : C_List_View_Get_Count;
     create_widget_cb : C_List_View_Create_Widget;
     bind_widget_cb   : C_List_View_Bind_Widget;
     user_data        : System.Address)
  return Adapter
  with export        => True,
       convention => c,
       external_name => "guiyom_list_view_adapter_create";

  -- Returns the same adapter identity with one additional retained reference.
  function adapter_ref (handle : Adapter) return Adapter;
  pragma export (c, adapter_ref, "guiyom_adapter_ref");

  -- Releases one adapter reference.  After the final unref, the adapter handle
  -- is no longer valid.
  procedure adapter_unref (handle : Adapter);
  pragma export (c, adapter_unref, "guiyom_adapter_unref");

  -- Retains the supplied adapter for the lifetime of the returned List_View.
  -- The caller remains responsible for releasing its own adapter references.
  function widget_list_view_create
    (adapter_handle : Adapter;
     item_height    : Interfaces.C.int)
  return Widget;
  pragma export (c, widget_list_view_create, "guiyom_widget_list_view_create");

  procedure widget_list_view_reload (view : Widget);
  pragma export (c, widget_list_view_reload,
                 "guiyom_widget_list_view_reload");

  procedure widget_list_view_set_selected_index
    (view  : Widget;
     index : Interfaces.C.int);
  pragma export (c, widget_list_view_set_selected_index,
                 "guiyom_widget_list_view_set_selected_index");

  function widget_list_view_get_selected_index (view : Widget)
  return Interfaces.C.int;
  pragma export (c, widget_list_view_get_selected_index,
                 "guiyom_widget_list_view_get_selected_index");

  procedure widget_list_view_items_changed
    (view     : Widget;
     position : Interfaces.C.int;
     removed  : Interfaces.C.int;
     added    : Interfaces.C.int);
  pragma export (c, widget_list_view_items_changed,
                 "guiyom_widget_list_view_items_changed");

private

  function context_create_with_runtime_for_test
    (result          : Context_Access;
     runtime_address : System.Address)
  return C_Status;

  function context_session_address_for_test
    (handle : Context) return System.Address;

  protected Adapter_Lifecycle_Counters is
    procedure reset;
    procedure note_created;
    procedure note_retained;
    procedure note_released;
    procedure note_freed;

    function live_count return Natural;
    function created_count return Natural;
    function retained_count return Natural;
    function released_count return Natural;
    function freed_count return Natural;
  private
    live_adapters  : Natural := 0;
    created_total  : Natural := 0;
    retained_total : Natural := 0;
    released_total : Natural := 0;
    freed_total    : Natural := 0;
  end Adapter_Lifecycle_Counters;

end Guiyom.C;
