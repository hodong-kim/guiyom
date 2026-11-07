-- ============================================================================
-- guiyom-widget-dialog.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Window;

package Guiyom.Widget.Dialog is

  --! Creates one hidden modal dialog Window owned by the parent Session.
  --! The returned Window Handle is non-owning. Attach content, choose initial
  --! focus and dismissal policy, then make it visible through the Window API.
  --! Title must be non-empty and both initial client extents must be positive.
  function create
    (parent       : in out Guiyom.Widget.Window.Handle;
     title        : String;
     initial_size : Guiyom.Size) return Guiyom.Widget.Window.Handle;

end Guiyom.Widget.Dialog;
