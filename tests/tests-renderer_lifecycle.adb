-- ============================================================================
-- tests-renderer_lifecycle.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Ada.Unchecked_Conversion;
with Clair.Status;
with Guiyom.Render_Commands;
with Guiyom.Renderer;
with Guiyom.Renderer.Tester;
with Guiyom.Renderer_Factory;
with Interfaces;

package body Tests.Renderer_Lifecycle is

  use type Clair.Status.Code;
  use type Guiyom.Coord;
  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Renderer.Render_Target_Generation;

  procedure test_corner_geometry_preflight
    (reporter : in out Clair.Test.Reporter.Context)
  is
    -- The supported native ABIs use IEEE binary32 Float. These bit patterns
    -- inject non-finite command values without floating-point exceptions.
    function from_bits is new Ada.Unchecked_Conversion
      (Interfaces.Unsigned_32, Float);

    owner : aliased Guiyom.Renderer.Tester.Fault_Factory;
    factory : constant Guiyom.Renderer_Factory.Factory_Access :=
      Guiyom.Renderer.Tester.factory_access (owner);
    renderer : Guiyom.Renderer.Renderer_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    valid_command : constant Guiyom.Render_Commands.Command :=
      (action           => Guiyom.Render_Commands.Round_Rect_Corners,
       rrcx             => 0,
       rrcy             => 0,
       rrcw             => 7,
       rrch             => 4,
       rrc_radii        => (3.5, 3.5, 0.125, 0.125),
       rrc_fill_color   => Guiyom.COLOR_WHITE,
       rrc_border_color => Guiyom.COLOR_BLACK,
       rrc_border_width => 1);
    command : Guiyom.Render_Commands.Command := valid_command;
    status : Clair.Status.Code;
    rejected : Boolean;
    frames_before : Natural;

    procedure release_renderer is
    begin
      Guiyom.Render_Commands.clear (batch);
      if renderer /= null then
        status := factory.destroy_renderer (renderer);
        if status /= Clair.Status.OK then
          raise Program_Error with "corner test renderer release failed";
        end if;
      end if;
    end release_renderer;
  begin
    status := factory.create_renderer (16, 16, renderer);
    if status /= Clair.Status.OK or else renderer = null then
      raise Program_Error with "corner test renderer creation failed";
    end if;

    for probe in 1 .. 22 loop
      -- First publish a valid frame into the same slot. Rejection must revoke
      -- that provenance, without entering the native frame or executing even
      -- the valid command preceding the malformed command.
      Guiyom.Render_Commands.clear (batch);
      batch.commands.append (valid_command);
      renderer.draw_batch (batch, 0);
      Clair.Test.Assertions.assert_true
        (reporter,
         renderer.frame_target_generation (0) =
           renderer.current_target_generation,
         "Valid asymmetric corners must publish a complete frame.");
      frames_before :=
        Guiyom.Renderer.Tester.capture_fault_snapshot (owner).begin_frame_count;
      command := valid_command;
      case probe is
        when 1 => command.rrcw := 0;
        when 2 => command.rrch := 0;
        when 3 => command.rrcw := -1;
        when 4 => command.rrch := -1;
        when 5 => command.rrc_border_width := -1;
        when 6 => command.rrc_radii.top_left := -0.125;
        when 7 => command.rrc_radii.top_right := -0.125;
        when 8 => command.rrc_radii.bottom_right := -0.125;
        when 9 => command.rrc_radii.bottom_left := -0.125;
        when 10 => command.rrc_radii.top_left := from_bits (16#7FC0_0000#);
        when 11 => command.rrc_radii.top_right := from_bits (16#7FC0_0000#);
        when 12 => command.rrc_radii.bottom_right := from_bits (16#7FC0_0000#);
        when 13 => command.rrc_radii.bottom_left := from_bits (16#7FC0_0000#);
        when 14 => command.rrc_radii.top_left := from_bits (16#7F80_0000#);
        when 15 => command.rrc_radii.top_right := from_bits (16#7F80_0000#);
        when 16 => command.rrc_radii.bottom_right := from_bits (16#7F80_0000#);
        when 17 => command.rrc_radii.bottom_left := from_bits (16#7F80_0000#);
        when 18 => command.rrc_radii.top_right := 3.625;
        when 19 => command.rrc_radii := (0.125, 0.125, 3.625, 3.625);
        when 20 => command.rrc_radii.bottom_left := 0.625;
        when 21 => command.rrc_radii.bottom_right := 0.625;
        when 22 => command.rrc_radii.top_left := Float'last;
      end case;
      batch.commands.append (command);
      rejected := False;
      begin
        renderer.draw_batch (batch, 0);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then
         Guiyom.Renderer.Tester.capture_fault_snapshot (owner).
           begin_frame_count = frames_before and then
         renderer.frame_target_generation (0) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
         "Invalid corner geometry must fail before native frame entry: " &
         Integer'image (probe));
    end loop;

    Guiyom.Render_Commands.clear (batch);
    command := valid_command;
    command.rrc_radii := (others => 0.0);
    command.rrc_border_width := 0;
    batch.commands.append (command);
    renderer.draw_batch (batch, 0);
    Clair.Test.Assertions.assert_true
      (reporter,
       renderer.frame_target_generation (0) =
         renderer.current_target_generation,
       "Zero radii and zero border remain valid after rejected batches.");
    release_renderer;
  exception
    when others =>
      begin
        release_renderer;
      exception
        when others => null;
      end;
      raise;
  end test_corner_geometry_preflight;

  procedure test_triangle_geometry_and_preflight
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Render_Commands;
    function from_bits is new Ada.Unchecked_Conversion
      (Interfaces.Unsigned_32, Float);
    type Extents is array (Positive range <>) of Guiyom.Extent;
    owner : aliased Guiyom.Renderer.Tester.Fault_Factory;
    factory : constant Guiyom.Renderer_Factory.Factory_Access :=
      Guiyom.Renderer.Tester.factory_access (owner);
    renderer : Guiyom.Renderer.Renderer_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    command : Guiyom.Render_Commands.Command;
    status : Clair.Status.Code;
    rejected : Boolean;
    frames_before : Natural;
    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      if renderer /= null then
        status := factory.destroy_renderer (renderer);
        if status /= Clair.Status.OK then
          raise Program_Error with "triangle renderer cleanup failed";
        end if;
      end if;
    end cleanup;
  begin
    status := factory.create_renderer (32, 32, renderer);
    if status /= Clair.Status.OK or else renderer = null then
      raise Program_Error with "triangle renderer creation failed";
    end if;
    for size of Extents'[0, 1, 2, 11, 12, 13, Guiyom.Extent'last] loop
      for facing in Direction loop
        clear (batch);
        append_direction_triangle
          (batch, (x => -10, y => -12, width => size, height => size),
           8, facing, Guiyom.COLOR_BLACK);
        if size = 0 then
          Clair.Test.Assertions.assert_true
            (reporter, batch.commands.is_empty,
             "Empty bounds must omit the triangle.");
        else
          command := batch.commands.first_element;
          declare
            points : constant Triangle_Points := command.triangle_points;
            half : constant Float := Float(Guiyom.Extent'min (size, 8)) / 2.0;
            phase : constant Float := Float(size mod 2) / 2.0;
            vertical : constant Boolean := facing in Up | Down;
          begin
            Clair.Test.Assertions.assert_true
              (reporter,
               command.triangle_x = -10 + size / 2 and then
               command.triangle_y = -12 + size / 2 and then
               (if vertical then
                  points(1).x = phase and then
                  points(2).x + points(3).x = 2.0 * phase and then
                  abs (points(2).x - points(3).x) = 2.0 * half and then
                  points(2).y = points(3).y and then
                  points(1).y + points(2).y = 2.0 * phase
                else
                  points(1).y = phase and then
                  points(2).y + points(3).y = 2.0 * phase and then
                  abs (points(2).y - points(3).y) = 2.0 * half and then
                  points(2).x = points(3).x and then
                  points(1).x + points(2).x = 2.0 * phase),
               "Triangle bounds and symmetry must preserve half units at " &
               "odd, even, tiny, negative-origin and extreme allocations.");
          end;
          renderer.draw_batch (batch, 0);
        end if;
      end loop;
    end loop;

    for probe in 1 .. 10 loop
      clear (batch);
      append_direction_triangle
        (batch, (0, 0, 13, 13), 8, Up, Guiyom.COLOR_BLACK);
      renderer.draw_batch (batch, 0);
      frames_before :=
        Guiyom.Renderer.Tester.capture_fault_snapshot (owner).begin_frame_count;
      command := batch.commands.first_element;
      case probe is
        when 1 .. 3 =>
          command.triangle_points(probe).x := from_bits (16#7FC0_0000#);
        when 4 .. 6 =>
          command.triangle_points(probe - 3).y := from_bits (16#7F80_0000#);
        when 7 =>
          command.triangle_points(1).x := from_bits (16#FF80_0000#);
        when 8 =>
          command.triangle_points(2) := command.triangle_points(1);
        when 9 =>
          command.triangle_points := [(0.0, 0.0), (1.0, 1.0), (2.0, 2.0)];
        when 10 =>
          command.triangle_points := [others => (0.0, 0.0)];
      end case;
      batch.commands.append (command);
      rejected := False;
      begin
        renderer.draw_batch (batch, 0);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then
         Guiyom.Renderer.Tester.capture_fault_snapshot (owner).
           begin_frame_count = frames_before and then
         renderer.frame_target_generation (0) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
         "Malformed triangles must revoke the frame before native entry.");
    end loop;
    for probe in 1 .. 2 loop
      clear (batch);
      rejected := False;
      begin
        append_direction_triangle
          (batch,
           (x => (if probe = 1 then Guiyom.Coord'last else 0),
            y => 0, width => (if probe = 1 then 8 else -1), height => 8),
           8, Up, Guiyom.COLOR_BLACK);
      exception
        when Constraint_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then batch.commands.is_empty,
         "Overflowing placement and negative bounds must fail atomically.");
    end loop;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_triangle_geometry_and_preflight;

  procedure cleanup (ctx : in out Guiyom.Renderer.Context) is
  begin
    if Guiyom.Renderer.Tester.has_worker (ctx) then
      Guiyom.Renderer.stop_loop (ctx);
    end if;
  end cleanup;

  procedure test_renderer_worker_lifecycle_restart
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx      : aliased Guiyom.Renderer.Context;
    delegate : constant Guiyom.Renderer.Display_Delegate := (others => <>);
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Renderer.Tester.has_worker (ctx),
       False,
       "Renderer context must not have a worker before start_loop.");

    Guiyom.Renderer.start_loop (ctx, delegate);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Renderer.Tester.has_worker (ctx),
       True,
       "start_loop must create a renderer worker.");

    Guiyom.Renderer.stop_loop (ctx);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Renderer.Tester.has_worker (ctx),
       False,
       "stop_loop must clear the renderer worker handle.");

    Guiyom.Renderer.start_loop (ctx, delegate);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Renderer.Tester.has_worker (ctx),
       True,
       "start_loop must create a worker after stop_loop.");

    Guiyom.Renderer.stop_loop (ctx);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Renderer.Tester.has_worker (ctx),
       False,
       "final stop_loop must clear the renderer worker handle.");

  exception
    when others =>
      cleanup (ctx);
      raise;
  end test_renderer_worker_lifecycle_restart;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Triangle symmetry and render preflight",
       test_triangle_geometry_and_preflight'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Corner geometry rejection preserves frame lifecycle",
       test_corner_geometry_preflight'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Renderer worker lifecycle restart",
       test_renderer_worker_lifecycle_restart'access);
  end run;

end Tests.Renderer_Lifecycle;
