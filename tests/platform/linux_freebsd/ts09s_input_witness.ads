-- ============================================================================
-- ts09s_input_witness.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- TS-09s native-input lineage acceptance: callback state is caller-owned.
with Guiyom.Widget;
with Guiyom.Events;
with System;

package TS09S_Input_Witness is
  type Counts is record
    native_button_presses : Natural := 0;
    replacement_right_presses : Natural := 0;
    input_resets : Natural := 0;
  end record;

  function observe
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;
end TS09S_Input_Witness;
