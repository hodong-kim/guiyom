-- ============================================================================
-- guiyom-widget-scroll_bar-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package Guiyom.Widget.Scroll_Bar.Tester is

  type Commit_Interaction is (Arrow_Interaction, Drag_Interaction, Repeat_Interaction);
  type Commit_Mutation is (Keep_Current, Retire_Claim, Change_Allocation, Hold_Boundary);

  -- Establish a real pointer press, capture the same inputs as production,
  -- change only the selected qualification, then invoke its exact commit helper.
  procedure exercise_conditional_commit_for_test
    (self : in out Object'class;
     interaction : Commit_Interaction;
     mutation : Commit_Mutation;
     accepted : out Boolean;
     claim_current : out Boolean;
     before, after : out Guiyom.Coord);

  procedure set_repeat_deadline_offset_for_test
    (self   : in out Object'class;
     offset : Duration);

  function schedule_repeat_deadline_for_test
    (self   : in out Object'class;
     offset : Duration) return Boolean;

  procedure capture_repeat_state_for_test
    (self          : in out Object'class;
     active        : out Boolean;
     pointer_valid : out Boolean);

  procedure arm_leading_arrow_repeat_for_test
    (self          : in out Object'class;
     pointer_major : Guiyom.Coord;
     pointer_minor : Guiyom.Coord);

  function initial_repeat_delay_for_test return Duration;

  function repeat_interval_for_test return Duration;

end Guiyom.Widget.Scroll_Bar.Tester;
