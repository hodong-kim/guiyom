-- ============================================================================
-- guiyom-protocol-widget_initialization.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Protocol.Widget_Initialization is

  -- Single-attempt initialization protocol for derived Widget state.
  --
  -- This package owns no Widget state and acquires no locks.  A caller using
  -- these operations for published state must hold the owner's effective LCBS
  -- boundary.  An unpublished instance may instead rely on exclusive owner
  -- access during construction.
  --
  -- Failed is terminal.  A failed initialization attempt must be finalized or
  -- destroyed rather than retried on the same instance.
  type State is
    (Uninitialized,
     Initializing,
     Initialized,
     Failed);

  procedure begin_initialize_locked (initialization : in out State);

  procedure commit_initialize_locked (initialization : in out State);

  procedure fail_initialize_locked (initialization : in out State);

  procedure require_initialized_locked (initialization : State);

end Guiyom.Protocol.Widget_Initialization;
