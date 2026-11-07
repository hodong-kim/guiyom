-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
with Guiyom.Boundary_Lifetime;
with Guiyom.Theme;

-- Internal scalar composition shared by the existing indicator/Label
-- controls. No owner, provider, callback, or selection state lives here.
private package Guiyom.Widget.Check_Radio_Layout is
  type Layout_Parameters is record
    horizontal_inset : Guiyom.Extent := 0;
    vertical_inset : Guiyom.Extent := 0;
    indicator : Guiyom.Extent := 0;
    label_x : Guiyom.Extent := 0;
  end record;
  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Layout_Parameters;
  function intrinsic_measurement
    (parameters : Layout_Parameters;
     label_result : Guiyom.Measure_Result) return Guiyom.Measure_Result;
  function label_allocation
    (parameters : Layout_Parameters;
     allocation : Guiyom.Rect;
     label_size : Guiyom.Size) return Guiyom.Rect;

  -- Nonowning stamps, compared only after fresh whole-root admission.
  type Cache_Stamp is record
    valid : Boolean := False;
    measurement_only : Boolean := False;
    input_revision : Interfaces.Unsigned_64 := 0;
    label_revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    parent : Guiyom.Widget.Widget_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    label_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
  end record;
end Guiyom.Widget.Check_Radio_Layout;
