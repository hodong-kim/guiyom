-- ============================================================================
-- guiyom-text_layout-skia-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Text_Layout.Skia.Tester is

  function convert_layout_extent
    (value : Float; numeric_required : Boolean) return Guiyom.Coord is
    (to_layout_extent (value, numeric_required));

  function get_reference_count (owner : Provider_Owner) return Natural is
  begin
    return diagnostic_reference_count (owner);
  end get_reference_count;

  function get_initialization_count (owner : Provider_Owner) return Natural is
  begin
    return diagnostic_initialization_count (owner);
  end get_initialization_count;

  function get_finalization_count (owner : Provider_Owner) return Natural is
  begin
    return diagnostic_finalization_count (owner);
  end get_finalization_count;

  procedure hold_construction (owner : in out Provider_Owner) is
  begin owner.provider.construction_mutex.lock; end hold_construction;

  procedure release_construction (owner : in out Provider_Owner) is
  begin owner.provider.construction_mutex.unlock; end release_construction;

  function captured_manager (owner : Provider_Owner) return Standard.Skia.FontMgr.Handle is
    (owner.provider.font_manager);

  function cached_attempts (owner : Provider_Owner) return Natural is
    (owner.provider.cached_constructions);

  function cached_bytes (owner : Provider_Owner) return Natural is
    (owner.provider.cached_input_bytes);

  function has_fault (owner : Provider_Owner) return Boolean is
  begin
    return diagnostic_has_fault (owner);
  end has_fault;

  procedure reset_diagnostics (owner : in out Provider_Owner) is
  begin
    reset_diagnostics_for_test (owner);
  end reset_diagnostics;

  procedure fail_next_construction
    (layout : in out Guiyom.Text_Layout.Object'class;
     stage  : Positive) is
  begin
    Layout_Object(layout).failure_stage := stage;
  end fail_next_construction;

  procedure swap_current_resource
    (layout    : in out Guiyom.Text_Layout.Object'class;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference) is
  begin
    Guiyom.Render_Resources.swap
      (Layout_Object(layout).paragraph_resource, reference);
  end swap_current_resource;

  function current_resource (layout : Guiyom.Text_Layout.Object'class)
  return Guiyom.Render_Resources.Paragraph_Resource_View is
  begin
    return Guiyom.Render_Resources.snapshot
      (Layout_Object(layout).paragraph_resource);
  end current_resource;

  function committed_extents (layout : Guiyom.Text_Layout.Object'class)
  return Guiyom.Text_Layout.Extents is
  begin
    return Layout_Object(layout).cached_extents;
  end committed_extents;

  function has_cleanup_failure (layout : Guiyom.Text_Layout.Object'class)
  return Boolean is
  begin
    return Layout_Object(layout).cleanup_failed;
  end has_cleanup_failure;

  procedure lower_font_style_for_test
    (description : Guiyom.Fonts.Description;
     weight      : out Integer;
     width       : out Integer;
     slant       : out Integer)
  is
    native : constant Native_Font_Style := lower_font_style (description);
  begin
    weight := Integer(native.weight);
    width  := Integer(native.width);
    slant  := Integer(native.slant);
  end lower_font_style_for_test;

end Guiyom.Text_Layout.Skia.Tester;
