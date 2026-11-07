-- ============================================================================
-- guiyom-text_layout-reference_provider.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Provider_Identity;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout_Factory;

package Guiyom.Text_Layout.Reference_Provider is

  type Diagnostic_Snapshot is record
    create_attempts : Natural := 0;
    create_successes : Natural := 0;
    destroy_successes : Natural := 0;
    destroy_attempts : Natural := 0;
    predestructive_destroy_failures : Natural := 0;
    consumed_destroy_failures : Natural := 0;
    release_attempts : Natural := 0;
    compute_attempts : Natural := 0;
    compute_successes : Natural := 0;
    paragraph_resource_creates : Natural := 0;
    paragraph_resource_releases : Natural := 0;
    live_layouts : Natural := 0;
    peak_live_layouts : Natural := 0;
    live_paragraph_resources : Natural := 0;
    peak_paragraph_resources : Natural := 0;
    provider_references : Natural := 0;
  end record;

  function get_provider return Guiyom.Text_Layout_Provider.Provider_Access;
  function get_factory return Guiyom.Text_Layout_Factory.Factory_Access;
  function font_resource_family
    return Guiyom.Provider_Identity.Resource_Family_Id;
  function text_resource_family
    return Guiyom.Provider_Identity.Resource_Family_Id;

  type Observed_Operation is
    (Create_Operation, Compute_Operation, Destroy_Operation,
     Paragraph_Release_Operation, Range_Operation);
  type Operation_Observer is access procedure (operation : Observed_Operation);
  -- Borrowed callback; caller must clear it before its environment ends.
  -- Invoked outside fixture protected objects and never retried by the fixture.
  procedure set_operation_observer (observer : Operation_Observer);

  procedure reset_diagnostics;
  procedure fail_create_on (attempt : Natural; out_of_memory : Boolean := False);
  procedure fail_release_on (attempt : Natural; raise_storage : Boolean := False);
  procedure fail_compute_on (attempt : Natural);
  procedure fail_destroy_on
    (attempt        : Natural;
     raise_storage  : Boolean := False;
     consume_layout : Boolean := False);
  procedure set_emit_paragraph_resources (enabled : Boolean);
  -- Bounded duplicate range boxes exercise consumer budgets; configure while idle.
  procedure set_range_box_count (count : Positive);
  -- Deterministic unequal heights for semantic navigation; configure only idle.
  procedure set_content_line_heights (enabled : Boolean);
  -- Opt-in deterministic wrapping for staged Form layout tests.
  procedure set_width_sensitive_layout (enabled : Boolean);
  type Content_Geometry is
    (Ordinary, Zero_Width_Middle, Negative_Caret, Negative_Ink,
     Exact_Coord_Sum, Overflowing_Coord_Sum, Alternating_Cell_Width,
     Invalid_Cell_Width,
     Invalid_Range_Width, Invalid_Range_Edge);
  -- Fixture paragraphs start with a/b/c. Only b has exceptional geometry,
  -- except Coord-sum modes where a contributes Coord'Last - 1. Configure
  -- while idle; each computed Layout keeps its own immutable mode snapshot.
  -- Alternating_Cell_Width gives b zero width on even compute attempts.
  procedure set_content_geometry
    (mode      : Content_Geometry;
     direction : Text_Direction := Left_To_Right);
  procedure set_factory_identity_compatible (compatible : Boolean);
  function diagnostics return Diagnostic_Snapshot;

end Guiyom.Text_Layout.Reference_Provider;
