-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
with Ada.Text_IO;
with Interfaces.C;
with System;
with Guiyom.Renderer.Skia;
with Guiyom.Render_Commands;

procedure test_skia_peek_failure is
  use type Interfaces.C.int;
  use type System.Address;
  use type Guiyom.Renderer.Render_Target_Generation;

  procedure arm
  with Import, Convention => C,
       External_Name => "guiyom_test_arm_peek_failure";
  function hits return Interfaces.C.int
  with Import, Convention => C, External_Name => "guiyom_test_peek_hits";
  function empty_on_entry return Interfaces.C.int
  with Import, Convention => C, External_Name => "guiyom_test_peek_empty";

  procedure arm_creation (mode : Interfaces.C.int)
  with Import, Convention => C,
       External_Name => "guiyom_test_arm_creation_failure";

  procedure check_creation_failure (mode : Interfaces.C.int) is
    renderer : Guiyom.Renderer.Renderer_Access :=
      Guiyom.Renderer.Renderer_Access(Guiyom.Renderer.Skia.create (8, 8));
    batch : Guiyom.Render_Commands.Batch;
    rejected : Boolean := False;
  begin
    arm_creation (mode);
    begin
      renderer.draw_batch (batch, 0);
    exception
      when Guiyom.Renderer.Skia.Surface_Error => rejected := mode = 1;
      when Program_Error => rejected := mode = 2;
    end;
    if not rejected or else
       renderer.get_pixels (0) /= System.Null_Address or else
       renderer.frame_target_generation (0) /=
         Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
    then
      raise Program_Error with "Surface construction failure misclassified";
    end if;
    renderer.draw_batch (batch, 0);
    if renderer.get_pixels (0) = System.Null_Address or else
       renderer.frame_target_generation (0) =
         Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
    then
      raise Program_Error with "Surface construction recovery failed";
    end if;
    renderer.finalize;
    Guiyom.Renderer.free (renderer);
  end check_creation_failure;

  renderer : Guiyom.Renderer.Renderer_Access :=
    Guiyom.Renderer.Renderer_Access(Guiyom.Renderer.Skia.create (8, 8));
  batch : Guiyom.Render_Commands.Batch;
  rejected : Boolean := False;
begin
  check_creation_failure (1);
  check_creation_failure (2);
  renderer.draw_batch (batch, 0);
  if renderer.get_pixels (0) = System.Null_Address or else
     renderer.frame_target_generation (0) =
       Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
  then
    raise Program_Error with "Initial frame missing";
  end if;
  arm;
  begin
    renderer.draw_batch (batch, 0);
  exception
    when Guiyom.Renderer.Skia.Surface_Error => rejected := True;
  end;
  if not rejected or else hits /= 1 or else empty_on_entry /= 1 or else
     renderer.get_pixels (0) /= System.Null_Address or else
     renderer.frame_target_generation (0) /=
       Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
  then
    raise Program_Error with "Failed peek published stale pixels/provenance";
  end if;
  renderer.draw_batch (batch, 0);
  if hits /= 1 or else renderer.get_pixels (0) = System.Null_Address or else
     renderer.frame_target_generation (0) =
       Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
  then
    raise Program_Error with "Same-slot recovery failed";
  end if;
  renderer.finalize;
  Guiyom.Renderer.free (renderer);
  Ada.Text_IO.Put_Line ("Skia Surface failure classification/ownership/provenance probe passed");
end test_skia_peek_failure;
