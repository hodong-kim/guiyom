-- ============================================================================
-- tests-renderer_snapshot_races.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Clair.Test.Assertions;
with Guiyom.Renderer;
with Guiyom.Renderer.Frontend;
with Guiyom.Renderer.Tester;
with Guiyom.Protocol.Window_Control;
with Interfaces;
with System;

package body Tests.Renderer_Snapshot_Races is

  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Frame_Index;
  use type Guiyom.Window_Handle;
  use type Guiyom.Protocol.Window_Control.Configuration_Revision;
  use type System.Address;

  TEST_TIMEOUT        : constant Duration := 2.0;
  TEST_HANDLE         : constant Guiyom.Window_Handle := 1;
  TEST_WIDTH          : constant Integer := 640;
  TEST_HEIGHT         : constant Integer := 480;
  INITIAL_MARKER : constant Guiyom.Color_RGBA :=
    (red => 16#22#, green => 16#33#, blue => 16#44#, alpha => 16#11#);
  UPDATE_COUNT : constant Positive := 64;
  FINAL_MARKER : constant Guiyom.Color_RGBA :=
    (red => 0, green => 0, blue => Interfaces.Unsigned_8(UPDATE_COUNT), alpha => 16#A5#);
  TEST_CONFIGURATION_REVISION : constant
    Guiyom.Protocol.Window_Control.Configuration_Revision := 7;

  STORM_HANDLE    : constant Guiyom.Window_Handle := 11;
  PROGRESS_HANDLE : constant Guiyom.Window_Handle := 12;
  CANCELED_HANDLE : constant Guiyom.Window_Handle := 13;
  FOLLOWUP_HANDLE : constant Guiyom.Window_Handle := 14;
  STORM_MARKER : constant Guiyom.Color_RGBA :=
    (red => 0, green => 0, blue => 1, alpha => 16#B1#);
  PROGRESS_MARKER : constant Guiyom.Color_RGBA :=
    (red => 0, green => 0, blue => 1, alpha => 16#B2#);
  FOLLOWUP_MARKER : constant Guiyom.Color_RGBA :=
    (red => 0, green => 0, blue => 1, alpha => 16#B3#);
  STORM_FINAL_MARKER : constant Guiyom.Color_RGBA :=
    (red => 0, green => 16#FF#, blue => 16#FF#, alpha => 16#B1#);
  STORM_WIDTH     : constant Integer := 800;
  STORM_HEIGHT    : constant Integer := 600;
  PROGRESS_WIDTH  : constant Integer := 1_200;
  PROGRESS_HEIGHT : constant Integer := 900;
  FOLLOWUP_WIDTH  : constant Integer := 1_024;
  FOLLOWUP_HEIGHT : constant Integer := 768;
  STORM_CONFIGURATION_REVISION : constant
    Guiyom.Protocol.Window_Control.Configuration_Revision := 19;
  PROGRESS_CONFIGURATION_REVISION : constant
    Guiyom.Protocol.Window_Control.Configuration_Revision := 23;
  FOLLOWUP_CONFIGURATION_REVISION : constant
    Guiyom.Protocol.Window_Control.Configuration_Revision := 29;

  type Batch_Observation is record
    batch_address : System.Address := System.NULL_ADDRESS;
    command_count : Natural := 0;
    action        : Guiyom.Render_Commands.Action := Guiyom.Render_Commands.None;
    marker        : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    handle        : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    target_width  : Integer := 0;
    target_height : Integer := 0;
    configuration_revision :
      Guiyom.Protocol.Window_Control.Configuration_Revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
    frame_index   : Guiyom.Frame_Index := 0;
  end record;

  type Probe_Snapshot is record
    callback_count : Natural := 0;
    first_before   : Batch_Observation;
    first_after    : Batch_Observation;
    latest         : Batch_Observation;
  end record;

  protected Snapshot_Probe is
    procedure reset;

    procedure begin_callback
      (observation : Batch_Observation;
       is_first    : out Boolean);

    entry wait_first_started;
    entry wait_release;
    procedure release_first;

    procedure finish_first (observation : Batch_Observation);
    entry wait_first_finished;
    entry wait_latest_seen;

    procedure get_snapshot (result : out Probe_Snapshot);
  private
    callback_count : Natural := 0;
    first_started  : Boolean := False;
    first_released : Boolean := False;
    first_finished : Boolean := False;
    latest_seen    : Boolean := False;
    first_before   : Batch_Observation;
    first_after    : Batch_Observation;
    latest         : Batch_Observation;
  end Snapshot_Probe;

  protected body Snapshot_Probe is
    procedure reset is
    begin
      callback_count := 0;
      first_started  := False;
      first_released := False;
      first_finished := False;
      latest_seen    := False;
      first_before   := (others => <>);
      first_after    := (others => <>);
      latest         := (others => <>);
    end reset;

    procedure begin_callback
      (observation : Batch_Observation;
       is_first    : out Boolean) is
    begin
      callback_count := callback_count + 1;
      is_first       := callback_count = 1;

      if is_first then
        first_before  := observation;
        first_started := True;
      else
        latest := observation;
        if observation.marker = FINAL_MARKER then
          latest_seen := True;
        end if;
      end if;
    end begin_callback;

    entry wait_first_started when first_started is
    begin
      null;
    end wait_first_started;

    entry wait_release when first_released is
    begin
      null;
    end wait_release;

    procedure release_first is
    begin
      first_released := True;
    end release_first;

    procedure finish_first (observation : Batch_Observation) is
    begin
      first_after    := observation;
      first_finished := True;
    end finish_first;

    entry wait_first_finished when first_finished is
    begin
      null;
    end wait_first_finished;

    entry wait_latest_seen when latest_seen is
    begin
      null;
    end wait_latest_seen;

    procedure get_snapshot (result : out Probe_Snapshot) is
    begin
      result.callback_count := callback_count;
      result.first_before   := first_before;
      result.first_after    := first_after;
      result.latest         := latest;
    end get_snapshot;
  end Snapshot_Probe;

  type Fairness_Snapshot is record
    callback_count        : Natural := 0;
    handoff_count         : Natural := 0;
    first_handoff_target  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    second_handoff_target : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    first                 : Batch_Observation;
    second         : Batch_Observation;
    third          : Batch_Observation;
    fourth         : Batch_Observation;
  end record;

  protected Fairness_Probe is
    procedure reset;
    procedure begin_callback
      (observation    : Batch_Observation;
       callback_index : out Positive);
    entry wait_first_started;
    entry wait_first_release;
    procedure release_first;
    entry wait_second_seen;
    entry wait_second_release;
    procedure release_second;
    entry wait_third_seen;
    entry wait_fourth_seen;
    procedure note_handoff (target_handle : Guiyom.Window_Handle);
    procedure get_snapshot (result : out Fairness_Snapshot);
  private
    callback_count        : Natural := 0;
    handoff_count         : Natural := 0;
    first_handoff_target  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    second_handoff_target : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    first_started         : Boolean := False;
    first_released  : Boolean := False;
    second_seen     : Boolean := False;
    second_released : Boolean := False;
    third_seen      : Boolean := False;
    fourth_seen     : Boolean := False;
    first           : Batch_Observation;
    second          : Batch_Observation;
    third           : Batch_Observation;
    fourth          : Batch_Observation;
  end Fairness_Probe;

  protected body Fairness_Probe is
    procedure reset is
    begin
      callback_count        := 0;
      handoff_count         := 0;
      first_handoff_target  := Guiyom.NULL_WINDOW_HANDLE;
      second_handoff_target := Guiyom.NULL_WINDOW_HANDLE;
      first_started         := False;
      first_released  := False;
      second_seen     := False;
      second_released := False;
      third_seen      := False;
      fourth_seen     := False;
      first           := (others => <>);
      second          := (others => <>);
      third           := (others => <>);
      fourth          := (others => <>);
    end reset;

    procedure begin_callback
      (observation    : Batch_Observation;
       callback_index : out Positive) is
    begin
      if callback_count = Natural'last then
        raise Program_Error with "Fairness callback count exhausted";
      end if;

      callback_count := callback_count + 1;
      callback_index := Positive(callback_count);

      case callback_count is
        when 1 =>
          first         := observation;
          first_started := True;
        when 2 =>
          second      := observation;
          second_seen := True;
        when 3 =>
          third      := observation;
          third_seen := True;
        when others =>
          fourth      := observation;
          fourth_seen := True;
      end case;
    end begin_callback;

    entry wait_first_started when first_started is
    begin
      null;
    end wait_first_started;

    entry wait_first_release when first_released is
    begin
      null;
    end wait_first_release;

    procedure release_first is
    begin
      first_released := True;
    end release_first;

    entry wait_second_seen when second_seen is
    begin
      null;
    end wait_second_seen;

    entry wait_second_release when second_released is
    begin
      null;
    end wait_second_release;

    procedure release_second is
    begin
      second_released := True;
    end release_second;

    entry wait_third_seen when third_seen is
    begin
      null;
    end wait_third_seen;

    entry wait_fourth_seen when fourth_seen is
    begin
      null;
    end wait_fourth_seen;

    procedure note_handoff (target_handle : Guiyom.Window_Handle) is
    begin
      if handoff_count = Natural'last then
        raise Program_Error with "Fairness handoff count exhausted";
      end if;

      handoff_count := handoff_count + 1;
      case handoff_count is
        when 1 =>
          first_handoff_target := target_handle;
        when 2 =>
          second_handoff_target := target_handle;
        when others =>
          null;
      end case;
    end note_handoff;

    procedure get_snapshot (result : out Fairness_Snapshot) is
    begin
      result.callback_count        := callback_count;
      result.handoff_count         := handoff_count;
      result.first_handoff_target  := first_handoff_target;
      result.second_handoff_target := second_handoff_target;
      result.first                 := first;
      result.second         := second;
      result.third          := third;
      result.fourth         := fourth;
    end get_snapshot;
  end Fairness_Probe;

  function observe_batch
    (handle        : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     batch         : access constant Guiyom.Render_Commands.Batch;
     frame_index   : Guiyom.Frame_Index)
  return Batch_Observation
  is
    result : Batch_Observation
           := (batch_address => batch.all'address,
       command_count => Natural(batch.commands.length),
       action        => Guiyom.Render_Commands.None,
       marker        => Guiyom.COLOR_TRANSPARENT,
       handle        => handle,
       target_width  => target_width,
       target_height => target_height,
       configuration_revision => configuration_revision,
       frame_index   => frame_index);
  begin
    if result.command_count > 0 then
      declare
        command : constant Guiyom.Render_Commands.Command := batch.commands(1);
      begin
        result.action := command.action;
        if command.action = Guiyom.Render_Commands.Clear then
          result.marker := command.clear_color;
        end if;
      end;
    end if;

    return result;
  end observe_batch;

  procedure render_probe_callback
    (user_data     : System.Address;
     handle        : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     batch         : access constant Guiyom.Render_Commands.Batch;
     frame_index   : Guiyom.Frame_Index)
  is
    pragma unreferenced (user_data);

    before   : Batch_Observation;
    after    : Batch_Observation;
    is_first : Boolean;
  begin
    before := observe_batch
      (handle, target_width, target_height, configuration_revision,
       batch, frame_index);
    Snapshot_Probe.begin_callback (before, is_first);

    if not is_first then
      return;
    end if;

    Snapshot_Probe.wait_release;
    after := observe_batch
      (handle, target_width, target_height, configuration_revision,
       batch, frame_index);
    Snapshot_Probe.finish_first (after);
  end render_probe_callback;

  procedure fairness_render_callback
    (user_data     : System.Address;
     handle        : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     batch         : access constant Guiyom.Render_Commands.Batch;
     frame_index   : Guiyom.Frame_Index)
  is
    pragma unreferenced (user_data);
    observation    : Batch_Observation;
    callback_index : Positive;
  begin
    observation := observe_batch
      (handle, target_width, target_height, configuration_revision,
       batch, frame_index);
    Fairness_Probe.begin_callback (observation, callback_index);
    case callback_index is
      when 1 =>
        Fairness_Probe.wait_first_release;
      when 2 =>
        Fairness_Probe.wait_second_release;
      when others =>
        null;
    end case;
  end fairness_render_callback;

  procedure fairness_handoff_callback
    (user_data     : System.Address;
     target_handle : Guiyom.Window_Handle)
  is
    pragma unreferenced (user_data);
  begin
    Fairness_Probe.note_handoff (target_handle);
  end fairness_handoff_callback;

  function marker_for_update (index : Positive) return Guiyom.Color_RGBA is
  begin
    return
      (red   => 0,
       green => 0,
       blue  => Interfaces.Unsigned_8(index),
       alpha => 16#A5#);
  end marker_for_update;

  procedure try_commit_marker
    (context       : aliased in out Guiyom.Renderer.Context;
     handle        : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     marker            : Guiyom.Color_RGBA;
     batch_address     : out System.Address;
     submitted         : out Boolean;
     retry_immediately : out Boolean)
  is
    batch : access Guiyom.Render_Commands.Batch;
  begin
    batch         :=
      Guiyom.Renderer.Frontend.acquire_write_buffer (context'access);
    batch_address := batch.all'address;
    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action      => Guiyom.Render_Commands.Clear,
          clear_color => marker));
    Guiyom.Renderer.Frontend.submit_write_buffer
      (context       => context'access,
       target_handle => handle,
       target_width  => target_width,
       target_height => target_height,
       configuration_revision => configuration_revision,
       submitted               => submitted,
       retry_immediately       => retry_immediately);
  end try_commit_marker;

  procedure commit_marker
    (context       : aliased in out Guiyom.Renderer.Context;
     marker        : Guiyom.Color_RGBA;
     batch_address : out System.Address)
  is
    submitted         : Boolean;
    retry_immediately : Boolean;
  begin
    try_commit_marker
      (context                => context,
       handle                 => TEST_HANDLE,
       target_width           => TEST_WIDTH,
       target_height          => TEST_HEIGHT,
       configuration_revision => TEST_CONFIGURATION_REVISION,
       marker                 => marker,
       batch_address          => batch_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);
    if not submitted or else retry_immediately then
      raise Program_Error with
        "Same-Surface snapshot update was unexpectedly deferred";
    end if;
  end commit_marker;

  function wait_first_started return Boolean is
  begin
    select
      Snapshot_Probe.wait_first_started;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_first_started;

  function wait_first_finished return Boolean is
  begin
    select
      Snapshot_Probe.wait_first_finished;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_first_finished;

  function wait_latest_seen return Boolean is
  begin
    select
      Snapshot_Probe.wait_latest_seen;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_latest_seen;

  function wait_fairness_first_started return Boolean is
  begin
    select
      Fairness_Probe.wait_first_started;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_fairness_first_started;

  function wait_fairness_second_seen return Boolean is
  begin
    select
      Fairness_Probe.wait_second_seen;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_fairness_second_seen;

  function wait_fairness_third_seen return Boolean is
  begin
    select
      Fairness_Probe.wait_third_seen;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_fairness_third_seen;

  function wait_fairness_fourth_seen return Boolean is
  begin
    select
      Fairness_Probe.wait_fourth_seen;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_fairness_fourth_seen;

  procedure require_reached
    (reporter : in out Clair.Test.Reporter.Context;
     reached  : Boolean;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_true (reporter, reached, message);
    if not reached then
      raise Program_Error with message;
    end if;
  end require_reached;

  procedure stop_renderer (context : in out Guiyom.Renderer.Context) is
  begin
    Snapshot_Probe.release_first;
    Fairness_Probe.release_first;
    Fairness_Probe.release_second;
    if Guiyom.Renderer.Tester.has_worker (context) then
      Guiyom.Renderer.stop_loop (context);
    end if;
  end stop_renderer;

  procedure test_committed_batch_is_immutable_during_producer_updates
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Renderer.Context;
    delegate : constant Guiyom.Renderer.Display_Delegate
             := (user_data => System.NULL_ADDRESS,
                 render    => render_probe_callback'access);
    initial_batch_address : System.Address;
    update_batch_address  : System.Address;
    consuming_address     : System.Address;
    producer_reused_read  : Boolean := False;
    snapshot              : Probe_Snapshot;
  begin
    Snapshot_Probe.reset;
    Guiyom.Renderer.start_loop (context, delegate);

    commit_marker (context, INITIAL_MARKER, initial_batch_address);
    require_reached
      (reporter,
       wait_first_started,
       "Renderer consumer must acquire the initial committed batch.");

    Snapshot_Probe.get_snapshot (snapshot);
    consuming_address := snapshot.first_before.batch_address;

    for index in 1 .. UPDATE_COUNT loop
      commit_marker (context, marker_for_update (index), update_batch_address);
      if update_batch_address = consuming_address then
        producer_reused_read := True;
      end if;
    end loop;

    Snapshot_Probe.release_first;
    require_reached
      (reporter,
       wait_first_finished,
       "Renderer consumer must finish the held committed batch.");
    require_reached
      (reporter,
       wait_latest_seen,
       "Renderer consumer must acquire the latest producer snapshot.");

    Guiyom.Renderer.stop_loop (context);
    Snapshot_Probe.get_snapshot (snapshot);

    Clair.Test.Assertions.assert_false
      (reporter,
       producer_reused_read,
       "Producer must never acquire the buffer held by the consumer.");

    Clair.Test.Assertions.assert_true
      (reporter,
       initial_batch_address = snapshot.first_before.batch_address,
       "Initial commit must be the batch acquired by the consumer.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       snapshot.first_before.command_count,
       1,
       "Initial committed batch must contain one command before blocking.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       snapshot.first_after.command_count,
       1,
       "Producer updates must not change the consuming command count.");

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.first_before.action = Guiyom.Render_Commands.Clear and then
       snapshot.first_after.action = Guiyom.Render_Commands.Clear,
       "The consuming command discriminant must remain unchanged.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.first_before.marker = INITIAL_MARKER and then
       snapshot.first_after.marker = INITIAL_MARKER,
       "The consuming command payload must remain immutable.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.first_before.batch_address =
         snapshot.first_after.batch_address,
       "Consumer must retain the same committed batch through the callback.");

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.first_before.handle = TEST_HANDLE and then
       snapshot.first_before.target_width = TEST_WIDTH and then
       snapshot.first_before.target_height = TEST_HEIGHT and then
       snapshot.first_before.configuration_revision =
         TEST_CONFIGURATION_REVISION,
       "Initial callback must observe the committed render-job metadata.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       snapshot.callback_count,
       2,
       "Blocked consumption must coalesce updates to the latest batch.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.latest.marker = FINAL_MARKER and then
       snapshot.latest.action = Guiyom.Render_Commands.Clear and then
       snapshot.latest.command_count = 1,
       "The next callback must consume the latest complete snapshot.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.latest.batch_address /= consuming_address and then
       snapshot.latest.frame_index /= snapshot.first_before.frame_index,
       "Latest snapshot must use a slot outside the consuming read slot.");
  exception
    when others =>
      stop_renderer (context);
      raise;
  end test_committed_batch_is_immutable_during_producer_updates;

  procedure test_surface_storm_cannot_supersede_unrelated_handoff
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Renderer.Context;
    delegate : constant Guiyom.Renderer.Display_Delegate :=
      (user_data => System.NULL_ADDRESS,
       render    => fairness_render_callback'access);
    initial_address          : System.Address;
    progress_address         : System.Address;
    update_address           : System.Address;
    storm_retry_address      : System.Address;
    followup_first_address   : System.Address;
    followup_deferred_address : System.Address;
    followup_final_address   : System.Address;
    submitted         : Boolean;
    retry_immediately : Boolean;
    storm_deferred    : Boolean := True;
    snapshot          : Fairness_Snapshot;
  begin
    Fairness_Probe.reset;
    Guiyom.Renderer.start_loop
      (self              => context,
       delegate          => delegate,
       handoff_available => fairness_handoff_callback'access);

    try_commit_marker
      (context                => context,
       handle                 => STORM_HANDLE,
       target_width           => STORM_WIDTH,
       target_height          => STORM_HEIGHT,
       configuration_revision => STORM_CONFIGURATION_REVISION,
       marker                 => STORM_MARKER,
       batch_address          => initial_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);
    Clair.Test.Assertions.assert_true
      (reporter,
       submitted and then not retry_immediately,
       "Initial storming-Surface batch must enter the handoff.");
    require_reached
      (reporter,
       wait_fairness_first_started,
       "Renderer must acquire the initial storming-Surface batch.");

    try_commit_marker
      (context                => context,
       handle                 => PROGRESS_HANDLE,
       target_width           => PROGRESS_WIDTH,
       target_height          => PROGRESS_HEIGHT,
       configuration_revision => PROGRESS_CONFIGURATION_REVISION,
       marker                 => PROGRESS_MARKER,
       batch_address          => progress_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);
    Clair.Test.Assertions.assert_true
      (reporter,
       submitted and then not retry_immediately,
       "Unrelated Surface must occupy the bounded ready handoff.");

    for index in 1 .. UPDATE_COUNT loop
      try_commit_marker
        (context                => context,
         handle                 => STORM_HANDLE,
         target_width           => STORM_WIDTH,
         target_height          => STORM_HEIGHT,
         configuration_revision => STORM_CONFIGURATION_REVISION,
         marker                 => marker_for_update (index),
         batch_address          => update_address,
         submitted              => submitted,
         retry_immediately      => retry_immediately);
      storm_deferred := storm_deferred and then
        not submitted and then not retry_immediately;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       storm_deferred,
       "Storming Surface must not supersede an unrelated ready batch.");

    Fairness_Probe.release_first;
    require_reached
      (reporter,
       wait_fairness_second_seen,
       "Unrelated Surface must reach Renderer before the deferred storm.");

    -- Model a retry wave whose Z-order reaches a later pending Surface before
    -- the exact deferred priority owner.  That Surface must request one
    -- coalesced follow-up rather than stealing the empty handoff.
    try_commit_marker
      (context                => context,
       handle                 => FOLLOWUP_HANDLE,
       target_width           => FOLLOWUP_WIDTH,
       target_height          => FOLLOWUP_HEIGHT,
       configuration_revision => FOLLOWUP_CONFIGURATION_REVISION,
       marker                 => FOLLOWUP_MARKER,
       batch_address          => followup_first_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);
    Clair.Test.Assertions.assert_true
      (reporter,
       not submitted and then retry_immediately,
       "Out-of-order retry must preserve the exact deferred priority.");

    try_commit_marker
      (context                => context,
       handle                 => STORM_HANDLE,
       target_width           => STORM_WIDTH,
       target_height          => STORM_HEIGHT,
       configuration_revision => STORM_CONFIGURATION_REVISION,
       marker                 => STORM_FINAL_MARKER,
       batch_address          => storm_retry_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);
    Clair.Test.Assertions.assert_true
      (reporter,
       submitted and then not retry_immediately,
       "Deferred Surface must receive the next available handoff.");

    -- Keep callback two blocked so the storm retry remains ready while the
    -- later Surface establishes the next bounded priority.
    try_commit_marker
      (context                => context,
       handle                 => FOLLOWUP_HANDLE,
       target_width           => FOLLOWUP_WIDTH,
       target_height          => FOLLOWUP_HEIGHT,
       configuration_revision => FOLLOWUP_CONFIGURATION_REVISION,
       marker                 => FOLLOWUP_MARKER,
       batch_address          => followup_deferred_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);
    Clair.Test.Assertions.assert_true
      (reporter,
       not submitted and then not retry_immediately,
       "Later Surface must become the next deferred priority.");

    Fairness_Probe.release_second;
    require_reached
      (reporter,
       wait_fairness_third_seen,
       "Deferred storming Surface must make bounded progress.");

    try_commit_marker
      (context                => context,
       handle                 => FOLLOWUP_HANDLE,
       target_width           => FOLLOWUP_WIDTH,
       target_height          => FOLLOWUP_HEIGHT,
       configuration_revision => FOLLOWUP_CONFIGURATION_REVISION,
       marker                 => FOLLOWUP_MARKER,
       batch_address          => followup_final_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);
    Clair.Test.Assertions.assert_true
      (reporter,
       submitted and then not retry_immediately,
       "Chained deferred Surface must receive the next handoff.");
    require_reached
      (reporter,
       wait_fairness_fourth_seen,
       "Chained deferred Surface must make bounded progress.");

    Guiyom.Renderer.stop_loop (context);
    Fairness_Probe.get_snapshot (snapshot);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       snapshot.callback_count,
       4,
       "Fair handoff must consume all four ordered snapshots.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       snapshot.handoff_count,
       2,
       "Each occupied handoff release must emit one retry opportunity.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.first_handoff_target = STORM_HANDLE and then
       snapshot.second_handoff_target = FOLLOWUP_HANDLE,
       "Each renderer handoff callback must identify the exact deferred " &
       "generated Window target.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.first.handle = STORM_HANDLE and then
       snapshot.first.marker = STORM_MARKER and then
       snapshot.second.handle = PROGRESS_HANDLE and then
       snapshot.second.marker = PROGRESS_MARKER and then
       snapshot.third.handle = STORM_HANDLE and then
       snapshot.third.marker = STORM_FINAL_MARKER and then
       snapshot.fourth.handle = FOLLOWUP_HANDLE and then
       snapshot.fourth.marker = FOLLOWUP_MARKER,
       "Renderer callback order must preserve chained Surface progress.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.second.target_width = PROGRESS_WIDTH and then
       snapshot.second.target_height = PROGRESS_HEIGHT and then
       snapshot.second.configuration_revision =
         PROGRESS_CONFIGURATION_REVISION and then
       snapshot.fourth.configuration_revision =
         FOLLOWUP_CONFIGURATION_REVISION,
       "Unrelated Surface metadata must survive handoff saturation.");
    Clair.Test.Assertions.assert_true
      (reporter,
       initial_address /= progress_address and then
       storm_retry_address /= snapshot.first.batch_address and then
       update_address /= snapshot.first.batch_address and then
       followup_final_address = followup_deferred_address and then
       followup_first_address /= followup_final_address,
       "Producer must retain bounded slots outside the active read slot.");
  exception
    when others =>
      stop_renderer (context);
      raise;
  end test_surface_storm_cannot_supersede_unrelated_handoff;

  procedure test_canceled_deferred_surface_releases_priority
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Renderer.Context;
    ready_address     : System.Address;
    canceled_address  : System.Address;
    replacement_address : System.Address;
    submitted         : Boolean;
    retry_immediately : Boolean;
    canceled          : Boolean;
    repeated_cancel  : Boolean;
    idx              : Guiyom.Frame_Index;
    is_killed        : Boolean;
    handoff_released : Boolean;
  begin
    Guiyom.Renderer.reset (context);

    try_commit_marker
      (context                => context,
       handle                 => PROGRESS_HANDLE,
       target_width           => PROGRESS_WIDTH,
       target_height          => PROGRESS_HEIGHT,
       configuration_revision => PROGRESS_CONFIGURATION_REVISION,
       marker                 => PROGRESS_MARKER,
       batch_address          => ready_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);
    Clair.Test.Assertions.assert_true
      (reporter,
       submitted and then not retry_immediately,
       "Cancellation fixture must publish one ready Surface.");

    try_commit_marker
      (context                => context,
       handle                 => CANCELED_HANDLE,
       target_width           => STORM_WIDTH,
       target_height          => STORM_HEIGHT,
       configuration_revision => STORM_CONFIGURATION_REVISION,
       marker                 => STORM_MARKER,
       batch_address          => canceled_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);
    Clair.Test.Assertions.assert_false
      (reporter,
       submitted or else retry_immediately,
       "A different Surface must become deferred behind the ready batch.");

    Guiyom.Renderer.cancel_deferred_target (context, CANCELED_HANDLE, canceled);
    Guiyom.Renderer.cancel_deferred_target
      (context, CANCELED_HANDLE, repeated_cancel);

    Guiyom.Renderer.wait_new_frame (context, idx, is_killed, handoff_released);

    try_commit_marker
      (context                => context,
       handle                 => STORM_HANDLE,
       target_width           => STORM_WIDTH,
       target_height          => STORM_HEIGHT,
       configuration_revision => STORM_CONFIGURATION_REVISION,
       marker                 => STORM_FINAL_MARKER,
       batch_address          => replacement_address,
       submitted              => submitted,
       retry_immediately      => retry_immediately);

    Clair.Test.Assertions.assert_true
      (reporter,
       canceled and then not repeated_cancel,
       "Exact cancellation must release the priority only once.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not is_killed and then not handoff_released and then idx = 0,
       "Canceled priority must not emit a stale retry opportunity.");
    Clair.Test.Assertions.assert_true
      (reporter,
       submitted and then not retry_immediately and then
       replacement_address = canceled_address and then
       replacement_address /= ready_address,
       "A later Surface must reuse the canceled candidate slot.");

    Guiyom.Renderer.reset (context);
  exception
    when others =>
      Guiyom.Renderer.reset (context);
      raise;
  end test_canceled_deferred_surface_releases_priority;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Committed render batch remains immutable during producer updates",
       test_committed_batch_is_immutable_during_producer_updates'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Surface storm preserves unrelated Renderer handoff progress",
       test_surface_storm_cannot_supersede_unrelated_handoff'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Canceled deferred Surface releases Renderer handoff priority",
       test_canceled_deferred_surface_releases_priority'access);
  end run;

end Tests.Renderer_Snapshot_Races;
