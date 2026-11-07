-- src/guiyom/renderer/guiyom-renderer-frontend.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
with Guiyom.Render_Resources;

package body Guiyom.Renderer.Frontend is

  function acquire_write_buffer
    (context : not null access Guiyom.Renderer.Context)
  return access Guiyom.Render_Commands.Batch
  is
    idx : constant Guiyom.Frame_Index :=
      Guiyom.Renderer.get_write_index (context.all);
  begin
    Guiyom.Render_Commands.clear (context.buffers(idx).batch);
    return context.buffers(idx).batch'access;
  end acquire_write_buffer;

  function acquire_write_buffer
    (context : not null access Guiyom.Renderer.Context;
     retired : in out Guiyom.Render_Commands.Batch)
  return access Guiyom.Render_Commands.Batch
  is
    idx : constant Guiyom.Frame_Index :=
      Guiyom.Renderer.get_write_index (context.all);
  begin
    if not retired.commands.is_empty or else
       Guiyom.Render_Resources.length (retired.paragraph_resources) /= 0 or else
       Guiyom.Render_Resources.length (retired.image_resources) /= 0
    then
      raise Program_Error with "Renderer Frontend: retired batch is not empty";
    end if;
    Guiyom.Render_Commands.swap (retired, context.buffers(idx).batch);
    return context.buffers(idx).batch'access;
  end acquire_write_buffer;

  procedure submit_write_buffer
    (context       : not null access Guiyom.Renderer.Context;
     target_handle : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     submitted         : out Boolean;
     retry_immediately : out Boolean)
  is
    idx : constant Guiyom.Frame_Index :=
      Guiyom.Renderer.get_write_index (context.all);
  begin
    context.buffers(idx).target_handle := target_handle;
    context.buffers(idx).target_width  := target_width;
    context.buffers(idx).target_height := target_height;
    context.buffers(idx).configuration_revision := configuration_revision;
    Guiyom.Renderer.try_submit_write
      (context.all, submitted, retry_immediately);
  end submit_write_buffer;

end Guiyom.Renderer.Frontend;
