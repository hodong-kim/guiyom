-- ============================================================================
-- guiyom-renderer.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Unchecked_Deallocation;
with System.Atomic_Operations.Exchange;
with Guiyom.Renderer.Backend;

package body Guiyom.Renderer is

  use type System.Address;
  use type Ada.Containers.Count_Type;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Render_Resources.Image_Kind;

  package Atomic_Exchange_Ops is new System.Atomic_Operations.Exchange
    (Atomic_Type => Atomic_Index);

  NEW_FLAG : constant Atomic_Index := 128;
  IDX_MASK : constant Atomic_Index := 3;

  procedure start_loop
    (self              : aliased in out Context;
     delegate          : Display_Delegate;
     handoff_available : Handoff_Available_Callback := null)
  is
  begin
    if self.worker_task = System.NULL_ADDRESS then
      reset (self);
      self.delegate          := delegate;
      self.handoff_available := handoff_available;
      self.worker_task       := Guiyom.Renderer.Backend.spawn_worker
                            (self'access);
      self.lifecycle.worker_start_count :=
        self.lifecycle.worker_start_count + 1;
    end if;
  end start_loop;

  procedure stop_loop
    (self            : in out Context;
     deferred_target : out Guiyom.Window_Handle) is
  begin
    deferred_target := Guiyom.NULL_WINDOW_HANDLE;

    if self.worker_task /= System.NULL_ADDRESS then
      self.is_shutdown := 1;
      Ada.Synchronous_Task_Control.set_true (self.wakeup_event);
      Guiyom.Renderer.Backend.destroy_worker (self.worker_task);
      self.worker_task                 := System.NULL_ADDRESS;
      self.lifecycle.worker_stop_count :=
        self.lifecycle.worker_stop_count + 1;
    end if;

    self.handoff_mutex.lock;
    begin
      -- Return the exact EBRA target whose retry responsibility would otherwise
      -- be lost by renderer replacement. The caller decides whether that
      -- generated handle still resolves to live Window/LCBS authority.
      deferred_target                   := self.deferred_target;
      self.deferred_target              := Guiyom.NULL_WINDOW_HANDLE;
      self.handoff_notification_pending := False;
    exception
      when others =>
        self.handoff_mutex.unlock;
        raise;
    end;
    self.handoff_mutex.unlock;
    self.handoff_available := null;

    -- Worker ownership is already joined. Resource release is intentionally
    -- outside the slot-role boundary because token cleanup may call providers.
    for idx in self.buffers'range loop
      Guiyom.Render_Commands.clear (self.buffers(idx).batch);
    end loop;
  end stop_loop;

  procedure stop_loop (self : in out Context)
  is
    deferred_target : Guiyom.Window_Handle;
  begin
    stop_loop (self, deferred_target);
  end stop_loop;

  procedure reset (self : in out Context) is
  begin
    -- Lifecycle callers own reset exclusively.  Keep resource cleanup outside
    -- the slot-role boundary, then publish one coherent empty role state.
    for idx in self.buffers'range loop
      Guiyom.Render_Commands.clear (self.buffers(idx).batch);
    end loop;

    self.handoff_mutex.lock;
    begin
      self.deferred_target              := Guiyom.NULL_WINDOW_HANDLE;
      self.handoff_notification_pending := False;
      self.write_idx                    := 0;
      self.read_idx                     := 1;
      self.ready_slot                   := 2;
      self.is_sleeping                  := 0;
      self.is_shutdown                  := 0;
    exception
      when others =>
        self.handoff_mutex.unlock;
        raise;
    end;
    self.handoff_mutex.unlock;
    self.handoff_available := null;
    Ada.Synchronous_Task_Control.set_false (self.wakeup_event);
  end reset;

  function get_write_index (self : Context) return Guiyom.Frame_Index is
  begin
    return Guiyom.Frame_Index(self.write_idx and IDX_MASK);
  end get_write_index;

  procedure try_submit_write
    (self              : in out Context;
     submitted         : out Boolean;
     retry_immediately : out Boolean)
  is
    old_slot         : Atomic_Index;
    candidate_slot   : Atomic_Index;
    ready_index      : Atomic_Index;
    candidate_handle : Guiyom.Window_Handle;
    ready_handle     : Guiyom.Window_Handle;
    accept_candidate : Boolean := False;
    wake_worker      : Boolean := False;
  begin
    submitted         := False;
    retry_immediately := False;
    self.handoff_mutex.lock;
    begin
      if self.is_shutdown = 0 then
        candidate_slot   := self.write_idx and IDX_MASK;
        candidate_handle :=
          self.buffers(Guiyom.Frame_Index(candidate_slot)).target_handle;

        if (self.ready_slot and NEW_FLAG) /= 0 then
          ready_index  := self.ready_slot and IDX_MASK;
          ready_handle :=
            self.buffers(Guiyom.Frame_Index(ready_index)).target_handle;

          if candidate_handle = ready_handle then
            accept_candidate := True;
          elsif candidate_handle /= Guiyom.NULL_WINDOW_HANDLE and then
                self.deferred_target = Guiyom.NULL_WINDOW_HANDLE
          then
            self.deferred_target              := candidate_handle;
            self.handoff_notification_pending := True;
          end if;
        elsif self.deferred_target = Guiyom.NULL_WINDOW_HANDLE or else
              candidate_handle = self.deferred_target
        then
          accept_candidate                  := True;
          self.deferred_target              := Guiyom.NULL_WINDOW_HANDLE;
          self.handoff_notification_pending := False;
        else
          -- A retry wave reached this Surface before the exact priority owner.
          -- Request one coalesced follow-up tick instead of busy-spinning here.
          retry_immediately := True;
        end if;

        if accept_candidate then
          old_slot := Atomic_Exchange_Ops.atomic_exchange
            (self.ready_slot, candidate_slot or NEW_FLAG);
          self.write_idx := old_slot and IDX_MASK;
          submitted      := True;
          wake_worker    := Atomic_Exchange_Ops.atomic_exchange
            (self.is_sleeping, 0) = 1;
        end if;
      end if;
    exception
      when others =>
        self.handoff_mutex.unlock;
        raise;
    end;
    self.handoff_mutex.unlock;

    if wake_worker then
      Ada.Synchronous_Task_Control.set_true (self.wakeup_event);
    end if;
  end try_submit_write;

  procedure submit_write (self : in out Context)
  is
    submitted         : Boolean;
    retry_immediately : Boolean;
  begin
    try_submit_write (self, submitted, retry_immediately);
    if not submitted then
      if retry_immediately then
        raise Program_Error with
          "Guiyom.Renderer: submit_write requires retry scheduling";
      end if;

      raise Program_Error with
        "Guiyom.Renderer: submit_write requires deferral handling";
    end if;
  end submit_write;

  procedure cancel_deferred_target
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     canceled : out Boolean) is
  begin
    canceled := False;
    if handle = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    self.handoff_mutex.lock;
    begin
      if self.deferred_target = handle then
        self.deferred_target              := Guiyom.NULL_WINDOW_HANDLE;
        self.handoff_notification_pending := False;
        canceled                          := True;
      end if;
    exception
      when others =>
        self.handoff_mutex.unlock;
        raise;
    end;
    self.handoff_mutex.unlock;
  end cancel_deferred_target;

  procedure wait_new_frame
    (self             : in out Context;
     idx              : out Guiyom.Frame_Index;
     is_killed        : out Boolean;
     handoff_released : out Boolean;
     handoff_target   : out Guiyom.Window_Handle)
  is
    old_slot      : Atomic_Index;
    frame_ready   : Boolean;
    shutdown_seen : Boolean;
  begin
    handoff_released := False;
    handoff_target   := Guiyom.NULL_WINDOW_HANDLE;

    loop
      frame_ready   := False;
      shutdown_seen := False;

      self.handoff_mutex.lock;
      begin
        if self.is_shutdown = 1 then
          shutdown_seen := True;
        elsif (self.ready_slot and NEW_FLAG) /= 0 then
          old_slot := Atomic_Exchange_Ops.atomic_exchange
            (self.ready_slot, self.read_idx and IDX_MASK);
          if (old_slot and NEW_FLAG) /= 0 then
            self.read_idx    := old_slot and IDX_MASK;
            handoff_released :=
              self.handoff_notification_pending and then
              self.deferred_target /= Guiyom.NULL_WINDOW_HANDLE;
            if handoff_released then
              handoff_target := self.deferred_target;
            end if;
            self.handoff_notification_pending := False;
            frame_ready                       := True;
          end if;
        end if;

        if not shutdown_seen and then not frame_ready then
          old_slot := Atomic_Exchange_Ops.atomic_exchange (self.is_sleeping, 1);
          pragma assert (old_slot = 0 or else old_slot = 1);
        end if;
      exception
        when others =>
          self.handoff_mutex.unlock;
          raise;
      end;
      self.handoff_mutex.unlock;

      if shutdown_seen then
        is_killed := True;
        return;
      elsif frame_ready then
        is_killed := False;
        idx       := Guiyom.Frame_Index(self.read_idx);
        return;
      elsif (self.ready_slot and NEW_FLAG) /= 0 or else
            self.is_shutdown = 1
      then
        old_slot := Atomic_Exchange_Ops.atomic_exchange (self.is_sleeping, 0);
        pragma assert (old_slot = 0 or else old_slot = 1);
        Ada.Synchronous_Task_Control.set_false (self.wakeup_event);
      else
        Ada.Synchronous_Task_Control.suspend_until_true (self.wakeup_event);
      end if;
    end loop;
  end wait_new_frame;

  procedure wait_new_frame
    (self             : in out Context;
     idx              : out Guiyom.Frame_Index;
     is_killed        : out Boolean;
     handoff_released : out Boolean)
  is
    handoff_target : Guiyom.Window_Handle;
  begin
    wait_new_frame
      (self, idx, is_killed, handoff_released, handoff_target);
  end wait_new_frame;

  procedure wait_new_frame
    (self      : in out Context;
     idx       : out Guiyom.Frame_Index;
     is_killed : out Boolean)
  is
    handoff_released : Boolean;
    handoff_target   : Guiyom.Window_Handle;
  begin
    wait_new_frame
      (self, idx, is_killed, handoff_released, handoff_target);
    if handoff_released and then self.handoff_available /= null then
      self.handoff_available
        (self.delegate.user_data, handoff_target);
    end if;
  end wait_new_frame;

  procedure establish_initial_target_generation (self : in out Object'class) is
  begin
    if self.target_generation /= INITIAL_RENDER_TARGET_GENERATION then
      raise Program_Error with
        "Guiyom.Renderer: initial target generation already established";
    end if;

    self.target_generation        := 1;
    self.frame_target_generations :=
      [others => INITIAL_RENDER_TARGET_GENERATION];
  end establish_initial_target_generation;

  procedure advance_target_generation (self : in out Object'class) is
  begin
    if self.target_generation = INITIAL_RENDER_TARGET_GENERATION then
      raise Program_Error with
        "Guiyom.Renderer: target generation is not established";
    elsif self.target_generation = Render_Target_Generation'last then
      raise Program_Error with
        "Guiyom.Renderer: target generation exhausted";
    end if;

    self.target_generation := self.target_generation + 1;
  end advance_target_generation;

  procedure invalidate_target_generation (self : in out Object'class) is
  begin
    -- Revoke only the current target.  Completed slot provenance remains
    -- immutable until that slot is reused, allowing an already-admitted
    -- presentation to finish after a concurrent resize failure.
    self.target_generation := INITIAL_RENDER_TARGET_GENERATION;
  end invalidate_target_generation;

  procedure resize_target_if_needed
    (self   : in out Object'class;
     width  : Integer;
     height : Integer) is
  begin
    if width <= 0 or else height <= 0 then
      raise Program_Error with
        "Guiyom.Renderer: target resize requires positive dimensions";
    elsif self.target_generation = INITIAL_RENDER_TARGET_GENERATION then
      raise Program_Error with
        "Guiyom.Renderer: target resize requires an established generation";
    elsif self.get_width = width and then self.get_height = height then
      return;
    elsif self.target_generation = Render_Target_Generation'last then
      raise Program_Error with
        "Guiyom.Renderer: target generation exhausted";
    end if;

    begin
      self.resize (width, height);
    exception
      when others =>
        invalidate_target_generation (self);
        raise;
    end;

    if self.get_width /= width or else self.get_height /= height then
      invalidate_target_generation (self);
      raise Program_Error with
        "Guiyom.Renderer: target resize did not publish requested dimensions";
    end if;

    advance_target_generation (self);
  end resize_target_if_needed;

  function current_target_generation (self : Object'class)
  return Render_Target_Generation is
  begin
    return self.target_generation;
  end current_target_generation;

  function frame_target_generation
    (self : Object'class;
     idx  : Guiyom.Frame_Index) return Render_Target_Generation is
  begin
    return self.frame_target_generations(idx);
  end frame_target_generation;

  procedure draw_batch
    (self  : in out Object'class;
     batch : Guiyom.Render_Commands.Batch;
     idx   : Guiyom.Frame_Index)
  is
    -- Sandbox defense captures the native renderer state stack depth.
    initial_save_count : Integer;
    target_generation  : Render_Target_Generation;

    procedure validate_triangle_command
      (command : Guiyom.Render_Commands.Command)
    is
      points : constant Guiyom.Render_Commands.Triangle_Points :=
        command.triangle_points;
      area : Long_Float;
    begin
      for point of points loop
        if not point.x'Valid or else not point.y'Valid then
          raise Program_Error with "Guiyom.Renderer: nonfinite triangle point";
        end if;
      end loop;
      -- Widen before subtraction and multiplication, so finite binary32
      -- coordinates cannot overflow the area calculation.
      area :=
        (Long_Float(points(2).x) - Long_Float(points(1).x)) *
        (Long_Float(points(3).y) - Long_Float(points(1).y)) -
        (Long_Float(points(2).y) - Long_Float(points(1).y)) *
        (Long_Float(points(3).x) - Long_Float(points(1).x));
      if area = 0.0 then
        raise Program_Error with "Guiyom.Renderer: degenerate triangle";
      end if;
    end validate_triangle_command;

    procedure validate_corner_command
      (command : Guiyom.Render_Commands.Command)
    is
      radii : constant Guiyom.Render_Commands.Corner_Radii := command.rrc_radii;
      width : constant Float := Float(command.rrcw);
      height : constant Float := Float(command.rrch);
      limit : constant Float := Float'min (width, height);
    begin
      -- Positive membership checks also reject NaN and infinities. Bounding
      -- every radius by the rectangle first keeps subsequent sums finite.
      if command.rrcw <= 0 or else command.rrch <= 0 or else
         command.rrc_border_width < 0 or else
         command.rrcx > Guiyom.Coord'last - command.rrcw or else
         command.rrcy > Guiyom.Coord'last - command.rrch or else
         not (radii.top_left in 0.0 .. limit) or else
         not (radii.top_right in 0.0 .. limit) or else
         not (radii.bottom_right in 0.0 .. limit) or else
         not (radii.bottom_left in 0.0 .. limit)
      then
        raise Program_Error with
          "Guiyom.Renderer: invalid rounded-corner geometry";
      end if;

      if radii.top_left + radii.top_right > width or else
         radii.bottom_left + radii.bottom_right > width or else
         radii.top_left + radii.bottom_left > height or else
         radii.top_right + radii.bottom_right > height
      then
        raise Program_Error with
          "Guiyom.Renderer: overlapping rounded corners";
      end if;
    end validate_corner_command;

    procedure validate_paragraph_command (resource_index : Natural) is
    begin
      if resource_index = 0 or else
         resource_index >
           Guiyom.Render_Resources.length (batch.paragraph_resources)
      then
        raise Program_Error with
          "Guiyom.Renderer: invalid paragraph resource index";
      end if;

      declare
        view : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
          Guiyom.Render_Resources.snapshot
            (batch.paragraph_resources,
             Positive(resource_index));
      begin
        if view.handle = System.NULL_ADDRESS or else
           Guiyom.Provider_Identity.is_null (view.provider) or else
           Guiyom.Provider_Identity.is_null (view.resource_family)
        then
          raise Program_Error with
            "Guiyom.Renderer: invalid paragraph resource snapshot";
        end if;

        if not self.accepts_text_resource_family (view.resource_family) then
          raise Program_Error with
            "Guiyom.Renderer: incompatible paragraph resource family";
        end if;
      end;
    end validate_paragraph_command;

    procedure validate_image_command
      (index      : Natural;
       kind       : Guiyom.Render_Resources.Image_Kind) is
    begin
      if index = 0 or else
         index > Guiyom.Render_Resources.length (batch.image_resources)
      then
        raise Program_Error with
          "Guiyom.Renderer: invalid image resource index";
      end if;

      declare
        view : constant Guiyom.Render_Resources.Image_Resource_View :=
          Guiyom.Render_Resources.snapshot
            (batch.image_resources, Positive(index));
      begin
        if view.handle = System.NULL_ADDRESS or else
           Guiyom.Provider_Identity.is_null (view.provider) or else
           Guiyom.Provider_Identity.is_null (view.resource_family) or else
           view.kind /= kind
        then
          raise Program_Error with
            "Guiyom.Renderer: invalid image resource snapshot";
        end if;

        if view.provider /= self.get_provider_identity then
          raise Program_Error with
            "Guiyom.Renderer: incompatible image resource provider";
        end if;

        if not self.accepts_image_resource_family (view.resource_family) then
          raise Program_Error with
            "Guiyom.Renderer: incompatible image resource family";
        end if;
      end;
    end validate_image_command;

  begin
    -- Reusing a frame slot first revokes all previously published target
    -- provenance.  Failed validation or drawing therefore cannot expose the
    -- old frame under a newer target admission.
    self.frame_target_generations(idx) :=
      INITIAL_RENDER_TARGET_GENERATION;

    for command of batch.commands loop
      case command.action is
        when Guiyom.Render_Commands.Rect =>
          if command.rw < 0 or else command.rh < 0 or else
             command.r_border_width < 0 or else
             command.rx > Guiyom.Coord'last - command.rw or else
             command.ry > Guiyom.Coord'last - command.rh
          then
            raise Program_Error with "Guiyom.Renderer: invalid rectangle";
          end if;
        when Guiyom.Render_Commands.Inset_Rect_Border =>
          if command.border_rect.width <= 0 or else
             command.border_rect.height <= 0 or else
             command.border_width < 0 or else
             command.border_rect.x > Guiyom.Coord'last - command.border_rect.width or else
             command.border_rect.y > Guiyom.Coord'last - command.border_rect.height
          then
            raise Program_Error with "Guiyom.Renderer: invalid inset rectangle border";
          end if;
        when Guiyom.Render_Commands.Inset_Round_Rect =>
          if command.rrw < 0 or else command.rrh < 0 or else
             command.rr_radius < 0 or else command.rr_border_width < 0 or else
             command.rrx > Guiyom.Coord'last - command.rrw or else
             command.rry > Guiyom.Coord'last - command.rrh
          then
            raise Program_Error with "Guiyom.Renderer: invalid inset rounded rectangle";
          end if;
        when Guiyom.Render_Commands.Inset_Round_Rect_Corners =>
          validate_corner_command (command);
        when Guiyom.Render_Commands.Filled_Triangle =>
          validate_triangle_command (command);
        when Guiyom.Render_Commands.Round_Rect_Corners =>
          validate_corner_command (command);
        when Guiyom.Render_Commands.Draw_Paragraph =>
          validate_paragraph_command (command.paragraph_resource_index);
        when Guiyom.Render_Commands.Draw_Selected_Paragraph =>
          validate_paragraph_command (command.selected_paragraph_resource_index);
          if command.selection_rectangles.Is_Empty or else
             command.selection_rectangles.Length >
               Ada.Containers.Count_Type(Guiyom.Render_Commands.MAX_PARAGRAPH_SELECTION_RECTS)
          then
            raise Program_Error with "Guiyom.Renderer: invalid paragraph selection region size";
          end if;
          for rect of command.selection_rectangles loop
            if rect.width <= 0 or else rect.height <= 0 or else
               rect.x > Guiyom.Coord'Last - rect.width or else
               rect.y > Guiyom.Coord'Last - rect.height
            then
              raise Program_Error with "Guiyom.Renderer: invalid paragraph selection rectangle";
            end if;
          end loop;
        when Guiyom.Render_Commands.Draw_Image =>
          validate_image_command
            (command.image_resource_index,
             Guiyom.Render_Resources.Raster_Image);
        when Guiyom.Render_Commands.Draw_SVG =>
          validate_image_command
            (command.svg_resource_index,
             Guiyom.Render_Resources.SVG_Image);
        when others =>
          null;
      end case;
    end loop;

    if self.get_width <= 0 or else self.get_height <= 0 then
      return;
    end if;

    self.begin_frame (idx);

    target_generation := self.target_generation;
    if target_generation = INITIAL_RENDER_TARGET_GENERATION then
      raise Program_Error with
        "Guiyom.Renderer: draw requires a current target generation";
    end if;

    self.save;

    -- Records the baseline stack depth prior to user command execution.
    initial_save_count := self.get_save_count (idx);

    for command of batch.commands loop
      case command.action is
        when Guiyom.Render_Commands.Save =>
          self.save;
        when Guiyom.Render_Commands.Restore =>
          -- Prevents underflow crashes caused by unbalanced Restore commands.
          if self.get_save_count (idx) > initial_save_count then
            self.restore;
          end if;
        when Guiyom.Render_Commands.Scale =>
          self.set_scale (command.scales);
        when Guiyom.Render_Commands.Translate =>
          self.translate (command.tx, command.ty);
        when Guiyom.Render_Commands.Clip_Rect =>
          self.clip_rect (command.cx, command.cy, command.cw, command.ch);
        when Guiyom.Render_Commands.Clear =>
          self.clear (command.clear_color);

        when Guiyom.Render_Commands.Rect =>
          self.set_color (command.r_fill_color);
          self.fill_rect (command.rx, command.ry, command.rw, command.rh);
          if command.r_border_width > 0 then
            self.set_color (command.r_border_color);
            self.draw_rect
              (command.rx, command.ry, command.rw, command.rh,
               command.r_border_width);
          end if;

        when Guiyom.Render_Commands.Inset_Rect_Border =>
          self.set_color (command.border_color);
          self.fill_inset_rect_border (command.border_rect, command.border_width);

        when Guiyom.Render_Commands.Rect_As_Float =>
          self.set_color (command.rf_fill_color);
          self.fill_rect_as_float
            (command.rx_f, command.ry_f, command.rw_f, command.rh_f);

        when Guiyom.Render_Commands.Filled_Triangle =>
          self.set_color (command.triangle_color);
          self.fill_triangle
            (command.triangle_x, command.triangle_y, command.triangle_points);

        when Guiyom.Render_Commands.Round_Rect |
             Guiyom.Render_Commands.Inset_Round_Rect =>
          self.set_color (command.rr_fill_color);
          self.fill_r_rect (command.rrx,
                            command.rry,
                            command.rrw,
                            command.rrh,
                            command.rr_radius);
          if command.rr_border_width > 0 then
            self.set_color (command.rr_border_color);
            if command.action = Guiyom.Render_Commands.Inset_Round_Rect then
              if command.rrw > 0 and then command.rrh > 0 then
                self.fill_inset_r_rect_border
                  ((command.rrx, command.rry, command.rrw, command.rrh),
                   (others => Float'min
                     (Float(command.rr_radius),
                      Float(Guiyom.Coord'min(command.rrw, command.rrh)) / 2.0)),
                   command.rr_border_width);
              end if;
            else
              self.draw_r_rect
                (command.rrx, command.rry, command.rrw, command.rrh,
                 command.rr_radius, command.rr_border_width);
            end if;
          end if;

        when Guiyom.Render_Commands.Round_Rect_Corners |
             Guiyom.Render_Commands.Inset_Round_Rect_Corners =>
          self.set_color (command.rrc_fill_color);
          self.fill_r_rect_corners
            (command.rrcx,
             command.rrcy,
             command.rrcw,
             command.rrch,
             command.rrc_radii);
          if command.rrc_border_width > 0 then
            self.set_color (command.rrc_border_color);
            if command.action = Guiyom.Render_Commands.Inset_Round_Rect_Corners then
              self.fill_inset_r_rect_border
                ((command.rrcx, command.rrcy, command.rrcw, command.rrch),
                 command.rrc_radii, command.rrc_border_width);
            else
              self.draw_r_rect_corners
                (command.rrcx, command.rrcy, command.rrcw, command.rrch,
                 command.rrc_radii, command.rrc_border_width);
            end if;
          end if;

        when Guiyom.Render_Commands.Dashed_Round_Rect =>
          if command.drr_border_width > 0 then
            self.set_color (command.drr_border_color);
            self.draw_dashed_r_rect
              (command.drrx, command.drry, command.drrw, command.drrh,
               command.drr_radius, command.drr_border_width);
          end if;

        when Guiyom.Render_Commands.Line =>
          if command.line_width > 0 then
            self.set_color (command.line_color);
            self.draw_line
              (command.line_x1, command.line_y1,
               command.line_x2, command.line_y2,
               command.line_width);
          end if;

        when Guiyom.Render_Commands.Draw_Paragraph =>
          declare
            view : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
              Guiyom.Render_Resources.snapshot
                (batch.paragraph_resources,
                 Positive(command.paragraph_resource_index));
            guard : Guiyom.Render_Resources.Paragraph_Execution_Guard;
          begin
            Guiyom.Render_Resources.begin_execution
              (batch.paragraph_resources,
               Positive(command.paragraph_resource_index), guard);
            begin
              self.draw_paragraph (view.handle, command.para_x, command.para_y);
            exception
              when others =>
                Guiyom.Render_Resources.end_execution (guard);
                raise;
            end;
            Guiyom.Render_Resources.end_execution (guard);
          end;

        when Guiyom.Render_Commands.Draw_Selected_Paragraph =>
          declare
            view : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
              Guiyom.Render_Resources.snapshot
                (batch.paragraph_resources, Positive(command.selected_paragraph_resource_index));
            guard : Guiyom.Render_Resources.Paragraph_Execution_Guard;
          begin
            Guiyom.Render_Resources.begin_execution
              (batch.paragraph_resources,
               Positive(command.selected_paragraph_resource_index), guard);
            begin
              self.draw_selected_paragraph
                (view.handle, command.selected_para_x, command.selected_para_y,
                 command.selection_rectangles, command.selection_background, command.selection_foreground);
            exception
              when others =>
                Guiyom.Render_Resources.end_execution (guard);
                raise;
            end;
            Guiyom.Render_Resources.end_execution (guard);
          end;

        when Guiyom.Render_Commands.Draw_Image =>
          declare
            view : constant Guiyom.Render_Resources.Image_Resource_View :=
              Guiyom.Render_Resources.snapshot
                (batch.image_resources,
                 Positive(command.image_resource_index));
          begin
            self.draw_image
              (view.handle,
               command.img_x, command.img_y, command.img_w, command.img_h,
               view.color_mode, command.img_foreground);
          end;

        when Guiyom.Render_Commands.Draw_SVG =>
          declare
            view : constant Guiyom.Render_Resources.Image_Resource_View :=
              Guiyom.Render_Resources.snapshot
                (batch.image_resources,
                 Positive(command.svg_resource_index));
          begin
            self.draw_svg
              (view.handle,
               command.svg_x, command.svg_y, command.svg_w, command.svg_h,
               view.color_mode, command.svg_foreground);
          end;

        when others =>
          null;
      end case;
    end loop;

    -- Idempotent rollback: forcefully pops any unclosed Save states
    -- accumulated by malformed command batches, preventing memory leaks.
    self.restore_to_count (idx, initial_save_count);

    self.restore;
    self.end_frame;

    if self.target_generation /= target_generation then
      raise Program_Error with
        "Guiyom.Renderer: target generation changed during frame execution";
    end if;

    self.frame_target_generations(idx) := target_generation;
  exception
    when others =>
      self.frame_target_generations(idx) :=
        INITIAL_RENDER_TARGET_GENERATION;
      raise;
  end draw_batch;

  procedure free (self : in out Renderer_Access)
  is
    procedure deallocate is new Ada.Unchecked_Deallocation
      (Object'class, Renderer_Access);
  begin
    deallocate (self);
  end free;

end Guiyom.Renderer;
