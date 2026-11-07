-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with System;
package body Guiyom.Widget.Layout.Box.Prepared.Tester is
  use type Guiyom.Widget.Label.Prepared.Candidate_Access;
  use type Guiyom.Widget.Hyperlink.Prepared.Candidate_Access;
  use type Guiyom.Widget.Image_Button.Prepared.Candidate_Access;
  use type Guiyom.Widget.Image.Prepared.Candidate_Access;
  use type Guiyom.Widget.Scroll_Bar.Prepared.Candidate_Access;
  use type Guiyom.Widget.Progress_Bar.Prepared.Candidate_Access;
  use type Guiyom.Widget.Switch.Prepared.Candidate_Access;
  use type Guiyom.Widget.Button.Prepared.Candidate_Access;
  use type Guiyom.Widget.Drag_Surface.Prepared.Candidate_Access;
  use type Guiyom.Widget.Frame.Prepared.Candidate_Access;
  use type Guiyom.Widget.Expander.Prepared.Candidate_Access;
  use type Guiyom.Widget.Tab_View.Prepared.Candidate_Access;
  use type Guiyom.Widget.Check_Box.Prepared.Candidate_Access;
  use type Guiyom.Widget.Radio_Button.Prepared.Candidate_Access;
  use type Guiyom.Widget.Combo_Box.Prepared.Candidate_Access;
  use type Guiyom.Widget.Text_Field.Prepared.Candidate_Access;
  use type Guiyom.Widget.Text_Editor.Prepared.Candidate_Access;
  use type Guiyom.Widget.Layout.Grid.Prepared.Candidate_Access;
  use type Guiyom.Widget.Layout.Stack.Prepared.Candidate_Access;
  use type Guiyom.Widget.Split_Pane.Prepared.Candidate_Access;
  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation
  is
    result : Candidate_Observation;
  begin
    if item.release_failed or else
      (item.settlement_started and then not is_settled(item))
    then
      raise Program_Error with "Box Candidate observation after uncertainty";
    end if;
    result.designated_bytes :=
      (Long_Long_Integer(item'Size) + System.Storage_Unit - 1) / System.Storage_Unit;
    result.captured_count := item.count;
    result.parent_holds := (if item.widget = null then 0 else 1);
    for i in 1 .. item.count loop
      if item.children(i).release_failed then
        raise Program_Error with "Box child hold observation after uncertainty";
      end if;
      if item.children(i).widget /= null then
        result.live_slot_holds := result.live_slot_holds + 1;
      end if;
      if item.children(i).box_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).grid_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).stack_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).split_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).frame_box_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).tab_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).tab_box_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).expander_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).expander_box_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).field_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).editor_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).hyperlink_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).image_button_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).image_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).scroll_bar_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).progress_bar_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).switch_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).button_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).drag_surface_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).frame_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).check_box_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).radio_button_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
      if item.children(i).combo_candidate /= null then
        result.live_child_candidates := result.live_child_candidates + 1;
      end if;
    end loop;
    return result;
  end capture_owned_payload_for_test;
  function quarantined_label_slot_for_test
    (item : Candidate; position : Positive) return Boolean is
  begin
    if position not in 1 .. 3 or else item.count /= 3 or else
      not item.settlement_started or else item.widget = null or else
      item.release_attempted or else item.release_failed
    then return False; end if;
    for i in 1 .. item.count loop
      if item.children(i).release_failed then return False; end if;
      if i = position then
        if item.children(i).widget = null or else
          item.children(i).candidate = null or else item.children(i).release_attempted
        then return False; end if;
      elsif item.children(i).widget /= null or else
        item.children(i).candidate /= null or else not item.children(i).release_attempted
      then return False; end if;
    end loop;
    return True;
  end quarantined_label_slot_for_test;
end Guiyom.Widget.Layout.Box.Prepared.Tester;
