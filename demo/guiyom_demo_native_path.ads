-- ============================================================================
-- guiyom_demo_native_path.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.File_Dialog;

package Guiyom_Demo_Native_Path is

  function current_directory return Guiyom.Widget.File_Dialog.Native_Path;

  -- Capture the executable-adjacent demo directory once during app startup.
  -- This does not change the process working directory or search for assets.
  function asset_directory return Guiyom.Widget.File_Dialog.Native_Path;

  -- Images accept POSIX path bytes or a Windows UTF-8 filename. Text documents
  -- continue to use the exact native path representation above.
  function asset_file_name
    (directory : Guiyom.Widget.File_Dialog.Native_Path;
     name      : String)
  return String;

end Guiyom_Demo_Native_Path;
