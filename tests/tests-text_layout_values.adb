with Ada.Exceptions;
-- ============================================================================
-- tests-text_layout_values.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Clair.Status;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout.Numeric_Evidence;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Text_Layout_Provider;

package body Tests.Text_Layout_Values is

  use type Guiyom.Coord;
  use type Ada.Exceptions.Exception_Id;
  use type Clair.Status.Code;
  use type Guiyom.Text_Layout.Extents;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout.Text_Direction;

  procedure test_default_text_box
    (reporter : in out Clair.Test.Reporter.Context)
  is
    box : Guiyom.Text_Layout.Text_Box;
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       box.bounds.x = 0 and then
       box.bounds.y = 0 and then
       box.bounds.width = 0 and then
       box.bounds.height = 0,
       True,
       "A default text box must have empty logical bounds.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       box.direction = Guiyom.Text_Layout.Left_To_Right,
       True,
       "A default text box must use left-to-right direction.");
  end test_default_text_box;

  procedure test_text_box_array_preserves_values
    (reporter : in out Clair.Test.Reporter.Context)
  is
    boxes : constant Guiyom.Text_Layout.Text_Box_Array
          := [1 =>
                (bounds    => (x      => 10,
                               y      => 20,
                               width  => 30,
                               height => 40),
                 direction => Guiyom.Text_Layout.Left_To_Right),
              2 =>
                (bounds    => (x      => 50,
                               y      => 60,
                               width  => 70,
                               height => 80),
                 direction => Guiyom.Text_Layout.Right_To_Left)];
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       boxes'first = 1 and then boxes'last = 2,
       True,
       "Text box arrays must use positive contiguous indices.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       boxes(1).bounds.x = 10 and then
       boxes(1).bounds.height = 40 and then
       boxes(1).direction = Guiyom.Text_Layout.Left_To_Right,
       True,
       "Text box arrays must preserve left-to-right geometry.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       boxes(2).bounds.x = 50 and then
       boxes(2).bounds.height = 80 and then
       boxes(2).direction = Guiyom.Text_Layout.Right_To_Left,
       True,
       "Text box arrays must preserve right-to-left geometry.");
  end test_text_box_array_preserves_values;

  procedure test_rectangle_modes_are_backend_neutral
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tight_height : constant Guiyom.Text_Layout.Rect_Height_Mode
                 := Guiyom.Text_Layout.Tight;
    line_height : constant Guiyom.Text_Layout.Rect_Height_Mode
                := Guiyom.Text_Layout.Include_Line_Spacing;
    max_width : constant Guiyom.Text_Layout.Rect_Width_Mode
              := Guiyom.Text_Layout.Max;
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(Guiyom.Text_Layout.Rect_Height_Mode'pos (tight_height)),
       Integer(Guiyom.Text_Layout.Rect_Height_Mode'pos
         (Guiyom.Text_Layout.Tight)),
       "The tight height mode must be available without a backend type.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(Guiyom.Text_Layout.Rect_Height_Mode'pos (line_height)),
       Integer(Guiyom.Text_Layout.Rect_Height_Mode'pos
         (Guiyom.Text_Layout.Include_Line_Spacing)),
       "The line-spacing height mode must be backend neutral.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(Guiyom.Text_Layout.Rect_Width_Mode'pos (max_width)),
       Integer(Guiyom.Text_Layout.Rect_Width_Mode'pos
         (Guiyom.Text_Layout.Max)),
       "The maximum width mode must be available without a backend type.");
  end test_rectangle_modes_are_backend_neutral;

  procedure test_numeric_evidence_missing_provider
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_factory;
    layout : Guiyom.Text_Layout.Layout_Access := null;
    live : Boolean := False;
    status : Clair.Status.Code;
    cleanup_started : Boolean := False;
    bound : Guiyom.Coord;
    observed, actual : Guiyom.Text_Layout.Extents;

    procedure cleanup is
    begin
      if cleanup_started then
        return;
      end if;
      cleanup_started := True;
      if layout /= null then
        status := factory.destroy_layout (layout);
        if status /= Clair.Status.OK then
          raise Program_Error with "Reference evidence layout cleanup failed";
        end if;
      end if;
      if live then
        live := False;
        status := provider.release;
        if status /= Clair.Status.OK then
          raise Program_Error with "Reference evidence provider release failed";
        end if;
      end if;
    end cleanup;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    status := provider.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with "Reference evidence provider acquire failed";
    end if;
    live := True;
    status := factory.create_layout (layout);
    if status /= Clair.Status.OK then
      raise Program_Error with "Reference evidence layout creation failed";
    end if;
    layout.set_text ("No native numeric evidence implementation");
    Guiyom.Text_Layout.Numeric_Evidence.set_required (layout.all, True);
    Guiyom.Text_Layout.Numeric_Evidence.query_bound
      (layout.all, bound, observed);
    Clair.Test.Assertions.assert_true
      (reporter, bound = -1 and then observed = (0, 0) and then
       Guiyom.Text_Layout.Reference_Provider.diagnostics.compute_attempts = 0,
       "Pure evidence query must not enter an unsupported custom provider.");
    actual := layout.get_extents;
    Guiyom.Text_Layout.Numeric_Evidence.query_bound
      (layout.all, bound, observed);
    Clair.Test.Assertions.assert_true
      (reporter, bound = -1 and then observed = actual and then
       Guiyom.Text_Layout.Reference_Provider.diagnostics.compute_attempts = 1,
       "Successful custom layout remains ordinary but evidence is unavailable.");
    Guiyom.Text_Layout.Numeric_Evidence.query_bound
      (layout.all, bound, observed);
    Clair.Test.Assertions.assert_true
      (reporter, bound = -1 and then
       Guiyom.Text_Layout.Reference_Provider.diagnostics.compute_attempts = 1,
       "Repeated pure evidence query never computes or probes a provider.");
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Layout.Reference_Provider.diagnostics.live_layouts = 0 and then
       Guiyom.Text_Layout.Reference_Provider.diagnostics.provider_references = 0,
       "Unavailable numeric evidence leaves no extra layout or provider owner.");
  exception
    when primary : others =>
      begin
        cleanup;
      exception
        when secondary : others =>
          -- Cleanup has already consumed its one attempt. Do not retry an
          -- uncertain destroy or finalize the Provider underneath that Layout.
          declare
            message : String (1 .. 256);
            last : Natural := 0;
            name : constant String := Ada.Exceptions.exception_name (secondary);
            count : constant Natural := Natural'min (name'Length, 200);
          begin
            message (1 .. 28) := "Evidence cleanup secondary: ";
            last := 28 + count;
            message (29 .. last) := name (name'First .. name'First + count - 1);
            Ada.Exceptions.raise_exception
              (Ada.Exceptions.exception_identity (primary), message (1 .. last));
          exception
            when raised : others =>
              if Ada.Exceptions.exception_identity (raised) =
                 Ada.Exceptions.exception_identity (primary)
              then
                raise;
              end if;
              Ada.Exceptions.reraise_occurrence (primary);
          end;
      end;
      raise;
  end test_numeric_evidence_missing_provider;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Numeric evidence is optional and its query never computes",
       test_numeric_evidence_missing_provider'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Typography text boxes have safe defaults",
       test_default_text_box'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Typography text box arrays preserve logical geometry",
       test_text_box_array_preserves_values'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Typography rectangle modes are backend neutral",
       test_rectangle_modes_are_backend_neutral'access);
  end run;

end Tests.Text_Layout_Values;
