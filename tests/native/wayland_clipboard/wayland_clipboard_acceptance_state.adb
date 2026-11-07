-- ============================================================================
-- wayland_clipboard_acceptance_state.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System.Address_To_Access_Conversions;

package body Wayland_Clipboard_Acceptance_State is

  use type Guiyom.Events.Event_Source;

  package Probe_Conversions is new System.Address_To_Access_Conversions (Probe);
  use type Probe_Conversions.Object_Pointer;

  protected body Probe is
    procedure reset is
    begin
      changes        := 0;
      client_presses := 0;
      completions    := 0;
      result      := Guiyom.Clipboard.Completion_External_Failure;
      text_value  := US.Null_Unbounded_String;
    end reset;

    procedure note_completion
      (result : Guiyom.Clipboard.Completion_Result;
       text   : String) is
    begin
      completions := completions + 1;
      Probe.result := result;
      text_value := US.To_Unbounded_String (text);
    end note_completion;

    procedure note_changed is
    begin
      changes := changes + 1;
    end note_changed;

    procedure note_client_press is
    begin
      client_presses := client_presses + 1;
    end note_client_press;

    function changed_count return Natural is (changes);
    function client_press_count return Natural is (client_presses);
    function completion_count return Natural is (completions);

    function completion_result
    return Guiyom.Clipboard.Completion_Result is (result);

    function completion_text_length return Natural is
      (US.Length (text_value));

    function text_equals (text : String) return Boolean is
      (US.To_String (text_value) = text);
  end Probe;

  procedure on_completion
    (result    : Guiyom.Clipboard.Completion_Result;
     text      : String;
     user_data : System.Address)
  is
    state : constant Probe_Conversions.Object_Pointer :=
      Probe_Conversions.To_Pointer (user_data);
  begin
    if state /= null then
      state.note_completion (result, text);
    end if;
  end on_completion;

  function on_client_press
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (sender);
    state : constant Probe_Conversions.Object_Pointer :=
      Probe_Conversions.To_Pointer (user_data);
  begin
    if state /= null and then ev.source = Guiyom.Events.Native_Input then
      state.note_client_press;
    end if;
    return False;
  end on_client_press;

  procedure on_changed (user_data : System.Address) is
    state : constant Probe_Conversions.Object_Pointer :=
      Probe_Conversions.To_Pointer (user_data);
  begin
    if state /= null then
      state.note_changed;
    end if;
  end on_changed;

end Wayland_Clipboard_Acceptance_State;
