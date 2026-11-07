-- ============================================================================
-- test_skia.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Ada.Text_IO;
with Interfaces;
with Guiyom.Render_Commands;
with Guiyom.Renderer.Skia;
with Guiyom.Renderer.Skia.Tester;
with System.Address_To_Access_Conversions;
with System.Storage_Elements;
with Skia.Graphics;
with Skia.Surface;
with Skia.Image_Info;
with Skia.Image;
with Skia.Data;
with Skia.Canvas;
with Skia.Paint;
with Skia.Color_Filter;
with Skia.Pixmap;
with Skia.Stream;
with Skia.Png_Encoder;

procedure test_skia
is
   surf   : Skia.Surface.Handle;
   canvas : Skia.Canvas.Handle;
   paint  : Skia.Paint.Handle;
   p_map  : Skia.Pixmap.Handle := Skia.Pixmap.Null_Handle;
   out_fs : Skia.Stream.WStream;
   options : Skia.Png_Encoder.Options;

   test_rect : constant Skia.Rect
             := (Left   => 100.0,
                 Top    => 100.0,
                 Right  => 540.0,
                 Bottom => 380.0);

   procedure check_encoded_image is
      use type Skia.Image.Handle;
      use type Skia.Data.Handle;
      data : constant Skia.Data.Handle :=
        Skia.Data.make_from_file_name ("result.png");
      image : Skia.Image.Handle := Skia.Image.NULL_HANDLE;
   begin
      if data = Skia.Data.NULL_HANDLE then
         raise Program_Error with "Encoded smoke result missing";
      end if;
      for alpha in Skia.Image.Premul .. Skia.Image.Unpremul loop
         image := Skia.Image.deferred_from_encoded_data
           (data, (has_value => True, value => alpha));
         if image = Skia.Image.NULL_HANDLE or else not Skia.Image.unique (image)
         then
            raise Program_Error with "Explicit image alpha or ownership failed";
         end if;
         Skia.Image.unref (image);
      end loop;
      image := Skia.Image.deferred_from_encoded_data
        (data, (has_value => True, value => Skia.Image.Opaque));
      if image /= Skia.Image.NULL_HANDLE then
         raise Program_Error with "Opaque alpha did not preserve native null";
      end if;
      image := Skia.Image.deferred_from_encoded_data
        (data, (has_value => False));
      Skia.Data.unref (data);
      if image = Skia.Image.NULL_HANDLE or else
         Skia.Image.get_width (image) /= 640
      then
         raise Program_Error with "Deferred image did not retain encoded Data";
      end if;
      Skia.Image.unref (image);
      Ada.Text_IO.put_line
        ("==> Optional image alpha and borrowed Data lifetime passed.");
   end check_encoded_image;

   procedure check_surface_failure is
      renderer : Guiyom.Renderer.Skia.Object;
      rejected : Boolean := False;
   begin
      renderer.initialize (8, 8);
      renderer.resize (8, 8);
      renderer.begin_frame (0);
      renderer.resize (Integer'Last, Integer'Last);
      begin
         renderer.begin_frame (0);
      exception
         when Guiyom.Renderer.Skia.Surface_Error => rejected := True;
      end;
      if not rejected then
         raise Program_Error with "Raster failure was not rejected";
      end if;
      renderer.resize (8, 8);
      renderer.begin_frame (0);
      renderer.end_frame;
      renderer.finalize;
   end check_surface_failure;

   procedure check_corner_pixels is
      type Positive_Array is array (Positive range <>) of Positive;
      use type Interfaces.Unsigned_32;
      use System.Storage_Elements;
      package Pixels is new System.Address_To_Access_Conversions
        (Interfaces.Unsigned_32);
      saved_count : Integer;
      renderer : Guiyom.Renderer.Skia.Object;
      canvas : Skia.Canvas.Handle;

      procedure check
        (x, y : Integer; expected : Interfaces.Unsigned_32)
      is
         offset : constant Storage_Offset :=
           Storage_Offset(y) *
             Storage_Offset(640 * 4) +
           Storage_Offset(x) * 4;
      begin
         if Pixels.To_Pointer
           (renderer.get_pixels (0) + offset).all /= expected
         then
            raise Program_Error with
              "Skia per-corner silhouette mismatch at" & Integer'image (x) &
              "," & Integer'image (y) & "; expected" &
              Interfaces.Unsigned_32'image (expected);
         end if;
      end check;
   begin
      -- Exercise native lowering, including fractional scale and odd widths.
      -- Probe solid black/white interiors, away from antialiased boundaries.
      renderer.initialize (640, 480);
      renderer.resize (640, 480);
      renderer.begin_frame (0);
      renderer.set_color (Guiyom.COLOR_BLACK);
      canvas := Guiyom.Renderer.Skia.Tester.get_canvas (renderer, 0);
      for width of Positive_Array'(12, 13, 80, 81) loop
         for scale_step in 4 .. 8 loop
            for direction in 0 .. 3 loop
               declare
                  scale : constant Float := Float(scale_step) / 4.0;
                  w : constant Float := Float(width);
                  h : constant Float := w;
                  cap : constant Float := w / 2.0;
                  horizontal : constant Boolean := direction >= 2;
                  trailing : constant Boolean := direction mod 2 = 1;
                  outer_start : constant Float :=
                    (if trailing then 0.0 else cap);
                  outer_end : constant Float :=
                    (if trailing then cap else 0.0);

                  procedure probe
                    (minor, major : Float; expected : Interfaces.Unsigned_32)
                  is
                     along : constant Float :=
                       (if trailing then h - 1.0 - major else major);
                     x : constant Float :=
                       (if horizontal then along else minor);
                     y : constant Float :=
                       (if horizontal then minor else along);
                  begin
                     check
                       (Integer(Float'Floor ((20.0 + x) * scale)),
                        Integer(Float'Floor ((20.0 + y) * scale)), expected);
                  end probe;
               begin
                  Skia.Canvas.clear (canvas, Skia.White);
                  saved_count := Skia.Canvas.save (canvas);
                  Skia.Canvas.scale (canvas, scale, scale);
                  renderer.fill_r_rect_corners
                    (20, 20, Guiyom.Coord(width), Guiyom.Coord(width),
                     (top_left => outer_start,
                      top_right =>
                        (if horizontal then outer_end else outer_start),
                      bottom_right => outer_end,
                      bottom_left =>
                        (if horizontal then outer_start else outer_end)));
                  Skia.Canvas.restore_to_count (canvas, saved_count);
                  renderer.end_frame;
                  probe (0.0, 0.0, 16#FFFF_FFFF#);
                  probe (w - 1.0, 0.0, 16#FFFF_FFFF#);
                  probe (cap, 2.0, 16#FF00_0000#);
                  probe (5.0, h - 5.0, 16#FF00_0000#);
                  probe (w - 6.0, h - 5.0, 16#FF00_0000#);
                  probe (cap, h / 2.0, 16#FF00_0000#);
                  -- The full-width extension ends in two square corners.
                  probe (0.0, h - 1.0, 16#FF00_0000#);
                  probe (w - 1.0, h - 1.0, 16#FF00_0000#);
               end;
            end loop;
         end loop;
      end loop;
      Ada.Text_IO.put_line
        ("==> Per-corner pixels: 80 shapes / 640 probes passed.");
   end check_corner_pixels;

   procedure check_triangle_pixels is
      use System.Storage_Elements;
      use Guiyom.Render_Commands;
      use type Guiyom.Coord;
      use type Interfaces.Unsigned_32;
      package Pixels is new System.Address_To_Access_Conversions
        (Interfaces.Unsigned_32);
      saved_count : Integer;
      renderer : Guiyom.Renderer.Skia.Object;
      canvas : Skia.Canvas.Handle;
      batch : Guiyom.Render_Commands.Batch;
      command : Guiyom.Render_Commands.Command;
      function intensity (x, y : Integer) return Integer is
         offset : constant Storage_Offset :=
           Storage_Offset(y) * Storage_Offset(640 * 4) +
           Storage_Offset(x) * 4;
      begin
         return Integer(Pixels.To_Pointer
           (renderer.get_pixels (0) + offset).all and 16#FF#);
      end intensity;
   begin
      renderer.initialize (640, 480);
      renderer.resize (640, 480);
      renderer.begin_frame (0);
      renderer.set_color (Guiyom.COLOR_BLACK);
      canvas := Guiyom.Renderer.Skia.Tester.get_canvas (renderer, 0);
      for extent in Guiyom.Coord range 5 .. 8 loop
         for scale_step in 4 .. 8 loop
            for facing in Direction loop
               declare
                  scale : constant Float := Float(scale_step) / 4.0;
                  vertical : constant Boolean := facing in Up | Down;
                  -- Skia analytic AA snaps edge Y to a quarter pixel
                  -- (SkAnalyticEdge::SnapY). Odd extents at odd quarter scales
                  -- put both mirrored edges on rounding ties. Bound that
                  -- coverage error separately from exact command geometry;
                  -- canonical 6/8-unit marks retain the strict mirror check.
                  coverage_tolerance : constant Integer :=
                    (if extent mod 2 = 1 and scale_step mod 2 = 1
                     then 64 else 4);
                  mass, moment : Long_Float := 0.0;
               begin
                  clear (batch);
                  append_direction_triangle
                    (batch, (0, 0, extent, extent), extent, facing,
                     Guiyom.COLOR_BLACK);
                  command := batch.commands.first_element;
                  Skia.Canvas.clear (canvas, Skia.White);
                  saved_count := Skia.Canvas.save (canvas);
                  Skia.Canvas.scale (canvas, scale, scale);
                  -- Put the exact symmetry axis on a device-pixel boundary.
                  -- Odd local sizes still exercise fractional vertex positions.
                  Skia.Canvas.translate
                    (canvas,
                     32.0 / scale - Float(extent mod 2) / 2.0,
                     32.0 / scale - Float(extent mod 2) / 2.0);
                  renderer.fill_triangle (0, 0, command.triangle_points);
                  Skia.Canvas.restore_to_count (canvas, saved_count);
                  renderer.end_frame;
                  if Integer'min
                    (Integer'min (intensity (31, 31), intensity (32, 31)),
                     Integer'min (intensity (31, 32), intensity (32, 32))) > 8
                  then
                     raise Program_Error with "triangle interior was not filled";
                  end if;
                  for along in 22 .. 41 loop
                     for across in 0 .. 9 loop
                        declare
                           a : constant Integer :=
                             (if vertical then intensity (31 - across, along)
                              else intensity (along, 31 - across));
                           b : constant Integer :=
                             (if vertical then intensity (32 + across, along)
                              else intensity (along, 32 + across));
                        begin
                           mass := mass + Long_Float(510 - a - b);
                           moment := moment + Long_Float(a - b) *
                             (Long_Float(across) + 0.5);
                           if abs (a - b) > coverage_tolerance then
                              raise Program_Error with
                                "triangle raster symmetry mismatch: " &
                                Direction'image (facing) &
                                Guiyom.Coord'image (extent) &
                                Integer'image (scale_step) &
                                Integer'image (a) & Integer'image (b);
                           end if;
                        end;
                     end loop;
                  end loop;
                  if mass = 0.0 or else abs (moment / mass) > 0.125 then
                     raise Program_Error with
                       "triangle raster center moved beyond one eighth pixel";
                  end if;
               end;
            end loop;
         end loop;
      end loop;
      clear (batch);
      Ada.Text_IO.put_line
        ("==> Filled triangles: 80 shapes / 16000 coverage pairs and centers passed.");
   end check_triangle_pixels;

   procedure check_geometry_state is
      use type Interfaces.Unsigned_32;
      use type Skia.Paint.Cap;
      use System.Storage_Elements;
      package Pixels is new System.Address_To_Access_Conversions
        (Interfaces.Unsigned_32);
      renderer : Guiyom.Renderer.Skia.Object;
      prior_width, after_width : Float;
      prior_cap, after_cap : Skia.Paint.Cap;
      type Pixel_Array is array (0 .. 4095) of Interfaces.Unsigned_32;
      reference : Pixel_Array;
      ink, gaps : Natural := 0;
      function pixel (x, y : Integer) return Interfaces.Unsigned_32 is
        (Pixels.To_Pointer
           (renderer.get_pixels (0) +
            Storage_Offset((y * 64 + x) * 4)).all);
   begin
      renderer.initialize (64, 64);
      renderer.resize (64, 64);
      renderer.begin_frame (0);
      renderer.set_color (Guiyom.COLOR_BLACK);
      Guiyom.Renderer.Skia.Tester.get_paint_stroke
        (renderer, prior_width, prior_cap);
      for width in 0 .. 1 loop
         renderer.clear (Guiyom.COLOR_WHITE);
         renderer.draw_dashed_r_rect (8, 8, 48, 48, 0, Guiyom.Coord(width));
         renderer.end_frame;
         for y in 0 .. 63 loop
            for x in 0 .. 63 loop
               if width = 0 then
                  reference(y * 64 + x) := pixel (x, y);
               elsif reference(y * 64 + x) /= pixel (x, y) then
                  raise Program_Error with "dash minimum-width changed";
               end if;
            end loop;
         end loop;
      end loop;
      for x in 10 .. 53 loop
         if pixel (x, 8) = 16#FFFF_FFFF# then
            gaps := gaps + 1;
         else
            ink := ink + 1;
         end if;
      end loop;
      if ink = 0 or else gaps = 0 or else
         pixel (32, 32) /= 16#FFFF_FFFF#
      then
         raise Program_Error with "dashed outline is not bounded and dashed";
      end if;
      for repeat in 1 .. 128 loop
         renderer.clear (Guiyom.COLOR_WHITE);
         renderer.draw_r_rect_corners
           (8, 8, 48, 48, (8.5, 4.25, 0.0, 2.5), 3);
         renderer.fill_triangle
           (16, 16, [(0.5, 0.25), (8.5, 0.25), (4.5, 8.25)]);
         renderer.draw_dashed_r_rect (8, 8, 48, 48, 4, 2);
      end loop;
      renderer.fill_rect (28, 28, 8, 8);
      renderer.end_frame;
      Guiyom.Renderer.Skia.Tester.get_paint_stroke
        (renderer, after_width, after_cap);
      if prior_width /= after_width or else prior_cap /= after_cap or else
         renderer.get_save_count (0) /= 1 or else
         pixel (31, 31) /= 16#FF00_0000#
      then
         raise Program_Error with "renderer geometry leaked native state";
      end if;
      Ada.Text_IO.put_line
        ("==> Renderer dash/outline/triangle state and 128 repeats passed.");
   end check_geometry_state;

   procedure check_line_pixels is
      use type Interfaces.Unsigned_32;
      use type Skia.Paint.Cap;
      use System.Storage_Elements;
      package Pixels is new System.Address_To_Access_Conversions
        (Interfaces.Unsigned_32);
      saved_count : Integer;

      function pixel (x, y : Integer) return Interfaces.Unsigned_32 is
         offset : constant Storage_Offset :=
           Storage_Offset(y) * Storage_Offset(Skia.Pixmap.get_row_bytes (p_map)) +
           Storage_Offset(x) * 4;
      begin
         return Pixels.To_Pointer(Skia.Pixmap.get_addr (p_map) + offset).all;
      end pixel;

      procedure observe is
      begin
         if not Skia.Surface.peek_pixels (surf, p_map) then
            raise Program_Error with "line pixels unavailable";
         end if;
      end observe;

      renderer : Guiyom.Renderer.Skia.Object;
      prior_width : Float;
      prior_cap : Skia.Paint.Cap;
      after_width : Float;
      after_cap : Skia.Paint.Cap;
   begin
      Skia.Paint.set_color (paint, Skia.Black);
      Skia.Paint.set_style (paint, Skia.Paint.Fill);
      Skia.Paint.set_anti_alias (paint, False);
      Skia.Paint.set_stroke_width (paint, 8.0);
      for cap in Skia.Paint.Cap loop
         Skia.Canvas.clear (canvas, Skia.White);
         Skia.Paint.set_stroke_cap (paint, cap);
         Skia.Canvas.draw_line (canvas, 20.0, 20.0, 40.0, 20.0, paint);
         observe;
         if pixel (30, 20) /= 16#FF00_0000# or else
            (pixel (17, 20) = 16#FF00_0000#) /=
              (cap /= Skia.Paint.Butt) or else
            (pixel (16, 16) = 16#FF00_0000#) /=
              (cap = Skia.Paint.Square)
         then
            raise Program_Error with "public line cap semantics changed";
         end if;
         if Skia.Paint.get_stroke_cap (paint) /= cap or else
            Skia.Paint.get_stroke_width (paint) /= 8.0
         then
            raise Program_Error with "public line mutated caller paint";
         end if;
      end loop;

      Skia.Paint.set_stroke_cap (paint, Skia.Paint.Butt);
      Skia.Paint.set_stroke_width (paint, 0.25);
      Skia.Paint.set_anti_alias (paint, True);
      Skia.Canvas.clear (canvas, Skia.White);
      Skia.Canvas.draw_line (canvas, 20.0, 20.5, 40.0, 20.5, paint);
      observe;
      if pixel (30, 20) = 16#FF00_0000# or else
         pixel (30, 20) = 16#FFFF_FFFF# or else
         Skia.Paint.get_stroke_width (paint) /= 0.25
      then
         raise Program_Error with "public line clamped subpixel width";
      end if;
      Skia.Paint.set_stroke_width (paint, 0.0);
      Skia.Canvas.clear (canvas, Skia.White);
      Skia.Canvas.draw_line (canvas, 20.0, 20.5, 40.0, 20.5, paint);
      observe;
      if pixel (30, 20) = 16#FFFF_FFFF# or else
         Skia.Paint.get_stroke_width (paint) /= 0.0
      then
         raise Program_Error with "public line lost zero-width hairline";
      end if;

      Skia.Canvas.clear (canvas, Skia.White);
      saved_count := Skia.Canvas.save (canvas);
      Skia.Canvas.scale (canvas, 4.0, 4.0);
      Skia.Canvas.draw_line (canvas, 5.0, 5.125, 10.0, 5.125, paint);
      Skia.Canvas.restore_to_count (canvas, saved_count);
      observe;
      if pixel (30, 20) = 16#FFFF_FFFF# or else
         pixel (30, 19) /= 16#FFFF_FFFF# or else
         pixel (30, 21) /= 16#FFFF_FFFF#
      then
         raise Program_Error with "hairline scaled beyond one device pixel";
      end if;

      renderer.initialize (64, 64);
      renderer.resize (64, 64);
      renderer.begin_frame (0);
      renderer.clear (Guiyom.COLOR_WHITE);
      renderer.set_color (Guiyom.COLOR_BLACK);
      Guiyom.Renderer.Skia.Tester.get_paint_stroke
        (renderer, prior_width, prior_cap);
      -- Repetition checks that line policy does not accumulate canvas/paint state.
      for iteration in 1 .. 10_000 loop
         renderer.draw_line (20, 20, 40, 20, 8);
      end loop;
      renderer.draw_line (20, 28, 40, 28, 0);
      renderer.fill_rect (10, 36, 8, 8);
      renderer.end_frame;
      Guiyom.Renderer.Skia.Tester.get_paint_stroke
        (renderer, after_width, after_cap);
      if after_width /= prior_width or else after_cap /= prior_cap then
         raise Program_Error with "renderer line leaked its paint policy";
      end if;
      declare
         address : constant System.Address := renderer.get_pixels (0);
         function native_pixel (x, y : Integer)
         return Interfaces.Unsigned_32 is
           (Pixels.To_Pointer
              (address + Storage_Offset((y * 64 + x) * 4)).all);
      begin
         if native_pixel (17, 20) /= 16#FF00_0000# or else
            native_pixel (30, 28) = 16#FFFF_FFFF# or else
            native_pixel (13, 39) /= 16#FF00_0000# or else
            renderer.get_save_count (0) /= 1
         then
            raise Program_Error with "Guiyom line policy/state regression";
         end if;
      end;
      Skia.Paint.set_stroke_width (paint, 0.0);
      Skia.Paint.set_stroke_cap (paint, Skia.Paint.Butt);
      Ada.Text_IO.put_line
        ("==> Public line caps/subpixel/hairline and 10000 renderer draws passed.");
   end check_line_pixels;

   procedure check_canvas_state is
      use type Interfaces.Unsigned_32;
      use type Skia.Canvas.Clip_Op;
      use System.Storage_Elements;
      package Pixels is new System.Address_To_Access_Conversions
        (Interfaces.Unsigned_32);
      base_count : constant Integer := Skia.Canvas.get_save_count (canvas);
      saved_count : Integer;
      layer_count : Integer;
      nested_count : Integer;

      function pixel (x, y : Integer) return Interfaces.Unsigned_32 is
         offset : constant Storage_Offset :=
           Storage_Offset(y) * Storage_Offset(Skia.Pixmap.get_row_bytes (p_map)) +
           Storage_Offset(x) * 4;
      begin
         return Pixels.To_Pointer(Skia.Pixmap.get_addr (p_map) + offset).all;
      end pixel;
   begin
      saved_count := Skia.Canvas.save (canvas);
      layer_count := Skia.Canvas.save_layer
        (canvas, 8.0, 8.0, 24.0, 24.0, Skia.Paint.NULL_HANDLE);
      nested_count := Skia.Canvas.save (canvas);
      if saved_count /= base_count or else layer_count /= base_count + 1 or else
         nested_count /= base_count + 2 or else
         Skia.Canvas.get_save_count (canvas) /= base_count + 3
      then
         raise Program_Error with "public save stack result was not preserved";
      end if;
      Skia.Canvas.restore_to_count (canvas, layer_count);
      if Skia.Canvas.get_save_count (canvas) /= base_count + 1 then
         raise Program_Error with "saveLayer result did not restore nested state";
      end if;
      Skia.Canvas.restore_to_count (canvas, saved_count);

      Skia.Paint.set_color (paint, Skia.Black);
      Skia.Paint.set_style (paint, Skia.Paint.Fill);
      Skia.Paint.set_anti_alias (paint, False);
      for operation in Skia.Canvas.Clip_Op loop
         for antialias in Boolean loop
            Skia.Canvas.clear (canvas, Skia.White);
            saved_count := Skia.Canvas.save (canvas);
            Skia.Canvas.clip_rect
              (canvas, 20.25, 20.25, 40.25, 40.25, operation, antialias);
            Skia.Canvas.draw_rect (canvas, 0.0, 0.0, 64.0, 64.0, paint);
            Skia.Canvas.restore_to_count (canvas, saved_count);
            if not Skia.Surface.peek_pixels (surf, p_map) then
               raise Program_Error with "clip pixels unavailable";
            end if;
            if (pixel (30, 30) = 16#FF00_0000#) /=
                 (operation = Skia.Canvas.Intersect) or else
               (pixel (10, 10) = 16#FF00_0000#) /=
                 (operation = Skia.Canvas.Difference)
            then
               raise Program_Error with "public clipping operation changed";
            end if;
            if (pixel (20, 30) /= 16#FF00_0000# and then
                pixel (20, 30) /= 16#FFFF_FFFF#) /= antialias
            then
               raise Program_Error with "public clipping AA input was ignored";
            end if;
            if Skia.Canvas.get_save_count (canvas) /= base_count then
               raise Program_Error with "clip check leaked canvas state";
            end if;
         end loop;
      end loop;
      Skia.Canvas.clear (canvas, Skia.White);
      Skia.Canvas.draw_rect (canvas, 8.0, 8.0, 16.0, 16.0, paint);
      if not Skia.Surface.peek_pixels (surf, p_map) or else
         pixel (10, 10) /= 16#FF00_0000#
      then
         raise Program_Error with "returned save count did not restore clip";
      end if;
      Skia.Paint.set_anti_alias (paint, True);
      Ada.Text_IO.put_line
        ("==> Save/saveLayer counts and all clip operation/AA pairs passed.");
   end check_canvas_state;

   procedure check_color_filters is
      use type Interfaces.Unsigned_32;
      use type Skia.Blend_Mode;
      use type Skia.Color_Filter.Handle;
      use System.Storage_Elements;
      package Pixels is new System.Address_To_Access_Conversions
        (Interfaces.Unsigned_32);
      type Mode_Array is array (Positive range <>) of Skia.Blend_Mode;
      filter : Skia.Color_Filter.Handle := Skia.Color_Filter.NULL_HANDLE;
      expected : Interfaces.Unsigned_32;

      function pixel return Interfaces.Unsigned_32 is
         offset : constant Storage_Offset :=
           12 * Storage_Offset(Skia.Pixmap.get_row_bytes (p_map)) + 12 * 4;
      begin
         return Pixels.To_Pointer(Skia.Pixmap.get_addr (p_map) + offset).all;
      end pixel;

      procedure draw_and_check (color : Interfaces.Unsigned_32) is
      begin
         Skia.Canvas.clear (canvas, Skia.White);
         Skia.Canvas.draw_rect (canvas, 8.0, 8.0, 24.0, 24.0, paint);
         if not Skia.Surface.peek_pixels (surf, p_map) or else
            pixel /= color
         then
            raise Program_Error with "public color-filter result mismatch";
         end if;
      end draw_and_check;
   begin
      Skia.Paint.set_color (paint, Skia.Blue);
      Skia.Paint.set_style (paint, Skia.Paint.Fill);
      for iteration in 1 .. 32 loop
         for mode of Mode_Array'(Skia.Src, Skia.Dst, Skia.Src_In) loop
            filter := Skia.Color_Filter.blend (Skia.Red, mode);
            Skia.Paint.set_color_filter (paint, filter);
            -- Paint retains its own native reference; release the caller's.
            Skia.Color_Filter.unref (filter);
            if filter /= Skia.Color_Filter.NULL_HANDLE then
               raise Program_Error with
                 "filter release did not clear ownership";
            end if;
            expected := (if mode = Skia.Dst then 16#FF00_00FF#
                         else 16#FFFF_0000#);
            draw_and_check (expected);
            Skia.Paint.set_color_filter (paint, Skia.Color_Filter.NULL_HANDLE);
            draw_and_check (16#FF00_00FF#);
         end loop;
      end loop;
      Skia.Paint.set_color (paint, Skia.make_color (128, 0, 0, 255));
      for mode of Mode_Array'(Skia.Src, Skia.Src_In) loop
         filter := Skia.Color_Filter.blend (Skia.Red, mode);
         Skia.Paint.set_color_filter (paint, filter);
         Skia.Color_Filter.unref (filter);
         Skia.Canvas.clear (canvas, Skia.Transparent);
         Skia.Canvas.draw_rect (canvas, 8.0, 8.0, 24.0, 24.0, paint);
         if not Skia.Surface.peek_pixels (surf, p_map) then
            raise Program_Error with "filter alpha pixels unavailable";
         end if;
         expected := (if mode = Skia.Src then 16#FFFF_0000#
                      else 16#8080_0000#);
         if pixel /= expected then
            raise Program_Error with
              "blend alpha mismatch" & Skia.Blend_Mode'Image (mode) &
              Interfaces.Unsigned_32'Image (pixel);
         end if;
         Skia.Paint.set_color_filter (paint, Skia.Color_Filter.NULL_HANDLE);
      end loop;
      Ada.Text_IO.put_line
        ("==> Public blend/alpha, retained filter and null-clear checks passed.");
   exception
      when others =>
         Skia.Color_Filter.unref (filter);
         Skia.Paint.set_color_filter (paint, Skia.Color_Filter.NULL_HANDLE);
         raise;
   end check_color_filters;

begin
   Ada.Text_IO.put_line ("==> Initializing Skia Engine...");
   Skia.Graphics.Initialize;

   declare
      in_fs : Skia.Stream.RStream :=
        Skia.Stream.Create_File_Read ("__guiyom_missing_stream_probe__.svg");
   begin
      if Skia.Stream.Is_Valid (in_fs) then
         Skia.Stream.destroy (in_fs);
         raise Program_Error with
           "Skia missing read stream unexpectedly reported valid";
      end if;
      Skia.Stream.destroy (in_fs);
   end;

   declare
      info : Skia.Image_Info.Handle :=
        Skia.Image_Info.make_n32_premul (640, 480);
   begin
      surf := Skia.Surface.raster (info, 0, System.Null_Address);
      Skia.Image_Info.destroy (info);
   end;
   canvas := Skia.Surface.Get_Canvas (surf);
   paint  := Skia.Paint.Create;
   p_map  := Skia.Pixmap.Create;

   check_surface_failure;
   check_corner_pixels;
   check_triangle_pixels;
   check_geometry_state;
   check_line_pixels;
   check_canvas_state;
   check_color_filters;
   options := Skia.Png_Encoder.create_options;

   Skia.Canvas.clear (canvas, Skia.White);
   Skia.Paint.set_color (paint, Skia.Red);
   Skia.Canvas.draw_rect (canvas, test_rect, paint);
   Ada.Text_IO.put_line ("==> Saving to result.png...");
   if Skia.Surface.Peek_Pixels (surf, p_map) then
      out_fs := Skia.Stream.Create_File ("result.png");
      if Skia.Stream.Is_Valid (out_fs) then
         if Skia.Png_Encoder.Encode (out_fs, p_map, options) then
            Ada.Text_IO.put_line ("    Success!");
         else
            raise Program_Error with "Failed to encode PNG.";
         end if;
      else
         raise Program_Error with "Failed to open file stream.";
      end if;
      Skia.Stream.destroy (out_fs);
   else
      raise Program_Error with "Failed to peek pixels.";
   end if;

   declare
      rejected : Boolean := False;
   begin
      begin
         declare
            encoded : constant Boolean := Skia.Png_Encoder.encode
              (Skia.Stream.NULL_STREAM, p_map, options);
            pragma Unreferenced (encoded);
         begin
            null;
         end;
      exception
         when Program_Error => rejected := True;
      end;
      if not rejected then
         raise Program_Error with "PNG null stream must not fabricate False";
      end if;
   end;
   check_encoded_image;
   Skia.Png_Encoder.destroy_options (options);
   Skia.Pixmap.destroy (p_map);
   Skia.Paint.destroy (paint);
   Skia.Surface.unref (surf);
   Skia.Graphics.purge_all_caches;
   Ada.Text_IO.put_line ("==> Done!");
end test_skia;
