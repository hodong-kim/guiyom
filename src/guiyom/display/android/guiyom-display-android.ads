-- guiyom-display-android.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with System;
with Clair.IO;

package Guiyom.Display.Android is

  use type System.Address;

  type Context;
  type Context_Access is access all Context;
  -- Native callbacks recover the original Ada Context through System.Address.
  -- Keep optimized builds from assuming incompatible aliasing.
  pragma No_Strict_Aliasing (Context_Access);

  -- GUI Event Loop
  task type Backend_Task (parent : access Context) is
    entry start;
    entry stop;
  end Backend_Task;
  type Backend_Task_Access is access all Backend_Task;

  type Context is new Guiyom.Display.Context with record
    backend_task       : Backend_Task_Access := null;
    shutdown_requested : Boolean := False;
    pragma atomic (shutdown_requested);


    main_window_handle : Guiyom.Window_Handle
                       := Guiyom.NULL_WINDOW_HANDLE;
    native_c_ctx       : System.Address := System.NULL_ADDRESS;
  end record;

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation;

  overriding procedure startup_backend (self : in out Context);
  overriding procedure shutdown_backend (self : in out Context);

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome;

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                     := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0);

  overriding procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle) is null;

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0);

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index);

  overriding function get_fd (self : Context) return Clair.IO.Descriptor;

  overriding procedure dispatch_events  (self : in out Context) is null;
  overriding procedure request_shutdown (self : in out Context);
  overriding procedure sever_connection (self : in out Context) is null;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address);

end Guiyom.Display.Android;
