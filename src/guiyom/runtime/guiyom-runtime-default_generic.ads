-- ============================================================================
-- guiyom-runtime-default_generic.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Display_Provider;
with Guiyom.Rendering_Profile;

generic
  type Backend_Provider_Owner is limited private;

  with function create_provider
    (owner : in out Backend_Provider_Owner)
  return Clair.Status.Code;

  with function get_provider
    (owner : Backend_Provider_Owner)
  return Guiyom.Display_Provider.Provider_Access;

  with function destroy_provider
    (owner : in out Backend_Provider_Owner)
  return Clair.Status.Code;

  type Rendering_Profile_Owner is limited private;

  with function create_rendering_profile
    (owner : in out Rendering_Profile_Owner)
  return Clair.Status.Code;

  with function get_rendering_profile
    (owner : Rendering_Profile_Owner)
  return Guiyom.Rendering_Profile.Profile_Access;

  with function destroy_rendering_profile
    (owner : in out Rendering_Profile_Owner)
  return Clair.Status.Code;

  with function rendering_profile_is_empty
    (owner : Rendering_Profile_Owner) return Boolean;

package Guiyom.Runtime.Default_Generic is

  type Runtime_Access is access all Guiyom.Runtime.Context;
  type Owner is limited private;

  -- Owns one backend Provider Owner, one Rendering Profile Owner, and one
  -- Runtime.  Initialization creates them in that order and attempts reverse
  -- rollback on failure; any cleanup remainder stays observable through is_empty.
  -- No package-global authority is created.
  function initialize
    (self          : in out Owner;
     config        : Guiyom.Runtime.Configuration :=
       Guiyom.Runtime.DEFAULT_CONFIGURATION) return Clair.Status.Code;

  -- Returns the Runtime borrowed from a successfully initialized Owner.
  function get_runtime (self : in out Owner) return Runtime_Access;

  -- Finalizes Runtime usage first, then destroys Profile and backend ownership.
  -- A non-OK result may retain retryable owned state; is_empty is authoritative.
  function finalize (self : in out Owner) return Clair.Status.Code;

  function is_empty (self : Owner) return Boolean;

private

  type Owner is limited record
    backend_owner : Backend_Provider_Owner;
    profile_owner : Rendering_Profile_Owner;
    runtime       : aliased Guiyom.Runtime.Context;
  end record;

end Guiyom.Runtime.Default_Generic;
