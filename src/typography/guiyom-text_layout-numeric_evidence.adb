-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Text_Layout.Numeric_Evidence is
  procedure set_required (self : in out Object'Class; required : Boolean) is
  begin
    if self.numeric_evidence_required /= required then
      self.numeric_evidence_required := required;
      self.native_operand_bound := -1;
      self.is_dirty := True;
    end if;
  end set_required;

  function is_required (self : Object'Class) return Boolean is
    (self.numeric_evidence_required);

  procedure query_bound
    (self : Object'Class; bound : out Guiyom.Coord;
     paragraph_extents : out Guiyom.Text_Layout.Extents) is
  begin
    if self.is_dirty or else not self.numeric_evidence_required then
      bound := -1;
      paragraph_extents := (0, 0);
    else
      bound := self.native_operand_bound;
      paragraph_extents := self.cached_extents;
    end if;
  end query_bound;

  procedure set_computed_bound
    (self : in out Object'Class; bound : Guiyom.Coord) is
  begin
    if not self.is_dirty or else not self.numeric_evidence_required or else bound < -1 then
      raise Program_Error with "Numeric evidence requires demanded Layout completion";
    end if;
    self.native_operand_bound := bound;
  end set_computed_bound;
end Guiyom.Text_Layout.Numeric_Evidence;
