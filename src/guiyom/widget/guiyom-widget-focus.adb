-- ============================================================================
-- guiyom-widget-focus.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;

package body Guiyom.Widget.Focus is


  use type Focus_Generation;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  function next_focus_generation (current : Focus_Generation)
  return Focus_Generation is
  begin
    if current = Focus_Generation'last then
      raise Program_Error with
        "Guiyom.Widget.Focus: focus generation exhausted";
    end if;

    return current + 1;
  end next_focus_generation;

  procedure prepare
    (self              : in out Context;
     target            : Guiyom.Widget.Widget_Access;
     ticket            : in out Guiyom.Widget.Focus_Transition;
     indicator_policy  : Guiyom.Widget.Focus_Indicator_Policy :=
       Guiyom.Widget.Show_Indicator;
     expected_boundary : Guiyom.Widget.Widget_Access := null;
     preserve_activity : Boolean := False)
  is
    next_generation : Focus_Generation;
    old_token : Guiyom.Widget.Lock_Token;
    new_token : Guiyom.Widget.Lock_Token;
    old_locked : Boolean := False;
    new_locked : Boolean := False;
    old_alive : Boolean := False;
    destination_active : Boolean := True;
    published : Boolean := False;
    old : constant Guiyom.Widget.Widget_Access := self.current;
    boundary : Guiyom.Widget.Widget_Access := expected_boundary;
    resolved_indicator : constant Boolean :=
      (case indicator_policy is
         when Guiyom.Widget.Show_Indicator => True,
         when Guiyom.Widget.Hide_Indicator => False,
         when Guiyom.Widget.Preserve_Current_Indicator =>
           self.current /= null and then self.indicator_requested);

    procedure unlock is
    begin
      if new_locked then
        new_locked := False;
        Guiyom.Widget.release (new_token);
      end if;
      if old_locked then
        old_locked := False;
        Guiyom.Widget.release (old_token);
      end if;
    end unlock;
  begin
    if ticket.root /= null or else ticket.old_focus /= null or else
       ticket.destination /= null or else ticket.candidate /= null or else
       ticket.native_event.kind /= Guiyom.Events.None or else ticket.committed
    then
      raise Program_Error with
        "Guiyom.Widget.Focus: nonempty transition carrier";
    end if;
    ticket.failures := (others => <>);
    ticket.failures_reported := False;
    if self.current = target then
      if target = null then
        return;
      end if;
      if boundary = null then
        Guiyom.Widget.try_acquire (target.all, new_token, new_locked);
      else
        Guiyom.Widget.try_acquire_on_boundary
          (target.all, boundary, new_token, new_locked);
      end if;
      if not new_locked then
        return;
      end if;
      if target.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        unlock;
        return;
      end if;
      boundary := new_token.target;
      if not Guiyom.Widget.retain_live (target) then
        unlock;
        return;
      end if;
      ticket.destination := target;
      if not Guiyom.Widget.retain_live (boundary) then
        unlock;
        return;
      end if;
      ticket.root                := boundary;
      self.indicator_requested := resolved_indicator;
      ticket.new_effects.repaint := target.focus_visible /=
        (target.is_focused and then resolved_indicator);
      target.focus_visible := target.is_focused and then resolved_indicator;
      unlock;
      return;
    end if;
    next_generation :=
      (if target = null and then self.generation = Focus_Generation'Last
       then self.generation else next_focus_generation (self.generation));
    if old /= null then
      if boundary = null then
        -- Context owns this hold even after logical destruction. Observe
        -- its physical boundary; Alive admission would strand retirement.
        old.acquire (old_token);
        old_locked := True;
        boundary   := old_token.target;
      else
        Guiyom.Widget.try_acquire_on_boundary
          (old.all, boundary, old_token, old_locked);
      end if;
      -- A failed bounded probe is not proof of retirement. Reject without
      -- publication; never skip mandatory old state preparation on a race.
      if not old_locked then
        return;
      end if;
      old_alive := old.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive;
      if preserve_activity then
        -- A structural handoff inherits current activity, not a fresh native
        -- activation. Read it only after exact old-boundary admission.
        destination_active := old.is_focused;
      end if;
      if old_alive and then
         not Guiyom.Widget.preflight_focus_change_locked (old.all, False)
      then
        unlock;
        return;
      end if;
    end if;
    if target /= null then
      if boundary = null then
        Guiyom.Widget.try_acquire (target.all, new_token, new_locked);
      else
        Guiyom.Widget.try_acquire_on_boundary
          (target.all, boundary, new_token, new_locked);
      end if;
      if not new_locked then
        unlock;
        return;
      end if;
      if target.lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive or else
         not target.enabled or else not target.is_focusable
      then
        unlock;
        return;
      end if;
      if boundary = null then
        boundary := new_token.target;
      end if;
      -- Retains occur only after exact-boundary admission; recursive
      -- acquisition cannot enter a foreign boundary while this lease holds.
      if not Guiyom.Widget.retain_live (target) then
        unlock;
        return;
      end if;
      ticket.candidate := target;
      if not Guiyom.Widget.retain_live (target) then
        unlock;
        return;
      end if;
      ticket.destination := target;
      if not Guiyom.Widget.preflight_focus_change_locked (target.all, True) then
        unlock;
        return;
      end if;
    end if;

    if boundary /= null then
      if Guiyom.Widget.retain_live (boundary) then
        ticket.root := boundary;
      elsif target /= null then
        unlock;
        return;
      end if;
    end if;

    -- Both participants passed all ordinary preflight. No application code,
    -- allocation or physical release is permitted in the bounded commit.
    ticket.old_focus  := self.current;
    self.current      := ticket.candidate;
    self.indicator_requested := target /= null and then resolved_indicator;
    ticket.candidate  := null;
    self.generation   := next_generation;
    ticket.generation := next_generation;
    published         := True;
    if old_alive then
      Guiyom.Widget.commit_focus_change_locked
        (old.all, False, False, ticket.old_effects);
    end if;
    if ticket.destination /= null then
      Guiyom.Widget.commit_focus_change_locked
        (ticket.destination.all, destination_active,
         destination_active and then resolved_indicator, ticket.new_effects);
    end if;
    ticket.committed := True;
    unlock;
  exception
    when failure : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (saved, failure);
        if published and then not ticket.committed then
          -- An impossible commit-hook failure leaves no partially prepared
          -- destination authorized. Its exact holds/effects remain in this
          -- frame; the broken local hook has terminal notification authority.
          ticket.candidate := self.current;
          self.current     := null;
          self.indicator_requested := False;
          ticket.committed := False;
        end if;
        begin
          unlock;
        exception
          when cleanup_failure : others =>
            Guiyom.Widget.note_focus_failure
              (ticket.failures, Guiyom.Widget.Focus_Hold_Release,
               cleanup_failure);
        end;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end prepare;

  procedure prepare_native
    (self              : in out Context;
     ev                : not null access constant Guiyom.Events.Event;
     ticket            : in out Guiyom.Widget.Focus_Transition;
     expected_boundary : not null Guiyom.Widget.Widget_Access)
  is
    target : constant Guiyom.Widget.Widget_Access := self.current;
    focused : constant Boolean := ev.kind = Guiyom.Events.Focus_In;
    lease : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    committing : Boolean := False;
    procedure unlock is
    begin
      if locked then
        locked := False;
        Guiyom.Widget.release (lease);
      end if;
    end unlock;
  begin
    if ev.kind not in Guiyom.Events.Focus_In | Guiyom.Events.Focus_Out then
      raise Constraint_Error with
        "Guiyom.Widget.Focus: native focus event required";
    end if;
    if ticket.root /= null or else ticket.old_focus /= null or else
       ticket.destination /= null or else ticket.candidate /= null or else
       ticket.native_event.kind /= Guiyom.Events.None or else ticket.committed
    then
      raise Program_Error with
        "Guiyom.Widget.Focus: nonempty native transition carrier";
    end if;
    ticket.failures := (others => <>);
    ticket.failures_reported := False;
    if not Guiyom.Widget.retain_live (expected_boundary) then
      return;
    end if;
    ticket.root         := expected_boundary;
    ticket.native_event := ev.all;
    ticket.generation   := self.generation;
    if target = null then
      return;
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (target.all, expected_boundary, lease, locked);
    if not locked then
      return;
    end if;
    if target.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       (focused and then not target.enabled)
    then
      unlock;
      return;
    end if;
    if not Guiyom.Widget.preflight_focus_change_locked (target.all, focused)
    then
      unlock;
      return;
    end if;
    if not Guiyom.Widget.retain_live (target) then
      unlock;
      return;
    end if;
    if focused then
      ticket.destination := target;
    else
      ticket.old_focus := target;
    end if;
    committing := True;
    if focused then
      Guiyom.Widget.commit_focus_change_locked
        (target.all, True, self.indicator_requested, ticket.new_effects);
    else
      Guiyom.Widget.commit_focus_change_locked
        (target.all, False, False, ticket.old_effects);
    end if;
    ticket.committed := True;
    unlock;
  exception
    when failure : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (saved, failure);
        if committing and then not ticket.committed then
          -- A broken mandatory hook cannot leave logical keyboard authority
          -- pointing at the terminal-invalid Widget. Move its existing hold.
          ticket.candidate := self.current;
          self.current     := null;
          self.indicator_requested := False;
          if self.generation /= Focus_Generation'Last then
            self.generation := self.generation + 1;
          end if;
        end if;
        begin
          unlock;
        exception
          when cleanup_failure : others =>
            Guiyom.Widget.note_focus_failure
              (ticket.failures, Guiyom.Widget.Focus_Hold_Release,
               cleanup_failure);
        end;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end prepare_native;

  procedure deliver
    (self   : in out Context;
     ticket : in out Guiyom.Widget.Focus_Transition)
  is
    native_copy : aliased constant Guiyom.Events.Event := ticket.native_event;
    dummy_out : aliased constant Guiyom.Events.Event
              := (kind => Guiyom.Events.Focus_Out, others => <>);
    dummy_in : aliased constant Guiyom.Events.Event
             := (kind => Guiyom.Events.Focus_In, others => <>);
    failed : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;
    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
      else
        Guiyom.Widget.note_focus_failure
          (ticket.failures, Guiyom.Widget.Focus_Notification, failure);
      end if;
    end remember;
    function current return Boolean
    is
      lease : Guiyom.Widget.Lock_Token;
      result : Boolean;
    begin
      if not ticket.committed or else ticket.root = null then
        return False;
      end if;
      ticket.root.acquire (lease);
      begin
        result :=
          ticket.root.lifecycle_state =
            Guiyom.Protocol.Widget_Lifecycle.Alive and then
          self.generation = ticket.generation;
        if result and then ticket.native_event.kind /= Guiyom.Events.None then
          if ticket.native_event.kind = Guiyom.Events.Focus_Out then
            result := self.current = ticket.old_focus and then
                      not ticket.root.is_focused;
          else
            result := self.current = ticket.destination and then
                      ticket.root.is_focused;
          end if;
        elsif result then
          result := self.current = ticket.destination;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (lease);
          raise;
      end;
      Guiyom.Widget.release (lease);
      return result;
    end current;
  begin
    if ticket.old_focus /= null and then
       (ticket.native_event.kind /= Guiyom.Events.None or else
        ticket.old_effects.was_focused)
    then
      begin
        Guiyom.Widget.dispatch_qualified_focus_event
          (ticket.old_focus.all, Guiyom.Events.Focus_Out,
           (if ticket.native_event.kind = Guiyom.Events.None
            then dummy_out'access else native_copy'access), current'access,
           prepared => ticket.old_effects'access,
           focus_boundary => ticket.root);
      exception
        when failure : others =>
          remember (failure);
      end;
    end if;
    begin
      if ticket.destination /= null and then current and then
         (ticket.native_event.kind /= Guiyom.Events.None or else
          ticket.new_effects.context.focused)
      then
        Guiyom.Widget.dispatch_qualified_focus_event
          (ticket.destination.all, Guiyom.Events.Focus_In,
           (if ticket.native_event.kind = Guiyom.Events.None
            then dummy_in'access else native_copy'access), current'access,
           prepared => ticket.new_effects'access,
           focus_boundary => ticket.root);
      end if;
    exception
      when failure : others =>
        remember (failure);
    end;
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    end if;
  end deliver;

  procedure request_focus
    (self              : in out Context;
     target            : Guiyom.Widget.Widget_Access;
     indicator_policy  : Guiyom.Widget.Focus_Indicator_Policy :=
       Guiyom.Widget.Show_Indicator;
     expected_boundary : Guiyom.Widget.Widget_Access := null)
  is
    ticket : Guiyom.Widget.Focus_Transition;
    lease : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    failed : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;
  begin
    begin
      if expected_boundary /= null then
        expected_boundary.acquire (lease);
        locked := True;
      end if;
      prepare (self, target, ticket, indicator_policy, expected_boundary);
      if locked then
        locked := False;
        Guiyom.Widget.release (lease);
      end if;
      deliver (self, ticket);
    exception
      when failure : others =>
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
        if locked then
          locked := False;
          begin
            Guiyom.Widget.release (lease);
          exception
            when cleanup_error : others =>
              Guiyom.Widget.note_focus_failure
                (ticket.failures, Guiyom.Widget.Focus_Hold_Release,
                 cleanup_error);
          end;
        end if;
    end;
    begin
      Guiyom.Widget.settle_focus_transition (ticket);
    exception
      when failure : others =>
        if not failed then
          Ada.Exceptions.Save_Occurrence (first_error, failure);
          failed := True;
        else
          Guiyom.Widget.note_focus_failure
            (ticket.failures, Guiyom.Widget.Focus_Completion, failure);
        end if;
    end;
    Guiyom.Widget.report_focus_failures (ticket);
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    end if;
  end request_focus;

  function current_is_within_locked
    (self              : Context;
     subtree           : Guiyom.Widget.Widget_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     exact_target_only : Boolean := False)
  return Boolean
  is
    current : Guiyom.Widget.Widget_Access := self.current;
    lease : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    result : Boolean := False;
  begin
    if current = null or else subtree = null then
      return False;
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (current.all, expected_boundary, lease, acquired);
    if not acquired then
      raise Program_Error with
        "Guiyom.Widget.Focus: current target lost its owner boundary";
    end if;
    begin
      while current /= null loop
        if current = subtree then
          result := True;
          exit;
        end if;
        exit when exact_target_only;
        current := current.parent;
      end loop;
    exception
      when others =>
        Guiyom.Widget.release (lease);
        raise;
    end;
    Guiyom.Widget.release (lease);
    return result;
  end current_is_within_locked;

  function get_focused_widget (self : Context)
  return Guiyom.Widget.Widget_Access is
  begin
    if self.current /= null and then
       Guiyom.Widget.retain_live (self.current)
    then
      return self.current;
    end if;

    return null;
  end get_focused_widget;

  function observation_current_locked
    (self : Context; target : Guiyom.Widget.Widget_Access;
     generation : Focus_Generation) return Boolean is
    (self.current = target and then self.generation = generation);

  procedure capture_focused_widget
    (self       : Context;
     target     : out Guiyom.Widget.Widget_Access;
     generation : out Focus_Generation) is
  begin
    target     := null;
    generation := NO_GENERATION;

    if self.current = null then
      generation := self.generation;
    elsif Guiyom.Widget.retain_live (self.current) then
      target     := self.current;
      generation := self.generation;
    end if;
  end capture_focused_widget;

  procedure clear
    (self              : in out Context;
     expected_boundary : Guiyom.Widget.Widget_Access := null) is
  begin
    self.request_focus (null, expected_boundary => expected_boundary);
  end clear;

  function is_visible_node (node : Guiyom.Widget.Widget_Access)
  return Boolean is
  begin
    return node /= null and then Guiyom.Widget.Object(node.all).is_visible;
  end is_visible_node;

  function first_visible_child (node : Guiyom.Widget.Widget_Access)
  return Guiyom.Widget.Widget_Access is
  begin
    if node = null or else not is_visible_node (node) or else
       node.children.is_empty
    then
      return null;
    end if;

    for child of node.children loop
      if is_visible_node (child) then
        return child;
      end if;
    end loop;

    return null;
  end first_visible_child;

  function get_next
    (node : Guiyom.Widget.Widget_Access;
     root : Guiyom.Widget.Widget_Access)
  return Guiyom.Widget.Widget_Access
  is
    p         : Guiyom.Widget.Widget_Access;
    cur       : Guiyom.Widget.Widget_Access := node;
    first     : Guiyom.Widget.Widget_Access;
  begin
    if cur = null then
      return null;
    end if;

    first := first_visible_child (cur);
    if first /= null then
      return first;
    end if;

    while cur /= root and then cur.parent /= null loop
      p := cur.parent;

      -- A hidden ancestor suppresses its complete subtree.  When traversal
      -- starts from a target that became hidden, climb until a visible
      -- ancestor can contribute a following sibling.
      if is_visible_node (p) then
        for i in p.children.first_index .. p.children.last_index loop
          if p.children.element (i) = cur then
            if i < p.children.last_index then
              for j in i + 1 .. p.children.last_index loop
                if is_visible_node (p.children.element (j)) then
                  return p.children.element (j);
                end if;
              end loop;
            end if;

            exit;
          end if;
        end loop;
      end if;

      cur := p;
    end loop;
    return null;
  end get_next;

  function get_deepest_last (node : Guiyom.Widget.Widget_Access)
  return Guiyom.Widget.Widget_Access
  is
    cur   : Guiyom.Widget.Widget_Access := node;
    child : Guiyom.Widget.Widget_Access;
  begin
    if cur = null or else not is_visible_node (cur) then
      return null;
    end if;

    loop
      child := null;
      if not cur.children.is_empty then
        for i in reverse
          cur.children.first_index .. cur.children.last_index
        loop
          if is_visible_node (cur.children.element (i)) then
            child := cur.children.element (i);
            exit;
          end if;
        end loop;
      end if;

      exit when child = null;
      cur := child;
    end loop;

    return cur;
  end get_deepest_last;

  function get_prev
    (node : Guiyom.Widget.Widget_Access;
     root : Guiyom.Widget.Widget_Access)
  return Guiyom.Widget.Widget_Access
  is
    p   : Guiyom.Widget.Widget_Access;
    cur : Guiyom.Widget.Widget_Access := node;
  begin
    if cur = null or else cur = root then
      return null;
    end if;

    while cur /= root and then cur.parent /= null loop
      p := cur.parent;

      if is_visible_node (p) then
        for i in p.children.first_index .. p.children.last_index loop
          if p.children.element (i) = cur then
            if i > p.children.first_index then
              for j in reverse p.children.first_index .. i - 1 loop
                if is_visible_node (p.children.element (j)) then
                  return get_deepest_last (p.children.element (j));
                end if;
              end loop;
            end if;

            return p;
          end if;
        end loop;
      end if;

      cur := p;
    end loop;

    return null;
  end get_prev;

  -- Wrap traversal at root so focus cannot escape the supplied focus scope.
  procedure prepare_advance
    (self              : in out Context;
     root              : Guiyom.Widget.Widget_Access;
     dir               : Direction;
     ticket            : in out Guiyom.Widget.Focus_Transition;
     expected_boundary : Guiyom.Widget.Widget_Access := null)
  is
    curr : Guiyom.Widget.Widget_Access;
    start : Guiyom.Widget.Widget_Access;
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    wrapped : Boolean := False;

    function in_visible_scope (node : Guiyom.Widget.Widget_Access)
    return Boolean
    is
      ancestor : Guiyom.Widget.Widget_Access := node;
    begin
      while ancestor /= null loop
        if not is_visible_node (ancestor) then
          return False;
        end if;
        if ancestor = root then
          return True;
        end if;
        ancestor := ancestor.parent;
      end loop;
      return False;
    end in_visible_scope;
  begin
    if root = null then
      return;
    end if;
    if expected_boundary = null then
      root.acquire (token);
      acquired := True;
    else
      Guiyom.Widget.try_acquire_on_boundary
        (root.all, expected_boundary, token, acquired);
    end if;
    if not acquired then
      return;
    end if;
    if not is_visible_node (root) then
      Guiyom.Widget.release (token);
      return;
    end if;
    begin
      curr  := self.current;
      start := self.current;
      if dir in First | Last or else not in_visible_scope (curr) then
        curr  := root;
        start := root;
      end if;
      loop
        if dir in Next | First then
          curr := get_next (curr, root);
          if curr = null then
            exit when wrapped;
            wrapped := True;
            curr := root;
          end if;
        else
          curr := get_prev (curr, root);
          if curr = null then
            exit when wrapped;
            wrapped := True;
            curr := get_deepest_last (root);
          end if;
        end if;
        if curr = start then
          -- Wrapping to the sole eligible current target changes only its
          -- indicator. First/Last still exclude the supplied scope root.
          if start /= root and then is_visible_node (curr) and then
             curr.enabled and then curr.is_focusable
          then
            prepare (self, curr, ticket, Guiyom.Widget.Show_Indicator,
                     token.target);
          end if;
          exit;
        end if;
        if is_visible_node (curr) and then
           curr.enabled and then curr.is_focusable
        then
          prepare (self, curr, ticket, Guiyom.Widget.Show_Indicator,
                     token.target);
          exit;
        end if;
      end loop;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end prepare_advance;

  procedure advance_focus
    (self              : in out Context;
     root              : Guiyom.Widget.Widget_Access;
     dir               : Direction;
     expected_boundary : Guiyom.Widget.Widget_Access := null)
  is
    ticket : Guiyom.Widget.Focus_Transition;
    failed : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;
  begin
    begin
      prepare_advance (self, root, dir, ticket, expected_boundary);
      deliver (self, ticket);
    exception
      when failure : others =>
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
    end;
    begin
      Guiyom.Widget.settle_focus_transition (ticket);
    exception
      when failure : others =>
        if not failed then
          Ada.Exceptions.Save_Occurrence (first_error, failure);
          failed := True;
        else
          Guiyom.Widget.note_focus_failure
            (ticket.failures, Guiyom.Widget.Focus_Completion, failure);
        end if;
    end;
    Guiyom.Widget.report_focus_failures (ticket);
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    end if;
  end advance_focus;

end Guiyom.Widget.Focus;
