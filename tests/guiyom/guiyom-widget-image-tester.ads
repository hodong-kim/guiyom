-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Test-only scalar seam: no resource ownership is manufactured or changed.
with Interfaces;
-- ============================================================================
-- guiyom-widget-image-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;

package Guiyom.Widget.Image.Tester is

  procedure capture_native_reference_state_for_test
    (self      : in out Object'class;
     available : out Boolean;
     is_svg    : out Boolean;
     unique    : out Boolean);

  function resource_reference_count_for_test (self : in out Object'class)
  return Natural;

  function native_reference_is_unique_for_test
    (handle : System.Address;
     is_svg : Boolean) return Boolean;


  type Scalar_State is record
    binding_revision : Interfaces.Unsigned_64;
    resource_revision : Interfaces.Unsigned_64;
    original_width : Float;
    original_height : Float;
  end record;

  function capture_for_test (self : in out Object'class) return Scalar_State;

  -- Deliberately leaves the generic Widget layout revision unchanged. This
  -- models the bounded scalar state visible after a resource swap but before
  -- invalidate_layout, including when intervening cleanup reports failure.
  -- It does NOT inject or claim to test an actual provider cleanup operation.
  procedure set_for_test
    (self : in out Object'class;
     value : Scalar_State;
     fail_after_publish : Boolean := False);
  function cache_current_for_test
    (self : not null Image_Access;
     boundary : not null Guiyom.Widget.Widget_Access) return Boolean;
end Guiyom.Widget.Image.Tester;
