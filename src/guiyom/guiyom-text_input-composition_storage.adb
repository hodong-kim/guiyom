-- ============================================================================
-- guiyom-text_input-composition_storage.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with System.Atomic_Operations.Exchange;

package body Guiyom.Text_Input.Composition_Storage is
  package Ref_Ops is new System.Atomic_Operations.Exchange
    (Atomic_Type => Reference_Count);
  procedure free is new Ada.Unchecked_Deallocation (State, State_Access);

  function retain (value : State_Access) return Boolean
  is
    prior : aliased Reference_Count;
  begin
    if value = null then
      return True;
    end if;
    loop
      prior := value.reference_count;
      if prior = 0 then
        raise Program_Error with
          "Composition_Storage: retain of released composition";
      elsif prior = Reference_Count'Last then
        return False;
      end if;
      exit when Ref_Ops.atomic_compare_and_exchange
        (value.reference_count, prior, prior + 1);
    end loop;
    return True;
  end retain;

  procedure release (value : State_Access)
  is
    owned : State_Access := value;
    prior : aliased Reference_Count;
  begin
    if owned = null then
      return;
    end if;
    loop
      prior := owned.reference_count;
      if prior = 0 then
        raise Program_Error with
          "Composition_Storage: release without composition retain";
      end if;
      exit when Ref_Ops.atomic_compare_and_exchange
        (owned.reference_count, prior, prior - 1);
    end loop;
    if prior = 1 then
      free (owned);
    end if;
  end release;
end Guiyom.Text_Input.Composition_Storage;
