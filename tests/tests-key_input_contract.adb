-- ============================================================================
-- tests-key_input_contract.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Cim;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Widget.Text_Field.Tester;
with Interfaces;
with System;

package body Tests.Key_Input_Contract is

  use type Guiyom.Events.Input_Model_Id;
  use type Guiyom.Events.Input_Model_Value;
  use type Guiyom.Events.Observation_Coverage;
  use type Guiyom.Events.Standard_Key;
  use type Guiyom.Events.Standard_Modifier_Mask;
  use type Cim.CimInputModelId;
  use type Cim.CimInputModelValue;
  use type Cim.CimKeyEventType;
  use type Cim.CimModifierStatePosition;
  use type Cim.CimObservationCoverage;
  use type Cim.CimStandardKey;
  use type Cim.CimStandardModifierMask;
  use type Interfaces.Unsigned_64;

  procedure test_bounded_representation
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Events.Input_Model_Id'size,
       64,
       "Input model identities must remain 64-bit values.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Events.Input_Model_Value'size,
       64,
       "Input model values must remain 64-bit values.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Events.Standard_Modifier_Mask'size,
       32,
       "Standard modifier masks must remain 32-bit values.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Events.Key_Event'size / System.Storage_Unit,
       88,
       "Canonical key transitions must remain an 88-byte bounded value.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Events.Mouse_Button_Event'size / System.Storage_Unit, 64,
       "Button modifier observations must remain a 64-byte fixed value.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Events.Event'size / System.Storage_Unit,
       152,
       "Event stays fixed at 152 bytes including qualified Surface admission receipts.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Events.Standard_Key'size,
       32,
       "Standard key projection must remain a 32-bit C-compatible enum.");

  end test_bounded_representation;

  procedure test_model_observation_invariants
    (reporter : in out Clair.Test.Reporter.Context)
  is
    source : Guiyom.Events.Source_Key_Observation := (others => <>);
    logical : Guiyom.Events.Logical_Key_Observation := (others => <>);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_valid (source),
       "An unavailable source observation must be canonical zero state.");

    source.value := 1;
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Events.is_valid (source),
       "Source values require a nonzero schema identity.");

    source.model_id := Guiyom.Events.X11_SOURCE_KEY_MODEL_V1;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_valid (source),
       "A model-qualified source value must be valid.");

    logical.standard := Guiyom.Events.Standard_Tab;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_valid (logical),
       "Standard-only logical projection may omit a native model.");

    logical.model_id := Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1;
    logical.value    := 16#FF09#;
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Events.is_valid (logical),
       "A native logical model must declare non-Unavailable coverage.");

    logical.coverage := Guiyom.Events.Complete;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_valid (logical),
       "A covered model-qualified logical observation must be valid.");
  end test_model_observation_invariants;

  procedure test_modifier_invariants
    (reporter : in out Clair.Test.Reporter.Context)
  is
    valid : constant Guiyom.Events.Modifier_Observation :=
      (standard_known  =>
         Guiyom.Events.STANDARD_MOD_SHIFT or Guiyom.Events.STANDARD_MOD_CTRL,
       standard_active => Guiyom.Events.STANDARD_MOD_SHIFT,
       model_id        => Guiyom.Events.X11_CORE_MODIFIER_MODEL_V1,
       model_known     => 16#FF#,
       model_active    => 16#05#,
       model_coverage  => Guiyom.Events.Complete,
       state_position  => Guiyom.Events.Before_Transition);
    unknown_standard : Guiyom.Events.Modifier_Observation := valid;
    unknown_model    : Guiyom.Events.Modifier_Observation := valid;
    empty_model      : Guiyom.Events.Modifier_Observation := valid;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_valid (valid),
       "Known/active modifier subsets must be accepted.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_standard_modifier_active
         (valid, Guiyom.Events.STANDARD_MOD_SHIFT),
       "A known active Standard modifier must be observable.");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Events.is_standard_modifier_active
         (valid, Guiyom.Events.STANDARD_MOD_ALT),
       "An unknown Standard modifier must not be reported active.");

    unknown_standard.standard_active := Guiyom.Events.STANDARD_MOD_ALT;
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Events.is_valid (unknown_standard),
       "Standard active bits outside standard_known must be rejected.");

    unknown_model.model_active := 16#100#;
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Events.is_valid (unknown_model),
       "Model active bits outside model_known must be rejected.");

    empty_model.model_id := Guiyom.Events.NO_INPUT_MODEL;
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Events.is_valid (empty_model),
       "Unavailable model identity must not retain model-specific state.");
  end test_modifier_invariants;

  procedure test_standard_projection_and_cancel_payload
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Cancel,
       key  =>
         (source_key  =>
            (model_id => Guiyom.Events.X11_SOURCE_KEY_MODEL_V1,
             value    => 38),
          logical_key =>
            (standard => Guiyom.Events.Standard_Enter,
             model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
             value    => 16#FF0D#,
             coverage => Guiyom.Events.Complete),
          modifiers   => (others => <>)),
       others => <>);
    compatibility : constant Guiyom.Events.Key_Event :=
      (source_key  => (others => <>),
       logical_key =>
         (standard => Guiyom.Events.No_Standard_Key,
          model_id => Guiyom.Events.WIN32_CHARACTER_COMPAT_MODEL_V1,
          value    => 65,
          coverage => Guiyom.Events.Partial),
       modifiers   => (others => <>));
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_standard_key
         (event.key, Guiyom.Events.Standard_Enter),
       "Key_Cancel must preserve the same Standard projection as a " &
       "transition.");

    Clair.Test.Assertions.assert_true
      (reporter,
       event.key.source_key.model_id =
         Guiyom.Events.X11_SOURCE_KEY_MODEL_V1 and then
       event.key.source_key.value = 38 and then
       event.key.logical_key.model_id =
         Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
       "Key_Cancel must preserve model-qualified source and logical facts.");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Events.is_standard_key
         (compatibility, Guiyom.Events.Standard_Enter),
       "Temporary character compatibility must not invent a Standard key.");
  end test_standard_projection_and_cancel_payload;

  procedure test_cim_key_boundary_mapping
    (reporter : in out Clair.Test.Reporter.Context)
  is
    evdev_key : constant Guiyom.Events.Key_Event :=
      (source_key =>
         (model_id => Guiyom.Events.EVDEV_SOURCE_KEY_MODEL_V1,
          value    => 30),
       logical_key =>
         (standard => Guiyom.Events.No_Standard_Key,
          model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
          value    => Character'pos ('a'),
          coverage => Guiyom.Events.Complete),
       modifiers =>
         (standard_known =>
            Guiyom.Events.STANDARD_MOD_SHIFT or
            Guiyom.Events.STANDARD_MOD_CTRL,
          standard_active => Guiyom.Events.STANDARD_MOD_SHIFT,
          model_id        => Guiyom.Events.XKB_MODIFIER_MODEL_V1,
          model_known     => 16#FF#,
          model_active    => 16#01#,
          model_coverage  => Guiyom.Events.Partial,
          state_position  => Guiyom.Events.Before_Transition));
    win32_key : constant Guiyom.Events.Key_Event :=
      (source_key =>
         (model_id => Guiyom.Events.WIN32_SOURCE_KEY_MODEL_V1,
          value    => 16#001C_000D#),
       logical_key =>
         (standard => Guiyom.Events.Standard_Enter,
          model_id => Guiyom.Events.WIN32_LOGICAL_KEY_MODEL_V1,
          value    => 16#0D#,
          coverage => Guiyom.Events.Complete),
       modifiers =>
         (standard_known  => Guiyom.Events.STANDARD_MOD_ALL,
          standard_active => Guiyom.Events.STANDARD_MOD_CTRL,
          model_id        => Guiyom.Events.WIN32_MODIFIER_MODEL_V1,
          model_known     => 16#07#,
          model_active    => 16#02#,
          model_coverage  => Guiyom.Events.Partial,
          state_position  => Guiyom.Events.Before_Transition));
    unknown_key : constant Guiyom.Events.Key_Event :=
      (source_key =>
         (model_id => Guiyom.Events.Input_Model_Id(99),
          value    => 123),
       logical_key =>
         (standard => Guiyom.Events.Standard_Tab,
          model_id => Guiyom.Events.Input_Model_Id(99),
          value    => 456,
          coverage => Guiyom.Events.Complete),
       modifiers =>
         (standard_known  => Guiyom.Events.STANDARD_MOD_ALT,
          standard_active => Guiyom.Events.STANDARD_MOD_ALT,
          model_id        => Guiyom.Events.Input_Model_Id(99),
          model_known     => 1,
          model_active    => 1,
          model_coverage  => Guiyom.Events.Partial,
          state_position  => Guiyom.Events.After_Transition));
    evdev : constant Cim.CimKeyEvent :=
      Guiyom.Widget.Text_Field.Tester.build_cim_key_event_for_test
        (Cim.CIM_KEY_EVENT_PRESS, evdev_key);
    win32 : constant Cim.CimKeyEvent :=
      Guiyom.Widget.Text_Field.Tester.build_cim_key_event_for_test
        (Cim.CIM_KEY_EVENT_RELEASE, win32_key);
    unknown : constant Cim.CimKeyEvent :=
      Guiyom.Widget.Text_Field.Tester.build_cim_key_event_for_test
        (Cim.CIM_KEY_EVENT_PRESS, unknown_key);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       evdev.event_type = Cim.CIM_KEY_EVENT_PRESS and then
       evdev.source_key.model_id =
         Cim.CIM_INPUT_MODEL_EVDEV_SOURCE_KEY_V1 and then
       evdev.source_key.value = 30 and then
       evdev.logical_key.model_id =
         Cim.CIM_INPUT_MODEL_XKB_LOGICAL_KEY_V1 and then
       evdev.logical_key.value = Character'pos ('a') and then
       evdev.logical_key.coverage = Cim.CIM_OBSERVATION_COMPLETE and then
       evdev.modifiers.standard_known =
         (Cim.CIM_STANDARD_MOD_SHIFT or Cim.CIM_STANDARD_MOD_CTRL) and then
       evdev.modifiers.standard_active = Cim.CIM_STANDARD_MOD_SHIFT and then
       evdev.modifiers.model_id = Cim.CIM_INPUT_MODEL_XKB_MODIFIER_V1 and then
       evdev.modifiers.model_known = 16#FF# and then
       evdev.modifiers.model_active = 16#01# and then
       evdev.modifiers.model_coverage = Cim.CIM_OBSERVATION_PARTIAL and then
       evdev.modifiers.state_position = Cim.CIM_MODIFIER_BEFORE_TRANSITION,
       "evdev/XKB facts must cross the Cim 3 boundary without legacy loss.");

    Clair.Test.Assertions.assert_true
      (reporter,
       win32.event_type = Cim.CIM_KEY_EVENT_RELEASE and then
       win32.source_key.model_id = Cim.CIM_INPUT_MODEL_NONE and then
       win32.source_key.value = 0 and then
       win32.logical_key.standard = Cim.CIM_STANDARD_KEY_ENTER and then
       win32.logical_key.model_id = Cim.CIM_INPUT_MODEL_NONE and then
       win32.logical_key.value = 0 and then
       win32.logical_key.coverage = Cim.CIM_OBSERVATION_UNAVAILABLE and then
       win32.modifiers.model_id = Cim.CIM_INPUT_MODEL_NONE and then
       win32.modifiers.model_known = 0 and then
       win32.modifiers.model_active = 0 and then
       win32.modifiers.model_coverage = Cim.CIM_OBSERVATION_UNAVAILABLE and then
       win32.modifiers.standard_active = Cim.CIM_STANDARD_MOD_CTRL and then
       win32.modifiers.state_position = Cim.CIM_MODIFIER_BEFORE_TRANSITION,
       "Guiyom-only Win32 model facts must fail closed at the Cim boundary " &
       "while Standard facts survive.");

    Clair.Test.Assertions.assert_true
      (reporter,
       unknown.source_key.model_id = Cim.CIM_INPUT_MODEL_NONE and then
       unknown.source_key.value = 0 and then
       unknown.logical_key.standard = Cim.CIM_STANDARD_KEY_TAB and then
       unknown.logical_key.model_id = Cim.CIM_INPUT_MODEL_NONE and then
       unknown.logical_key.value = 0 and then
       unknown.logical_key.coverage = Cim.CIM_OBSERVATION_UNAVAILABLE and then
       unknown.modifiers.standard_known = Cim.CIM_STANDARD_MOD_ALT and then
       unknown.modifiers.standard_active = Cim.CIM_STANDARD_MOD_ALT and then
       unknown.modifiers.model_id = Cim.CIM_INPUT_MODEL_NONE and then
       unknown.modifiers.model_known = 0 and then
       unknown.modifiers.model_active = 0 and then
       unknown.modifiers.model_coverage =
         Cim.CIM_OBSERVATION_UNAVAILABLE and then
       unknown.modifiers.state_position = Cim.CIM_MODIFIER_AFTER_TRANSITION,
       "Unknown model IDs must fail closed while Standard facts survive.");
  end test_cim_key_boundary_mapping;

  procedure test_model_identities_are_stable
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(Guiyom.Events.X11_SOURCE_KEY_MODEL_V1), 1,
       "X11 source-key schema identity changed.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1), 2,
       "XKB logical-key schema identity changed.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(Guiyom.Events.EVDEV_SOURCE_KEY_MODEL_V1), 4,
       "evdev source-key schema identity changed.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(Guiyom.Events.WIN32_SOURCE_KEY_MODEL_V1), 6,
       "Win32 source-key schema identity changed.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(Guiyom.Events.WIN32_CHARACTER_COMPAT_MODEL_V1), 9,
       "Win32 temporary character schema identity changed.");
  end test_model_identities_are_stable;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Canonical key input remains bounded",
       test_bounded_representation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Model observations require explicit schema coverage",
       test_model_observation_invariants'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Modifier observations enforce known active subsets",
       test_modifier_invariants'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Standard projection and Key_Cancel preserve key facts",
       test_standard_projection_and_cancel_payload'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Guiyom maps exact key facts into the Cim 3 boundary",
       test_cim_key_boundary_mapping'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Input model schema identities remain stable",
       test_model_identities_are_stable'access);
  end run;

end Tests.Key_Input_Contract;
