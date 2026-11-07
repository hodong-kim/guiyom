-- ============================================================================
-- guiyom-render_commands.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;

package body Guiyom.Render_Commands is

  use type Ada.Containers.Count_Type;

  procedure append_direction_triangle
    (batch          : in out Guiyom.Render_Commands.Batch;
     bounds         : Guiyom.Rect;
     maximum_extent : Guiyom.Extent;
     facing         : Direction;
     color          : Guiyom.Color_RGBA)
  is
    extent : Guiyom.Extent;
    points : Triangle_Points;
    cx, cy, half : Float;
    origin_x, origin_y : Coord;
  begin
    if bounds.width < 0 or else bounds.height < 0 then
      raise Constraint_Error with "Guiyom.Render_Commands: negative triangle bounds";
    end if;
    extent := Guiyom.Extent'min
      (maximum_extent, Guiyom.Extent'min (bounds.width, bounds.height));
    if extent = 0 then
      return;
    end if;

    origin_x := bounds.x + bounds.width / 2;
    origin_y := bounds.y + bounds.height / 2;
    cx := Float(bounds.width mod 2) / 2.0;
    cy := Float(bounds.height mod 2) / 2.0;
    half := Float(extent) / 2.0;
    case facing is
      when Up =>
        points := [(cx, cy - half), (cx - half, cy + half), (cx + half, cy + half)];
      when Right =>
        points := [(cx + half, cy), (cx - half, cy - half), (cx - half, cy + half)];
      when Down =>
        points := [(cx, cy + half), (cx + half, cy - half), (cx - half, cy - half)];
      when Left =>
        points := [(cx - half, cy), (cx + half, cy + half), (cx + half, cy - half)];
    end case;
    batch.commands.append
      (Command'(action          => Filled_Triangle,
                triangle_x     => origin_x,
                triangle_y     => origin_y,
                triangle_points => points,
                triangle_color => color));
  end append_direction_triangle;

  procedure append_draw_paragraph
    (batch    : in out Guiyom.Render_Commands.Batch;
     resource : in out Guiyom.Render_Resources.Paragraph_Reference;
     x : Coord;
     y : Coord)
  is
    count : constant Natural :=
      Guiyom.Render_Resources.length (batch.paragraph_resources);
    index : Positive;
  begin
    if Guiyom.Render_Resources.is_null (resource) then
      return;
    end if;
    if count = Natural'last then
      raise Storage_Error with
        "Guiyom.Render_Commands: paragraph resource index space exhausted";
    end if;
    index := Positive(count + 1);
    batch.commands.append
      (Command'
         (action => Draw_Paragraph,
          paragraph_resource_index => Natural(index),
          para_x => x,
          para_y => y));
    begin
      Guiyom.Render_Resources.append_move (batch.paragraph_resources, resource);
    exception
      when others =>
        batch.commands.delete_last;
        raise;
    end;
  end append_draw_paragraph;

  procedure append_draw_selected_paragraph
    (batch : in out Guiyom.Render_Commands.Batch;
     resource : in out Guiyom.Render_Resources.Paragraph_Reference;
     x, y : Coord;
     rectangles : Rectangle_Vectors.Vector;
     background, foreground : Guiyom.Color_RGBA)
  is
    count : constant Natural := Guiyom.Render_Resources.length (batch.paragraph_resources);
  begin
    if rectangles.Is_Empty or else
       rectangles.Length > Ada.Containers.Count_Type(MAX_PARAGRAPH_SELECTION_RECTS)
    then
      raise Constraint_Error with "Guiyom.Render_Commands: invalid selection region size";
    end if;
    if Guiyom.Render_Resources.is_null (resource) then return; end if;
    if count = Natural'Last then
      raise Storage_Error with "Guiyom.Render_Commands: paragraph resource index space exhausted";
    end if;
    batch.commands.Append
      (Command'(action => Draw_Selected_Paragraph,
                selected_paragraph_resource_index => count + 1,
                selected_para_x => x, selected_para_y => y,
                selection_rectangles => rectangles,
                selection_background => background, selection_foreground => foreground));
    begin
      Guiyom.Render_Resources.append_move (batch.paragraph_resources, resource);
    exception
      when others => batch.commands.Delete_Last; raise;
    end;
  end append_draw_selected_paragraph;

  procedure append_draw_image
    (batch    : in out Guiyom.Render_Commands.Batch;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     foreground : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT)
  is
    count : constant Natural :=
      Guiyom.Render_Resources.length (batch.image_resources);
    index : Positive;
  begin
    if Guiyom.Render_Resources.is_null (resource) then
      return;
    end if;
    if count = Natural'last then
      raise Storage_Error with
        "Guiyom.Render_Commands: image resource index space exhausted";
    end if;
    index := Positive(count + 1);
    batch.commands.append
      (Command'
         (action => Draw_Image,
          image_resource_index => Natural(index),
          img_x => x, img_y => y, img_w => w, img_h => h,
          img_foreground => foreground));
    begin
      Guiyom.Render_Resources.append_move (batch.image_resources, resource);
    exception
      when others =>
        batch.commands.delete_last;
        raise;
    end;
  end append_draw_image;

  procedure append_draw_svg
    (batch    : in out Guiyom.Render_Commands.Batch;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     foreground : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT)
  is
    count : constant Natural :=
      Guiyom.Render_Resources.length (batch.image_resources);
    index : Positive;
  begin
    if Guiyom.Render_Resources.is_null (resource) then
      return;
    end if;
    if count = Natural'last then
      raise Storage_Error with
        "Guiyom.Render_Commands: image resource index space exhausted";
    end if;
    index := Positive(count + 1);
    batch.commands.append
      (Command'
         (action => Draw_SVG,
          svg_resource_index => Natural(index),
          svg_x => x, svg_y => y, svg_w => w, svg_h => h,
          svg_foreground => foreground));
    begin
      Guiyom.Render_Resources.append_move (batch.image_resources, resource);
    exception
      when others =>
        batch.commands.delete_last;
        raise;
    end;
  end append_draw_svg;

  procedure clear (item : in out Batch)
  is
    cleanup_failed : Boolean := False;
    first_error    : Ada.Exceptions.Exception_Occurrence;
  begin
    item.commands.clear;
    begin
      Guiyom.Render_Resources.clear (item.paragraph_resources);
    exception
      when error : others =>
        Ada.Exceptions.save_occurrence (first_error, error);
        cleanup_failed := True;
    end;
    begin
      Guiyom.Render_Resources.clear (item.image_resources);
    exception
      when error : others =>
        if not cleanup_failed then
          Ada.Exceptions.save_occurrence (first_error, error);
          cleanup_failed := True;
        end if;
    end;
    if cleanup_failed then
      Ada.Exceptions.reraise_occurrence (first_error);
    end if;
  end clear;

  procedure swap
    (target : in out Batch;
     source : in out Batch)
  is
    temp_commands : Command_Vectors.Vector;
  begin
    Command_Vectors.move (target => temp_commands, Source => target.commands);
    Command_Vectors.move (target => target.commands, Source => source.commands);
    Command_Vectors.move (target => source.commands, Source => temp_commands);
    Guiyom.Render_Resources.swap
      (target.paragraph_resources, source.paragraph_resources);
    Guiyom.Render_Resources.swap
      (target.image_resources, source.image_resources);
  end swap;

end Guiyom.Render_Commands;
