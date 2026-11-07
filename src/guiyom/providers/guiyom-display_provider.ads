-- ============================================================================
-- guiyom-display_provider.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Provider_Identity;

package Guiyom.Display_Provider is

  type Capabilities is record
    supports_windowed_targets : Boolean := False;
    supports_headless_targets : Boolean := False;
    supports_remote_targets   : Boolean := False;
  end record;

  -- A concrete backend creates and owns Provider object storage through its
  -- explicit Provider_Owner API.  Provider_Access is always borrowed.
  --
  -- acquire/release manage Provider usage references and any provider-global
  -- resources.  They do not create, destroy, or transfer ownership of the
  -- Provider object itself.
  type Provider is limited interface;
  type Provider_Access is access all Provider'class;

  function get_identity (self : Provider)
  return Guiyom.Provider_Identity.Provider_Id is abstract;

  function get_capabilities (self : Provider) return Capabilities is abstract;

  function get_target_resource_family (self : Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id is abstract;

  -- Nonblocking preflight before Session teardown takes ownership or waits for
  -- Display/recovery progress. A native executor must not wait for itself.
  -- This checks caller context only; it performs no native work or mutation.
  procedure validate_session_teardown_context (self : Provider) is null;

  -- A successful acquire establishes one provider-global usage reference.
  -- The Provider object owner must outlive every such reference.
  function acquire (self : in out Provider)
  return Clair.Status.Code is abstract;

  -- Release removes exactly one usage reference created by acquire.  The last
  -- release may be rejected while Provider-created Display instances remain
  -- live.
  function release (self : in out Provider)
  return Clair.Status.Code is abstract;

end Guiyom.Display_Provider;
