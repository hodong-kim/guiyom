-- ============================================================================
-- guiyom-protocol-clipboard.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Unicode.UTF8;

package body Guiyom.Protocol.Clipboard is

  use type Clair.Status.Code;

  procedure free_text is new Ada.Unchecked_Deallocation
    (object => String,
     name   => Text_Access);

  function is_text_size_supported (text : String) return Boolean is
  begin
    return text'length <= MAX_TEXT_BYTES;
  end is_text_size_supported;

  function is_valid_text (text : String) return Boolean is
  begin
    return Clair.Unicode.UTF8.validate (text) = Clair.Status.OK;
  end is_valid_text;

  function copy_text (text : String) return Text_Access is
  begin
    if not is_text_size_supported (text) then
      raise Constraint_Error with
        "Guiyom.Protocol.Clipboard: text exceeds the bounded transfer limit";
    end if;

    return new String'(text);
  end copy_text;

  procedure release_text (text : in out Text_Access) is
  begin
    if text /= null then
      free_text (text);
    end if;
  end release_text;

  procedure clear (work : in out Work_Item) is
  begin
    release_text (work.text);
    work.kind       := No_Work;
    work.id := NO_REQUEST_ID;
  end clear;

  procedure clear (item : in out Completion) is
  begin
    release_text (item.text);
    item.id := NO_REQUEST_ID;
    item.result     := Completion_External_Failure;
  end clear;

end Guiyom.Protocol.Clipboard;
