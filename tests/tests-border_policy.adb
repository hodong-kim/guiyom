-- ============================================================================
-- tests-border_policy.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with GNAT.OS_Lib;
with Ada.Exceptions;
with Ada.Unchecked_Conversion;
with Ada.Text_IO;
with Clair.Test.Assertions;
with Clair.Status;
with Interfaces;
with System.Address_To_Access_Conversions;
with Guiyom.C;
with Guiyom.Events;
with Guiyom.Menus;
with Guiyom.Render_Commands;
with Guiyom.Renderer;
with Guiyom.Renderer.Skia;
with Guiyom.Renderer.Skia.Tester;
with Skia.Paint;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Theme;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Image_Button;
with Guiyom.Widget.Check_Box;
with Guiyom.Widget.Radio_Button;
with Guiyom.Widget.Switch;
with Guiyom.Widget.Toggle_Base;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Combo_Box;
with Guiyom.Widget.Progress_Bar;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll_Area;
with Guiyom.Widget.Frame;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Menu_Bar;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Tester;
with Guiyom.Widget_Address_Testing;

package body Tests.Border_Policy is

  procedure stop_failed_fixture
    (primary, secondary : Ada.Exceptions.Exception_Occurrence) is
  begin
    begin
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        Ada.Exceptions.Exception_Information(secondary));
    exception
      when others => null;
    end;
    GNAT.OS_Lib.OS_Exit (1);
  end stop_failed_fixture;

  use type Guiyom.Coord;
  use type Skia.Paint.Cap;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Rect;
  use type Guiyom.Measure_Result;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Render_Commands.Command_Vectors.Vector;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Border_Policy;
  use type Guiyom.Widget.Border_Surface_Kind;
  use type Guiyom.Widget.Border_Display;
  use type Guiyom.Widget.Scroll_Bar.Orientation_Kind;
  use type Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy;
  use type Clair.Status.Code;
  use type Guiyom.C.C_Status;
  use type Guiyom.C.C_UInt32;
  use type Guiyom.C.C_Int64;
  use type Guiyom.Renderer.Renderer_Access;

  UNBOUNDED : constant Guiyom.Measure_Constraints :=
    (horizontal => (0, Guiyom.unbounded_limit),
     vertical => (0, Guiyom.unbounded_limit));
  INK : constant Guiyom.Color_RGBA := (37, 63, 91, 173);
  CUSTOM : constant Guiyom.Color_RGBA := (180, 27, 65, 128);

  function make_widget
    (index : Positive;
     scroll : not null Guiyom.Widget.Scroll.Context_Access)
  return Guiyom.Widget.Widget_Access
  is
    model : Guiyom.Menus.Menu_Model_Access;
    result : Guiyom.Widget.Widget_Access;
  begin
    case index is
      when 1 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Frame.create);
      when 2 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Button.create (""));
      when 3 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Image_Button.create ("unbound.svg", 8));
      when 4 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Check_Box.create (""));
      when 5 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Radio_Button.create (""));
      when 6 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Switch.create (""));
      when 7 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Text_Field.create);
      when 8 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Combo_Box.create);
      when 9 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Progress_Bar.create);
      when 10 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Scroll_Bar.create
          (Guiyom.Widget.Scroll_Bar.Vertical, scroll));
      when 11 => return Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Scroll_Bar.create
          (Guiyom.Widget.Scroll_Bar.Horizontal, scroll));
      when 12 | 13 =>
        model := Guiyom.Menus.create;
        if index = 12 then
          result := Guiyom.Widget.Widget_Access
            (Guiyom.Widget.Menu_Bar.create (model));
        else
          result := Guiyom.Widget.Widget_Access
            (Guiyom.Widget.Menu_View.create (model));
        end if;
        Guiyom.Menus.destroy (model);
        return result;
      when others => raise Program_Error;
    end case;
  end make_widget;

  procedure arrange
    (widget : not null Guiyom.Widget.Widget_Access;
     index : Positive) is
  begin
    widget.measure (UNBOUNDED);
    widget.arrange
      ((0, 0, (if index = 10 then 12 else 40),
               (if index = 11 then 12 else 32)));
  end arrange;

  function stroke_width (c : Guiyom.Render_Commands.Command)
  return Guiyom.Extent is
  begin
    case c.action is
      when Guiyom.Render_Commands.Rect => return c.r_border_width;
      when Guiyom.Render_Commands.Round_Rect |
           Guiyom.Render_Commands.Inset_Round_Rect => return c.rr_border_width;
      when Guiyom.Render_Commands.Round_Rect_Corners |
           Guiyom.Render_Commands.Inset_Round_Rect_Corners =>
        return c.rrc_border_width;
      when Guiyom.Render_Commands.Inset_Rect_Border => return c.border_width;
      when Guiyom.Render_Commands.Line => return c.line_width;
      when others => return 0;
    end case;
  end stroke_width;

  function stroke_color (c : Guiyom.Render_Commands.Command)
  return Guiyom.Color_RGBA is
  begin
    case c.action is
      when Guiyom.Render_Commands.Rect => return c.r_border_color;
      when Guiyom.Render_Commands.Round_Rect |
           Guiyom.Render_Commands.Inset_Round_Rect => return c.rr_border_color;
      when Guiyom.Render_Commands.Round_Rect_Corners |
           Guiyom.Render_Commands.Inset_Round_Rect_Corners =>
        return c.rrc_border_color;
      when Guiyom.Render_Commands.Inset_Rect_Border => return c.border_color;
      when Guiyom.Render_Commands.Line => return c.line_color;
      when others => return Guiyom.COLOR_TRANSPARENT;
    end case;
  end stroke_color;

  function border_count
    (batch : Guiyom.Render_Commands.Batch;
     color : Guiyom.Color_RGBA) return Natural
  is
    count : Natural := 0;
  begin
    for c of batch.commands loop
      if stroke_width (c) > 0 and then stroke_color (c) = color then
        count := count + 1;
      end if;
    end loop;
    return count;
  end border_count;

  function functional_commands
    (batch : Guiyom.Render_Commands.Batch;
     color : Guiyom.Color_RGBA)
  return Guiyom.Render_Commands.Command_Vectors.Vector
  is
    result : Guiyom.Render_Commands.Command_Vectors.Vector;
  begin
    for original of batch.commands loop
      declare
        c : Guiyom.Render_Commands.Command := original;
        keep : Boolean := True;
      begin
        if c.action = Guiyom.Render_Commands.Rect and then
           c.r_border_width = 0 and then c.r_fill_color = color
        then
          keep := False; -- Inside Scroll_Bar rails are filled decoration.
        elsif stroke_color (c) = color then
          case c.action is
            when Guiyom.Render_Commands.Inset_Rect_Border |
                 Guiyom.Render_Commands.Line => keep := False;
            when Guiyom.Render_Commands.Rect =>
              c.r_border_width := 0;
              c.r_border_color := Guiyom.COLOR_TRANSPARENT;
            when Guiyom.Render_Commands.Round_Rect |
           Guiyom.Render_Commands.Inset_Round_Rect =>
              keep := c.rr_fill_color /= Guiyom.COLOR_TRANSPARENT;
              c.rr_border_width := 0;
              c.rr_border_color := Guiyom.COLOR_TRANSPARENT;
            when Guiyom.Render_Commands.Round_Rect_Corners |
           Guiyom.Render_Commands.Inset_Round_Rect_Corners =>
              c.rrc_border_width := 0;
              c.rrc_border_color := Guiyom.COLOR_TRANSPARENT;
            when others => null;
          end case;
        end if;
        if keep then
          result.append (c);
        end if;
      end;
    end loop;
    return result;
  end functional_commands;

  procedure test_participants (reporter : in out Clair.Test.Reporter.Context)
  is
    scroll : aliased Guiyom.Widget.Scroll.Context;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    root : Guiyom.Widget.Widget_Access := null;
    widget : Guiyom.Widget.Widget_Access;
    baseline : Guiyom.Render_Commands.Batch;
    changed : Guiyom.Render_Commands.Batch;
    policy : Guiyom.Widget.Border_Policy;
    measured : Guiyom.Measure_Result;
    expected : Guiyom.Extent;
    focus : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
  begin
    theme.metrics.control_border_width := 2;
    theme.palette.border := INK;
    scroll.set_geometry (20, 100);
    scroll.set_offset (10);
    for index in 1 .. 13 loop
      root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => theme);
      widget := make_widget (index, scroll'unchecked_access);
      root.add_child (widget);
      if index in 4 .. 6 then
        Guiyom.Widget.Toggle_Base.Object'class(widget.all).set_checked (True);
      elsif index = 9 then
        Guiyom.Widget.Progress_Bar.Object'class(widget.all).set_progress
          ((completed => 1, total => 2));
      end if;
      arrange (widget, index);
      measured := widget.get_measure_result;
      widget.on_focus_in (focus'access);
      Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
      Guiyom.Render_Commands.clear (baseline);
      widget.draw (baseline);
      expected := (if index in 12 .. 13 then 1 else 2);
      Clair.Test.Assertions.assert_true (reporter,
        border_count (baseline, INK) > 0 and
        widget.get_border_policy = Guiyom.Widget.default_border_policy and
        widget.border_surface /= Guiyom.Widget.No_Border_Surface,
        "Every declared surface preserves its existing default border.");
      for c of baseline.commands loop
        if stroke_color (c) = INK and then stroke_width (c) > 0 then
          Clair.Test.Assertions.assert_true (reporter,
            stroke_width (c) = expected, "Default width mapping is preserved.");
        end if;
      end loop;

      policy := Guiyom.Widget.default_border_policy;
      policy.display := Guiyom.Widget.Border_Hidden;
      widget.set_border_policy (policy);
      widget.measure (UNBOUNDED);
      Guiyom.Render_Commands.clear (changed);
      widget.draw (changed);
      Clair.Test.Assertions.assert_true (reporter,
        border_count (changed, INK) = 0 and
        widget.get_measure_result = measured and
        functional_commands (baseline, INK) =
          functional_commands (changed, INK),
        "Hidden preserves fills, marks, focus, relief and thumb geometry.");

      policy.display := Guiyom.Widget.Border_Visible;
      policy.width := (Guiyom.Widget.Explicit_Border, 3);
      policy.color := (Guiyom.Widget.Explicit_Border, CUSTOM);
      widget.set_border_policy (policy);
      Guiyom.Render_Commands.clear (changed);
      widget.draw (changed);
      Clair.Test.Assertions.assert_true (reporter,
        border_count (changed, CUSTOM) > 0,
        "Explicit width/color reaches the declared surface.");
      for c of changed.commands loop
        if stroke_color (c) = CUSTOM and then stroke_width (c) > 0 then
          Clair.Test.Assertions.assert_true (reporter,
            stroke_width (c) = 3, "Explicit menu width bypasses Theme clamp.");
        end if;
      end loop;

      policy.display := Guiyom.Widget.Border_None;
      widget.set_border_policy (policy);
      Guiyom.Render_Commands.clear (changed);
      widget.draw (changed);
      Clair.Test.Assertions.assert_true (reporter,
        border_count (changed, CUSTOM) = 0 and scroll.get_offset = 10,
        "None removes border contribution without scrolling or input changes.");
      widget.reset_border_policy;
      Guiyom.Render_Commands.clear (changed);
      widget.draw (changed);
      Clair.Test.Assertions.assert_true (reporter,
        baseline.commands = changed.commands,
        "Reset restores the complete default snapshot exactly.");

      widget.set_enabled (False);
      policy := Guiyom.Widget.default_border_policy;
      policy.width := (Guiyom.Widget.Explicit_Border, 3);
      policy.color := (Guiyom.Widget.Explicit_Border, CUSTOM);
      widget.set_border_policy (policy);
      Guiyom.Render_Commands.clear (baseline);
      widget.draw (baseline);
      Clair.Test.Assertions.assert_true (reporter,
        border_count (baseline, CUSTOM) > 0,
        "Explicit RGBA bypasses disabled Theme-color blending.");
      policy.display := Guiyom.Widget.Border_Hidden;
      widget.set_border_policy (policy);
      Guiyom.Render_Commands.clear (changed);
      widget.draw (changed);
      Clair.Test.Assertions.assert_true (reporter,
        border_count (changed, CUSTOM) = 0 and
        functional_commands (baseline, CUSTOM) =
          functional_commands (changed, CUSTOM),
        "Disabled Hidden preserves all non-border state feedback.");
      Guiyom.Widget.destroy (root);
    end loop;
    Guiyom.Render_Commands.clear (baseline);
    Guiyom.Render_Commands.clear (changed);
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          Guiyom.Widget.destroy (root);
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            use type Guiyom.Widget.Scroll.Close_Result;
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            scroll.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_participants;

  procedure test_invalidation (reporter : in out Clair.Test.Reporter.Context)
  is
    layouts : aliased Natural := 0;
    paints : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => layouts'access,
         paint_invalidation_counter => paints'access);
    frame : constant Guiyom.Widget.Frame.Frame_Access :=
      Guiyom.Widget.Frame.create;
    button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("");
    policy : Guiyom.Widget.Border_Policy := Guiyom.Widget.default_border_policy;
    before_layout : Natural;
    before_paint : Natural;
    child : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Layout.Row.create);
    rejected : Boolean := False;
  begin
    root.add_child (Guiyom.Widget.Widget_Access(frame));
    frame.add_child (child);
    root.add_child (Guiyom.Widget.Widget_Access(button));
    layouts := 0;
    paints := 0;
    frame.reset_border_policy;
    Clair.Test.Assertions.assert_true (reporter, layouts = 0 and paints = 0,
      "Equal default is a strict scheduling no-op.");
    policy.display := Guiyom.Widget.Border_Hidden;
    frame.set_border_policy (policy);
    Clair.Test.Assertions.assert_true (reporter, layouts = 0 and paints > 0,
      "Visible-to-Hidden is paint only on an inset surface.");
    before_paint := paints;
    frame.set_border_policy (policy);
    Clair.Test.Assertions.assert_true (reporter, paints = before_paint,
      "Repeated Hidden is a strict no-op.");
    frame.arrange ((0, 0, 9, 7));
    Clair.Test.Assertions.assert_true (reporter,
      child.get_geometry = (1, 1, 7, 5),
      "Hidden preserves border-derived child inset.");
    policy.display := Guiyom.Widget.Border_None;
    frame.set_border_policy (policy);
    Clair.Test.Assertions.assert_true (reporter, layouts = 1,
      "None changes layout only for a real inset surface.");
    frame.arrange ((0, 0, 9, 7));
    Clair.Test.Assertions.assert_true (reporter,
      child.get_geometry = (0, 0, 9, 7), "None releases only border inset.");
    before_layout := layouts;
    policy.color := (Guiyom.Widget.Explicit_Border, CUSTOM);
    frame.set_border_policy (policy);
    Clair.Test.Assertions.assert_true (reporter, layouts = before_layout,
      "Color-only change cannot schedule measurement.");
    policy.width := (Guiyom.Widget.Explicit_Border, 1);
    button.set_border_policy (policy);
    Clair.Test.Assertions.assert_true (reporter, layouts = before_layout,
      "Painted surface width changes do not fabricate layout insets.");
    begin
      child.set_border_policy (policy);
    exception
      when Constraint_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true (reporter,
      rejected and child.get_border_policy =
        Guiyom.Widget.default_border_policy,
      "No-surface Widgets reject even dormant nondefault intent atomically.");
    frame.reset_border_policy;
    before_layout := layouts;
    policy := Guiyom.Widget.default_border_policy;
    policy.width := (Guiyom.Widget.Explicit_Border, 1);
    frame.set_border_policy (policy);
    Clair.Test.Assertions.assert_true (reporter, layouts = before_layout + 1,
      "Theme/default and equal explicit width remain distinct intent.");

    -- Off-lock scheduling failure retains committed intent and releases pins.
    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test (root);
    policy.width := (Guiyom.Widget.Explicit_Border, 4);
    rejected := False;
    begin
      frame.set_border_policy (policy);
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true (reporter,
      rejected and frame.get_border_policy = policy,
      "Scheduling failure does not roll back committed logical intent.");
    frame.reset_border_policy;
    Guiyom.Widget.destroy (root);
  exception
    when others =>
      Guiyom.Widget.destroy (root);
      raise;
  end test_invalidation;

  procedure test_lifecycle_and_invalid
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Frame.create);
    held : constant Guiyom.Widget.Widget_Access := widget;
    policy : Guiyom.Widget.Border_Policy := Guiyom.Widget.default_border_policy;
    rejected : Boolean;
    type Raw_Display is mod 2 ** Guiyom.Widget.Border_Display'size;
    function invalid_display is new Ada.Unchecked_Conversion
      (Raw_Display, Guiyom.Widget.Border_Display);
    package Raw_Width is new System.Address_To_Access_Conversions
      (Guiyom.Coord);
    retained : Boolean := False;
  begin
    for index in 1 .. 2 loop
      policy := Guiyom.Widget.default_border_policy;
      rejected := False;
      begin
      case index is
        when 1 => policy.display := invalid_display (Raw_Display'last);
        when 2 =>
          policy.width := (source => Guiyom.Widget.Explicit_Border, value => 0);
          Raw_Width.To_Pointer (policy.width.value'address).all := -1;
      end case;
        widget.set_border_policy (policy);
      exception
        when Constraint_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true (reporter,
        rejected and widget.get_border_policy =
          Guiyom.Widget.default_border_policy,
        "Invalid representation is rejected without state publication.");
    end loop;
    retained := Guiyom.Widget.retain_live (held);
    Guiyom.Widget.destroy (widget);
    rejected := False;
    begin
      held.reset_border_policy;
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true (reporter, rejected,
      "Equal reset cannot bypass non-live admission.");
    rejected := False;
    begin
      policy := held.get_border_policy;
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true (reporter, rejected,
      "Getter rejects a logically destroyed, still-pinned Widget.");
    retained := False;
    Guiyom.Widget.release_live (held);
  exception
    when others =>
      Guiyom.Widget.destroy (widget);
      if retained then
        Guiyom.Widget.release_live (held);
      end if;
      raise;
  end test_lifecycle_and_invalid;

  procedure test_extremes_and_reparent
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    second_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    first : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access := null;
    scroll : aliased Guiyom.Widget.Scroll.Context;
    widget : Guiyom.Widget.Widget_Access;
    policy : Guiyom.Widget.Border_Policy := Guiyom.Widget.default_border_policy;
    batch : Guiyom.Render_Commands.Batch;
    widths : constant array (1 .. 4) of Guiyom.Extent :=
      [0, 1, 3, Guiyom.Extent'last];
    extents : constant array (1 .. 5) of Guiyom.Extent := [0, 1, 2, 7, 40];
  begin
    first_theme.metrics.control_border_width := 1;
    second_theme.metrics.control_border_width := 3;
    first_theme.palette.border := INK;
    second_theme.palette.border := CUSTOM;
    scroll.set_geometry (20, 100);
    for index in 1 .. 13 loop
      first := Guiyom.Widget.Tester.create_root_endpoint_probe
        (theme => first_theme);
      second := Guiyom.Widget.Tester.create_root_endpoint_probe
        (theme => second_theme);
      widget := make_widget (index, scroll'unchecked_access);
      first.add_child (widget);
      arrange (widget, index);
      second.add_child (widget);
      Guiyom.Render_Commands.clear (batch);
      widget.draw (batch);
      Clair.Test.Assertions.assert_true (reporter,
        border_count (batch, CUSTOM) > 0 and border_count (batch, INK) = 0,
        "Reparent resolves default from the new exact Theme boundary.");
      policy := Guiyom.Widget.default_border_policy;
      policy.color := (Guiyom.Widget.Explicit_Border, INK);
      widget.set_border_policy (policy);
      first.add_child (widget);
      second.add_child (widget);
      Guiyom.Render_Commands.clear (batch);
      widget.draw (batch);
      Clair.Test.Assertions.assert_true (reporter,
        border_count (batch, INK) > 0,
        "Local explicit intent survives reparent without inheritance.");
      for width of widths loop
        policy.width := (Guiyom.Widget.Explicit_Border, width);
        for mode in Guiyom.Widget.Border_Display loop
          policy.display := mode;
          widget.set_border_policy (policy);
          widget.measure (UNBOUNDED);
          for extent of extents loop
            widget.arrange ((0, 0, extent, extent));
            Guiyom.Render_Commands.clear (batch);
            widget.draw (batch);
            Clair.Test.Assertions.assert_true (reporter,
              widget.get_geometry = (0, 0, extent, extent),
              "Border policy never expands tiny/zero forced hit geometry.");
          end loop;
        end loop;
      end loop;
      Guiyom.Widget.destroy (first);
      Guiyom.Widget.destroy (second);
    end loop;
    Guiyom.Render_Commands.clear (batch);
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          Guiyom.Widget.destroy (first);
          Guiyom.Widget.destroy (second);
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            use type Guiyom.Widget.Scroll.Close_Result;
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            scroll.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_extremes_and_reparent;

  procedure test_concurrent_policy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    second : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Frame.create);
    one : constant Guiyom.Widget.Border_Policy :=
      (display => Guiyom.Widget.Border_Hidden,
       width => (Guiyom.Widget.Explicit_Border, 1),
       color => (Guiyom.Widget.Explicit_Border, INK));
    two : constant Guiyom.Widget.Border_Policy :=
      (display => Guiyom.Widget.Border_Visible,
       width => (Guiyom.Widget.Explicit_Border, 4),
       color => (Guiyom.Widget.Explicit_Border, CUSTOM));
    protected results is
      procedure fail;
      function count return Natural;
    private
      errors : Natural := 0;
    end results;
    protected body results is
      procedure fail is
      begin
        errors := errors + 1;
      end fail;
      function count return Natural is (errors);
    end results;
  begin
    first.add_child (widget);
    widget.set_border_policy (one);
    declare
      task type Writer (which : Positive);
      task body Writer is
      begin
        for index in 1 .. 1_000 loop
          widget.set_border_policy ((if which = 1 then one else two));
        end loop;
      exception
        when others => results.fail;
      end Writer;
      task Reader;
      task body Reader is
        value : Guiyom.Widget.Border_Policy;
      begin
        for index in 1 .. 2_000 loop
          value := widget.get_border_policy;
          if value /= one and then value /= two then
            results.fail;
          end if;
        end loop;
      exception
        when others => results.fail;
      end Reader;
      task Mover;
      task body Mover is
      begin
        for index in 1 .. 500 loop
          second.add_child (widget);
          first.add_child (widget);
        end loop;
      exception
        when others => results.fail;
      end Mover;
      writer_one : Writer (1);
      writer_two : Writer (2);
    begin
      null;
    end;
    Clair.Test.Assertions.assert_true (reporter, results.count = 0,
      "Concurrent policy snapshots remain coherent through reparent.");
    Guiyom.Widget.destroy (first);
    Guiyom.Widget.destroy (second);
  exception
    when others =>
      Guiyom.Widget.destroy (first);
      Guiyom.Widget.destroy (second);
      raise;
  end test_concurrent_policy;

  procedure test_c_policy (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Frame.create);
    handle : constant Guiyom.C.Widget := Guiyom.C.Widget
      (Guiyom.Widget_Address_Testing.to_address (widget));
    value : aliased Guiyom.C.C_Border_Policy;
    output : aliased Guiyom.C.C_Border_Policy;
    surface : aliased Guiyom.C.C_UInt32 := 99;
    status : Guiyom.C.C_Status;
  begin
    root.add_child (widget);
    status := Guiyom.C.widget_get_border_surface
      (handle, surface'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_OK and surface = 2,
      "C surface query identifies the same inset capability.");
    value := (display => 1, width_source => 1, color_source => 1,
              rgba => 16#B41B4180#, width => 3);
    status := Guiyom.C.widget_set_border_policy
      (Guiyom.C.Widget(Guiyom.Widget_Address_Testing.to_address (root)),
       value'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_INVALID_ARGUMENT and
      root.get_border_policy = Guiyom.Widget.default_border_policy,
      "C rejects a nondefault policy on a surface-free Widget.");
    status := Guiyom.C.widget_set_border_policy
      (handle, value'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_OK and
      widget.get_border_policy =
        (display => Guiyom.Widget.Border_Hidden,
         width => (Guiyom.Widget.Explicit_Border, 3),
         color => (Guiyom.Widget.Explicit_Border, CUSTOM)),
      "C width and RGBA map exactly to Ada intent.");
    status := Guiyom.C.widget_get_border_policy
      (handle, output'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_OK and output.rgba = value.rgba and
      output.width = 3 and output.display = 1,
      "C getter returns a coherent fixed-layout policy.");
    for index in 1 .. 5 loop
      value := (others => <>);
      case index is
        when 1 => value.display := Guiyom.C.C_UInt32'last;
        when 2 => value.width_source := 7;
        when 3 => value.color_source := 7;
        when 4 => value.width_source := 1; value.width := -1;
        when 5 => value.rgba := 1;
      end case;
      status := Guiyom.C.widget_set_border_policy
      (handle, value'unchecked_access);
      Clair.Test.Assertions.assert_true (reporter,
        status = Guiyom.C.C_STATUS_INVALID_ARGUMENT and
        widget.get_border_policy.display = Guiyom.Widget.Border_Hidden,
        "C rejects malformed tags/extents/inactive values without mutation.");
    end loop;
    value := (display => 0, width_source => 1, color_source => 0,
              rgba => 0, width => 6);
    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test
      (root, constraint_failure => True);
    status := Guiyom.C.widget_set_border_policy
      (handle, value'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_INTERNAL_ERROR and
      widget.get_border_policy.width.value = 6,
      "C preserves committed intent and classifies internal failure.");
    status := Guiyom.C.widget_reset_border_policy (handle);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_OK and
      widget.get_border_policy = Guiyom.Widget.default_border_policy,
      "C reset restores the same default intent.");
    Guiyom.Widget.destroy (root);
  exception
    when others =>
      Guiyom.Widget.destroy (root);
      raise;
  end test_c_policy;

  procedure test_native_pixels (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease : Guiyom.Rendering_Profile.Profile_Lease;
    renderer : Guiyom.Renderer.Renderer_Access := null;
    factory : Guiyom.Renderer_Factory.Factory_Access;
    ready : Boolean := False;
    scroll : aliased Guiyom.Widget.Scroll.Context;
    root : Guiyom.Widget.Widget_Access := null;
    widget : Guiyom.Widget.Widget_Access;
    batch : Guiyom.Render_Commands.Batch;
    saved : Guiyom.Render_Commands.Batch;
    policy : Guiyom.Widget.Border_Policy;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    type Pixel_Buffer is array (0 .. 128 * 128 - 1) of Interfaces.Unsigned_32;
    package Pixels is new System.Address_To_Access_Conversions (Pixel_Buffer);
    expected : Pixel_Buffer;
    saved_pixels : Pixel_Buffer;
    opaque_red_pixel : Interfaces.Unsigned_32 := 0;
    scales : constant array (1 .. 5) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];
    procedure require_ok (status : Clair.Status.Code) is
    begin
      if status /= Clair.Status.OK then
        raise Program_Error with "Border raster provider operation failed";
      end if;
    end require_ok;
    procedure prefix
      (target : in out Guiyom.Render_Commands.Batch;
       scale : Guiyom.Rational_Scale;
       opaque : Boolean) is
    begin
      Guiyom.Render_Commands.clear (target);
      target.commands.append (Guiyom.Render_Commands.Command'
        (action => Guiyom.Render_Commands.Clear,
         clear_color => (if opaque then (70, 80, 90, 255)
                         else Guiyom.COLOR_TRANSPARENT)));
      target.commands.append (Guiyom.Render_Commands.Command'
        (action => Guiyom.Render_Commands.Scale,
         scales => (display_scale => scale,
                    text_scale_factor => (1, 1), font_scale => scale)));
      target.commands.append (Guiyom.Render_Commands.Command'
        (action => Guiyom.Render_Commands.Translate, tx => 8, ty => 8));
    end prefix;
    scroll_cleanup_started : Boolean := False;
    scroll_cleanup_finished : Boolean := False;
    procedure cleanup is
    begin
      if scroll_cleanup_finished then
        return;
      elsif scroll_cleanup_started then
        raise Program_Error with "Scroll fixture cleanup already failed";
      end if;
      scroll_cleanup_started := True;
      Guiyom.Render_Commands.clear (batch);
      Guiyom.Render_Commands.clear (saved);
      Guiyom.Widget.destroy (root);
      if renderer /= null then
        require_ok (Guiyom.Renderer_Factory.destroy_renderer
          (factory.all, renderer));
      end if;
      if Guiyom.Rendering_Profile.is_active (lease) then
        require_ok (Guiyom.Rendering_Profile.release (lease));
      end if;
      if ready then
        require_ok
          (Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (fixture));
        ready := False;
      end if;
      scroll_cleanup_finished := True;
    end cleanup;
  begin
    require_ok
      (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (fixture));
    ready := True;
    require_ok (Guiyom.Rendering_Profile.acquire
      (Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile(fixture).all,
       lease));
    factory := Guiyom.Renderer_Factory.from_provider
      (Guiyom.Rendering_Profile.get_graphics_provider(lease));
    require_ok (Guiyom.Renderer_Factory.create_renderer
      (factory.all, 128, 128, renderer));
    -- A rectangular border must consume the width carried by its command.
    -- Round_Rect with zero radius provides an independent existing path.
    for scale of scales loop
      for width in Guiyom.Extent range 1 .. 4 loop
        prefix (batch, scale, False);
        batch.commands.append (Guiyom.Render_Commands.Command'
          (action => Guiyom.Render_Commands.Rect,
           rx => 4, ry => 4, rw => 24, rh => 20,
           r_fill_color => Guiyom.COLOR_TRANSPARENT,
           r_border_color => CUSTOM, r_border_width => width));
        renderer.draw_batch (batch, 0);
        expected := Pixels.To_Pointer (renderer.get_pixels(0)).all;
        prefix (batch, scale, False);
        batch.commands.append (Guiyom.Render_Commands.Command'
          (action => Guiyom.Render_Commands.Round_Rect,
           rrx => 4, rry => 4, rrw => 24, rrh => 20, rr_radius => 0,
           rr_fill_color => Guiyom.COLOR_TRANSPARENT,
           rr_border_color => CUSTOM, rr_border_width => width));
        renderer.draw_batch (batch, 0);
        Clair.Test.Assertions.assert_true (reporter,
          expected = Pixels.To_Pointer (renderer.get_pixels(0)).all,
          "Rect consumes requested width at every edge and fractional join.");
      end loop;
    end loop;
    declare
      before_width : Float;
      after_width : Float;
      before_cap : Skia.Paint.Cap;
      after_cap : Skia.Paint.Cap;
      rejected : Boolean;
    begin
      prefix (batch, (1, 1), False);
      batch.commands.append (Guiyom.Render_Commands.Command'
        (action => Guiyom.Render_Commands.Round_Rect,
         rrx => 60, rry => 60, rrw => 12, rrh => 12, rr_radius => 0,
         rr_fill_color => Guiyom.COLOR_TRANSPARENT,
         rr_border_color => CUSTOM, rr_border_width => 7));
      renderer.draw_batch (batch, 0);
      Guiyom.Renderer.Skia.Tester.get_paint_stroke
        (Guiyom.Renderer.Skia.Object(renderer.all), before_width, before_cap);
      prefix (batch, (3, 2), False);
      batch.commands.append (Guiyom.Render_Commands.Command'
        (action => Guiyom.Render_Commands.Rect,
         rx => 4, ry => 4, rw => 24, rh => 20,
         r_fill_color => Guiyom.COLOR_TRANSPARENT,
         r_border_color => CUSTOM, r_border_width => 3));
      batch.commands.append (Guiyom.Render_Commands.Command'
        (action => Guiyom.Render_Commands.Rect,
         rx => 40, ry => 40, rw => 4, rh => 4,
         r_fill_color => Guiyom.COLOR_WHITE,
         r_border_color => Guiyom.COLOR_TRANSPARENT, r_border_width => 0));
      renderer.draw_batch (batch, 0);
      Guiyom.Renderer.Skia.Tester.get_paint_stroke
        (Guiyom.Renderer.Skia.Object(renderer.all), after_width, after_cap);
      Clair.Test.Assertions.assert_true (reporter,
        before_width = 7.0 and after_width = before_width and
        after_cap = before_cap,
        "Rectangle border restores prior stroke state.");
      expected := Pixels.To_Pointer (renderer.get_pixels(0)).all;
      for index in 1 .. 3 loop
        prefix (batch, (1, 1), True);
        batch.commands.append (Guiyom.Render_Commands.Command'
          (action => Guiyom.Render_Commands.Rect,
           rx => (if index = 3 then Guiyom.Coord'last else 0),
           ry => 0, rw => (if index = 1 then -1 else 2), rh => 2,
           r_fill_color => Guiyom.COLOR_WHITE,
           r_border_color => CUSTOM,
           r_border_width => (if index = 2 then -1 else 3)));
        rejected := False;
        begin
          renderer.draw_batch (batch, 0);
        exception
          when Program_Error => rejected := True;
        end;
        Clair.Test.Assertions.assert_true (reporter,
          rejected and
          expected = Pixels.To_Pointer (renderer.get_pixels(0)).all,
          "Invalid Rect rejects before native entry without pixel mutation.");
      end loop;
    end;
    -- Skia MakeN32Premul uses a target-native 32-bit channel order (RGBA
    -- on some platforms, BGRA on others). Observe an opaque red swatch
    -- through the same raster format rather than assuming one byte order.
    prefix (batch, (1, 1), False);
    batch.commands.append (Guiyom.Render_Commands.Command'
      (action => Guiyom.Render_Commands.Rect,
       rx => 4, ry => 4, rw => 8, rh => 8,
       r_fill_color => (255, 0, 0, 255),
       r_border_color => Guiyom.COLOR_TRANSPARENT, r_border_width => 0));
    renderer.draw_batch (batch, 0);
    opaque_red_pixel := Pixels.To_Pointer(renderer.get_pixels(0))(16 * 128 + 16);
    Clair.Test.Assertions.assert_true (reporter, opaque_red_pixel /= 0,
      "Native N32 opaque red reference must be nontransparent.");
    -- Actual clipping parents from the demo: an expanded first content row and
    -- a constrained viewport edge. A four-unit ordinary outline must keep all
    -- four units inside the child's allocation; padding must not hide the bug.
    for expander_case in reverse Boolean loop
      declare
        container : Guiyom.Widget.Widget_Access;
        button : Guiyom.Widget.Button.Button_Access;
        geometry : Guiyom.Rect;
        measured : Guiyom.Measure_Result;
        definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
        function red (x, y : Natural) return Boolean is
          (Pixels.To_Pointer(renderer.get_pixels(0))(y * 128 + x) =
             opaque_red_pixel);
      begin
        definition.metrics.control_corner_radius := 0;
        definition.metrics.control_relief_extent := 0;
        root := Guiyom.Widget.Tester.create_root_endpoint_probe
          (theme => definition);
        if expander_case then
          container := Guiyom.Widget.Widget_Access
            (Guiyom.Widget.Expander.create (""));
        else
          container := Guiyom.Widget.Widget_Access
            (Guiyom.Widget.Scroll_Viewport.create
              (Guiyom.Widget.Scroll_Viewport.Constrained,
               Guiyom.Widget.Scroll_Viewport.Constrained));
        end if;
        root.add_child (container);
        button := Guiyom.Widget.Button.create ("");
        widget := Guiyom.Widget.Widget_Access(button);
        if expander_case then
          Guiyom.Widget.Expander.Object(container.all).set_content (widget);
          Guiyom.Widget.Expander.Object(container.all).set_expanded (True);
        else
          container.add_child (widget);
        end if;
        policy := Guiyom.Widget.default_border_policy;
        policy.width := (Guiyom.Widget.Explicit_Border, 4);
        policy.color := (Guiyom.Widget.Explicit_Border, (255, 0, 0, 255));
        button.set_border_policy (policy);
        container.measure (UNBOUNDED);
        measured := container.get_measure_result;
        container.arrange ((0, 0, 80, 80));
        geometry := button.get_geometry;
        Clair.Test.Assertions.assert_true (reporter,
          measured.preferred.height > 0 and geometry.width > 8 and
          geometry.height > 8 and geometry.x + geometry.width = 80,
          "Clipping fixture reaches the exact viewport/content right edge.");
        prefix (batch, (1, 1), False);
        container.draw (batch);
        renderer.draw_batch (batch, 0);
        Clair.Test.Assertions.assert_true (reporter,
          red (8 + Natural(geometry.x + geometry.width - 3),
               8 + Natural(geometry.y + geometry.height / 2)),
          "Clipped Button keeps its complete ordinary right border inside.");
        Clair.Test.Assertions.assert_true (reporter,
          red (8 + Natural(geometry.x + geometry.width / 2),
               8 + Natural(geometry.y + 2)),
          "First-row Button keeps its complete ordinary top border inside.");
        Guiyom.Render_Commands.clear (batch);
        Guiyom.Widget.destroy (root);
      end;
    end loop;
    -- The border alone must never publish pixels outside its declared shape.
    -- Exhausting the inner area must match the existing outer fill exactly,
    -- including odd circular extents and small radii under fractional scales.
    declare
      widths : constant array (1 .. 5) of Guiyom.Coord := [0, 1, 2, 5, 17];
      borders : constant array (1 .. 4) of Guiyom.Coord := [0, 1, 3, 30];
    begin
      for scale of scales loop
        for width of widths loop
          for border of borders loop
            for radius in Guiyom.Coord range 0 .. 4 loop
              prefix (batch, scale, False);
              batch.commands.append (Guiyom.Render_Commands.Command'
                (action => Guiyom.Render_Commands.Inset_Round_Rect,
                 rrx => 4, rry => 4, rrw => width, rrh => width,
                 rr_radius => radius, rr_fill_color => Guiyom.COLOR_TRANSPARENT,
                 rr_border_color => CUSTOM, rr_border_width => border));
              renderer.draw_batch (batch, 0);
              expected := Pixels.To_Pointer(renderer.get_pixels(0)).all;
              declare
                factor : constant Float :=
                  Float(scale.numerator) / Float(scale.denominator);
                first : constant Integer := Integer(Float'floor(12.0 * factor));
                last : constant Integer :=
                  Integer(Float'ceiling(Float(12 + width) * factor)) - 1;
                valid : Boolean := True;
              begin
                for y in 0 .. 127 loop
                  for x in 0 .. 127 loop
                    if width = 0 or border = 0 or
                       x < first or x > last or y < first or y > last
                    then
                      valid := valid and expected(y * 128 + x) = 0;
                    else
                      valid := valid and
                        Interfaces.Shift_Right(expected(y * 128 + x), 24) <= 128;
                    end if;
                  end loop;
                end loop;
                Clair.Test.Assertions.assert_true (reporter, valid,
                  "Inside rounded border preserves outside pixels and single alpha.");
              end;
              if width > 0 and border > 0 and border >= (width + 1) / 2 then
                prefix (batch, scale, False);
                batch.commands.append (Guiyom.Render_Commands.Command'
                  (action => Guiyom.Render_Commands.Round_Rect,
                   rrx => 4, rry => 4, rrw => width, rrh => width,
                   rr_radius => radius, rr_fill_color => CUSTOM,
                   rr_border_color => Guiyom.COLOR_TRANSPARENT, rr_border_width => 0));
                renderer.draw_batch (batch, 0);
                Clair.Test.Assertions.assert_true (reporter,
                  expected = Pixels.To_Pointer(renderer.get_pixels(0)).all,
                  "Exhausted inner area preserves the exact outer rounded silhouette.");
              end if;
            end loop;
          end loop;
        end loop;
      end loop;
    end;
    -- Asymmetric corners remain valid after the inner contour is normalized;
    -- malformed input is rejected before any native pixel or paint mutation.
    prefix (batch, (1, 1), False);
    batch.commands.append (Guiyom.Render_Commands.Command'
      (action => Guiyom.Render_Commands.Inset_Round_Rect_Corners,
       rrcx => 4, rrcy => 4, rrcw => 40, rrch => 80,
       rrc_radii => (40.0, 0.0, 0.0, 0.0),
       rrc_fill_color => Guiyom.COLOR_TRANSPARENT,
       rrc_border_color => CUSTOM, rrc_border_width => 4));
    renderer.draw_batch (batch, 0);
    expected := Pixels.To_Pointer(renderer.get_pixels(0)).all;
    Clair.Test.Assertions.assert_true (reporter,
      expected(60 * 128 + 12) /= 0 and expected(60 * 128 + 30) = 0,
      "Asymmetric inner corner normalization keeps a border and an empty interior.");
    for invalid in 1 .. 5 loop
      declare
        rejected : Boolean := False;
      begin
        prefix (batch, (1, 1), True);
        if invalid <= 3 then
          batch.commands.append (Guiyom.Render_Commands.Command'
            (action => Guiyom.Render_Commands.Inset_Round_Rect,
             rrx => (if invalid = 3 then Guiyom.Coord'last else 0),
             rry => 0, rrw => (if invalid = 1 then -1 else 2), rrh => 2,
             rr_radius => 1, rr_fill_color => Guiyom.COLOR_WHITE,
             rr_border_color => CUSTOM,
             rr_border_width => (if invalid = 2 then -1 else 1)));
        else
          batch.commands.append (Guiyom.Render_Commands.Command'
            (action => Guiyom.Render_Commands.Inset_Round_Rect_Corners,
             rrcx => (if invalid = 5 then Guiyom.Coord'last else 0),
             rrcy => 0, rrcw => 2, rrch => 2,
             rrc_radii => (others => (if invalid = 4 then 2.0 else 0.0)),
             rrc_fill_color => Guiyom.COLOR_WHITE,
             rrc_border_color => CUSTOM, rrc_border_width => 1));
        end if;
        begin
          renderer.draw_batch (batch, 0);
        exception
          when Program_Error => rejected := True;
        end;
        Clair.Test.Assertions.assert_true (reporter,
          rejected and expected = Pixels.To_Pointer(renderer.get_pixels(0)).all,
          "Invalid inside geometry rejects before native pixel mutation.");
      end;
    end loop;

    -- The optional rail ownership changes decoration only. Compare all other
    -- commands, including endpoint silhouettes, marks and thumb clearance.
    declare
      package Bars renames Guiyom.Widget.Scroll_Bar;
      samples : array (1 .. 3) of Guiyom.Widget.Widget_Access;
      ordinary, explicit_both, leading : Guiyom.Render_Commands.Batch;
      definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
      minors : constant array (1 .. 5) of Guiyom.Coord := [0, 1, 3, 5, 12];
      widths : constant array (1 .. 4) of Guiyom.Coord := [0, 1, 3, 8];
      majors : constant array (1 .. 2) of Guiyom.Coord := [1, 48];
      rail_count : Natural;
      rectangle : Guiyom.Rect;
      function endpoint_commands (source : Guiyom.Render_Commands.Batch)
        return Guiyom.Render_Commands.Command_Vectors.Vector
      is
        result : Guiyom.Render_Commands.Command_Vectors.Vector;
      begin
        for c of source.commands loop
          if c.action = Guiyom.Render_Commands.Inset_Round_Rect_Corners then
            result.append(c);
          end if;
        end loop;
        return result;
      end endpoint_commands;
    begin
      definition.palette.border := INK;
      scroll.set_geometry (20, 100); scroll.set_offset (10);
      for orientation in Bars.Orientation_Kind loop
        root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => definition);
        Guiyom.Widget.Tester.set_root_scales_for_test
          (root, (display_scale => (1, 1), text_scale_factor => (1, 1), font_scale => (1, 1)));
        samples(1) := Guiyom.Widget.Widget_Access
          (Bars.create (orientation, scroll'unchecked_access));
        root.add_child (samples(1));
        samples(2) := Guiyom.Widget.Widget_Access
          (Bars.create (orientation, scroll'unchecked_access, Bars.Both_Side_Rails));
        root.add_child (samples(2));
        samples(3) := Guiyom.Widget.Widget_Access
          (Bars.create (orientation, scroll'unchecked_access, Bars.Leading_Side_Rail));
        root.add_child (samples(3));
        for minor of minors loop
          for major of majors loop
            rectangle := (0, 0,
              (if orientation = Bars.Vertical then minor else major),
              (if orientation = Bars.Vertical then major else minor));
            for width of widths loop
              for display in Guiyom.Widget.Border_Display loop
                policy := Guiyom.Widget.default_border_policy;
                policy.width := (Guiyom.Widget.Explicit_Border, width);
                policy.display := display;
                for bar of samples loop
                  bar.set_border_policy (policy);
                  bar.measure (UNBOUNDED); bar.arrange (rectangle);
                end loop;
                Guiyom.Render_Commands.clear (ordinary);
                Guiyom.Render_Commands.clear (explicit_both);
                Guiyom.Render_Commands.clear (leading);
                samples(1).draw (ordinary); samples(2).draw (explicit_both);
                samples(3).draw (leading);
                Clair.Test.Assertions.assert_true (reporter,
                  ordinary.commands = explicit_both.commands,
                  "Default Scroll_Bar preserves the explicit two-rail command stream.");
                Clair.Test.Assertions.assert_true (reporter,
                  samples(1).get_measure_result = samples(3).get_measure_result and then
                  samples(1).get_geometry = samples(3).get_geometry and then
                  functional_commands(ordinary, INK) = functional_commands(leading, INK),
                  "Rail ownership preserves measure, allocation, arrows and complete thumb geometry.");
                Clair.Test.Assertions.assert_true (reporter,
                  endpoint_commands(ordinary) = endpoint_commands(leading) and then
                  (minor = 0 or else major = 1 or else not endpoint_commands(leading).is_empty),
                  "Both endpoint commands preserve every corner radius, fill, border color and width exactly.");
                if major = 1 or else display /= Guiyom.Widget.Border_Visible or else width = 0 then
                  Clair.Test.Assertions.assert_true (reporter,
                    ordinary.commands = leading.commands,
                    "No-button, Hidden, None and zero-width paint remain exactly unchanged.");
                else
                  rail_count := 0;
                  for c of leading.commands loop
                    if c.action = Guiyom.Render_Commands.Rect and then
                      c.r_border_width = 0 and then c.r_fill_color = INK
                    then
                      rail_count := rail_count + 1;
                      Clair.Test.Assertions.assert_true (reporter,
                        (if orientation = Bars.Vertical then
                           c.rx = 0 and then c.rw = Guiyom.Coord'min(width, minor)
                         else c.ry = 0 and then c.rh = Guiyom.Coord'min(width, minor)),
                        "Single rail paints only the leading minor side, bounded even for thick borders.");
                    end if;
                  end loop;
                  Clair.Test.Assertions.assert_true (reporter,
                    rail_count = (if minor = 0 then 0 else 1),
                    "Nonempty button track has exactly one rail coverage command, never a trailing rail.");
                end if;
              end loop;
            end loop;
          end loop;
        end loop;
        Guiyom.Render_Commands.clear (ordinary);
        Guiyom.Render_Commands.clear (explicit_both);
        Guiyom.Render_Commands.clear (leading);
        Guiyom.Widget.destroy (root);
      end loop;
    end;

    -- The Scroll_Bar owns each seam once: border/rail and thumb use distinct
    -- half-alpha colors, so accidental overlap raises alpha above 128.
    declare
      definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
      valid : Boolean;
    begin
      definition.palette.border := CUSTOM;
      definition.palette.control_bg := [others => Guiyom.COLOR_TRANSPARENT];
      definition.palette.control_fg := [others => Guiyom.COLOR_TRANSPARENT];
      definition.palette.scroll_bar_track := [others => Guiyom.COLOR_TRANSPARENT];
      definition.palette.scroll_bar_thumb := [others => (0, 255, 0, 128)];
      scroll.set_geometry (20, 100);
      for index in 10 .. 11 loop
       for rails in Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy range
         Guiyom.Widget.Scroll_Bar.Both_Side_Rails ..
         Guiyom.Widget.Scroll_Bar.Leading_Side_Rail loop
        root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => definition);
        widget := Guiyom.Widget.Widget_Access(Guiyom.Widget.Scroll_Bar.create
          ((if index = 10 then Guiyom.Widget.Scroll_Bar.Vertical
            else Guiyom.Widget.Scroll_Bar.Horizontal), scroll'unchecked_access, rails));
        root.add_child (widget);
        for border in Guiyom.Coord range 1 .. 3 loop
          policy := Guiyom.Widget.default_border_policy;
          policy.width := (Guiyom.Widget.Explicit_Border, border);
          widget.set_border_policy (policy);
          for minor in Guiyom.Coord range 3 .. 5 loop
            widget.arrange ((0, 0, (if index = 10 then minor else 48),
                                  (if index = 10 then 48 else minor)));
            for endpoint in 0 .. 1 loop
              scroll.set_offset (Guiyom.Coord(endpoint * 80));
              for scale of scales loop
                prefix (batch, scale, False);
                widget.draw (batch);
                renderer.draw_batch (batch, 0);
                expected := Pixels.To_Pointer(renderer.get_pixels(0)).all;
                valid := True;
                for pixel of expected loop
                  valid := valid and Interfaces.Shift_Right(pixel, 24) <= 128;
                end loop;
                Clair.Test.Assertions.assert_true (reporter, valid,
                  "Inside cap/rail/thumb seams never double half-alpha coverage.");
              end loop;
            end loop;
          end loop;
        end loop;
        Guiyom.Render_Commands.clear (batch);
        Guiyom.Widget.destroy (root);
       end loop;
      end loop;
    end;

    -- Actual zero-spacing Frame/Area composition: in the central straight
    -- track region the surrounding Frame is the only trailing outline owner.
    -- Compare to that same Frame with its child hidden, not a copied rail
    -- implementation. The two-rail control must expose the old extra stripe.
    declare
      package Bars renames Guiyom.Widget.Scroll_Bar;
      area : Guiyom.Widget.Scroll_Area.Scroll_Area_Access;
      frame : Guiyom.Widget.Frame.Frame_Access;
      definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
      frame_geometry, area_geometry : Guiyom.Rect;
      same_edge, extra_edge : Boolean;
      left, right, row : Natural;
    begin
      definition.metrics.control_corner_radius := 8;
      definition.palette.border := CUSTOM;
      definition.palette.control_bg := [others => Guiyom.COLOR_TRANSPARENT];
      definition.palette.control_fg := [others => Guiyom.COLOR_TRANSPARENT];
      definition.palette.scroll_bar_track := [others => Guiyom.COLOR_TRANSPARENT];
      definition.palette.scroll_bar_thumb := [others => Guiyom.COLOR_TRANSPARENT];
      for rails in Bars.Track_Side_Rail_Policy range
        Bars.Both_Side_Rails .. Bars.Leading_Side_Rail loop
        for border in Guiyom.Coord range 1 .. 3 loop
          definition.metrics.control_border_width := border;
          root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => definition);
          Guiyom.Widget.Tester.set_root_scales_for_test
            (root, (display_scale => (1, 1), text_scale_factor => (1, 1), font_scale => (1, 1)));
          frame := Guiyom.Widget.Frame.create;
          root.add_child (Guiyom.Widget.Widget_Access(frame));
          area := Guiyom.Widget.Scroll_Area.create
            (horizontal_policy => Guiyom.Widget.Scroll_Area.Never,
             vertical_policy => Guiyom.Widget.Scroll_Area.Always,
             scroll_bar_spacing => 0, vertical_track_side_rails => rails);
          frame.add_child (Guiyom.Widget.Widget_Access(area));
          frame.measure (UNBOUNDED); frame.arrange ((0, 0, 48, 48));
          frame_geometry := frame.get_geometry; area_geometry := area.get_geometry;
          for scale of scales loop
            area.set_visible(False);
            prefix (batch, scale, False); frame.draw(batch);
            renderer.draw_batch(batch, 0);
            saved_pixels := Pixels.To_Pointer(renderer.get_pixels(0)).all;
            area.set_visible(True);
            prefix (batch, scale, False); frame.draw(batch);
            renderer.draw_batch(batch, 0);
            expected := Pixels.To_Pointer(renderer.get_pixels(0)).all;
            -- Stay far from rounded corners and endpoint caps. Include the
            -- inner trailing stripe, Frame stripe and an outside sentinel.
            left := Natural(56 - 2 * border - 1) * Natural(scale.numerator) / Natural(scale.denominator);
            right := 57 * Natural(scale.numerator) / Natural(scale.denominator);
            row := 32 * Natural(scale.numerator) / Natural(scale.denominator);
            same_edge := True; extra_edge := False;
            for x in left .. right loop
              same_edge := same_edge and then expected(row * 128 + x) = saved_pixels(row * 128 + x);
              extra_edge := extra_edge or else
                Interfaces.Shift_Right(expected(row * 128 + x), 24) >
                Interfaces.Shift_Right(saved_pixels(row * 128 + x), 24);
            end loop;
            Clair.Test.Assertions.assert_true (reporter,
              (if rails = Bars.Leading_Side_Rail then same_edge else extra_edge),
              "Frame owns the long trailing outline once; the two-rail control exposes its extra inner stripe.");
            Clair.Test.Assertions.assert_true (reporter,
              frame.get_geometry = frame_geometry and then area.get_geometry = area_geometry and then
              area_geometry.x + area_geometry.width = frame_geometry.width - border,
              "Rail paint neither adds spacing nor changes the exact Frame inner allocation.");
          end loop;
          Guiyom.Render_Commands.clear(batch);
          Guiyom.Widget.destroy(root);
        end loop;
      end loop;
    end;

    -- The opt-in shares the Frame's actual outer bounds. The independent
    -- reference keeps normal endpoint fills but removes all Bar outlines;
    -- the unchanged Frame is therefore the sole common-contour stroke.
    -- Only the shared contour is compared to that reference. The leading
    -- semicircle uses independently clipped normal caps; track-facing
    -- separators retain the uncut normal Bar oracle.
    declare
      package Bars renames Guiyom.Widget.Scroll_Bar;
      area : Guiyom.Widget.Scroll_Area.Scroll_Area_Access;
      frame : Guiyom.Widget.Frame.Frame_Access;
      definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
      reference_batch : Guiyom.Render_Commands.Batch;
      actual, leading_expected : Pixel_Buffer;
      leading_batch : Guiyom.Render_Commands.Batch;
      contour_same, control_differs, retained_same, leading_present : Boolean;
      caps, contours : Natural;
      all_retained_same, all_contours_same, all_controls_differ : Boolean := True;
      mismatch_count, maximum_delta, worst_x, worst_y : Natural := 0;
      worst_old, worst_new : Interfaces.Unsigned_32 := 0;
      procedure begin_region is
      begin
        mismatch_count := 0; maximum_delta := 0;
        worst_x := 0; worst_y := 0; worst_old := 0; worst_new := 0;
      end begin_region;
      procedure compare_pixel
        (x, y : Natural; previous : Interfaces.Unsigned_32) is
        current : constant Interfaces.Unsigned_32 := actual(y * 128 + x);
        channel_difference : Natural;
      begin
        if current = previous then return; end if;
        mismatch_count := mismatch_count + 1;
        for channel in 0 .. 3 loop
          channel_difference := Natural(abs
            (Integer(Interfaces.Shift_Right(current, channel * 8) and 255) -
             Integer(Interfaces.Shift_Right(previous, channel * 8) and 255)));
          if channel_difference > maximum_delta then
            maximum_delta := channel_difference; worst_x := x; worst_y := y;
            worst_old := previous; worst_new := current;
          end if;
        end loop;
      end compare_pixel;
      procedure report_region
        (name : String; scale : Guiyom.Rational_Scale; opaque : Boolean) is
      begin
        if mismatch_count = 0 then return; end if;
        Ada.Text_IO.Put_Line
          ("Shared contour matrix region=" & name & " scale=" &
           scale.numerator'Image & "/" & scale.denominator'Image &
           " opaque=" & opaque'Image & " mismatches=" & mismatch_count'Image &
           " max_channel_delta=" & maximum_delta'Image &
           " worst_x=" & worst_x'Image & " worst_y=" & worst_y'Image &
           " old=" & worst_old'Image & " new=" & worst_new'Image);
      end report_region;
      procedure attach_once
        (parent, child : Guiyom.Widget.Widget_Access) is
      begin
        parent.add_child(child);
      exception
        when others => GNAT.OS_Lib.OS_Exit(87);
      end attach_once;
      procedure destroy_once is
        owned : Guiyom.Widget.Widget_Access := root;
      begin
        root := null;
        Guiyom.Widget.destroy(owned);
      exception
        when others => GNAT.OS_Lib.OS_Exit(87);
      end destroy_once;
      function physical (logical : Natural; scale : Guiyom.Rational_Scale)
        return Natural is
        (logical * Natural(scale.numerator) / Natural(scale.denominator));
    begin
      definition.metrics.control_corner_radius := 8;
      definition.metrics.control_border_width := 1;
      definition.metrics.scroll_bar_extent := 16;
      definition.palette.control_bg := [others => (70, 80, 90, 255)];
      definition.palette.control_fg := [others => Guiyom.COLOR_TRANSPARENT];
      definition.palette.scroll_bar_track := [others => (70, 80, 90, 255)];
      definition.palette.scroll_bar_thumb := [others => Guiyom.COLOR_TRANSPARENT];
      for opaque_border in Boolean loop
        definition.palette.border :=
          (180, 27, 65, (if opaque_border then 255 else 128));
        for scale of scales loop
          for shared in Boolean loop
            root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => definition);
            Guiyom.Widget.Tester.set_root_scales_for_test
              (root, (display_scale => (1, 1), text_scale_factor => (1, 1),
                      font_scale => (1, 1)));
            frame := Guiyom.Widget.Frame.create (full_bounds_child => True);
            attach_once(root, Guiyom.Widget.Widget_Access(frame));
            area := Guiyom.Widget.Scroll_Area.create
              (horizontal_policy => Guiyom.Widget.Scroll_Area.Never,
               vertical_policy => Guiyom.Widget.Scroll_Area.Always,
               scroll_bar_spacing => 0,
               vertical_track_side_rails =>
                 (if shared then Bars.Frame_Shared_Trailing_Contour
                  else Bars.Both_Side_Rails));
            attach_once(Guiyom.Widget.Widget_Access(frame), Guiyom.Widget.Widget_Access(area));
            frame.measure (UNBOUNDED); frame.arrange ((0, 0, 48, 48));
            Clair.Test.Assertions.assert_true (reporter,
              area.get_geometry = (0, 0, 48, 48),
              "Shared Frame/Area raster uses identical outer bounds, not an inset visual approximation.");
            prefix (batch, scale, False); frame.draw(batch);
            renderer.draw_batch(batch, 0);
            if not shared then
              -- Keep transforms, fills and the final Frame command. This does
              -- not reproduce the new half-cap clipping implementation.
              saved_pixels := Pixels.To_Pointer(renderer.get_pixels(0)).all;
              -- A clipped primitive need not rasterize bit-identically to
              -- its unclipped counterpart. Build the expected leading half
              -- from OLD normal-mode caps and fixed fixture geometry, never
              -- from the shared policy's commands or separator algorithm.
              leading_batch.commands.clear;
              caps := 0;
              for original of batch.commands loop
                if original.action = Guiyom.Render_Commands.Inset_Round_Rect_Corners then
                  caps := caps + 1;
                  declare
                    cap_y : constant Guiyom.Coord := (if caps = 1 then 0 else 32);
                    fill_command : Guiyom.Render_Commands.Command := original;
                    stroke_command : Guiyom.Render_Commands.Command := original;
                  begin
                    Clair.Test.Assertions.assert_true (reporter,
                      caps <= 2 and then original.rrcx = 0 and then
                      original.rrcy = cap_y and then original.rrcw = 16 and then
                      original.rrch = 16 and then original.rrc_border_width = 1 and then
                      original.rrc_border_color = definition.palette.border and then
                      original.rrc_fill_color = definition.palette.control_bg(Guiyom.Theme.Normal) and then
                      original.rrc_radii.top_left = (if caps = 1 then 8.0 else 0.0) and then
                      original.rrc_radii.top_right = (if caps = 1 then 8.0 else 0.0) and then
                      original.rrc_radii.bottom_left = (if caps = 1 then 0.0 else 8.0) and then
                      original.rrc_radii.bottom_right = (if caps = 1 then 0.0 else 8.0),
                      "Normal reference caps have exact positions, sixteen-unit extent, R8 ends, colors and one-unit stroke.");
                    fill_command.rrc_border_width := 0;
                    stroke_command.rrc_fill_color := Guiyom.COLOR_TRANSPARENT;
                    leading_batch.commands.append(fill_command);
                    leading_batch.commands.append
                      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
                    leading_batch.commands.append
                      (Guiyom.Render_Commands.Command'
                        (action => Guiyom.Render_Commands.Clip_Rect,
                         cx => 0, cy => cap_y, cw => 8, ch => 16));
                    leading_batch.commands.append(stroke_command);
                    leading_batch.commands.append
                      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
                  end;
                else
                  leading_batch.commands.append(original);
                end if;
              end loop;
              Clair.Test.Assertions.assert_true (reporter, caps = 2,
                "The leading reference contains both genuine normal-mode endpoint caps.");
              renderer.draw_batch(leading_batch, 0);
              leading_expected := Pixels.To_Pointer(renderer.get_pixels(0)).all;
              leading_batch.commands.clear;
              reference_batch.commands.clear;
              caps := 0; contours := 0;
              for original of batch.commands loop
                declare
                  c : Guiyom.Render_Commands.Command := original;
                begin
                  if c.action = Guiyom.Render_Commands.Inset_Round_Rect_Corners then
                    caps := caps + 1;
                    Clair.Test.Assertions.assert_true (reporter,
                      c.rrcw = 16 and then c.rrch = 16 and then
                      c.rrc_border_width = 1,
                      "The reference is the actual sixteen-unit normal endpoint cap.");
                    c.rrc_border_width := 0;
                  elsif c.action = Guiyom.Render_Commands.Rect and then
                    c.r_fill_color = definition.palette.border and then
                    c.r_border_width = 0
                  then
                    c.r_fill_color := Guiyom.COLOR_TRANSPARENT;
                  elsif c.action = Guiyom.Render_Commands.Inset_Round_Rect and then
                    c.rr_border_width = 1
                  then
                    contours := contours + 1;
                    Clair.Test.Assertions.assert_true (reporter,
                      c.rrw = 48 and then c.rrh = 48 and then c.rr_radius = 8,
                      "The independent shared-contour reference retains exactly the R8 Frame outline.");
                  end if;
                  reference_batch.commands.append(c);
                end;
              end loop;
              Clair.Test.Assertions.assert_true (reporter, caps = 2 and then contours = 1,
                "Two genuine cap fills and one Frame contour establish a non-vacuous raster reference.");
              renderer.draw_batch(reference_batch, 0);
              expected := Pixels.To_Pointer(renderer.get_pixels(0)).all;
              reference_batch.commands.clear;
            else
              actual := Pixels.To_Pointer(renderer.get_pixels(0)).all;
              contour_same := True; control_differs := False;
              begin_region;
              -- Coordinates include prefix's eight-unit translation. Keep
              -- away from the two track-facing separator rows, whose owner
              -- remains the Bar, and include outside-edge sentinel pixels.
              for y in physical(8, scale) .. physical(57, scale) loop
                if y < physical(20, scale) or else
                  (y >= physical(28, scale) and then y < physical(36, scale)) or else
                  y >= physical(44, scale)
                then
                  for x in physical(48, scale) .. physical(57, scale) loop
                    compare_pixel(x, y, expected(y * 128 + x));
                    contour_same := contour_same and then
                      actual(y * 128 + x) = expected(y * 128 + x);
                    control_differs := control_differs or else
                      saved_pixels(y * 128 + x) /= expected(y * 128 + x);
                  end loop;
                end if;
              end loop;
              report_region("shared_outer", scale, opaque_border);
              all_contours_same := all_contours_same and contour_same;
              if not opaque_border then
                all_controls_differ := all_controls_differ and control_differs;
              end if;
              retained_same := True; leading_present := False;
              begin_region;
              for y in physical(8, scale) .. physical(55, scale) loop
                for x in physical(41, scale) .. physical(46, scale) loop
                  compare_pixel(x, y, leading_expected(y * 128 + x));
                  retained_same := retained_same and then
                    actual(y * 128 + x) = leading_expected(y * 128 + x);
                  if y < physical(20, scale) or else y >= physical(44, scale) then
                    leading_present := leading_present or else
                      actual(y * 128 + x) /= expected(y * 128 + x);
                  end if;
                end loop;
              end loop;
              report_region("leading_arc", scale, opaque_border);
              Clair.Test.Assertions.assert_true (reporter, leading_present,
                "The retained leading cap stroke differs from the cap-fill-only reference.");
              begin_region;
              -- Sample both separators across the half-cap partition, away
              -- from the trailing Frame ring and the curved leading edge.
              for y in physical(22, scale) .. physical(25, scale) loop
                for x in physical(43, scale) .. physical(53, scale) loop
                  compare_pixel(x, y, saved_pixels(y * 128 + x));
                  retained_same := retained_same and then
                    actual(y * 128 + x) = saved_pixels(y * 128 + x);
                end loop;
              end loop;
              report_region("upper_separator", scale, opaque_border);
              begin_region;
              for y in physical(39, scale) .. physical(42, scale) loop
                for x in physical(43, scale) .. physical(53, scale) loop
                  compare_pixel(x, y, saved_pixels(y * 128 + x));
                  retained_same := retained_same and then
                    actual(y * 128 + x) = saved_pixels(y * 128 + x);
                end loop;
              end loop;
              report_region("lower_separator", scale, opaque_border);
              all_retained_same := all_retained_same and retained_same;
            end if;
            Guiyom.Render_Commands.clear(batch);
            destroy_once;
          end loop;
        end loop;
      end loop;
      -- Exact equality is required against each region's intended primitive;
      -- no numeric antialiasing tolerance is used.
      Clair.Test.Assertions.assert_true (reporter, all_contours_same,
        "Shared R8 cap arcs and straight trailing edge equal one normal fill plus one Frame outline at every scale.");
      Clair.Test.Assertions.assert_true (reporter, all_controls_differ,
        "The ordinary double-outline control differs from the single-owner half-alpha reference.");
      Clair.Test.Assertions.assert_true (reporter, all_retained_same,
        "Leading endpoint contours equal the expected clipped normal caps; complete separators retain uncut normal Bar coverage.");
      -- Exercise actual shared-policy fallback commands at small forced
      -- allocations. Curvature may clamp here; no full-R8 claim is made.
      declare
        tiny_extents : constant array (1 .. 7) of Guiyom.Extent :=
          [0, 1, 2, 3, 15, 16, 17];
        outside_clear : Boolean;
      begin
        for width of tiny_extents loop
          for height of tiny_extents loop
            root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => definition);
            frame := Guiyom.Widget.Frame.create (full_bounds_child => True);
            attach_once(root, Guiyom.Widget.Widget_Access(frame));
            area := Guiyom.Widget.Scroll_Area.create
              (horizontal_policy => Guiyom.Widget.Scroll_Area.Never,
               vertical_policy => Guiyom.Widget.Scroll_Area.Always,
               scroll_bar_spacing => 0,
               vertical_track_side_rails => Bars.Frame_Shared_Trailing_Contour);
            attach_once(Guiyom.Widget.Widget_Access(frame), Guiyom.Widget.Widget_Access(area));
            frame.measure (UNBOUNDED);
            frame.arrange ((0, 0, width, height));
            Clair.Test.Assertions.assert_true (reporter,
              frame.get_geometry = (0, 0, width, height) and then
              area.get_geometry = (0, 0, width, height),
              "Tiny shared Frame/Area allocations retain the exact forced full bounds.");
            prefix(batch, (1, 1), False);
            frame.draw(batch);
            -- draw_batch validates the complete batch before native entry;
            -- any invalid tiny-policy command therefore fails this case.
            renderer.draw_batch(batch, 0);
            actual := Pixels.To_Pointer(renderer.get_pixels(0)).all;
            outside_clear := True;
            for y in 0 .. 127 loop
              for x in 0 .. 127 loop
                if x < 8 or else y < 8 or else
                  x >= 8 + Natural(width) or else y >= 8 + Natural(height)
                then
                  outside_clear := outside_clear and then actual(y * 128 + x) = 0;
                end if;
              end loop;
            end loop;
            Clair.Test.Assertions.assert_true (reporter, outside_clear,
              "Tiny shared-policy native paint does not expand beyond its actual allocation.");
            Guiyom.Render_Commands.clear(batch);
            destroy_once;
          end loop;
        end loop;
      end;
      -- An Automatic area without content needs no bar. Frame-last must not
      -- leave a missing outer contour when the optional shared peer is absent.
      root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => definition);
      frame := Guiyom.Widget.Frame.create (full_bounds_child => True);
      attach_once(root, Guiyom.Widget.Widget_Access(frame));
      area := Guiyom.Widget.Scroll_Area.create
        (horizontal_policy => Guiyom.Widget.Scroll_Area.Never,
         vertical_policy => Guiyom.Widget.Scroll_Area.Automatic,
         vertical_track_side_rails => Bars.Frame_Shared_Trailing_Contour);
      attach_once(Guiyom.Widget.Widget_Access(frame), Guiyom.Widget.Widget_Access(area));
      frame.measure (UNBOUNDED); frame.arrange ((0, 0, 48, 48));
      for scale of scales loop
        prefix(batch, scale, False); frame.draw(batch);
        renderer.draw_batch(batch, 0);
        expected := Pixels.To_Pointer(renderer.get_pixels(0)).all;
        area.set_visible(False);
        prefix(batch, scale, False); frame.draw(batch);
        renderer.draw_batch(batch, 0);
        Clair.Test.Assertions.assert_true (reporter,
          expected = Pixels.To_Pointer(renderer.get_pixels(0)).all,
          "Automatic no-overflow composition retains the entire Frame contour without a visible bar.");
        area.set_visible(True);
      end loop;
      Guiyom.Render_Commands.clear(batch);
      destroy_once;
    end;

    scroll.set_geometry (20, 100);
    theme.palette.border := CUSTOM;
    for index in 1 .. 13 loop
      root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => theme);
      widget := make_widget (index, scroll'unchecked_access);
      root.add_child (widget);
      arrange (widget, index);
      Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
      for scale of scales loop
        for opaque in Boolean loop
          policy := Guiyom.Widget.default_border_policy;
          policy.width := (Guiyom.Widget.Explicit_Border, 3);
          policy.display := Guiyom.Widget.Border_Hidden;
          widget.set_border_policy (policy);
          prefix (batch, scale, opaque);
          widget.draw (batch);
          renderer.draw_batch (batch, 0);
          expected := Pixels.To_Pointer (renderer.get_pixels(0)).all;

          policy.display := Guiyom.Widget.Border_Visible;
          policy.color := (Guiyom.Widget.Explicit_Border,
                           Guiyom.COLOR_TRANSPARENT);
          widget.set_border_policy (policy);
          prefix (batch, scale, opaque);
          widget.draw (batch);
          renderer.draw_batch (batch, 0);
          Clair.Test.Assertions.assert_true (reporter,
            expected = Pixels.To_Pointer (renderer.get_pixels(0)).all,
            "Hidden pixels equal transparent Visible with identical geometry.");
          policy.display := Guiyom.Widget.Border_None;
          policy.color := (Guiyom.Widget.Explicit_Border, CUSTOM);
          widget.set_border_policy (policy);
          prefix (batch, scale, opaque);
          widget.draw (batch);
          renderer.draw_batch (batch, 0);
          expected := Pixels.To_Pointer (renderer.get_pixels(0)).all;
          policy.display := Guiyom.Widget.Border_Visible;
          policy.width := (Guiyom.Widget.Explicit_Border, 0);
          widget.set_border_policy (policy);
          prefix (batch, scale, opaque);
          widget.draw (batch);
          renderer.draw_batch (batch, 0);
          Clair.Test.Assertions.assert_true (reporter,
            expected = Pixels.To_Pointer (renderer.get_pixels(0)).all,
            "None pixels equal zero width, including focus and thumb.");

        end loop;
      end loop;
      policy.width := (Guiyom.Widget.Explicit_Border, 3);
      policy.color := (Guiyom.Widget.Explicit_Border, CUSTOM);
      widget.set_border_policy (policy);
      prefix (saved, (3, 2), False);
      widget.draw (saved);
      renderer.draw_batch (saved, 0);
      saved_pixels := Pixels.To_Pointer (renderer.get_pixels(0)).all;
      widget.reset_border_policy;
      theme.palette.border := INK;
      Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
      Guiyom.Widget.destroy (root);
      renderer.draw_batch (saved, 0);
      Clair.Test.Assertions.assert_true (reporter,
        saved_pixels = Pixels.To_Pointer (renderer.get_pixels(0)).all,
        "Saved batch survives policy/Theme mutation and destroy.");
    end loop;
    cleanup;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          cleanup;
        exception
          when secondary : others => stop_failed_fixture(primary, secondary);
        end;
        begin
          declare
            use type Guiyom.Widget.Scroll.Close_Result;
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            scroll.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_native_pixels;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Ada.Text_IO.put_line ("Border_Policy storage bytes:" &
      Integer'image (Guiyom.Widget.Border_Policy'object_size /
                     System.Storage_Unit));
    Clair.Test.Reporter.run_scenario (reporter, "Border extremes and reparent",
      test_extremes_and_reparent'access);
    Clair.Test.Reporter.run_scenario (reporter, "Concurrent border ownership",
      test_concurrent_policy'access);
    Clair.Test.Reporter.run_scenario (reporter, "Border C value contract",
      test_c_policy'access);
    Clair.Test.Reporter.run_scenario (reporter, "Border native snapshots",
      test_native_pixels'access);
    Clair.Test.Reporter.run_scenario (reporter, "Declared border surfaces",
      test_participants'access);
    Clair.Test.Reporter.run_scenario (reporter, "Border invalidation and inset",
      test_invalidation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Border lifecycle and invalid intent",
      test_lifecycle_and_invalid'access);
  end run;
end Tests.Border_Policy;
