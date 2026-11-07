-- ============================================================================
-- guiyom-display-windows.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Channels;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Ada.Exceptions;
with Interfaces.C.Strings;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Unchecked_Conversion;
with Ada.Unchecked_Deallocation;
with System.Storage_Elements;
with Clair.Errno;
with Clair.Log;
with Clair.Unicode.UTF8;
with Guiyom.Events;
with Guiyom.Protocol.Window_Control;
with Guiyom.Display_Commands.Channel;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Provider_Identity.Windows;
with Interfaces;

package body Guiyom.Display.Windows is

  use type Guiyom.Display_Channels.Bundle_Access;
  use type Guiyom.Events.Standard_Modifier_Mask;

  use type Interfaces.C.int;
  use type Interfaces.C.long;
  use type Interfaces.C.short;
  use type Interfaces.C.unsigned;
  use type Interfaces.C.unsigned_long;
  use type Interfaces.C.unsigned_long_long;
  use type Interfaces.C.unsigned_short;
  use type Interfaces.Integer_64;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_16;
  use type Interfaces.Unsigned_64;
  use type Clair.Status.Code;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Text_Input.Presentation_Kind;
  use type Guiyom.Text_Input.Status;
  use type Interfaces.Unsigned_8;

  -----------------------------------------------------------------------------
  --  Win32 API Thin Bindings
  -----------------------------------------------------------------------------
  subtype BOOL is Interfaces.C.int;
  subtype UINT is Interfaces.C.unsigned;
  subtype DWORD is Interfaces.C.unsigned_long;

  WM_DESTROY     : constant UINT := 16#0002#;
  WM_SIZE        : constant UINT := 16#0005#;
  WM_PAINT       : constant UINT := 16#000F#;
  WM_CLOSE       : constant UINT := 16#0010#;
  WM_CHAR        : constant UINT := 16#0102#;
  WM_SYSCHAR     : constant UINT := 16#0106#;
  WM_UNICHAR     : constant UINT := 16#0109#;
  WM_IME_STARTCOMPOSITION : constant UINT := 16#010D#;
  WM_IME_ENDCOMPOSITION   : constant UINT := 16#010E#;
  WM_IME_COMPOSITION      : constant UINT := 16#010F#;
  WM_IME_SETCONTEXT       : constant UINT := 16#0281#;
  WM_IME_CHAR             : constant UINT := 16#0286#;
  UNICODE_NOCHAR : constant Interfaces.Unsigned_32 := 16#FFFF#;

  GCS_COMPSTR   : constant DWORD := 16#0008#;
  GCS_COMPATTR  : constant DWORD := 16#0010#;
  GCS_COMPCLAUSE : constant DWORD := 16#0020#;
  GCS_CURSORPOS : constant DWORD := 16#0080#;
  GCS_DELTASTART : constant DWORD := 16#0100#;
  GCS_RESULTSTR : constant DWORD := 16#0800#;
  GCS_ALL_MASK  : constant Interfaces.Unsigned_64 := 16#1FBF#;
  CS_INSERTCHAR : constant Interfaces.Unsigned_64 := 16#2000#;
  CS_NOMOVECARET : constant Interfaces.Unsigned_64 := 16#4000#;
  ISC_SHOWUICOMPOSITIONWINDOW : constant Interfaces.Unsigned_64 :=
    16#8000_0000#;
  ATTR_TARGET_CONVERTED    : constant Interfaces.Unsigned_8 := 16#01#;
  ATTR_TARGET_NOTCONVERTED : constant Interfaces.Unsigned_8 := 16#03#;
  WM_NCCREATE    : constant UINT := 16#0081#;
  WM_KEYDOWN     : constant UINT := 16#0100#;
  WM_KEYUP       : constant UINT := 16#0101#;
  WM_SYSKEYDOWN  : constant UINT := 16#0104#;
  WM_SYSKEYUP    : constant UINT := 16#0105#;
  WM_MOUSEMOVE   : constant UINT := 16#0200#;
  WM_LBUTTONDOWN : constant UINT := 16#0201#;
  WM_LBUTTONUP   : constant UINT := 16#0202#;
  WM_MOUSEWHEEL  : constant UINT := 16#020A#;
  WM_MOUSEHWHEEL : constant UINT := 16#020E#;
  WM_SETFOCUS    : constant UINT := 16#0007#;
  WM_KILLFOCUS   : constant UINT := 16#0008#;

  CS_HREDRAW : constant UINT := 16#0002#;
  CS_VREDRAW : constant UINT := 16#0001#;
  WM_QUIT : constant UINT := 16#0012#;

  WS_OVERLAPPEDWINDOW : constant DWORD := 16#00CF0000#;
  CW_USEDEFAULT : constant Interfaces.C.int := Interfaces.C.int'first;
  SW_SHOW   : constant Interfaces.C.int := 5;
  SW_SHOWNA : constant Interfaces.C.int := 8;
  SW_HIDE   : constant Interfaces.C.int := 0;
  SWP_NOSIZE     : constant UINT := 16#0001#;
  SWP_NOMOVE     : constant UINT := 16#0002#;
  SWP_NOZORDER   : constant UINT := 16#0004#;
  SWP_NOACTIVATE : constant UINT := 16#0010#;
  SWP_FRAMECHANGED : constant UINT := 16#0020#;
  GWL_STYLE : constant Interfaces.C.int := -16;
  WS_THICKFRAME : constant DWORD := 16#0004_0000#;
  WS_MAXIMIZEBOX : constant DWORD := 16#0001_0000#;
  PM_NOREMOVE    : constant UINT := 16#0000#;
  PM_REMOVE      : constant UINT := 16#0001#;

  INFINITE            : constant DWORD := 16#FFFF_FFFF#;
  QS_ALLINPUT         : constant DWORD := 16#1CFF#;
  MWMO_INPUTAVAILABLE : constant DWORD := 16#0004#;

  WAIT_OBJECT_0 : constant DWORD := 0;
  WAIT_FAILED   : constant DWORD := 16#FFFF_FFFF#;

  GWLP_USERDATA : constant Interfaces.C.int := -21;
  IDC_ARROW      : constant Interfaces.C.unsigned_short := 32512;
  WHEEL_DELTA    : constant Integer := 120;

  GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT : constant DWORD := 16#0002#;
  GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS       : constant DWORD := 16#0004#;

  ERROR_ACCESS_DENIED     : constant DWORD := 5;
  ERROR_INVALID_HANDLE    : constant DWORD := 6;
  ERROR_NOT_ENOUGH_MEMORY : constant DWORD := 8;
  ERROR_OUTOFMEMORY       : constant DWORD := 14;
  ERROR_INVALID_PARAMETER : constant DWORD := 87;

  CP_UTF8              : constant UINT := 65001;
  MB_ERR_INVALID_CHARS : constant DWORD := 16#0000_0008#;
  WC_ERR_INVALID_CHARS : constant DWORD := 16#0000_0080#;
  MAX_IME_UTF16_BYTES : constant Interfaces.Unsigned_64 := 2_097_152;

  type Create_Struct is record
    lp_create_params : System.Address;
    h_instance       : System.Address;
    h_menu           : System.Address;
    hwnd_parent      : System.Address;
    cy : Interfaces.C.int;
    cx : Interfaces.C.int;
    y  : Interfaces.C.int;
    x  : Interfaces.C.int;
    style            : Interfaces.C.long;
    lpsz_name        : System.Address;
    lpsz_class       : System.Address;
    dw_ex_style      : Interfaces.C.long;
  end record;
  pragma convention (c, Create_Struct);
  type Create_Struct_Access is access all Create_Struct;

  type Wnd_Class is record
    style           : UINT;
    lpfn_wnd_proc   : System.Address;
    cb_cls_extra    : Interfaces.C.int;
    cb_wnd_extra    : Interfaces.C.int;
    h_instance      : System.Address;
    h_icon          : System.Address;
    h_cursor        : System.Address;
    hbr_background  : System.Address;
    lpsz_menu_name  : System.Address;
    lpsz_class_name : System.Address;
  end record;
  pragma convention (c, Wnd_Class);

  type Msg is record
    window_handle : HWND;
    message : UINT;
    wparam  : Interfaces.C.unsigned_long_long;
    lparam  : Interfaces.C.long_long;
    time    : DWORD;
    pt_x    : Interfaces.C.long;
    pt_y    : Interfaces.C.long;
    l_private : DWORD;
  end record;
  pragma convention (c, Msg);

  type Win_Point is record
    x : Interfaces.C.long;
    y : Interfaces.C.long;
  end record;
  pragma convention (c, Win_Point);

  type Win_Rect is record
    left   : Interfaces.C.long;
    top    : Interfaces.C.long;
    right  : Interfaces.C.long;
    bottom : Interfaces.C.long;
  end record;
  pragma convention (c, Win_Rect);

  type Bitmap_Info_Header is record
    bi_size           : DWORD;
    bi_width          : Interfaces.C.long;
    bi_height         : Interfaces.C.long;
    bi_planes         : Interfaces.C.unsigned_short;
    bi_bit_count      : Interfaces.C.unsigned_short;
    bi_compression    : DWORD;
    bi_size_image     : DWORD;
    bi_x_pels_meter   : Interfaces.C.long;
    bi_y_pels_meter   : Interfaces.C.long;
    bi_clr_used       : DWORD;
    bi_clr_important  : DWORD;
  end record;
  pragma convention (c, Bitmap_Info_Header);

  type Bitmap_Info is record
    bmi_header : Bitmap_Info_Header;
  end record;
  pragma convention (c, Bitmap_Info);

  subtype UTF16_Code_Unit is Interfaces.Unsigned_16;
  type UTF16_Buffer is array (Natural range <>) of aliased UTF16_Code_Unit
  with convention => c;
  type UTF16_Buffer_Access is access all UTF16_Buffer;
  type Byte_Buffer is array (Natural range <>) of aliased Interfaces.Unsigned_8
  with convention => c;
  type Byte_Buffer_Access is access all Byte_Buffer;
  type UTF8_Buffer_Access is access all String;

  procedure free_utf16_buffer is new Ada.Unchecked_Deallocation
    (UTF16_Buffer, UTF16_Buffer_Access);
  procedure free_byte_buffer is new Ada.Unchecked_Deallocation
    (Byte_Buffer, Byte_Buffer_Access);
  procedure free_utf8_buffer is new Ada.Unchecked_Deallocation
    (String, UTF8_Buffer_Access);

  function multi_byte_to_wide_char
    (code_page       : UINT;
     flags           : DWORD;
     source          : Interfaces.C.Strings.chars_ptr;
     source_length   : Interfaces.C.int;
     target          : System.Address;
     target_capacity : Interfaces.C.int) return Interfaces.C.int
  with import, convention => stdcall, external_name => "MultiByteToWideChar";

  function wide_char_to_multi_byte
    (code_page       : UINT;
     flags           : DWORD;
     source          : System.Address;
     source_length   : Interfaces.C.int;
     target          : System.Address;
     target_capacity : Interfaces.C.int;
     default_char    : System.Address;
     used_default    : System.Address) return Interfaces.C.int
  with import, convention => stdcall, external_name => "WideCharToMultiByte";

  function imm_get_context (window_handle : HWND) return System.Address
  with import, convention => stdcall, external_name => "ImmGetContext";

  function imm_release_context
    (window_handle : HWND;
     input_context : System.Address)
  return BOOL
  with import,
       convention => stdcall,
       external_name => "ImmReleaseContext";

  function imm_get_composition_string
    (input_context : System.Address;
     index         : DWORD;
     buffer        : System.Address;
     buffer_length : DWORD) return Interfaces.C.long
  with import, convention => stdcall,
       external_name => "ImmGetCompositionStringW";

  function get_module_handle_ex
    (flags          : DWORD;
     module_address : System.Address;
     module         : access System.Address) return BOOL;
  pragma import (stdcall, get_module_handle_ex, "GetModuleHandleExW");

  function register_class (lp_wnd_class : access Wnd_Class)
  return Interfaces.C.unsigned_short;
  pragma import (stdcall, register_class, "RegisterClassW");

  function unregister_class
    (class_name : System.Address;
     instance   : System.Address) return BOOL;
  pragma import (stdcall, unregister_class, "UnregisterClassW");

  procedure set_last_error (error : DWORD);
  pragma import (stdcall, set_last_error, "SetLastError");

  function get_last_error return DWORD;
  pragma import (stdcall, get_last_error, "GetLastError");

  function create_window_ex
    (dw_ex_style    : DWORD;
     lp_class_name  : System.Address;
     lp_window_name : System.Address;
     dw_style       : DWORD;
     x        : Interfaces.C.int;
     y        : Interfaces.C.int;
     n_width  : Interfaces.C.int;
     n_height : Interfaces.C.int;
     hwnd_parent    : HWND;
     h_menu         : System.Address;
     h_instance     : System.Address;
     lp_param       : System.Address) return HWND;
  pragma import (stdcall, create_window_ex, "CreateWindowExW");

  function adjust_window_rect_ex
    (rect       : access Win_Rect;
     style      : DWORD;
     has_menu   : BOOL;
     ex_style   : DWORD) return BOOL
  with import, convention => stdcall, external_name => "AdjustWindowRectEx";

  function show_window
    (window_handle : HWND;
     n_cmd_show    : Interfaces.C.int)
  return BOOL;
  pragma import (stdcall, show_window, "ShowWindow");

  function set_foreground_window (window_handle : HWND) return BOOL;
  pragma import (stdcall, set_foreground_window, "SetForegroundWindow");

  function set_focus (window_handle : HWND) return HWND;
  pragma import (stdcall, set_focus, "SetFocus");

  function get_focus return HWND;
  pragma import (stdcall, get_focus, "GetFocus");

  function set_window_pos
    (window_handle : HWND;
     hwnd_after   : HWND;
     x  : Interfaces.C.int;
     y  : Interfaces.C.int;
     cx : Interfaces.C.int;
     cy : Interfaces.C.int;
     u_flags      : UINT) return BOOL;
  pragma import (stdcall, set_window_pos, "SetWindowPos");

  function destroy_window (window_handle : HWND) return BOOL;
  pragma import (stdcall, destroy_window, "DestroyWindow");

  function def_window_proc
    (window_handle : HWND;
     msg    : UINT;
     wparam : Interfaces.C.unsigned_long_long;
     lparam : Interfaces.C.long_long) return Interfaces.C.long_long;
  pragma import (stdcall, def_window_proc, "DefWindowProcW");

  function peek_message
    (lp_msg       : access Msg;
     window_handle : HWND;
     w_min : UINT;
     w_max : UINT;
     w_remove     : UINT) return BOOL;
  pragma import (stdcall, peek_message, "PeekMessageW");

  function msg_wait_for_multiple_objects_ex
    (count        : DWORD;
     handles      : System.Address;
     milliseconds : DWORD;
     wake_mask    : DWORD;
     flags        : DWORD) return DWORD;
  pragma import
    (stdcall, msg_wait_for_multiple_objects_ex, "MsgWaitForMultipleObjectsEx");

  function translate_message (lp_msg : access Msg) return BOOL;
  pragma import (stdcall, translate_message, "TranslateMessage");

  function dispatch_message (lp_msg : access Msg) return Interfaces.C.long_long;
  pragma import (stdcall, dispatch_message, "DispatchMessageW");

  function get_client_rect
    (window_handle : HWND;
     rect          : access Win_Rect)
  return BOOL;
  pragma import (stdcall, get_client_rect, "GetClientRect");

  function screen_to_client
    (window_handle : HWND;
     point         : access Win_Point)
  return BOOL;
  pragma import (stdcall, screen_to_client, "ScreenToClient");

  function load_cursor
    (instance    : System.Address;
     cursor_name : System.Address)
  return System.Address;
  pragma import (stdcall, load_cursor, "LoadCursorW");

  function get_dc (window_handle : HWND) return HDC;
  pragma import (stdcall, get_dc, "GetDC");

  function release_dc
    (window_handle  : HWND;
     device_context : HDC)
  return Interfaces.C.int;
  pragma import (stdcall, release_dc, "ReleaseDC");

  function set_di_bits_to_device
    (device_context : HDC;
     x_dest : Interfaces.C.int;
     y_dest : Interfaces.C.int;
     w : DWORD;
     h : DWORD;
     x_src : Interfaces.C.int;
     y_src : Interfaces.C.int;
     u_start_scan   : UINT;
     c_scan_lines   : UINT;
     lpv_bits       : System.Address;
     lpbmi          : access Bitmap_Info;
     fu_color_use   : UINT) return Interfaces.C.int;
  pragma import (stdcall, set_di_bits_to_device, "SetDIBitsToDevice");

  function set_window_long_ptr
    (window_handle : HWND;
     n_index     : Interfaces.C.int;
     dw_new_long : System.Address) return System.Address;
  pragma import (stdcall, set_window_long_ptr, "SetWindowLongPtrW");

  function get_window_long_ptr
    (window_handle : HWND;
     n_index : Interfaces.C.int) return System.Address;
  pragma import (stdcall, get_window_long_ptr, "GetWindowLongPtrW");

  function validate_rect
    (window_handle : HWND;
     lp_rect : System.Address) return BOOL;
  pragma import (stdcall, validate_rect, "ValidateRect");

  -----------------------------------------------------------------------------
  --  Helper Conversions
  -----------------------------------------------------------------------------
  function to_context_ptr is new Ada.Unchecked_Conversion
    (System.Address, Context_Access);
  function to_addr is new Ada.Unchecked_Conversion
    (Context_Access, System.Address);
  function to_addr_from_ll is new Ada.Unchecked_Conversion
    (Interfaces.C.long_long, System.Address);
  function to_struct_ptr is new Ada.Unchecked_Conversion
    (System.Address, Create_Struct_Access);

  function utf8_to_utf16_z (text : String) return UTF16_Buffer_Access
  is
    use Interfaces.C.Strings;

    source    : chars_ptr := Null_Ptr;
    result    : UTF16_Buffer_Access := null;
    required  : Interfaces.C.int;
    converted : Interfaces.C.int;
  begin
    if text'length > Natural(Interfaces.C.int'last) then
      raise Native_Window_Error with "Win32 UTF-8 text is too large";
    end if;

    if text'length = 0 then
      result    := new UTF16_Buffer (0 .. 0);
      result(0) := 0;
      return result;
    end if;

    source   := New_String (text);
    required := multi_byte_to_wide_char
      (code_page       => CP_UTF8,
       flags           => MB_ERR_INVALID_CHARS,
       source          => source,
       source_length   => Interfaces.C.int(text'length),
       target          => System.NULL_ADDRESS,
       target_capacity => 0);
    if required <= 0 then
      Free (source);
      source := Null_Ptr;
      raise Native_Window_Error with "Win32 rejected invalid UTF-8 text";
    end if;

    result    := new UTF16_Buffer (0 .. Natural(required));
    converted := multi_byte_to_wide_char
      (code_page       => CP_UTF8,
       flags           => MB_ERR_INVALID_CHARS,
       source          => source,
       source_length   => Interfaces.C.int(text'length),
       target          => result(0)'address,
       target_capacity => required);
    Free (source);
    source := Null_Ptr;

    if converted /= required then
      free_utf16_buffer (result);
      raise Native_Window_Error with "Win32 UTF-16 conversion failed";
    end if;

    result(Natural(required)) := 0;
    return result;
  exception
    when others =>
      if source /= Null_Ptr then
        Free (source);
      end if;
      if result /= null then
        free_utf16_buffer (result);
      end if;
      raise;
  end utf8_to_utf16_z;

  procedure free_display_instance is new Ada.Unchecked_Deallocation
    (object => Guiyom.Display.Context'class,
     name   => Guiyom.Display_Factory.Instance_Access);

  procedure free_provider is new Ada.Unchecked_Deallocation
    (object => Provider_Implementation,
     name   => Provider_Implementation_Access);

  procedure free_backend_task is new Ada.Unchecked_Deallocation
    (Backend_Task, Backend_Task_Access);

  function class_atom_address (atom : Interfaces.C.unsigned_short)
  return System.Address;

  function status_from_last_error return Clair.Status.Code;

  procedure process_discrete_event
    (ctx   : Context_Access;
     event : Guiyom.Events.Event)
  is
    success : Boolean;
  begin
    Guiyom.Protocol.Event_Staging.process_discrete_event
      (self    => ctx.staged_events,
       queue   => ctx.channels.event_queue.all,
       event   => event,
       success => success);
    ctx.native_event_ingress_blocked :=
      Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
        (ctx.staged_events);
    ctx.native_event_delivery_pending :=
      Guiyom.Protocol.Event_Staging.delivery_pending (ctx.staged_events);
  end process_discrete_event;

  procedure flush_staged_events
    (ctx             : Context_Access;
     clear_on_failed : Boolean) is
  begin
    Guiyom.Protocol.Event_Staging.flush
      (self            => ctx.staged_events,
       queue           => ctx.channels.event_queue.all,
       clear_on_failed => clear_on_failed);
    ctx.native_event_delivery_pending :=
      Guiyom.Protocol.Event_Staging.delivery_pending (ctx.staged_events);
  end flush_staged_events;

  function to_signed_16 is new Ada.Unchecked_Conversion
    (Source => Interfaces.Unsigned_16,
     Target => Interfaces.Integer_16);

  function signed_lparam_word
    (value : Interfaces.C.long_long;
     shift : Natural) return Interfaces.Integer_16
  is
    raw : constant Interfaces.Unsigned_64 :=
      Interfaces.Shift_Right (Interfaces.Unsigned_64(value), shift)
      and 16#FFFF#;
  begin
    return to_signed_16 (Interfaces.Unsigned_16(raw));
  end signed_lparam_word;

  function signed_wparam_word
    (value : Interfaces.C.unsigned_long_long;
     shift : Natural) return Interfaces.Integer_16
  is
    raw : constant Interfaces.Unsigned_64 :=
      Interfaces.Shift_Right (Interfaces.Unsigned_64(value), shift)
      and 16#FFFF#;
  begin
    return to_signed_16 (Interfaces.Unsigned_16(raw));
  end signed_wparam_word;

  procedure consume_wheel_delta
    (ctx        : Context_Access;
     window     : Guiyom.Window_Handle;
     horizontal : Boolean;
     raw_delta  : Integer;
     steps      : out Integer)
  is
    remainder : Integer;
  begin
    if ctx.wheel_remainder_window /= window then
      ctx.wheel_remainder_window  := window;
      ctx.wheel_delta_x_remainder := 0;
      ctx.wheel_delta_y_remainder := 0;
    end if;

    if horizontal then
      remainder := ctx.wheel_delta_x_remainder + raw_delta;
    else
      remainder := ctx.wheel_delta_y_remainder + raw_delta;
    end if;
    steps     := remainder / WHEEL_DELTA;
    remainder := remainder - steps * WHEEL_DELTA;
    if horizontal then
      ctx.wheel_delta_x_remainder := remainder;
    else
      ctx.wheel_delta_y_remainder := remainder;
    end if;
  end consume_wheel_delta;

  function is_high_surrogate (value : Interfaces.Unsigned_32) return Boolean is
    (value in 16#D800# .. 16#DBFF#);

  function is_low_surrogate (value : Interfaces.Unsigned_32) return Boolean is
    (value in 16#DC00# .. 16#DFFF#);

  procedure clear_pending_utf16 (ctx : Context_Access) is
  begin
    if ctx = null then
      return;
    end if;

    ctx.pending_utf16_high   := 0;
    ctx.pending_utf16_window := NULL_HWND;
  end clear_pending_utf16;

  procedure utf16_to_utf8_length
    (buffer      : UTF16_Buffer_Access;
     units       : Natural;
     byte_length : out Guiyom.Text_Input.Offset;
     valid       : out Boolean)
  is
    required : Interfaces.C.int;
  begin
    byte_length := 0;
    valid       := False;
    if units = 0 then
      valid := True;
      return;
    end if;
    if buffer = null then
      return;
    end if;

    required := wide_char_to_multi_byte
      (code_page       => CP_UTF8,
       flags           => WC_ERR_INVALID_CHARS,
       source          => buffer (0)'address,
       source_length   => Interfaces.C.int(units),
       target          => System.NULL_ADDRESS,
       target_capacity => 0,
       default_char    => System.NULL_ADDRESS,
       used_default    => System.NULL_ADDRESS);
    if required <= 0 or else
       Guiyom.Text_Input.Offset(required) >
         Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES
    then
      return;
    end if;

    byte_length := Guiyom.Text_Input.Offset(required);
    valid       := True;
  end utf16_to_utf8_length;

  procedure utf16_to_utf8_owned
    (buffer : UTF16_Buffer_Access;
     units  : Natural;
     text   : out Ada.Strings.Unbounded.Unbounded_String;
     valid  : out Boolean)
  is
    byte_length : Guiyom.Text_Input.Offset := 0;
    required    : Interfaces.C.int;
    converted   : Interfaces.C.int;
    result      : UTF8_Buffer_Access := null;
  begin
    text := Ada.Strings.Unbounded.Null_Unbounded_String;
    utf16_to_utf8_length (buffer, units, byte_length, valid);
    if not valid then
      return;
    end if;
    if byte_length = 0 then
      return;
    end if;

    required  := Interfaces.C.int(byte_length);
    result    := new String (1 .. Natural(byte_length));
    converted := wide_char_to_multi_byte
      (code_page       => CP_UTF8,
       flags           => WC_ERR_INVALID_CHARS,
       source          => buffer (0)'address,
       source_length   => Interfaces.C.int(units),
       target          => result(result'first)'address,
       target_capacity => required,
       default_char    => System.NULL_ADDRESS,
       used_default    => System.NULL_ADDRESS);
    if converted /= required then
      free_utf8_buffer (result);
      result := null;
      valid  := False;
      return;
    end if;

    text := Ada.Strings.Unbounded.to_unbounded_string (result.all);
    free_utf8_buffer (result);
  exception
    when others =>
      if result /= null then
        free_utf8_buffer (result);
      end if;
      text  := Ada.Strings.Unbounded.Null_Unbounded_String;
      valid := False;
  end utf16_to_utf8_owned;

  procedure read_ime_utf16
    (input_context : System.Address;
     index         : DWORD;
     buffer        : out UTF16_Buffer_Access;
     units         : out Natural;
     valid         : out Boolean)
  is
    byte_count : Interfaces.C.long;
    copied     : Interfaces.C.long;
  begin
    buffer := null;
    units  := 0;
    valid  := False;
    if input_context = System.NULL_ADDRESS then
      return;
    end if;

    byte_count := imm_get_composition_string
      (input_context, index, System.NULL_ADDRESS, 0);
    if byte_count < 0 then
      return;
    end if;
    if Interfaces.Unsigned_64(byte_count) > MAX_IME_UTF16_BYTES or else
       Integer(byte_count) mod 2 /= 0
    then
      return;
    end if;
    if byte_count = 0 then
      valid := True;
      return;
    end if;

    units  := Natural(byte_count / 2);
    buffer := new UTF16_Buffer (0 .. units - 1);
    copied := imm_get_composition_string
      (input_context, index, buffer (0)'address, DWORD(byte_count));
    if copied /= byte_count then
      free_utf16_buffer (buffer);
      buffer := null;
      units  := 0;
      return;
    end if;
    valid := True;
  end read_ime_utf16;

  procedure read_ime_attributes
    (input_context  : System.Address;
     expected_count : Natural;
     buffer         : out Byte_Buffer_Access;
     count          : out Natural;
     valid          : out Boolean)
  is
    byte_count : Interfaces.C.long;
    copied     : Interfaces.C.long;
  begin
    buffer := null;
    count  := 0;
    valid  := False;
    if input_context = System.NULL_ADDRESS then
      return;
    end if;

    byte_count := imm_get_composition_string
      (input_context, GCS_COMPATTR, System.NULL_ADDRESS, 0);
    if byte_count < 0 or else
       Interfaces.Unsigned_64(byte_count) > MAX_IME_UTF16_BYTES / 2 or else
       Natural(byte_count) /= expected_count
    then
      return;
    end if;
    if byte_count = 0 then
      valid := True;
      return;
    end if;

    count  := Natural(byte_count);
    buffer := new Byte_Buffer (0 .. count - 1);
    copied := imm_get_composition_string
      (input_context, GCS_COMPATTR, buffer (0)'address, DWORD(byte_count));
    if copied /= byte_count then
      free_byte_buffer (buffer);
      buffer := null;
      count  := 0;
      return;
    end if;
    valid := True;
  end read_ime_attributes;

  procedure build_ime_presentation
    (text_buffer    : UTF16_Buffer_Access;
     units          : Natural;
     attributes     : Byte_Buffer_Access;
     attribute_count : Natural;
     expected_bytes : Guiyom.Text_Input.Offset;
     composition    : in out Guiyom.Text_Input.Composition;
     valid          : out Boolean)
  is
    index       : Natural := 0;
    byte_offset : Guiyom.Text_Input.Offset := 0;
    run_start   : Guiyom.Text_Input.Offset := 0;
    run_kind    : Guiyom.Text_Input.Presentation_Kind :=
      Guiyom.Text_Input.Underline;
    run_open    : Boolean := False;

    procedure append_run (finish : Guiyom.Text_Input.Offset) is
    begin
      if not run_open or else finish = run_start then
        return;
      end if;
      if Natural(composition.attributes.length) >=
           Guiyom.Text_Input.MAX_PREEDIT_ATTRIBUTES
      then
        valid := False;
        return;
      end if;
      composition.attributes.append
        (Guiyom.Text_Input.Presentation'
           (kind => run_kind, start_offset => run_start, end_offset => finish));
    end append_run;
  begin
    valid := True;
    if units = 0 then
      return;
    end if;
    if text_buffer = null or else attributes = null or else
       attribute_count /= units
    then
      valid := False;
      return;
    end if;

    while index < units loop
      declare
        code : constant Interfaces.Unsigned_32 :=
          Interfaces.Unsigned_32(text_buffer (index));
        scalar_units : Natural := 1;
        scalar_bytes : Guiyom.Text_Input.Offset;
        kind : Guiyom.Text_Input.Presentation_Kind;
      begin
        if is_high_surrogate (code) then
          if index + 1 >= units or else
             not is_low_surrogate
               (Interfaces.Unsigned_32(text_buffer (index + 1))) or else
             attributes (index) /= attributes (index + 1)
          then
            valid := False;
            return;
          end if;
          scalar_units := 2;
          scalar_bytes := 4;
        elsif is_low_surrogate (code) then
          valid := False;
          return;
        elsif code <= 16#7F# then
          scalar_bytes := 1;
        elsif code <= 16#7FF# then
          scalar_bytes := 2;
        else
          scalar_bytes := 3;
        end if;

        case attributes (index) is
          when ATTR_TARGET_CONVERTED | ATTR_TARGET_NOTCONVERTED =>
            kind := Guiyom.Text_Input.Highlight;
          when others =>
            kind := Guiyom.Text_Input.Underline;
        end case;

        if not run_open then
          run_open  := True;
          run_start := byte_offset;
          run_kind  := kind;
        elsif kind /= run_kind then
          append_run (byte_offset);
          if not valid then return; end if;
          run_start := byte_offset;
          run_kind  := kind;
        end if;
        byte_offset := byte_offset + scalar_bytes;
        index       := index + scalar_units;
      end;
    end loop;

    append_run (byte_offset);
    if valid and then byte_offset /= expected_bytes then
      valid := False;
    end if;
  end build_ime_presentation;

  procedure capture_ime_preedit
    (input_context      : System.Address;
     capture_cursor     : Boolean;
     capture_attributes : Boolean;
     composition        : out Guiyom.Text_Input.Composition;
     valid              : out Boolean)
  is
    buffer          : UTF16_Buffer_Access := null;
    units           : Natural := 0;
    attributes      : Byte_Buffer_Access := null;
    attribute_count : Natural := 0;
    attr_valid      : Boolean := False;
    cursor_raw      : Interfaces.C.long;

    procedure cleanup is
    begin
      if attributes /= null then
        free_byte_buffer (attributes);
        attributes := null;
      end if;
      if buffer /= null then
        free_utf16_buffer (buffer);
        buffer := null;
      end if;
    end cleanup;
  begin
    composition := (others => <>);
    valid       := False;
    read_ime_utf16 (input_context, GCS_COMPSTR, buffer, units, valid);
    if not valid then cleanup; return; end if;

    declare
      text        : Ada.Strings.Unbounded.Unbounded_String;
      text_length : Guiyom.Text_Input.Offset := 0;
      cursor      : Guiyom.Text_Input.Offset := 0;
    begin
      utf16_to_utf8_owned (buffer, units, text, valid);
      if not valid then cleanup; return; end if;
      text_length :=
        Guiyom.Text_Input.Offset(Ada.Strings.Unbounded.length (text));

      if capture_cursor then
        cursor_raw := imm_get_composition_string
          (input_context, GCS_CURSORPOS, System.NULL_ADDRESS, 0);
        if cursor_raw < 0 or else Natural(cursor_raw) > units then
          valid := False;
          cleanup;
          return;
        end if;
        utf16_to_utf8_length (buffer, Natural(cursor_raw), cursor, valid);
        if not valid then cleanup; return; end if;
      else
        -- Microsoft Korean IME may publish GCS_COMPSTR without a
        -- GCS_CURSORPOS update.  Do not read stale cursor state in that case;
        -- place the presentation caret at the end of the current preedit.
        cursor := text_length;
      end if;

      composition.active    := True;
      composition.selection := (cursor, cursor);
      composition.text      := text;

      if capture_attributes then
        read_ime_attributes
          (input_context, units, attributes, attribute_count, attr_valid);
        if not attr_valid then
          valid := False;
          cleanup;
          return;
        end if;
        if attribute_count > 0 then
          build_ime_presentation
            (buffer, units, attributes, attribute_count, text_length,
             composition, attr_valid);
          if not attr_valid then
            valid := False;
            cleanup;
            return;
          end if;
        elsif text_length > 0 then
          composition.attributes.append
            (Guiyom.Text_Input.Presentation'
               (kind => Guiyom.Text_Input.Underline,
                start_offset => 0,
                end_offset => text_length));
        end if;
      elsif text_length > 0 then
        composition.attributes.append
          (Guiyom.Text_Input.Presentation'
             (kind => Guiyom.Text_Input.Underline,
              start_offset => 0,
              end_offset => text_length));
      end if;
      valid := True;
    end;
    cleanup;
  exception
    when others =>
      cleanup;
      valid       := False;
      composition := (others => <>);
  end capture_ime_preedit;

  procedure capture_ime_result
    (input_context : System.Address;
     text          : out Ada.Strings.Unbounded.Unbounded_String;
     valid         : out Boolean)
  is
    buffer : UTF16_Buffer_Access := null;
    units  : Natural := 0;
  begin
    text  := Ada.Strings.Unbounded.Null_Unbounded_String;
    valid := False;
    read_ime_utf16 (input_context, GCS_RESULTSTR, buffer, units, valid);
    if not valid then return; end if;

    utf16_to_utf8_owned (buffer, units, text, valid);
    if buffer /= null then
      free_utf16_buffer (buffer);
    end if;
  exception
    when others =>
      if buffer /= null then
        free_utf16_buffer (buffer);
      end if;
      text  := Ada.Strings.Unbounded.Null_Unbounded_String;
      valid := False;
  end capture_ime_result;

  procedure submit_unicode_scalar
    (ctx    : Context_Access;
     window : Guiyom.Window_Handle;
     scalar : Interfaces.Unsigned_32)
  is
    encoded : Clair.Unicode.UTF8.Encoded_Scalar;
    status  : Clair.Status.Code;
    accepted : Boolean;
    pragma unreferenced (accepted);
  begin
    -- C0 controls are represented by the key-transition path and must not be
    -- duplicated as committed text in the single-line editor contract.
    if ctx = null or else scalar < 32 then
      return;
    end if;

    status := Clair.Unicode.UTF8.encode (scalar, encoded);
    if status /= Clair.Status.OK or else encoded.length = 0 then
      return;
    end if;

    accepted := Guiyom.Display.submit_native_text_commit
      (ctx.all, window, encoded.bytes (1 .. encoded.length));
  end submit_unicode_scalar;

  procedure clear_ime_state (ctx : Context_Access) is
  begin
    if ctx = null then
      return;
    end if;
    ctx.ime_active            := False;
    ctx.ime_window            := NULL_HWND;
    ctx.ime_window_id         := Guiyom.NULL_WINDOW_HANDLE;
    ctx.ime_target_generation := Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
    ctx.ime_revision          := Guiyom.Text_Input.NO_REVISION;
    ctx.ime_activation        := Guiyom.Text_Input.NO_ACTIVATION;
    ctx.ime_selection         := (others => 0);
    ctx.ime_replacement       := (others => 0);
    ctx.ime_preedit_published := False;
    ctx.ime_preedit_text      := Ada.Strings.Unbounded.Null_Unbounded_String;
    ctx.ime_preedit_cursor    := 0;
    ctx.ime_char_stream       := False;
  end clear_ime_state;

  procedure invalidate_ime_authority (ctx : Context_Access) is
  begin
    if ctx = null then
      return;
    end if;
    ctx.ime_active            := False;
    ctx.ime_target_generation := Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
    ctx.ime_revision          := Guiyom.Text_Input.NO_REVISION;
    ctx.ime_activation        := Guiyom.Text_Input.NO_ACTIVATION;
    ctx.ime_selection         := (others => 0);
    ctx.ime_replacement       := (others => 0);
    ctx.ime_preedit_published := False;
    ctx.ime_preedit_text      := Ada.Strings.Unbounded.Null_Unbounded_String;
    ctx.ime_preedit_cursor    := 0;
  end invalidate_ime_authority;

  procedure cancel_ime_session
    (ctx           : Context_Access;
     native_window : HWND;
     window        : Guiyom.Window_Handle);

  procedure publish_terminal_failure
    (ctx  : Context_Access;
     code : Integer);

  function begin_ime_session
    (ctx           : Context_Access;
     native_window : HWND;
     window        : Guiyom.Window_Handle) return Boolean
  is
    generation : Guiyom.Display.Native_Text_Target_Token;
    snapshot   : Guiyom.Text_Input.Snapshot;
    accepted   : Boolean;
  begin
    if ctx = null then
      return False;
    end if;
    if ctx.ime_window /= NULL_HWND and then
       ctx.ime_window_id /= Guiyom.NULL_WINDOW_HANDLE
    then
      cancel_ime_session (ctx, ctx.ime_window, ctx.ime_window_id);
    end if;
    clear_ime_state (ctx);
    -- Mark the native IME sequence before target capture.  Even when no exact
    -- editor can be captured, later messages in this sequence must not fall
    -- back to WM_CHAR and retarget a newly focused editor.
    ctx.ime_window    := native_window;
    ctx.ime_window_id := window;
    accepted          := Guiyom.Display.capture_native_text_target
      (ctx.all, window, generation, snapshot) = Guiyom.Text_Input.Applied;
    if not accepted then
      return False;
    end if;
    if generation = Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN or else
       snapshot.revision = Guiyom.Text_Input.NO_REVISION or else
       snapshot.revision = Guiyom.Text_Input.Revision'last or else
       snapshot.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION or else
       not Guiyom.Text_Input.snapshot_mapping_valid (snapshot)
    then
      raise Program_Error with
        "Windows Display: accepted native text snapshot violates contract";
    end if;

    ctx.ime_active            := True;
    ctx.ime_target_generation := generation;
    ctx.ime_revision          := snapshot.revision;
    ctx.ime_activation        := snapshot.activation_epoch;
    ctx.ime_selection         := snapshot.selection;
    ctx.ime_preedit_published := False;
    ctx.ime_char_stream       := False;
    if snapshot.selection.anchor_offset <= snapshot.selection.focus_offset then
      ctx.ime_replacement :=
        (snapshot.selection.anchor_offset, snapshot.selection.focus_offset);
    else
      ctx.ime_replacement :=
        (snapshot.selection.focus_offset, snapshot.selection.anchor_offset);
    end if;
    return True;
  exception
    when failure : Program_Error =>
      Clair.Log.error
        ("Windows Display: native text snapshot contract failed - " &
         Ada.Exceptions.exception_information (failure));
      publish_terminal_failure
        (ctx, Integer (Clair.Status.to_c (Clair.Status.CONTRACT_VIOLATION)));
      invalidate_ime_authority (ctx);
      return False;
    when failure : others =>
      Clair.Log.error
        ("Windows Display: native text session capture failed - " &
         Ada.Exceptions.exception_information (failure));
      publish_terminal_failure
        (ctx, Integer (Clair.Status.to_c (Clair.Status.INTERNAL_ERROR)));
      invalidate_ime_authority (ctx);
      return False;
  end begin_ime_session;

  procedure cancel_ime_session
    (ctx           : Context_Access;
     native_window : HWND;
     window        : Guiyom.Window_Handle)
  is
    transaction : Guiyom.Text_Input.Transaction;
    accepted    : Boolean;
    pragma unreferenced (accepted);
  begin
    if ctx = null or else ctx.ime_window /= native_window then
      return;
    end if;
    if not ctx.ime_active or else not ctx.ime_preedit_published then
      clear_ime_state (ctx);
      return;
    end if;

    transaction.expected_revision := ctx.ime_revision;
    transaction.activation_epoch  := ctx.ime_activation;
    transaction.selection         := ctx.ime_selection;
    accepted                      :=
      Guiyom.Display.submit_native_text_transaction
      (ctx.all, window, ctx.ime_target_generation, transaction) = Guiyom.Text_Input.Applied;
    clear_ime_state (ctx);
  end cancel_ime_session;

  function apply_ime_preedit
    (ctx           : Context_Access;
     native_window : HWND;
     window        : Guiyom.Window_Handle;
     composition   : Guiyom.Text_Input.Composition) return Boolean
  is
    transaction : Guiyom.Text_Input.Transaction;
    accepted    : Boolean := False;
  begin
    if ctx = null or else not ctx.ime_active or else
       ctx.ime_window /= native_window
    then
      return False;
    end if;
    if ctx.ime_revision = Guiyom.Text_Input.Revision'last then
      invalidate_ime_authority (ctx);
      return False;
    end if;

    transaction.expected_revision             := ctx.ime_revision;
    transaction.activation_epoch              := ctx.ime_activation;
    transaction.selection                     := ctx.ime_selection;
    transaction.composition                   := composition;
    transaction.composition.replacement_range := ctx.ime_replacement;

    accepted := Guiyom.Display.submit_native_text_transaction
      (ctx.all, window, ctx.ime_target_generation, transaction) = Guiyom.Text_Input.Applied;
    if accepted then
      ctx.ime_revision          := ctx.ime_revision + 1;
      ctx.ime_preedit_published := True;
      ctx.ime_preedit_text      := composition.text;
      ctx.ime_preedit_cursor    := composition.selection.focus_offset;
    else
      invalidate_ime_authority (ctx);
    end if;
    return accepted;
  exception
    when others =>
      invalidate_ime_authority (ctx);
      return False;
  end apply_ime_preedit;

  function apply_ime_result
    (ctx                  : Context_Access;
     native_window        : HWND;
     window               : Guiyom.Window_Handle;
     result_text          : Ada.Strings.Unbounded.Unbounded_String;
     continue_composition : Boolean) return Boolean
  is
    text            : constant String :=
      Ada.Strings.Unbounded.to_string (result_text);
    transaction     : Guiyom.Text_Input.Transaction;
    accepted        : Boolean := False;
    mutation_needed : Boolean := False;
    result_present  : Boolean := False;
    result_cursor   : Guiyom.Text_Input.Offset := 0;
  begin
    if ctx = null or else not ctx.ime_active or else
       ctx.ime_window /= native_window
    then
      return False;
    end if;

    transaction.expected_revision := ctx.ime_revision;
    transaction.activation_epoch  := ctx.ime_activation;
    if text'length > 0 then
      transaction.edits.append
        (Guiyom.Text_Input.Edit'
           (target      => ctx.ime_replacement,
            replacement => result_text));
      result_cursor := ctx.ime_replacement.start_offset +
        Guiyom.Text_Input.Offset(text'length);
      transaction.selection := (result_cursor, result_cursor);
      result_present        := True;
      mutation_needed       := True;
    else
      transaction.selection := ctx.ime_selection;
      mutation_needed       := ctx.ime_preedit_published;
    end if;

    if mutation_needed then
      if ctx.ime_revision = Guiyom.Text_Input.Revision'last then
        invalidate_ime_authority (ctx);
        return False;
      end if;
      accepted := Guiyom.Display.submit_native_text_transaction
        (ctx.all, window, ctx.ime_target_generation, transaction) = Guiyom.Text_Input.Applied;
    else
      accepted := True;
    end if;

    if not accepted then
      invalidate_ime_authority (ctx);
      return False;
    end if;
    if mutation_needed then
      ctx.ime_revision := ctx.ime_revision + 1;
    end if;
    ctx.ime_preedit_published := False;
    ctx.ime_preedit_text      := Ada.Strings.Unbounded.Null_Unbounded_String;
    ctx.ime_preedit_cursor    := 0;
    if result_present then
      ctx.ime_selection   := (result_cursor, result_cursor);
      ctx.ime_replacement := (result_cursor, result_cursor);
    end if;
    if not continue_composition then
      invalidate_ime_authority (ctx);
    end if;
    return True;
  exception
    when others =>
      invalidate_ime_authority (ctx);
      return False;
  end apply_ime_result;

  function insert_ime_composition_scalar
    (ctx           : Context_Access;
     native_window : HWND;
     window        : Guiyom.Window_Handle;
     scalar        : Interfaces.Unsigned_32;
     move_caret    : Boolean) return Boolean
  is
    encoded : Clair.Unicode.UTF8.Encoded_Scalar;
    status  : Clair.Status.Code;
  begin
    if ctx = null or else not ctx.ime_active or else
       ctx.ime_window /= native_window
    then
      return False;
    end if;

    status := Clair.Unicode.UTF8.encode (scalar, encoded);
    if status /= Clair.Status.OK or else encoded.length = 0 then
      invalidate_ime_authority (ctx);
      return False;
    end if;

    declare
      current : constant String :=
        Ada.Strings.Unbounded.to_string (ctx.ime_preedit_text);
      cursor  : constant Guiyom.Text_Input.Offset := ctx.ime_preedit_cursor;
      inserted : constant String := encoded.bytes (1 .. encoded.length);
      new_length : constant Guiyom.Text_Input.Offset :=
        Guiyom.Text_Input.Offset(current'length + inserted'length);
      composition : Guiyom.Text_Input.Composition;
    begin
      if cursor > Guiyom.Text_Input.Offset(current'length) or else
         not Guiyom.Text_Input.is_utf8_scalar_boundary (current, cursor) or else
         new_length > Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES
      then
        invalidate_ime_authority (ctx);
        return False;
      end if;

      declare
        position : constant Natural := Natural(cursor);
        prefix : constant String :=
          (if position = 0 then ""
           else current (current'first .. current'first + position - 1));
        suffix : constant String :=
          (if position = current'length then ""
           else current (current'first + position .. current'last));
        next_cursor : constant Guiyom.Text_Input.Offset :=
          (if move_caret then
             cursor + Guiyom.Text_Input.Offset(inserted'length)
           else cursor);
      begin
        composition.active := True;
        composition.text   := Ada.Strings.Unbounded.to_unbounded_string
          (prefix & inserted & suffix);
        composition.selection := (next_cursor, next_cursor);
        if new_length > 0 then
          composition.attributes.append
            (Guiyom.Text_Input.Presentation'
               (kind         => Guiyom.Text_Input.Underline,
                start_offset => 0,
                end_offset   => new_length));
        end if;
        return apply_ime_preedit (ctx, native_window, window, composition);
      end;
    end;
  exception
    when others =>
      invalidate_ime_authority (ctx);
      return False;
  end insert_ime_composition_scalar;

  function insert_ime_composition_code_unit
    (ctx           : Context_Access;
     native_window : HWND;
     window        : Guiyom.Window_Handle;
     code_unit     : Interfaces.Unsigned_32;
     move_caret    : Boolean) return Boolean is
  begin
    if ctx = null then
      return False;
    end if;

    if is_high_surrogate (code_unit) then
      if ctx.pending_utf16_high /= 0 then
        clear_pending_utf16 (ctx);
        invalidate_ime_authority (ctx);
        return False;
      end if;
      ctx.pending_utf16_high   := Interfaces.Unsigned_16(code_unit);
      ctx.pending_utf16_window := native_window;
      return True;
    elsif is_low_surrogate (code_unit) then
      if ctx.pending_utf16_window = native_window and then
         is_high_surrogate (Interfaces.Unsigned_32(ctx.pending_utf16_high))
      then
        declare
          high : constant Interfaces.Unsigned_32 :=
            Interfaces.Unsigned_32(ctx.pending_utf16_high);
          scalar : constant Interfaces.Unsigned_32 :=
            16#1_0000# +
            (high - 16#D800#) * 16#400# +
            (code_unit - 16#DC00#);
        begin
          clear_pending_utf16 (ctx);
          return insert_ime_composition_scalar
            (ctx, native_window, window, scalar, move_caret);
        end;
      end if;
      clear_pending_utf16 (ctx);
      invalidate_ime_authority (ctx);
      return False;
    else
      if ctx.pending_utf16_high /= 0 then
        clear_pending_utf16 (ctx);
        invalidate_ime_authority (ctx);
        return False;
      end if;
      return insert_ime_composition_scalar
        (ctx, native_window, window, code_unit, move_caret);
    end if;
  end insert_ime_composition_code_unit;

  function submit_ime_unicode_scalar
    (ctx           : Context_Access;
     native_window : HWND;
     window        : Guiyom.Window_Handle;
     scalar        : Interfaces.Unsigned_32) return Boolean
  is
    encoded : Clair.Unicode.UTF8.Encoded_Scalar;
    status  : Clair.Status.Code;
  begin
    if ctx = null or else scalar < 32 then
      return False;
    end if;
    if ctx.ime_window /= native_window then
      if not begin_ime_session (ctx, native_window, window) then
        return False;
      end if;
    end if;
    if not ctx.ime_active then
      return False;
    end if;

    status := Clair.Unicode.UTF8.encode (scalar, encoded);
    if status /= Clair.Status.OK or else encoded.length = 0 then
      invalidate_ime_authority (ctx);
      return False;
    end if;

    return apply_ime_result
      (ctx, native_window, window,
       Ada.Strings.Unbounded.to_unbounded_string
         (encoded.bytes (1 .. encoded.length)),
       continue_composition => True);
  exception
    when others =>
      invalidate_ime_authority (ctx);
      return False;
  end submit_ime_unicode_scalar;

  function handle_ime_composition
    (ctx           : Context_Access;
     native_window : HWND;
     window        : Guiyom.Window_Handle;
     character     : Interfaces.C.unsigned_long_long;
     flags_value   : Interfaces.C.long_long) return Boolean
  is
    input_context : System.Address := System.NULL_ADDRESS;
    flags         : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(flags_value);
    handled       : Boolean := False;
    result_text   : Ada.Strings.Unbounded.Unbounded_String;
    preedit       : Guiyom.Text_Input.Composition;
    result_valid  : Boolean := True;
    preedit_valid : Boolean := True;
    has_result    : constant Boolean :=
      (flags and Interfaces.Unsigned_64(GCS_RESULTSTR)) /= 0;
    has_preedit   : constant Boolean :=
      (flags and Interfaces.Unsigned_64
         (GCS_COMPSTR or GCS_CURSORPOS or GCS_COMPATTR or
          GCS_COMPCLAUSE or GCS_DELTASTART)) /= 0;
    has_cursor    : constant Boolean :=
      (flags and Interfaces.Unsigned_64(GCS_CURSORPOS)) /= 0;
    has_compattr  : constant Boolean :=
      (flags and Interfaces.Unsigned_64(GCS_COMPATTR)) /= 0;
    has_any_gcs   : constant Boolean := (flags and GCS_ALL_MASK) /= 0;
    has_insert    : constant Boolean := (flags and CS_INSERTCHAR) /= 0;
    move_caret    : constant Boolean := (flags and CS_NOMOVECARET) = 0;
    released      : BOOL;
    pragma unreferenced (released);
  begin
    if ctx = null then
      return False;
    end if;
    if ctx.ime_window /= native_window then
      if not begin_ime_session (ctx, native_window, window) then
        return True;
      end if;
    end if;

    -- Once a native IME sequence is marked for this Window, consume it even
    -- when exact editor authority is unavailable.  Falling back to
    -- DefWindowProc
    -- could generate WM_CHAR later and retarget a different editor.
    if not ctx.ime_active then
      return True;
    end if;
    if not has_any_gcs and then not has_insert then
      cancel_ime_session (ctx, native_window, window);
      return True;
    end if;

    if has_result or else has_preedit then
      input_context := imm_get_context (native_window);
      if input_context = System.NULL_ADDRESS then
        invalidate_ime_authority (ctx);
        return True;
      end if;

      if has_result then
        capture_ime_result (input_context, result_text, result_valid);
      end if;
      if has_preedit then
        capture_ime_preedit
          (input_context, has_cursor, has_compattr, preedit, preedit_valid);
      end if;

      released      := imm_release_context (native_window, input_context);
      input_context := System.NULL_ADDRESS;
    end if;
    if (has_result and then not result_valid) or else
       (has_preedit and then not preedit_valid)
    then
      invalidate_ime_authority (ctx);
      return True;
    end if;

    if has_result then
      handled := apply_ime_result
        (ctx, native_window, window, result_text,
         continue_composition => has_preedit or else has_insert);
      if has_preedit and then ctx.ime_active then
        clear_pending_utf16 (ctx);
        handled := apply_ime_preedit
          (ctx, native_window, window, preedit) and then handled;
      elsif has_insert and then ctx.ime_active then
        handled := insert_ime_composition_code_unit
          (ctx, native_window, window,
           Interfaces.Unsigned_32
             (Interfaces.Unsigned_64(character) and 16#FFFF#),
           move_caret) and then handled;
      end if;
    elsif has_preedit then
      clear_pending_utf16 (ctx);
      handled := apply_ime_preedit (ctx, native_window, window, preedit);
    elsif has_insert then
      handled := insert_ime_composition_code_unit
        (ctx, native_window, window,
         Interfaces.Unsigned_32
           (Interfaces.Unsigned_64(character) and 16#FFFF#),
         move_caret);
    else
      handled := True;
    end if;

    if not handled and then ctx.ime_active then
      invalidate_ime_authority (ctx);
    end if;
    return True;
  exception
    when others =>
      if input_context /= System.NULL_ADDRESS then
        released := imm_release_context (native_window, input_context);
      end if;
      invalidate_ime_authority (ctx);
      return True;
  end handle_ime_composition;

  function unsigned_lparam_word
    (value : Interfaces.C.long_long;
     shift : Natural) return Interfaces.Unsigned_16
  is
    raw : constant Interfaces.Unsigned_64 :=
      Interfaces.Shift_Right (Interfaces.Unsigned_64(value), shift)
      and 16#FFFF#;
  begin
    return Interfaces.Unsigned_16(raw);
  end unsigned_lparam_word;

  procedure stage_surface_observation
    (ctx    : Context_Access;
     handle : Guiyom.Window_Handle;
     width  : Integer;
     height : Integer)
  is
    observation_sequence :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    resource : Guiyom.Display.Resource_Snapshot;
    event_data : Guiyom.Events.Event;
  begin
    if ctx = null or else width <= 0 or else height <= 0 then
      return;
    end if;

    ctx.set_native_size (handle, width, height);
    if not ctx.snapshot_resource (handle, resource) then
      return;
    end if;

    ctx.issue_surface_observation
      (handle, Guiyom.UNIT_SCALE, observation_sequence);
    if observation_sequence =
       Guiyom.Protocol.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE
    then
      return;
    end if;

    event_data :=
       (kind        => Guiyom.Events.Window_Resize,
        source      => Guiyom.Events.Native_Input,
        window_id   => handle,
        timestamp   => 0,
        text_service_consumed => False,
        presentation_revision => 0,
        sequence_id => 0,
        resize      =>
          (observation =>
             (source_generation => 0, rejected_show_revision => 0,
               sequence => observation_sequence,
              display_scale_numerator => 1,
              display_scale_denominator => 1,
              text_scale_factor_numerator => 1,
              text_scale_factor_denominator => 1,
              logical_extent_available => True,
              logical_width => Interfaces.Integer_64(width),
              logical_height => Interfaces.Integer_64(height),
              physical_extent_available => True,
              physical_width => Interfaces.Integer_64(width),
              physical_height => Interfaces.Integer_64(height),
              presentation_available => True,
              applied_size_control_revision =>
                resource.size_control_revision)));
    ctx.qualify_surface_observation (handle, event_data.resize.observation);
    Guiyom.Protocol.Event_Staging.stage_resize (ctx.staged_events, event_data);
    flush_staged_events (ctx, clear_on_failed => True);
  end stage_surface_observation;

  -----------------------------------------------------------------------------
  --  Window Procedure (Callback)
  -----------------------------------------------------------------------------
  function wnd_proc
    (window_handle : HWND;
     msg    : UINT;
     wparam : Interfaces.C.unsigned_long_long;
     lparam : Interfaces.C.long_long) return Interfaces.C.long_long;
  pragma convention (stdcall, wnd_proc);

  function wnd_proc
    (window_handle : HWND;
     msg    : UINT;
     wparam : Interfaces.C.unsigned_long_long;
     lparam : Interfaces.C.long_long) return Interfaces.C.long_long
  is
    subtype Key_Event_Kind is Guiyom.Events.Event_Type range
      Guiyom.Events.Key_Press .. Guiyom.Events.Key_Release;
    subtype Mouse_Button_Event_Kind is Guiyom.Events.Event_Type range
      Guiyom.Events.Mouse_Button_Press .. Guiyom.Events.Mouse_Button_Release;
    subtype Focus_Event_Kind is Guiyom.Events.Event_Type range
      Guiyom.Events.Focus_In .. Guiyom.Events.Focus_Out;

    ctx : Context_Access;
  begin

    if msg = WM_NCCREATE then
      declare
        param_addr : constant System.Address := to_addr_from_ll (lparam);
        c_struct   : constant Create_Struct_Access
                   := to_struct_ptr (param_addr);
        stored_ctx : System.Address;
        pragma unreferenced (stored_ctx);
      begin
        if c_struct /= null then
          stored_ctx := set_window_long_ptr
                          (window_handle, GWLP_USERDATA,
                           c_struct.lp_create_params);
        end if;
      end;
      return def_window_proc (window_handle, msg, wparam, lparam);
    end if;

    ctx := to_context_ptr (get_window_long_ptr (window_handle, GWLP_USERDATA));

    if ctx = null or else not ctx.window_map.contains (window_handle) then
      return def_window_proc (window_handle, msg, wparam, lparam);
    end if;

    declare
      h   : constant Guiyom.Window_Handle
          := ctx.window_map.element (window_handle);

      -- [Win32 API] GetKeyState for realtime modifier mask building
      function get_key_state (vkey : Interfaces.C.int) return Interfaces.C.short
        with import, convention => stdcall, external_name => "GetKeyState";

      function build_mod_state return Guiyom.Events.Modifier_Observation
      is
        use Guiyom.Events;

        standard_active : Standard_Modifier_Mask := 0;
        model_active    : Interfaces.Unsigned_64 := 0;

        procedure add_model_key
          (virtual_key : Interfaces.C.int;
           bit         : Natural) is
        begin
          if get_key_state (virtual_key) < 0 then
            model_active := model_active or Interfaces.Shift_Left
              (Interfaces.Unsigned_64(1), bit);
          end if;
        end add_model_key;
      begin
        if get_key_state (16#10#) < 0 then
          standard_active := standard_active or STANDARD_MOD_SHIFT;
        end if;
        if get_key_state (16#11#) < 0 then
          standard_active := standard_active or STANDARD_MOD_CTRL;
        end if;
        if get_key_state (16#12#) < 0 then
          standard_active := standard_active or STANDARD_MOD_ALT;
        end if;

        add_model_key (16#A0#, 0); -- VK_LSHIFT
        add_model_key (16#A1#, 1); -- VK_RSHIFT
        add_model_key (16#A2#, 2); -- VK_LCONTROL
        add_model_key (16#A3#, 3); -- VK_RCONTROL
        add_model_key (16#A4#, 4); -- VK_LMENU
        add_model_key (16#A5#, 5); -- VK_RMENU
        add_model_key (16#5B#, 6); -- VK_LWIN
        add_model_key (16#5C#, 7); -- VK_RWIN

        return
          (standard_known  => STANDARD_MOD_ALL,
           standard_active => standard_active,
           model_id        => WIN32_MODIFIER_MODEL_V1,
           model_known     => 16#FF#,
           model_active    => model_active,
           model_coverage  => Complete,
           state_position  => Relation_Unspecified);
      end build_mod_state;

      function standard_key_from_vk (virtual_key : Interfaces.Unsigned_64)
         return Guiyom.Events.Standard_Key
      is
        use Guiyom.Events;
      begin
        case virtual_key is
          when 16#08# => return Standard_Backspace;
          when 16#09# => return Standard_Tab;
          when 16#0D# => return Standard_Enter;
          when 16#1B# => return Standard_Escape;
          when 16#20# => return Standard_Space;
          when 16#24# => return Standard_Home;
          when 16#25# => return Standard_Left;
          when 16#26# => return Standard_Up;
          when 16#27# => return Standard_Right;
          when 16#28# => return Standard_Down;
          when 16#23# => return Standard_End;
          when 16#2E# => return Standard_Delete;
          when 16#10# | 16#A0# | 16#A1# => return Standard_Shift;
          when 16#11# | 16#A2# | 16#A3# => return Standard_Control;
          when 16#12# | 16#A4# | 16#A5# => return Standard_Alt;
          when others => return No_Standard_Key;
        end case;
      end standard_key_from_vk;

      function win32_source_value return Guiyom.Events.Input_Model_Value
      is
        vk : constant Interfaces.Unsigned_64 :=
          Interfaces.Unsigned_64(wparam);
        key_bits : constant Interfaces.Unsigned_32 :=
          Interfaces.Unsigned_32(unsigned_lparam_word (lparam, 16));
        scan     : constant Interfaces.Unsigned_64 :=
          Interfaces.Unsigned_64(key_bits and 16#00FF#);
        extended : constant Interfaces.Unsigned_64 :=
          Interfaces.Unsigned_64(Interfaces.Shift_Right (key_bits, 8) and 1);
        packed   : constant Interfaces.Unsigned_64 :=
          vk or Interfaces.Shift_Left (scan, 32) or
          Interfaces.Shift_Left (extended, 40);
      begin
        return Guiyom.Events.Input_Model_Value(packed);
      end win32_source_value;
    begin
      case msg is
        when WM_CLOSE =>
          declare
            ev      : aliased constant Guiyom.Events.Event
                    := (kind        => Guiyom.Events.Window_Close,
                        source      => Guiyom.Events.Native_Input,
                        window_id   => h,
                        timestamp   => 0,
                        presentation_revision => 0,
                        sequence_id => 0,
                        others      => <>);
          begin
            process_discrete_event (ctx, ev);
          end;
          return 0;

        when WM_DESTROY =>
          if ctx.pending_utf16_window = window_handle then
            clear_pending_utf16 (ctx);
          end if;
          if ctx.ime_window = window_handle then
            cancel_ime_session (ctx, window_handle, h);
            clear_ime_state (ctx);
          end if;
          ctx.window_map.exclude (window_handle);
          return def_window_proc (window_handle, msg, wparam, lparam);

        when WM_SIZE =>
          declare
            client_width : constant Integer :=
              Integer(unsigned_lparam_word (lparam, 0));
            client_height : constant Integer :=
              Integer(unsigned_lparam_word (lparam, 16));
          begin
            stage_surface_observation (ctx, h, client_width, client_height);
          end;
          return 0;

        when WM_PAINT =>
          declare
            ev      : aliased constant Guiyom.Events.Event
                    := (kind        => Guiyom.Events.Window_Redraw_Needed,
                        source      => Guiyom.Events.Native_Input,
                        window_id   => h,
                        timestamp   => 0,
                        presentation_revision => 0,
                        sequence_id => 0,
                        others      => <>);
            dummy   : BOOL;
          begin
            Guiyom.Protocol.Event_Staging.stage_expose (ctx.staged_events, ev);
            dummy := validate_rect (window_handle, System.NULL_ADDRESS);
          end;
          return 0;

        when WM_IME_SETCONTEXT =>
          -- Text_Field renders composition itself.  Keep the default IME
          -- candidate/guide UI, but suppress only its duplicate composition
          -- window before delegating the remaining context flags.
          declare
            filtered_flags : constant Interfaces.Unsigned_64 :=
              (Interfaces.Unsigned_64(lparam) and 16#FFFF_FFFF#) and
              not ISC_SHOWUICOMPOSITIONWINDOW;
            filtered_lparam : constant Interfaces.C.long_long :=
              Interfaces.C.long_long (filtered_flags);
          begin
            return def_window_proc
              (window_handle, msg, wparam, filtered_lparam);
          end;

        when WM_IME_STARTCOMPOSITION =>
          clear_pending_utf16 (ctx);
          if not begin_ime_session (ctx, window_handle, h) then
            null;
          end if;
          return 0;

        when WM_IME_COMPOSITION =>
          ctx.ime_char_stream := False;
          if not handle_ime_composition
            (ctx, window_handle, h, wparam, lparam)
          then
            null;
          end if;
          return 0;

        when WM_IME_ENDCOMPOSITION =>
          clear_pending_utf16 (ctx);
          if ctx.ime_window = window_handle then
            cancel_ime_session (ctx, window_handle, h);
            clear_ime_state (ctx);
          end if;
          return 0;

        when WM_IME_CHAR =>
          declare
            code_unit : constant Interfaces.Unsigned_32 :=
              Interfaces.Unsigned_32
                (Interfaces.Unsigned_64(wparam) and 16#FFFF#);
            accepted : Boolean := False;
            pragma unreferenced (accepted);
          begin
            if ctx.ime_window /= window_handle then
              accepted := begin_ime_session (ctx, window_handle, h);
            end if;

            if not ctx.ime_active then
              return 0;
            end if;
            ctx.ime_char_stream := True;

            if is_high_surrogate (code_unit) then
              ctx.pending_utf16_high   := Interfaces.Unsigned_16(code_unit);
              ctx.pending_utf16_window := window_handle;
            elsif is_low_surrogate (code_unit) then
              if ctx.pending_utf16_window = window_handle and then
                 is_high_surrogate
                   (Interfaces.Unsigned_32(ctx.pending_utf16_high))
              then
                declare
                  high : constant Interfaces.Unsigned_32 :=
                    Interfaces.Unsigned_32(ctx.pending_utf16_high);
                  scalar : constant Interfaces.Unsigned_32 :=
                    16#1_0000# +
                    (high - 16#D800#) * 16#400# +
                    (code_unit - 16#DC00#);
                begin
                  clear_pending_utf16 (ctx);
                  accepted := submit_ime_unicode_scalar
                    (ctx, window_handle, h, scalar);
                end;
              else
                clear_pending_utf16 (ctx);
                invalidate_ime_authority (ctx);
              end if;
            else
              clear_pending_utf16 (ctx);
              accepted := submit_ime_unicode_scalar
                (ctx, window_handle, h, code_unit);
            end if;
          end;
          -- Never delegate WM_IME_CHAR: DefWindowProcW can translate it into
          -- WM_CHAR, which would duplicate or retarget the committed text.
          return 0;

        when WM_KEYDOWN | WM_KEYUP | WM_SYSKEYDOWN | WM_SYSKEYUP =>
          clear_pending_utf16 (ctx);
          if ctx.ime_window = window_handle and then
             (not ctx.ime_active or else ctx.ime_char_stream)
          then
            clear_ime_state (ctx);
          end if;
          declare
            pressed : constant Boolean :=
              msg = WM_KEYDOWN or else msg = WM_SYSKEYDOWN;
            event_kind : constant Key_Event_Kind :=
              (if pressed then Guiyom.Events.Key_Press
               else Guiyom.Events.Key_Release);
            vk : constant Interfaces.Unsigned_64 :=
              Interfaces.Unsigned_64(wparam);
            ev : aliased constant Guiyom.Events.Event :=
              (kind        => event_kind,
               source      => Guiyom.Events.Native_Input,
               window_id   => h,
               timestamp   => 0,
               text_service_consumed => False,
               presentation_revision => 0,
               sequence_id => 0,
               key         =>
                 (source_key  =>
                    (model_id => Guiyom.Events.WIN32_SOURCE_KEY_MODEL_V1,
                     value    => win32_source_value),
                  logical_key =>
                    (standard => standard_key_from_vk (vk),
                     model_id => Guiyom.Events.WIN32_LOGICAL_KEY_MODEL_V1,
                     value    => Guiyom.Events.Input_Model_Value(vk),
                     coverage => Guiyom.Events.Complete),
                  modifiers   => build_mod_state));
          begin
            process_discrete_event (ctx, ev);
          end;
          return 0;

        when WM_CHAR =>
          if ctx.ime_window = window_handle then
            return 0;
          end if;
          declare
            code_unit : constant Interfaces.Unsigned_32 :=
              Interfaces.Unsigned_32
                (Interfaces.Unsigned_64(wparam) and 16#FFFF#);
          begin
            if is_high_surrogate (code_unit) then
              ctx.pending_utf16_high   := Interfaces.Unsigned_16(code_unit);
              ctx.pending_utf16_window := window_handle;
            elsif is_low_surrogate (code_unit) then
              if ctx.pending_utf16_window = window_handle and then
                 is_high_surrogate
                   (Interfaces.Unsigned_32(ctx.pending_utf16_high))
              then
                declare
                  high : constant Interfaces.Unsigned_32 :=
                    Interfaces.Unsigned_32(ctx.pending_utf16_high);
                  scalar : constant Interfaces.Unsigned_32 :=
                    16#1_0000# +
                    (high - 16#D800#) * 16#400# +
                    (code_unit - 16#DC00#);
                begin
                  clear_pending_utf16 (ctx);
                  submit_unicode_scalar (ctx, h, scalar);
                end;
              else
                clear_pending_utf16 (ctx);
              end if;
            else
              clear_pending_utf16 (ctx);
              submit_unicode_scalar (ctx, h, code_unit);
            end if;
          end;
          return 0;

        when WM_UNICHAR =>
          if ctx.ime_window = window_handle then
            return 0;
          end if;
          declare
            scalar : constant Interfaces.Unsigned_32 :=
              Interfaces.Unsigned_32
                (Interfaces.Unsigned_64(wparam) and 16#FFFF_FFFF#);
          begin
            if scalar = UNICODE_NOCHAR then
              return 1;
            end if;

            clear_pending_utf16 (ctx);
            submit_unicode_scalar (ctx, h, scalar);
          end;
          return 0;

        when WM_SYSCHAR =>
          -- Preserve the system-menu/accelerator contract.  Alt-generated
          -- system characters are not ordinary application committed text.
          clear_pending_utf16 (ctx);
          return def_window_proc (window_handle, msg, wparam, lparam);

        when WM_MOUSEMOVE =>
          declare
            ev : aliased constant Guiyom.Events.Event :=
              (kind        => Guiyom.Events.Mouse_Motion,
               source      => Guiyom.Events.Native_Input,
               window_id   => h,
               timestamp   => 0,
               text_service_consumed => False,
               presentation_revision => 0,
               sequence_id => 0,
               motion      =>
                 (x => Guiyom.Coord(signed_lparam_word (lparam, 0)),
                  y => Guiyom.Coord(signed_lparam_word (lparam, 16))));
          begin
            Guiyom.Protocol.Event_Staging.stage_motion (ctx.staged_events, ev);
          end;
          return 0;

        when WM_LBUTTONDOWN | WM_LBUTTONUP =>
          declare
            event_kind : constant Mouse_Button_Event_Kind :=
              (if msg = WM_LBUTTONDOWN then
                 Guiyom.Events.Mouse_Button_Press
               else Guiyom.Events.Mouse_Button_Release);
            ev      : aliased constant Guiyom.Events.Event
                    := (kind      => event_kind,
                        source    => Guiyom.Events.Native_Input,
                        window_id => h,
                        timestamp => 0,
                        text_service_consumed => False,
                        presentation_revision => 0,
                        sequence_id => 0,
                        button    =>
                          (x     => Guiyom.Coord
                                      (signed_lparam_word (lparam, 0)),
                           y     => Guiyom.Coord
                                      (signed_lparam_word (lparam, 16)),
                           which => Guiyom.Events.Left,
                           modifiers =>
                             (standard_known => Guiyom.Events.STANDARD_MOD_SHIFT or
                                                Guiyom.Events.STANDARD_MOD_CTRL,
                              standard_active =>
                                (if (wparam and 16#0004#) /= 0 then
                                   Guiyom.Events.STANDARD_MOD_SHIFT else 0) or
                                (if (wparam and 16#0008#) /= 0 then
                                   Guiyom.Events.STANDARD_MOD_CTRL else 0),
                              others => <>)));
          begin
            process_discrete_event (ctx, ev);
          end;

        when WM_MOUSEWHEEL | WM_MOUSEHWHEEL =>
          declare
            point : aliased Win_Point :=
              (x => Interfaces.C.long(signed_lparam_word (lparam, 0)),
               y => Interfaces.C.long(signed_lparam_word (lparam, 16)));
            raw_delta : constant Integer :=
              Integer(signed_wparam_word (wparam, 16));
            steps : Integer := 0;
          begin
            if screen_to_client (window_handle, point'access) = 0 then
              return def_window_proc (window_handle, msg, wparam, lparam);
            end if;
            consume_wheel_delta
              (ctx, h, msg = WM_MOUSEHWHEEL, raw_delta, steps);
            if steps /= 0 then
              declare
                ev : aliased constant Guiyom.Events.Event :=
                  (kind        => Guiyom.Events.Mouse_Wheel,
                   source      => Guiyom.Events.Native_Input,
                   window_id   => h,
                   timestamp   => 0,
                   text_service_consumed => False,
                   presentation_revision => 0,
                   sequence_id => 0,
                   wheel       =>
                     (unit => Guiyom.Events.Scroll_Lines,
                      x       => Guiyom.Coord(point.x),
                      y       => Guiyom.Coord(point.y),
                      delta_x => (if msg = WM_MOUSEHWHEEL then
                                    Guiyom.Coord(steps) else 0),
                      delta_y => (if msg = WM_MOUSEWHEEL then
                                    Guiyom.Coord(-steps) else 0)));
              begin
                process_discrete_event (ctx, ev);
              end;
            end if;
          end;
          return 0;

        when WM_SETFOCUS | WM_KILLFOCUS =>
          clear_pending_utf16 (ctx);
          if msg = WM_KILLFOCUS and then ctx.ime_window = window_handle then
            cancel_ime_session (ctx, window_handle, h);
            clear_ime_state (ctx);
          elsif msg = WM_SETFOCUS and then
                ctx.ime_window /= NULL_HWND and then
                ctx.ime_window /= window_handle
          then
            clear_ime_state (ctx);
          end if;
          declare
            event_kind : constant Focus_Event_Kind :=
              (if msg = WM_SETFOCUS then
                 Guiyom.Events.Focus_In
               else Guiyom.Events.Focus_Out);
            ev      : aliased constant Guiyom.Events.Event
                    := (kind        => event_kind,
                        source      => Guiyom.Events.Native_Input,
                        window_id   => h,
                        timestamp   => 0,
                        presentation_revision => 0,
                        sequence_id => 0,
                        others      => <>);
          begin
            process_discrete_event (ctx, ev);
          end;
          return def_window_proc (window_handle, msg, wparam, lparam);

        when others =>
          return def_window_proc (window_handle, msg, wparam, lparam);
      end case;
    end;
    return 0;
  end wnd_proc;

  function class_atom_address (atom : Interfaces.C.unsigned_short)
  return System.Address is
  begin
    return System.Storage_Elements.to_address
      (System.Storage_Elements.Integer_Address (atom));
  end class_atom_address;

  function status_from_last_error return Clair.Status.Code
  is
    error : constant DWORD := get_last_error;
  begin
    case error is
      when ERROR_NOT_ENOUGH_MEMORY | ERROR_OUTOFMEMORY =>
        return Clair.Status.OUT_OF_MEMORY;
      when ERROR_ACCESS_DENIED =>
        return Clair.Status.from_errno (Clair.Errno.EACCES);
      when ERROR_INVALID_HANDLE =>
        return Clair.Status.INVALID_HANDLE;
      when ERROR_INVALID_PARAMETER =>
        return Clair.Status.CONTRACT_VIOLATION;
      when others =>
        return Clair.Status.from_errno (Clair.Errno.EIO);
    end case;
  end status_from_last_error;

  function provider_class_name (self : Provider_Implementation) return String
  is
    address_image : constant String :=
      System.Storage_Elements.Integer_Address'image
        (System.Storage_Elements.to_integer (self'address));
  begin
    return "Guiyom.Windows." &
      Ada.Strings.Fixed.trim (address_image, Ada.Strings.Left);
  end provider_class_name;

  function register_provider_class (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    flags : constant DWORD :=
      GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS or
      GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT;
    module_handle : aliased System.Address := System.NULL_ADDRESS;
    class_name    : UTF16_Buffer_Access := null;
    wc            : aliased Wnd_Class;
    atom          : Interfaces.C.unsigned_short := 0;
  begin
    if self.instance_handle /= System.NULL_ADDRESS or else
       self.class_atom /= 0
    then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    if get_module_handle_ex
         (flags,
          wnd_proc'address,
          module_handle'access) = 0 or else
       module_handle = System.NULL_ADDRESS
    then
      return status_from_last_error;
    end if;

    class_name       := utf8_to_utf16_z (provider_class_name (self));
    wc.style         := CS_HREDRAW or CS_VREDRAW;
    wc.lpfn_wnd_proc := wnd_proc'address;
    wc.cb_cls_extra  := 0;
    wc.cb_wnd_extra  := 0;
    wc.h_instance    := module_handle;
    wc.h_icon        := System.NULL_ADDRESS;
    wc.h_cursor      := load_cursor
      (System.NULL_ADDRESS, class_atom_address (IDC_ARROW));
    if wc.h_cursor = System.NULL_ADDRESS then
      free_utf16_buffer (class_name);
      return status_from_last_error;
    end if;
    wc.hbr_background  := System.NULL_ADDRESS;
    wc.lpsz_menu_name  := System.NULL_ADDRESS;
    wc.lpsz_class_name := class_name (0)'address;

    atom := register_class (wc'access);
    if atom = 0 then
      declare
        status : constant Clair.Status.Code := status_from_last_error;
      begin
        free_utf16_buffer (class_name);
        return status;
      end;
    end if;
    free_utf16_buffer (class_name);

    self.instance_handle := module_handle;
    self.class_atom      := atom;
    return Clair.Status.OK;
  exception
    when Storage_Error =>
      if class_name /= null then
        free_utf16_buffer (class_name);
      end if;
      return Clair.Status.OUT_OF_MEMORY;
    when others =>
      if class_name /= null then
        free_utf16_buffer (class_name);
      end if;
      return Clair.Status.INTERNAL_ERROR;
  end register_provider_class;

  function unregister_provider_class (self : in out Provider_Implementation)
  return Clair.Status.Code is
  begin
    if self.instance_handle = System.NULL_ADDRESS or else
       self.class_atom = 0
    then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    if unregister_class
         (class_atom_address (self.class_atom), self.instance_handle) = 0
    then
      return status_from_last_error;
    end if;

    self.class_atom      := 0;
    self.instance_handle := System.NULL_ADDRESS;
    return Clair.Status.OK;
  end unregister_provider_class;

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code is
  begin
    if owner.provider /= null then
      return Clair.Status.INVALID_STATE;
    end if;

    begin
      owner.provider := new Provider_Implementation;
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;

    return Clair.Status.OK;
  end create_provider;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Display_Provider.Provider_Access is
  begin
    return Guiyom.Display_Provider.Provider_Access(owner.provider);
  end get_provider;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if owner.provider = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    owner.provider.lifecycle_state.begin_destroy (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      free_provider (owner.provider);
    exception
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;
    return Clair.Status.OK;
  end destroy_provider;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Windows.DISPLAY_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Display_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return (supports_windowed_targets => True,
            supports_headless_targets => False,
            supports_remote_targets   => False);
  end get_capabilities;

  overriding function get_target_resource_family
    (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID;
  end get_target_resource_family;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_first : Boolean;
    status   : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_acquire (is_first, status);
    if status /= Clair.Status.OK or else not is_first then
      return status;
    end if;

    status := register_provider_class (self);
    self.lifecycle_state.complete_acquire (status = Clair.Status.OK);
    return status;
  end acquire;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_last : Boolean;
    status  : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_release (is_last, status);
    if status /= Clair.Status.OK or else not is_last then
      return status;
    end if;

    status := unregister_provider_class (self);
    self.lifecycle_state.complete_release (status = Clair.Status.OK);
    return status;
  end release;

  overriding function create_instance
    (self     : in out Provider_Implementation;
     instance : out Guiyom.Display_Factory.Instance_Access)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    instance := null;

    self.lifecycle_state.begin_instance_create (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    if self.instance_handle = System.NULL_ADDRESS or else
       self.class_atom = 0
    then
      self.lifecycle_state.complete_instance_create (False);
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    begin
      instance := new Context;
      Guiyom.Display.prepare_control_storage (instance.all);
      Context(instance.all).provider_owner_address := self'address;
      Context(instance.all).instance_handle := self.instance_handle;
      Context(instance.all).class_atom := self.class_atom;
    exception
      when Storage_Error =>
        free_display_instance (instance);
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        free_display_instance (instance);
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.INTERNAL_ERROR;
    end;

    self.lifecycle_state.complete_instance_create (True);
    return Clair.Status.OK;
  end create_instance;

  overriding function get_terminal_failure_policy
    (self : Provider_Implementation)
  return Guiyom.Display_Factory.Terminal_Failure_Policy
  is
    pragma Unreferenced (self);
  begin
    return Guiyom.Display_Factory.Reconnect;
  end get_terminal_failure_policy;

  overriding function prepare_instance_release
    (self        : in out Provider_Implementation;
     instance    : Guiyom.Display_Factory.Instance_Access;
     diagnostics : out Guiyom.Display.Release_Diagnostic_Snapshot;
     outcome     : out Guiyom.Display_Factory.Release_Preparation_Outcome)
  return Clair.Status.Code is
  begin
    diagnostics := (others => <>);
    outcome     := Guiyom.Display_Factory.Release_Outcome_Unknown;
    if not self.lifecycle_state.is_active then
      return Clair.Status.INVALID_STATE;
    end if;

    if instance = null or else
       not (instance.all in Context'class) or else
       Context(instance.all).provider_owner_address /= self'address
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    Guiyom.Display_Factory.shutdown_and_capture
      (instance, diagnostics, outcome);
    return Clair.Status.OK;
  end prepare_instance_release;

  overriding function release_instance_storage
    (self     : in out Provider_Implementation;
     instance : in out Guiyom.Display_Factory.Instance_Access;
     outcome  : out Guiyom.Display_Factory.Storage_Release_Outcome)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    outcome := Guiyom.Display_Factory.Storage_Retained;
    if instance = null or else
       not (instance.all in Context'class) or else
       Context(instance.all).provider_owner_address /= self'address
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    self.lifecycle_state.begin_instance_release (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      free_display_instance (instance);
    exception
      when others =>
        self.lifecycle_state.complete_instance_release (False);
        outcome := Guiyom.Display_Factory.Storage_Outcome_Unknown;
        return Clair.Status.INTERNAL_ERROR;
    end;

    self.lifecycle_state.complete_instance_release (True);
    outcome := Guiyom.Display_Factory.Storage_Consumed;
    return Clair.Status.OK;
  end release_instance_storage;

  -----------------------------------------------------------------------------
  --  Helper: Hash
  -----------------------------------------------------------------------------
  function hash_hwnd (key : HWND) return Ada.Containers.Hash_Type
  is
    use System.Storage_Elements;
  begin
    return Ada.Containers.Hash_Type
             (to_integer (key) mod
              Integer_Address(Ada.Containers.Hash_Type'last));
  end hash_hwnd;

  -----------------------------------------------------------------------------
  --  Command Processing
  -----------------------------------------------------------------------------
  procedure publish_terminal_failure
    (ctx  : Context_Access;
     code : Integer)
  is
    is_new : Boolean;
    status : Clair.Status.Code;
  begin
    Guiyom.Display.record_terminal_failure
      (Guiyom.Display.Context'class(ctx.all), code, is_new);
    if not is_new then
      return;
    end if;

    status := Guiyom.Events.Queue.signal (ctx.channels.event_queue.all);
    if status /= Clair.Status.OK then
      Clair.Log.error
        ("Windows Display: terminal failure notification signal failed");
    end if;
  end publish_terminal_failure;

  procedure process_commands (ctx : Context_Access)
  is
    cmd              : Guiyom.Display_Commands.Command_Access;
    found            : Boolean;
    execution_failed : Boolean;
    execution_error  : Ada.Exceptions.Exception_Occurrence;
  begin
    if ctx = null or else ctx.channels = null or else
       ctx.channels.control_consumer = null
    then
      return;
    end if;

    loop
      Guiyom.Display_Commands.Channel.get
        (ctx.channels.control_consumer.all, cmd, found);
      exit when not found;

      if cmd /= null then
        Guiyom.Display.Command_Execution.execute_and_release
          (cmd, ctx.all, execution_failed, execution_error);
        if execution_failed then
          Clair.Log.error
            ("Windows Display: command execution failed - " &
             Ada.Exceptions.exception_information (execution_error));
          publish_terminal_failure (ctx, 1);
        end if;
      end if;
    end loop;
  end process_commands;

  -----------------------------------------------------------------------------
  --  Task Body
  -----------------------------------------------------------------------------
  task body Backend_Task is
    win_msg          : aliased Msg;
    ctx              : constant Context_Access := parent;
    peek_result      : BOOL;
    wake_handle      : aliased System.Address;
    wait_result      : DWORD;
    wake_status      : Clair.Status.Code;
    translate_result : BOOL;
    dispatch_result  : Interfaces.C.long_long;
    shutdown_success : Boolean := False;
    pragma unreferenced (peek_result);
    pragma unreferenced (translate_result);
    pragma unreferenced (dispatch_result);
  begin
    accept start;

    peek_result :=
      peek_message (win_msg'access, NULL_HWND, 0, 0, PM_NOREMOVE);

    wake_handle :=
      Guiyom.Display_Commands.Channel.get_native_wait_handle
        (ctx.channels.control_consumer.all);
    if wake_handle = System.NULL_ADDRESS then
      raise Program_Error with
        "Windows Display has no Command Channel wait handle";
    end if;

    accept started;

    loop
      wait_result := msg_wait_for_multiple_objects_ex
        (count        => 1,
         handles      => wake_handle'address,
         milliseconds => INFINITE,
         wake_mask    =>
           (if ctx.native_event_ingress_blocked then 0 else QS_ALLINPUT),
         flags        =>
           (if ctx.native_event_ingress_blocked
            then 0 else MWMO_INPUTAVAILABLE));

      if wait_result = WAIT_FAILED then
        raise Native_Window_Error with
          "MsgWaitForMultipleObjectsEx failed";
      elsif wait_result = WAIT_OBJECT_0 then
        wake_status :=
          Guiyom.Display_Commands.Channel.consume_wakeup
            (ctx.channels.control_consumer.all);
        if wake_status /= Clair.Status.OK then
          raise Program_Error with
            "Windows Display failed to consume Command Channel wakeup";
        end if;
      elsif wait_result /= WAIT_OBJECT_0 + 1 then
        raise Program_Error with
          "Windows Display received unexpected wait result";
      end if;

      flush_staged_events (ctx, clear_on_failed => ctx.shutdown_requested);
      ctx.native_event_ingress_blocked :=
        Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
          (ctx.staged_events);

      if not ctx.native_event_ingress_blocked then
        while peek_message
                (win_msg'access, NULL_HWND, 0, 0, PM_REMOVE) /= 0
        loop
          if win_msg.message = WM_QUIT then
            exit;
          end if;
          translate_result := translate_message (win_msg'access);
          dispatch_result  := dispatch_message (win_msg'access);
          exit when ctx.native_event_ingress_blocked;
        end loop;
      end if;

      if not ctx.native_event_ingress_blocked then
        flush_staged_events
          (ctx, clear_on_failed => ctx.shutdown_requested);
        ctx.native_event_ingress_blocked :=
          Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
            (ctx.staged_events);
      end if;

      process_commands (ctx);
      ctx.process_pending_presents;

      if ctx.has_deferred_resources then
        ctx.cleanup_deferred_resources;
      end if;
      ctx.flush_pending_events;

      if ctx.shutdown_requested then
        begin
          Guiyom.Display.finalize_common_shutdown (ctx.all);
          shutdown_success := True;
        exception
          when others =>
            shutdown_success := False;
        end;

        if not shutdown_success then
          ctx.shutdown_requested := False;
        end if;

        accept stop (success : out Boolean) do
          success := shutdown_success;
        end stop;

        exit when shutdown_success;
      end if;
    end loop;

  exception
    when others =>
      ctx.backend_task_crash_count := ctx.backend_task_crash_count + 1;
  end Backend_Task;

  -----------------------------------------------------------------------------
  --  Context Implementation
  -----------------------------------------------------------------------------
  procedure start_backend_task (self : in out Context)
  is
    cleanup_success : Boolean := False;
  begin
    if self.backend_task /= null then
      return;
    end if;

    begin
      self.backend_task := new Backend_Task (self'unchecked_access);
      self.backend_task.start;
      self.backend_task.started;
    exception
      when others =>
        if self.backend_task /= null then
          if self.backend_task'terminated then
            free_backend_task (self.backend_task);
          else
            self.request_shutdown;
            self.send_wake_up_signal;
            begin
              self.backend_task.stop (cleanup_success);
              if cleanup_success then
                free_backend_task (self.backend_task);
              end if;
            exception
              when others =>
                null;
            end;
          end if;
        end if;
        raise;
    end;
  end start_backend_task;

  procedure stop_backend_task (self : in out Context)
  is
    shutdown_success : Boolean := False;
  begin
    if self.backend_task = null then
      return;
    end if;

    if self.backend_task'terminated then
      raise Program_Error with "Windows Backend_Task terminated unexpectedly";
    end if;

    self.request_shutdown;
    self.send_wake_up_signal;
    self.backend_task.stop (shutdown_success);

    if not shutdown_success then
      raise Program_Error with "Windows Display shutdown did not complete";
    end if;

    free_backend_task (self.backend_task);
  end stop_backend_task;

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation
  is
    pragma unreferenced (self);
  begin
    -- This backend currently defines logical typography at factor one,
    -- independently of native raster density. No platform text factor is
    -- currently observed; this explicit policy is also used before creation.
    return
      (status            => Guiyom.Display.Initial_Typography_Ready,
       text_scale_factor => Guiyom.UNIT_SCALE);
  end query_initial_typography;

  overriding procedure startup_backend (self : in out Context) is
  begin
    if self.is_shutdown then
      raise Program_Error with "Windows Display cannot restart after shutdown";
    elsif self.backend_task /= null then
      return;
    elsif self.provider_owner_address = System.NULL_ADDRESS or else
          self.instance_handle = System.NULL_ADDRESS or else
          self.class_atom = 0
    then
      raise Program_Error with "Windows Display has no acquired Provider";
    end if;

    self.shutdown_requested := False;
    start_backend_task (self);
  end startup_backend;

  overriding procedure shutdown_backend (self : in out Context) is
  begin
    if self.is_shutdown then
      return;
    end if;

    if self.backend_task /= null then
      stop_backend_task (self);
    end if;
  end shutdown_backend;

  overriding procedure complete_shutdown (self : in out Context) is
  begin
    self.is_shutdown := True;
  end complete_shutdown;

  function to_native_window_coordinate
    (value : Guiyom.Coord) return Interfaces.C.int is
  begin
    if value < Guiyom.Coord(Interfaces.C.int'first) or else
       value > Guiyom.Coord(Interfaces.C.int'last)
    then
      raise Constraint_Error with
        "Guiyom.Display.Windows: window position exceeds native INT range";
    end if;

    return Interfaces.C.int(value);
  end to_native_window_coordinate;

  function to_native_client_extent
    (value : Guiyom.Extent) return Interfaces.C.int is
  begin
    if value = 0 or else
       value > Guiyom.Extent(Interfaces.C.int'last)
    then
      raise Constraint_Error with
        "Guiyom.Display.Windows: client extent exceeds native positive INT range";
    end if;

    return Interfaces.C.int(value);
  end to_native_client_extent;

  overriding function get_native_window_capabilities (self : Context)
     return Guiyom.Display.Native_Window_Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (absolute_position_request => False,
       undecorated_creation      => False,
       non_activating_auxiliary_creation => False,
       ordinary_menu_creation => False,
       active_focus_request      => True,
       client_size_request       => False,
       size_limits               => False,
       resizable_control         => True,
       transient_relationship    => True);
  end get_native_window_capabilities;

  overriding procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      : Guiyom.Window_Control.Size_Control_Snapshot)
  is
    pragma Unreferenced (self);
    use System.Storage_Elements;
    old_style    : System.Address;
    next_style   : System.Address;
    native_error : DWORD;
    client_rect  : aliased Win_Rect;
    outer_rect   : aliased Win_Rect;
    outer_width  : Interfaces.C.int;
    outer_height : Interfaces.C.int;
  begin
    Guiyom.Protocol.Window_Control.validate (snapshot);
    if native_handle = NULL_HWND or else
       snapshot.requested_size.present or else
       snapshot.limits /= Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS
    then
      raise Program_Error with
        "Guiyom.Display.Windows: unsupported native size-control state";
    end if;
    set_last_error (0);
    old_style := get_window_long_ptr (native_handle, GWL_STYLE);
    native_error := get_last_error;
    if old_style = System.NULL_ADDRESS and then native_error /= 0 then
      raise Native_Window_Error with "GetWindowLongPtrW style failed";
    end if;
    declare
      flags : Interfaces.Unsigned_64 := Interfaces.Unsigned_64(to_integer(old_style));
    begin
      if snapshot.resizable then
        flags := flags or Interfaces.Unsigned_64(WS_THICKFRAME or WS_MAXIMIZEBOX);
      else
        flags := flags and not Interfaces.Unsigned_64(WS_THICKFRAME or WS_MAXIMIZEBOX);
      end if;
      next_style := to_address (Integer_Address(flags));
    end;
    if next_style = old_style then
      return;
    end if;

    if snapshot.resizable then
      if get_client_rect (native_handle, client_rect'access) = 0 then
        raise Native_Window_Error with "GetClientRect for style failed";
      end if;
    else
      if not snapshot.fixed_anchor.present then
        raise Program_Error with "Fixed Win32 Window lacks an anchor";
      end if;
      client_rect :=
        (left => 0, top => 0,
         right => Interfaces.C.long
           (to_native_client_extent (snapshot.fixed_anchor.value.width)),
         bottom => Interfaces.C.long
           (to_native_client_extent (snapshot.fixed_anchor.value.height)));
    end if;
    outer_rect :=
      (left => 0, top => 0,
       right => client_rect.right - client_rect.left,
       bottom => client_rect.bottom - client_rect.top);
    if adjust_window_rect_ex
      (rect     => outer_rect'access,
       style    => DWORD(to_integer(next_style)),
       has_menu => 0,
       ex_style => 0) = 0
    then
      raise Native_Window_Error with "AdjustWindowRectEx for style failed";
    end if;
    declare
      w : constant Interfaces.Integer_64 :=
        Interfaces.Integer_64(outer_rect.right) -
        Interfaces.Integer_64(outer_rect.left);
      h : constant Interfaces.Integer_64 :=
        Interfaces.Integer_64(outer_rect.bottom) -
        Interfaces.Integer_64(outer_rect.top);
    begin
      if w <= 0 or else h <= 0 or else
         w > Interfaces.Integer_64(Interfaces.C.int'last) or else
         h > Interfaces.Integer_64(Interfaces.C.int'last)
      then
        raise Native_Window_Error with "Win32 style outer size overflow";
      end if;
      outer_width := Interfaces.C.int(w);
      outer_height := Interfaces.C.int(h);
    end;

    set_last_error (0);
    declare
      previous : constant System.Address :=
        set_window_long_ptr (native_handle, GWL_STYLE, next_style);
    begin
      native_error := get_last_error;
      if previous = System.NULL_ADDRESS and then native_error /= 0 then
        raise Native_Window_Error with "SetWindowLongPtrW style failed";
      end if;
    end;
    if set_window_pos
      (native_handle, NULL_HWND, 0, 0, outer_width, outer_height,
       SWP_NOMOVE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_FRAMECHANGED) = 0
    then
      declare
        first_error : constant DWORD := get_last_error;
        ignored : System.Address;
      begin
        set_last_error (0);
        ignored := set_window_long_ptr (native_handle, GWL_STYLE, old_style);
        if ignored = System.NULL_ADDRESS and then get_last_error /= 0 then
          raise Native_Window_Error with
            "SetWindowPos style failed and rollback failed";
        end if;
        raise Native_Window_Error with
          "SetWindowPos style failed, error" & DWORD'image(first_error);
      end;
    end if;
  end apply_window_size_control;

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome
  is
    handle : constant Guiyom.Window_Handle := attempt.handle;
    requested_client_width : constant Interfaces.C.int :=
      to_native_client_extent (initial_client_size.width);
    requested_client_height : constant Interfaces.C.int :=
      to_native_client_extent (initial_client_size.height);
    lease         : Guiyom.Display.Resource_Lease;
    c_title       : UTF16_Buffer_Access := null;
    h_wnd         : HWND;
    outer_rect    : aliased Win_Rect :=
      (left   => 0,
       top    => 0,
       right  => Interfaces.C.long(requested_client_width),
       bottom => Interfaces.C.long(requested_client_height));
    outer_width   : Interfaces.C.int := 0;
    outer_height  : Interfaces.C.int := 0;
    client_rect   : aliased Win_Rect;
    client_width  : Integer := 0;
    client_height : Integer := 0;
    last_error    : DWORD := 0;
  begin
    if not Guiyom.Display.supports_creation_policy
      (self.get_native_window_capabilities, policy)
    then
      raise Program_Error with
        "Guiyom.Display: unsupported Window creation policy reached backend";
    end if;

    if self.instance_handle = System.NULL_ADDRESS or else
       self.class_atom = 0
    then
      raise Program_Error with "Windows Display Provider class is unavailable";
    elsif self.backend_task = null or else
          self.backend_task'terminated
    then
      raise Program_Error with "Windows Display boundary is inactive";
    end if;

    if adjust_window_rect_ex
         (rect     => outer_rect'access,
          style    => WS_OVERLAPPEDWINDOW,
          has_menu => 0,
          ex_style => 0) = 0
    then
      last_error := get_last_error;
      raise Native_Window_Error with
        "AdjustWindowRectEx failed, error" & DWORD'image (last_error);
    end if;

    declare
      resolved_width : constant Interfaces.Integer_64 :=
        Interfaces.Integer_64(outer_rect.right) -
        Interfaces.Integer_64(outer_rect.left);
      resolved_height : constant Interfaces.Integer_64 :=
        Interfaces.Integer_64(outer_rect.bottom) -
        Interfaces.Integer_64(outer_rect.top);
    begin
      if resolved_width <= 0 or else resolved_height <= 0 or else
         resolved_width > Interfaces.Integer_64(Interfaces.C.int'last) or else
         resolved_height > Interfaces.Integer_64(Interfaces.C.int'last)
      then
        raise Constraint_Error with
          "Guiyom.Display.Windows: adjusted outer extent exceeds native INT range";
      end if;

      outer_width  := Interfaces.C.int(resolved_width);
      outer_height := Interfaces.C.int(resolved_height);
    end;

    c_title := utf8_to_utf16_z (title);

    begin
      h_wnd := create_window_ex
                 (dw_ex_style    => 0,
                  lp_class_name  => class_atom_address (self.class_atom),
                  lp_window_name => c_title (0)'address,
                  dw_style       => WS_OVERLAPPEDWINDOW,
                  x              => CW_USEDEFAULT,
                  y              => CW_USEDEFAULT,
                  n_width        => outer_width,
                  n_height       => outer_height,
                  hwnd_parent    => NULL_HWND,
                  h_menu         => System.NULL_ADDRESS,
                  h_instance     => self.instance_handle,
                  lp_param       => to_addr (self'unchecked_access));
      if h_wnd = NULL_HWND then
        last_error := get_last_error;
      end if;


      free_utf16_buffer (c_title);
    exception
      when others =>
        if c_title /= null then
          free_utf16_buffer (c_title);
        end if;
        raise;
    end;

    if h_wnd /= NULL_HWND then
      if get_client_rect (h_wnd, client_rect'access) = 0 then
        last_error := get_last_error;
        if destroy_window (h_wnd) = 0 then
          null;
        end if;
        raise Native_Window_Error with
          "GetClientRect failed, error" & DWORD'image (last_error);
      end if;

      client_width  := Integer(client_rect.right - client_rect.left);
      client_height := Integer(client_rect.bottom - client_rect.top);
      if client_width /= Integer(requested_client_width) or else
         client_height /= Integer(requested_client_height)
      then
        if destroy_window (h_wnd) = 0 then
          null;
        end if;
        raise Native_Window_Error with
          "CreateWindowExW did not preserve the requested client extent";
      end if;

      self.acquire_resource_lease (handle, lease);
      if not Guiyom.Display.is_valid (lease) then
        raise Program_Error with
          "Guiyom.Display.Windows: create_window requires a valid handle.";
      end if;

      begin
        Guiyom.Display.set_native_handle (lease, h_wnd);
        Guiyom.Display.create_renderer (lease, client_width, client_height);
        Guiyom.Display.set_native_size (lease, client_width, client_height);
      exception
        when others =>
          Guiyom.Display.release (lease);
          raise;
      end;

      Guiyom.Display.release (lease);
      self.window_map.insert (h_wnd, handle);

      if Guiyom.Display.complete_window_creation(self, attempt) /=
         Guiyom.Display.Completion_Committed
      then
        raise Program_Error with "Display: exact native completion was rejected";
      end if;

      stage_surface_observation
        (self'unchecked_access, handle, client_width, client_height);
    else
      raise Native_Window_Error with
        "CreateWindowExW failed, error" & DWORD'image (last_error);
    end if;

    return Guiyom.Display.Creation_Complete;
  end create_window;

  procedure update_native_transient_owner
    (target, desired : System.Address)
  is
    GWLP_HWNDPARENT : constant Interfaces.C.int := -8;
    current_owner, previous : System.Address;
    error : DWORD;
  begin
    -- Validate the native target before treating an equal owner as a no-op.
    -- Win32 can reject a redundant null-to-null owner assignment with 1400.
    set_last_error (0);
    current_owner := get_window_long_ptr (target, GWLP_HWNDPARENT);
    error := get_last_error;
    if current_owner = System.NULL_ADDRESS and then error /= 0 then
      raise Native_Window_Error with
        "GetWindowLongPtrW transient owner failed, error" & DWORD'image(error);
    end if;
    if current_owner = desired then
      return;
    end if;

    set_last_error (0);
    previous := set_window_long_ptr (target, GWLP_HWNDPARENT, desired);
    error := get_last_error;
    if previous = System.NULL_ADDRESS and then error /= 0 then
      raise Native_Window_Error with
        "SetWindowLongPtrW transient owner failed, error" & DWORD'image(error);
    end if;
  end update_native_transient_owner;

  overriding procedure apply_native_transient_for
    (self : in out Context;
     target, transient_for : Guiyom.Display.Resource_Lease)
  is
    pragma Unreferenced (self);
    native_target : constant System.Address :=
      Guiyom.Display.native_handle (target);
    desired : constant System.Address :=
      (if Guiyom.Display.is_valid (transient_for)
       then Guiyom.Display.native_handle (transient_for)
       else System.NULL_ADDRESS);
  begin
    update_native_transient_owner (native_target, desired);
  end apply_native_transient_for;

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                     := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0)
  is
    pragma unreferenced (is_modal);
    snapshot : Guiyom.Display.Resource_Snapshot;
    command  : constant Interfaces.C.int :=
      (if activation_mode = Guiyom.No_Activate then SW_SHOWNA else SW_SHOW);
  begin
    if Guiyom.Window_Control.Control_Revision'Pos(input_revision) /= 0 then
      raise Program_Error with "backend does not support anchored input admission";
    end if;
    self.prepare_transient_for (handle, parent_handle);
    if self.snapshot_resource (handle, snapshot) and then
       snapshot.native_handle /= NULL_HWND
    then
      if show_window (snapshot.native_handle, command) /= 0 then
        null;
      end if;
    end if;
  end show_window;

  overriding procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
  begin
    if self.snapshot_resource (handle, snapshot) and then
       snapshot.native_handle /= NULL_HWND
    then
      if set_window_pos
           (snapshot.native_handle,
            NULL_HWND,
            0, 0, 0, 0,
            SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE) = 0
      then
        declare
          error : constant DWORD := get_last_error;
        begin
          raise Native_Window_Error with
            "SetWindowPos restack failed, error" & DWORD'image (error);
        end;
      end if;
    end if;
  end restack_window;

  overriding procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
  begin
    if self.snapshot_resource (handle, snapshot) and then
       snapshot.native_handle /= NULL_HWND
    then
      if show_window (snapshot.native_handle, SW_HIDE) /= 0 then
        null;
      end if;
    end if;
  end hide_window;

  overriding procedure move_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
  begin
    if not self.snapshot_resource (handle, snapshot) or else
       snapshot.native_handle = NULL_HWND
    then
      raise Program_Error with
        "Guiyom.Display.Windows: position request requires a native window";
    end if;

    declare
      native_x : constant Interfaces.C.int := to_native_window_coordinate (x);
      native_y : constant Interfaces.C.int := to_native_window_coordinate (y);
    begin
      if set_window_pos
           (snapshot.native_handle, NULL_HWND,
            native_x, native_y, 0, 0,
            SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE) = 0
      then
        declare
          error : constant DWORD := get_last_error;
        begin
          raise Native_Window_Error with
            "SetWindowPos position request failed, error" & DWORD'image (error);
        end;
      end if;
    end;
  end move_window;

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0)
  is
    pragma unreferenced (timestamp);
    snapshot : Guiyom.Display.Resource_Snapshot;
  begin
    if not self.snapshot_resource (handle, snapshot) or else
       snapshot.native_handle = NULL_HWND
    then
      raise Program_Error with
        "Guiyom.Display.Windows: active-focus request requires a native window";
    end if;

    if set_foreground_window (snapshot.native_handle) = 0 then
      declare
        error : constant DWORD := get_last_error;
      begin
        raise Native_Window_Error with
          "SetForegroundWindow failed, error" & DWORD'image (error);
      end;
    end if;

    declare
      previous_focus : constant HWND := set_focus (snapshot.native_handle);
      pragma unreferenced (previous_focus);
    begin
      if get_focus /= snapshot.native_handle then
        raise Native_Window_Error with
          "SetFocus did not establish keyboard focus";
      end if;
    end;
  end request_active_focus;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address)
  is
    pragma unreferenced (self, device_context);
  begin
    if native_handle /= NULL_HWND and then
       destroy_window (native_handle) = 0
    then
      declare
        error : constant DWORD := get_last_error;
      begin
        raise Native_Window_Error with
          "DestroyWindow failed, error" & DWORD'image (error);
      end;
    end if;
  end destroy_native_window;

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index)
  is
    lease  : Guiyom.Display.Resource_Lease;
    frame  : Guiyom.Display.Resource_Frame_Snapshot;
    window_handle : HWND;
    bmi    : aliased Bitmap_Info;
    window_dc      : HDC;
    ret    : Interfaces.C.int;
    pragma unreferenced (ret);
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;

    begin
      frame         :=
        Guiyom.Display.snapshot_present_frame (lease, buffer_idx);
      window_handle := Guiyom.Display.native_handle (lease);

      if frame.valid and then window_handle /= NULL_HWND then
        window_dc               := get_dc (window_handle);
        bmi.bmi_header.bi_size  := Bitmap_Info_Header'size / 8;
        bmi.bmi_header.bi_width :=
          Interfaces.C.long(frame.width);
        bmi.bmi_header.bi_height        :=
          -Interfaces.C.long(frame.height);
        bmi.bmi_header.bi_planes        := 1;
        bmi.bmi_header.bi_bit_count     := 32;
        bmi.bmi_header.bi_compression   := 0;

        ret := set_di_bits_to_device
                 (device_context => window_dc,
                  x_dest       => 0, y_dest => 0,
                  w            => DWORD(frame.width),
                  h            => DWORD(frame.height),
                  x_src        => 0, y_src  => 0,
                  u_start_scan => 0,
                  c_scan_lines => UINT(frame.height),
                  lpv_bits     => frame.pixels,
                  lpbmi        => bmi'access,
                  fu_color_use => 0);

        ret := release_dc (window_handle, window_dc);
      end if;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;

    Guiyom.Display.release (lease);

    if self.has_deferred_resources then
      self.cleanup_deferred_resources;
    end if;
  end present;

  overriding function get_fd (self : Context) return Clair.IO.Descriptor is
  begin
    return Clair.IO.INVALID_DESCRIPTOR;
  end get_fd;

  overriding procedure rearm_native_event_ingress
    (self : in out Context) is
  begin
    if self.native_event_delivery_pending and then
       not self.shutdown_requested
    then
      self.send_wake_up_signal;
    end if;
  end rearm_native_event_ingress;

  overriding procedure request_shutdown (self : in out Context) is
  begin
    self.shutdown_requested := True;
  end request_shutdown;

  overriding function get_backend_crash_count (self : Context) return Natural is
  begin
    return self.backend_task_crash_count;
  end get_backend_crash_count;

end Guiyom.Display.Windows;
