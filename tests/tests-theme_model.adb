-- ============================================================================
-- tests-theme_model.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Numerics.Long_Elementary_Functions;
with Ada.Strings.Unbounded;
with Clair.Test.Assertions;
with Guiyom.Fonts;
with Guiyom.Theme;
with Guiyom.Theme.Guiyom;

package body Tests.Theme_Model is

  use type Guiyom.Color_RGBA;
  use type Guiyom.Coord;
  use type Guiyom.Theme.Definition;
  use type Guiyom.Theme.Metrics;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Theme.Visual_State;

  function linear_channel (value : Natural) return Long_Float is
    normalized : constant Long_Float := Long_Float(value) / 255.0;
  begin
    if normalized <= 0.04045 then
      return normalized / 12.92;
    end if;
    return Ada.Numerics.Long_Elementary_Functions.Exp
      (2.4 *
       Ada.Numerics.Long_Elementary_Functions.Log
         ((normalized + 0.055) / 1.055));
  end linear_channel;

  function luminance (color : Guiyom.Color_RGBA) return Long_Float is
  begin
    return
      0.2126 * linear_channel (Natural(color.red)) +
      0.7152 * linear_channel (Natural(color.green)) +
      0.0722 * linear_channel (Natural(color.blue));
  end luminance;

  function contrast_ratio
    (first  : Guiyom.Color_RGBA;
     second : Guiyom.Color_RGBA) return Long_Float
  is
    first_luminance  : constant Long_Float := luminance (first);
    second_luminance : constant Long_Float := luminance (second);
    high : constant Long_Float :=
      Long_Float'max (first_luminance, second_luminance);
    low : constant Long_Float :=
      Long_Float'min (first_luminance, second_luminance);
  begin
    return (high + 0.05) / (low + 0.05);
  end contrast_ratio;

  function make_definition return Guiyom.Theme.Definition is
  begin
    return Guiyom.Theme.Guiyom.light;
  end make_definition;

  procedure test_visual_state_contract
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Theme.Visual_State'pos (Guiyom.Theme.Normal) = 0 and then
       Guiyom.Theme.Visual_State'pos (Guiyom.Theme.Hovered) = 1 and then
       Guiyom.Theme.Visual_State'pos (Guiyom.Theme.Pressed) = 2 and then
       Guiyom.Theme.Visual_State'pos (Guiyom.Theme.Disabled) = 3 and then
       Guiyom.Theme.Visual_State'first = Guiyom.Theme.Normal and then
       Guiyom.Theme.Visual_State'last = Guiyom.Theme.Disabled,
       "Visual State must contain exactly the four documented states.");

  end test_visual_state_contract;

  procedure test_definition_value_semantics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    original          : constant Guiyom.Theme.Definition := make_definition;
    equal_copy        : constant Guiyom.Theme.Definition := original;
    palette_change    : Guiyom.Theme.Definition := original;
    typography_change : Guiyom.Theme.Definition := original;
    metrics_change    : Guiyom.Theme.Definition := original;
  begin
    palette_change.palette.view_background := Guiyom.COLOR_BLACK;
    typography_change.typography.default_font.Size := 15;
    metrics_change.metrics.control_border_width    :=
      original.metrics.control_border_width + 1;

    Clair.Test.Assertions.assert_true
      (reporter,
       equal_copy = original,
       "A copied Definition must compare equal by logical value.");

    Clair.Test.Assertions.assert_true
      (reporter,
       palette_change /= original and then
       typography_change /= original and then
       metrics_change /= original,
       "Each Definition component must participate in equality.");
    metrics_change := original;
    metrics_change.metrics.image_button_padding :=
      original.metrics.image_button_padding + 1;
    Clair.Test.Assertions.assert_true
      (reporter, metrics_change /= original,
       "Image_Button padding participates independently in Theme equality.");
    metrics_change := original;
    metrics_change.metrics.image_button_minimum_diameter :=
      original.metrics.image_button_minimum_diameter + 1;
    Clair.Test.Assertions.assert_true
      (reporter, metrics_change /= original,
       "Image_Button minimum diameter participates independently in equality.");
    metrics_change := original;
    metrics_change.metrics.expander_header_minimum_height :=
      original.metrics.expander_header_minimum_height + 1;
    Clair.Test.Assertions.assert_true
      (reporter, metrics_change /= original,
       "Expander header minimum participates independently in equality.");
    metrics_change := original;
    metrics_change.metrics.expander_header_padding_vertical :=
      original.metrics.expander_header_padding_vertical + 1;
    Clair.Test.Assertions.assert_true
      (reporter, metrics_change /= original,
       "Expander header padding participates independently in equality.");
    metrics_change := original;
    metrics_change.metrics.check_radio_padding_vertical :=
      original.metrics.check_radio_padding_vertical + 1;
    Clair.Test.Assertions.assert_true
      (reporter, metrics_change /= original,
       "Check/Radio padding participates independently in Theme equality.");
  end test_definition_value_semantics;

  procedure test_definition_validation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    valid_definition : constant Guiyom.Theme.Definition := make_definition;
    empty_family      : Guiyom.Theme.Definition := valid_definition;
    zero_size         : Guiyom.Theme.Definition := valid_definition;
    family_rejected   : Boolean := False;
    size_rejected     : Boolean := False;
  begin
    empty_family.typography.default_font.Family :=
      Ada.Strings.Unbounded.Null_Unbounded_String;
    zero_size.typography.default_font.Size := 0;

    Guiyom.Theme.validate (valid_definition);

    begin
      Guiyom.Theme.validate (empty_family);
    exception
      when Constraint_Error =>
        family_rejected := True;
    end;

    begin
      Guiyom.Theme.validate (zero_size);
    exception
      when Constraint_Error =>
        size_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       family_rejected and then size_rejected,
       "Invalid backend-neutral font descriptions must be rejected.");
  end test_definition_validation;

  procedure test_revision_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision  : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    exhausted : Boolean := False;
  begin
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       0,
       "Revision must start at zero.");

    revision := Guiyom.Theme.next_revision (revision);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       1,
       "Revision must advance monotonically.");

    begin
      declare
        ignored : constant Guiyom.Theme.Revision :=
          Guiyom.Theme.next_revision (Guiyom.Theme.Revision'last);
        pragma unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        exhausted := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       exhausted,
       "Revision exhaustion must fail instead of wrapping.");
  end test_revision_contract;

  procedure test_named_selection_palette
    (reporter : in out Clair.Test.Reporter.Context)
  is
    light_definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.Guiyom.light;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       light_definition.palette.selection_bg =
         light_definition.palette.primary_bg(Guiyom.Theme.Normal),
       "Selection must use a named Palette value, not a Visual State.");
  end test_named_selection_palette;

  procedure test_guiyom_retro_palette_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    light_definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.Guiyom.light;
    dark_definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.Guiyom.dark;
    light : constant Guiyom.Theme.Palette := light_definition.palette;
    dark  : constant Guiyom.Theme.Palette := dark_definition.palette;
    light_normal   : constant Guiyom.Color_RGBA := (242, 242, 242, 255);
    light_pressed  : constant Guiyom.Color_RGBA := (222, 222, 222, 255);
    green          : constant Guiyom.Color_RGBA := (229, 241, 205, 255);
    green_hovered  : constant Guiyom.Color_RGBA := (241, 248, 229, 255);
    green_pressed  : constant Guiyom.Color_RGBA := (199, 218, 170, 255);
    white          : constant Guiyom.Color_RGBA := (254, 254, 254, 255);
    gray           : constant Guiyom.Color_RGBA := (234, 234, 234, 255);
    black          : constant Guiyom.Color_RGBA := (0, 0, 0, 255);
    css_gray       : constant Guiyom.Color_RGBA := (128, 128, 128, 255);
    dark_hovered   : constant Guiyom.Color_RGBA := (58, 58, 58, 255);
    dark_pressed   : constant Guiyom.Color_RGBA := (70, 70, 70, 255);
    focus          : constant Guiyom.Color_RGBA := (106, 128, 102, 255);
    light_link_normal   : constant Guiyom.Color_RGBA := (0, 0, 238, 255);
    light_link_hovered  : constant Guiyom.Color_RGBA := (0, 112, 128, 255);
    light_link_pressed  : constant Guiyom.Color_RGBA := (192, 0, 0, 255);
    light_link_disabled : constant Guiyom.Color_RGBA := (94, 111, 128, 255);
    dark_link_normal    : constant Guiyom.Color_RGBA := (119, 178, 255, 255);
    dark_link_hovered   : constant Guiyom.Color_RGBA := (0, 255, 255, 255);
    dark_link_pressed   : constant Guiyom.Color_RGBA := (255, 102, 102, 255);
    dark_link_disabled  : constant Guiyom.Color_RGBA := (128, 145, 164, 255);
    light_track_normal    : constant Guiyom.Color_RGBA := (236, 236, 236, 255);
    light_track_disabled  : constant Guiyom.Color_RGBA := (230, 230, 230, 255);
    dark_track_normal     : constant Guiyom.Color_RGBA := (50, 50, 50, 255);
    dark_track_disabled   : constant Guiyom.Color_RGBA := (56, 56, 56, 255);
    light_scroll_normal   : constant Guiyom.Color_RGBA := (128, 128, 128, 255);
    light_scroll_hovered  : constant Guiyom.Color_RGBA := (112, 112, 112, 255);
    light_scroll_pressed  : constant Guiyom.Color_RGBA := (96, 96, 96, 255);
    light_scroll_disabled : constant Guiyom.Color_RGBA := (128, 128, 128, 255);
    dark_scroll_normal    : constant Guiyom.Color_RGBA := (128, 128, 128, 255);
    dark_scroll_hovered   : constant Guiyom.Color_RGBA := (144, 144, 144, 255);
    dark_scroll_pressed   : constant Guiyom.Color_RGBA := (160, 160, 160, 255);
    dark_scroll_disabled  : constant Guiyom.Color_RGBA := (135, 135, 135, 255);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       light.background = (243, 243, 243, 255) and then
         light.view_background = Guiyom.COLOR_WHITE and then
         light.view_background /= light.background and then
         light.text = black and then
         light.border = css_gray and then
         light.control_bg(Guiyom.Theme.Normal) = light_normal and then
         light.control_bg(Guiyom.Theme.Hovered) = white and then
         light.control_bg(Guiyom.Theme.Pressed) = light_pressed and then
         light.control_bg(Guiyom.Theme.Disabled) = gray and then
         light.primary_bg(Guiyom.Theme.Normal) = green and then
         light.primary_bg(Guiyom.Theme.Hovered) = green_hovered and then
         light.primary_bg(Guiyom.Theme.Pressed) = green_pressed and then
         light.primary_bg(Guiyom.Theme.Disabled) = gray and then
         light.link_fg(Guiyom.Theme.Normal) = light_link_normal and then
         light.link_fg(Guiyom.Theme.Hovered) = light_link_hovered and then
         light.link_fg(Guiyom.Theme.Pressed) = light_link_pressed and then
         light.link_fg(Guiyom.Theme.Disabled) = light_link_disabled and then
         light.scroll_bar_track(Guiyom.Theme.Normal) =
           light_track_normal and then
         light.scroll_bar_track(Guiyom.Theme.Hovered) =
           light_track_normal and then
         light.scroll_bar_track(Guiyom.Theme.Pressed) =
           light_track_normal and then
         light.scroll_bar_track(Guiyom.Theme.Disabled) =
           light_track_disabled and then
         light.scroll_bar_thumb(Guiyom.Theme.Normal) = light_scroll_normal and then
         light.scroll_bar_thumb(Guiyom.Theme.Hovered) = light_scroll_hovered and then
         light.scroll_bar_thumb(Guiyom.Theme.Pressed) = light_scroll_pressed and then
         light.scroll_bar_thumb(Guiyom.Theme.Disabled) = light_scroll_disabled and then
         light.focus_ring = focus and then
         light.selection_bg = green and then
         light.selection_fg = black,
       "Guiyom Light must map the retro reference swatches to semantic roles.");

    Clair.Test.Assertions.assert_true
      (reporter,
       dark.background = (36, 36, 36, 255) and then
         dark.view_background = (27, 27, 27, 255) and then
         dark.view_background /= dark.background and then
         dark.text = white and then
         dark.border = css_gray and then
         dark.control_bg(Guiyom.Theme.Hovered) = dark_hovered and then
         dark.control_bg(Guiyom.Theme.Pressed) = dark_pressed and then
         dark.primary_bg(Guiyom.Theme.Normal) = green and then
         dark.link_fg(Guiyom.Theme.Normal) = dark_link_normal and then
         dark.link_fg(Guiyom.Theme.Hovered) = dark_link_hovered and then
         dark.link_fg(Guiyom.Theme.Pressed) = dark_link_pressed and then
         dark.link_fg(Guiyom.Theme.Disabled) = dark_link_disabled and then
         dark.scroll_bar_track(Guiyom.Theme.Normal) = dark_track_normal and then
         dark.scroll_bar_track(Guiyom.Theme.Hovered) =
           dark_track_normal and then
         dark.scroll_bar_track(Guiyom.Theme.Pressed) =
           dark_track_normal and then
         dark.scroll_bar_track(Guiyom.Theme.Disabled) =
           dark_track_disabled and then
         dark.scroll_bar_thumb(Guiyom.Theme.Normal) = dark_scroll_normal and then
         dark.scroll_bar_thumb(Guiyom.Theme.Hovered) = dark_scroll_hovered and then
         dark.scroll_bar_thumb(Guiyom.Theme.Pressed) = dark_scroll_pressed and then
         dark.scroll_bar_thumb(Guiyom.Theme.Disabled) = dark_scroll_disabled and then
         dark.focus_ring = focus and then
         dark.selection_bg = green and then
         dark.selection_fg = black,
       "Guiyom Dark must preserve retro accents on dark neutrals.");
  end test_guiyom_retro_palette_contract;

  procedure test_menu_focus_contrast
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    for dark_mode in Boolean loop
      declare
        palette : constant Guiyom.Theme.Palette :=
          (if dark_mode then Guiyom.Theme.Guiyom.dark.palette
           else Guiyom.Theme.Guiyom.light.palette);
        -- Menu_Bar paints Surface; Menu_View paints Background. List_View
        -- shares item colors but paints View_Background under normal rows.
        canvases : constant array (1 .. 3) of Guiyom.Color_RGBA :=
          [palette.surface, palette.background, palette.view_background];
      begin
        for state in Guiyom.Theme.Normal .. Guiyom.Theme.Pressed loop
          declare
            colors : constant Guiyom.Theme.Item_Colors :=
              Guiyom.Theme.resolve_item_colors (palette, state);
          begin
            Clair.Test.Assertions.assert_true
              (reporter,
               (if state = Guiyom.Theme.Normal
                then colors.background = Guiyom.COLOR_TRANSPARENT
                else Natural(colors.background.alpha) = 255),
               "Canonical item feedback must be transparent at rest and " &
               "opaque for Hovered/Pressed (including open menu headers).");
            for canvas of canvases loop
              declare
                adjacent : constant Guiyom.Color_RGBA :=
                  (if state = Guiyom.Theme.Normal
                   then canvas else colors.background);
              begin
                Clair.Test.Assertions.assert_true
                  (reporter,
                   contrast_ratio (palette.focus_ring, adjacent) >= 3.0,
                   "Menu focus must retain 3:1 against its actual " &
                   "Normal/Hovered/Pressed or Open surface: dark=" &
                   Boolean'Image(dark_mode) & " " &
                   Guiyom.Theme.Visual_State'Image(state));
                Clair.Test.Assertions.assert_true
                  (reporter,
                   contrast_ratio (colors.foreground, adjacent) >= 4.5,
                   "Shared menu/list item text must retain 4.5:1 contrast.");
              end;
            end loop;
          end;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter,
           palette.item_bg(Guiyom.Theme.Hovered) /=
             palette.item_bg(Guiyom.Theme.Pressed) and then
           palette.item_bg(Guiyom.Theme.Hovered) /= palette.background and then
           palette.item_bg(Guiyom.Theme.Pressed) /= palette.background,
           "Item hover and pressed feedback must remain distinct from " &
           "each other and the resting menu canvas.");
        if dark_mode then
          Clair.Test.Assertions.assert_true
            (reporter,
             luminance (palette.item_bg(Guiyom.Theme.Pressed)) >
               luminance (palette.item_bg(Guiyom.Theme.Hovered)) and then
             luminance (palette.item_bg(Guiyom.Theme.Hovered)) >
               luminance (palette.background) and then
             luminance (palette.item_bg(Guiyom.Theme.Hovered)) >
               luminance (palette.surface),
             "Dark item feedback must still brighten from rest to hover " &
             "to pressed/open without changing selection.");
        end if;
      end;
    end loop;
  end test_menu_focus_contrast;

  procedure test_scroll_bar_thumb_contrast
    (reporter : in out Clair.Test.Reporter.Context)
  is
    light : constant Guiyom.Theme.Palette := Guiyom.Theme.Guiyom.light.palette;
    dark  : constant Guiyom.Theme.Palette := Guiyom.Theme.Guiyom.dark.palette;

  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       contrast_ratio
         (light.scroll_bar_thumb(Guiyom.Theme.Normal),
          light.scroll_bar_track(Guiyom.Theme.Normal)) >= 3.0 and then
       contrast_ratio
         (light.scroll_bar_thumb(Guiyom.Theme.Hovered),
          light.scroll_bar_track(Guiyom.Theme.Normal)) >= 3.0 and then
       contrast_ratio
         (light.scroll_bar_thumb(Guiyom.Theme.Pressed),
          light.scroll_bar_track(Guiyom.Theme.Normal)) >= 3.0 and then
       contrast_ratio
         (dark.scroll_bar_thumb(Guiyom.Theme.Normal),
          dark.scroll_bar_track(Guiyom.Theme.Normal)) >= 3.0 and then
       contrast_ratio
         (dark.scroll_bar_thumb(Guiyom.Theme.Hovered),
          dark.scroll_bar_track(Guiyom.Theme.Normal)) >= 3.0 and then
       contrast_ratio
         (dark.scroll_bar_thumb(Guiyom.Theme.Pressed),
          dark.scroll_bar_track(Guiyom.Theme.Normal)) >= 3.0,
       "Interactive Scroll_Bar thumb states must retain at least 3:1 contrast " &
       "against the enabled track in both canonical palettes.");

    Clair.Test.Assertions.assert_true
      (reporter,
       light.scroll_bar_track(Guiyom.Theme.Normal) /=
         light.control_bg(Guiyom.Theme.Normal) and then
       Natural(light.control_bg(Guiyom.Theme.Normal).red) -
         Natural(light.scroll_bar_track(Guiyom.Theme.Normal).red) = 6 and then
       dark.scroll_bar_track(Guiyom.Theme.Normal) /=
         dark.control_bg(Guiyom.Theme.Normal) and then
       Natural(dark.scroll_bar_track(Guiyom.Theme.Normal).red) -
         Natural(dark.control_bg(Guiyom.Theme.Normal).red) = 6,
       "Enabled Scroll_Bar track tone must stay close to, but distinct from, " &
       "the Normal endpoint-button tone so the short button extension " &
       "remains visible.");
  end test_scroll_bar_thumb_contrast;

  procedure test_hyperlink_preset_contrast
    (reporter : in out Clair.Test.Reporter.Context)
  is
    light : constant Guiyom.Theme.Palette := Guiyom.Theme.Guiyom.light.palette;
    dark  : constant Guiyom.Theme.Palette := Guiyom.Theme.Guiyom.dark.palette;
  begin
    for state in Guiyom.Theme.Visual_State loop
      Clair.Test.Assertions.assert_true
        (reporter,
         contrast_ratio (light.link_fg(state), light.background) >= 4.5 and then
         contrast_ratio (light.link_fg(state), light.view_background) >= 4.5 and then
         contrast_ratio (light.link_fg(state), light.surface) >= 4.5 and then
         contrast_ratio (dark.link_fg(state), dark.background) >= 4.5 and then
         contrast_ratio (dark.link_fg(state), dark.view_background) >= 4.5 and then
         contrast_ratio (dark.link_fg(state), dark.surface) >= 4.5,
         "Canonical Hyperlink color must meet 4.5:1 contrast on all " &
         "Window/View/surface canvases in both themes for " &
         Guiyom.Theme.Visual_State'Image(state));
    end loop;
  end test_hyperlink_preset_contrast;

  procedure test_guiyom_retro_shape_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    light_definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.Guiyom.light;
    dark_definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.Guiyom.dark;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       light_definition.metrics.image_button_padding = 8 and then
         light_definition.metrics.image_button_minimum_diameter = 32 and then
         light_definition.metrics.expander_header_minimum_height = 24 and then
         light_definition.metrics.expander_header_padding_vertical = 2 and then
         light_definition.metrics.control_padding_horizontal = 12 and then
         light_definition.metrics.control_padding_vertical = 6 and then
         light_definition.metrics.control_corner_radius = 8 and then
         light_definition.metrics.control_border_width = 1 and then
         light_definition.metrics.control_relief_extent = 2 and then
         light_definition.metrics.focus_ring_width = 2 and then
         light_definition.metrics.focus_ring_offset = 2 and then
         light_definition.metrics = dark_definition.metrics and then
         Ada.Strings.Unbounded.To_String
           (light_definition.typography.default_font.Family) = "sans-serif",
       "Guiyom retro shape must keep 8px rounding, one-pixel borders, a " &
       "2px external focus ring separated at offset 2, bounded Button depth, " &
       "and clean sans-serif Typography.");
  end test_guiyom_retro_shape_contract;

  procedure test_guiyom_canonical_definitions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    light_definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.Guiyom.light;
    dark_definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.Guiyom.dark;
    dark_with_light_palette : Guiyom.Theme.Definition := dark_definition;
    mutated_light : Guiyom.Theme.Definition := light_definition;
  begin
    dark_with_light_palette.palette                  :=
      light_definition.palette;
    mutated_light.palette.view_background := Guiyom.COLOR_BLACK;
    mutated_light.metrics.control_padding_horizontal := 13;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Theme.is_valid (light_definition) and then
         Guiyom.Theme.is_valid (dark_definition),
       "Canonical Guiyom Definitions must be valid complete Theme values.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Theme.default_definition = light_definition and then
         dark_with_light_palette = light_definition,
       "default_definition must select the canonical Guiyom Light value " &
       "while Dark preserves the shared Typography and Metrics.");

    Clair.Test.Assertions.assert_true
      (reporter,
       light_definition /= dark_definition and then
         light_definition.palette.background /=
           dark_definition.palette.background and then
         light_definition.palette.text /= dark_definition.palette.text,
       "Canonical Light and Dark Definitions must be semantically distinct.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Theme.Guiyom.light = light_definition and then
         Guiyom.Theme.Guiyom.dark = dark_definition and then
         mutated_light /= Guiyom.Theme.Guiyom.light,
       "Canonical Definition functions must be stable value sources.");
  end test_guiyom_canonical_definitions;

  procedure test_semantic_sizes_and_range
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Fonts.Size_Request;
    type Sizes is array (Guiyom.Fonts.Semantic_Size) of Guiyom.Coord;
    EXPECTED_14 : constant Sizes := [8, 11, 12, 14, 18, 21, 28];
    EXPECTED_20 : constant Sizes := [12, 15, 18, 20, 25, 30, 40];
    BASELINES : constant array (1 .. 4) of Guiyom.Coord :=
      [1, 14, 20, Guiyom.Coord'last / 2];
    value : Guiyom.Theme.Typography :=
      make_definition.typography;
    request : Guiyom.Fonts.Size_Request;
    previous : Guiyom.Coord;
    result : Guiyom.Coord;
    rejected : Boolean := False;
  begin
    for baseline of BASELINES loop
      value.default_font.size := baseline;
      previous := 0;
      for name in Guiyom.Fonts.Semantic_Size loop
        request := (mode => Guiyom.Fonts.Named, name => name);
        result := Guiyom.Theme.resolve_font_size (value, request);
        Clair.Test.Assertions.assert_true
          (reporter, result > 0 and then result >= previous,
           "Every semantic size must be positive and nondecreasing.");
        if baseline = 14 then
          Clair.Test.Assertions.assert_true
            (reporter, result = EXPECTED_14(name),
             "Baseline 14 must use the fixed nearest/ties-up policy.");
        elsif baseline = 20 then
          Clair.Test.Assertions.assert_true
            (reporter, result = EXPECTED_20(name),
             "Baseline 20 must use the same rational policy.");
        end if;
        previous := result;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Theme.resolve_font_size
           (value, (mode => Guiyom.Fonts.Named,
                    name => Guiyom.Fonts.Medium)) = baseline and then
         Guiyom.Theme.resolve_font_size
           (value, (mode => Guiyom.Fonts.Theme_Default)) = baseline,
         "Medium and Theme default must preserve the sole baseline.");
    end loop;

    request := (mode => Guiyom.Fonts.Numeric, size => Guiyom.Coord'last);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Theme.resolve_font_size (value, request) =
         Guiyom.Coord'last,
       "An explicit numeric request keeps the full positive logical range.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Fonts.Size_Request'(mode => Guiyom.Fonts.Theme_Default) /=
         Guiyom.Fonts.Size_Request'(mode => Guiyom.Fonts.Named,
                                   name => Guiyom.Fonts.Medium),
       "Default and explicit Medium are distinct retained requests.");

    value.default_font.size := Guiyom.Coord'last / 2 + 1;
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Theme.is_valid (value),
       "A Theme baseline must admit all seven representable sizes.");
    begin
      result := Guiyom.Theme.resolve_font_size
        (value, (mode => Guiyom.Fonts.Theme_Default));
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected,
       "Invalid Typography must fail even for the default request.");
  end test_semantic_sizes_and_range;

  procedure test_drag_surface_metrics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    light : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    dark : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.dark;
    defaults : constant Guiyom.Theme.Metrics := (others => <>);
    value : Guiyom.Theme.Definition;
    type Metric_Field is
      (Minimum_Width, Minimum_Height, Preferred_Width, Preferred_Height,
       Padding_Horizontal, Padding_Vertical, Corner_Radius, Border_Width,
       Drag_Over_Border_Width);
    procedure set_metric
      (metrics : in out Guiyom.Theme.Metrics;
       field : Metric_Field; amount : Guiyom.Extent) is
    begin
      case field is
        when Minimum_Width => metrics.drag_surface_minimum_width := amount;
        when Minimum_Height => metrics.drag_surface_minimum_height := amount;
        when Preferred_Width => metrics.drag_surface_preferred_width := amount;
        when Preferred_Height => metrics.drag_surface_preferred_height := amount;
        when Padding_Horizontal => metrics.drag_surface_padding_horizontal := amount;
        when Padding_Vertical => metrics.drag_surface_padding_vertical := amount;
        when Corner_Radius => metrics.drag_surface_corner_radius := amount;
        when Border_Width => metrics.drag_surface_border_width := amount;
        when Drag_Over_Border_Width => metrics.drag_surface_drag_over_border_width := amount;
      end case;
    end set_metric;
    function get_metric
      (metrics : Guiyom.Theme.Metrics; field : Metric_Field) return Guiyom.Extent is
    begin
      case field is
        when Minimum_Width => return metrics.drag_surface_minimum_width;
        when Minimum_Height => return metrics.drag_surface_minimum_height;
        when Preferred_Width => return metrics.drag_surface_preferred_width;
        when Preferred_Height => return metrics.drag_surface_preferred_height;
        when Padding_Horizontal => return metrics.drag_surface_padding_horizontal;
        when Padding_Vertical => return metrics.drag_surface_padding_vertical;
        when Corner_Radius => return metrics.drag_surface_corner_radius;
        when Border_Width => return metrics.drag_surface_border_width;
        when Drag_Over_Border_Width => return metrics.drag_surface_drag_over_border_width;
      end case;
    end get_metric;
    expected : constant array (Metric_Field) of Guiyom.Extent :=
      [80, 32, 160, 48, 12, 8, 6, 1, 3];
    procedure require_invalid is
      rejected : Boolean := False;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, not Guiyom.Theme.is_valid(value),
         "Drag_Surface preferred floors cannot be below minimum floors.");
      begin
        Guiyom.Theme.validate(value);
      exception
        when Constraint_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected, "Theme validation rejects incoherent Drag_Surface floors.");
    end require_invalid;
  begin
    for field in Metric_Field loop
      Clair.Test.Assertions.assert_true
        (reporter, get_metric(defaults, field) = 0 and then
         get_metric(light.metrics, field) = expected(field) and then
         get_metric(dark.metrics, field) = expected(field),
         "Each Drag_Surface metric has a zero record default and exact canonical value: " &
         Metric_Field'Image(field));
      value := light;
      set_metric(value.metrics, field, expected(field) + 1);
      Clair.Test.Assertions.assert_true
        (reporter, value.metrics /= light.metrics and then value /= light and then
         Guiyom.Theme.is_valid(value),
         "Every coherent Drag_Surface metric change participates in value equality: " &
         Metric_Field'Image(field));
      Guiyom.Theme.validate(value);
    end loop;
    value := light;
    for field in Metric_Field loop
      set_metric(value.metrics, field, 0);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Theme.is_valid(value),
       "All-zero Drag_Surface contributions remain coherent and valid.");
    Guiyom.Theme.validate(value);
    value.metrics.drag_surface_minimum_width := 1;
    require_invalid;
    value.metrics.drag_surface_minimum_width := 0;
    value.metrics.drag_surface_minimum_height := 1;
    require_invalid;
    value := light;
    value.metrics.drag_surface_preferred_width := value.metrics.drag_surface_minimum_width - 1;
    require_invalid;
    value := light;
    value.metrics.drag_surface_preferred_height := value.metrics.drag_surface_minimum_height - 1;
    require_invalid;
    value := light;
    for field in Metric_Field loop
      set_metric(value.metrics, field, Guiyom.Extent'Last);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Theme.is_valid(value),
       "Coherent maximum Drag_Surface extents add no arbitrary Theme cap.");
    Guiyom.Theme.validate(value);
    value.metrics.drag_surface_preferred_width := Guiyom.Extent'Last - 1;
    require_invalid;
    value.metrics.drag_surface_preferred_width := Guiyom.Extent'Last;
    value.metrics.drag_surface_preferred_height := Guiyom.Extent'Last - 1;
    require_invalid;
  end test_drag_surface_metrics;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Theme Drag_Surface metric contract", test_drag_surface_metrics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme semantic sizes and range",
       test_semantic_sizes_and_range'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Visual State contract",
       test_visual_state_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Definition value semantics",
       test_definition_value_semantics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Definition validation",
       test_definition_validation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Revision contract",
       test_revision_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme named selection Palette",
       test_named_selection_palette'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Guiyom retro Palette contract",
       test_guiyom_retro_palette_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme menu focus contrast",
       test_menu_focus_contrast'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Scroll_Bar thumb contrast",
       test_scroll_bar_thumb_contrast'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Hyperlink palette contrast",
       test_hyperlink_preset_contrast'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Guiyom retro shape contract",
       test_guiyom_retro_shape_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme canonical Guiyom Definitions",
       test_guiyom_canonical_definitions'access);
  end run;

end Tests.Theme_Model;
