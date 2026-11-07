-- ============================================================================
-- guiyom-protocol-z_order.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Z_Order is

  procedure validate_identity
    (identity  : Guiyom.Window_Identity;
     operation : String) is
  begin
    if identity = Guiyom.NULL_WINDOW_IDENTITY then
      raise Program_Error with
        "Guiyom.Protocol.Z_Order: null identity in " & operation;
    end if;
  end validate_identity;

  procedure validate_link
    (identity  : Guiyom.Window_Identity;
     link      : Link_State;
     operation : String) is
  begin
    validate_identity (identity, operation);
    if link.below = identity or else link.above = identity then
      raise Program_Error with
        "Guiyom.Protocol.Z_Order: self link in " & operation;
    end if;
    if not link.linked and then
       (link.below /= Guiyom.NULL_WINDOW_IDENTITY or else
        link.above /= Guiyom.NULL_WINDOW_IDENTITY)
    then
      raise Program_Error with
        "Guiyom.Protocol.Z_Order: detached identity retains links";
    end if;
  end validate_link;

  procedure begin_dispatch_snapshot (active_count : in out Natural) is
  begin
    if active_count = Natural'last then
      raise Program_Error with
        "Guiyom.Protocol.Z_Order: dispatch snapshot depth overflow";
    end if;
    active_count := active_count + 1;
  end begin_dispatch_snapshot;

  procedure end_dispatch_snapshot (active_count : in out Natural) is
  begin
    if active_count = 0 then
      raise Program_Error with
        "Guiyom.Protocol.Z_Order: unmatched dispatch snapshot release";
    end if;
    active_count := active_count - 1;
  end end_dispatch_snapshot;

  procedure require_deferred_reclaim
    (identity     : Guiyom.Window_Identity;
     active_count : Natural;
     queue_count  : Natural;
     capacity     : Positive) is
  begin
    validate_identity (identity, "deferred reclaim");
    if active_count = 0 then
      raise Program_Error with
        "Guiyom.Protocol.Z_Order: reclaim without active snapshot";
    elsif queue_count >= capacity then
      raise Storage_Error with
        "Guiyom.Protocol.Z_Order: deferred ticket table full";
    end if;
  end require_deferred_reclaim;

  procedure require_drain
    (active_count : Natural;
     queue_count  : Natural) is
  begin
    if active_count /= 0 then
      raise Program_Error with
        "Guiyom.Protocol.Z_Order: drain while snapshot is active";
    elsif queue_count = 0 then
      raise Program_Error with
        "Guiyom.Protocol.Z_Order: drain with empty ticket table";
    end if;
  end require_drain;

end Guiyom.Protocol.Z_Order;
