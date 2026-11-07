--  ===========================================================================
--  guiyom-widget-layout.ads
--  Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
--  STRICTLY CONFIDENTIAL & PROPRIETARY
--  ===========================================================================
with Interfaces;

package Guiyom.Widget.Layout is
  -- Represents the root namespace layer for the layout subsystem.

  -- Non-negative logical insets owned by a layout container.
  type Insets is record
    left   : Guiyom.Extent := 0;
    top    : Guiyom.Extent := 0;
    right  : Guiyom.Extent := 0;
    bottom : Guiyom.Extent := 0;
  end record;

  ZERO_INSETS : constant Insets := (others => 0);

private

  type Inner_Axis is record
    offset : Guiyom.Extent := 0;
    extent : Guiyom.Extent := 0;
  end record;

  function inset_total
    (before : Guiyom.Extent;
     after  : Guiyom.Extent) return Guiyom.Extent;

  function resolve_inner_axis
    (total  : Guiyom.Extent;
     before : Guiyom.Extent;
     after  : Guiyom.Extent) return Inner_Axis;

  subtype U64 is Interfaces.Unsigned_64;

  -- Exact two-limb unsigned value used only by layout arithmetic.
  type Wide_Unsigned is record
    high : U64 := 0;
    low  : U64 := 0;
  end record;

  ZERO_WIDE : constant Wide_Unsigned := (high => 0, low => 0);

  function less_than
    (left  : Wide_Unsigned;
     right : Wide_Unsigned) return Boolean;
  function is_zero (value : Wide_Unsigned) return Boolean;
  function add_wide
    (left  : Wide_Unsigned;
     right : Wide_Unsigned) return Wide_Unsigned;
  function to_wide (value : U64) return Wide_Unsigned;

  -- Computes floor(amount * prefix / total) without materializing the product.
  -- Prefix may equal total but never exceed it.
  function multiply_divide_floor
    (amount : Guiyom.Extent;
     prefix : Wide_Unsigned;
     total  : Wide_Unsigned) return Guiyom.Extent;

  -- Computes ceil(amount * multiplier / divisor), saturating only when the
  -- mathematically valid result exceeds Guiyom.Extent'Last.
  function saturating_multiply_divide_ceil
    (amount     : Guiyom.Extent;
     multiplier : U64;
     divisor    : U64) return Guiyom.Extent;

end Guiyom.Widget.Layout;
