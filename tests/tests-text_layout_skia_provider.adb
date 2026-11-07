-- ============================================================================
-- tests-text_layout_skia_provider.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Conversion;
with Ada.Real_Time;
with Ada.Text_IO;
with Ada.Strings.Unbounded;
with Ada.Synchronous_Barriers;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Font_Provider;
with Guiyom.Fonts;
with Guiyom.Fonts.Skia;
with Guiyom.Graphics.Skia;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Identity.Skia;
with Guiyom.Render_Resources;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout.Numeric_Evidence;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout.Skia;
with Guiyom.Text_Layout.Skia.Tester;
with Skia.Canvas;
with Skia.Image_Info;
with Skia.Surface;
with Skia.Font_Collection;
with Skia.FontMgr;
with Skia.Paragraph;
with Skia.Paragraph_Builder;
with Skia.Paragraph_Style;
with Skia.Strut_Style;
with Skia.Text_Style;
with Skia.Unicode;
with System;

package body Tests.Text_Layout_Skia_Provider is

  use type Clair.Status.Code;
  use type Guiyom.Fonts.Description;
  use type Guiyom.Text_Layout.Extents;
  use type System.Address;
  use type Guiyom.Font_Provider.Provider_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Coord;
  use type Ada.Exceptions.Exception_Id;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Guiyom.Text_Layout_Provider.Text_Resource_Kind;
  use type Standard.Skia.FontMgr.Handle;

  type Provider_Fixture is limited record
    graphics_owner   : Guiyom.Graphics.Skia.Provider_Owner;
    font_owner       : Guiyom.Fonts.Skia.Provider_Owner;
    text_layout_owner : Guiyom.Text_Layout.Skia.Provider_Owner;
    graphics_live    : Boolean := False;
    font_live        : Boolean := False;
  end record;

  procedure assert_status
    (reporter : in out Clair.Test.Reporter.Context;
     actual   : Clair.Status.Code;
     expected : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(actual), Integer(expected), message);
  end assert_status;

  function graphics_provider (fixture : Provider_Fixture)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    return Guiyom.Graphics.Skia.get_provider (fixture.graphics_owner);
  end graphics_provider;

  function font_provider (fixture : Provider_Fixture)
  return Guiyom.Font_Provider.Provider_Access is
  begin
    return Guiyom.Fonts.Skia.get_provider (fixture.font_owner);
  end font_provider;

  function text_provider (fixture : Provider_Fixture)
  return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    return Guiyom.Text_Layout.Skia.get_provider (fixture.text_layout_owner);
  end text_provider;

  procedure release_text_all (fixture : in out Provider_Fixture)
  is
    current : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      text_provider (fixture);
    status : Clair.Status.Code;
  begin
    if current = null then
      return;
    end if;
    for index in 1 ..
      Guiyom.Text_Layout.Skia.Tester.get_reference_count
        (fixture.text_layout_owner)
    loop
      pragma unreferenced (index);
      status := Guiyom.Text_Layout_Provider.release (current.all);
      exit when status /= Clair.Status.OK;
    end loop;
  end release_text_all;

  procedure initialize (fixture : in out Provider_Fixture)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Graphics.Skia.create_provider (fixture.graphics_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Graphics owner creation failed";
    end if;
    status := Guiyom.Fonts.Skia.create_provider (fixture.font_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Font owner creation failed";
    end if;
    status := Guiyom.Text_Layout.Skia.create_provider (fixture.text_layout_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Text Layout owner creation failed";
    end if;

    status := Guiyom.Graphics_Provider.acquire (graphics_provider (fixture).all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Graphics acquire failed";
    end if;
    fixture.graphics_live := True;

    status := Guiyom.Font_Provider.acquire (font_provider (fixture).all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Font acquire failed";
    end if;
    fixture.font_live := True;
    Guiyom.Text_Layout.Skia.Tester.reset_diagnostics (fixture.text_layout_owner);
  end initialize;

  procedure finalize (fixture : in out Provider_Fixture)
  is
    status : Clair.Status.Code;
  begin
    release_text_all (fixture);
    if text_provider (fixture) /= null then
      status := Guiyom.Text_Layout.Skia.destroy_provider (fixture.text_layout_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Text Layout owner destruction failed";
      end if;
    end if;

    if fixture.font_live then
      status := Guiyom.Font_Provider.release (font_provider (fixture).all);
      fixture.font_live := False;
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Font release failed";
      end if;
    end if;
    if font_provider (fixture) /= null then
      status := Guiyom.Fonts.Skia.destroy_provider (fixture.font_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Font owner destruction failed";
      end if;
    end if;

    if fixture.graphics_live then
      status := Guiyom.Graphics_Provider.release (graphics_provider (fixture).all);
      fixture.graphics_live := False;
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Graphics release failed";
      end if;
    end if;
    if graphics_provider (fixture) /= null then
      status := Guiyom.Graphics.Skia.destroy_provider (fixture.graphics_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Graphics owner destruction failed";
      end if;
    end if;
  exception
    when others =>
      null;
  end finalize;

  procedure test_identity_and_capabilities
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
  begin
    initialize (fixture);
    declare
      provider_a : constant Guiyom.Text_Layout_Provider.Provider_Access :=
        text_provider (fixture);
      provider_b : constant Guiyom.Text_Layout_Provider.Provider_Access :=
        text_provider (fixture);
      capabilities : constant Guiyom.Text_Layout_Provider.Capabilities :=
        Guiyom.Text_Layout_Provider.get_capabilities (provider_a.all);
    begin
      Clair.Test.Assertions.assert_true
        (reporter, provider_a = provider_b,
         "One Skia Text Layout owner must publish one stable Provider object.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Text_Layout_Provider.get_identity (provider_a.all) =
           Guiyom.Provider_Identity.Skia.TEXT_LAYOUT_PROVIDER_ID and then
         Guiyom.Text_Layout_Provider.get_text_resource_family (provider_a.all) =
           Guiyom.Provider_Identity.Skia.TEXT_RESOURCE_FAMILY_ID and then
         Guiyom.Text_Layout_Provider.get_text_resource_kind (provider_a.all) =
           Guiyom.Text_Layout_Provider.Native_Text_Resource,
         "The Skia Text Layout Provider must publish stable identities.");
      Clair.Test.Assertions.assert_true
        (reporter,
         capabilities.supports_bidirectional_text and then
         capabilities.supports_range_geometry and then
         capabilities.supports_hit_testing,
         "Skia text-layout capabilities must match Skia Paragraph.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Text_Layout_Provider.accepts_font_resource_family
           (provider_a.all,
            Guiyom.Provider_Identity.Skia.FONT_RESOURCE_FAMILY_ID) and then
         not Guiyom.Text_Layout_Provider.accepts_font_resource_family
           (provider_a.all, Guiyom.Provider_Identity.NULL_RESOURCE_FAMILY_ID),
         "Skia text layout must accept only its declared font family.");
    end;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_identity_and_capabilities;

  procedure test_reference_counted_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
  begin
    initialize (fixture);
    declare
      current : constant Guiyom.Text_Layout_Provider.Provider_Access :=
        text_provider (fixture);
    begin
      assert_status
        (reporter, Guiyom.Text_Layout_Provider.acquire (current.all),
         Clair.Status.OK, "The first Skia text-layout acquire must succeed.");
      assert_status
        (reporter, Guiyom.Text_Layout_Provider.acquire (current.all),
         Clair.Status.OK, "A shared owner-local text-layout acquire must succeed.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Text_Layout.Skia.Tester.get_reference_count
           (fixture.text_layout_owner) = 2 and then
         Guiyom.Text_Layout.Skia.Tester.get_initialization_count
           (fixture.text_layout_owner) = 1 and then
         Guiyom.Text_Layout.Skia.Tester.get_finalization_count
           (fixture.text_layout_owner) = 0 and then
         Guiyom.Fonts.Skia.get_font_manager /=
           Standard.Skia.FontMgr.NULL_HANDLE,
         "Only the first owner-local acquire may activate text layout.");
      assert_status
        (reporter, Guiyom.Text_Layout_Provider.release (current.all),
         Clair.Status.OK, "The first shared text-layout release must succeed.");
      assert_status
        (reporter, Guiyom.Text_Layout_Provider.release (current.all),
         Clair.Status.OK, "The last owner-local text-layout release must succeed.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Text_Layout.Skia.Tester.get_reference_count
           (fixture.text_layout_owner) = 0 and then
         Guiyom.Text_Layout.Skia.Tester.get_finalization_count
           (fixture.text_layout_owner) = 1 and then
         not Guiyom.Text_Layout.Skia.Tester.has_fault (fixture.text_layout_owner) and then
         Guiyom.Fonts.Skia.get_font_manager /=
           Standard.Skia.FontMgr.NULL_HANDLE,
         "Text-layout release must not retire the independently owned Font cache share.");
      assert_status
        (reporter,
         Guiyom.Text_Layout_Provider.release (current.all),
         Clair.Status.CONTRACT_VIOLATION,
         "Skia text layout must reject release without ownership.");
    end;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_reference_counted_lifecycle;

  procedure test_distinct_owners_are_isolated
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first  : Provider_Fixture;
    second : Provider_Fixture;
  begin
    initialize (first);
    initialize (second);
    Clair.Test.Assertions.assert_true
      (reporter, text_provider (first) /= text_provider (second),
       "Distinct Text Layout owners must publish distinct Provider objects.");
    assert_status
      (reporter, Guiyom.Text_Layout_Provider.acquire (text_provider (first).all),
       Clair.Status.OK, "First Text Layout owner acquire must succeed.");
    assert_status
      (reporter, Guiyom.Text_Layout_Provider.acquire (text_provider (second).all),
       Clair.Status.OK, "Second Text Layout owner acquire must succeed.");
    assert_status
      (reporter, Guiyom.Text_Layout_Provider.release (text_provider (first).all),
       Clair.Status.OK, "First Text Layout owner release must succeed.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Layout.Skia.Tester.get_reference_count
         (first.text_layout_owner) = 0 and then
       Guiyom.Text_Layout.Skia.Tester.get_reference_count
         (second.text_layout_owner) = 1,
       "One Text Layout owner release must not alter its peer's lifecycle.");
    assert_status
      (reporter, Guiyom.Text_Layout_Provider.release (text_provider (second).all),
       Clair.Status.OK, "Second Text Layout owner release must succeed.");
    finalize (first);
    finalize (second);
  exception
    when others =>
      finalize (first);
      finalize (second);
      raise;
  end test_distinct_owners_are_isolated;

  procedure test_repeated_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
  begin
    initialize (fixture);
    for cycle in 1 .. 3 loop
      assert_status
        (reporter, Guiyom.Text_Layout_Provider.acquire (text_provider (fixture).all),
         Clair.Status.OK, "Repeated Skia text-layout acquire must succeed.");
      assert_status
        (reporter, Guiyom.Text_Layout_Provider.release (text_provider (fixture).all),
         Clair.Status.OK, "Repeated Skia text-layout release must succeed.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Text_Layout.Skia.Tester.get_initialization_count
           (fixture.text_layout_owner),
         cycle, "Each zero-to-one transition must activate exactly once.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Text_Layout.Skia.Tester.get_finalization_count
           (fixture.text_layout_owner),
         cycle, "Each one-to-zero transition must deactivate exactly once.");
    end loop;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_repeated_lifecycle;

  procedure test_font_style_lowering_is_exact
    (reporter : in out Clair.Test.Reporter.Context)
  is
    function expected_weight (value : Guiyom.Fonts.Weight) return Integer is
    begin
      case value is
        when Guiyom.Fonts.Thin =>
          return 100;
        when Guiyom.Fonts.Extra_Light =>
          return 200;
        when Guiyom.Fonts.Light =>
          return 300;
        when Guiyom.Fonts.Normal =>
          return 400;
        when Guiyom.Fonts.Medium =>
          return 500;
        when Guiyom.Fonts.Semi_Bold =>
          return 600;
        when Guiyom.Fonts.Bold =>
          return 700;
        when Guiyom.Fonts.Extra_Bold =>
          return 800;
        when Guiyom.Fonts.Black =>
          return 900;
      end case;
    end expected_weight;

    function expected_slant (value : Guiyom.Fonts.Style) return Integer is
    begin
      case value is
        when Guiyom.Fonts.Normal =>
          return 0;
        when Guiyom.Fonts.Italic =>
          return 1;
        when Guiyom.Fonts.Oblique =>
          return 2;
      end case;
    end expected_slant;

    native_weight : Integer;
    native_width  : Integer;
    native_slant  : Integer;
  begin
    for weight in Guiyom.Fonts.Weight loop
      Guiyom.Text_Layout.Skia.Tester.lower_font_style_for_test
        (Guiyom.Fonts.create_description
           (family => "sans-serif", weight => weight),
         native_weight, native_width, native_slant);
      Clair.Test.Assertions.assert_true
        (reporter,
         native_weight = expected_weight (weight) and then
         native_width = 5 and then native_slant = 0,
         "Every neutral Font Weight must lower to the exact Skia weight.");
    end loop;

    for style in Guiyom.Fonts.Style loop
      Guiyom.Text_Layout.Skia.Tester.lower_font_style_for_test
        (Guiyom.Fonts.create_description
           (family => "sans-serif", style => style),
         native_weight, native_width, native_slant);
      Clair.Test.Assertions.assert_true
        (reporter,
         native_weight = 400 and then native_width = 5 and then
         native_slant = expected_slant (style),
         "Every neutral Font Style must lower to the exact Skia slant.");
    end loop;

    for stretch in Guiyom.Fonts.Stretch loop
      Guiyom.Text_Layout.Skia.Tester.lower_font_style_for_test
        (Guiyom.Fonts.create_description
           (family => "sans-serif", stretch => stretch),
         native_weight, native_width, native_slant);
      Clair.Test.Assertions.assert_true
        (reporter,
         native_weight = 400 and then
         native_width = Guiyom.Fonts.Stretch'pos (stretch) + 1 and then
         native_slant = 0,
         "Every neutral Font Stretch must lower to Skia width 1 through 9.");
    end loop;
  end test_font_style_lowering_is_exact;

  procedure test_empty_text_strut_matches_text_style
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Provider_Fixture;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory  : Guiyom.Text_Layout_Factory.Factory_Access := null;
    layout   : Guiyom.Text_Layout.Layout_Access := null;
    status : Clair.Status.Code;

    procedure cleanup is
    begin
      if layout /= null and then factory /= null then
        status := Guiyom.Text_Layout_Factory.destroy_layout
          (factory.all, layout);
      end if;
      if provider /= null and then
         Guiyom.Text_Layout.Skia.Tester.get_reference_count
           (fixture.text_layout_owner) > 0
      then
        status := Guiyom.Text_Layout_Provider.release (provider.all);
      end if;
      finalize (fixture);
    exception
      when others =>
        null;
    end cleanup;
  begin
    initialize (fixture);
    provider := text_provider (fixture);
    status := Guiyom.Text_Layout_Provider.acquire (provider.all);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The strut regression must acquire the Text Layout provider.");
    if status /= Clair.Status.OK then
      cleanup;
      return;
    end if;
    factory := Guiyom.Text_Layout_Factory.from_provider (provider);
    Clair.Test.Assertions.assert_true
      (reporter, factory /= null,
       "The acquired Skia provider must expose its exact Text Layout factory.");
    if factory = null then
      cleanup;
      return;
    end if;

    status := Guiyom.Text_Layout_Factory.create_layout (factory.all, layout);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The exact Skia factory must create the strut regression layout.");
    if status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    layout.set_font_description
      (Guiyom.Fonts.create_description
         (family  => "sans-serif",
          size    => 19,
          weight  => Guiyom.Fonts.Bold,
          style   => Guiyom.Fonts.Italic,
          stretch => Guiyom.Fonts.Semi_Expanded));
    layout.set_max_width (-1);
    layout.set_wrap_mode (Guiyom.Text_Layout.None);

    layout.set_text ("");
    declare
      empty_extents : constant Guiyom.Text_Layout.Extents :=
        layout.get_extents;
    begin
      layout.set_text ("X");
      declare
        text_extents : constant Guiyom.Text_Layout.Extents :=
          layout.get_extents;
      begin
        Clair.Test.Assertions.assert_true
          (reporter,
           empty_extents.height > 0 and then text_extents.height > 0 and then
           empty_extents.height = text_extents.height,
           "Empty-text StrutStyle and non-empty TextStyle must share one " &
           "family/size/weight/style/stretch line-height semantic.");
      end;
    end;

    layout.set_text ("Underline");
    layout.set_underline (False);
    declare
      plain_extents : constant Guiyom.Text_Layout.Extents :=
        layout.get_extents;
    begin
      layout.set_underline (True);
      declare
        decorated_extents : constant Guiyom.Text_Layout.Extents :=
          layout.get_extents;
      begin
        Clair.Test.Assertions.assert_true
          (reporter,
           layout.get_underline and then
           decorated_extents.width = plain_extents.width and then
           decorated_extents.height = plain_extents.height,
           "Skia underline lowering must preserve intrinsic text geometry.");
      end;
    end;

    status := Guiyom.Text_Layout_Factory.destroy_layout (factory.all, layout);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The exact Skia factory must destroy the strut regression layout.");
    status := Guiyom.Text_Layout_Provider.release (provider.all);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The strut regression must release the Text Layout provider.");
    finalize (fixture);
  exception
    when others =>
      cleanup;
      raise;
  end test_empty_text_strut_matches_text_style;

  procedure test_numeric_evidence_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    layout : Guiyom.Text_Layout.Layout_Access := null;
    status : Clair.Status.Code;
    cleanup_started : Boolean := False;
    bound : Guiyom.Coord;
    observed, actual : Guiyom.Text_Layout.Extents;

    procedure unknown (message : String) is
      before : constant Natural :=
        Guiyom.Text_Layout.Skia.Tester.cached_attempts
          (fixture.text_layout_owner);
    begin
      Guiyom.Text_Layout.Numeric_Evidence.query_bound
        (layout.all, bound, observed);
      Clair.Test.Assertions.assert_true
        (reporter, bound = -1 and then observed = (0, 0) and then
         Guiyom.Text_Layout.Skia.Tester.cached_attempts
           (fixture.text_layout_owner) = before, message);
    end unknown;

    procedure complete (message : String) is
    begin
      actual := layout.get_extents;
      Guiyom.Text_Layout.Numeric_Evidence.query_bound
        (layout.all, bound, observed);
      Clair.Test.Assertions.assert_true
        (reporter, bound >= 0 and then observed = actual and then
         bound >= actual.width and then bound >= actual.height, message);
    end complete;

    procedure cleanup is
    begin
      if cleanup_started then
        return;
      end if;
      cleanup_started := True;
      if layout /= null then
        status := factory.destroy_layout (layout);
        if status /= Clair.Status.OK then
          raise Program_Error with "Numeric evidence layout cleanup failed";
        end if;
      end if;
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    provider := text_provider (fixture);
    status := provider.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with "Numeric evidence provider acquire failed";
    end if;
    factory := Guiyom.Text_Layout_Factory.from_provider (provider);
    status := factory.create_layout (layout);
    if status /= Clair.Status.OK then
      raise Program_Error with "Numeric evidence layout creation failed";
    end if;
    layout.set_font_description
      (Guiyom.Fonts.create_description (family => "sans-serif", size => 19));
    layout.set_text ("Numeric evidence");
    layout.set_wrap_mode (Guiyom.Text_Layout.None);
    unknown ("Ordinary dirty Layout query must not shape or infer evidence.");
    actual := layout.get_extents;
    unknown ("Ordinary completed Layout remains uninspected and unavailable.");

    Guiyom.Text_Layout.Numeric_Evidence.set_required (layout.all, True);
    unknown ("Demand changes invalidate evidence without implicit compute.");
    complete ("Demanded completed Skia Layout owns finite native evidence.");
    Guiyom.Text_Layout.Numeric_Evidence.set_required (layout.all, True);
    Guiyom.Text_Layout.Numeric_Evidence.query_bound (layout.all, bound, observed);
    Clair.Test.Assertions.assert_true
      (reporter, bound >= 0 and then observed = actual,
       "Repeated identical demand preserves completed evidence.");

    layout.set_text_color (Guiyom.COLOR_WHITE);
    unknown ("Changed color invalidates completed paint evidence.");
    complete ("Changed color obtains new complete paint evidence.");
    layout.set_underline (True);
    unknown ("Underline invalidates completed paint evidence.");
    complete ("Underline decoration operands are included in evidence.");
    layout.set_text ("Short");
    unknown ("Changed text cannot reuse old numeric evidence.");
    complete ("Changed text publishes its own numeric evidence.");
    layout.set_font_description
      (Guiyom.Fonts.create_description (family => "sans-serif", size => 23));
    unknown ("Changed font invalidates numeric evidence.");
    complete ("Changed font republishes numeric evidence.");

    layout.set_max_width (1_003);
    layout.set_wrap_mode (Guiyom.Text_Layout.Word);
    unknown ("Finite wrapping constraint invalidates evidence.");
    complete ("Finite wrapping constraint obtains complete evidence.");
    Clair.Test.Assertions.assert_true
      (reporter, bound >= 1_003,
       "Evidence includes the actually used original finite width operand.");
    layout.set_wrap_mode (Guiyom.Text_Layout.None);
    complete ("No-wrap layout recomputes without the unused finite width.");
    Clair.Test.Assertions.assert_true
      (reporter, bound < 1_003,
       "Unused finite width is not a native no-wrap operand.");

    layout.set_text ("");
    complete ("Known empty paragraph still owns nonzero strut evidence.");
    Clair.Test.Assertions.assert_true
      (reporter, actual.height > 0 and then bound >= 23,
       "Empty paragraph is not inferred as zero from absent paint callbacks.");

    Guiyom.Text_Layout.Numeric_Evidence.set_required (layout.all, False);
    unknown ("Clearing demand retires the completed evidence.");
    actual := layout.get_extents;
    unknown ("Recomputed ordinary Layout remains unavailable.");
    Guiyom.Text_Layout.Numeric_Evidence.set_required (layout.all, True);
    unknown ("Re-enabled demand cannot resurrect the old evidence.");
    complete ("Re-enabled demand requires a new successful completion.");
    declare
      endpoint : constant Float := 2.0 ** 63;
      predecessor : constant Float := Float'adjacent (endpoint, 0.0);
      converted : Guiyom.Coord;
      rejected : Boolean := False;
      ordinary_rejected : Boolean := False;
      previous : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
        Guiyom.Text_Layout.Skia.Tester.current_resource (layout.all);
    begin
      converted := Guiyom.Text_Layout.Skia.Tester.convert_layout_extent
        (predecessor, True);
      Clair.Test.Assertions.assert_true
        (reporter, converted = Guiyom.Coord(predecessor),
         "The largest binary32 extent below 2**63 remains representable.");
      begin
        converted := Guiyom.Text_Layout.Skia.Tester.convert_layout_extent
          (endpoint, True);
      exception
        when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected,
         "The rounded-up Coord endpoint is expected unavailable before conversion.");
      begin
        converted := Guiyom.Text_Layout.Skia.Tester.convert_layout_extent
          (endpoint, False);
      exception
        when Constraint_Error | Program_Error => ordinary_rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, ordinary_rejected,
         "Ordinary conversion preserves its existing failure identity.");

      -- An empty paragraph exercises actual finite strut overflow without
      -- constructing a huge glyph array or allocating a huge render surface.
      layout.set_font_description
        (Guiyom.Fonts.create_description
           (family => "sans-serif", size => Guiyom.Coord'Last));
      rejected := False;
      begin
        actual := layout.get_extents;
      exception
        when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
          rejected := True;
      end;
      unknown ("Rejected native strut overflow leaves no current evidence.");
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then
         Guiyom.Text_Layout.Skia.Tester.current_resource (layout.all).handle =
           previous.handle and then
         not Guiyom.Text_Layout.Skia.Tester.has_cleanup_failure (layout.all),
         "Actual finite strut overflow retires temporaries, retaining old ownership.");
      layout.set_font_description
        (Guiyom.Fonts.create_description (family => "sans-serif", size => 23));
      complete ("Valid replacement after numeric rejection can complete normally.");
    end;
    cleanup;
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
  end test_numeric_evidence_lifecycle;

  procedure test_failed_rebuild_preserves_resources
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    layout : Guiyom.Text_Layout.Layout_Access := null;
    retained : Guiyom.Render_Resources.Paragraph_Reference;
    original : Guiyom.Render_Resources.Paragraph_Resource_View;
    desc : Guiyom.Fonts.Description :=
      Guiyom.Fonts.create_description (family => "sans-serif", size => 14);
    status : Clair.Status.Code;

    procedure cleanup is
    begin
      Guiyom.Render_Resources.clear (retained);
      if layout /= null and then factory /= null then
        status := Guiyom.Text_Layout_Factory.destroy_layout
          (factory.all, layout);
      end if;
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    provider := text_provider (fixture);
    status := Guiyom.Text_Layout_Provider.acquire (provider.all);
    assert_status (reporter, status, Clair.Status.OK,
                   "The rebuild test must acquire its exact Provider.");
    if status /= Clair.Status.OK then
      cleanup;
      return;
    end if;
    factory := Guiyom.Text_Layout_Factory.from_provider (provider);
    status := Guiyom.Text_Layout_Factory.create_layout (factory.all, layout);
    assert_status (reporter, status, Clair.Status.OK,
                   "The rebuild test must create its exact Layout.");
    if status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Guiyom.Text_Layout.Numeric_Evidence.set_required (layout.all, True);
    layout.set_text ("Retained font paragraph");
    layout.set_font_description (desc);
    layout.retain_paragraph_resource (retained);
    original := Guiyom.Render_Resources.snapshot (retained);

    -- Repeated equal descriptors must not enter concrete construction.
    Guiyom.Text_Layout.Skia.Tester.fail_next_construction (layout.all, 1);
    layout.set_font_description (desc);
    declare
      ignored : constant Guiyom.Text_Layout.Extents := layout.get_extents;
      pragma unreferenced (ignored);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Text_Layout.Skia.Tester.current_resource
           (layout.all).handle = original.handle,
         "Equal descriptors must keep the current paragraph without shaping.");
    end;

    for stage in 1 .. 5 loop
      declare
        before : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
          Guiyom.Text_Layout.Skia.Tester.current_resource (layout.all);
        extents : constant Guiyom.Text_Layout.Extents := layout.get_extents;
        references : constant Natural :=
          Guiyom.Text_Layout.Skia.Tester.get_reference_count
            (fixture.text_layout_owner);
        failed : Boolean := False;
      begin
        desc.size := 20 + Guiyom.Coord(stage);
        layout.set_font_description (desc);
        Guiyom.Text_Layout.Skia.Tester.fail_next_construction
          (layout.all, stage);
        begin
          declare
            ignored : constant Guiyom.Text_Layout.Extents := layout.get_extents;
            pragma unreferenced (ignored);
          begin
            null;
          end;
        exception
          when error : Storage_Error =>
            failed := Ada.Exceptions.exception_message (error) =
              "Skia layout construction failure injection";
        end;
        Clair.Test.Assertions.assert_true
          (reporter,
           failed and then layout.get_font_description = desc and then
           Guiyom.Text_Layout.Skia.Tester.current_resource
             (layout.all).handle = before.handle and then
           Guiyom.Text_Layout.Skia.Tester.committed_extents
             (layout.all) = extents and then
           Guiyom.Text_Layout.Skia.Tester.get_reference_count
             (fixture.text_layout_owner) = references and then
           not Guiyom.Text_Layout.Skia.Tester.has_cleanup_failure (layout.all),
           "Every failed preparation stage must preserve primary failure, " &
           "request, committed metrics/resource, and exact Provider count.");

        declare
          bound : Guiyom.Coord;
          observed : Guiyom.Text_Layout.Extents;
        begin
          Guiyom.Text_Layout.Numeric_Evidence.query_bound
            (layout.all, bound, observed);
          Clair.Test.Assertions.assert_true
            (reporter, bound = -1 and then observed = (0, 0),
             "Failed compute must not expose retained old paragraph evidence.");
        end;

        declare
          refreshed : constant Guiyom.Text_Layout.Extents := layout.get_extents;
          bound : Guiyom.Coord;
          observed : Guiyom.Text_Layout.Extents;
        begin
          Guiyom.Text_Layout.Numeric_Evidence.query_bound
            (layout.all, bound, observed);
          Clair.Test.Assertions.assert_true
            (reporter, bound >= 0 and then observed = refreshed,
             "Successful retry publishes evidence for the replacement only.");
          Clair.Test.Assertions.assert_true
            (reporter,
             refreshed.height > 0 and then
             Guiyom.Text_Layout.Skia.Tester.current_resource
               (layout.all).handle /= before.handle and then
             Guiyom.Render_Resources.snapshot (retained).handle =
               original.handle and then
             Standard.Skia.Paragraph.get_height
               (Standard.Skia.Paragraph.Handle(original.handle)) > 0.0 and then
             Guiyom.Text_Layout.Skia.Tester.get_reference_count
               (fixture.text_layout_owner) = 3,
             "The next ordinary refresh must succeed while the older " &
             "independent paragraph remains usable and owns its Provider.");
        end;
      end;
    end loop;

    status := Guiyom.Text_Layout_Factory.destroy_layout (factory.all, layout);
    assert_status (reporter, status, Clair.Status.OK,
                   "The exact factory must destroy the current Layout.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Layout.Skia.Tester.get_reference_count
         (fixture.text_layout_owner) = 2 and then
       Standard.Skia.Paragraph.get_height
         (Standard.Skia.Paragraph.Handle(original.handle)) > 0.0,
       "The retained paragraph must survive Layout destruction.");
    Guiyom.Render_Resources.clear (retained);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Text_Layout.Skia.Tester.get_reference_count
         (fixture.text_layout_owner), 1,
       "All temporary and retained paragraph acquisitions must drain.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_failed_rebuild_preserves_resources;

  procedure test_cleanup_failure_closes_rebuild
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    layout : Guiyom.Text_Layout.Layout_Access := null;
    old_layout : Guiyom.Text_Layout.Layout_Access := null;
    old_resource : Guiyom.Render_Resources.Paragraph_Reference;
    old_provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    old_factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_factory;
    published : Guiyom.Render_Resources.Paragraph_Resource_View;
    status : Clair.Status.Code;
    failed : Boolean := False;
    rejected : Boolean := False;

    procedure cleanup is
    begin
      Guiyom.Text_Layout.Reference_Provider.fail_release_on (0);
      Guiyom.Render_Resources.clear (old_resource);
      if old_layout /= null then
        status := Guiyom.Text_Layout_Factory.destroy_layout
          (old_factory.all, old_layout);
      end if;
      if layout /= null and then factory /= null then
        status := Guiyom.Text_Layout_Factory.destroy_layout
          (factory.all, layout);
      end if;
      -- The reference fixture's injected failure is explicitly before its
      -- decrement. Drain that test-owned share only during fixture teardown.
      for index in 1 .. Guiyom.Text_Layout.Reference_Provider.diagnostics
        .provider_references
      loop
        pragma unreferenced (index);
        status := Guiyom.Text_Layout_Provider.release (old_provider.all);
        exit when status /= Clair.Status.OK;
      end loop;
      finalize (fixture);
    end cleanup;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Guiyom.Text_Layout.Reference_Provider.set_emit_paragraph_resources (True);
    initialize (fixture);
    provider := text_provider (fixture);
    status := Guiyom.Text_Layout_Provider.acquire (provider.all);
    assert_status (reporter, status, Clair.Status.OK,
                   "The cleanup test must acquire its Skia Provider.");
    factory := Guiyom.Text_Layout_Factory.from_provider (provider);
    status := Guiyom.Text_Layout_Factory.create_layout (factory.all, layout);
    assert_status (reporter, status, Clair.Status.OK,
                   "The cleanup test must create its Skia Layout.");

    status := Guiyom.Text_Layout_Provider.acquire (old_provider.all);
    assert_status (reporter, status, Clair.Status.OK,
                   "The old token must own its fault-injectable Provider.");
    status := Guiyom.Text_Layout_Factory.create_layout
      (old_factory.all, old_layout);
    assert_status (reporter, status, Clair.Status.OK,
                   "The reference factory must create the old token owner.");
    old_layout.set_text ("Old resource");
    old_layout.retain_paragraph_resource (old_resource);
    status := Guiyom.Text_Layout_Factory.destroy_layout
      (old_factory.all, old_layout);
    assert_status (reporter, status, Clair.Status.OK,
                   "Only the transferred old token must remain.");
    Guiyom.Text_Layout.Skia.Tester.swap_current_resource
      (layout.all, old_resource);

    layout.set_text ("New native resource");
    layout.set_font_description
      (Guiyom.Fonts.create_description (family => "sans-serif", size => 20));
    Guiyom.Text_Layout.Reference_Provider.fail_release_on
      (1, raise_storage => True);
    begin
      declare
        ignored : constant Guiyom.Text_Layout.Extents := layout.get_extents;
        pragma unreferenced (ignored);
      begin
        null;
      end;
    exception
      when error : Storage_Error =>
        failed := Ada.Exceptions.exception_message (error) =
          "reference injected provider release failure";
    end;
    published := Guiyom.Text_Layout.Skia.Tester.current_resource (layout.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then
       Guiyom.Text_Layout.Skia.Tester.has_cleanup_failure (layout.all) and then
       published.handle /= System.NULL_ADDRESS and then
       published.provider =
         Guiyom.Provider_Identity.Skia.TEXT_LAYOUT_PROVIDER_ID,
       "Old-token cleanup must retain the exact primary failure, record " &
       "closed admission, and keep the already-published current token.");

    Guiyom.Text_Layout.Skia.Tester.fail_next_construction (layout.all, 1);
    begin
      declare
        ignored : constant Guiyom.Text_Layout.Extents := layout.get_extents;
        pragma unreferenced (ignored);
      begin
        null;
      end;
    exception
      when error : Program_Error =>
        rejected := Ada.Exceptions.exception_message (error) =
          "Guiyom.Text_Layout.Skia: paragraph cleanup previously failed";
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Text_Layout.Skia.Tester.current_resource
         (layout.all).handle = published.handle and then
       Guiyom.Text_Layout.Reference_Provider.diagnostics.release_attempts = 1
         and then
       Guiyom.Text_Layout.Reference_Provider.diagnostics
         .live_paragraph_resources = 0 and then
       Guiyom.Text_Layout.Skia.Tester.get_reference_count
         (fixture.text_layout_owner) = 2,
       "A later query must not rebuild, retry consumed cleanup, or lose " &
       "the known current ownership after cleanup failure.");

    status := Guiyom.Text_Layout_Factory.destroy_layout (factory.all, layout);
    assert_status (reporter, status, Clair.Status.OK,
                   "Finalization must still clear the known current token.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Text_Layout.Skia.Tester.get_reference_count
         (fixture.text_layout_owner), 1,
       "Closed rebuild admission must not prevent final known cleanup.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_cleanup_failure_closes_rebuild;

  procedure test_native_failure_status
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    for operation in 1 .. 6 loop
      declare
        failed : Boolean := False;
      begin
        begin
          case operation is
            when 1 =>
              Standard.Skia.Text_Style.set_font_families
                (Standard.Skia.Text_Style.NULL_HANDLE, [1 .. 0 => <>]);
            when 2 =>
              Standard.Skia.Strut_Style.set_font_families
                (Standard.Skia.Strut_Style.NULL_HANDLE, [1 .. 0 => <>]);
            when 3 =>
              Standard.Skia.Paragraph_Style.set_text_style
                (Standard.Skia.Paragraph_Style.NULL_HANDLE,
                 Standard.Skia.Text_Style.NULL_HANDLE);
            when 4 =>
              declare
                builder : constant Standard.Skia.Paragraph_Builder.Handle :=
                  Standard.Skia.Paragraph_Builder.make
                    (Standard.Skia.Paragraph_Style.NULL_HANDLE,
                     Standard.Skia.Font_Collection.NULL_HANDLE,
                     Standard.Skia.Unicode.NULL_HANDLE);
              begin
                Standard.Skia.Paragraph_Builder.destroy (builder);
              end;
            when 5 =>
              Standard.Skia.Paragraph.layout
                (Standard.Skia.Paragraph.NULL_HANDLE, 100.0);
            when 6 =>
              Standard.Skia.Paragraph.layout
                (Standard.Skia.Paragraph.NULL_HANDLE,
                 Standard.Skia.scalar_infinity);
          end case;
        exception
          when Program_Error =>
            failed := True;
        end;
        Clair.Test.Assertions.assert_true
          (reporter, failed,
           "A native failure status must become an Ada Program_Error.");
      end;
    end loop;
  end test_native_failure_status;

  procedure test_explicit_native_inputs
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
    family : constant String := "sans-serif";
    unusual : constant String := "A" & Character'val (0) & "B";
    families : constant Standard.Skia.String_View_Array :=
      [5 => (data => unusual'address, size => unusual'length),
       6 => (data => family'address, size => family'length),
       7 => (data => System.NULL_ADDRESS, size => 0)];
    style : Standard.Skia.Text_Style.Handle :=
      Standard.Skia.Text_Style.NULL_HANDLE;
    strut : Standard.Skia.Strut_Style.Handle :=
      Standard.Skia.Strut_Style.NULL_HANDLE;
    paragraph_style : Standard.Skia.Paragraph_Style.Handle :=
      Standard.Skia.Paragraph_Style.NULL_HANDLE;
    unicode : Standard.Skia.Unicode.Handle := Standard.Skia.Unicode.NULL_HANDLE;
    builder : Standard.Skia.Paragraph_Builder.Handle :=
      Standard.Skia.Paragraph_Builder.NULL_HANDLE;
    paragraph : Standard.Skia.Paragraph.Handle :=
      Standard.Skia.Paragraph.NULL_HANDLE;
    collection : Standard.Skia.Font_Collection.Handle :=
      Standard.Skia.Font_Collection.NULL_HANDLE;

    procedure clear_native is
    begin
      Standard.Skia.Paragraph.destroy (paragraph);
      paragraph := Standard.Skia.Paragraph.NULL_HANDLE;
      Standard.Skia.Paragraph_Builder.destroy (builder);
      builder := Standard.Skia.Paragraph_Builder.NULL_HANDLE;
      Standard.Skia.Font_Collection.unref (collection);
      collection := Standard.Skia.Font_Collection.NULL_HANDLE;
      Standard.Skia.Unicode.unref (unicode);
      unicode := Standard.Skia.Unicode.NULL_HANDLE;
      Standard.Skia.Paragraph_Style.destroy (paragraph_style);
      paragraph_style := Standard.Skia.Paragraph_Style.NULL_HANDLE;
      Standard.Skia.Text_Style.destroy (style);
      style := Standard.Skia.Text_Style.NULL_HANDLE;
      Standard.Skia.Strut_Style.destroy (strut);
      strut := Standard.Skia.Strut_Style.NULL_HANDLE;
    end clear_native;
  begin
    initialize (fixture);
    for iteration in 1 .. 16 loop
      style := Standard.Skia.Text_Style.create;
      strut := Standard.Skia.Strut_Style.create;
      Standard.Skia.Text_Style.set_font_families (style, [1 .. 0 => <>]);
      Standard.Skia.Strut_Style.set_font_families (strut, [1 .. 0 => <>]);
      Standard.Skia.Text_Style.set_font_families (style, families);
      Standard.Skia.Strut_Style.set_font_families (strut, families);
      Standard.Skia.Text_Style.set_decoration
        (style, Standard.Skia.Text_Style.Decoration(iteration mod 8));
      Standard.Skia.Text_Style.set_font_size (style, 18.0);
      paragraph_style := Standard.Skia.Paragraph_Style.create;
      Standard.Skia.Paragraph_Style.set_text_style (paragraph_style, style);
      unicode := Standard.Skia.Unicode.make_icu;
      collection := Standard.Skia.Font_Collection.create;
      Standard.Skia.Font_Collection.set_default_font_manager
        (collection, Guiyom.Fonts.Skia.get_font_manager);
      builder := Standard.Skia.Paragraph_Builder.make
        (paragraph_style, collection, unicode);
      Standard.Skia.Font_Collection.unref (collection);
      collection := Standard.Skia.Font_Collection.NULL_HANDLE;
      Standard.Skia.Unicode.unref (unicode);
      unicode := Standard.Skia.Unicode.NULL_HANDLE;
      Standard.Skia.Paragraph_Style.destroy (paragraph_style);
      paragraph_style := Standard.Skia.Paragraph_Style.NULL_HANDLE;
      Standard.Skia.Text_Style.destroy (style);
      style := Standard.Skia.Text_Style.NULL_HANDLE;
      Standard.Skia.Strut_Style.destroy (strut);
      strut := Standard.Skia.Strut_Style.NULL_HANDLE;
      Standard.Skia.Paragraph_Builder.add_text
        (builder, "One two three four five six");
      paragraph := Standard.Skia.Paragraph_Builder.build (builder);
      Standard.Skia.Paragraph_Builder.destroy (builder);
      builder := Standard.Skia.Paragraph_Builder.NULL_HANDLE;
      Standard.Skia.Paragraph.layout
        (paragraph, Standard.Skia.scalar_infinity);
      Clair.Test.Assertions.assert_equal_natural
        (reporter, Standard.Skia.Paragraph.get_line_count (paragraph), 1,
         "Actual scalar infinity must cross the Ada layout argument.");
      Standard.Skia.Paragraph.layout (paragraph, 30.0);
      Clair.Test.Assertions.assert_true
        (reporter, Standard.Skia.Paragraph.get_line_count (paragraph) > 1,
         "Retained Unicode and family bytes must survive temporary release.");
      clear_native;
    end loop;
    finalize (fixture);
  exception
    when others =>
      clear_native;
      finalize (fixture);
      raise;
  end test_explicit_native_inputs;


  procedure test_provider_pins_font_manager_generation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    layout : Guiyom.Text_Layout.Layout_Access := null;
    status : Clair.Status.Code;
    extents : Guiyom.Text_Layout.Extents;
    captured : Standard.Skia.FontMgr.Handle;
  begin
    initialize (fixture);
    provider := text_provider (fixture);
    status := provider.acquire;
    assert_status (reporter, status, Clair.Status.OK, "Generation fixture text acquire.");
    captured := Guiyom.Text_Layout.Skia.Tester.captured_manager (fixture.text_layout_owner);
    factory := Guiyom.Text_Layout_Factory.from_provider (provider);
    status := font_provider (fixture).release;
    fixture.font_live := False;
    assert_status (reporter, status, Clair.Status.OK, "Release originating Font Provider share.");
    status := factory.create_layout (layout);
    assert_status (reporter, status, Clair.Status.OK, "An acquired Text Provider alone admits layouts.");
    layout.set_text ("Exact captured manager generation");
    extents := layout.get_extents;
    Clair.Test.Assertions.assert_true
      (reporter, extents.width > 0 and then extents.height > 0,
       "First construction after Font share release must retain font service.");
    layout.set_text (String'(1 .. 1_048_577 => 'a'));
    extents := layout.get_extents;
    Clair.Test.Assertions.assert_true
      (reporter, extents.width > 0 and then extents.height > 0,
       "Oversized construction must use the acquired Text Provider's manager.");
    for index in 1 .. 1_025 loop
      layout.set_text ("Old generation rollover" & Natural'Image (index));
      extents := layout.get_extents;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, extents.width > 0 and then extents.height > 0,
       "Count rollover must work without any Font Provider share.");
    status := font_provider (fixture).acquire;
    fixture.font_live := status = Clair.Status.OK;
    assert_status (reporter, status, Clair.Status.OK, "Recreate global Font Provider generation.");
    Clair.Test.Assertions.assert_true
      (reporter,
       captured /= Standard.Skia.FontMgr.NULL_HANDLE and then
       captured = Guiyom.Text_Layout.Skia.Tester.captured_manager (fixture.text_layout_owner) and then
       captured /= Guiyom.Fonts.Skia.get_font_manager,
       "Text Provider must keep its exact old manager across global generation recreation.");
    layout.set_text ("Existing text generation remains usable");
    extents := layout.get_extents;
    Clair.Test.Assertions.assert_true
      (reporter, extents.width > 0, "Global manager recreation must not disturb acquired Text Provider.");
    status := factory.destroy_layout (layout);
    assert_status (reporter, status, Clair.Status.OK, "Generation layout cleanup.");
    finalize (fixture);
  exception
    when others =>
      if layout /= null then status := factory.destroy_layout (layout); end if;
      finalize (fixture);
      raise;
  end test_provider_pins_font_manager_generation;

  procedure test_shared_provider_short_layout_latency
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    status : Clair.Status.Code;
    barrier : Ada.Synchronous_Barriers.Synchronous_Barrier (2);
    protected measurements is
      procedure record_short (elapsed : Duration);
      procedure fail;
      function maximum return Duration;
      function failures return Natural;
    private
      worst : Duration := 0.0;
      errors : Natural := 0;
    end measurements;
    protected body measurements is
      procedure record_short (elapsed : Duration) is
      begin worst := Duration'Max (worst, elapsed); end;
      procedure fail is begin errors := errors + 1; end;
      function maximum return Duration is (worst);
      function failures return Natural is (errors);
    end measurements;
  begin
    initialize (fixture);
    provider := text_provider (fixture);
    status := provider.acquire;
    assert_status (reporter, status, Clair.Status.OK, "Mixed workload provider acquire.");
    factory := Guiyom.Text_Layout_Factory.from_provider (provider);
    declare
      task type Worker (long_text : Boolean);
      task body Worker is
        layout : Guiyom.Text_Layout.Layout_Access := null;
        local_status : Clair.Status.Code;
        extents : Guiyom.Text_Layout.Extents;
        notified : Boolean;
        started : Ada.Real_Time.Time;
        use type Ada.Real_Time.Time;
      begin
        for index in 1 .. 8 loop
          Ada.Synchronous_Barriers.Wait_For_Release (barrier, notified);
          begin
            if layout = null then
              local_status := factory.create_layout (layout);
              if local_status /= Clair.Status.OK then raise Program_Error; end if;
            end if;
            layout.set_text
              ((if long_text then String'(1 .. 524_288 => 'a') else "Short UI text") &
               Natural'Image (index));
            started := Ada.Real_Time.Clock;
            extents := layout.get_extents;
            if extents.height <= 0 then raise Program_Error; end if;
            if not long_text then
              measurements.record_short
                (Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - started));
            end if;
          exception
            when others => measurements.fail;
          end;
        end loop;
        if layout /= null then local_status := factory.destroy_layout (layout); end if;
      end Worker;
      background : Worker (True);
      foreground : Worker (False);
    begin
      null;
    end;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, measurements.failures, 0, "Shared Provider mixed text sizes must remain correct.");
    Ada.Text_IO.Put_Line
      ("Shared provider: short layout worst seconds=" & Duration'Image (measurements.maximum) &
       " alongside 8 distinct 512KiB layouts");
    finalize (fixture);
  exception
    when others => finalize (fixture); raise;
  end test_shared_provider_short_layout_latency;

  procedure test_independent_provider_progress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first, second : Provider_Fixture;
    status : Clair.Status.Code;
    first_held, progressed : Boolean := False;
    protected completion is
      procedure finish (failed : Boolean; elapsed : Duration);
      entry await_done;
      function failed return Boolean;
      function elapsed return Duration;
    private
      done, error : Boolean := False;
      seconds : Duration := 0.0;
    end completion;
    protected body completion is
      procedure finish (failed : Boolean; elapsed : Duration) is
      begin error := failed; seconds := elapsed; done := True; end;
      entry await_done when done is begin null; end;
      function failed return Boolean is (error);
      function elapsed return Duration is (seconds);
    end completion;
  begin
    initialize (first);
    initialize (second);
    status := text_provider (first).acquire;
    assert_status (reporter, status, Clair.Status.OK, "First independent provider acquire.");
    status := text_provider (second).acquire;
    assert_status (reporter, status, Clair.Status.OK, "Second independent provider acquire.");
    Guiyom.Text_Layout.Skia.Tester.hold_construction (first.text_layout_owner);
    first_held := True;
    declare
      task worker;
      task body worker is
        factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
          Guiyom.Text_Layout_Factory.from_provider (text_provider (second));
        layout : Guiyom.Text_Layout.Layout_Access := null;
        local_status : Clair.Status.Code;
        extents : Guiyom.Text_Layout.Extents;
        started : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
        use type Ada.Real_Time.Time;
      begin
        local_status := factory.create_layout (layout);
        if local_status /= Clair.Status.OK then raise Program_Error; end if;
        for index in 1 .. 1_000 loop
          layout.set_text ("Independent provider" & Natural'Image (index));
          extents := layout.get_extents;
          if extents.height <= 0 then raise Program_Error; end if;
        end loop;
        local_status := factory.destroy_layout (layout);
        completion.finish
          (local_status /= Clair.Status.OK,
           Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - started));
      exception
        when others =>
          if layout /= null then local_status := factory.destroy_layout (layout); end if;
          completion.finish (True, 0.0);
      end worker;
    begin
      select completion.await_done; progressed := True;
      or delay 5.0; end select;
      Guiyom.Text_Layout.Skia.Tester.release_construction (first.text_layout_owner);
      first_held := False;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, progressed and then not completion.failed,
       "A blocked Provider must not block an independent Provider's native layouts.");
    Ada.Text_IO.Put_Line
      ("Independent provider: 1000 varied short layouts seconds=" &
       Duration'Image (completion.elapsed));
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Text_Layout.Skia.Tester.cached_attempts (first.text_layout_owner),
       0, "Independent cache history must remain with its exact Provider.");
    finalize (second);
    finalize (first);
  exception
    when others =>
      if first_held then
        Guiyom.Text_Layout.Skia.Tester.release_construction (first.text_layout_owner);
      end if;
      finalize (second);
      finalize (first);
      raise;
  end test_independent_provider_progress;

  procedure test_collection_rollover_and_shared_paint
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    layout : Guiyom.Text_Layout.Layout_Access := null;
    retained : Guiyom.Render_Resources.Paragraph_Reference;
    status : Clair.Status.Code;
    extents : Guiyom.Text_Layout.Extents;
    attempts_before, bytes_before : Natural;
    barrier : Ada.Synchronous_Barriers.Synchronous_Barrier (2);
    protected results is
      procedure failed;
      function failures return Natural;
    private
      count : Natural := 0;
    end results;
    protected body results is
      procedure failed is begin count := count + 1; end;
      function failures return Natural is (count);
    end results;
    function canvas_address is new Ada.Unchecked_Conversion
      (Standard.Skia.Canvas.Handle, System.Address);
  begin
    initialize (fixture);
    provider := text_provider (fixture);
    status := provider.acquire;
    assert_status (reporter, status, Clair.Status.OK, "Rollover provider acquire.");
    factory := Guiyom.Text_Layout_Factory.from_provider (provider);
    status := factory.create_layout (layout);
    assert_status (reporter, status, Clair.Status.OK, "Rollover layout create.");
    layout.set_text ("Retained paragraph across cache rotation");
    extents := layout.get_extents;
    layout.acquire_current_paragraph_reference (retained);
    for index in 1 .. 33 loop
      layout.set_text (String'(1 .. 32_768 => 'a') & Natural'Image (index));
      extents := layout.get_extents;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Layout.Skia.Tester.cached_attempts (fixture.text_layout_owner) < 33 and then
       Guiyom.Text_Layout.Skia.Tester.cached_bytes (fixture.text_layout_owner) <= 1_048_576,
       "Input charge must rotate historical collection caches before the byte budget.");
    attempts_before := Guiyom.Text_Layout.Skia.Tester.cached_attempts (fixture.text_layout_owner);
    bytes_before := Guiyom.Text_Layout.Skia.Tester.cached_bytes (fixture.text_layout_owner);
    layout.set_text (String'(1 .. 1_048_577 => 'a'));
    extents := layout.get_extents;
    Clair.Test.Assertions.assert_true
      (reporter, extents.height > 0, "Oversized input remains a valid private construction.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Layout.Skia.Tester.cached_attempts (fixture.text_layout_owner) = attempts_before and then
       Guiyom.Text_Layout.Skia.Tester.cached_bytes (fixture.text_layout_owner) = bytes_before,
       "Oversized input must not become retained Provider cache history.");
    status := factory.destroy_layout (layout);
    assert_status (reporter, status, Clair.Status.OK, "Oversized paragraph cleanup.");
    declare
      task type Paint_Worker;
      task body Paint_Worker is
        info : Standard.Skia.Image_Info.Handle := Standard.Skia.Image_Info.NULL_HANDLE;
        surface : Standard.Skia.Surface.Handle := Standard.Skia.Surface.NULL_HANDLE;
        guard : Guiyom.Render_Resources.Paragraph_Execution_Guard;
        held : Boolean := False;
        notified : Boolean;
        view : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
          Guiyom.Render_Resources.snapshot (retained);
      begin
        -- Both first paints target one retained old paragraph, separate canvases.
        Ada.Synchronous_Barriers.Wait_For_Release (barrier, notified);
        info := Standard.Skia.Image_Info.make_n32_premul (512, 64);
        surface := Standard.Skia.Surface.raster (info, 0, System.NULL_ADDRESS);
        for index in 1 .. 100 loop
          pragma Unreferenced (index);
          Guiyom.Render_Resources.begin_execution (retained, guard);
          held := True;
          Standard.Skia.Paragraph.paint
            (Standard.Skia.Paragraph.Handle (view.handle),
             canvas_address (Standard.Skia.Surface.get_canvas (surface)), 0.0, 0.0);
          Guiyom.Render_Resources.end_execution (guard);
          held := False;
        end loop;
        Standard.Skia.Surface.unref (surface);
        Standard.Skia.Image_Info.destroy (info);
      exception
        when others =>
          if held then Guiyom.Render_Resources.end_execution (guard); end if;
          Standard.Skia.Surface.unref (surface);
          Standard.Skia.Image_Info.destroy (info);
          results.failed;
      end Paint_Worker;
      first, second : Paint_Worker;
    begin
      null;
    end;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, results.failures, 0,
       "Shared first paint must serialize and retained pre-rotation paragraphs remain usable.");
    Guiyom.Render_Resources.clear (retained);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Text_Layout.Skia.Tester.get_reference_count (fixture.text_layout_owner),
       1, "Rollover, oversized construction and paint must return all paragraph ownership.");
    status := provider.release;
    assert_status (reporter, status, Clair.Status.OK, "Rollover provider release.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Text_Layout.Skia.Tester.cached_bytes (fixture.text_layout_owner),
       0, "Final provider release must discard its current cache.");
    finalize (fixture);
  exception
    when others =>
      if layout /= null then status := factory.destroy_layout (layout); end if;
      Guiyom.Render_Resources.clear (retained);
      finalize (fixture);
      raise;
  end test_collection_rollover_and_shared_paint;

  procedure test_parallel_native_layout_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    status : Clair.Status.Code;
    started : Ada.Real_Time.Time;
    serial_elapsed, parallel_elapsed : Duration;
    use type Ada.Real_Time.Time;
    rounds : constant Positive := 200;
    barrier : Ada.Synchronous_Barriers.Synchronous_Barrier (4);

    protected outcome is
      procedure fail (message : String);
      function failures return Natural;
      function first_failure return Ada.Strings.Unbounded.Unbounded_String;
    private
      count : Natural := 0;
      first : Ada.Strings.Unbounded.Unbounded_String;
    end outcome;

    protected body outcome is
      procedure fail (message : String) is
      begin
        count := count + 1;
        if count = 1 then
          first := Ada.Strings.Unbounded.To_Unbounded_String (message);
        end if;
      end fail;
      function failures return Natural is (count);
      function first_failure return Ada.Strings.Unbounded.Unbounded_String is (first);
    end outcome;

    procedure exercise (family : String; variant : Natural := 0) is
      layout : Guiyom.Text_Layout.Layout_Access := null;
      retained : Guiyom.Render_Resources.Paragraph_Reference;
      local_status : Clair.Status.Code;
      extents : Guiyom.Text_Layout.Extents;
    begin
      local_status := factory.create_layout (layout);
      if local_status /= Clair.Status.OK or else layout = null then
        raise Program_Error with "Parallel layout construction failed";
      end if;
      layout.set_font_description
        (Guiyom.Fonts.create_description
           (family => family, size => 16,
            weight => Guiyom.Fonts.Weight'Val (variant mod 9),
            style => Guiyom.Fonts.Style'Val ((variant / 9) mod 3),
            stretch => Guiyom.Fonts.Stretch'Val ((variant / 27) mod 9)));
      layout.set_text ("Parallel paragraph ownership");
      layout.set_wrap_mode (Guiyom.Text_Layout.None);
      extents := layout.get_extents;
      layout.acquire_current_paragraph_reference (retained);
      local_status := factory.destroy_layout (layout);
      if local_status /= Clair.Status.OK or else layout /= null then
        raise Program_Error with "Parallel layout destruction failed";
      end if;
      declare
        view : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
          Guiyom.Render_Resources.snapshot (retained);
      begin
        if extents.height <= 0 or else view.handle = System.NULL_ADDRESS or else
           Standard.Skia.Paragraph.get_height
             (Standard.Skia.Paragraph.Handle (view.handle)) <= 0.0
        then
          raise Program_Error with "Retained paragraph lost native lifetime";
        end if;
      end;
      Guiyom.Render_Resources.clear (retained);
    exception
      when failure : others =>
        begin Guiyom.Render_Resources.clear (retained);
        exception when others => null; end;
        if layout /= null then
          local_status := factory.destroy_layout (layout);
        end if;
        Ada.Exceptions.Reraise_Occurrence (failure);
    end exercise;
  begin
    initialize (fixture);
    provider := text_provider (fixture);
    status := provider.acquire;
    assert_status (reporter, status, Clair.Status.OK,
      "Parallel layout fixture must acquire its exact provider.");
    factory := Guiyom.Text_Layout_Factory.from_provider (provider);

    started := Ada.Real_Time.Clock;
    declare
      task type Worker (id : Positive);
      task body Worker is
        notified : Boolean;
      begin
        for iteration in 1 .. rounds loop
          Ada.Synchronous_Barriers.Wait_For_Release (barrier, notified);
          begin
            -- Synchronized cold valid-family/style keys force face-cache
            -- growth; run before the serial warm-construction measurement.
            exercise ("sans-serif", 4 * (iteration - 1) + id - 1);
          exception
            when failure : others =>
              outcome.fail (Ada.Exceptions.Exception_Information (failure));
          end;
        end loop;
      end Worker;
      first : Worker (1);
      second : Worker (2);
      third : Worker (3);
      fourth : Worker (4);
    begin
      null;
    end;
    parallel_elapsed := Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - started);

    started := Ada.Real_Time.Clock;
    for iteration in 1 .. 4_096 loop
      pragma Unreferenced (iteration);
      exercise ("sans-serif");
    end loop;
    serial_elapsed := Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - started);

    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Text_Layout.Skia.Tester.cached_attempts (fixture.text_layout_owner),
       800, "Four construction-count rotations must retain only the current epoch charge.");

    Ada.Text_IO.Put_Line
      ("Skia native layouts: serial=4096 seconds=" & Duration'Image (serial_elapsed) &
       " parallel=800 workers=4 seconds=" & Duration'Image (parallel_elapsed) &
       " failures=" & Natural'Image (outcome.failures));
    Clair.Test.Assertions.assert_true
      (reporter, outcome.failures = 0,
       "Independent native layouts must serialize mutable collection access: " &
       Ada.Strings.Unbounded.To_String (outcome.first_failure));
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Text_Layout.Skia.Tester.get_reference_count (fixture.text_layout_owner),
       1, "All parallel paragraph and layout ownership must return to its baseline.");
    status := provider.release;
    assert_status (reporter, status, Clair.Status.OK,
      "Parallel layout fixture must release its provider.");
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_parallel_native_layout_ownership;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia numeric evidence is opt-in and completion-qualified",
       test_numeric_evidence_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia acquired Text Provider pins its exact font-manager generation",
       test_provider_pins_font_manager_generation'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Skia shared Provider short-layout latency under large text",
       test_shared_provider_short_layout_latency'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Skia independent Provider construction progress",
       test_independent_provider_progress'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Skia cache rollover and shared native paragraph paint",
       test_collection_rollover_and_shared_paint'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Skia independent parallel layouts retain bounded native ownership",
       test_parallel_native_layout_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia text-layout Provider publishes compatibility metadata",
       test_identity_and_capabilities'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia text-layout Provider owns an owner-local reference count",
       test_reference_counted_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Distinct Skia text-layout Provider owners are isolated",
       test_distinct_owners_are_isolated'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia text-layout Provider supports repeated lifecycle generations",
       test_repeated_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia Text Layout lowers every neutral font style exactly",
       test_font_style_lowering_is_exact'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia empty-text strut matches the non-empty text style",
       test_empty_text_strut_matches_text_style'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia font rebuild failures preserve resources and retry",
       test_failed_rebuild_preserves_resources'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia native failure statuses become Ada exceptions",
       test_native_failure_status'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia explicit text inputs retain independent native lifetimes",
       test_explicit_native_inputs'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia paragraph cleanup failure closes rebuild admission",
       test_cleanup_failure_closes_rebuild'access);
  end run;

end Tests.Text_Layout_Skia_Provider;
