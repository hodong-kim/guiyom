-- ============================================================================
-- guiyom-display-windows-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Text_IO;
with Interfaces.C;
with System;

package body Guiyom.Display.Windows.Tester is

  use type Interfaces.C.int;
  use type Interfaces.C.unsigned_long;

  subtype DWORD is Interfaces.C.unsigned_long;
  subtype HWND is System.Address;
  type UTF16_Array is array (Natural range <>) of Interfaces.C.unsigned_short
    with Convention => C;
  STATIC_CLASS : aliased constant UTF16_Array :=
    [16#0053#, 16#0054#, 16#0041#, 16#0054#, 16#0049#, 16#0043#, 0];
  EMPTY_TITLE : aliased constant UTF16_Array := [0 => 0];
  GWLP_HWNDPARENT : constant Interfaces.C.int := -8;
  WS_OVERLAPPEDWINDOW : constant DWORD := 16#00CF0000#;

  function create_window_ex
    (ex_style : DWORD;
     class_name, window_name : System.Address;
     style : DWORD;
     x, y, width, height : Interfaces.C.int;
     parent, menu, instance, parameter : System.Address) return HWND
    with Import, Convention => Stdcall, External_Name => "CreateWindowExW";
  function destroy_window (window : HWND) return Interfaces.C.int
    with Import, Convention => Stdcall, External_Name => "DestroyWindow";
  function get_module_handle (name : System.Address) return System.Address
    with Import, Convention => Stdcall, External_Name => "GetModuleHandleW";
  function get_window_long_ptr
    (window : HWND; index : Interfaces.C.int) return System.Address
    with Import, Convention => Stdcall, External_Name => "GetWindowLongPtrW";
  procedure set_last_error (error : DWORD)
    with Import, Convention => Stdcall, External_Name => "SetLastError";
  function get_last_error return DWORD
    with Import, Convention => Stdcall, External_Name => "GetLastError";

  procedure verify_native_owner_transitions is
    target, parent_a, parent_b : HWND := System.NULL_ADDRESS;
    retired_target, retired_owner : HWND := System.NULL_ADDRESS;
    target_destroy_attempted : Boolean := False;
    parent_a_destroy_attempted : Boolean := False;
    parent_b_destroy_attempted : Boolean := False;
    cleanup_attempted : Boolean := False;
    instance : constant System.Address := get_module_handle (System.NULL_ADDRESS);

    function create_test_window return HWND is
      result : constant HWND := create_window_ex
        (0, STATIC_CLASS'Address, EMPTY_TITLE'Address, WS_OVERLAPPEDWINDOW,
         0, 0, 64, 64, System.NULL_ADDRESS, System.NULL_ADDRESS,
         instance, System.NULL_ADDRESS);
    begin
      if result = System.NULL_ADDRESS then
        raise Program_Error with "Native owner fixture CreateWindowExW failed";
      end if;
      return result;
    end create_test_window;

    procedure assert_owner (expected : HWND) is
      actual : System.Address;
      error : DWORD;
    begin
      set_last_error (0);
      actual := get_window_long_ptr (target, GWLP_HWNDPARENT);
      error := get_last_error;
      if (actual = System.NULL_ADDRESS and then error /= 0) or else
         actual /= expected
      then
        raise Program_Error with "Native owner fixture owner readback mismatch";
      end if;
    end assert_owner;

    procedure apply_and_verify (desired : HWND) is
    begin
      -- A successful zero-valued owner read must not inherit stale last error.
      set_last_error (1400);
      update_native_transient_owner (target, desired);
      assert_owner (desired);
    end apply_and_verify;

    procedure require_invalid_target (invalid : HWND) is
      rejected : Boolean := False;
    begin
      begin
        update_native_transient_owner (invalid, System.NULL_ADDRESS);
      exception
        when Native_Window_Error => rejected := True;
      end;
      if not rejected then
        raise Program_Error with "Native owner fixture accepted invalid target";
      end if;
    end require_invalid_target;

    procedure report_cleanup_failure (message : String) is
    begin
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error, "Native owner fixture cleanup: " & message);
    exception
      -- Diagnostics must never replace the original test/cleanup exception.
      when others => null;
    end report_cleanup_failure;

    procedure destroy_once
      (window : in out HWND; attempted : in out Boolean) is
    begin
      if window = System.NULL_ADDRESS then
        return;
      end if;
      if attempted then
        raise Program_Error with
          "Native owner fixture retains HWND after earlier destroy attempt";
      end if;
      attempted := True;
      if destroy_window (window) = 0 then
        raise Program_Error with "Native owner fixture DestroyWindow failed";
      end if;
      window := System.NULL_ADDRESS;
    end destroy_once;

    procedure cleanup is
      first_failure : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;

      procedure destroy_one
        (window : in out HWND; attempted : in out Boolean) is
      begin
        destroy_once (window, attempted);
      exception
        when failure : others =>
          report_cleanup_failure (Ada.Exceptions.Exception_Information (failure));
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_failure, failure);
            failed := True;
          end if;
      end destroy_one;
    begin
      if cleanup_attempted then
        return;
      end if;
      cleanup_attempted := True;
      destroy_one (target, target_destroy_attempted);
      if target = System.NULL_ADDRESS then
        destroy_one (parent_a, parent_a_destroy_attempted);
        destroy_one (parent_b, parent_b_destroy_attempted);
      else
        -- A failed destroy leaves target ownership uncertain. Do not destroy
        -- either potential owner and implicitly destroy/recycle that HWND.
        report_cleanup_failure
          ("target retained; potential owner HWNDs retained without retry");
      end if;
      if failed then
        Ada.Exceptions.Reraise_Occurrence (first_failure);
      end if;
    end cleanup;
  begin
    if instance = System.NULL_ADDRESS then
      raise Program_Error with "Native owner fixture GetModuleHandleW failed";
    end if;
    target := create_test_window;
    parent_a := create_test_window;
    parent_b := create_test_window;

    assert_owner (System.NULL_ADDRESS);
    apply_and_verify (System.NULL_ADDRESS);
    apply_and_verify (System.NULL_ADDRESS);
    apply_and_verify (parent_a);
    apply_and_verify (parent_a);
    apply_and_verify (parent_b);
    apply_and_verify (System.NULL_ADDRESS);
    apply_and_verify (System.NULL_ADDRESS);
    require_invalid_target (System.NULL_ADDRESS);

    -- Exercise the real setter's error path, not only the owner-read path.
    -- The live target is detached, so destroying this former owner is safe.
    retired_owner := parent_b;
    destroy_once (parent_b, parent_b_destroy_attempted);
    declare
      rejected : Boolean := False;
    begin
      begin
        update_native_transient_owner (target, retired_owner);
      exception
        when Native_Window_Error => rejected := True;
      end;
      if not rejected then
        raise Program_Error with "Native owner fixture accepted destroyed owner";
      end if;
      assert_owner (System.NULL_ADDRESS);
    end;

    retired_target := target;
    destroy_once (target, target_destroy_attempted);
    -- No intervening window creation can recycle this retired handle.
    require_invalid_target (retired_target);
    cleanup;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        -- Cleanup is one-shot and reports secondary failures without replacing
        -- the transition failure or retrying uncertain HWND destruction.
        begin
          cleanup;
        exception
          when secondary : others =>
            report_cleanup_failure
              ("preserving primary exception after " &
               Ada.Exceptions.Exception_Information (secondary));
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end verify_native_owner_transitions;

end Guiyom.Display.Windows.Tester;
