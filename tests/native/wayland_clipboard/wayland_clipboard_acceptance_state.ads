-- ============================================================================
-- wayland_clipboard_acceptance_state.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Guiyom.Events;
with Guiyom.Clipboard;
with Guiyom.Widget;
with System;

package Wayland_Clipboard_Acceptance_State is

  package US renames Ada.Strings.Unbounded;

  protected type Probe is
    procedure reset;
    procedure note_completion
      (result : Guiyom.Clipboard.Completion_Result;
       text   : String);
    procedure note_changed;
    procedure note_client_press;
    function changed_count return Natural;
    function client_press_count return Natural;
    function completion_count return Natural;
    function completion_result
    return Guiyom.Clipboard.Completion_Result;
    function completion_text_length return Natural;
    function text_equals (text : String) return Boolean;
  private
    changes        : Natural := 0;
    client_presses : Natural := 0;
    completions    : Natural := 0;
    result      : Guiyom.Clipboard.Completion_Result :=
      Guiyom.Clipboard.Completion_External_Failure;
    text_value  : US.Unbounded_String;
  end Probe;

  procedure on_completion
    (result    : Guiyom.Clipboard.Completion_Result;
     text      : String;
     user_data : System.Address);

  procedure on_changed (user_data : System.Address);

  function on_client_press
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;

end Wayland_Clipboard_Acceptance_State;
