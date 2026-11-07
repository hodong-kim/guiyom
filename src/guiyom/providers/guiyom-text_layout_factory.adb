-- ============================================================================
-- guiyom-text_layout_factory.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Text_Layout_Factory is

  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Text_Layout_Provider.Provider_Access;

  function from_provider
    (provider : Guiyom.Text_Layout_Provider.Provider_Access)
  return Factory_Access
  is
    resolved_factory  : Factory_Access;
    provider_identity : Guiyom.Provider_Identity.Provider_Id;
    factory_identity  : Guiyom.Provider_Identity.Provider_Id;
  begin
    if provider = null or else not (provider.all in Factory'class) then
      return null;
    end if;

    resolved_factory  := Factory_Access(provider);
    provider_identity := Guiyom.Text_Layout_Provider.get_identity
      (provider.all);
    factory_identity := get_provider_identity (resolved_factory.all);

    if Guiyom.Provider_Identity.is_null (provider_identity) or else
       Guiyom.Provider_Identity.is_null (factory_identity) or else
       provider_identity /= factory_identity
    then
      return null;
    end if;

    return resolved_factory;
  end from_provider;

end Guiyom.Text_Layout_Factory;
