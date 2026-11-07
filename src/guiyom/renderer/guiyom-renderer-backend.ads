-- ============================================================================
-- guiyom-renderer-backend.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;

package Guiyom.Renderer.Backend is

  -- Instantiates and launches the background render task. Context is borrowed;
  -- Renderer owns it and joins this worker before that Context can retire.
  function spawn_worker
    (context : not null access Guiyom.Renderer.Context)
  return System.Address;

  -- Terminates and deallocates the render task.
  procedure destroy_worker (worker_ptr : System.Address);

end Guiyom.Renderer.Backend;
