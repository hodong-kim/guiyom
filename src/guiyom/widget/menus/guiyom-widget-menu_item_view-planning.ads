-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Theme;

-- Shared Menu_Item_View scalar geometry and its internal owned-Label witness.
package Guiyom.Widget.Menu_Item_View.Planning is
  -- Initializes one fresh, detached, empty allocation, including a private
  -- derived shell. Caller exclusively owns the unpublished root and invokes
  -- this off LCBS, once only. Success leaves the Label owned by the root.
  -- Failure disposes a still-detached Label; caller must retire the root,
  -- not retry initialization. No Action or external callback is installed.
  procedure initialize
    (self : in out Object'Class; label : String;
     activation_enabled : Boolean := True);


  -- Caller holds the exact row LCBS. Validates the owned child slot before
  -- returning the private Label identity; no retain or publication authority.
  function owned_label_locked (self : Object) return Guiyom.Widget.Widget_Access;

  type Parameters is record
    pad_x : Guiyom.Extent := 0;
    pad_y : Guiyom.Extent := 0;
    minimum_height : Guiyom.Extent := 0;
  end record;

  function resolve
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Parameters;

  function child_constraints
    (parameters : Planning.Parameters;
     constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints;

  function measure
    (parameters : Planning.Parameters;
     child : Guiyom.Measure_Result) return Guiyom.Measure_Result;

  function label_rectangle
    (parameters : Planning.Parameters;
     allocation : Guiyom.Rect;
     child : Guiyom.Measure_Result) return Guiyom.Rect;
end Guiyom.Widget.Menu_Item_View.Planning;
