-- ============================================================================
-- guiyom-widget-image-internal.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Widget.Image.Internal is

  function create_from_icon_name
    (icon_name        : String;
     requested_extent : Guiyom.Extent;
     factory          : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Access is
  begin
    return create_from_icon_name_internal
      (icon_name, requested_extent, factory);
  end create_from_icon_name;

  procedure draw_with_foreground
    (self       : in out Object'class;
     batch      : in out Guiyom.Render_Commands.Batch;
     foreground : Guiyom.Color_RGBA;
     color_mode : out Guiyom.Render_Resources.Image_Color_Mode) is
  begin
    draw_with_foreground_internal
      (self, batch, foreground, color_mode);
  end draw_with_foreground;

end Guiyom.Widget.Image.Internal;
