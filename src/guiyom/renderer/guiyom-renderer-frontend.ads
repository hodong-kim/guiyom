-- guiyom-renderer-frontend.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with Guiyom.Render_Commands;
with Guiyom.Protocol.Window_Control;

package Guiyom.Renderer.Frontend is

  -- Acquires an empty command batch buffer for the producer thread.
  -- Context is a borrowed typed reference; ownership remains with its caller.
  -- The returned Batch is Context-owned and is consumed or rolled back before
  -- the caller releases its existing producer-serialization boundary.
  function acquire_write_buffer
    (context : not null access Guiyom.Renderer.Context)
  return access Guiyom.Render_Commands.Batch;

  -- Callback-free acquisition for a caller holding producer serialization.
  -- retired must be empty; it receives the old write batch by ownership swap.
  -- The caller clears retired exactly once after releasing all owner locks.
  function acquire_write_buffer
    (context : not null access Guiyom.Renderer.Context;
     retired : in out Guiyom.Render_Commands.Batch)
  return access Guiyom.Render_Commands.Batch;

  -- Commits the populated command batch to the rendering pipeline using the
  -- same borrowed Context that supplied the write buffer.
  procedure submit_write_buffer
    (context       : not null access Guiyom.Renderer.Context;
     target_handle : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     submitted         : out Boolean;
     retry_immediately : out Boolean);

end Guiyom.Renderer.Frontend;
