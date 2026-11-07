-- ============================================================================
-- guiyom-text_layout_factory.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Provider_Identity;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout;

package Guiyom.Text_Layout_Factory is

  type Factory is limited interface;
  type Factory_Access is access all Factory'class;

  --! summary: Resolves a layout factory from one text-layout provider.
  --! returns: `null` when the provider does not implement this contract, when
  --! either identity is null, or when the identities disagree.
  function from_provider
    (provider : Guiyom.Text_Layout_Provider.Provider_Access)
  return Factory_Access;

  --! summary: Returns the provider identity implemented by this factory.
  function get_provider_identity (self : Factory)
  return Guiyom.Provider_Identity.Provider_Id is abstract;

  --! summary: Allocates one backend-neutral text layout.
  --! contract: The owning text-layout provider must be acquired.
  --! ownership: On success, the caller owns `layout` through this factory.
  --! failure: On failure, `layout` remains `null`.
  function create_layout
    (self   : in out Factory;
     layout : out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code is abstract;

  --! summary: Finalizes and releases one layout created by this factory.
  --! contract: The owning text-layout provider must remain acquired.
  --! contract: `layout` must have been created by this exact factory.
  --! ownership: On success, `layout` is consumed and set to `null`.
  function destroy_layout
    (self   : in out Factory;
     layout : in out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code is abstract;

end Guiyom.Text_Layout_Factory;
