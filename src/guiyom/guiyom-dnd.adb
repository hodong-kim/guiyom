-- ============================================================================
-- guiyom-dnd.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Unicode.UTF8;

package body Guiyom.DnD is

  use type Clair.Status.Code;

  function make_text_offer (text : String) return Offer
  is
    result : Offer := EMPTY_OFFER;
  begin
    if text'length > MAX_INLINE_UTF8_BYTES then
      raise Constraint_Error with
        "Guiyom.DnD: inline UTF-8 payload exceeds configured bound";
    end if;

    if Clair.Unicode.UTF8.validate (text) /= Clair.Status.OK then
      raise Constraint_Error with
        "Guiyom.DnD: inline text must be well-formed UTF-8";
    end if;

    result.present := True;
    result.length  := text'length;
    if text'length /= 0 then
      result.data (1 .. text'length) := text;
    end if;
    return result;
  end make_text_offer;

  function is_present (value : Offer) return Boolean is
  begin
    return value.present;
  end is_present;

  function is_valid (value : Offer) return Boolean is
  begin
    if not value.present then
      return value.length = 0;
    end if;

    return Clair.Unicode.UTF8.validate (text (value)) = Clair.Status.OK;
  end is_valid;

  function text (value : Offer) return String is
  begin
    if not value.present or else value.length = 0 then
      return "";
    end if;

    return value.data (1 .. value.length);
  end text;

end Guiyom.DnD;
