-- ============================================================================
-- ts09s_input_witness.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- TS-09s native-input lineage acceptance: no package-level mutable state.
with System.Address_To_Access_Conversions;

package body TS09S_Input_Witness is
  package Count_Access is new System.Address_To_Access_Conversions (Counts);
  use type Count_Access.Object_Pointer;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Events.Event_Source;
  use type Guiyom.Events.Mouse_Button_Kind;

  function observe
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced (sender);
    value : constant Count_Access.Object_Pointer :=
      Count_Access.To_Pointer (user_data);
  begin
    if value = null then
      raise Program_Error with "TS09s: missing callback count owner";
    end if;
    if ev.kind = Guiyom.Events.Mouse_Button_Press and then
       ev.source = Guiyom.Events.Native_Input
    then
      value.native_button_presses := value.native_button_presses + 1;
      if ev.button.which = Guiyom.Events.Right then
        value.replacement_right_presses :=
          value.replacement_right_presses + 1;
      end if;
    elsif ev.kind = Guiyom.Events.Input_Reset then
      value.input_resets := value.input_resets + 1;
    end if;
    return False;
  end observe;
end TS09S_Input_Witness;
