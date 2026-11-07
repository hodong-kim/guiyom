-- ============================================================================
-- guiyom-widget-expander.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Protocol.Widget_Lifecycle;

package body Guiyom.Widget.Expander is

  use type Ada.Task_Identification.Task_Id;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Theme.Visual_State;
  use type Guiyom.Events.Mouse_Button_Kind;
  use type Ada.Real_Time.Time;
  use type Guiyom.Widget.Label.Label_Access;

  -- The Theme indicator extent owns the layout slot. The disclosure mark is a
  -- deliberately smaller filled triangle inside that slot so it reads as
  -- control chrome rather than as a text glyph.
  DISCLOSURE_GLYPH_EXTENT : constant Guiyom.Extent := 8;

  procedure acquire_content_change (self : in out Object)
  is
    owner : constant Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Current_Task;
  begin
    if self.content_change_owner = owner then
      raise Program_Error with
        "Guiyom.Expander: reentrant content change is not allowed";
    end if;

    self.content_change_mutex.lock;
    self.content_change_owner := owner;
  end acquire_content_change;

  procedure release_content_change (self : in out Object) is
  begin
    if self.content_change_owner /= Ada.Task_Identification.Current_Task then
      raise Program_Error with
        "Guiyom.Expander: content change released by non-owner task";
    end if;

    self.content_change_owner := Ada.Task_Identification.Null_Task_Id;
    self.content_change_mutex.unlock;
  end release_content_change;

  function target_animation_value (self : Object) return Animation_Unit is
    (if self.expanded then ANIMATION_FULL else 0);

  function scale_extent
    (value : Guiyom.Extent; fraction : Animation_Unit) return Guiyom.Extent
  is
    base : constant Guiyom.Extent :=
      value / Guiyom.Extent(ANIMATION_FULL);
    remainder : constant Guiyom.Extent :=
      value mod Guiyom.Extent(ANIMATION_FULL);
    major : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (base, Natural(fraction));
    minor : constant Guiyom.Extent :=
      (remainder * Guiyom.Extent(fraction)) /
        Guiyom.Extent(ANIMATION_FULL);
  begin
    return Guiyom.Widget.saturating_add (major, minor);
  end scale_extent;

  procedure settle_animation_locked (self : in out Object) is
    visibility_changed : Boolean;
  begin
    self.animation_value    := target_animation_value (self);
    self.animation_from     := self.animation_value;
    self.animation_duration := 0.0;
    self.animation_active   := False;

    if self.content /= null then
      Guiyom.Widget.set_visible_locked
        (Guiyom.Widget.Object(self.content.all),
         self.expanded,
         visibility_changed);
    end if;
  end settle_animation_locked;

  procedure advance_animation_elapsed_locked
    (self    : in out Object;
     elapsed : Duration)
  is
    target : constant Animation_Unit := target_animation_value (self);
  begin
    if not self.animation_active then
      return;
    end if;

    if self.content = null or else self.animation_duration <= 0.0 or else
       elapsed >= self.animation_duration
    then
      settle_animation_locked (self);
      return;
    end if;

    declare
      t : constant Long_Float :=
        Long_Float'Max
          (0.0,
           Long_Float'Min
             (1.0, Long_Float(elapsed / self.animation_duration)));
      eased : constant Long_Float := t * t * (3.0 - 2.0 * t);
      start_value : constant Long_Float := Long_Float(self.animation_from);
      difference : constant Long_Float :=
        Long_Float(target) - start_value;
      interpolated : constant Long_Float :=
        start_value + difference * eased;
      candidate : constant Integer := Integer(interpolated);
    begin
      if candidate <= Integer(Animation_Unit'first) then
        self.animation_value := Animation_Unit'first;
      elsif candidate >= Integer(Animation_Unit'last) then
        self.animation_value := Animation_Unit'last;
      else
        self.animation_value := Animation_Unit(candidate);
      end if;
    end;
  end advance_animation_elapsed_locked;

  procedure begin_animation_locked
    (self  : in out Object;
     state : Boolean)
  is
    now : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
    target : Animation_Unit;
    distance : Natural;
    visibility_changed : Boolean;
  begin
    if self.animation_active then
      advance_animation_elapsed_locked
        (self, Ada.Real_Time.To_Duration (now - self.animation_started_at));
    end if;

    self.expanded := state;
    target := target_animation_value (self);

    if self.content = null then
      settle_animation_locked (self);
      return;
    end if;

    if state then
      Guiyom.Widget.set_visible_locked
        (Guiyom.Widget.Object(self.content.all), True, visibility_changed);
    end if;

    if self.animation_value >= target then
      distance := Natural(self.animation_value - target);
    else
      distance := Natural(target - self.animation_value);
    end if;

    if distance = 0 then
      settle_animation_locked (self);
      return;
    end if;

    self.animation_from := self.animation_value;
    self.animation_duration :=
      Duration
        (Long_Float(ANIMATION_DURATION) * Long_Float(distance) /
         Long_Float(ANIMATION_FULL));
    self.animation_started_at := now;
    self.animation_active := True;
  end begin_animation_locked;

  overriding function on_animation_frame
    (self : in out Object) return Boolean
  is
  begin
    if self.animation_active then
      advance_animation_elapsed_locked
        (self,
         Ada.Real_Time.To_Duration
           (Ada.Real_Time.Clock - self.animation_started_at));
    end if;
    return self.animation_active;
  end on_animation_frame;

  overriding procedure on_animation_schedule_failure_locked
    (self : in out Object) is
  begin
    if self.animation_active then
      settle_animation_locked (self);
    end if;
  end on_animation_schedule_failure_locked;

  overriding procedure on_temporal_detached_locked (self : in out Object) is
  begin
    if self.animation_active then
      settle_animation_locked (self);
    end if;
  end on_temporal_detached_locked;

  function create (title : String) return Expander_Access
  is
    self : constant Expander_Access := new Object;
  begin
    self.title_label := Guiyom.Widget.Label.create (title);
    -- Keep the title passive so the Expander remains the authoritative
    -- pointer target for the complete header, including Mouse_Leave routing.
    self.title_label.set_hit_test_enabled (False);
    self.title_label.set_visible (True);

    self.set_focusable (True);
    self.set_visible (True);
    self.add_child (Guiyom.Widget.Widget_Access(self.title_label));
    return self;
  exception
    when failure : others =>
      declare
        title_owner : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(self.title_label);
        owner : Guiyom.Widget.Widget_Access;
        title_settled : Boolean := True;
      begin
        -- add_child can fail after attachment. Destroy the title first:
        -- Widget.destroy detaches it before consuming its owning token.
        -- Never infer transfer solely from add_child returning normally.
        if title_owner /= null then
          begin
            Guiyom.Widget.destroy (title_owner);
          exception
            when others =>
              title_settled := False;
          end;
          title_settled := title_settled and then title_owner = null;
        end if;

        if title_settled then
          self.title_label := null;
          owner := Guiyom.Widget.Widget_Access(self);
          begin
            Guiyom.Widget.destroy (owner);
          exception
            when others => null;
          end;
        end if;
        -- If title teardown raised or retained its token, do not retry it
        -- indirectly through owner teardown. Cleanup uncertainty can retain
        -- this unpublished allocation; the original failure still wins.
        -- A failed or unconsumed owner teardown is likewise not retried.
        Ada.Exceptions.reraise_occurrence (failure);
      end;
  end create;

  procedure set_title
    (self  : in out Object;
     title : String) is
  begin
    self.title_label.set_text (title);
  end set_title;

  procedure destroy_pending_content_cleanup_locked (self : in out Object)
  is
    pending : Guiyom.Widget.Widget_Access := self.pending_content_cleanup;
  begin
    if pending = null then
      return;
    end if;

    begin
      Guiyom.Widget.destroy (pending);
    exception
      when others =>
        -- Widget.destroy preserves a non-null owning token when logical
        -- teardown remains retryable. Keep that exact obligation with this
        -- Expander before propagating the original failure.
        self.pending_content_cleanup := pending;
        raise;
    end;

    self.pending_content_cleanup := pending;
    if pending /= null then
      raise Program_Error with
        "Guiyom.Expander: content cleanup did not consume ownership";
    end if;
  end destroy_pending_content_cleanup_locked;

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced (index);
  begin
    if self.content = child then
      self.content := null;
      self.animation_active := False;
      self.animation_value := target_animation_value (self);
      self.animation_from := self.animation_value;
      self.animation_duration := 0.0;
    end if;
  end on_child_detached_locked;

  overriding procedure on_finalize_owned_resources (self : in out Object) is
  begin
    acquire_content_change (self);
    begin
      destroy_pending_content_cleanup_locked (self);
    exception
      when others =>
        release_content_change (self);
        raise;
    end;
    release_content_change (self);
  end on_finalize_owned_resources;

  procedure set_content
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    self_retained       : Boolean := False;
    child_retained      : Boolean := False;
    change_locked       : Boolean := False;
    changed             : Boolean := False;
    old_content         : Guiyom.Widget.Widget_Access := null;
    old_parent          : Guiyom.Widget.Widget_Access := null;
    previous_image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    binding_prepared    : Boolean := False;
    token               : Guiyom.Widget.Lock_Token;

    procedure release_retains is
    begin
      if old_parent /= null then
        Guiyom.Widget.release_live (old_parent);
        old_parent := null;
      end if;

      if child_retained then
        child_retained := False;
        Guiyom.Widget.release_live (child);
      end if;

      if self_retained then
        self_retained := False;
        Guiyom.Widget.release_live (self_ref);
      end if;
    end release_retains;

    procedure invalidate_if_changed is
    begin
      if changed then
        Guiyom.Widget.Object'class(self).invalidate_layout;
      end if;
    end invalidate_if_changed;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Expander: set_content requires an Alive Expander";
    end if;

    if child /= null then
      child_retained := Guiyom.Widget.retain_live (child);
      if not child_retained then
        raise Program_Error with
          "Guiyom.Expander: set_content requires an Alive child";
      end if;
    end if;

    acquire_content_change (self);
    change_locked := True;

    -- Reject invalid/no-op requests before detaching the current content.
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Expander: set_content requires an Alive Expander";
      end if;

      if self.content = child then
        Guiyom.Widget.release (token);
        release_content_change (self);
        change_locked := False;
        release_retains;
        return;
      end if;

      if child /= null and then
         (child = self_ref or else
          child = Guiyom.Widget.Widget_Access(self.title_label))
      then
        raise Constraint_Error with
          "Guiyom.Expander: content must be an external child";
      end if;

      old_content := self.content;
      if old_content /= null and then
         Guiyom.Widget.child_index_locked
           (Guiyom.Widget.Object(self), old_content) = 0
      then
        raise Program_Error with
          "Guiyom.Expander: content metadata is not a direct child";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    -- A prior interrupted replacement retains exactly one cleanup obligation.
    -- Resolve it before this operation can create another one.
    destroy_pending_content_cleanup_locked (self);

    if old_content /= null then
      self.acquire (token);
      begin
        if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
          raise Program_Error with
            "Guiyom.Expander: set_content requires an Alive Expander";
        end if;

        if self.content /= old_content or else
           Guiyom.Widget.child_index_locked
             (Guiyom.Widget.Object(self), old_content) = 0
        then
          raise Program_Error with
            "Guiyom.Expander: content changed during serialized replacement";
        end if;

        -- Publish the bounded cleanup ownership before detaching the child.
        -- remove_child performs the topology removal and metadata hook in one
        -- LCBS transaction; the pending slot preserves ownership across later
        -- resumable destruction.
        self.pending_content_cleanup := old_content;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      begin
        Guiyom.Widget.Object(self).remove_child (old_content);
      exception
        when others =>
          self.acquire (token);
          begin
            if Guiyom.Widget.child_index_locked
                 (Guiyom.Widget.Object(self), old_content) /= 0
            then
              self.pending_content_cleanup := null;
            end if;
          exception
            when others =>
              Guiyom.Widget.release (token);
              raise;
          end;
          Guiyom.Widget.release (token);
          raise;
      end;

      self.acquire (token);
      begin
        if self.content /= null then
          raise Program_Error with
            "Guiyom.Expander: detached content metadata was not cleared";
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
      changed := True;

      -- Cleanup is deliberately outside LCBS. Failure leaves the exact owning
      -- pointer in pending_content_cleanup for deterministic retry.
      destroy_pending_content_cleanup_locked (self);
    end if;

    if child /= null then
      old_parent := child.get_parent_retained;
      if old_parent /= null and then old_parent /= self_ref then
        old_parent.remove_child (child);
      end if;
      if old_parent /= null then
        Guiyom.Widget.release_live (old_parent);
        old_parent := null;
      end if;

      Guiyom.Widget.prepare_child_image_resource_binding
        (Guiyom.Widget.Object'class(self), child, previous_image_factory);
      binding_prepared := True;

      self.acquire (token);
      begin
        if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
          raise Program_Error with
            "Guiyom.Expander: set_content requires an Alive Expander";
        end if;

        if self.content /= null then
          raise Program_Error with
            "Guiyom.Expander: replacement target is not empty";
        end if;

        if Guiyom.Widget.child_index_locked
             (Guiyom.Widget.Object(self), child) = 0
        then
          Guiyom.Widget.attach_child_locked
            (Guiyom.Widget.Object(self), child);
        end if;

        declare
          visibility_changed : Boolean;
        begin
          Guiyom.Widget.set_visible_locked
            (Guiyom.Widget.Object(child.all),
             self.expanded or else self.animation_value > 0,
             visibility_changed);
        end;

        self.content := child;
        changed      := True;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
      Guiyom.Widget.refresh_image_resource_factory_resources (child.all);
      binding_prepared := False;
    end if;

    release_content_change (self);
    change_locked := False;
    invalidate_if_changed;
    release_retains;
  exception
    when failure : others =>
      declare
        primary_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;

        procedure note_cleanup_failure
          (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.save_occurrence (cleanup_error, error);
            cleanup_failed := True;
          end if;
        end note_cleanup_failure;
      begin
        Ada.Exceptions.save_occurrence (primary_error, failure);

        if change_locked then
          change_locked := False;
          begin
            release_content_change (self);
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;

        if changed then
          begin
            invalidate_if_changed;
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;

        if binding_prepared and then child /= null then
          begin
            if child.get_parent = null then
              Guiyom.Widget.bind_image_resource_factory
                (child.all, previous_image_factory);
            end if;
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;

        if old_parent /= null then
          declare
            owned : constant Guiyom.Widget.Widget_Access := old_parent;
          begin
            old_parent := null;
            begin
              Guiyom.Widget.release_live (owned);
            exception
              when error : others => note_cleanup_failure (error);
            end;
          end;
        end if;
        if child_retained then
          child_retained := False;
          begin
            Guiyom.Widget.release_live (child);
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;
        if self_retained then
          self_retained := False;
          begin
            Guiyom.Widget.release_live (self_ref);
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;

        if cleanup_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "Guiyom.Expander: set_content cleanup failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
        end if;
        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end set_content;

  procedure set_expanded
    (self  : in out Object;
     state : Boolean)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    changed  : Boolean := False;
    animate  : Boolean := False;
    animation_span : Duration := 0.0;
    scheduled : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Expander: set_expanded requires an Alive Expander";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Expander: set_expanded requires an Alive Expander";
      end if;

      if self.expanded /= state then
        if self.content /= null and then
           Guiyom.Widget.child_index_locked
             (Guiyom.Widget.Object(self), self.content) = 0
        then
          raise Program_Error with
            "Guiyom.Expander: content metadata is not a direct child";
        end if;

        begin_animation_locked (self, state);
        animate  := self.animation_active;
        animation_span := self.animation_duration;
        changed  := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if animate then
      scheduled := Guiyom.Widget.request_animation_frames
        (Guiyom.Widget.Object'class(self), animation_span);
      if not scheduled then
        self.acquire (token);
        begin
          if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
            settle_animation_locked (self);
          end if;
        exception
          when others =>
            Guiyom.Widget.release (token);
            raise;
        end;
        Guiyom.Widget.release (token);
      end if;
    end if;

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_expanded;

  function is_expanded (self : in out Object) return Boolean
  is
    result : Boolean;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.expanded;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return result;
  end is_expanded;

  -------------------------------------------------------------------------
  -- Layout
  -------------------------------------------------------------------------
  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    horizontal_padding : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_horizontal, scale.display_scale);
    header_padding : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.expander_header_padding_vertical, scale.display_scale);
    vertical_padding : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_vertical, scale.display_scale);
    indicator_extent : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.indicator_extent, scale.display_scale);
    title_gap : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_spacing, scale.display_scale);
    base_header_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.expander_header_minimum_height, scale.display_scale);
    title_origin : constant Guiyom.Extent
                 := Guiyom.Widget.saturating_add
                      (horizontal_padding,
                       Guiyom.Widget.saturating_add
                         (indicator_extent, title_gap));
    title_inset : constant Guiyom.Extent
                := Guiyom.Widget.saturating_add
                     (title_origin, horizontal_padding);
    content_inset : constant Guiyom.Extent
                  := Guiyom.Widget.saturating_add
                       (indicator_extent, horizontal_padding);
    title_result            : Guiyom.Measure_Result;
    result                  : Guiyom.Measure_Result;
    minimum_header_height   : Guiyom.Extent;
    preferred_header_height : Guiyom.Extent;
    header_padding_total : constant Guiyom.Extent
                           := Guiyom.Widget.saturating_multiply
                                (header_padding, 2);
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    if self.animation_active then
      advance_animation_elapsed_locked
        (self,
         Ada.Real_Time.To_Duration
           (Ada.Real_Time.Clock - self.animation_started_at));
    end if;

    self.title_label.measure
      (Guiyom.Widget.loose_constraints
         (constraints, horizontal_inset => title_inset));
    title_result := self.title_label.get_measure_result;

    minimum_header_height   := Guiyom.Extent'max
      (base_header_height,
       Guiyom.Widget.saturating_add
         (Guiyom.Extent'max
            (indicator_extent, title_result.minimum.height),
          header_padding_total));
    preferred_header_height := Guiyom.Extent'max
      (base_header_height,
       Guiyom.Widget.saturating_add
         (Guiyom.Extent'max
            (indicator_extent, title_result.preferred.height),
          header_padding_total));

    result := (minimum   =>
                 (width  => Guiyom.Widget.saturating_add
                              (title_inset,
                               title_result.minimum.width),
                  height => minimum_header_height),
               preferred =>
                 (width  => Guiyom.Widget.saturating_add
                              (title_inset,
                               title_result.preferred.width),
                  height => preferred_header_height));

    self.header_h := Guiyom.Coord(preferred_header_height);

    if self.animation_value > 0 and then self.content /= null then
      self.content.measure
        (Guiyom.Widget.loose_constraints
           (constraints,
            horizontal_inset => content_inset,
            vertical_inset   => Guiyom.Widget.saturating_add
                                  (preferred_header_height,
                                   vertical_padding)));
      declare
        content_result : constant Guiyom.Measure_Result
                       := self.content.get_measure_result;
      begin
        result.minimum.width    := Guiyom.Extent'max
          (result.minimum.width,
           Guiyom.Widget.saturating_add
             (content_inset, content_result.minimum.width));
        result.preferred.width  := Guiyom.Extent'max
          (result.preferred.width,
           Guiyom.Widget.saturating_add
             (content_inset, content_result.preferred.width));
        result.minimum.height   := Guiyom.Widget.saturating_add
          (result.minimum.height,
           scale_extent
             (Guiyom.Widget.saturating_add
                (content_result.minimum.height, vertical_padding),
              self.animation_value));
        result.preferred.height := Guiyom.Widget.saturating_add
          (result.preferred.height,
           scale_extent
             (Guiyom.Widget.saturating_add
                (content_result.preferred.height, vertical_padding),
              self.animation_value));
      end;
    end if;

    return result;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    horizontal_padding : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_horizontal, scale.display_scale);
    indicator_extent : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.indicator_extent, scale.display_scale);
    title_gap : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_spacing, scale.display_scale);
    title_x : constant Guiyom.Extent
            := Guiyom.Widget.saturating_add
                 (horizontal_padding,
                  Guiyom.Widget.saturating_add
                    (indicator_extent, title_gap));
    content_x : constant Guiyom.Extent
              := Guiyom.Widget.saturating_add
                   (indicator_extent, horizontal_padding);
    header_height : constant Guiyom.Extent
                  := Guiyom.Widget.to_extent (self.header_h);
    allocated_width : constant Guiyom.Extent
                    := Guiyom.Widget.to_extent (allocated_rect.width);
    title_size : constant Guiyom.Size
               := self.title_label.get_measure_result.preferred;
    title_y : constant Guiyom.Extent
            := (if header_height > title_size.height then
                  (header_height - title_size.height) / 2
                else
                  0);
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    declare
      label_rect : constant Guiyom.Rect
                 := (x      => Guiyom.Coord(title_x),
                     y      => Guiyom.Coord(title_y),
                     width  => title_size.width,
                     height => title_size.height);
    begin
      self.title_label.arrange (label_rect);
    end;

    if self.animation_value > 0 and then self.content /= null then
      declare
        content_size : constant Guiyom.Size
                     := self.content.get_measure_result.preferred;
        content_width : constant Guiyom.Extent
                      := allocated_width -
                           Guiyom.Extent'min (allocated_width, content_x);
        content_rect : constant Guiyom.Rect
                     := (x      => Guiyom.Coord(content_x),
                         y      => self.header_h,
                         width  => Guiyom.Coord(content_width),
                         height => content_size.height);
      begin
        self.content.arrange (content_rect);
      end;
    end if;
  end on_arrange;

  -------------------------------------------------------------------------
  -- Rendering
  -------------------------------------------------------------------------
  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    horizontal_padding : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_horizontal, scale.display_scale);
    vertical_padding : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_vertical, scale.display_scale);
    indicator_slot : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.indicator_extent, scale.display_scale);
    control_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.width);
    header_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.header_h);
    requested_focus_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_width, scale.display_scale);
    requested_focus_offset : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_offset, scale.display_scale);
    requested_radius : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_corner_radius, scale.display_scale);
    header_radius : constant Guiyom.Extent :=
      Guiyom.Extent'min
        (requested_radius, Guiyom.Extent'min (control_width, header_height) / 2);
    enabled : constant Boolean := self.is_enabled;
    state : constant Guiyom.Theme.Visual_State :=
      (if not enabled then Guiyom.Theme.Disabled
       elsif self.key_armed or else
             (self.pointer_armed and then self.hovered)
       then Guiyom.Theme.Pressed
       elsif self.hovered then Guiyom.Theme.Hovered
       else Guiyom.Theme.Normal);
    -- Pointer hover is surface-only; keep the disclosure as secondary chrome
    -- until activation while Disabled retains its explicit state foreground.
    icon_color : constant Guiyom.Color_RGBA :=
      (if not enabled then palette.control_fg(Guiyom.Theme.Disabled)
       elsif state = Guiyom.Theme.Pressed
       then palette.control_fg(Guiyom.Theme.Pressed)
       else palette.text_muted);
    procedure append_disclosure_indicator is
      use Guiyom.Render_Commands;
      origin_x : constant Guiyom.Extent :=
        Guiyom.Extent'min (horizontal_padding, control_width);
    begin
      append_direction_triangle
        (batch,
         bounds =>
           (x => origin_x, y => 0,
            width => Guiyom.Extent'min
              (indicator_slot, control_width - origin_x),
            height => header_height),
         maximum_extent => DISCLOSURE_GLYPH_EXTENT,
         facing => (if self.expanded then Down else Right),
         color => icon_color);
    end append_disclosure_indicator;
  begin
    if not self.is_visible then
      return;
    end if;
    if self.prepared_measurement_only_valid then
      raise Program_Error with "Guiyom.Expander: intrinsic Prepared draw";
    end if;
    if self.prepared_cache_valid and then not self.prepared_participates then
      raise Program_Error with "Guiyom.Expander: inactive Prepared draw";
    end if;

    if state /= Guiyom.Theme.Normal then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action          => Guiyom.Render_Commands.Round_Rect,
            rrx             => 0,
            rry             => 0,
            rrw             => self.width,
            rrh             => self.header_h,
            rr_radius       => Guiyom.Coord(header_radius),
            rr_fill_color   => palette.control_bg(state),
            rr_border_color => Guiyom.COLOR_TRANSPARENT,
            rr_border_width => 0));
    end if;

    if enabled and then
       Guiyom.Widget.Object(self).is_focus_visible and then
       control_width > 0 and then
       header_height > 0 and then
       requested_focus_width > 0
    then
      declare
        ring : constant Guiyom.Rect := Guiyom.Widget.expand_focus_rectangle
          ((0, 0, control_width, header_height), requested_focus_offset);
        half_minor : constant Guiyom.Extent :=
          Guiyom.Extent'min (ring.width, ring.height) / 2;
        ring_radius : constant Guiyom.Extent :=
          header_radius + requested_focus_offset;
        ring_stroke : constant Guiyom.Extent :=
          Guiyom.Extent'min (requested_focus_width, half_minor);
      begin
        if ring_stroke > 0 then
          batch.commands.append
            (Guiyom.Render_Commands.Command'
               (action          => Guiyom.Render_Commands.Round_Rect,
                rrx             => ring.x,
                rry             => ring.y,
                rrw             => ring.width,
                rrh             => ring.height,
                rr_radius       => Guiyom.Coord(ring_radius),
                rr_fill_color   => Guiyom.COLOR_TRANSPARENT,
                rr_border_color => palette.focus_ring,
                rr_border_width => Guiyom.Coord(ring_stroke)));
        end if;
      end;
    end if;

    append_disclosure_indicator;

    declare
      snapshot : Guiyom.Widget.Widget_Vectors.Vector;
    begin
      begin
        for child of self.children loop
          if child /= null and then Guiyom.Widget.retain_live (child) then
            begin
              snapshot.append (child);
            exception
              when others =>
                Guiyom.Widget.release_live (child);
                raise;
            end;
          end if;
        end loop;
      exception
        when others =>
          for child of snapshot loop
            Guiyom.Widget.release_live (child);
          end loop;
          raise;
      end;

      begin
        for child of snapshot loop
          if child /= null and then child.is_visible then
            if child = self.content then
              if self.animation_value > 0 then
                declare
                  geometry : constant Guiyom.Rect := child.get_geometry;
                  allocated_visible_height : constant Guiyom.Extent :=
                    (if self.height > self.header_h then
                       Guiyom.Widget.to_extent
                         (self.height - self.header_h)
                     else
                       0);
                  content_height : constant Guiyom.Extent :=
                    child.get_measure_result.preferred.height;
                  animated_visible_height : constant Guiyom.Extent :=
                    Guiyom.Extent'min
                      (content_height,
                       scale_extent
                         (Guiyom.Widget.saturating_add
                            (content_height, vertical_padding),
                          self.animation_value));
                  clip_height : constant Guiyom.Extent :=
                    Guiyom.Extent'min
                      (allocated_visible_height, animated_visible_height);
                begin
                  if clip_height > 0 then
                    batch.commands.append
                      (Guiyom.Render_Commands.Command'
                         (action => Guiyom.Render_Commands.Save));
                    batch.commands.append
                      (Guiyom.Render_Commands.Command'
                         (action => Guiyom.Render_Commands.Clip_Rect,
                          cx     => 0,
                          cy     => self.header_h,
                          cw     => self.width,
                          ch     => Guiyom.Coord(clip_height)));
                    batch.commands.append
                      (Guiyom.Render_Commands.Command'
                         (action => Guiyom.Render_Commands.Translate,
                          tx     => geometry.x,
                          ty     => geometry.y));
                    child.draw (batch);
                    batch.commands.append
                      (Guiyom.Render_Commands.Command'
                         (action => Guiyom.Render_Commands.Restore));
                  end if;
                end;
              end if;
            else
              declare
                geometry : constant Guiyom.Rect := child.get_geometry;
              begin
                batch.commands.append
                  (Guiyom.Render_Commands.Command'
                     (action => Guiyom.Render_Commands.Save));
                batch.commands.append
                  (Guiyom.Render_Commands.Command'
                     (action => Guiyom.Render_Commands.Translate,
                      tx     => geometry.x,
                      ty     => geometry.y));
                child.draw (batch);
                batch.commands.append
                  (Guiyom.Render_Commands.Command'
                     (action => Guiyom.Render_Commands.Restore));
              end;
            end if;
          end if;
        end loop;
      exception
        when others =>
          for child of snapshot loop
            Guiyom.Widget.release_live (child);
          end loop;
          raise;
      end;

      for child of snapshot loop
        Guiyom.Widget.release_live (child);
      end loop;
    end;
  end on_draw;

  -------------------------------------------------------------------------
  -- Event routing
  -------------------------------------------------------------------------
  function is_header_coordinate
    (self : Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord) return Boolean is
  begin
    return x >= 0 and then y >= 0 and then
      x < self.width and then y < self.header_h;
  end is_header_coordinate;

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    in_header      : Boolean := False;
    child_captured : Boolean := False;
    changed        : Boolean := False;
    token          : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      child_captured := self.captured_widget /= null;
      in_header :=
        not child_captured and then
        is_header_coordinate (self, ev.motion.x, ev.motion.y);

      if self.hovered /= in_header then
        self.hovered := in_header;
        changed      := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;

    if child_captured or else not in_header then
      Guiyom.Widget.Object(self).on_mouse_motion (ev, pointer_context);
    end if;
  end on_mouse_motion;

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    pragma unreferenced (ev);
    changed : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      if self.hovered then
        self.hovered := False;
        changed      := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;
  end on_mouse_leave;

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean)
  is
  begin
    if scope in Guiyom.Widget.Pointer_Input | Guiyom.Widget.All_Input then
      repaint_needed := repaint_needed or self.hovered or self.pointer_armed;
      self.hovered := False;
      self.pointer_armed := False;
    end if;
    if scope in Guiyom.Widget.Keyboard_Input | Guiyom.Widget.All_Input then
      repaint_needed := repaint_needed or self.key_armed;
      self.key_armed := False;
    end if;
  end on_input_retired_locked;

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    changed : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
    transition : Guiyom.Widget.Focus_Transition;
  begin
    if not Guiyom.Events.is_standard_key
         (ev.key, Guiyom.Events.Standard_Space) and then
       not Guiyom.Events.is_standard_key
         (ev.key, Guiyom.Events.Standard_Enter)
    then
      return;
    end if;

    self.acquire (token);
    begin
      Guiyom.Widget.request_widget_focus_locked
        (self, self'unchecked_access, transition, only_if_current => True);
      if not self.key_armed then
        self.key_armed := True;
        changed        := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;
    Guiyom.Widget.complete_focus_transition (transition);
  exception
    when others =>
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      raise;
  end on_key_press;

  overriding procedure on_key_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    was_armed : Boolean := False;
    token     : Guiyom.Widget.Lock_Token;
  begin
    if not Guiyom.Events.is_standard_key
         (ev.key, Guiyom.Events.Standard_Space) and then
       not Guiyom.Events.is_standard_key
         (ev.key, Guiyom.Events.Standard_Enter)
    then
      return;
    end if;

    self.acquire (token);
    begin
      was_armed      := self.key_armed;
      self.key_armed := False;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if was_armed then
      self.repaint;
      self.set_expanded (not self.is_expanded);
    end if;
  end on_key_release;

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects) is
  begin
    if not focused then
      effects.repaint :=
        effects.repaint or self.key_armed or self.pointer_armed;
      self.key_armed     := False;
      self.pointer_armed := False;
    end if;
  end commit_focus_state_locked;

  overriding procedure on_button_press
    (self            : in out Object;
     ev              : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current  : Boolean;
    focus_transition : Guiyom.Widget.Focus_Transition;
    locked           : Boolean := False;
    token            : Guiyom.Widget.Lock_Token;
  begin
    if ev.button.which /= Guiyom.Events.Left then
      Guiyom.Widget.Object(self).on_button_press (ev, pointer_context);
      return;
    end if;

    if is_header_coordinate (self, ev.button.x, ev.button.y) then
      Guiyom.Widget.acquire_pointer_context
        (self, pointer_context, token, pointer_current);
      locked := pointer_current;
      if not pointer_current then return; end if;
      begin
        if self.is_focusable then
          Guiyom.Widget.request_widget_focus_locked
            (self, self'unchecked_access,
             transition => focus_transition,
             indicator_policy => Guiyom.Widget.Hide_Indicator);
        end if;
        locked := False;
        Guiyom.Widget.release (token);
        Guiyom.Widget.complete_focus_transition (focus_transition);
        Guiyom.Widget.acquire_pointer_context
          (self, pointer_context, token, pointer_current);
        locked := pointer_current;
        if not pointer_current then return; end if;
        pointer_current :=
          Guiyom.Widget.pointer_context_current_locked (self, pointer_context);
        if pointer_current then
          self.hovered       := True;
          self.pointer_armed := True;
        end if;
      exception
        when others =>
          if locked then
            locked := False;
            Guiyom.Widget.release (token);
          end if;
          raise;
      end;
      if locked then
        locked := False;
        Guiyom.Widget.release (token);
      end if;
      if pointer_current then self.repaint; end if;
    else
      Guiyom.Widget.Object(self).on_button_press (ev, pointer_context);
    end if;
  exception
    when others =>
      if locked then
        locked := False;
        begin
          Guiyom.Widget.release (token);
        exception
          when others => null;
        end;
      end if;
      Guiyom.Widget.complete_focus_transition
        (focus_transition, suppress_failure => True);
      raise;
  end on_button_press;

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    was_armed : Boolean := False;
    token     : Guiyom.Widget.Lock_Token;
  begin
    if ev.button.which /= Guiyom.Events.Left then
      Guiyom.Widget.Object(self).on_button_release (ev, pointer_context);
      return;
    end if;

    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      was_armed          := self.pointer_armed;
      self.pointer_armed := False;
      self.hovered       :=
        is_header_coordinate (self, ev.button.x, ev.button.y);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if was_armed then
      self.repaint;
      if is_header_coordinate (self, ev.button.x, ev.button.y) then
        self.set_expanded (not self.is_expanded);
      end if;
    else
      Guiyom.Widget.Object(self).on_button_release (ev, pointer_context);
    end if;
  end on_button_release;

end Guiyom.Widget.Expander;
