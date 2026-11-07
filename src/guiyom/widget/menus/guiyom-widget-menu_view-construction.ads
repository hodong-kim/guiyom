-- Repository-private standalone composition; excluded from the Ada SDK.
package Guiyom.Widget.Menu_View.Construction is
  -- Returns a fresh detached flat root with standalone Action/Hide/navigation
  -- semantics. Submenu rejects before any Window/native owner is acquired.
  -- The root owns its Snapshot and retained Actions independently of the model;
  -- the caller may destroy the source model immediately after success.
  -- Caller owns ordinary Widget cleanup until attachment transfers tree
  -- ownership. Any separate construction Live_Hold must be settled through the
  -- existing attachment/rollback boundary. Failure uses the existing detached-root
  -- cleanup without changing the source model and preserves the original error.
  -- No Window, host target, capability, size policy or event loop is created.
  -- The caller supplies and validates its finite client extent.
  function create_flat_root
    (model : not null Guiyom.Menus.Menu_Model_Access) return Menu_View_Access;

  -- Exclusive caller-owned fresh root and the exact initial compose callback's
  -- unpublished Window only. Preflight failure leaves root owned by caller.
  -- Explicit aliasing makes the consuming assignment visible to the caller
  -- even when attachment propagates an exception (no scalar copy-back).
  -- Once add_child may transfer ownership, root becomes null even on failure;
  -- the Window owns attached cleanup or the existing quarantine receipt. This
  -- consumes no model, changes no size, and is not a runtime attachment API.
  procedure attach_initial
    (owner : not null Guiyom.Widget.Widget_Access;
     root : aliased in out Menu_View_Access);
  -- Finite exact flat Scroll composition; rejects every Submenu. Detached
  -- root owns Snapshot/Actions independently of model, as create_flat_root.
  function create_flat_scroll_root
    (model : not null Guiyom.Menus.Menu_Model_Access;
     client_extent : Guiyom.Size) return Menu_View_Access;

  -- Exact extent must equal the fresh root's stored bound. Preflight preserves
  -- caller ownership; after transfer root is null even on preparation failure.
  -- Enclosing initial Window owns rollback/quarantine. No resize capability,
  -- runtime attachment, compact hierarchy or public SDK API is granted.
  procedure attach_initial_scroll
    (owner : not null Guiyom.Widget.Widget_Access;
     root : aliased in out Menu_View_Access;
     client_extent : Guiyom.Size);
end Guiyom.Widget.Menu_View.Construction;
