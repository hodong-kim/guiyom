-- ============================================================================
-- guiyom-text_layout-skia-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Resources;
with Skia.FontMgr;

package Guiyom.Text_Layout.Skia.Tester is

  function convert_layout_extent
    (value : Float; numeric_required : Boolean) return Guiyom.Coord;

  function get_reference_count (owner : Provider_Owner) return Natural;
  function get_initialization_count (owner : Provider_Owner) return Natural;
  function get_finalization_count (owner : Provider_Owner) return Natural;
  -- Caller joins all construction users before observing these owner fields.
  procedure hold_construction (owner : in out Provider_Owner);
  procedure release_construction (owner : in out Provider_Owner);
  function captured_manager (owner : Provider_Owner) return Standard.Skia.FontMgr.Handle;
  function cached_attempts (owner : Provider_Owner) return Natural;
  function cached_bytes (owner : Provider_Owner) return Natural;
  function has_fault (owner : Provider_Owner) return Boolean;

  procedure reset_diagnostics (owner : in out Provider_Owner);

  -- Stages own text style, strut, builder, native paragraph, and token.
  procedure fail_next_construction
    (layout : in out Guiyom.Text_Layout.Object'class;
     stage  : Positive);

  procedure swap_current_resource
    (layout    : in out Guiyom.Text_Layout.Object'class;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference);

  function current_resource (layout : Guiyom.Text_Layout.Object'class)
  return Guiyom.Render_Resources.Paragraph_Resource_View;

  function committed_extents (layout : Guiyom.Text_Layout.Object'class)
  return Guiyom.Text_Layout.Extents;

  function has_cleanup_failure (layout : Guiyom.Text_Layout.Object'class)
  return Boolean;

  procedure lower_font_style_for_test
    (description : Guiyom.Fonts.Description;
     weight      : out Integer;
     width       : out Integer;
     slant       : out Integer);

end Guiyom.Text_Layout.Skia.Tester;
