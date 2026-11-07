-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Finalization;

-- Internal exact-type ownership, restricted to reviewed protected controls with
-- passive state. Never instantiate for a mixed record/Context or arbitrary
-- limited type: its partial-construction cleanup has a different contract.
-- Default ownership is empty. Acquire is fallible and owner-exclusive, including
-- queries, after the enclosing object is fully owned. Once acquired, pointer
-- identity is stable through logical reuse; no accessor/hot-path allocation.
-- Release and automatic destruction require external quiescence and perform
-- only passive exact-type storage reclamation, never logical shutdown/retry.
private generic
  type Control_Type is limited private;
package Guiyom.Protected_Storage is
  pragma Elaborate_Body;

  type Control_Access is access Control_Type;
  type Owner is new Ada.Finalization.Limited_Controlled with record
    value : Control_Access := null;
  end record;
  procedure acquire (self : in out Owner);
  procedure release (self : in out Owner);
  overriding procedure Finalize (self : in out Owner);
end Guiyom.Protected_Storage;
