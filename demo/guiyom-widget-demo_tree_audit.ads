-- ============================================================================
-- guiyom-widget-demo_tree_audit.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom_Demo;

-- Demo-only, opt-in bounded snapshot of the actual constructed Widget tree.
-- It is not a toolkit introspection API or a second layout authority.
package Guiyom.Widget.Demo_Tree_Audit is
  procedure print
    (root : not null Widget_Access;
     pages : Guiyom_Demo.Page_Array);
  -- Actual assembled original-Window RED probe; no replacement publisher.
  -- Main must register its ordinary Session Event_Source before this call.
  -- Bounded native iteration, whole-Window layout and List materialization.
  type Observation_Mode is (Functional_Only, Caller_CPU, Requested_Live,
                            Native_Transitions, Native_Campaign,
                            Transition_CPU, Transition_Retained);
  procedure probe_admission (mode : Observation_Mode := Functional_Only);
  -- Main calls only after its complete ordinary cleanup succeeds. The closed
  -- heap phase has no live Widget census and makes no vendor-global zero claim.
  procedure observations_closed (mode : Observation_Mode);
end Guiyom.Widget.Demo_Tree_Audit;
