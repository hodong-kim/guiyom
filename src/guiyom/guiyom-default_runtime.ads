-- ============================================================================
-- guiyom-default_runtime.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Runtime;

package Guiyom.Default_Runtime is

  type Runtime_Access is access all Guiyom.Runtime.Context;
  type Owner is limited private;

  -- Target-selected compatibility composition used by no-argument Session
  -- initialization. A target may capture one native desktop backend from the
  -- environment for the Owner generation. The visible contract remains
  -- concrete-backend neutral.
  function initialize
    (self          : in out Owner;
     config        : Guiyom.Runtime.Configuration :=
       Guiyom.Runtime.DEFAULT_CONFIGURATION) return Clair.Status.Code;

  function get_runtime (self : in out Owner) return Runtime_Access;

  function finalize (self : in out Owner) return Clair.Status.Code;

  function is_empty (self : Owner) return Boolean;

private

  -- Concrete storage is defined only by the target-selected package body.
  -- Any environment-derived backend choice is stored in that private owner.
  -- Core clients retain this typed opaque owner without importing a backend.
  type Implementation is abstract tagged limited null record;
  type Implementation_Access is access all Implementation'class;

  type Owner is limited record
    implementation : Implementation_Access := null;
  end record;

end Guiyom.Default_Runtime;
