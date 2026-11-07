-- ============================================================================
-- guiyom-rendering_profile.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Display_Provider;
with Guiyom.Font_Provider;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Text_Layout_Provider;

package Guiyom.Rendering_Profile is

  type Profile is limited interface;
  type Profile_Access is access all Profile'class;

  type Profile_Lease is limited private;

  type Cleanup_Diagnostic_Snapshot is record
    first_failure : Clair.Status.Code := Clair.Status.OK;
    failure_count : Natural range 0 .. 3 := 0;
  end record;

  function get_identity (self : Profile)
  return Guiyom.Provider_Identity.Profile_Id is abstract;

  function get_graphics_provider (self : Profile)
  return Guiyom.Graphics_Provider.Provider_Access is abstract;

  function get_font_provider (self : Profile)
  return Guiyom.Font_Provider.Provider_Access is abstract;

  function get_text_layout_provider (self : Profile)
  return Guiyom.Text_Layout_Provider.Provider_Access is abstract;

  -- Validation has no provider lifecycle side effects.
  function validate_compatibility
    (self    : Profile'class;
     display : Guiyom.Display_Provider.Provider_Access)
  return Clair.Status.Code;

  -- Captures the exact component Provider objects and validates them without
  -- acquiring lifecycle references.  Runtime uses this before Display acquire
  -- so compatibility is checked against the same objects later acquired.
  function prepare_acquire
    (self    : Profile'class;
     display : Guiyom.Display_Provider.Provider_Access;
     lease   : in out Profile_Lease)
  return Clair.Status.Code;

  -- Acquires the exact Provider objects captured by prepare_acquire.
  function acquire (lease : in out Profile_Lease) return Clair.Status.Code;

  -- Convenience acquisition for callers that do not need Display
  -- compatibility validation.  Provider objects are captured exactly once.
  function acquire
    (self  : Profile'class;
     lease : in out Profile_Lease)
  return Clair.Status.Code;

  -- Cancels a prepared lease before any component Provider was acquired.
  function cancel_prepare (lease : in out Profile_Lease)
  return Clair.Status.Code;

  -- Releases only the exact Provider objects owned by this lease, in reverse
  -- acquisition order.  Failed releases retain their ownership and quarantine
  -- the lease; already released components are never released again.
  function release (lease : in out Profile_Lease) return Clair.Status.Code;

  function is_active (lease : Profile_Lease) return Boolean;
  function has_fault (lease : Profile_Lease) return Boolean;
  function get_cleanup_diagnostics (lease : Profile_Lease)
  return Cleanup_Diagnostic_Snapshot;

  function get_graphics_provider (lease : Profile_Lease)
  return Guiyom.Graphics_Provider.Provider_Access;

  function get_font_provider (lease : Profile_Lease)
  return Guiyom.Font_Provider.Provider_Access;

  function get_text_layout_provider (lease : Profile_Lease)
  return Guiyom.Text_Layout_Provider.Provider_Access;

private

  type Lease_State is (Empty, Prepared, Active, Faulted);

  type Profile_Lease is limited record
    state       : Lease_State := Empty;
    graphics    : Guiyom.Graphics_Provider.Provider_Access := null;
    font        : Guiyom.Font_Provider.Provider_Access := null;
    text_layout : Guiyom.Text_Layout_Provider.Provider_Access := null;
    owns_graphics    : Boolean := False;
    owns_font        : Boolean := False;
    owns_text_layout : Boolean := False;
    diagnostics : Cleanup_Diagnostic_Snapshot := (others => <>);
  end record;

end Guiyom.Rendering_Profile;
