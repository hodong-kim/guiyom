-- ============================================================================
-- guiyom-renderer_factory.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Renderer_Factory is

  use type Guiyom.Graphics_Provider.Provider_Access;

  function from_provider (provider : Guiyom.Graphics_Provider.Provider_Access)
  return Factory_Access is
  begin
    if provider = null or else
       not (provider.all in Factory'class)
    then
      return null;
    end if;

    return Factory_Access(provider);
  end from_provider;

end Guiyom.Renderer_Factory;
