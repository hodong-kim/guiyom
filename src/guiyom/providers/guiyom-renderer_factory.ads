-- ============================================================================
-- guiyom-renderer_factory.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Graphics_Provider;
with Guiyom.Renderer;

package Guiyom.Renderer_Factory is

  type Factory is limited interface;
  type Factory_Access is access all Factory'class;

  --! summary: Returns the renderer factory implemented by a graphics provider.
  --! returns: `null` when the provider does not implement this contract.
  function from_provider (provider : Guiyom.Graphics_Provider.Provider_Access)
  return Factory_Access;

  --! summary: Allocates and initializes one concrete renderer instance.
  --! contract: The graphics provider must be acquired.
  --! contract: width and height must be positive.
  --! ownership: On success, the caller owns the returned renderer.
  --! failure: On failure, renderer remains `null`.
  function create_renderer
    (self     : in out Factory;
     width    : Integer;
     height   : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code is abstract;

  --! summary: Finalizes and releases one renderer created by this factory.
  --! contract: The graphics provider must be acquired.
  --! contract: renderer must belong to the concrete factory implementation.
  --! ownership: On success, renderer is consumed and set to `null`.
  function destroy_renderer
    (self     : in out Factory;
     renderer : in out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code is abstract;

end Guiyom.Renderer_Factory;
