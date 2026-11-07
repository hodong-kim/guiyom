-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;

package body Guiyom.Protected_Storage is
  procedure free_control is new Ada.Unchecked_Deallocation
    (Control_Type, Control_Access);

  function create_control return Control_Type is
  begin
    return result : Control_Type do
      -- Reviewed protected actuals are initialized by default construction.
      pragma Warnings (Off, result);
      null;
    end return;
  end create_control;

  procedure acquire (self : in out Owner) is
  begin
    if self.value = null then
      self.value := new Control_Type'(create_control);
    end if;
  end acquire;

  procedure release (self : in out Owner) is
  begin
    free_control (self.value);
  end release;

  overriding procedure Finalize (self : in out Owner) is
  begin
    release (self);
  end Finalize;
end Guiyom.Protected_Storage;
