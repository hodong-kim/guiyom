-- ============================================================================
-- tests-xcb_key_input_contract.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Test.Assertions;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Display.XCB.Tester;
with Guiyom.Events;
with Interfaces;
with Interfaces.C;
with System;

package body Tests.XCB_Key_Input_Contract is

  use type Interfaces.C.size_t;

  function c_sizeof_xkb_per_client_cookie return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_xkb_per_client_flags_cookie";

  function c_sizeof_xkb_per_client_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_xkb_per_client_flags_reply";

  function c_sizeof_xkb_get_state_cookie return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_xkb_get_state_cookie";

  function c_sizeof_xkb_get_state_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_xkb_get_state_reply";

  function c_sizeof_query_keymap_cookie return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_query_keymap_cookie";

  function c_sizeof_query_keymap_reply return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_query_keymap_reply";

  function c_sizeof_xkb_state_notify return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_xcb_abi_sizeof_xkb_state_notify_event";

  procedure test_xkb_binding_sizes
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure assert_size
      (name     : String;
       ada_bits : Natural;
       c_bytes  : Interfaces.C.size_t)
    is
      ada_bytes : constant Interfaces.C.size_t :=
        Interfaces.C.size_t(ada_bits / System.Storage_Unit);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         ada_bytes = c_bytes,
         name & " Ada/C object size mismatch.");
    end assert_size;
  begin
    assert_size
      ("xcb_xkb_per_client_flags_cookie_t",
       Guiyom.Display.XCB.Tester.xkb_per_client_cookie_object_size_for_test,
       c_sizeof_xkb_per_client_cookie);
    assert_size
      ("xcb_xkb_per_client_flags_reply_t",
       Guiyom.Display.XCB.Tester.xkb_per_client_reply_object_size_for_test,
       c_sizeof_xkb_per_client_reply);
    assert_size
      ("xcb_xkb_get_state_cookie_t",
       Guiyom.Display.XCB.Tester.xkb_get_state_cookie_object_size_for_test,
       c_sizeof_xkb_get_state_cookie);
    assert_size
      ("xcb_xkb_get_state_reply_t",
       Guiyom.Display.XCB.Tester.xkb_get_state_reply_object_size_for_test,
       c_sizeof_xkb_get_state_reply);
    assert_size
      ("xcb_query_keymap_cookie_t",
       Guiyom.Display.XCB.Tester.query_keymap_cookie_object_size_for_test,
       c_sizeof_query_keymap_cookie);
    assert_size
      ("xcb_query_keymap_reply_t",
       Guiyom.Display.XCB.Tester.query_keymap_reply_object_size_for_test,
       c_sizeof_query_keymap_reply);
    assert_size
      ("xcb_xkb_state_notify_event_t",
       Guiyom.Display.XCB.Tester.xkb_state_notify_object_size_for_test,
       c_sizeof_xkb_state_notify);
  end test_xkb_binding_sizes;

  procedure test_synthetic_repeat_pair_detection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    function matches
      (release_xid    : Interfaces.C.unsigned;
       release_detail : Interfaces.C.unsigned_char;
       release_time   : Interfaces.C.unsigned;
       press_xid      : Interfaces.C.unsigned;
       press_detail   : Interfaces.C.unsigned_char;
       press_time     : Interfaces.C.unsigned) return Boolean
      renames
        Guiyom.Display.XCB.Tester.is_synthetic_autorepeat_pair_for_test;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       matches (17, 38, 900, 17, 38, 900),
       "Classic X11 repeat Release/Press pair must be recognized.");

    Clair.Test.Assertions.assert_false
      (reporter,
       matches (17, 38, 900, 18, 38, 900),
       "Different target windows must not collapse into one repeat pair.");

    Clair.Test.Assertions.assert_false
      (reporter,
       matches (17, 38, 900, 17, 39, 900),
       "Different keycodes must preserve the pending physical release.");

    Clair.Test.Assertions.assert_false
      (reporter,
       matches (17, 38, 900, 17, 38, 901),
       "Different timestamps must preserve the pending physical release.");
  end test_synthetic_repeat_pair_detection;

  procedure test_logical_projection_requires_group_authority
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Events.Input_Model_Id;
    use type Guiyom.Events.Observation_Coverage;
    use type Guiyom.Events.Standard_Key;

    unavailable : constant Guiyom.Events.Logical_Key_Observation :=
      Guiyom.Display.XCB.Tester.logical_key_observation_for_test
        (xkb_available => False, group_known => False, keysym => 16#FFEA#);
    partial : constant Guiyom.Events.Logical_Key_Observation :=
      Guiyom.Display.XCB.Tester.logical_key_observation_for_test
        (xkb_available => True, group_known => False, keysym => 16#FFEA#);
    complete : constant Guiyom.Events.Logical_Key_Observation :=
      Guiyom.Display.XCB.Tester.logical_key_observation_for_test
        (xkb_available => True, group_known => True, keysym => 16#FFEA#);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_valid (unavailable) and then
       unavailable.model_id = Guiyom.Events.NO_INPUT_MODEL and then
       unavailable.coverage = Guiyom.Events.Unavailable,
       "Missing XKB state must publish a valid unavailable observation.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_valid (partial) and then
       partial.model_id = Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1 and then
       partial.coverage = Guiyom.Events.Partial and then
       partial.standard = Guiyom.Events.No_Standard_Key,
       "Unknown XKB group must not publish a Standard logical projection.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_valid (complete) and then
       complete.coverage = Guiyom.Events.Complete and then
       complete.standard = Guiyom.Events.Standard_Alt,
       "Known XKB group may publish the exact Standard logical projection.");
  end test_logical_projection_requires_group_authority;

  procedure test_semantic_alt_projection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Events.Standard_Modifier_Mask;
    use type Interfaces.Unsigned_64;

    unknown_alt : constant Guiyom.Events.Modifier_Observation :=
      Guiyom.Display.XCB.Tester.modifier_observation_for_test
        (raw_state => 16#08#, alt_known => False, alt_active => False);
    exact_alt : constant Guiyom.Events.Modifier_Observation :=
      Guiyom.Display.XCB.Tester.modifier_observation_for_test
        (raw_state => 16#08#, alt_known => True, alt_active => True);
    exact_inactive : constant Guiyom.Events.Modifier_Observation :=
      Guiyom.Display.XCB.Tester.modifier_observation_for_test
        (raw_state => 16#08#, alt_known => True, alt_active => False);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       (unknown_alt.standard_known and Guiyom.Events.STANDARD_MOD_ALT) = 0,
       "X11 Mod1 alone must not make Standard Alt known.");
    Clair.Test.Assertions.assert_true
      (reporter,
       unknown_alt.model_active = 16#08#,
       "X11 Mod1 must remain losslessly visible as model-specific state.");

    Clair.Test.Assertions.assert_true
      (reporter,
       (exact_alt.standard_known and Guiyom.Events.STANDARD_MOD_ALT) /=
         0 and then
       (exact_alt.standard_active and Guiyom.Events.STANDARD_MOD_ALT) /= 0,
       "Exact held Alt tracking must publish Standard Alt as active.");

    Clair.Test.Assertions.assert_true
      (reporter,
       (exact_inactive.standard_known and Guiyom.Events.STANDARD_MOD_ALT) /=
         0 and then
       (exact_inactive.standard_active and Guiyom.Events.STANDARD_MOD_ALT) =
         0 and then
       exact_inactive.model_active = 16#08#,
       "Overlapping Mod1 state must not force semantic Alt active.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.XCB.Tester.two_alt_keys_preserve_active_state_for_test
         (64, 108),
       "Releasing one Alt key must preserve another held Alt key.");
  end test_semantic_alt_projection;

  procedure test_reverse_tab_native_projection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Events.Input_Model_Id;
    use type Guiyom.Events.Input_Model_Value;
    use type Guiyom.Events.Observation_Coverage;
    use type Guiyom.Events.Standard_Key;
    use type Guiyom.Events.Standard_Modifier_Mask;
    logical : Guiyom.Events.Logical_Key_Observation;
    modifiers : constant Guiyom.Events.Modifier_Observation :=
      Guiyom.Display.XCB.Tester.modifier_observation_for_test
        (raw_state => 1, alt_known => False, alt_active => False);
    symbols : constant array (1 .. 2) of Interfaces.Unsigned_32 :=
      [16#FF09#, 16#FE20#];
  begin
    for symbol of symbols loop
      logical := Guiyom.Display.XCB.Tester.logical_key_observation_for_test
        (xkb_available => True, group_known => True, keysym => symbol);
      Clair.Test.Assertions.assert_true
        (reporter, logical.standard = Guiyom.Events.Standard_Tab and then
         logical.model_id = Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1 and then
         logical.value = Guiyom.Events.Input_Model_Value(symbol) and then
         logical.coverage = Guiyom.Events.Complete,
         "XCB Tab and ISO_Left_Tab share Standard_Tab without losing keysym.");
      logical := Guiyom.Display.XCB.Tester.logical_key_observation_for_test
        (xkb_available => True, group_known => False, keysym => symbol);
      Clair.Test.Assertions.assert_true
        (reporter, logical.standard = Guiyom.Events.No_Standard_Key and then
         logical.value = Guiyom.Events.Input_Model_Value(symbol) and then
         logical.coverage = Guiyom.Events.Partial,
         "Tab aliases do not invent missing XKB group authority.");
    end loop;
    logical := Guiyom.Display.XCB.Tester.logical_key_observation_for_test
      (xkb_available => False, group_known => True, keysym => 16#FE20#);
    Clair.Test.Assertions.assert_true
      (reporter, logical.standard = Guiyom.Events.No_Standard_Key and then
       logical.coverage = Guiyom.Events.Unavailable and then
       logical.model_id = Guiyom.Events.NO_INPUT_MODEL,
       "Tab alias mapping cannot invent an unavailable XKB observation.");
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Events.is_standard_modifier_active
         (modifiers, Guiyom.Events.STANDARD_MOD_SHIFT) and then
       (modifiers.standard_known and Guiyom.Events.STANDARD_MOD_ALT) = 0,
       "Reverse traversal uses observed Shift, without inventing modifiers.");
  end test_reverse_tab_native_projection;

  procedure test_native_tab_window_direction
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    left, middle, right : Guiyom.Widget.Widget_Access;
    event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       source => Guiyom.Events.Native_Input, others => <>);
    focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);

    procedure dispatch (symbol : Interfaces.Unsigned_32; shift : Boolean) is
    begin
      event.key.logical_key :=
        Guiyom.Display.XCB.Tester.logical_key_observation_for_test
          (xkb_available => True, group_known => True, keysym => symbol);
      event.key.modifiers :=
        Guiyom.Display.XCB.Tester.modifier_observation_for_test
          (raw_state => (if shift then 1 else 0),
           alt_known => False, alt_active => False);
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Key_Press, event'access);
    end dispatch;

    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 240, height => 160),
       "Native Tab direction");
    left := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Left"));
    middle := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Expander.create ("Compatibility options"));
    right := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Right"));
    window.add_child (left);
    window.add_child (middle);
    window.add_child (right);
    window.set_visible (True);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Focus_In, focus_in'access);
    for attempt in 1 .. 3 loop
      window.request_widget_focus (middle);
      dispatch (16#FE20#, True);
      Clair.Test.Assertions.assert_true
        (reporter, left.is_focused and then left.is_focus_visible and then
         not middle.is_focused and then not right.is_focused,
         "Native ISO_Left_Tab with Shift traverses middle to previous.");
      window.request_widget_focus (middle);
      dispatch (16#FF09#, False);
      Clair.Test.Assertions.assert_true
        (reporter, right.is_focused and then right.is_focus_visible and then
         not middle.is_focused and then not left.is_focused,
         "Native ordinary Tab traverses middle to next.");
    end loop;
    window.request_widget_focus (middle);
    event.text_service_consumed := True;
    dispatch (16#FE20#, True);
    Clair.Test.Assertions.assert_true
      (reporter, middle.is_focused,
       "Consumed native reverse Tab must not traverse.");
    cleanup;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin cleanup;
        exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_native_tab_window_direction;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Native reverse Tab selects previous Window control",
       test_native_tab_window_direction'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Native Tab aliases preserve XKB authority",
       test_reverse_tab_native_projection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB-XKB handwritten ABI matches installed headers",
       test_xkb_binding_sizes'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB synthetic autorepeat pairing is exact and bounded",
       test_synthetic_repeat_pair_detection'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB logical projection requires synchronized group authority",
       test_logical_projection_requires_group_authority'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB Standard Alt projection requires exact held-key state",
       test_semantic_alt_projection'access);
  end run;

end Tests.XCB_Key_Input_Contract;
