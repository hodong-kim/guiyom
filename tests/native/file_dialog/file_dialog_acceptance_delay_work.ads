-- ============================================================================
-- file_dialog_acceptance_delay_work.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Session;

package File_Dialog_Acceptance_Delay_Work is

  procedure occupy_pair
    (session : in out Guiyom.Session.Context;
     span    : Duration);

end File_Dialog_Acceptance_Delay_Work;
