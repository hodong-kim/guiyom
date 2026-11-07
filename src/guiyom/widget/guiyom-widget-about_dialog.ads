-- ============================================================================
-- guiyom-widget-about_dialog.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Window;
with Guiyom.Session;

package Guiyom.Widget.About_Dialog is

  Unsupported_Fixed_Size : exception;

  --! Creates and shows one About Window in the explicit Session.
  --! Transient relationship and Session-scoped modality are independent.
  --! Close/native-close use the common Window dismissal policy; Hide preserves
  --! the current License page, scroll and logical focus for explicit reopen.
  --! The returned Handle is non-owning; the Session registry owns the Window.
  --! Close initially owns keyboard focus without a visible keyboard ring.
  --! A keyboard-origin caller may opt in to initial indication. Later keyboard
  --! navigation/activation follows the Window focus policy unchanged.
  --! An empty application name is invalid. Empty optional values omit rows.
  --! website_text and website_uri must either both be empty or both be present.
  --! Fixed-size native Window capability is required; unsupported admission
  --! raises Unsupported_Fixed_Size and retires the unfinished Window.
  --! A Website click queues one bounded, Session-owned Desktop handoff.
  --! It never requires a caller-owned Clair Event Loop or browser callback.
  function create
    (context          : Guiyom.Session.Context_Access;
     application_name : String;
     transient_for    : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
     modal            : Boolean := True;
     logo_path        : String := "";
     version          : String := "";
     description      : String := "";
     copyright_notice : String := "";
     license_text     : String := "";
     website_text     : String := "";
     website_uri      : String := "";
     dismissal_policy : Guiyom.Widget.Window.Dismissal_Policy :=
                          Guiyom.Widget.Window.Destroy_On_Close;
     show_initial_focus_indicator : Boolean := False)
  return Guiyom.Widget.Window.Handle;

end Guiyom.Widget.About_Dialog;
