-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Internal opt-in evidence on the existing Layout owner; not an SDK capability
-- registry or a shaping-accuracy guarantee. All queries are nondispatching.
package Guiyom.Text_Layout.Numeric_Evidence is
  -- Expected rejection of a demanded numeric result outside the bounded
  -- policy, including finite native extent overflow or unavailable proof.
  -- Cleanup failures must never escape with this ordinary-unavailable identity.
  Unrepresentable_Result : exception;
  procedure set_required (self : in out Object'Class; required : Boolean);
  function is_required (self : Object'Class) return Boolean;
  -- Never computes, allocates or calls a provider. Dirty/unrequested/unsupported
  -- layouts report -1; otherwise the conservative absolute native operand bound.
  procedure query_bound
    (self : Object'Class; bound : out Guiyom.Coord;
     paragraph_extents : out Guiyom.Text_Layout.Extents);
  -- Provider completion only, after set_computed_result and before successful
  -- compute return. Complete inspection supplies >=0; unavailable supplies -1.
  procedure set_computed_bound
    (self : in out Object'Class; bound : Guiyom.Coord);
end Guiyom.Text_Layout.Numeric_Evidence;
