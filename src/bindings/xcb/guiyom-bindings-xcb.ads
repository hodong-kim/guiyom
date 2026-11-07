-- ============================================================================
-- guiyom-bindings-xcb.ads
-- Copyright (c) 2025, 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Interfaces.C;
with Interfaces.C.Strings;

package Guiyom.Bindings.XCB is

  subtype Connection is System.Address;
  NULL_CONNECTION : constant Connection := System.NULL_ADDRESS;

  CONFIG_WINDOW_X          : constant Interfaces.C.unsigned_short := 16#0001#;
  CONFIG_WINDOW_Y          : constant Interfaces.C.unsigned_short := 16#0002#;
  CONFIG_WINDOW_WIDTH      : constant Interfaces.C.unsigned_short := 16#0004#;
  CONFIG_WINDOW_HEIGHT     : constant Interfaces.C.unsigned_short := 16#0008#;
  CONFIG_WINDOW_STACK_MODE : constant Interfaces.C.unsigned_short := 16#0040#;
  STACK_MODE_ABOVE         : constant Interfaces.C.unsigned       := 0;

  WM_SIZE_HINT_P_MIN_SIZE : constant Interfaces.Unsigned_32 := 16#0010#;
  WM_SIZE_HINT_P_MAX_SIZE : constant Interfaces.Unsigned_32 := 16#0020#;

  -----------------------------------------------------------------------------
  -- XCB Core Protocol Constants
  -----------------------------------------------------------------------------
  XCB_KEY_PRESS             : constant :=  2;
  XCB_KEY_RELEASE           : constant :=  3;
  XCB_BUTTON_PRESS          : constant :=  4;
  XCB_BUTTON_RELEASE        : constant :=  5;
  XCB_MOTION_NOTIFY         : constant :=  6;
  XCB_ENTER_NOTIFY          : constant :=  7;
  XCB_LEAVE_NOTIFY          : constant :=  8;
  XCB_FOCUS_IN              : constant :=  9;
  XCB_FOCUS_OUT             : constant := 10;
  XCB_EXPOSE                : constant := 12;
  XCB_DESTROY_NOTIFY        : constant := 17;
  XCB_MAP_NOTIFY            : constant := 19;
  XCB_CONFIGURE_NOTIFY      : constant := 22;
  XCB_PROPERTY_NOTIFY       : constant := 28;
  XCB_SELECTION_CLEAR       : constant := 29;
  XCB_SELECTION_REQUEST     : constant := 30;
  XCB_SELECTION_NOTIFY      : constant := 31;
  XCB_CLIENT_MESSAGE        : constant := 33;

  XCB_ATOM_NONE             : constant :=  0;
  XCB_ATOM_ATOM             : constant :=  4;
  XCB_ATOM_CARDINAL         : constant :=  6;
  XCB_ATOM_STRING           : constant := 31;
  XCB_ATOM_WINDOW           : constant := 33;
  XCB_ATOM_WM_HINTS         : constant := 35;
  XCB_ATOM_WM_NORMAL_HINTS  : constant := 40;
  XCB_ATOM_WM_SIZE_HINTS    : constant := 41;
  XCB_ATOM_WM_NAME          : constant := 39;
  XCB_ATOM_WM_TRANSIENT_FOR : constant := 68;

  XCB_TIME_CURRENT_TIME     : constant := 0;
  XCB_PROP_MODE_REPLACE     : constant := 0;
  XCB_WINDOW_CLASS_INPUT_ONLY : constant := 2;

  XCB_XFIXES_SELECTION_EVENT_MASK_SET_SELECTION_OWNER       : constant := 1;
  XCB_XFIXES_SELECTION_EVENT_MASK_SELECTION_WINDOW_DESTROY  : constant := 2;
  XCB_XFIXES_SELECTION_EVENT_MASK_SELECTION_CLIENT_CLOSE    : constant := 4;

  XCB_CW_BACK_PIXMAP        : constant := 16#0001#;
  XCB_CW_BACK_PIXEL         : constant := 16#0002#;
  XCB_CW_EVENT_MASK         : constant := 16#0800#;

  -----------------------------------------------------------------------------
  -- XCB Event Masks
  -----------------------------------------------------------------------------
  XCB_EVENT_MASK_KEY_PRESS             : constant := 16#0000_0001#;
  XCB_EVENT_MASK_KEY_RELEASE           : constant := 16#0000_0002#;
  XCB_EVENT_MASK_BUTTON_PRESS          : constant := 16#0000_0004#;
  XCB_EVENT_MASK_BUTTON_RELEASE        : constant := 16#0000_0008#;
  XCB_EVENT_MASK_POINTER_MOTION        : constant := 16#0000_0040#;
  XCB_EVENT_MASK_EXPOSURE              : constant := 16#0000_8000#;
  XCB_EVENT_MASK_STRUCTURE_NOTIFY      : constant := 16#0002_0000#;
  XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY   : constant := 16#0008_0000#;
  XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT : constant := 16#0010_0000#;
  XCB_EVENT_MASK_FOCUS_CHANGE          : constant := 16#0020_0000#;
  XCB_EVENT_MASK_PROPERTY_CHANGE       : constant := 16#0040_0000#;

  -----------------------------------------------------------------------------
  -- libxcb Thin Bindings
  -----------------------------------------------------------------------------
  type Pad_Array_7 is array (0 .. 6) of Interfaces.C.unsigned;
  type generic_event_t is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    pad           : Pad_Array_7;
    full_sequence : Interfaces.C.unsigned;
  end record;
  pragma convention (c, generic_event_t);

  type Error_Pad_Array is array (0 .. 4) of Interfaces.C.unsigned;

  type generic_error_t is record
    response_type : Interfaces.C.unsigned_char;
    error_code    : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    resource_id   : Interfaces.C.unsigned;
    minor_code    : Interfaces.C.unsigned_short;
    major_code    : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    pad           : Error_Pad_Array;
    full_sequence : Interfaces.C.unsigned;
  end record;
  pragma convention (c, generic_error_t);

  type generic_error_access is access all generic_error_t;

  type intern_atom_cookie_t is record
    sequence : Interfaces.C.unsigned;
  end record
  with convention => c_pass_by_copy;

  type intern_atom_reply_t is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    length        : Interfaces.C.unsigned;
    atom          : Interfaces.C.unsigned;
  end record;
  pragma convention (c, intern_atom_reply_t);

  type intern_atom_reply_access is access all intern_atom_reply_t;

  type get_selection_owner_cookie_t is record
    sequence : Interfaces.C.unsigned;
  end record
  with convention => c_pass_by_copy;

  type get_selection_owner_reply_t is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    length        : Interfaces.C.unsigned;
    owner         : Interfaces.C.unsigned;
  end record;
  pragma convention (c, get_selection_owner_reply_t);

  type get_selection_owner_reply_access is
    access all get_selection_owner_reply_t;

  type get_window_attributes_cookie_t is record
    sequence : Interfaces.C.unsigned;
  end record
  with convention => c_pass_by_copy;

  type get_geometry_cookie_t is record
    sequence : Interfaces.C.unsigned;
  end record
  with convention => c_pass_by_copy;

  type Get_Geometry_Pad is array (0 .. 1) of Interfaces.C.unsigned_char
    with convention => c;

  type get_geometry_reply_t is record
    response_type : Interfaces.C.unsigned_char;
    depth         : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    length        : Interfaces.C.unsigned;
    root          : Interfaces.C.unsigned;
    x             : Interfaces.C.short;
    y             : Interfaces.C.short;
    width         : Interfaces.C.unsigned_short;
    height        : Interfaces.C.unsigned_short;
    border_width  : Interfaces.C.unsigned_short;
    pad0          : Get_Geometry_Pad;
  end record
    with convention => c;
  type get_geometry_reply_access is access all get_geometry_reply_t;

  type Get_Window_Attributes_Pad is array (0 .. 1)
    of Interfaces.C.unsigned_char;
  pragma convention (c, Get_Window_Attributes_Pad);

  type get_window_attributes_reply_t is record
    response_type         : Interfaces.C.unsigned_char;
    backing_store         : Interfaces.C.unsigned_char;
    sequence              : Interfaces.C.unsigned_short;
    length                : Interfaces.C.unsigned;
    visual                : Interfaces.C.unsigned;
    class_type            : Interfaces.C.unsigned_short;
    bit_gravity           : Interfaces.C.unsigned_char;
    win_gravity           : Interfaces.C.unsigned_char;
    backing_planes        : Interfaces.C.unsigned;
    backing_pixel         : Interfaces.C.unsigned;
    save_under            : Interfaces.C.unsigned_char;
    map_is_installed      : Interfaces.C.unsigned_char;
    map_state             : Interfaces.C.unsigned_char;
    override_redirect     : Interfaces.C.unsigned_char;
    colormap              : Interfaces.C.unsigned;
    all_event_masks       : Interfaces.C.unsigned;
    your_event_mask       : Interfaces.C.unsigned;
    do_not_propagate_mask : Interfaces.C.unsigned_short;
    pad0                  : Get_Window_Attributes_Pad;
  end record;
  pragma convention (c, get_window_attributes_reply_t);

  type get_window_attributes_reply_access is
    access all get_window_attributes_reply_t;

  type get_property_cookie_t is record
    sequence : Interfaces.C.unsigned;
  end record
  with convention => c_pass_by_copy;

  type Get_Property_Reply_Pad is array (0 .. 11)
    of Interfaces.C.unsigned_char;
  pragma convention (c, Get_Property_Reply_Pad);

  type get_property_reply_t is record
    response_type : Interfaces.C.unsigned_char;
    format        : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    length        : Interfaces.C.unsigned;
    property_type : Interfaces.C.unsigned;
    bytes_after   : Interfaces.C.unsigned;
    value_len     : Interfaces.C.unsigned;
    pad0          : Get_Property_Reply_Pad;
  end record;
  pragma convention (c, get_property_reply_t);

  type void_cookie_t is record
    sequence : Interfaces.C.unsigned;
  end record
  with convention => c_pass_by_copy;

  type Data32_Array is array (0 .. 4) of Interfaces.C.unsigned;
  pragma convention (c, Data32_Array);

  type Expose_Event_Pad is array (0 .. 1)
    of Interfaces.C.unsigned_char;
  pragma convention (c, Expose_Event_Pad);

  type expose_event_t is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    window        : Interfaces.C.unsigned;
    x             : Interfaces.C.unsigned_short;
    y             : Interfaces.C.unsigned_short;
    width         : Interfaces.C.unsigned_short;
    height        : Interfaces.C.unsigned_short;
    count         : Interfaces.C.unsigned_short;
    pad1          : Expose_Event_Pad;
  end record;
  pragma convention (c, expose_event_t);

  type Client_Message_Event_T is record
    response_type : Interfaces.C.unsigned_char;
    format        : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    window        : Interfaces.C.unsigned;
    message_type  : Interfaces.C.unsigned;
    data32        : Data32_Array;
  end record;
  pragma convention (c, Client_Message_Event_T);

  type Button_Press_Event_T is record
    response_type    : Interfaces.C.unsigned_char;
    detail           : Interfaces.C.unsigned_char;
    sequence         : Interfaces.C.unsigned_short;
    time             : Interfaces.C.unsigned;
    root             : Interfaces.C.unsigned;
    event            : Interfaces.C.unsigned;
    child            : Interfaces.C.unsigned;
    root_x           : Interfaces.C.short;
    root_y           : Interfaces.C.short;
    event_x          : Interfaces.C.short;
    event_y          : Interfaces.C.short;
    state            : Interfaces.C.unsigned_short;
    same_screen      : Interfaces.C.unsigned_char;
    pad0             : Interfaces.C.unsigned_char;
  end record;
  pragma convention (c, Button_Press_Event_T);

  type Key_Press_Event_T is record
    response_type    : Interfaces.C.unsigned_char;
    detail           : Interfaces.C.unsigned_char;
    sequence         : Interfaces.C.unsigned_short;
    time             : Interfaces.C.unsigned;
    root             : Interfaces.C.unsigned;
    event            : Interfaces.C.unsigned;
    child            : Interfaces.C.unsigned;
    root_x           : Interfaces.C.short;
    root_y           : Interfaces.C.short;
    event_x          : Interfaces.C.short;
    event_y          : Interfaces.C.short;
    state            : Interfaces.C.unsigned_short;
    same_screen      : Interfaces.C.unsigned_char;
    pad0             : Interfaces.C.unsigned_char;
  end record;
  pragma convention (c, Key_Press_Event_T);

  type motion_notify_event_t is record
    response_type    : Interfaces.C.unsigned_char;
    detail           : Interfaces.C.unsigned_char;
    sequence         : Interfaces.C.unsigned_short;
    time             : Interfaces.C.unsigned;
    root             : Interfaces.C.unsigned;
    event            : Interfaces.C.unsigned;
    child            : Interfaces.C.unsigned;
    root_x           : Interfaces.C.short;
    root_y           : Interfaces.C.short;
    event_x          : Interfaces.C.short;
    event_y          : Interfaces.C.short;
    state            : Interfaces.C.unsigned_short;
    same_screen      : Interfaces.C.unsigned_char;
    pad0             : Interfaces.C.unsigned_char;
  end record;
  pragma convention (c, motion_notify_event_t);

  type crossing_event_t is record
    response_type      : Interfaces.C.unsigned_char;
    detail             : Interfaces.C.unsigned_char;
    sequence           : Interfaces.C.unsigned_short;
    time               : Interfaces.C.unsigned;
    root               : Interfaces.C.unsigned;
    event              : Interfaces.C.unsigned;
    child              : Interfaces.C.unsigned;
    root_x             : Interfaces.C.short;
    root_y             : Interfaces.C.short;
    event_x            : Interfaces.C.short;
    event_y            : Interfaces.C.short;
    state              : Interfaces.C.unsigned_short;
    mode               : Interfaces.C.unsigned_char;
    same_screen_focus  : Interfaces.C.unsigned_char;
  end record;
  pragma convention (c, crossing_event_t);

  subtype enter_notify_event_t is crossing_event_t;
  subtype leave_notify_event_t is crossing_event_t;

  type Focus_Event_Pad is array (0 .. 2)
    of Interfaces.C.unsigned_char;
  pragma convention (c, Focus_Event_Pad);

  type focus_in_event_t is record
    response_type : Interfaces.C.unsigned_char;
    detail        : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    event         : Interfaces.C.unsigned;
    mode          : Interfaces.C.unsigned_char;
    pad0          : Focus_Event_Pad;
  end record;
  pragma convention (c, focus_in_event_t);

  subtype focus_out_event_t is focus_in_event_t;

  type destroy_notify_event_t is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    event         : Interfaces.C.unsigned;
    window        : Interfaces.C.unsigned;
  end record;
  pragma convention (c, destroy_notify_event_t);

  type Property_Notify_Pad is array (0 .. 2)
    of Interfaces.C.unsigned_char;
  pragma convention (c, Property_Notify_Pad);

  type property_notify_event_t is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    window        : Interfaces.C.unsigned;
    atom          : Interfaces.C.unsigned;
    time          : Interfaces.C.unsigned;
    state         : Interfaces.C.unsigned_char;
    pad1          : Property_Notify_Pad;
  end record;
  pragma convention (c, property_notify_event_t);

  type Selection_Clear_Event_T is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    time          : Interfaces.C.unsigned;
    owner         : Interfaces.C.unsigned;
    selection     : Interfaces.C.unsigned;
  end record;
  pragma convention (c, Selection_Clear_Event_T);

  type Selection_Request_Event_T is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    time          : Interfaces.C.unsigned;
    owner         : Interfaces.C.unsigned;
    requestor     : Interfaces.C.unsigned;
    selection     : Interfaces.C.unsigned;
    target        : Interfaces.C.unsigned;
    property      : Interfaces.C.unsigned;
  end record;
  pragma convention (c, Selection_Request_Event_T);

  type Selection_Notify_Event_T is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    time          : Interfaces.C.unsigned;
    requestor     : Interfaces.C.unsigned;
    selection     : Interfaces.C.unsigned;
    target        : Interfaces.C.unsigned;
    property      : Interfaces.C.unsigned;
  end record;
  pragma convention (c, Selection_Notify_Event_T);

  type XFixes_Selection_Notify_Pad is array (0 .. 7)
    of Interfaces.C.unsigned_char;
  pragma convention (c, XFixes_Selection_Notify_Pad);

  type XFixes_Selection_Notify_Event_T is record
    response_type       : Interfaces.C.unsigned_char;
    subtype_kind        : Interfaces.C.unsigned_char;
    sequence            : Interfaces.C.unsigned_short;
    window              : Interfaces.C.unsigned;
    owner               : Interfaces.C.unsigned;
    selection           : Interfaces.C.unsigned;
    timestamp           : Interfaces.C.unsigned;
    selection_timestamp : Interfaces.C.unsigned;
    pad0                : XFixes_Selection_Notify_Pad;
  end record;
  pragma convention (c, XFixes_Selection_Notify_Event_T);

  type Map_Notify_Event_T is record
    response_type     : Interfaces.C.unsigned_char;
    pad0              : Interfaces.C.unsigned_char;
    sequence          : Interfaces.C.unsigned_short;
    event             : Interfaces.C.unsigned;
    window            : Interfaces.C.unsigned;
    override_redirect : Interfaces.C.unsigned_char;
    pad1              : Interfaces.C.unsigned_char;
    pad2              : Interfaces.C.unsigned_short;
  end record;
  pragma convention (c, Map_Notify_Event_T);

  type configure_notify_event_t is record
    response_type     : Interfaces.C.unsigned_char;
    pad0              : Interfaces.C.unsigned_char;
    sequence          : Interfaces.C.unsigned_short;
    event             : Interfaces.C.unsigned;
    window            : Interfaces.C.unsigned;
    above_sibling     : Interfaces.C.unsigned;
    x                 : Interfaces.C.short;
    y                 : Interfaces.C.short;
    width             : Interfaces.C.unsigned_short;
    height            : Interfaces.C.unsigned_short;
    border_width      : Interfaces.C.unsigned_short;
    override_redirect : Interfaces.C.unsigned_char;
    pad1              : Interfaces.C.unsigned_char;
  end record;
  pragma convention (c, configure_notify_event_t);

  type Setup_T is null record;
  type Setup_Access is access all Setup_T;

  type screen_t is record
    root                  : Interfaces.C.unsigned;
    default_colormap      : Interfaces.C.unsigned;
    white_pixel           : Interfaces.C.unsigned;
    black_pixel           : Interfaces.C.unsigned;
    current_input_masks   : Interfaces.C.unsigned;
    width_in_pixels       : Interfaces.C.unsigned_short;
    height_in_pixels      : Interfaces.C.unsigned_short;
    width_in_millimeters  : Interfaces.C.unsigned_short;
    height_in_millimeters : Interfaces.C.unsigned_short;
    min_installed_maps    : Interfaces.C.unsigned_short;
    max_installed_maps    : Interfaces.C.unsigned_short;
    root_visual           : Interfaces.C.unsigned;
    backing_stores        : Interfaces.C.unsigned_char;
    save_unders           : Interfaces.C.unsigned_char;
    root_depth            : Interfaces.C.unsigned_char;
    allowed_depths_len    : Interfaces.C.unsigned_char;
  end record;
  pragma convention (c, screen_t);

  type Screen_Access is access all screen_t;

  type screen_iterator_t is record
    data      : Screen_Access;
    remaining : Interfaces.C.int;
    index     : Interfaces.C.int;
  end record with convention => c;

  type xcb_extension_t is record
    name      : Interfaces.C.Strings.chars_ptr;
    global_id : Interfaces.C.int;
  end record with convention => c;

  type query_extension_reply_t is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    length        : Interfaces.C.unsigned;
    present       : Interfaces.C.unsigned_char;
    major_opcode  : Interfaces.C.unsigned_char;
    first_event   : Interfaces.C.unsigned_char;
    first_error   : Interfaces.C.unsigned_char;
  end record with convention => c;

  type query_extension_reply_access is access constant query_extension_reply_t;

  -----------------------------------------------------------------------------
  -- XCB Sync Extension Imports
  -----------------------------------------------------------------------------
  XCB_SYNC_MAJOR_VERSION : constant Interfaces.C.unsigned_char := 3;
  XCB_SYNC_MINOR_VERSION : constant Interfaces.C.unsigned_char := 1;

  type xcb_sync_int64_t is record
    hi : Interfaces.C.int;
    lo : Interfaces.C.unsigned;
  end record with convention => c_pass_by_copy;

  type xcb_sync_initialize_cookie_t is record
    sequence : Interfaces.C.unsigned;
  end record with convention => c_pass_by_copy;

  type Sync_Initialize_Reply_Pad is array (0 .. 21)
    of Interfaces.C.unsigned_char;
  pragma convention (c, Sync_Initialize_Reply_Pad);

  type xcb_sync_initialize_reply_t is record
    response_type : Interfaces.C.unsigned_char;
    pad0          : Interfaces.C.unsigned_char;
    sequence      : Interfaces.C.unsigned_short;
    length        : Interfaces.C.unsigned;
    major_version : Interfaces.C.unsigned_char;
    minor_version : Interfaces.C.unsigned_char;
    pad1          : Sync_Initialize_Reply_Pad;
  end record with convention => c;

  type xcb_sync_initialize_reply_access is
    access all xcb_sync_initialize_reply_t;

  xcb_sync_id : aliased xcb_extension_t
  with import, convention => c, external_name => "xcb_sync_id";

  function xcb_sync_initialize
    (cconn : Connection;
     major : Interfaces.C.unsigned_char;
     minor : Interfaces.C.unsigned_char)
  return xcb_sync_initialize_cookie_t
  with import, convention => c, external_name => "xcb_sync_initialize";

  function xcb_sync_initialize_reply
    (cconn     : Connection;
     cookie    : xcb_sync_initialize_cookie_t;
     error_out : System.Address)
  return xcb_sync_initialize_reply_access
  with import, convention => c,
       external_name => "xcb_sync_initialize_reply";

  function xcb_sync_create_counter
    (conn          : Connection;
     id            : Interfaces.C.unsigned;
     initial_value : xcb_sync_int64_t)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_sync_create_counter";

  function xcb_sync_create_counter_checked
    (conn          : Connection;
     id            : Interfaces.C.unsigned;
     initial_value : xcb_sync_int64_t)
  return void_cookie_t
  with import, convention => c,
       external_name => "xcb_sync_create_counter_checked";

  function xcb_sync_destroy_counter
    (conn    : Connection;
     counter : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_sync_destroy_counter";

  function xcb_sync_set_counter
    (conn    : Connection;
     counter : Interfaces.C.unsigned;
     value   : xcb_sync_int64_t)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_sync_set_counter";

  -----------------------------------------------------------------------------
  -- Imported C Functions
  -----------------------------------------------------------------------------
  function xcb_connect
    (displayname : Interfaces.C.Strings.chars_ptr;
     screenp     : access Interfaces.C.int)
  return Connection;
  pragma import (c, xcb_connect, "xcb_connect");

  procedure xcb_disconnect (conn : Connection);
  pragma import (c, xcb_disconnect, "xcb_disconnect");

  function xcb_connection_has_error (conn : Connection) return Interfaces.C.int;
  pragma import (c, xcb_connection_has_error, "xcb_connection_has_error");

  function xcb_get_file_descriptor (conn : Connection) return Interfaces.C.int;
  pragma import (c, xcb_get_file_descriptor, "xcb_get_file_descriptor");

  function xcb_get_maximum_request_length (conn : Connection)
  return Interfaces.C.unsigned
  with import, convention => c,
       external_name => "xcb_get_maximum_request_length";

  function xcb_get_extension_data
    (conn      : Connection;
     extension : access xcb_extension_t)
  return query_extension_reply_access
  with import, convention => c, external_name => "xcb_get_extension_data";

  function xcb_generate_id (conn : Connection) return Interfaces.C.unsigned;
  pragma import (c, xcb_generate_id, "xcb_generate_id");

  -- Core asynchronous input ownership. Replies are owned libxcb allocations.
  type Grab_Cookie_T is record
    sequence : Interfaces.C.unsigned;
  end record with Convention => C_Pass_By_Copy;
  type Grab_Reply_Padding is array (0 .. 23) of Interfaces.C.unsigned_char
    with Convention => C;
  type Grab_Reply_T is record
    response_type : Interfaces.C.unsigned_char;
    status : Interfaces.C.unsigned_char;
    sequence : Interfaces.C.unsigned_short;
    length : Interfaces.C.unsigned;
    padding : Grab_Reply_Padding;
  end record with Convention => C;
  XCB_GRAB_STATUS_SUCCESS : constant := 0;
  XCB_GRAB_MODE_ASYNC : constant := 1;
  XCB_NOTIFY_MODE_GRAB : constant := 1;
  XCB_NOTIFY_MODE_UNGRAB : constant := 2;

  function xcb_grab_pointer
    (conn : Connection; owner_events : Interfaces.C.unsigned_char;
     grab_window : Interfaces.C.unsigned; event_mask : Interfaces.C.unsigned_short;
     pointer_mode, keyboard_mode : Interfaces.C.unsigned_char;
     confine_to, cursor, time : Interfaces.C.unsigned) return Grab_Cookie_T
    with Import, Convention => C, External_Name => "xcb_grab_pointer";
  function xcb_grab_pointer_reply
    (conn : Connection; cookie : Grab_Cookie_T;
     error : access System.Address) return System.Address
    with Import, Convention => C, External_Name => "xcb_grab_pointer_reply";
  function xcb_grab_keyboard
    (conn : Connection; owner_events : Interfaces.C.unsigned_char;
     grab_window, time : Interfaces.C.unsigned;
     pointer_mode, keyboard_mode : Interfaces.C.unsigned_char) return Grab_Cookie_T
    with Import, Convention => C, External_Name => "xcb_grab_keyboard";
  function xcb_grab_keyboard_reply
    (conn : Connection; cookie : Grab_Cookie_T;
     error : access System.Address) return System.Address
    with Import, Convention => C, External_Name => "xcb_grab_keyboard_reply";
  function xcb_ungrab_pointer_checked
    (conn : Connection; time : Interfaces.C.unsigned) return Void_Cookie_T
    with Import, Convention => C, External_Name => "xcb_ungrab_pointer_checked";
  function xcb_ungrab_keyboard_checked
    (conn : Connection; time : Interfaces.C.unsigned) return Void_Cookie_T
    with Import, Convention => C, External_Name => "xcb_ungrab_keyboard_checked";

  function xcb_grab_server (conn : Connection) return void_cookie_t
  with import, convention => c, external_name => "xcb_grab_server";

  function xcb_ungrab_server (conn : Connection) return void_cookie_t
  with import, convention => c, external_name => "xcb_ungrab_server";

  function xcb_set_selection_owner_checked
    (conn      : Connection;
     owner     : Interfaces.C.unsigned;
     selection : Interfaces.C.unsigned;
     time      : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c,
       external_name => "xcb_set_selection_owner_checked";

  function xcb_get_selection_owner
    (conn      : Connection;
     selection : Interfaces.C.unsigned)
  return get_selection_owner_cookie_t
  with import, convention => c,
       external_name => "xcb_get_selection_owner";

  function xcb_get_selection_owner_reply
    (conn      : Connection;
     cookie    : get_selection_owner_cookie_t;
     error_out : System.Address)
  return get_selection_owner_reply_access
  with import, convention => c,
       external_name => "xcb_get_selection_owner_reply";

  function xcb_convert_selection
    (conn      : Connection;
     requestor : Interfaces.C.unsigned;
     selection : Interfaces.C.unsigned;
     target    : Interfaces.C.unsigned;
     property  : Interfaces.C.unsigned;
     time      : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_convert_selection";

  function xcb_delete_property_checked
    (conn     : Connection;
     window   : Interfaces.C.unsigned;
     property : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_delete_property_checked";

  function xcb_delete_property
    (conn     : Connection;
     window   : Interfaces.C.unsigned;
     property : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_delete_property";

  function xcb_change_window_attributes_checked
    (conn       : Connection;
     window     : Interfaces.C.unsigned;
     value_mask : Interfaces.C.unsigned;
     value_list : System.Address)
  return void_cookie_t
  with import, convention => c,
       external_name => "xcb_change_window_attributes_checked";

  function xcb_change_property
    (conn      : Connection;
     mode      : Interfaces.C.unsigned_char;
     window    : Interfaces.C.unsigned;
     property  : Interfaces.C.unsigned;
     data_type : Interfaces.C.unsigned;
     format    : Interfaces.C.unsigned_char;
     data_len  : Interfaces.C.unsigned;
     data      : System.Address)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_change_property";

  function xcb_change_property_checked
    (conn      : Connection;
     mode      : Interfaces.C.unsigned_char;
     window    : Interfaces.C.unsigned;
     property  : Interfaces.C.unsigned;
     data_type : Interfaces.C.unsigned;
     format    : Interfaces.C.unsigned_char;
     data_len  : Interfaces.C.unsigned;
     data      : System.Address)
  return void_cookie_t
  with import, convention => c,
       external_name => "xcb_change_property_checked";

  function xcb_get_geometry
    (conn : Connection; drawable : Interfaces.C.unsigned)
  return get_geometry_cookie_t
    with import, convention => c, external_name => "xcb_get_geometry";

  function xcb_get_geometry_reply
    (conn : Connection;
     cookie : get_geometry_cookie_t;
     error_out : System.Address)
  return get_geometry_reply_access
    with import, convention => c, external_name => "xcb_get_geometry_reply";

  function xcb_get_window_attributes
    (conn   : Connection;
     window : Interfaces.C.unsigned)
  return get_window_attributes_cookie_t
  with import, convention => c, external_name => "xcb_get_window_attributes";

  function xcb_get_window_attributes_reply
    (conn      : Connection;
     cookie    : get_window_attributes_cookie_t;
     error_out : System.Address)
  return get_window_attributes_reply_access
  with import, convention => c,
       external_name => "xcb_get_window_attributes_reply";

  function xcb_get_property
    (conn        : Connection;
     delete      : Interfaces.C.unsigned_char;
     window      : Interfaces.C.unsigned;
     property    : Interfaces.C.unsigned;
     data_type   : Interfaces.C.unsigned;
     long_offset : Interfaces.C.unsigned;
     long_length : Interfaces.C.unsigned)
  return get_property_cookie_t
  with import, convention => c, external_name => "xcb_get_property";

  function xcb_get_property_reply
    (conn      : Connection;
     cookie    : get_property_cookie_t;
     error_out : System.Address)
  return System.Address
  with import, convention => c, external_name => "xcb_get_property_reply";

  function xcb_get_property_value (reply : System.Address) return System.Address
  with import, convention => c, external_name => "xcb_get_property_value";

  function xcb_get_property_value_length (reply : System.Address)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "xcb_get_property_value_length";

  function xcb_create_window
    (conn         : Connection;
     depth        : Interfaces.C.unsigned_char;
     wid          : Interfaces.C.unsigned;
     parent       : Interfaces.C.unsigned;
     x            : Interfaces.C.short;
     y            : Interfaces.C.short;
     width        : Interfaces.C.unsigned_short;
     height       : Interfaces.C.unsigned_short;
     border_width : Interfaces.C.unsigned_short;
     class_type   : Interfaces.C.unsigned_short;
     visual       : Interfaces.C.unsigned;
     value_mask   : Interfaces.C.unsigned;
     value_list   : System.Address)
  return void_cookie_t;
  pragma import (c, xcb_create_window, "xcb_create_window");

  function xcb_create_window_checked
    (conn         : Connection;
     depth        : Interfaces.C.unsigned_char;
     wid          : Interfaces.C.unsigned;
     parent       : Interfaces.C.unsigned;
     x            : Interfaces.C.short;
     y            : Interfaces.C.short;
     width        : Interfaces.C.unsigned_short;
     height       : Interfaces.C.unsigned_short;
     border_width : Interfaces.C.unsigned_short;
     class_type   : Interfaces.C.unsigned_short;
     visual       : Interfaces.C.unsigned;
     value_mask   : Interfaces.C.unsigned;
     value_list   : System.Address)
  return void_cookie_t
  with import, convention => c,
       external_name => "xcb_create_window_checked";

  function xcb_map_window
    (conn   : Connection;
     window : Interfaces.C.unsigned)
  return void_cookie_t;
  pragma import (c, xcb_map_window, "xcb_map_window");

  function xcb_map_window_checked
    (conn   : Connection;
     window : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_map_window_checked";

  function xcb_destroy_window
    (conn   : Connection;
     window : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_destroy_window";

  function xcb_destroy_window_checked
    (conn   : Connection;
     window : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_destroy_window_checked";

  function xcb_unmap_window
    (conn   : Connection;
     window : Interfaces.C.unsigned)
  return void_cookie_t;
  pragma import (c, xcb_unmap_window, "xcb_unmap_window");

  function xcb_unmap_window_checked
    (conn   : Connection;
     window : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c,
       external_name => "xcb_unmap_window_checked";

  function xcb_configure_window
    (conn       : Connection;
     window     : Interfaces.C.unsigned;
     value_mask : Interfaces.C.unsigned_short;
     value_list : System.Address)
  return void_cookie_t;
  pragma import (c, xcb_configure_window, "xcb_configure_window");

  function xcb_configure_window_checked
    (conn       : Connection;
     window     : Interfaces.C.unsigned;
     value_mask : Interfaces.C.unsigned_short;
     value_list : System.Address)
  return void_cookie_t
  with import, convention => c,
       external_name => "xcb_configure_window_checked";

  function xcb_request_check
    (conn   : Connection;
     cookie : void_cookie_t)
  return generic_error_access
  with import, convention => c, external_name => "xcb_request_check";

  function xcb_free_gc
    (conn : Connection;
     gc   : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_free_gc";

  function xcb_free_gc_checked
    (conn : Connection;
     gc   : Interfaces.C.unsigned)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_free_gc_checked";

  function xcb_flush (conn : Connection) return Interfaces.C.int;
  pragma import (c, xcb_flush, "xcb_flush");

  function xcb_poll_for_event (conn : Connection) return System.Address;
  pragma import (c, xcb_poll_for_event, "xcb_poll_for_event");

  -- Already-read events only; paired with a checked request's read-through
  -- reply boundary. Unlike poll_for_event this never reads new socket data.
  function xcb_poll_for_queued_event (conn : Connection) return System.Address;
  pragma import (c, xcb_poll_for_queued_event, "xcb_poll_for_queued_event");

  procedure free (ptr : System.Address);
  pragma import (c, free, "free");

  function xcb_get_setup (conn : Connection) return Setup_Access;
  pragma import (c, xcb_get_setup, "xcb_get_setup");

  function xcb_setup_roots_iterator (setup : Setup_Access)
  return screen_iterator_t;
  pragma import (c, xcb_setup_roots_iterator, "xcb_setup_roots_iterator");

  procedure xcb_screen_next (iter : in out screen_iterator_t);
  pragma import (c, xcb_screen_next, "xcb_screen_next");

  function xcb_put_image
    (conn     : Connection;
     format   : Interfaces.C.unsigned_char;
     drawable : Interfaces.C.unsigned;
     gc       : Interfaces.C.unsigned;
     width    : Interfaces.C.unsigned_short;
     height   : Interfaces.C.unsigned_short;
     dst_x    : Interfaces.C.short;
     dst_y    : Interfaces.C.short;
     left_pad : Interfaces.C.unsigned_char;
     depth    : Interfaces.C.unsigned_char;
     data_len : Interfaces.C.unsigned;
     data     : System.Address)
  return void_cookie_t;
  pragma import (c, xcb_put_image, "xcb_put_image");

  function xcb_send_event
    (conn        : Connection;
     propagate   : Interfaces.C.unsigned_char;
     destination : Interfaces.C.unsigned;
     event_mask  : Interfaces.C.unsigned;
     event       : System.Address)
  return void_cookie_t;
  pragma import (c, xcb_send_event, "xcb_send_event");

  function xcb_send_event_checked
    (conn        : Connection;
     propagate   : Interfaces.C.unsigned_char;
     destination : Interfaces.C.unsigned;
     event_mask  : Interfaces.C.unsigned;
     event       : System.Address)
  return void_cookie_t
  with import, convention => c, external_name => "xcb_send_event_checked";

  function xcb_create_gc
    (conn       : Connection;
     cid        : Interfaces.C.unsigned;
     drawable   : Interfaces.C.unsigned;
     value_mask : Interfaces.C.unsigned;
     value_list : System.Address)
  return void_cookie_t;
  pragma import (c, xcb_create_gc, "xcb_create_gc");

  function xcb_intern_atom
    (conn           : Connection;
     only_if_exists : Interfaces.C.unsigned_char;
     name_len       : Interfaces.C.unsigned_short;
     name           : System.Address)
  return intern_atom_cookie_t;
  pragma import (c, xcb_intern_atom, "xcb_intern_atom");

  function xcb_intern_atom_reply
    (conn      : Connection;
     cookie    : intern_atom_cookie_t;
     error_out : System.Address)
  return intern_atom_reply_access;
  pragma import (c, xcb_intern_atom_reply, "xcb_intern_atom_reply");

  -- Internal core-XCB shim for the small XFixes selection-observation request.
  -- It negotiates XFixes and issues SelectSelectionInput without requiring the
  -- optional libxcb-xfixes development library at build time.
  function guiyom_xcb_xfixes_select_selection_input
    (conn        : Connection;
     window      : Interfaces.C.unsigned;
     selection   : Interfaces.C.unsigned;
     event_mask  : Interfaces.C.unsigned;
     first_event : access Interfaces.C.unsigned_char) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_xcb_xfixes_select_selection_input";

end Guiyom.Bindings.XCB;
