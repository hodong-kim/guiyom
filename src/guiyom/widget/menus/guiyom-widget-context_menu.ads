-- ============================================================================
-- guiyom-widget-context_menu.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Menus;
with Guiyom.Menus.Snapshots;

package Guiyom.Widget.Context_Menu is

  --! Explicit lifetime token for one context-menu listener. The attachment
  --! retains its target Widget and an immutable Menu snapshot; the source Menu
  --! tree may be destroyed after attach returns. The caller owns this token and
  --! must call detach before reclaiming its storage. attach/detach are serialized
  --! by the caller with event dispatch on the same target.
  type Attachment is limited private;

  procedure attach
    (self   : aliased in out Attachment;
     target : not null Guiyom.Widget.Widget_Access;
     model  : not null Guiyom.Menus.Menu_Model_Access);

  --! Removes the listener, releases the retained target, and clears all Action
  --! references held by the captured Menu snapshot. Safe to call repeatedly.
  procedure detach (self : in out Attachment);

  function is_attached (self : Attachment) return Boolean;

private

  type Attachment is limited record
    target      : Guiyom.Widget.Widget_Access := null;
    listener_id : Guiyom.Widget.Listener_Id := Guiyom.Widget.NULL_LISTENER_ID;
    snapshot    : Guiyom.Menus.Snapshots.Snapshot;
  end record;

end Guiyom.Widget.Context_Menu;
