-- ============================================================================
-- guiyom-render_resources-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Render_Resources.Tester is

  function reference_count (reference : Paragraph_Reference) return Natural
  is
    result : Natural;
  begin
    if reference.control = null then
      return 0;
    end if;

    reference.control.mutex.lock;
    begin
      result := reference.control.reference_count;
    exception
      when others =>
        reference.control.mutex.unlock;
        raise;
    end;
    reference.control.mutex.unlock;
    return result;
  end reference_count;

  function reference_count (reference : Image_Reference) return Natural
  is
    result : Natural;
  begin
    if reference.control = null then
      return 0;
    end if;

    reference.control.mutex.lock;
    begin
      result := reference.control.reference_count;
    exception
      when others =>
        reference.control.mutex.unlock;
        raise;
    end;
    reference.control.mutex.unlock;
    return result;
  end reference_count;

  procedure set_reference_count
    (reference : Paragraph_Reference;
     count     : Positive) is
  begin
    if reference.control = null then
      raise Program_Error with
        "Guiyom.Render_Resources.Tester: empty paragraph reference";
    end if;

    reference.control.mutex.lock;
    begin
      if reference.control.state /= Live then
        raise Program_Error with
          "Guiyom.Render_Resources.Tester: dead paragraph reference";
      end if;

      reference.control.reference_count := count;
    exception
      when others =>
        reference.control.mutex.unlock;
        raise;
    end;
    reference.control.mutex.unlock;
  end set_reference_count;

  procedure retain_for_test (reference : Paragraph_Reference) is
  begin
    retain_control (reference.control);
  end retain_for_test;

end Guiyom.Render_Resources.Tester;
