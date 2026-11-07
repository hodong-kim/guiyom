-- ============================================================================
-- tests-paragraph_selection
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Fonts;
with Guiyom.Render_Commands;
with Guiyom.Render_Resources;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;
with Interfaces;
with System.Address_To_Access_Conversions;

package body Tests.Paragraph_Selection is
  use type Clair.Status.Code;
  use type Guiyom.Coord;
  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Renderer.Render_Target_Generation;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout.Extents;
  use type Guiyom.Text_Layout.Text_Hit;
  use type Guiyom.Text_Layout.Text_Box_Array;
  use type Interfaces.Unsigned_32;
  package Commands renames Guiyom.Render_Commands;
  WIDTH : constant := 512;
  HEIGHT : constant := 96;
  type Pixel_Buffer is array (0 .. WIDTH * HEIGHT - 1) of Interfaces.Unsigned_32;
  package Pixels is new System.Address_To_Access_Conversions (Pixel_Buffer);

  procedure check_native_selection (reporter : in out Clair.Test.Reporter.Context) is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease : Guiyom.Rendering_Profile.Profile_Lease;
    renderer : Guiyom.Renderer.Renderer_Access := null;
    factory : Guiyom.Renderer_Factory.Factory_Access;
    text_factory : Guiyom.Text_Layout_Factory.Factory_Access;
    layout : Guiyom.Text_Layout.Layout_Access := null;
    resource : Guiyom.Render_Resources.Paragraph_Reference;
    batch, transferred : Commands.Batch;
    rectangles : Commands.Rectangle_Vectors.Vector;
    fixture_ready : Boolean := False;
    procedure require_ok (value : Clair.Status.Code) is
    begin
      if value /= Clair.Status.OK then raise Program_Error with "Selection fixture provider operation failed"; end if;
    end require_ok;
    procedure clear_batch is
    begin
      Commands.clear (batch);
      batch.commands.Append
        (Commands.Command'(action => Commands.Clear, clear_color => Guiyom.COLOR_TRANSPARENT));
    end clear_batch;
    procedure retain_selected
      (background : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
       foreground : Guiyom.Color_RGBA := Guiyom.COLOR_WHITE) is
    begin
      layout.retain_paragraph_resource (resource);
      Commands.append_draw_selected_paragraph (batch, resource, 0, 0, rectangles, background, foreground);
    end retain_selected;
    procedure cleanup is
    begin
      Guiyom.Render_Resources.clear (resource);
      Commands.clear (batch);
      Commands.clear (transferred);
      if layout /= null then require_ok (text_factory.destroy_layout (layout)); end if;
      if renderer /= null then require_ok (Guiyom.Renderer_Factory.destroy_renderer (factory.all, renderer)); end if;
      if Guiyom.Rendering_Profile.is_active (lease) then require_ok (Guiyom.Rendering_Profile.release (lease)); end if;
      if fixture_ready then require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (fixture)); fixture_ready := False; end if;
    end cleanup;
  begin
    require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (fixture));
    fixture_ready := True;
    require_ok (Guiyom.Rendering_Profile.acquire
      (Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile(fixture).all, lease));
    factory := Guiyom.Renderer_Factory.from_provider (Guiyom.Rendering_Profile.get_graphics_provider(lease));
    text_factory := Guiyom.Text_Layout_Factory.from_provider
      (Guiyom.Rendering_Profile.get_text_layout_provider(lease));
    require_ok (Guiyom.Renderer_Factory.create_renderer (factory.all, WIDTH, HEIGHT, renderer));

    for kind in 1 .. 6 loop
      declare
        text : constant String := (case kind is
          when 1 => "office ffi AV",
          when 2 => "e" & Character'Val(16#CC#) & Character'Val(16#81#) & " combining",
          when 3 => Character'Val(16#D9#) & Character'Val(16#85#) & Character'Val(16#D8#) & Character'Val(16#B1#) & Character'Val(16#D8#) & Character'Val(16#AD#) & Character'Val(16#D8#) & Character'Val(16#A8#) & Character'Val(16#D8#) & Character'Val(16#A7#),
          when 4 => "abc " & Character'Val(16#D7#) & Character'Val(16#90#) & Character'Val(16#D7#) & Character'Val(16#91#) & Character'Val(16#D7#) & Character'Val(16#92#) & " 123",
          when 5 => "colored source",
          when others => Character'Val(16#F0#) & Character'Val(16#9F#) & Character'Val(16#98#) & Character'Val(16#80#));
        before_extents : Guiyom.Text_Layout.Extents;
        before_hit : Guiyom.Text_Layout.Text_Hit;
        before_lines : Natural;
        non_gray_ink, ink : Natural := 0;
        same_alpha, selected_white : Boolean := True;
      begin
        require_ok (text_factory.create_layout (layout));
        layout.set_text (text);
        layout.set_font_description (Guiyom.Fonts.create_description
          ((if kind = 6 then "Noto Color Emoji" else "DejaVu Sans"), 28));
        layout.set_text_color
          ((if kind = 5 then (255, 48, 24, 255) else Guiyom.COLOR_WHITE));
        layout.set_wrap_mode (Guiyom.Text_Layout.None);
        layout.set_max_width (-1);
        before_extents := layout.get_extents;
        before_hit := layout.get_text_position_at_coordinate (8, 8);
        before_lines := layout.get_line_count;
        declare
          before_boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
            layout.get_rects_for_range (0, 1, Guiyom.Text_Layout.Max, Guiyom.Text_Layout.Max);
        begin
          clear_batch;
          layout.retain_paragraph_resource (resource);
          Commands.append_draw_paragraph (batch, resource, 0, 0);
          renderer.draw_batch (batch, 0);
          clear_batch;
          rectangles.Clear;
          rectangles.Append (Guiyom.Rect'(0, 0, WIDTH, HEIGHT));
          retain_selected;
          rectangles.Clear;
          -- A snapshot owns its region independently of caller mutation.
          Commands.swap (transferred, batch);
          Commands.clear (batch);
          renderer.draw_batch (transferred, 1);
          declare
            normal : constant Pixels.Object_Pointer := Pixels.To_Pointer(renderer.get_pixels(0));
            selected : constant Pixels.Object_Pointer := Pixels.To_Pointer(renderer.get_pixels(1));
          begin
            for index in Pixel_Buffer'Range loop
              declare
                original : constant Interfaces.Unsigned_32 := normal(index);
                painted : constant Interfaces.Unsigned_32 := selected(index);
                alpha : constant Interfaces.Unsigned_32 := Interfaces.Shift_Right(original, 24);
                red : constant Interfaces.Unsigned_32 := Interfaces.Shift_Right(original, 16) and 255;
                green : constant Interfaces.Unsigned_32 := Interfaces.Shift_Right(original, 8) and 255;
                blue : constant Interfaces.Unsigned_32 := original and 255;
              begin
                same_alpha := same_alpha and then Interfaces.Shift_Right(painted, 24) = alpha;
                selected_white := selected_white and then
                  (painted and 255) = alpha and then
                  (Interfaces.Shift_Right(painted, 8) and 255) = alpha and then
                  (Interfaces.Shift_Right(painted, 16) and 255) = alpha;
                if alpha /= 0 then ink := ink + 1; end if;
                if red /= green or else green /= blue then
                  non_gray_ink := non_gray_ink + 1;
                end if;
              end;
            end loop;
          end;
          Clair.Test.Assertions.assert_true
            (reporter, ink > 0 and then same_alpha and then selected_white,
             "Selected foreground must preserve native glyph coverage and shape across complex text and colored source pixels.");
          Clair.Test.Assertions.assert_true
            (reporter, layout.get_extents = before_extents and then layout.get_line_count = before_lines and then
             layout.get_text_position_at_coordinate(8, 8) = before_hit and then
             layout.get_rects_for_range(0, 1, Guiyom.Text_Layout.Max, Guiyom.Text_Layout.Max) = before_boxes,
             "Selection painting must not mutate immutable paragraph shaping, hits or range geometry.");
          if kind = 5 then
            Clair.Test.Assertions.assert_true
              (reporter,
               non_gray_ink > 0,
               "Deterministic colored-text fixture must contain non-gray source " &
               "pixels before selection tinting.");
          elsif kind = 6 and then non_gray_ink = 0 then
            -- A named system color font is an external capability, not part of
            -- the paragraph-selection contract. Keep the native color-glyph
            -- probe when the host can render one, but do not let font inventory
            -- replace the deterministic colored-source regression above.
            Clair.Test.Reporter.info
              (reporter,
               "Native color-glyph baseline unavailable; deterministic " &
               "colored-source selection coverage remains active.");
          end if;
          Commands.clear (transferred);
          if kind = 1 then
            clear_batch;
            rectangles.Append (Guiyom.Rect'(0, 0, WIDTH, HEIGHT));
            retain_selected (Guiyom.COLOR_TRANSPARENT, (255, 255, 255, 128));
            renderer.draw_batch (batch, 1);
            declare
              normal : constant Pixels.Object_Pointer := Pixels.To_Pointer(renderer.get_pixels(0));
              selected : constant Pixels.Object_Pointer := Pixels.To_Pointer(renderer.get_pixels(1));
              correct_alpha : Boolean := True;
            begin
              for index in Pixel_Buffer'Range loop
                declare
                  expected : constant Integer := Integer
                    ((Interfaces.Shift_Right(normal(index), 24) * 128 + 127) / 255);
                  actual : constant Integer := Integer(Interfaces.Shift_Right(selected(index), 24));
                begin
                  correct_alpha := correct_alpha and then abs(actual - expected) <= 1;
                end;
              end loop;
              Clair.Test.Assertions.assert_true
                (reporter, correct_alpha, "Translucent foreground alpha must multiply glyph coverage without retaining old normal glyph pixels.");
            end;
            rectangles.Clear;
          end if;
        end;
        require_ok (text_factory.destroy_layout (layout));
      end;
    end loop;

    require_ok (text_factory.create_layout (layout));
    layout.set_text ("MMMMMMMM");
    layout.set_font_description (Guiyom.Fonts.create_description ("DejaVu Sans", 28));
    layout.set_text_color (Guiyom.COLOR_WHITE);
    layout.set_wrap_mode (Guiyom.Text_Layout.None);
    clear_batch;
    rectangles.Append (Guiyom.Rect'(0, 0, 64, HEIGHT));
    rectangles.Append (Guiyom.Rect'(32, 0, 64, HEIGHT));
    retain_selected ((0, 255, 0, 128), Guiyom.COLOR_BLACK);
    renderer.draw_batch (batch, 0);
    declare
      pixel : constant Interfaces.Unsigned_32 := Pixels.To_Pointer(renderer.get_pixels(0))(80 * WIDTH + 48);
    begin
      Clair.Test.Assertions.assert_true
        (reporter, Interfaces.Shift_Right(pixel, 24) = 128 and then
         (Interfaces.Shift_Right(pixel, 8) and 255) = 128,
         "Overlapping selection rectangles must fill their union once, without multiplying translucent background alpha.");
    end;

    clear_batch;
    batch.commands.Append
      (Commands.Command'(action => Commands.Scale,
       scales => (display_scale => (3, 2), text_scale_factor => (1, 1), font_scale => (3, 2))));
    layout.retain_paragraph_resource (resource);
    Commands.append_draw_paragraph (batch, resource, 0, 0);
    renderer.draw_batch (batch, 0);
    clear_batch;
    batch.commands.Append
      (Commands.Command'(action => Commands.Scale,
       scales => (display_scale => (3, 2), text_scale_factor => (1, 1), font_scale => (3, 2))));
    rectangles.Clear;
    rectangles.Append (Guiyom.Rect'(0, 0, 16, 64));
    rectangles.Append (Guiyom.Rect'(48, 0, 16, 64));
    retain_selected ((0, 255, 0, 255), Guiyom.COLOR_BLACK);
    renderer.draw_batch (batch, 1);
    declare
      normal : constant Pixels.Object_Pointer := Pixels.To_Pointer(renderer.get_pixels(0));
      selected : constant Pixels.Object_Pointer := Pixels.To_Pointer(renderer.get_pixels(1));
      unchanged : Boolean := True;
      changed : Natural := 0;
    begin
      for index in Pixel_Buffer'Range loop
        if (index mod WIDTH in 25 .. 70) or else index mod WIDTH >= 97 then
          unchanged := unchanged and then normal(index) = selected(index);
        elsif normal(index) /= selected(index) then
          changed := changed + 1;
        end if;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, unchanged and then changed > 0 and then renderer.get_save_count(1) = 1,
         "Disjoint selected regions under fractional scaling must preserve the normal pixels between them and restore transform state.");
    end;

    for extreme in 1 .. 2 loop
      clear_batch;
      rectangles.Clear;
      rectangles.Append
        (Guiyom.Rect'((if extreme = 1 then -1_000_000_000 else 1_000_000_000),
                      -1_000_000_000, 2_000_000_000, 2_000_000_000));
      retain_selected ((0, 255, 0, 255), Guiyom.COLOR_BLACK);
      renderer.draw_batch (batch, 1);
      Clair.Test.Assertions.assert_true
        (reporter, renderer.get_save_count(1) = 1 and then renderer.get_buffer_width(1) = WIDTH and then
         renderer.get_buffer_height(1) = HEIGHT,
         "Extreme/offscreen regions must remain viewport-clipped and restore all native canvas state.");
    end loop;

    clear_batch;
    rectangles.Clear;
    for index in 1 .. Commands.MAX_PARAGRAPH_SELECTION_RECTS loop
      pragma Unreferenced (index);
      rectangles.Append (Guiyom.Rect'(0, 0, 1, 1));
    end loop;
    retain_selected ((0, 255, 0, 255), Guiyom.COLOR_BLACK);
    renderer.draw_batch (batch, 0);
    Clair.Test.Assertions.assert_true
      (reporter, renderer.frame_target_generation(0) = renderer.current_target_generation,
       "The exact bounded region ceiling must render successfully without per-rectangle paragraph replay.");
    rectangles.Append (Guiyom.Rect'(0, 0, 1, 1));
    declare
      rejected : Boolean := False;
    begin
      begin
        renderer.draw_selected_paragraph
          (Guiyom.Render_Resources.snapshot(batch.paragraph_resources, 1).handle,
           0, 0, rectangles, Guiyom.COLOR_WHITE, Guiyom.COLOR_BLACK);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then renderer.get_save_count(0) = 1,
         "Direct backend dispatch must enforce the region count before allocating its temporary array.");
    end;

    for invalid in 1 .. 5 loop
      clear_batch;
      rectangles.Clear;
      rectangles.Append (Guiyom.Rect'(0, 0, 1, 1));
      retain_selected;
      declare
        command : Commands.Command := batch.commands.Last_Element;
        rejected : Boolean := False;
      begin
        case invalid is
          when 1 => command.selection_rectangles.Clear;
          when 2 => command.selection_rectangles.Replace_Element (1, Guiyom.Rect'(0, 0, -1, 1));
          when 3 => command.selection_rectangles.Replace_Element (1, Guiyom.Rect'(Guiyom.Coord'Last, 0, 1, 1));
          when 4 => command.selected_paragraph_resource_index := 0;
          when others =>
            for index in 1 .. Commands.MAX_PARAGRAPH_SELECTION_RECTS loop
              pragma Unreferenced (index);
              command.selection_rectangles.Append (Guiyom.Rect'(0, 0, 1, 1));
            end loop;
        end case;
        batch.commands.Replace_Element (batch.commands.Last_Index, command);
        begin renderer.draw_batch (batch, 0); exception when Program_Error => rejected := True; end;
        Clair.Test.Assertions.assert_true
          (reporter, rejected and then renderer.frame_target_generation(0) = Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
           "Malformed selection payload must fail whole-batch preflight and revoke frame provenance before native drawing.");
      end;
    end loop;

    clear_batch;
    rectangles.Clear;
    rectangles.Append (Guiyom.Rect'(0, 0, WIDTH, HEIGHT));
    retain_selected ((0, 255, 0, 255), Guiyom.COLOR_BLACK);
    require_ok (text_factory.destroy_layout (layout));
    renderer.draw_batch (batch, 0);
    Clair.Test.Assertions.assert_true
      (reporter, renderer.frame_target_generation(0) = renderer.current_target_generation,
       "The transferred paragraph lease must remain renderable after the producer Layout is destroyed.");
    declare
      painted : constant Pixels.Object_Pointer := Pixels.To_Pointer(renderer.get_pixels(0));
      dark_ink : Natural := 0;
      no_white_leak : Boolean := True;
    begin
      for pixel of painted.all loop
        if pixel = 16#FF00_0000# then dark_ink := dark_ink + 1; end if;
        no_white_leak := no_white_leak and then (pixel and 16#00FF_00FF#) = 0;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, dark_ink > 0 and then no_white_leak,
         "Black selected foreground over green background must replace white normal glyphs without a white antialias halo.");
    end;
    Guiyom.Render_Resources.acquire (batch.paragraph_resources, 1, resource);
    clear_batch;
    Commands.append_draw_paragraph (batch, resource, 0, 0);
    renderer.draw_batch (batch, 1);
    declare
      normal : constant Pixels.Object_Pointer := Pixels.To_Pointer(renderer.get_pixels(1));
      white : Boolean := True;
      ink : Natural := 0;
    begin
      for pixel of normal.all loop
        declare
          alpha : constant Interfaces.Unsigned_32 := Interfaces.Shift_Right(pixel, 24);
        begin
          white := white and then (pixel and 255) = alpha and then
            (Interfaces.Shift_Right(pixel, 8) and 255) = alpha and then
            (Interfaces.Shift_Right(pixel, 16) and 255) = alpha;
          if alpha /= 0 then ink := ink + 1; end if;
        end;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, white and then ink > 0,
         "Selected painting must not mutate the shared paragraph foreground or leak a color filter into a later normal draw.");
    end;
    cleanup;
  exception
    when others => cleanup; raise;
  end check_native_selection;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Native paragraph selection preserves shape, ownership and bounded raster work", check_native_selection'Access);
  end run;
end Tests.Paragraph_Selection;
