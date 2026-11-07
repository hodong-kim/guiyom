-- ============================================================================
-- guiyom-renderer-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Renderer_Factory;

package Guiyom.Renderer.Tester is

  -----------------------------------------------------------------------------
  -- Exposes internal state manipulation exclusively for white-box testing.
  -- This package MUST NOT be included in production builds.
  -----------------------------------------------------------------------------
  -- Conditional capacity-fixture observation only: sole Session producer,
  -- all prior submits returned, no concurrent lifecycle/control mutation.
  -- No lock is retained and no worker/slot/wakeup state is changed.
  function capacity_probe_worker_is_quiet_for_test
    (self : in out Context) return Boolean;

  procedure trigger_shutdown (self : in out Context);

  function has_worker (self : Context) return Boolean;

  function worker_start_count (self : Context) return Natural;

  function worker_stop_count (self : Context) return Natural;

  procedure advance_target_generation_for_test (self : in out Object'class);

  procedure invalidate_target_generation_for_test (self : in out Object'class);

  type Fault_Factory is limited new Guiyom.Renderer_Factory.Factory
    with private;

  type Fault_Snapshot is record
    create_attempt_count  : Natural := 0;
    destroy_attempt_count : Natural := 0;
    destroy_count         : Natural := 0;
    live_renderer_count   : Natural := 0;
    resize_attempt_count : Natural := 0;
    begin_frame_count    : Natural := 0;
    last_create_width    : Integer := 0;
    last_create_height   : Integer := 0;
    last_resize_width    : Integer := 0;
    last_resize_height   : Integer := 0;
  end record;

  function factory_access (self : aliased in out Fault_Factory)
     return Guiyom.Renderer_Factory.Factory_Access;

  procedure fail_next_create (self : in out Fault_Factory);
  procedure fail_next_partial_create (self : in out Fault_Factory);
  procedure fail_next_destroy (self : in out Fault_Factory);
  procedure fail_destroy_after
    (self : in out Fault_Factory; successful_attempts : Natural);
  procedure fail_next_resize (self : in out Fault_Factory);
  procedure fail_next_begin_frame (self : in out Fault_Factory);
  -- Enables test paragraph support and fails one plain/selected draw.
  procedure fail_next_paragraph_draw (self : in out Fault_Factory);

  function capture_fault_snapshot (self : Fault_Factory) return Fault_Snapshot;

private

  type Fault_Factory_Access is access all Fault_Factory;

  type Fault_Factory is limited new Guiyom.Renderer_Factory.Factory with record
    create_failure_pending      : Boolean := False;
    partial_create_failure_pending : Boolean := False;
    destroy_failure_pending     : Boolean := False;
    destroy_successes_before_failure : Natural := 0;
    resize_failure_pending      : Boolean := False;
    begin_frame_failure_pending : Boolean := False;
    paragraph_draw_failure_pending : Boolean := False;
    paragraph_drawing_enabled : Boolean := False;
    create_attempt_count        : Natural := 0;
    destroy_attempt_count       : Natural := 0;
    destroy_count               : Natural := 0;
    live_renderer_count         : Natural := 0;
    resize_attempt_count        : Natural := 0;
    begin_frame_count           : Natural := 0;
    last_create_width           : Integer := 0;
    last_create_height          : Integer := 0;
    last_resize_width           : Integer := 0;
    last_resize_height          : Integer := 0;
  end record;

  overriding function create_renderer
    (self     : in out Fault_Factory;
     width    : Integer;
     height   : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
     return Clair.Status.Code;

  overriding function destroy_renderer
    (self     : in out Fault_Factory;
     renderer : in out Guiyom.Renderer.Renderer_Access)
     return Clair.Status.Code;

end Guiyom.Renderer.Tester;
