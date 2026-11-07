-- ============================================================================
-- skia-fontmgr.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
package body Skia.FontMgr is

  procedure c_ref (self : Handle)
  with import, convention => c, external_name => "skiada_fontmgr_ref";

  procedure ref (self : Handle) is
  begin
    if self /= NULL_HANDLE then c_ref (self); end if;
  end ref;

  procedure c_unref (self : Handle)
  with import, convention => c, external_name => "skiada_fontmgr_unref";

  procedure unref (self : Handle) is
  begin
    if self /= NULL_HANDLE then
      c_unref (self);
    end if;
  end unref;


end Skia.FontMgr;
