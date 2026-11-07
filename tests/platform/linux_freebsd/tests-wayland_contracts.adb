-- ============================================================================
-- tests-wayland_contracts.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Display_Channels;
with Guiyom.Display_Commands;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Display.Clipboard;
with Guiyom.Display.Channel_Binding;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display_Commands.Channel.Tester;
with Guiyom.Display.Wayland;
with Guiyom.Display.Wayland.Tester;
with Guiyom.Events;
with Guiyom.Protocol.Clipboard;
with Guiyom.Raster_Allocation;
with Guiyom.Window_Control;
with Interfaces;
with Interfaces.C;
with System;

package body Tests.Wayland_Contracts is

  use type Clair.Status.Code;
  use type Interfaces.C.int;
  use type Interfaces.Integer_32;
  use type Interfaces.C.unsigned;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Events.Event_Source;
  use type Guiyom.Window_Handle;
  use type Guiyom.Coord;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display.Wayland.Clipboard_Action_Kind;

  function probe_key
    (key             : Interfaces.Unsigned_32;
     shift_active    : Interfaces.C.int;
     keyval          : access Interfaces.Unsigned_32;
     standard_known  : access Interfaces.Unsigned_32;
     standard_active : access Interfaces.Unsigned_32;
     model_known     : access Interfaces.Unsigned_64;
     model_active    : access Interfaces.Unsigned_64) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_probe_key_for_test";

  -- Exercise the existing production C-to-Ada callback without exposing a
  -- production-private key builder solely for tests.
  procedure publish_keyboard_key
    (ctx_ptr         : System.Address;
     handle          : Interfaces.Unsigned_64;
     pressed         : Interfaces.C.int;
     code            : Interfaces.Unsigned_32;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_32)
  with import, convention => c,
       external_name => "guiyom_wayland_on_keyboard_key";

  function probe_pointer_modifiers
    (context : System.Address;
     handle  : Interfaces.Unsigned_64;
     phase   : Interfaces.C.int;
     pressed : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_probe_pointer_modifiers_for_test";

  function probe_repeat
    (key        : Interfaces.Unsigned_32;
     rate       : Interfaces.C.int;
     delay_value : Interfaces.C.int;
     repeatable : access Interfaces.C.int;
     delay_ms   : access Interfaces.Unsigned_32;
     period_ms  : access Interfaces.Unsigned_32) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_probe_repeat_for_test";

  procedure clipboard_take_work_noop
    (owner          : System.Address;
     source_display : System.Address;
     work           : out Guiyom.Protocol.Clipboard.Work_Item;
     found          : out Boolean)
  is
    pragma unreferenced (owner, source_display);
  begin
    work  := (others => <>);
    found := False;
  end clipboard_take_work_noop;

  procedure clipboard_publish_completion_noop
    (owner          : System.Address;
     source_display : System.Address;
     item           : in out Guiyom.Protocol.Clipboard.Completion)
  is
    pragma unreferenced (owner, source_display, item);
  begin
    null;
  end clipboard_publish_completion_noop;

  procedure clipboard_publish_changed_noop
    (owner          : System.Address;
     source_display : System.Address)
  is
    pragma unreferenced (owner, source_display);
  begin
    null;
  end clipboard_publish_changed_noop;

  procedure test_size_control_partial_capabilities_and_mapping
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.Wayland.Context;
    capabilities : constant Guiyom.Display.Native_Window_Capabilities :=
      display.get_native_window_capabilities;
    snapshot : Guiyom.Window_Control.Size_Control_Snapshot :=
      (handle         => 16#0000_0001_0000_0001#,
       revision       => 1,
       requested_size => (present => False),
       limits         =>
         (horizontal =>
            (minimum => 800,
             maximum =>
               (kind  => Guiyom.Finite_Client_Maximum, value => 1_200)),
          vertical =>
            (minimum => 600,
             maximum =>
               (kind  => Guiyom.Finite_Client_Maximum, value => 900))),
       resizable    => True,
       fixed_anchor => (present => False));
    min_w : Interfaces.C.int;
    min_h : Interfaces.C.int;
    max_w : Interfaces.C.int;
    max_h : Interfaces.C.int;
    geo_min_w : Interfaces.C.int;
    geo_min_h : Interfaces.C.int;
    geo_max_w : Interfaces.C.int;
    geo_max_h : Interfaces.C.int;
    valid : Boolean;
    request_rejected : Boolean := False;
    position_rejected : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       not capabilities.absolute_position_request and then
       not capabilities.undecorated_creation and then
       not capabilities.non_activating_auxiliary_creation and then
       not capabilities.active_focus_request and then
       not capabilities.client_size_request and then
       capabilities.size_limits and then capabilities.resizable_control,
       "Wayland must expose only truthful xdg-shell Window capabilities.");

    begin
      display.move_window
        (Guiyom.Window_Handle(16#0000_0001_0000_0001#), -10, 20);
    exception
      when Program_Error =>
        position_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       position_rejected,
       "Wayland direct absolute-position calls must fail instead of silently succeeding.");

    Guiyom.Display.Wayland.Tester.resolve_size_control_for_test
      (snapshot, min_w, min_h, max_w, max_h);
    Clair.Test.Assertions.assert_true
      (reporter,
       min_w = 800 and then min_h = 600 and then
       max_w = 1_200 and then max_h = 900,
       "Resizable Wayland limits must preserve logical client dimensions.");

    Guiyom.Display.Wayland.Tester.size_limits_to_geometry_for_test
      (False, min_w, min_h, max_w, max_h,
       geo_min_w, geo_min_h, geo_max_w, geo_max_h, valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       valid and then geo_min_w = 800 and then geo_min_h = 600 and then
       geo_max_w = 1_200 and then geo_max_h = 900,
       "Server-side Wayland geometry must keep client limit dimensions.");

    Guiyom.Display.Wayland.Tester.size_limits_to_geometry_for_test
      (True, min_w, min_h, max_w, max_h,
       geo_min_w, geo_min_h, geo_max_w, geo_max_h, valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       valid and then geo_min_w = 812 and then geo_min_h = 634 and then
       geo_max_w = 1_212 and then geo_max_h = 934,
       "Client-side decoration must map client limits to window geometry.");

    snapshot.limits.horizontal.maximum :=
      (kind => Guiyom.Unbounded_Client_Maximum);
    snapshot.limits.vertical.maximum :=
      (kind => Guiyom.Unbounded_Client_Maximum);
    Guiyom.Display.Wayland.Tester.resolve_size_control_for_test
      (snapshot, min_w, min_h, max_w, max_h);
    Guiyom.Display.Wayland.Tester.size_limits_to_geometry_for_test
      (True, min_w, min_h, max_w, max_h,
       geo_min_w, geo_min_h, geo_max_w, geo_max_h, valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       valid and then geo_min_w = 812 and then geo_min_h = 634 and then
       geo_max_w = 0 and then geo_max_h = 0,
       "Unbounded xdg-shell maxima must remain zero through CSD mapping.");

    snapshot.limits := Guiyom.DEFAULT_CLIENT_SIZE_LIMITS;
    Guiyom.Display.Wayland.Tester.resolve_size_control_for_test
      (snapshot, min_w, min_h, max_w, max_h);
    Guiyom.Display.Wayland.Tester.size_limits_to_geometry_for_test
      (True, min_w, min_h, max_w, max_h,
       geo_min_w, geo_min_h, geo_max_w, geo_max_h, valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       valid and then geo_min_w = 0 and then geo_min_h = 0 and then
       geo_max_w = 0 and then geo_max_h = 0,
       "Cleared Wayland limits must remain fully unset with CSD enabled.");

    snapshot.resizable := False;
    snapshot.fixed_anchor :=
      (present => True, value => (width => 1_024, height => 768));
    Guiyom.Display.Wayland.Tester.resolve_size_control_for_test
      (snapshot, min_w, min_h, max_w, max_h);
    Guiyom.Display.Wayland.Tester.size_limits_to_geometry_for_test
      (True, min_w, min_h, max_w, max_h,
       geo_min_w, geo_min_h, geo_max_w, geo_max_h, valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       valid and then min_w = 1_024 and then min_h = 768 and then
       max_w = 1_024 and then max_h = 768 and then
       geo_min_w = 1_036 and then geo_min_h = 802 and then
       geo_max_w = 1_036 and then geo_max_h = 802,
       "Non-resizable Wayland Windows must publish one fixed min/max anchor.");

    snapshot.resizable := True;
    snapshot.fixed_anchor := (present => False);
    snapshot.requested_size :=
      (present  => True,
       value    => (width => 900, height => 700),
       revision => 1);
    begin
      Guiyom.Display.Wayland.Tester.resolve_size_control_for_test
        (snapshot, min_w, min_h, max_w, max_h);
    exception
      when Program_Error =>
        request_rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, request_rejected,
       "Wayland must reject ordinary exact client-size requests.");

    Guiyom.Display.Wayland.Tester.size_limits_to_geometry_for_test
      (True, Interfaces.C.int'last, 1, 0, 0,
       geo_min_w, geo_min_h, geo_max_w, geo_max_h, valid);
    Clair.Test.Assertions.assert_true
      (reporter, not valid,
       "Wayland CSD limit conversion must reject signed-32 overflow.");
  end test_size_control_partial_capabilities_and_mapping;

  procedure test_keyboard_xkb_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    keyval          : aliased Interfaces.Unsigned_32 := 0;
    standard_known  : aliased Interfaces.Unsigned_32 := 0;
    standard_active : aliased Interfaces.Unsigned_32 := 0;
    model_known     : aliased Interfaces.Unsigned_64 := 0;
    model_active    : aliased Interfaces.Unsigned_64 := 0;
    result          : Interfaces.C.int;
  begin
    result := probe_key
      (30, 0, keyval'access, standard_known'access, standard_active'access,
       model_known'access, model_active'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = 0 and then keyval = Character'pos ('a') and then
       standard_known = 16#03# and then standard_active = 0 and then
       model_known = 16#00FF# and then model_active = 0,
       "Wayland key 30 must translate through XKB keycode +8 without Shift.");

    result := probe_key
      (30, 1, keyval'access, standard_known'access, standard_active'access,
       model_known'access, model_active'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = 0 and then keyval = Character'pos ('A') and then
       standard_known = 16#03# and then standard_active = 16#01# and then
       model_known = 16#00FF# and then model_active = 16#01#,
       "Wayland XKB state must keep Shift as separate modifier authority.");
  end test_keyboard_xkb_contract;

  procedure test_shift_tab_native_projection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Events.Standard_Key;
    use type Guiyom.Events.Standard_Modifier_Mask;
    use type Guiyom.Events.Input_Model_Id;
    use type Guiyom.Events.Input_Model_Value;
    use type Guiyom.Events.Observation_Coverage;
    use type Guiyom.Events.Modifier_State_Position;

    keyval          : aliased Interfaces.Unsigned_32 := 0;
    standard_known  : aliased Interfaces.Unsigned_32 := 0;
    standard_active : aliased Interfaces.Unsigned_32 := 0;
    model_known     : aliased Interfaces.Unsigned_64 := 0;
    model_active    : aliased Interfaces.Unsigned_64 := 0;
    result          : Interfaces.C.int;
    event_queue : aliased Guiyom.Events.Queue.Context;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Wayland.Context;
    window : constant Guiyom.Window_Handle := 16#0000_0001_0000_0001#;
    event : Guiyom.Events.Event;
    status : Clair.Status.Code;
    found : Boolean := False;
    queue_ready : Boolean := False;

    procedure cleanup is
      ignored : Clair.Status.Code;
    begin
      if queue_ready then
        queue_ready := False;
        ignored := Guiyom.Events.Queue.finalize (event_queue);
      end if;
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind (display, channels'unchecked_access);
    status := Guiyom.Events.Queue.initialize (event_queue, capacity => 2);
    queue_ready := status = Clair.Status.OK;
    Clair.Test.Assertions.assert_true
      (reporter, queue_ready, "Wayland Tab projection queue initializes.");
    if not queue_ready then return; end if;

    for shifted in Boolean loop
      -- Linux evdev KEY_TAB is 15. The existing C probe builds real XKB state
      -- and performs the same +8 translation used by the native producer.
      result := probe_key
        (15, Interfaces.C.int(Boolean'Pos(shifted)), keyval'access,
         standard_known'access, standard_active'access,
         model_known'access, model_active'access);
      Clair.Test.Assertions.assert_true
        (reporter, result = 0 and then
         keyval = (if shifted then 16#FE20# else 16#FF09#),
         "Real XKB Tab input yields Tab or shifted ISO_Left_Tab.");
      if result /= 0 then
        cleanup;
        return;
      end if;

      for pressed in Boolean loop
        publish_keyboard_key
          (display'address, Interfaces.Unsigned_64(window),
           Interfaces.C.int(Boolean'Pos(pressed)), 15, keyval,
           standard_known, standard_active, model_known, model_active, 123);
        Guiyom.Display.Wayland.Tester.drain_native_events (display);
        status := Guiyom.Events.Queue.dequeue (event_queue, event, found);
        Clair.Test.Assertions.assert_true
          (reporter, status = Clair.Status.OK and then found and then
           event.kind = (if pressed then Guiyom.Events.Key_Press
                         else Guiyom.Events.Key_Release) and then
           event.source = Guiyom.Events.Native_Input and then
           event.window_id = window and then event.timestamp = 123 and then
           not event.text_service_consumed,
           "Production Wayland callback preserves native key metadata.");
        if found and then event.kind in
          Guiyom.Events.Key_Press .. Guiyom.Events.Key_Release
        then
          Clair.Test.Assertions.assert_true
            (reporter, Guiyom.Events.is_valid (event.key) and then
             event.key.source_key.model_id =
               Guiyom.Events.EVDEV_SOURCE_KEY_MODEL_V1 and then
             event.key.source_key.value = 15 and then
             event.key.logical_key.standard = Guiyom.Events.Standard_Tab
             and then event.key.logical_key.model_id =
               Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1 and then
             event.key.logical_key.value =
               Guiyom.Events.Input_Model_Value(keyval) and then
             event.key.logical_key.coverage = Guiyom.Events.Complete,
             "Both native Tab symbols project to Standard_Tab without " &
             "rewriting their exact native logical/source observations.");
          Clair.Test.Assertions.assert_true
            (reporter,
             event.key.modifiers.standard_known =
               Guiyom.Events.Standard_Modifier_Mask(standard_known) and then
             event.key.modifiers.standard_active =
               Guiyom.Events.Standard_Modifier_Mask(standard_active) and then
             event.key.modifiers.model_id =
               Guiyom.Events.XKB_MODIFIER_MODEL_V1 and then
             event.key.modifiers.model_known = model_known and then
             event.key.modifiers.model_active = model_active and then
             event.key.modifiers.model_coverage = Guiyom.Events.Partial and then
             event.key.modifiers.state_position =
               Guiyom.Events.Before_Transition and then
             Guiyom.Events.is_standard_modifier_active
               (event.key.modifiers, Guiyom.Events.STANDARD_MOD_SHIFT) =
                 shifted,
             "Tab normalization preserves observed Shift and modifier " &
             "knownness rather than fabricating modifier state.");
        end if;
        status := Guiyom.Events.Queue.dequeue (event_queue, event, found);
        Clair.Test.Assertions.assert_true
          (reporter, status = Clair.Status.OK and then not found,
           "Each Wayland Tab callback emits exactly one event.");
      end loop;
    end loop;
    cleanup;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_shift_tab_native_projection;

  procedure test_keyboard_repeat_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    repeatable : aliased Interfaces.C.int := 0;
    delay_ms   : aliased Interfaces.Unsigned_32 := 0;
    period_ms  : aliased Interfaces.Unsigned_32 := 0;
    result     : Interfaces.C.int;
  begin
    result := probe_repeat
      (30, 25, 600, repeatable'access, delay_ms'access, period_ms'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = 0 and then repeatable /= 0 and then
       delay_ms = 600 and then period_ms = 40,
       "Wayland repeat must use one bounded delay and 25 Hz period.");

    result := probe_repeat
      (42, 25, 600, repeatable'access, delay_ms'access, period_ms'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = 0 and then repeatable = 0,
       "Wayland modifier keys must respect XKB non-repeatable policy.");

    result := probe_repeat
      (30, 2000, 0, repeatable'access, delay_ms'access, period_ms'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = 0 and then repeatable /= 0 and then
       delay_ms = 1 and then period_ms = 1,
       "Wayland repeat timing must clamp sub-millisecond values to 1 ms.");

    result := probe_repeat
      (30, 0, 600, repeatable'access, delay_ms'access, period_ms'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = 0 and then repeatable /= 0 and then period_ms = 0,
       "Wayland repeat rate zero must disable the client-side repeat timer.");
  end test_keyboard_repeat_contract;

  procedure test_toplevel_configure_zero_size_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    resolved_width  : Integer := 0;
    resolved_height : Integer := 0;
    resolved        : Boolean := False;
    invalid         : Boolean := False;
  begin
    Guiyom.Display.Wayland.Tester.resolve_configure_size
      (current_width    => 900,
       current_height   => 600,
       suggested_width  => 0,
       suggested_height => 0,
       resolved_width   => resolved_width,
       resolved_height  => resolved_height,
       resolved         => resolved,
       invalid          => invalid);
    Clair.Test.Assertions.assert_true
      (reporter,
       resolved and then not invalid and then
       resolved_width = 900 and then resolved_height = 600,
       "Wayland zero-size configure must preserve the client-selected extent.");

    Guiyom.Display.Wayland.Tester.resolve_configure_size
      (current_width    => 900,
       current_height   => 600,
       suggested_width  => 1024,
       suggested_height => 0,
       resolved_width   => resolved_width,
       resolved_height  => resolved_height,
       resolved         => resolved,
       invalid          => invalid);
    Clair.Test.Assertions.assert_true
      (reporter,
       resolved and then not invalid and then
       resolved_width = 1024 and then resolved_height = 600,
       "Wayland configure must resolve each zero dimension independently.");

    Guiyom.Display.Wayland.Tester.resolve_configure_size
      (current_width    => 900,
       current_height   => 600,
       suggested_width  => -1,
       suggested_height => 600,
       resolved_width   => resolved_width,
       resolved_height  => resolved_height,
       resolved         => resolved,
       invalid          => invalid);
    Clair.Test.Assertions.assert_true
      (reporter,
       not resolved and then invalid,
       "Wayland negative configure dimensions must be rejected as invalid.");
  end test_toplevel_configure_zero_size_contract;

  procedure test_decoration_mode_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    client_side : Boolean := False;
    server_side : Boolean := False;
    valid       : Boolean := False;
  begin
    Guiyom.Display.Wayland.Tester.resolve_decoration_mode_for_test
      (1, client_side, server_side, valid);
    Clair.Test.Assertions.assert_true
      (reporter, valid and then client_side and then not server_side,
       "Wayland decoration mode 1 must select client-side decoration.");

    Guiyom.Display.Wayland.Tester.resolve_decoration_mode_for_test
      (2, client_side, server_side, valid);
    Clair.Test.Assertions.assert_true
      (reporter, valid and then not client_side and then server_side,
       "Wayland decoration mode 2 must select server-side decoration.");

    Guiyom.Display.Wayland.Tester.resolve_decoration_mode_for_test
      (0, client_side, server_side, valid);
    Clair.Test.Assertions.assert_true
      (reporter, not valid and then not client_side and then not server_side,
       "Unknown Wayland decoration modes must be rejected explicitly.");
  end test_decoration_mode_contract;

  procedure test_csd_geometry_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    surface_width  : Interfaces.C.int := 0;
    surface_height : Interfaces.C.int := 0;
    client_x        : Interfaces.C.int := 0;
    client_y        : Interfaces.C.int := 0;
    geometry_x      : Interfaces.C.int := 0;
    geometry_y      : Interfaces.C.int := 0;
    roundtrip_width  : Interfaces.C.int := 0;
    roundtrip_height : Interfaces.C.int := 0;
    valid           : Boolean := False;
  begin
    Guiyom.Display.Wayland.Tester.csd_metrics_for_test
      (900, 600, surface_width, surface_height, client_x, client_y, valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       valid and then surface_width = 912 and then surface_height = 634 and then
       client_x = 6 and then client_y = 28,
       "Wayland CSD must enlarge only the outer surface while preserving the " &
       "900x600 client extent at a stable client origin.");

    Guiyom.Display.Wayland.Tester.csd_window_geometry_for_test
      (900, 600, geometry_x, geometry_y,
       surface_width, surface_height, valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       valid and then geometry_x = 0 and then geometry_y = 0 and then
       surface_width = 912 and then surface_height = 634,
       "Wayland CSD xdg_surface window geometry must cover the full visible " &
       "outer Window instead of starting at the client content origin.");

    Guiyom.Display.Wayland.Tester.csd_geometry_to_client_for_test
      (surface_width, surface_height,
       roundtrip_width, roundtrip_height, valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       valid and then roundtrip_width = 900 and then roundtrip_height = 600,
       "Wayland CSD window-geometry configure sizes must translate back to " &
       "Guiyom client-area dimensions without changing the client contract.");

    Guiyom.Display.Wayland.Tester.csd_geometry_to_client_for_test
      (0, surface_height, roundtrip_width, roundtrip_height, valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       valid and then roundtrip_width = 0 and then roundtrip_height = 600,
       "Wayland zero-width configure must preserve the protocol client-chooses " &
       "sentinel while translating the nonzero CSD geometry axis.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 6, 28) = 1 and then
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 100, 14) = 2,
       "Wayland CSD hit testing must distinguish client content from titlebar.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 892, 14) = 5 and then
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 5, 0) = 10 and then
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 906, 633) = 13,
       "Wayland CSD controls and resize corners must occupy deterministic " &
       "backend-owned hit regions.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 900, 14) = 5 and then
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 901, 14) = 2 and then
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 879, 14) = 4 and then
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 880, 14) = 2 and then
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 858, 14) = 3 and then
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 859, 14) = 2,
       "Wayland CSD control spacing must retain the 3-pixel inter-button gap " &
       "while keeping the close control clear of the rounded trailing edge.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.csd_hit_test_for_test
         (900, 600, 0, 0) = 0,
       "Wayland rounded CSD must exclude transparent outer-corner pixels " &
       "from backend hit regions.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.csd_hit_test_mode_for_test
         (900, 600, False, 0, 0) = 10,
       "Wayland maximized CSD must restore square outer-corner hit geometry " &
       "instead of retaining transparent rounded corners.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.csd_cursor_shape_for_test
         (900, 600, 6, 28) = 1 and then
       Guiyom.Display.Wayland.Tester.csd_cursor_shape_for_test
         (900, 600, 100, 14) = 1,
       "Wayland client content and titlebar must use the compositor default " &
       "pointer shape.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.csd_cursor_shape_for_test
         (900, 600, 0, 0) = 1 and then
       Guiyom.Display.Wayland.Tester.csd_cursor_shape_for_test
         (900, 600, 5, 0) = 21 and then
       Guiyom.Display.Wayland.Tester.csd_cursor_shape_for_test
         (900, 600, 455, 0) = 19 and then
       Guiyom.Display.Wayland.Tester.csd_cursor_shape_for_test
         (900, 600, 906, 633) = 23,
       "Wayland CSD resize hit regions must map to matching compositor cursor " &
       "shapes so pointer imagery follows the active resize edge.");

    Guiyom.Display.Wayland.Tester.csd_metrics_for_test
      (0, 600, surface_width, surface_height, client_x, client_y, valid);
    Clair.Test.Assertions.assert_true
      (reporter, not valid,
       "Wayland CSD geometry must reject a non-positive client extent.");

    Guiyom.Display.Wayland.Tester.csd_geometry_to_client_for_test
      (12, 634, roundtrip_width, roundtrip_height, valid);
    Clair.Test.Assertions.assert_true
      (reporter, not valid,
       "Wayland CSD configure translation must reject geometry with no " &
       "positive client width after backend chrome is removed.");
  end test_csd_geometry_contract;

  procedure test_csd_scaled_raster_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check_scale
      (numerator                : Interfaces.Unsigned_32;
       denominator              : Interfaces.Unsigned_32;
       physical_client_width    : Interfaces.C.int;
       physical_client_height   : Interfaces.C.int;
       expected_surface_width   : Interfaces.C.int;
       expected_surface_height  : Interfaces.C.int;
       expected_client_x        : Interfaces.C.int;
       expected_client_y        : Interfaces.C.int;
       expected_button_size     : Interfaces.C.int;
       expected_button_gap      : Interfaces.C.int;
       expected_trailing_inset  : Interfaces.C.int;
       expected_button_top      : Interfaces.C.int)
    is
      surface_width   : Interfaces.C.int := 0;
      surface_height  : Interfaces.C.int := 0;
      client_x        : Interfaces.C.int := 0;
      client_y        : Interfaces.C.int := 0;
      logical_width   : Interfaces.C.int := 0;
      logical_height  : Interfaces.C.int := 0;
      close_left      : Interfaces.C.int := 0;
      close_top       : Interfaces.C.int := 0;
      close_width     : Interfaces.C.int := 0;
      close_height    : Interfaces.C.int := 0;
      maximize_left   : Interfaces.C.int := 0;
      maximize_top    : Interfaces.C.int := 0;
      maximize_width  : Interfaces.C.int := 0;
      maximize_height : Interfaces.C.int := 0;
      minimize_left   : Interfaces.C.int := 0;
      minimize_top    : Interfaces.C.int := 0;
      minimize_width  : Interfaces.C.int := 0;
      minimize_height : Interfaces.C.int := 0;
      valid           : Boolean := False;
      close_valid     : Boolean := False;
      maximize_valid  : Boolean := False;
      minimize_valid  : Boolean := False;
    begin
      Guiyom.Display.Wayland.Tester.csd_scaled_metrics_for_test
        (logical_client_width    => 900,
         logical_client_height   => 600,
         physical_client_width   => physical_client_width,
         physical_client_height  => physical_client_height,
         numerator               => numerator,
         denominator             => denominator,
         physical_surface_width  => surface_width,
         physical_surface_height => surface_height,
         physical_client_x       => client_x,
         physical_client_y       => client_y,
         logical_surface_width   => logical_width,
         logical_surface_height  => logical_height,
         valid                   => valid);

      Clair.Test.Assertions.assert_true
        (reporter,
         valid and then
         logical_width = 912 and then logical_height = 634 and then
         surface_width = expected_surface_width and then
         surface_height = expected_surface_height and then
         client_x = expected_client_x and then
         client_y = expected_client_y and then
         client_x + physical_client_width <= surface_width and then
         client_y + physical_client_height <= surface_height,
         "Wayland CSD scale must preserve 912x634 logical geometry while " &
         "deriving a bounded physical raster for every canonical scale.");

      Guiyom.Display.Wayland.Tester.csd_scaled_button_rect_for_test
        (900, 600, physical_client_width, physical_client_height,
         numerator, denominator, 0,
         close_left, close_top, close_width, close_height, close_valid);
      Guiyom.Display.Wayland.Tester.csd_scaled_button_rect_for_test
        (900, 600, physical_client_width, physical_client_height,
         numerator, denominator, 1,
         maximize_left, maximize_top, maximize_width, maximize_height,
         maximize_valid);
      Guiyom.Display.Wayland.Tester.csd_scaled_button_rect_for_test
        (900, 600, physical_client_width, physical_client_height,
         numerator, denominator, 2,
         minimize_left, minimize_top, minimize_width, minimize_height,
         minimize_valid);

      Clair.Test.Assertions.assert_true
        (reporter,
         close_valid and then maximize_valid and then minimize_valid and then
         close_width = expected_button_size and then
         close_height = expected_button_size and then
         maximize_width = expected_button_size and then
         maximize_height = expected_button_size and then
         minimize_width = expected_button_size and then
         minimize_height = expected_button_size and then
         close_top = expected_button_top and then
         maximize_top = expected_button_top and then
         minimize_top = expected_button_top and then
         surface_width - (close_left + close_width) =
           expected_trailing_inset and then
         close_left - (maximize_left + maximize_width) =
           expected_button_gap and then
         maximize_left - (minimize_left + minimize_width) =
           expected_button_gap,
         "Wayland CSD scaled controls must derive raster placement from one " &
         "button metric, preserving gap, trailing-corner clearance, and top.");
    end check_scale;
  begin
    check_scale (1, 1, 900, 600, 912, 634, 6, 28, 18, 3, 11, 6);
    check_scale (5, 4, 1125, 750, 1140, 793, 7, 35, 23, 4, 14, 8);
    check_scale (3, 2, 1350, 900, 1368, 951, 9, 42, 27, 5, 17, 9);
    check_scale (7, 4, 1575, 1050, 1596, 1110, 10, 49, 32, 5, 19, 11);
    check_scale (2, 1, 1800, 1200, 1824, 1268, 12, 56, 36, 6, 22, 12);

    declare
      normal_left          : Interfaces.C.int := 0;
      normal_top           : Interfaces.C.int := 0;
      normal_diameter      : Interfaces.C.int := 0;
      normal_relief_top    : Interfaces.C.int := 0;
      normal_depth         : Interfaces.C.int := 0;
      normal_press_offset  : Interfaces.C.int := 0;
      pressed_left         : Interfaces.C.int := 0;
      pressed_top          : Interfaces.C.int := 0;
      pressed_diameter     : Interfaces.C.int := 0;
      pressed_relief_top   : Interfaces.C.int := 0;
      pressed_depth        : Interfaces.C.int := 0;
      pressed_press_offset : Interfaces.C.int := 0;
      normal_valid         : Boolean := False;
      pressed_valid        : Boolean := False;
    begin
      Guiyom.Display.Wayland.Tester.csd_scaled_button_visual_for_test
        (900, 600, 900, 600, 1, 1, 0, False,
         normal_left, normal_top, normal_diameter, normal_relief_top,
         normal_depth, normal_press_offset, normal_valid);
      Guiyom.Display.Wayland.Tester.csd_scaled_button_visual_for_test
        (900, 600, 900, 600, 1, 1, 0, True,
         pressed_left, pressed_top, pressed_diameter, pressed_relief_top,
         pressed_depth, pressed_press_offset, pressed_valid);

      Clair.Test.Assertions.assert_true
        (reporter,
         normal_valid and then pressed_valid and then
         normal_left = 884 and then normal_top = 6 and then
         normal_diameter = 16 and then normal_relief_top = 8 and then
         normal_depth = 2 and then normal_press_offset = 0 and then
         pressed_left = normal_left and then pressed_top = 7 and then
         pressed_diameter = normal_diameter and then
         pressed_relief_top = normal_relief_top and then
         pressed_depth = 1 and then pressed_press_offset = 1,
         "Wayland CSD controls must preserve their 18-pixel hit rectangle " &
         "while painting Guiyom-style circular 16-pixel faces with two-pixel " &
         "bottom relief and one-pixel press travel at 1x.");
    end;

    declare
      normal_left          : Interfaces.C.int := 0;
      normal_top           : Interfaces.C.int := 0;
      normal_diameter      : Interfaces.C.int := 0;
      normal_relief_top    : Interfaces.C.int := 0;
      normal_depth         : Interfaces.C.int := 0;
      normal_press_offset  : Interfaces.C.int := 0;
      pressed_left         : Interfaces.C.int := 0;
      pressed_top          : Interfaces.C.int := 0;
      pressed_diameter     : Interfaces.C.int := 0;
      pressed_relief_top   : Interfaces.C.int := 0;
      pressed_depth        : Interfaces.C.int := 0;
      pressed_press_offset : Interfaces.C.int := 0;
      normal_valid         : Boolean := False;
      pressed_valid        : Boolean := False;
    begin
      Guiyom.Display.Wayland.Tester.csd_scaled_button_visual_for_test
        (900, 600, 1800, 1200, 2, 1, 0, False,
         normal_left, normal_top, normal_diameter, normal_relief_top,
         normal_depth, normal_press_offset, normal_valid);
      Guiyom.Display.Wayland.Tester.csd_scaled_button_visual_for_test
        (900, 600, 1800, 1200, 2, 1, 0, True,
         pressed_left, pressed_top, pressed_diameter, pressed_relief_top,
         pressed_depth, pressed_press_offset, pressed_valid);

      Clair.Test.Assertions.assert_true
        (reporter,
         normal_valid and then pressed_valid and then
         normal_left = 1768 and then normal_top = 12 and then
         normal_diameter = 32 and then normal_relief_top = 16 and then
         normal_depth = 4 and then normal_press_offset = 0 and then
         pressed_left = normal_left and then pressed_top = 14 and then
         pressed_diameter = normal_diameter and then
         pressed_relief_top = normal_relief_top and then
         pressed_depth = 2 and then pressed_press_offset = 2,
         "Wayland CSD circular relief and press travel must scale from logical " &
         "Guiyom button chrome without changing the existing 2x control " &
         "placement or spacing.");
    end;

    declare
      surface_width  : Interfaces.C.int := 0;
      surface_height : Interfaces.C.int := 0;
      client_x       : Interfaces.C.int := 0;
      client_y       : Interfaces.C.int := 0;
      logical_width  : Interfaces.C.int := 0;
      logical_height : Interfaces.C.int := 0;
      valid          : Boolean := True;
    begin
      Guiyom.Display.Wayland.Tester.csd_scaled_metrics_for_test
        (900, 600, 1800, 1200, 0, 1,
         surface_width, surface_height, client_x, client_y,
         logical_width, logical_height, valid);
      Clair.Test.Assertions.assert_false
        (reporter, valid,
         "Wayland CSD physical mapping must reject a zero scale numerator.");
    end;

    declare
      surface_width  : Interfaces.C.int := 0;
      surface_height : Interfaces.C.int := 0;
      client_x       : Interfaces.C.int := 0;
      client_y       : Interfaces.C.int := 0;
      logical_width  : Interfaces.C.int := 0;
      logical_height : Interfaces.C.int := 0;
      valid          : Boolean := False;
    begin
      Guiyom.Display.Wayland.Tester.csd_scaled_metrics_for_test
        (20_000, 10_000, 10_000, 5_000, 1, 2,
         surface_width, surface_height, client_x, client_y,
         logical_width, logical_height, valid);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Wayland.Tester
           .decoration_logical_extent_is_representable_for_test (20_000) and then
         valid and then logical_width = 20_012 and then
         logical_height = 10_034 and then
         surface_width = 10_006 and then surface_height = 5_017 and then
         client_x = 3 and then client_y = 14,
         "Wayland CSD logical geometry must not inherit the physical renderer " &
         "frame ceiling when a sub-unity scale maps it to a supported raster.");
    end;
  end test_csd_scaled_raster_contract;

  procedure test_wheel_accumulation_is_saturating
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.axis_add_for_test
         (Interfaces.Integer_32'Last - 1, 10) = Interfaces.Integer_32'Last and then
       Guiyom.Display.Wayland.Tester.axis_add_for_test
         (Interfaces.Integer_32'First + 1, -10) = Interfaces.Integer_32'First and then
       Guiyom.Display.Wayland.Tester.axis_add_for_test (40, -15) = 25,
       "Wayland wheel accumulation must saturate before signed int32 overflow " &
       "while preserving ordinary deltas.");
  end test_wheel_accumulation_is_saturating;

  procedure test_input_teardown_distinguishes_runtime_and_shutdown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pointer_cancel     : Boolean := False;
    keyboard_focus_out : Boolean := False;
  begin
    Guiyom.Display.Wayland.Tester.input_teardown_notifications_for_test
      (runtime_detach     => True,
       pointer_focused    => True,
       pointer_inside     => False,
       button_mask        => 1,
       keyboard_focused   => True,
       pointer_cancel     => pointer_cancel,
       keyboard_focus_out => keyboard_focus_out);
    Clair.Test.Assertions.assert_true
      (reporter, pointer_cancel and then keyboard_focus_out,
       "Runtime seat detach must terminate active pointer grabs and keyboard " &
       "focus before discarding input authority.");

    Guiyom.Display.Wayland.Tester.input_teardown_notifications_for_test
      (runtime_detach     => False,
       pointer_focused    => True,
       pointer_inside     => True,
       button_mask        => 1,
       keyboard_focused   => True,
       pointer_cancel     => pointer_cancel,
       keyboard_focus_out => keyboard_focus_out);
    Clair.Test.Assertions.assert_true
      (reporter, not pointer_cancel and then not keyboard_focus_out,
       "Backend shutdown must not manufacture new client input events while " &
       "destroying native protocol resources.");

    Guiyom.Display.Wayland.Tester.input_teardown_notifications_for_test
      (runtime_detach     => True,
       pointer_focused    => True,
       pointer_inside     => False,
       button_mask        => 0,
       keyboard_focused   => False,
       pointer_cancel     => pointer_cancel,
       keyboard_focus_out => keyboard_focus_out);
    Clair.Test.Assertions.assert_true
      (reporter, not pointer_cancel and then not keyboard_focus_out,
       "Runtime detach must not invent cancellation without active client " &
       "pointer or keyboard state.");
  end test_input_teardown_distinguishes_runtime_and_shutdown;

  procedure test_csd_outer_outline_work_is_perimeter_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    small_work : constant Interfaces.Unsigned_64 :=
      Guiyom.Display.Wayland.Tester.outer_outline_work_for_test
        (1_000, 700, 16, 2);
    large_work : constant Interfaces.Unsigned_64 :=
      Guiyom.Display.Wayland.Tester.outer_outline_work_for_test
        (8_000, 5_600, 16, 2);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       small_work > 0 and then large_work > small_work and then
       large_work < small_work * 12 and then large_work < 100_000,
       "Wayland rounded CSD outer-outline work must grow with perimeter, " &
       "not raster area.");
  end test_csd_outer_outline_work_is_perimeter_bounded;

  procedure test_toplevel_close_callback_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event_queue : aliased Guiyom.Events.Queue.Context;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels    : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Wayland.Context;
    status   : Clair.Status.Code;
    event    : Guiyom.Events.Event;
    dequeued : Boolean := False;
    window   : constant Guiyom.Window_Handle := Guiyom.Window_Handle(1);

    procedure finalize_queue is
      ignored : Clair.Status.Code;
    begin
      ignored := Guiyom.Events.Queue.finalize (event_queue);
    exception
      when others =>
        null;
    end finalize_queue;
  begin
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    status := Guiyom.Events.Queue.initialize (event_queue, capacity => 4);
    Clair.Test.Assertions.assert_true
      (reporter, status = Clair.Status.OK,
       "Wayland close-callback fixture queue must initialize.");
    if status /= Clair.Status.OK then
      return;
    end if;

    Guiyom.Display.Wayland.Tester.inject_toplevel_close_for_test
      (display, window);
    status := Guiyom.Events.Queue.dequeue (event_queue, event, dequeued);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Clair.Status.OK and then dequeued and then
       event.kind = Guiyom.Events.Window_Close and then
       event.source = Guiyom.Events.Native_Input and then
       event.window_id = window,
       "Wayland xdg_toplevel close callback must publish one native " &
       "Window_Close event for the owning Display handle.");

    finalize_queue;
  exception
    when others =>
      finalize_queue;
      raise;
  end test_toplevel_close_callback_contract;

  procedure test_wayland_batched_discrete_backpressure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event_queue : aliased Guiyom.Events.Queue.Context;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels    : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Wayland.Context;
    queued   : Boolean := False;
    dequeued : Boolean := False;
    status   : Clair.Status.Code;
    event    : Guiyom.Events.Event;
    window   : constant Guiyom.Window_Handle := Guiyom.Window_Handle(1);

    procedure finalize_queue is
      ignored : Clair.Status.Code;
    begin
      ignored := Guiyom.Events.Queue.finalize (event_queue);
    exception
      when others =>
        null;
    end finalize_queue;
  begin
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    status := Guiyom.Events.Queue.initialize (event_queue, capacity => 1);
    Clair.Test.Assertions.assert_true
      (reporter, status = Clair.Status.OK,
       "Wayland staging fixture queue must initialize.");
    if status /= Clair.Status.OK then
      return;
    end if;

    status := Guiyom.Events.Queue.enqueue
      (event_queue,
       (kind        => Guiyom.Events.Mouse_Enter,
        source      => Guiyom.Events.Synthetic_Input,
        window_id   => window,
        timestamp   => 0,
        text_service_consumed => False,
        presentation_revision => 0,
        sequence_id => 0),
       queued);
    Clair.Test.Assertions.assert_true
      (reporter, status = Clair.Status.OK and then queued,
       "Wayland staging fixture must saturate the one-item Session queue.");

    Guiyom.Display.Wayland.Tester.inject_native_event
      (display,
       (kind        => Guiyom.Events.Mouse_Button_Press,
        source      => Guiyom.Events.Native_Input,
        window_id   => window,
        timestamp   => 10,
        text_service_consumed => False,
        presentation_revision => 0,
        sequence_id => 0,
        button      => (x => 10, y => 20, which => Guiyom.Events.Left,
                         modifiers => (others => <>))));
    Guiyom.Display.Wayland.Tester.inject_native_event
      (display,
       (kind        => Guiyom.Events.Mouse_Motion,
        source      => Guiyom.Events.Native_Input,
        window_id   => window,
        timestamp   => 11,
        text_service_consumed => False,
        presentation_revision => 0,
        sequence_id => 0,
        motion      => (x => 11, y => 21)));
    Guiyom.Display.Wayland.Tester.inject_native_event
      (display,
       (kind        => Guiyom.Events.Mouse_Button_Release,
        source      => Guiyom.Events.Native_Input,
        window_id   => window,
        timestamp   => 12,
        text_service_consumed => False,
        presentation_revision => 0,
        sequence_id => 0,
        button      => (x => 11, y => 21, which => Guiyom.Events.Left,
                         modifiers => (others => <>))));

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.discrete_blocked (display) and then
       Guiyom.Display.Wayland.Tester.batch_count (display) = 2 and then
       Guiyom.Display.Wayland.Tester.delivery_pending (display) and then
       not Guiyom.Display.Wayland.Tester.overflowed (display),
       "A blocked Wayland discrete event must retain the rest of its native " &
       "callback batch in bounded Display-owned order.");

    status := Guiyom.Events.Queue.dequeue (event_queue, event, dequeued);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Clair.Status.OK and then dequeued and then
       event.kind = Guiyom.Events.Mouse_Enter,
       "The pre-existing Session event must leave before retained Wayland " &
       "input.");

    Guiyom.Display.Wayland.Tester.drain_native_events (display);
    status := Guiyom.Events.Queue.dequeue (event_queue, event, dequeued);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Clair.Status.OK and then dequeued and then
       event.kind = Guiyom.Events.Mouse_Button_Press,
       "The blocked Wayland button press must be admitted first after rearm.");

    Guiyom.Display.Wayland.Tester.drain_native_events (display);
    status := Guiyom.Events.Queue.dequeue (event_queue, event, dequeued);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Clair.Status.OK and then dequeued and then
       event.kind = Guiyom.Events.Mouse_Motion and then
       event.motion.x = 11 and then event.motion.y = 21,
       "Wayland batched motion must retain its causal position after the " &
       "press.");

    Guiyom.Display.Wayland.Tester.drain_native_events (display);
    status := Guiyom.Events.Queue.dequeue (event_queue, event, dequeued);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Clair.Status.OK and then dequeued and then
       event.kind = Guiyom.Events.Mouse_Button_Release and then
       not Guiyom.Display.Wayland.Tester.delivery_pending (display),
       "Wayland release must remain after motion and drain staging " &
       "completely.");

    finalize_queue;
  exception
    when others =>
      finalize_queue;
      raise;
  end test_wayland_batched_discrete_backpressure;

  procedure test_control_processing_is_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event_queue : aliased Guiyom.Events.Queue.Context;
    relay       : aliased Guiyom.Display_Commands.Channel.Relay;
    producer    : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer    : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels    : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Wayland.Context;
    command      : Guiyom.Display_Commands.Command_Access;
    accepted     : Boolean := False;
    processed    : Natural := 0;
    rearm_posted : Boolean := False;
    status       : Clair.Status.Code;
    initialized  : Boolean := False;
    queue_ready  : Boolean := False;
    budget       : constant Positive :=
      Guiyom.Display.Wayland.Tester.control_command_budget_for_test;

    procedure cleanup is
      ignored : Clair.Status.Code;
    begin
      display.display := System.NULL_ADDRESS;
      if initialized then
        Guiyom.Display_Commands.Channel.finalize
          (relay'unchecked_access, producer, consumer);
        initialized := False;
      end if;
      if queue_ready then
        ignored := Guiyom.Events.Queue.finalize (event_queue);
        queue_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    status := Guiyom.Events.Queue.initialize (event_queue, capacity => 4);
    queue_ready := status = Clair.Status.OK;
    Clair.Test.Assertions.assert_true
      (reporter, queue_ready,
       "Wayland control-budget fixture queue must initialize.");
    if not queue_ready then
      return;
    end if;

    Guiyom.Display_Commands.Channel.initialize
      (relay'unchecked_access, producer, consumer);
    initialized := True;
    display.display := System'to_address (16#1000#);

    for index in 1 .. budget + 1 loop
      command := new Guiyom.Display_Commands.Command'
        (kind  => Guiyom.Display_Commands.Request_Focus,
         focus => (handle => Guiyom.NULL_WINDOW_HANDLE, timestamp => 0));
      Guiyom.Display_Commands.Channel.put (producer, command, accepted);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then command = null,
         "Wayland control-budget fixture must publish every probe command.");
    end loop;
    Guiyom.Display_Commands.Channel.publish (producer);

    Guiyom.Display.Wayland.Tester.process_control_commands_for_test
      (display, processed, rearm_posted);
    Clair.Test.Assertions.assert_true
      (reporter,
       processed = budget and then rearm_posted and then
       Guiyom.Display_Commands.Channel.has_pending (consumer),
       "One Wayland backend opportunity must stop at the fixed control " &
       "budget and rearm the retained remainder.");

    Guiyom.Display.Wayland.Tester.process_control_commands_for_test
      (display, processed, rearm_posted);
    Clair.Test.Assertions.assert_true
      (reporter,
       processed = 1 and then not rearm_posted and then
       not Guiyom.Display_Commands.Channel.has_pending (consumer),
       "The next Wayland backend opportunity must finish the bounded " &
       "remainder without manufacturing more work.");

    cleanup;
  exception
    when others =>
      if command /= null then
        Guiyom.Display_Commands.release (command);
      end if;
      cleanup;
      raise;
  end test_control_processing_is_bounded;

  procedure test_control_execution_failure_is_terminal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event_queue : aliased Guiyom.Events.Queue.Context;
    relay       : aliased Guiyom.Display_Commands.Channel.Relay;
    producer    : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer    : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels    : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Wayland.Context;
    command      : Guiyom.Display_Commands.Command_Access :=
      new Guiyom.Display_Commands.Command'
        (kind         => Guiyom.Display_Commands.Apply_Window_Size_Control,
         size_control => (others => <>));
    accepted     : Boolean := False;
    processed    : Natural := 0;
    rearm_posted : Boolean := False;
    status       : Clair.Status.Code;
    failure      : Guiyom.Display.Terminal_Failure_Snapshot;
    initialized  : Boolean := False;
    queue_ready  : Boolean := False;

    procedure cleanup is
      ignored : Clair.Status.Code;
    begin
      display.display := System.NULL_ADDRESS;
      if initialized then
        Guiyom.Display_Commands.Channel.finalize
          (relay'unchecked_access, producer, consumer);
        initialized := False;
      end if;
      if queue_ready then
        ignored := Guiyom.Events.Queue.finalize (event_queue);
        queue_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Wayland.prepare_control_storage (display);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    status := Guiyom.Events.Queue.initialize (event_queue, capacity => 4);
    queue_ready := status = Clair.Status.OK;
    Clair.Test.Assertions.assert_true
      (reporter, queue_ready,
       "Wayland control-failure fixture queue must initialize.");
    if not queue_ready then
      Guiyom.Display_Commands.release (command);
      return;
    end if;

    Guiyom.Display_Commands.Channel.initialize
      (relay'unchecked_access, producer, consumer);
    initialized := True;
    display.display := System'to_address (16#1000#);
    Guiyom.Display_Commands.Channel.put (producer, command, accepted);
    Guiyom.Display_Commands.Channel.publish (producer);

    Guiyom.Display.Wayland.Tester.process_control_commands_for_test
      (display, processed, rearm_posted);
    failure := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then command = null and then processed = 1 and then
       not rearm_posted and then Boolean(display.shutdown_requested) and then
       failure.valid and then failure.pending and then
       failure.code = Integer(Clair.Status.INTERNAL_ERROR),
       "A Wayland control execution exception must stop backend progress " &
       "and publish one sticky terminal failure.");

    cleanup;
  exception
    when others =>
      if command /= null then
        Guiyom.Display_Commands.release (command);
      end if;
      cleanup;
      raise;
  end test_control_execution_failure_is_terminal;

  procedure test_clipboard_wakeup_failure_is_terminal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    relay       : aliased Guiyom.Display_Commands.Channel.Relay;
    producer    : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer    : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue : aliased Guiyom.Events.Queue.Context;
    channels    : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Wayland.Context;
    status      : Clair.Status.Code;
    failure     : Guiyom.Display.Terminal_Failure_Snapshot;
    channel_ready : Boolean := False;
    queue_ready   : Boolean := False;

    procedure cleanup is
      ignored : Clair.Status.Code;
    begin
      if channel_ready then
        Guiyom.Display_Commands.Channel.finalize
          (relay'unchecked_access, producer, consumer);
        channel_ready := False;
      end if;
      if queue_ready then
        ignored := Guiyom.Events.Queue.finalize (event_queue);
        queue_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Wayland.prepare_control_storage (display);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    status := Guiyom.Events.Queue.initialize (event_queue, capacity => 4);
    queue_ready := status = Clair.Status.OK;
    Clair.Test.Assertions.assert_true
      (reporter, queue_ready,
       "Wayland Clipboard wakeup-failure fixture queue must initialize.");
    if not queue_ready then
      return;
    end if;

    Guiyom.Display_Commands.Channel.initialize
      (relay'unchecked_access, producer, consumer);
    channel_ready := True;
    Guiyom.Display.Clipboard.bind
      (display,
       System'To_Address (16#CA11#),
       clipboard_take_work_noop'access,
       clipboard_publish_completion_noop'access,
       clipboard_publish_changed_noop'access);

    Guiyom.Display_Commands.Channel.Tester.fail_next_wakeup_signal (relay);
    Guiyom.Display.Clipboard.request_processing (display);
    failure := display.get_terminal_failure;

    Clair.Test.Assertions.assert_true
      (reporter,
       failure.valid and then failure.pending and then
       failure.code = Integer(Clair.Status.INTERNAL_ERROR),
       "A failed Clipboard backend wakeup must publish a sticky terminal " &
       "Display failure so accepted Session work can recover instead of " &
       "remaining dormant indefinitely.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_clipboard_wakeup_failure_is_terminal;

  procedure test_shutdown_signal_uses_checked_fallback
    (reporter : in out Clair.Test.Reporter.Context)
  is
    relay       : aliased Guiyom.Display_Commands.Channel.Relay;
    producer    : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer    : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue : aliased Guiyom.Events.Queue.Context;
    channels    : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Wayland.Context;
    status      : Clair.Status.Code;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      if initialized then
        Guiyom.Display_Commands.Channel.finalize
          (relay'unchecked_access, producer, consumer);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    Guiyom.Display_Commands.Channel.initialize
      (relay'unchecked_access, producer, consumer);
    initialized := True;

    -- The dedicated shutdown Wakeup is intentionally uninitialized. The
    -- checked command-channel wake is the only valid continuation signal.
    status := Guiyom.Display.Wayland.Tester.signal_backend_shutdown_for_test
      (display);
    Clair.Test.Assertions.assert_true
      (reporter, status = Clair.Status.OK,
       "Wayland shutdown must retain a checked command-wakeup fallback when " &
       "the dedicated shutdown Wakeup cannot signal.");
    status := Guiyom.Display_Commands.Channel.consume_wakeup (consumer);
    Clair.Test.Assertions.assert_true
      (reporter, status = Clair.Status.OK,
       "Wayland shutdown fallback fixture must consume the first wake before " &
       "injecting a second-signal failure.");

    Guiyom.Display_Commands.Channel.Tester.fail_next_wakeup_signal (relay);
    status := Guiyom.Display.Wayland.Tester.signal_backend_shutdown_for_test
      (display);
    Clair.Test.Assertions.assert_true
      (reporter, status = Clair.Status.INVALID_STATE,
       "Wayland shutdown must report the primary shutdown-Wakeup failure when " &
       "both bounded wake paths fail instead of pretending liveness.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_shutdown_signal_uses_checked_fallback;

  procedure test_teardown_cleanup_diagnostics_preserve_first_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.Wayland.Context;
    snapshot : Guiyom.Display.Teardown_Diagnostic_Snapshot;
  begin
    Guiyom.Display.Wayland.Tester.reset_teardown_diagnostics_for_test (display);
    Guiyom.Display.Wayland.Tester.record_teardown_cleanup_for_test
      (display, Clair.Status.INTERNAL_ERROR);
    Guiyom.Display.Wayland.Tester.record_teardown_cleanup_for_test
      (display, Clair.Status.OK);
    Guiyom.Display.Wayland.Tester.mark_teardown_completed_for_test (display);

    snapshot := display.get_teardown_diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.valid and then snapshot.teardown_completed and then
       snapshot.teardown_had_failure and then
       snapshot.native_cleanup_code = Integer(Clair.Status.INTERNAL_ERROR) and then
       snapshot.cleanup_operation_count = 2,
       "Wayland teardown diagnostics must preserve the first cleanup failure " &
       "across a later successful bounded retry while recording both attempts.");
  end test_teardown_cleanup_diagnostics_preserve_first_failure;

  procedure test_repeat_timer_failure_is_terminal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.Wayland.Context;
    status  : Clair.Status.Code;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
  begin
    Guiyom.Display.Wayland.prepare_control_storage (display);
    status := Guiyom.Display.Wayland.Tester.terminalize_repeat_failure_for_test
      (display, Clair.Status.RANGE_ERROR);
    failure := display.get_terminal_failure;

    Clair.Test.Assertions.assert_true
      (reporter,
       status = Clair.Status.RANGE_ERROR and then
       Boolean(display.shutdown_requested) and then failure.valid and then
       failure.pending and then
       failure.code = Integer(Clair.Status.RANGE_ERROR),
       "A Wayland repeat timer registration, removal, snapshot, or callback " &
       "failure must be terminal instead of silently disabling repeat or " &
       "entering an unbounded synchronization retry.");
  end test_repeat_timer_failure_is_terminal;

  procedure test_backend_resource_failure_is_terminal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event_queue : aliased Guiyom.Events.Queue.Context;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels    : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Wayland.Context;
    status      : Clair.Status.Code;
    failure     : Guiyom.Display.Terminal_Failure_Snapshot;
    queue_ready : Boolean := False;

    procedure cleanup is
      ignored : Clair.Status.Code;
    begin
      if queue_ready then
        ignored := Guiyom.Events.Queue.finalize (event_queue);
        queue_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Wayland.prepare_control_storage (display);
    Guiyom.Display.Channel_Binding.bind
      (display, channels'unchecked_access);

    status := Guiyom.Events.Queue.initialize (event_queue, capacity => 4);
    queue_ready := status = Clair.Status.OK;
    Clair.Test.Assertions.assert_true
      (reporter, queue_ready,
       "Wayland backend-failure fixture queue must initialize.");
    if not queue_ready then
      return;
    end if;

    Guiyom.Display.Wayland.Tester.inject_terminal_backend_failure_for_test
      (display, Clair.Status.OUT_OF_MEMORY);
    failure := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       Boolean(display.shutdown_requested) and then failure.valid and then
       failure.pending and then
       failure.code = Integer(Clair.Status.OUT_OF_MEMORY),
       "A Wayland presentation-resource failure must stop backend admission " &
       "and publish its sticky terminal status for Session recovery.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_backend_resource_failure_is_terminal;

  procedure test_sever_retains_optional_scale_proxies
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.Wayland.Context;
  begin
    Guiyom.Display.Wayland.Tester.seed_disconnected_scale_proxies_for_test
      (display);
    -- Pure field sentinels: no native shutdown/destruction is permitted here.
    -- The linked owned probe separately proves real pre-disconnect cleanup.
    display.sever_connection;
    Clair.Test.Assertions.assert_true
      (reporter,
       Boolean(display.shutdown_requested) and then
       Guiyom.Display.Wayland.Tester.optional_scale_proxies_retained_for_test
         (display),
       "A sever request closes admission without consuming optional proxy " &
       "owners on the current callback stack.");
    Guiyom.Display.Wayland.Tester.clear_disconnected_scale_sentinels_for_test
      (display);
  exception
    when others =>
      Guiyom.Display.Wayland.Tester.clear_disconnected_scale_sentinels_for_test
        (display);
      raise;
  end test_sever_retains_optional_scale_proxies;

  procedure test_clipboard_plain_text_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.Wayland.Context;
    caps : Guiyom.Protocol.Clipboard.Capabilities;
  begin
    caps := display.capabilities;
    Clair.Test.Assertions.assert_true
      (reporter,
       not caps.text_read and then not caps.text_write and then
       not caps.clear and then not caps.change_notifications and then
       caps.max_text_bytes = 0,
       "Wayland Clipboard must not advertise a missing data-device manager.");

    Guiyom.Display.Wayland.Tester.seed_clipboard_protocol_support_for_test
      (display, True);
    caps := display.capabilities;
    Clair.Test.Assertions.assert_true
      (reporter,
       caps.text_read and then caps.text_write and then caps.clear and then
       caps.change_notifications and then
       caps.max_text_bytes = Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES,
       "Wayland data-device support must expose the bounded plain-text slice.");

    display.set_text ("deferred");
    Clair.Test.Assertions.assert_true
      (reporter,
       not display.clipboard_serial_valid and then
       display.clipboard_desired_action =
         Guiyom.Display.Wayland.Clipboard_Set_Desired,
       "Wayland set_text must retain bounded desired state until native serial " &
       "authority is available.");

    display.clear;
    Clair.Test.Assertions.assert_true
      (reporter,
       display.clipboard_desired_action =
         Guiyom.Display.Wayland.Clipboard_Clear_Desired,
       "A later clear must supersede an unrealized Wayland set without a queue.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.clipboard_input_press_supplies_serial_for_test
         (True) and then
       not Guiyom.Display.Wayland.Tester.clipboard_input_press_supplies_serial_for_test
         (False),
       "Wayland Clipboard mutation serials must come from input press events; " &
       "a release in the same dispatch batch must not supersede the trigger serial.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.clipboard_pointer_press_supplies_serial_for_test
         (True, True) and then
       not Guiyom.Display.Wayland.Tester.clipboard_pointer_press_supplies_serial_for_test
         (True, False) and then
       not Guiyom.Display.Wayland.Tester.clipboard_pointer_press_supplies_serial_for_test
         (False, True),
       "Wayland pointer Clipboard serials must come only from client-content " &
       "presses; CSD titlebar/control/resize input must remain window-management input.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.clipboard_mime_rank_for_test
         ("text/plain;charset=utf-8") = 2 and then
       Guiyom.Display.Wayland.Tester.clipboard_mime_rank_for_test
         ("TEXT/PLAIN;CHARSET=UTF-8") = 2 and then
       Guiyom.Display.Wayland.Tester.clipboard_mime_rank_for_test
         ("text/plain") = 1 and then
       Guiyom.Display.Wayland.Tester.clipboard_mime_rank_for_test
         ("text/html") = 0,
       "Wayland Clipboard must prefer UTF-8 text and reject unrelated MIME.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.clipboard_send_slot_count_for_test = 4 and then
       Guiyom.Display.Wayland.Tester.clipboard_max_text_bytes_for_test =
         Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES,
       "Wayland Clipboard transfers must keep fixed concurrency and byte bounds.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Wayland.Tester.clipboard_safe_write_closed_pipe_for_test,
       "Wayland Clipboard pipe writes must convert closed readers to EPIPE " &
       "without delivering process-fatal SIGPIPE.");
  end test_clipboard_plain_text_contract;

  procedure test_shm_cache_budget_is_exact_and_nonblocking
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.Wayland.Context;
    budget_fixture :
      aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    first  : Guiyom.Display.Wayland.Tester.Raster_Cache_Reservation_Fixture;
    second : Guiyom.Display.Wayland.Tester.Raster_Cache_Reservation_Fixture;
    state  : Guiyom.Raster_Allocation.Budget_Snapshot;
    admitted : Boolean;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, budget_fixture, 100);

    admitted := Guiyom.Display.Wayland.Tester.set_raster_cache_reservation_for_test
      (display, first, 60);
    state := Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
      (display);
    Clair.Test.Assertions.assert_true
      (reporter,
       admitted and then
       state.reserved_bytes = 60 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 0 and then
       Guiyom.Display.Wayland.Tester.raster_cache_reserved_bytes_for_test
         (first) = 60,
       "Wayland SHM cache admission must reserve its exact requested cache-set bytes.");

    admitted := Guiyom.Display.Wayland.Tester.set_raster_cache_reservation_for_test
      (display, first, 80);
    state := Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
      (display);
    Clair.Test.Assertions.assert_true
      (reporter,
       admitted and then
       state.reserved_bytes = 80 and then
       Guiyom.Display.Wayland.Tester.raster_cache_reserved_bytes_for_test
         (first) = 80,
       "Wayland SHM cache growth must be admitted before native allocation.");

    admitted := Guiyom.Display.Wayland.Tester.set_raster_cache_reservation_for_test
      (display, second, 30);
    state := Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
      (display);
    Clair.Test.Assertions.assert_true
      (reporter,
       not admitted and then
       state.reserved_bytes = 80 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 0,
       "Wayland backend budget exhaustion must withdraw immediately without " &
       "blocking the Display backend task.");

    admitted := Guiyom.Display.Wayland.Tester.set_raster_cache_reservation_for_test
      (display, first, 40);
    state := Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
      (display);
    Clair.Test.Assertions.assert_true
      (reporter,
       admitted and then
       state.reserved_bytes = 40 and then
       Guiyom.Display.Wayland.Tester.raster_cache_reserved_bytes_for_test
         (first) = 40,
       "Wayland SHM cache shrink must return only reconciled capacity.");

    admitted := Guiyom.Display.Wayland.Tester.set_raster_cache_reservation_for_test
      (display, second, 50);
    state := Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
      (display);
    Clair.Test.Assertions.assert_true
      (reporter,
       admitted and then state.reserved_bytes = 90,
       "Returned Wayland SHM capacity must be reusable exactly.");

    Guiyom.Display.Wayland.Tester.release_raster_cache_for_test (first);
    Guiyom.Display.Wayland.Tester.release_raster_cache_for_test (second);
    state := Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
      (display);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.reserved_bytes = 0 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 0,
       "Wayland SHM cache reservations must retire to exact zero.");
  end test_shm_cache_budget_is_exact_and_nonblocking;

  procedure test_shm_cleanup_uncertainty_retains_raster_budget
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.Wayland.Context;
    budget_fixture :
      aliased Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
    cleanup_failed : Boolean;
    retained_bytes : Guiyom.Raster_Allocation_Byte_Count;
    state : Guiyom.Raster_Allocation.Budget_Snapshot;
  begin
    Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
      (display, budget_fixture, 100);

    Guiyom.Display.Wayland.Tester.exercise_uncertain_shm_cleanup_for_test
      (display,
       amount         => 64,
       cleanup_failed => cleanup_failed,
       retained_bytes => retained_bytes);

    state := Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
      (display);

    Clair.Test.Assertions.assert_true
      (reporter,
       cleanup_failed and then
       retained_bytes = 64 and then
       state.reserved_bytes = 0 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 0,
       "Uncertain Wayland SHM cleanup must fail native destruction while " &
       "retaining the exact Surface reservation until explicit test cleanup.");
  end test_shm_cleanup_uncertainty_retains_raster_budget;

  procedure test_pointer_modifier_snapshots
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Events.Standard_Modifier_Mask;
    use type Guiyom.Events.Input_Model_Id;
    use type Guiyom.Events.Observation_Coverage;
    use type Guiyom.Events.Modifier_State_Position;

    event_queue : aliased Guiyom.Events.Queue.Context;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Wayland.Context;
    window : constant Guiyom.Window_Handle := 16#0000_0001_0000_0001#;
    event : Guiyom.Events.Event;
    status : Clair.Status.Code;
    found : Boolean;
    probed : Boolean;
    queue_ready : Boolean := False;

    procedure cleanup is
      ignored : Clair.Status.Code;
    begin
      if queue_ready then
        ignored := Guiyom.Events.Queue.finalize (event_queue);
        queue_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind (display, channels'unchecked_access);
    status := Guiyom.Events.Queue.initialize (event_queue, capacity => 1);
    queue_ready := status = Clair.Status.OK;
    Clair.Test.Assertions.assert_true
      (reporter, queue_ready, "Wayland modifier snapshot queue must initialize.");
    if not queue_ready then
      return;
    end if;

    for phase in Interfaces.C.int range 0 .. 8 loop
      for pressed in Boolean loop
        status := Guiyom.Events.Queue.enqueue
          (event_queue,
           (kind => Guiyom.Events.Mouse_Enter,
            window_id => window, others => <>), found);
        if status /= Clair.Status.OK or else not found then
          raise Program_Error with "Wayland snapshot filler admission failed";
        end if;
        probed := probe_pointer_modifiers
          (display'address, Interfaces.Unsigned_64 (window),
           phase, Boolean'pos (pressed)) = 0;
        status := Guiyom.Events.Queue.dequeue (event_queue, event, found);
        if status /= Clair.Status.OK or else not found then
          raise Program_Error with "Wayland snapshot filler dequeue failed";
        end if;
        Guiyom.Display.Wayland.Tester.drain_native_events (display);
        status := Guiyom.Events.Queue.dequeue (event_queue, event, found);
        Clair.Test.Assertions.assert_true
          (reporter, probed and then status = Clair.Status.OK and then
           found and then
           event.kind = (if pressed then Guiyom.Events.Mouse_Button_Press
                         else Guiyom.Events.Mouse_Button_Release) and then
           event.window_id = window and then event.timestamp = 45,
           "Wayland button ingress must preserve both transition directions.");
        if found and then event.kind in
          Guiyom.Events.Mouse_Button_Press .. Guiyom.Events.Mouse_Button_Release
        then
          Clair.Test.Assertions.assert_true
            (reporter, Guiyom.Events.is_valid (event.button.modifiers) and then
             event.button.modifiers.state_position =
               Guiyom.Events.Relation_Unspecified,
             "Wayland callback-local state must not claim historical timing.");
          if phase = 2 or else phase = 3 or else phase = 8 then
            Clair.Test.Assertions.assert_true
              (reporter,
               event.button.modifiers.model_id =
                 Guiyom.Events.XKB_MODIFIER_MODEL_V1 and then
               event.button.modifiers.model_coverage = Guiyom.Events.Partial and then
               event.button.modifiers.standard_known = 16#03# and then
               event.button.modifiers.model_known = 16#00FF# and then
               event.button.modifiers.standard_active =
                 (if phase = 2 or else phase = 8 then 1 else 0) and then
               event.button.modifiers.model_active =
                 (if phase = 2 or else phase = 8 then 1 else 0),
               "Wayland copied snapshot must survive later XKB change/teardown.");
          else
            Clair.Test.Assertions.assert_true
              (reporter,
               event.button.modifiers.model_id = Guiyom.Events.NO_INPUT_MODEL and then
               event.button.modifiers.model_coverage = Guiyom.Events.Unavailable and then
               event.button.modifiers.standard_known = 0 and then
               event.button.modifiers.standard_active = 0 and then
               event.button.modifiers.model_known = 0 and then
               event.button.modifiers.model_active = 0,
               "Wayland absent or lost XKB authority must remain unavailable.");
          end if;
        end if;
      end loop;
    end loop;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_pointer_modifier_snapshots;

  procedure test_transient_mapping_transitions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first_map, stable_frame, remap, failure_preserved : Boolean;
  begin
    Guiyom.Display.Wayland.Tester.exercise_transient_mapping_for_test
      (first_map, stable_frame, remap, failure_preserved);
    Clair.Test.Assertions.assert_true(reporter, first_map, "First content map restores dependents");
    Clair.Test.Assertions.assert_true(reporter, stable_frame, "Ordinary frames do not rescan dependents");
    Clair.Test.Assertions.assert_true(reporter, remap, "Unmap and remap restore native relationships again");
    Clair.Test.Assertions.assert_true
      (reporter, failure_preserved, "Failed mapping publication retains its dependency barrier");
  end test_transient_mapping_transitions;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Transient first-content and remap boundaries",
       test_transient_mapping_transitions'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Wayland shifted Tab preserves native key provenance",
       test_shift_tab_native_projection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland pointer modifier snapshots preserve validity and copied facts",
       test_pointer_modifier_snapshots'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland SHM cache budget is exact and nonblocking",
       test_shm_cache_budget_is_exact_and_nonblocking'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland uncertain SHM cleanup retains raster ownership",
       test_shm_cleanup_uncertainty_retains_raster_budget'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland native size control exposes partial xdg-shell support",
       test_size_control_partial_capabilities_and_mapping'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland Clipboard plain-text contract is bounded and serial-gated",
       test_clipboard_plain_text_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland keyboard XKB source and modifier contract",
       test_keyboard_xkb_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland keyboard repeat ownership contract",
       test_keyboard_repeat_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland repeat timer failure policy is terminal",
       test_repeat_timer_failure_is_terminal'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland toplevel zero-size configure preserves client extent",
       test_toplevel_configure_zero_size_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland decoration mode negotiation contract",
       test_decoration_mode_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland client-side decoration preserves client geometry",
       test_csd_geometry_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland CSD raster scales independently of logical geometry",
       test_csd_scaled_raster_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland wheel accumulation saturates without signed overflow",
       test_wheel_accumulation_is_saturating'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland input teardown separates runtime detach from shutdown",
       test_input_teardown_distinguishes_runtime_and_shutdown'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland rounded CSD outline work is perimeter bounded",
       test_csd_outer_outline_work_is_perimeter_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland toplevel close callback preserves native close ownership",
       test_toplevel_close_callback_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland batched discrete ingress preserves backpressure order",
       test_wayland_batched_discrete_backpressure'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland control processing is bounded per backend opportunity",
       test_control_processing_is_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland control execution failure is terminal",
       test_control_execution_failure_is_terminal'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland Clipboard wakeup failure is terminal",
       test_clipboard_wakeup_failure_is_terminal'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland shutdown wake has a checked liveness fallback",
       test_shutdown_signal_uses_checked_fallback'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland teardown cleanup retains first-failure diagnostics",
       test_teardown_cleanup_diagnostics_preserve_first_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland presentation resource failure is terminal",
       test_backend_resource_failure_is_terminal'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland sever request retains optional HiDPI proxy fields",
       test_sever_retains_optional_scale_proxies'access);
  end run;

end Tests.Wayland_Contracts;
