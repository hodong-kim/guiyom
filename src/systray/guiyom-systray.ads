-- ============================================================================
-- guiyom-systray.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Event_Loop;
with Clair.Status;
with Clair.System_Tray;
with Guiyom.Actions;
with Guiyom.Menus;
with Guiyom.Menus.Snapshots;

package Guiyom.Systray is

  --! Caller-owned optional adapter over Clair.System_Tray. It owns no Runtime,
  --! Session, Window, Display, Widget, or Event Loop.
  type Context is tagged limited private;

  --! The caller retains ownership of event_loop and must keep it initialized
  --! through successful finalize. If activation_action is non-null the adapter
  --! acquires one independent strong reference and primary activation executes
  --! that Action. Null selects Clair menu-only semantics.
  function initialize
    (self              : in out Context;
     event_loop        : Clair.Event_Loop.Context_Access;
     activation_action : Guiyom.Actions.Action_Access := null)
  return Clair.Status.Code;

  --! Native/Clair callback admission is closed first. A non-OK Clair teardown
  --! result retains all Guiyom Action/Snapshot ownership for retry.
  function finalize (self : in out Context) return Clair.Status.Code;

  function set_visible
    (self    : in out Context;
     visible : Boolean) return Clair.Status.Code;

  function set_status
    (self       : in out Context;
     new_status : Clair.System_Tray.Tray_Status) return Clair.Status.Code;

  function set_icon_name
    (self      : in out Context;
     icon_name : String) return Clair.Status.Code;

  function set_icon_rgba
    (self   : in out Context;
     pixels : Clair.System_Tray.Icon_RGBA_Bytes;
     width  : Positive;
     height : Positive) return Clair.Status.Code;

  function clear_icon_rgba
    (self : in out Context) return Clair.Status.Code;

  function set_title
    (self  : in out Context;
     title : String) return Clair.Status.Code;

  function set_tooltip
    (self    : in out Context;
     tooltip : String) return Clair.Status.Code;

  --! Publishes a complete menu replacement. Null publishes an empty menu.
  --! The caller must serialize source Menu topology mutation/destruction for the
  --! duration of capture. On failure the previous Clair generation and previous
  --! Guiyom Action-binding Snapshot remain authoritative.
  function set_menu
    (self  : in out Context;
     model : Guiyom.Menus.Menu_Model_Access) return Clair.Status.Code;

private

  type Context_State is (Uninitialized, Active);

  type Context_Access is access all Context;

  function dispatch_activation
    (self : in out Context) return Clair.Status.Code;

  function dispatch_action
    (self   : in out Context;
     action : Clair.System_Tray.Action_Id) return Clair.Status.Code;

  type Context is tagged limited record
    state             : Context_State := Uninitialized;
    event_loop        : Clair.Event_Loop.Context_Access := null;
    native            : Clair.System_Tray.Context;
    activation_action : Guiyom.Actions.Action_Access := null;
    current_menu      : Guiyom.Menus.Snapshots.Snapshot;
  end record;

end Guiyom.Systray;
