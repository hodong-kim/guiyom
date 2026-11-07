-- ============================================================================
-- guiyom-fonts-skia.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Font_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
with Skia.FontMgr;

package Guiyom.Fonts.Skia is

  type Provider_Owner is limited private;

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Font_Provider.Provider_Access;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  -- Borrowed while an acquired Font Provider share keeps the process-wide
  -- target-selected FontMgr alive. Each Text Layout Provider owns its mutable
  -- collection cache and transfers a native manager reference into it.
  function get_font_manager return Standard.Skia.FontMgr.Handle;

  -- Acquires one exact native manager reference under the Font owner boundary.
  -- Returns null when no Font Provider generation is published. The caller
  -- releases this reference with the thin FontMgr.unref operation.
  function acquire_font_manager return Standard.Skia.FontMgr.Handle;

private

  type Provider_Implementation is limited new
    Guiyom.Font_Provider.Provider with record
      lifecycle_state : Guiyom.Provider_Lifecycle.Control;
    end record;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_font_resource_family (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code;

  type Provider_Implementation_Access is access all Provider_Implementation;

  type Provider_Owner is limited record
    provider : Provider_Implementation_Access := null;
  end record;

  function diagnostic_reference_count (owner : Provider_Owner) return Natural;
  function diagnostic_initialization_count (owner : Provider_Owner) return Natural;
  function diagnostic_finalization_count (owner : Provider_Owner) return Natural;
  function diagnostic_has_fault (owner : Provider_Owner) return Boolean;
  function diagnostic_manager_share_count return Natural;
  procedure reset_diagnostics_for_test (owner : in out Provider_Owner);

end Guiyom.Fonts.Skia;
