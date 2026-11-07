-- ============================================================================
-- guiyom-display_factory.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Display;
with Guiyom.Display_Provider;

package Guiyom.Display_Factory is

  type Factory is limited interface;
  type Factory_Access is access all Factory'class;

  type Instance_Access is access all Guiyom.Display.Context'class;

  type Terminal_Failure_Policy is (Reconnect, Retire_Only);

  -- Immutable for the acquired Provider lifetime and all its instances.
  -- This internal owner policy is independent of release success/retryability.
  -- Runtime pins the Factory, including after instance storage is consumed.
  -- The query performs no allocation, locking, callbacks, or native work.
  function get_terminal_failure_policy (self : Factory)
  return Terminal_Failure_Policy is abstract;

  type Release_Preparation_Outcome is
    (Release_Prepared,
     Release_Retryable,
     Release_Outcome_Unknown);

  -- `Release_Retryable` guarantees that instance storage remains owned and
  -- repeating preparation is safe.  `Release_Outcome_Unknown` is terminal and
  -- must never be retried.

  type Storage_Release_Outcome is
    (Storage_Consumed,
     Storage_Retained,
     Storage_Outcome_Unknown);

  -- `Storage_Retained` guarantees that no storage ownership was transferred
  -- and repeating release is safe.  `Storage_Outcome_Unknown` is terminal and
  -- must never be retried or dereferenced.

  --! summary: Returns the instance factory implemented by a display provider.
  --! returns: `null` when the provider does not implement this contract.
  function from_provider (provider : Guiyom.Display_Provider.Provider_Access)
  return Factory_Access;

  --! summary: Allocates one display-system instance.
  --! contract: The provider must be acquired. Internal transport is bound by
  --!   the owning Session before backend startup.
  --! ownership: On success, the caller owns the returned instance.
  function create_instance
    (self     : in out Factory;
     instance : out Instance_Access)
  return Clair.Status.Code is abstract;

  --! summary: Quiesces an instance and captures its final live diagnostics.
  --! contract: Concrete factories validate ownership before calling the shared
  --!   bounded shutdown-and-capture helper. This is the sole release-preparation
  --!   authority: callers must not speculatively shut down the instance first.
  --!   Each shared-helper invocation attempts shutdown once; a further attempt
  --!   is permitted only after an explicit Release_Retryable outcome. Unknown
  --!   outcomes retain ownership for containment, not another cleanup attempt.
  --! ownership: This operation never consumes instance storage.
  function prepare_instance_release
    (self        : in out Factory;
     instance    : Instance_Access;
     diagnostics : out Guiyom.Display.Release_Diagnostic_Snapshot;
     outcome     : out Release_Preparation_Outcome)
  return Clair.Status.Code is abstract;

  --! summary: Consumes storage after successful release preparation.
  --! contract: The caller has durably copied release diagnostics.
  function release_instance_storage
    (self     : in out Factory;
     instance : in out Instance_Access;
     outcome  : out Storage_Release_Outcome)
  return Clair.Status.Code is abstract;

  --! summary: Attempts shutdown once and captures before storage free.
  --! contract: `instance` remains live for the duration of this procedure.
  --! failure: A shutdown exception reports Release_Outcome_Unknown without retry.
  procedure shutdown_and_capture
    (instance    : Instance_Access;
     diagnostics : out Guiyom.Display.Release_Diagnostic_Snapshot;
     outcome     : out Release_Preparation_Outcome);

end Guiyom.Display_Factory;
