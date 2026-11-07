-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Check_Radio_Layout is
  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Layout_Parameters
  is
    indicator : constant Guiyom.Extent := to_physical_extent
      (definition.metrics.indicator_extent, scales.display_scale);
    spacing : constant Guiyom.Extent := to_physical_extent
      (definition.metrics.control_spacing, scales.display_scale);
    padding_x : constant Guiyom.Extent := to_physical_extent
      (definition.metrics.control_padding_horizontal, scales.display_scale);
    padding_y : constant Guiyom.Extent := to_physical_extent
      (definition.metrics.check_radio_padding_vertical, scales.display_scale);
  begin
    return
      (horizontal_inset => saturating_add
         (saturating_add (saturating_multiply (padding_x, 2), indicator),
          spacing),
       vertical_inset => saturating_multiply (padding_y, 2),
       indicator => indicator,
       label_x => saturating_add (saturating_add (padding_x, indicator), spacing));
  end resolve_layout_parameters;

  function intrinsic_measurement
    (parameters : Layout_Parameters;
     label_result : Guiyom.Measure_Result) return Guiyom.Measure_Result is
  begin
    return
      (minimum =>
         (width => saturating_add
            (parameters.horizontal_inset, label_result.minimum.width),
          height => saturating_add
            (parameters.vertical_inset,
             Guiyom.Extent'max
               (parameters.indicator, label_result.minimum.height))),
       preferred =>
         (width => saturating_add
            (parameters.horizontal_inset, label_result.preferred.width),
          height => saturating_add
            (parameters.vertical_inset,
             Guiyom.Extent'max
               (parameters.indicator, label_result.preferred.height))));
  end intrinsic_measurement;

  function label_allocation
    (parameters : Layout_Parameters;
     allocation : Guiyom.Rect;
     label_size : Guiyom.Size) return Guiyom.Rect is
  begin
    return
      (x => Guiyom.Coord(parameters.label_x),
       y => (allocation.height - label_size.height) / 2,
       width => label_size.width,
       height => label_size.height);
  end label_allocation;
end Guiyom.Widget.Check_Radio_Layout;
