-- ============================================================================
-- guiyom-widget-image-internal.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Image_Resource_Factory;
with Guiyom.Render_Commands;
with Guiyom.Render_Resources;

package Guiyom.Widget.Image.Internal is

  function create_from_icon_name
    (icon_name        : String;
     requested_extent : Guiyom.Extent;
     factory          : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Access;

  procedure draw_with_foreground
    (self       : in out Object'class;
     batch      : in out Guiyom.Render_Commands.Batch;
     foreground : Guiyom.Color_RGBA;
     color_mode : out Guiyom.Render_Resources.Image_Color_Mode);

end Guiyom.Widget.Image.Internal;
