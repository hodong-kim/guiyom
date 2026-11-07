-- ============================================================================
-- guiyom-protocol-z_order.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Protocol.Z_Order is

  -- Z-order storage is Session-local and identity-only.  This protocol package
  -- deliberately has no dependency on the private Window Object or Ref.
  type Link_State is record
    below  : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    above  : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    linked : Boolean := False;
  end record;

  procedure validate_identity
    (identity  : Guiyom.Window_Identity;
     operation : String);

  procedure validate_link
    (identity  : Guiyom.Window_Identity;
     link      : Link_State;
     operation : String);

  procedure begin_dispatch_snapshot (active_count : in out Natural);
  procedure end_dispatch_snapshot (active_count : in out Natural);

  procedure require_deferred_reclaim
    (identity     : Guiyom.Window_Identity;
     active_count : Natural;
     queue_count  : Natural;
     capacity     : Positive);

  procedure require_drain
    (active_count : Natural;
     queue_count  : Natural);

end Guiyom.Protocol.Z_Order;
