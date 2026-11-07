-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Scroll.Prepared;

-- Internal built-in presentation admission, not an application SDK interface.
-- No captured predicate or Widget identity survives the synchronous call.
package Guiyom.Widget.Scroll_Area.Prepared is
  -- Private construction: exact content is already adopted by this Area's
  -- viewport; its current effective boundary is not yet a Root_Endpoint.
  procedure configure_content_projection
    (self : in out Object'Class; content : not null Guiyom.Widget.Widget_Access);

  -- One-time binding before this complete Area is adopted by any parent.
  procedure configure_manual_commit
    (self : in out Object'Class;
     callback : not null Guiyom.Widget.Scroll.Prepared.Manual_Commit_Callback);

  -- current executes under the existing root LCBS immediately before the paired
  -- offset commit. A changed expected boundary rejects before calling it.
  -- It may only inspect bounded already-protected built-in state:
  -- no allocation, callback delivery, additional locks, native or provider work.
  function ensure_visible
    (self : in out Object'Class;
     target : not null Guiyom.Widget.Widget_Access;
     only_if_focused : Boolean;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     current : not null access function return Boolean) return Boolean;
  -- Same exact-boundary admission and off-LCBS notification contract.
  -- Signed page counts use current arranged viewport extents. Focus is unchanged.
  -- Returns False for stale/unlaid-out admission or no effective clamped movement.
  -- Both offsets commit before notifications; observer failure does not roll back.
  -- committed, when present, runs only after effective movement commits,
  -- while the exact root and pair locks remain held, before notifications.
  -- It is a trusted built-in scalar publication: bounded, nonraising, with no
  -- allocation, locks, callback delivery, provider/native work or reentry.
  -- Neither callback nor captured identities are stored beyond this call.
  function move_pages
    (self : in out Object'Class;
     horizontal, vertical : Guiyom.Coord;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     current : not null access function return Boolean;
     committed : access procedure := null) return Boolean;
end Guiyom.Widget.Scroll_Area.Prepared;
