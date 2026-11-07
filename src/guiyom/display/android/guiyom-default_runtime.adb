-- ============================================================================
-- guiyom-default_runtime.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Default_Runtime is

  function initialize
    (self          : in out Owner;
     config        : Guiyom.Runtime.Configuration :=
       Guiyom.Runtime.DEFAULT_CONFIGURATION) return Clair.Status.Code
  is
    pragma unreferenced (self, config);
  begin
    -- Android does not yet implement the Display Provider/Factory contract.
    return Clair.Status.INVALID_STATE;
  end initialize;

  function get_runtime (self : in out Owner) return Runtime_Access
  is
    pragma unreferenced (self);
  begin
    return null;
  end get_runtime;

  function finalize (self : in out Owner) return Clair.Status.Code
  is
    pragma unreferenced (self);
  begin
    return Clair.Status.OK;
  end finalize;

  function is_empty (self : Owner) return Boolean
  is
    pragma unreferenced (self);
  begin
    return True;
  end is_empty;

end Guiyom.Default_Runtime;
