-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Guiyom.Widget.Menu_Item_View.Prepared.Tester;
package body Guiyom.Widget.Menu_View.Prepared.Tester is
  use type Guiyom.Widget.Menu_Item_View.Prepared.Candidate_Access;
  use type Guiyom.Widget.Layout.Box.Box_Access;
  function capture_owned_payload_for_test (item : Candidate)
    return Candidate_Observation
  is
    result : Candidate_Observation;
  begin
    if item.release_failed or else item.column_release_failed or else
      (item.settlement_started and then not is_settled(item))
    then raise Program_Error with "Menu View observation requires certain known ownership"; end if;
    result.designated_bytes:=Long_Long_Integer((item'Size+System.Storage_Unit-1)/System.Storage_Unit);
    result.row_slot_bytes:=Long_Long_Integer((Row_Slot'Size+System.Storage_Unit-1)/System.Storage_Unit);
    result.row_count:=item.count;
    result.row_length:=Natural(item.rows.Length);
    result.row_capacity:=Natural(item.rows.Capacity);
    result.view_holds:=(if item.widget=null then 0 else 1);
    result.column_holds:=(if item.column=null then 0 else 1);
    for i in 1 .. item.count loop
      declare
        ref : constant Row_Vectors.Constant_Reference_Type:=item.rows.Constant_Reference(i);
        slot : Row_Slot renames ref.Element.all;
      begin
        if slot.release_failed then
          raise Program_Error with "Menu row observation refuses uncertain cleanup";
        end if;
        if slot.widget/=null then result.row_holds:=result.row_holds+1;end if;
        if slot.candidate/=null then
          result.live_item_candidates:=result.live_item_candidates+1;
          declare
            child : constant Guiyom.Widget.Menu_Item_View.Prepared.Tester.Candidate_Observation :=
              Guiyom.Widget.Menu_Item_View.Prepared.Tester.capture_owned_payload_for_test(slot.candidate.all);
          begin
            result.live_label_candidates:=result.live_label_candidates+child.live_label_candidates;
          end;
        end if;
      end;
    end loop;
    return result;
  end capture_owned_payload_for_test;
end Guiyom.Widget.Menu_View.Prepared.Tester;
