-- ============================================================================
-- tests-text_layout_geometry.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Text_Layout_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Text_Layout;

package body Tests.Text_Layout_Geometry is

  use type Guiyom.Text_Layout_Factory.Factory_Access;

  use type Clair.Status.Code;
  use type Guiyom.Coord;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout.Text_Affinity;
  use type Guiyom.Text_Layout.Text_Direction;

  procedure test_backend_neutral_range_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    profile : Guiyom.Rendering_Profile.Profile_Access := null;
    layout  : Guiyom.Text_Layout.Layout_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    status  : Clair.Status.Code;
    profile_lease : Guiyom.Rendering_Profile.Profile_Lease;

    procedure cleanup is
    begin
      if layout /= null and then factory /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Text_Layout_Factory.destroy_layout (factory.all, layout);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;

      if Guiyom.Rendering_Profile.is_active (profile_lease) and then
         not Guiyom.Rendering_Profile.has_fault (profile_lease)
      then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Rendering_Profile.release (profile_lease);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;

      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
            (profile_fixture);
        pragma unreferenced (ignored);
      begin
        null;
      end;
    exception
      when others =>
        null;
    end cleanup;
  begin
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (profile_fixture);
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(status),
       Integer(Clair.Status.OK),
       "The geometry test must create an owner-local Skia profile.");
    if status /= Clair.Status.OK then
      return;
    end if;
    profile := Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
      (profile_fixture);

    status := Guiyom.Rendering_Profile.acquire (profile.all, profile_lease);
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(status),
       Integer(Clair.Status.OK),
       "The Skia profile must acquire before concrete layout queries.");

    if status /= Clair.Status.OK then
      return;
    end if;
    factory := Guiyom.Text_Layout_Factory.from_provider
      (Guiyom.Rendering_Profile.get_text_layout_provider (profile_lease));
    status := Guiyom.Text_Layout_Factory.create_layout (factory.all, layout);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "The Skia Text Layout factory must create the geometry fixture.");
    if status /= Clair.Status.OK then
      cleanup;
      return;
    end if;
    layout.set_text ("Guiyom");
    layout.set_font_description
      (Guiyom.Fonts.create_description ("sans-serif"));
    layout.set_max_width (256);

    declare
      tight_boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
        layout.get_rects_for_range
          (start_idx   => 0,
           end_idx     => 1,
           height_mode => Guiyom.Text_Layout.Tight,
           width_mode  => Guiyom.Text_Layout.Tight);
      line_boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
        layout.get_rects_for_range
          (start_idx   => 0,
           end_idx     => 1,
           height_mode => Guiyom.Text_Layout.Include_Line_Spacing,
           width_mode  => Guiyom.Text_Layout.Max);
    begin
      Clair.Test.Assertions.assert_equal_boolean
        (reporter,
         tight_boxes'length > 0 and then line_boxes'length > 0,
         True,
         "Skia range queries must return neutral text-box arrays.");

      if tight_boxes'length > 0 then
        declare
          first_box : constant Guiyom.Text_Layout.Text_Box :=
            tight_boxes(tight_boxes'first);
        begin
          Clair.Test.Assertions.assert_equal_boolean
            (reporter,
             first_box.bounds.width > 0 and then
               first_box.bounds.height > 0,
             True,
             "Neutral text boxes must preserve positive logical bounds.");
          Clair.Test.Assertions.assert_equal_boolean
            (reporter,
             first_box.direction = Guiyom.Text_Layout.Left_To_Right,
             True,
             "Skia text direction must cross the neutral geometry boundary.");
        end;
      end if;

      layout.set_text ("xy");
      declare
        left_hit : constant Guiyom.Text_Layout.Text_Hit :=
          layout.get_text_position_at_coordinate (-1024, 0);
        right_hit : constant Guiyom.Text_Layout.Text_Hit :=
          layout.get_text_position_at_coordinate (1024, 0);
      begin
        Clair.Test.Assertions.assert_equal_natural
          (reporter, left_hit.position, 0,
           "Direct neutral hit testing must clamp before the first position.");
        Clair.Test.Assertions.assert_equal_natural
          (reporter, right_hit.position, 2,
           "Direct neutral hit testing must return the slice-local end " &
           "position.");
        Clair.Test.Assertions.assert_true
          (reporter,
           left_hit.affinity = Guiyom.Text_Layout.Upstream or else
             left_hit.affinity = Guiyom.Text_Layout.Downstream,
           "Direct neutral hit testing must preserve a valid affinity value.");
      end;

      declare
        full_boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
          layout.get_rects_for_range
            (start_idx   => 0,
             end_idx     => 2,
             height_mode => Guiyom.Text_Layout.Max,
             width_mode  => Guiyom.Text_Layout.Max);
        tail_boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
          layout.get_rects_for_range
            (start_idx   => 1,
             end_idx     => 2,
             height_mode => Guiyom.Text_Layout.Max,
             width_mode  => Guiyom.Text_Layout.Max);
      begin
        Clair.Test.Assertions.assert_equal_boolean
          (reporter,
           full_boxes'length > 0 and then tail_boxes'length > 0,
           True,
           "Overlapping Skia ranges must expose neutral geometry.");

        if full_boxes'length > 0 and then tail_boxes'length > 0 then
          declare
            full_last : constant Guiyom.Text_Layout.Text_Box :=
              full_boxes(full_boxes'last);
            tail_last : constant Guiyom.Text_Layout.Text_Box :=
              tail_boxes(tail_boxes'last);
          begin
            Clair.Test.Assertions.assert_equal_integer
              (reporter,
               Integer
                 (full_last.bounds.x + full_last.bounds.width),
               Integer
                 (tail_last.bounds.x + tail_last.bounds.width),
               "Ranges sharing a native right edge must preserve one neutral " &
               "rounded right edge.");
          end;
        end if;
      end;

      declare
        emoji : constant String :=
          [Character'Val (16#F0#), Character'Val (16#9F#),
           Character'Val (16#98#), Character'Val (16#80#)];
      begin
        layout.set_text ("A" & emoji);
        declare
          end_hit : constant Guiyom.Text_Layout.Text_Hit :=
            layout.get_text_position_at_coordinate (4096, 0);
        begin
          Clair.Test.Assertions.assert_equal_natural
            (reporter, end_hit.position, 3,
             "Neutral hit positions must use UTF-16 code-unit offsets for " &
             "supplementary scalars.");
        end;
      end;
    end;

    status := Guiyom.Text_Layout_Factory.destroy_layout (factory.all, layout);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "The Skia Text Layout factory must destroy its geometry fixture.");
    status := Guiyom.Rendering_Profile.release (profile_lease);
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(status),
       Integer(Clair.Status.OK),
       "The Skia profile must release after layout geometry queries.");

    if Guiyom.Rendering_Profile.is_active (profile_lease) then
      cleanup;
    end if;
  exception
    when others =>
      cleanup;
      raise;
  end test_backend_neutral_range_geometry;

  procedure test_wrap_policy_is_truthful
    (reporter : in out Clair.Test.Reporter.Context)
  is
    LONG_TEXT_LENGTH : constant Positive := 8_192;

    function make_long_wrappable_text return String is
      result : String (1 .. LONG_TEXT_LENGTH);
    begin
      for index in result'range loop
        result(index) := (if index mod 3 = 0 then ' ' else 'W');
      end loop;
      return result;
    end make_long_wrappable_text;

    long_text : constant String := make_long_wrappable_text;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    profile : Guiyom.Rendering_Profile.Profile_Access := null;
    layout  : Guiyom.Text_Layout.Layout_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    status  : Clair.Status.Code;
    profile_lease : Guiyom.Rendering_Profile.Profile_Lease;

    procedure cleanup is
    begin
      if layout /= null and then factory /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Text_Layout_Factory.destroy_layout (factory.all, layout);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;

      if Guiyom.Rendering_Profile.is_active (profile_lease) and then
         not Guiyom.Rendering_Profile.has_fault (profile_lease)
      then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Rendering_Profile.release (profile_lease);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;

      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
            (profile_fixture);
        pragma unreferenced (ignored);
      begin
        null;
      end;
    exception
      when others =>
        null;
    end cleanup;
  begin
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (profile_fixture);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "Wrap-policy test must create an owner-local Skia profile.");
    if status /= Clair.Status.OK then
      return;
    end if;

    profile := Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
      (profile_fixture);
    status := Guiyom.Rendering_Profile.acquire (profile.all, profile_lease);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "Wrap-policy test must acquire the Skia profile.");
    if status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    factory := Guiyom.Text_Layout_Factory.from_provider
      (Guiyom.Rendering_Profile.get_text_layout_provider (profile_lease));
    status := Guiyom.Text_Layout_Factory.create_layout (factory.all, layout);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "The Skia Text Layout factory must create the geometry fixture.");
    if status /= Clair.Status.OK then
      cleanup;
      return;
    end if;
    layout.set_font_description
      (Guiyom.Fonts.create_description
         (family => "sans-serif", size => 32));
    layout.set_text ("alpha beta gamma delta");
    layout.set_max_width (32);
    layout.set_wrap_mode (Guiyom.Text_Layout.Word);

    declare
      wrapped_lines : constant Natural := layout.get_line_count;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, wrapped_lines > 1,
         "Word wrapping must honor a finite maximum width.");
    end;

    layout.set_wrap_mode (Guiyom.Text_Layout.None);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, layout.get_line_count, 1,
       "Wrap_Mode.None must disable soft wrapping at the same finite width.");

    layout.set_wrap_mode (Guiyom.Text_Layout.Word);
    Clair.Test.Assertions.assert_true
      (reporter, layout.get_line_count > 1,
       "Changing wrap policy must invalidate the concrete paragraph cache.");

    layout.set_text (long_text);
    layout.set_max_width (-1);
    declare
      long_extents : constant Guiyom.Text_Layout.Extents := layout.get_extents;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, long_extents.width > 100_000,
         "The sentinel regression text must exceed the retired finite width.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter, layout.get_line_count, 1,
         "Unconstrained width must not use a finite sentinel that wraps " &
         "long lines.");
    end;

    layout.set_text ("alpha" & Character'Val (10) & "beta");
    layout.set_max_width (1);
    layout.set_wrap_mode (Guiyom.Text_Layout.None);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, layout.get_line_count, 2,
       "No-wrap must preserve explicit hard line breaks while disabling " &
       "soft wraps.");

    status := Guiyom.Text_Layout_Factory.destroy_layout (factory.all, layout);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "The Skia Text Layout factory must destroy its geometry fixture.");
    status := Guiyom.Rendering_Profile.release (profile_lease);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "Wrap-policy test must release the Skia profile.");

    if Guiyom.Rendering_Profile.is_active (profile_lease) then
      cleanup;
    end if;
  exception
    when others =>
      cleanup;
      raise;
  end test_wrap_policy_is_truthful;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Typography range geometry remains backend neutral",
       test_backend_neutral_range_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Typography wrap policy is truthful",
       test_wrap_policy_is_truthful'access);
  end run;

end Tests.Text_Layout_Geometry;
