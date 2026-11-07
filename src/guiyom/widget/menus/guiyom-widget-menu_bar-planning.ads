-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Theme;

-- Shared value-only Menu_Bar geometry; popup is not a layout child.
package Guiyom.Widget.Menu_Bar.Planning is
  type Parameters is record
    border_width : Guiyom.Extent := 0;
  end record;

  function resolve
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set;
     border : Guiyom.Widget.Border_Policy) return Parameters;
  function row_constraints
    (parameters : Planning.Parameters;
     constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints;
  function measure
    (parameters : Planning.Parameters;
     constraints : Guiyom.Measure_Constraints;
     child : Guiyom.Measure_Result) return Guiyom.Measure_Result;
  function row_rectangle
    (parameters : Planning.Parameters;
     allocation : Guiyom.Rect;
     child : Guiyom.Measure_Result) return Guiyom.Rect;
end Guiyom.Widget.Menu_Bar.Planning;
