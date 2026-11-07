-- ============================================================================
-- guiyom-widget-focus.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;

package Guiyom.Widget.Focus is

  subtype Focus_Generation is Interfaces.Unsigned_64;
  NO_GENERATION : constant Focus_Generation := 0;
  INITIAL_GENERATION : constant Focus_Generation := 1;

  -- Scoped traversal policy. Next/Previous wrap from the current focus;
  -- First/Last select the first/last eligible Widget within the scope.
  type Direction is (Next, Previous, First, Last);

  -- The owner contains one Widget retain and must never be copied.
  type Context is tagged limited private;


  -- Synchronously replaces focus and delivers generation-qualified
  -- notifications.
  -- Reentrant replacement supersedes remaining old callbacks. A committed
  -- destination keeps its own delivery hold and is settled even if the old
  -- notification fails. Callers still provide the existing owner serialization.
  procedure request_focus
    (self              : in out Context;
     target            : Guiyom.Widget.Widget_Access;
     indicator_policy  : Guiyom.Widget.Focus_Indicator_Policy :=
       Guiyom.Widget.Show_Indicator;
     expected_boundary : Guiyom.Widget.Widget_Access := null);

  -- Prepare under the exact owner boundary; completion and common settlement
  -- run after the last outer lease is released. Even a failed prepare can leave
  -- exact holds in ticket, which the caller must complete unconditionally.
  -- Structural callers may preserve the admitted old target's activity as
  -- well as its indication; no native activation is inferred by that handoff.
  procedure prepare
    (self              : in out Context;
     target            : Guiyom.Widget.Widget_Access;
     ticket            : in out Guiyom.Widget.Focus_Transition;
     indicator_policy  : Guiyom.Widget.Focus_Indicator_Policy :=
       Guiyom.Widget.Show_Indicator;
     expected_boundary : Guiyom.Widget.Widget_Access := null;
     preserve_activity : Boolean := False);
  procedure prepare_advance
    (self              : in out Context;
     root              : Guiyom.Widget.Widget_Access;
     dir               : Direction;
     ticket            : in out Guiyom.Widget.Focus_Transition;
     expected_boundary : Guiyom.Widget.Widget_Access := null);
  -- Copies the bounded native event value. Preparation changes mandatory
  -- Widget state while preserving the Window's logical
  -- current target and generation across native deactivation/reactivation.
  procedure prepare_native
    (self              : in out Context;
     ev                : not null access constant Guiyom.Events.Event;
     ticket            : in out Guiyom.Widget.Focus_Transition;
     expected_boundary : not null Guiyom.Widget.Widget_Access);

  procedure deliver
    (self   : in out Context;
     ticket : in out Guiyom.Widget.Focus_Transition);

  -- The caller owns expected_boundary. This uses Context's existing hold even
  -- when the current target is Closing; no new Alive-only admission is needed.
  -- exact_target_only excludes descendants for local eligibility retirement.
  function current_is_within_locked
    (self              : Context;
     subtree           : Guiyom.Widget.Widget_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     exact_target_only : Boolean := False)
  return Boolean;

  -- A non-null result is retained and must be released with release_live by
  -- the caller after keyboard routing.
  function get_focused_widget (self : Context)
  return Guiyom.Widget.Widget_Access;

  -- Pure owner-state qualification; caller holds the Focus owner's exact LCBS.
  -- A target identity alone is not sufficient after A -> B -> A replacement.
  function observation_current_locked
    (self : Context; target : Guiyom.Widget.Widget_Access;
     generation : Focus_Generation) return Boolean;

  -- Captures the current target under the owner's existing serialization.
  -- A non-null target is retained and must be released. A legitimately empty
  -- owner returns null with its current nonwrapping generation, so empty ->
  -- focused -> empty does not revive an old observation. Failed target retain
  -- returns null with NO_GENERATION, never a valid empty-owner observation.
  procedure capture_focused_widget
    (self       : Context;
     target     : out Guiyom.Widget.Widget_Access;
     generation : out Focus_Generation);

  -- Traversal stays within root and wraps there, enabling modal focus traps.
  procedure advance_focus
    (self              : in out Context;
     root              : Guiyom.Widget.Widget_Access;
     dir               : Direction;
     expected_boundary : Guiyom.Widget.Widget_Access := null);

  procedure clear
    (self              : in out Context;
     expected_boundary : Guiyom.Widget.Widget_Access := null);

private

  type Context is tagged limited record
    current : Guiyom.Widget.Widget_Access := null;
    generation : Focus_Generation := INITIAL_GENERATION;
    -- Requested indication survives native deactivation of the active mirror.
    indicator_requested : Boolean := False;
  end record;

end Guiyom.Widget.Focus;
