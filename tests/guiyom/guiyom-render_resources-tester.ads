-- ============================================================================
-- guiyom-render_resources-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Render_Resources.Tester is

  function reference_count (reference : Paragraph_Reference) return Natural;

  function reference_count (reference : Image_Reference) return Natural;

  procedure set_reference_count
    (reference : Paragraph_Reference;
     count     : Positive);

  procedure retain_for_test (reference : Paragraph_Reference);

end Guiyom.Render_Resources.Tester;
