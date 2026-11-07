/* ========================================================================== */
/* static_link_smoke.c */
/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com> */
/* STRICTLY CONFIDENTIAL & PROPRIETARY */
/* ========================================================================== */
#include <stddef.h>
#include <string.h>
#include "guiyom.h"

_Static_assert(sizeof(guiyom_border_policy_t) == 24,
               "unexpected border policy size");
_Static_assert(offsetof(guiyom_border_policy_t, width) == 16,
               "unexpected border width offset");
_Static_assert(offsetof(guiyom_border_policy_t, rgba) == 12,
               "unexpected packed RGBA offset");
_Static_assert(sizeof(guiyom_border_display_t) == 4 &&
               sizeof(guiyom_border_surface_t) == 4,
               "unexpected border tag widths");
_Static_assert(GUIYOM_BORDER_NONE == 2 &&
               GUIYOM_INSET_BORDER_SURFACE == 2 &&
               GUIYOM_BORDER_EXPLICIT == 1,
               "unexpected border tag values");

_Static_assert(sizeof(guiyom_status_t) == 4,
               "unexpected status width");
_Static_assert(GUIYOM_STATUS_OK == 0 && GUIYOM_STATUS_INTERNAL_ERROR == 7,
               "unexpected public status values");

_Static_assert(sizeof(guiyom_window_creation_role_t) == 4,
               "Window creation role must be 32-bit");
_Static_assert(
  GUIYOM_WINDOW_CREATION_ROLE_ORDINARY == 0 &&
  GUIYOM_WINDOW_CREATION_ROLE_NON_ACTIVATING_AUXILIARY == 1,
  "unexpected Window creation role values");

_Static_assert(sizeof(guiyom_usable_area_query_status_t) == 4,
               "usable-area query status must be 32-bit");
_Static_assert(
  GUIYOM_USABLE_AREA_AVAILABLE == 0 &&
  GUIYOM_USABLE_AREA_UNAVAILABLE == 1 &&
  GUIYOM_USABLE_AREA_UNSUPPORTED == 2 &&
  GUIYOM_USABLE_AREA_FAILED == 3,
  "unexpected usable-area query status values");
_Static_assert(sizeof(guiyom_usable_area_query_result_t) == 40,
               "unexpected usable-area query result size");
_Static_assert(offsetof(guiyom_usable_area_query_result_t, status) == 0,
               "unexpected usable-area status offset");
_Static_assert(offsetof(guiyom_usable_area_query_result_t, reserved) == 4,
               "unexpected usable-area reserved offset");
_Static_assert(offsetof(guiyom_usable_area_query_result_t, x) == 8,
               "unexpected usable-area x offset");
_Static_assert(offsetof(guiyom_usable_area_query_result_t, y) == 16,
               "unexpected usable-area y offset");
_Static_assert(offsetof(guiyom_usable_area_query_result_t, width) == 24,
               "unexpected usable-area width offset");
_Static_assert(offsetof(guiyom_usable_area_query_result_t, height) == 32,
               "unexpected usable-area height offset");

_Static_assert(sizeof(guiyom_font_weight_t) == 4,
               "font weight tag must be 32-bit");
_Static_assert(sizeof(guiyom_font_style_t) == 4,
               "font style tag must be 32-bit");
_Static_assert(sizeof(guiyom_font_stretch_t) == 4,
               "font stretch tag must be 32-bit");
_Static_assert(
  GUIYOM_FONT_WEIGHT_THIN == 100 &&
  GUIYOM_FONT_WEIGHT_EXTRA_LIGHT == 200 &&
  GUIYOM_FONT_WEIGHT_LIGHT == 300 &&
  GUIYOM_FONT_WEIGHT_NORMAL == 400 &&
  GUIYOM_FONT_WEIGHT_MEDIUM == 500 &&
  GUIYOM_FONT_WEIGHT_SEMI_BOLD == 600 &&
  GUIYOM_FONT_WEIGHT_BOLD == 700 &&
  GUIYOM_FONT_WEIGHT_EXTRA_BOLD == 800 &&
  GUIYOM_FONT_WEIGHT_BLACK == 900,
  "unexpected public font weight values");
_Static_assert(
  GUIYOM_FONT_STYLE_NORMAL == 0 &&
  GUIYOM_FONT_STYLE_ITALIC == 1 &&
  GUIYOM_FONT_STYLE_OBLIQUE == 2,
  "unexpected public font style values");
_Static_assert(
  GUIYOM_FONT_STRETCH_ULTRA_CONDENSED == 1 &&
  GUIYOM_FONT_STRETCH_EXTRA_CONDENSED == 2 &&
  GUIYOM_FONT_STRETCH_CONDENSED == 3 &&
  GUIYOM_FONT_STRETCH_SEMI_CONDENSED == 4 &&
  GUIYOM_FONT_STRETCH_NORMAL == 5 &&
  GUIYOM_FONT_STRETCH_SEMI_EXPANDED == 6 &&
  GUIYOM_FONT_STRETCH_EXPANDED == 7 &&
  GUIYOM_FONT_STRETCH_EXTRA_EXPANDED == 8 &&
  GUIYOM_FONT_STRETCH_ULTRA_EXPANDED == 9,
  "unexpected public font stretch values");
_Static_assert(GUIYOM_DEFAULT_FONT_SIZE == 14,
               "unexpected default font size");
_Static_assert(offsetof(guiyom_font_description_t, family) == 0,
               "font family must be the first field");
_Static_assert(sizeof(((guiyom_font_description_t *) 0)->size) == 8,
               "font size must be signed 64-bit");
_Static_assert(offsetof(guiyom_font_description_t, size) >
               offsetof(guiyom_font_description_t, family),
               "font size must follow family");
_Static_assert(offsetof(guiyom_font_description_t, weight) >
               offsetof(guiyom_font_description_t, size),
               "font weight must follow size");
_Static_assert(offsetof(guiyom_font_description_t, style) >
               offsetof(guiyom_font_description_t, weight),
               "font style must follow weight");
_Static_assert(offsetof(guiyom_font_description_t, stretch) >
               offsetof(guiyom_font_description_t, style),
               "font stretch must follow style");

_Static_assert(sizeof(guiyom_event_type_t) == 4,
               "event type must be 32-bit");
_Static_assert(
  GUIYOM_EVENT_NONE == 0 &&
  GUIYOM_EVENT_WINDOW_REALIZED == 1 &&
  GUIYOM_EVENT_WINDOW_REDRAW_NEEDED == 2 &&
  GUIYOM_EVENT_WINDOW_CLOSE == 3 &&
  GUIYOM_EVENT_WINDOW_RESIZE == 4 &&
  GUIYOM_EVENT_MOUSE_BUTTON_PRESS == 5 &&
  GUIYOM_EVENT_MOUSE_BUTTON_RELEASE == 6 &&
  GUIYOM_EVENT_MOUSE_WHEEL == 7 &&
  GUIYOM_EVENT_MOUSE_MOTION == 8 &&
  GUIYOM_EVENT_MOUSE_ENTER == 9 &&
  GUIYOM_EVENT_MOUSE_LEAVE == 10 &&
  GUIYOM_EVENT_MOUSE_CANCEL == 11 &&
  GUIYOM_EVENT_KEY_PRESS == 12 &&
  GUIYOM_EVENT_KEY_RELEASE == 13 &&
  GUIYOM_EVENT_KEY_CANCEL == 14 &&
  GUIYOM_EVENT_FOCUS_IN == 15 &&
  GUIYOM_EVENT_FOCUS_OUT == 16 &&
  GUIYOM_EVENT_INPUT_RESET == 17 &&
  GUIYOM_EVENT_RECOVERY_TICK == 18 &&
  GUIYOM_EVENT_SYSTEM_ERROR == 19,
  "unexpected public event values");

_Static_assert(sizeof(guiyom_optional_extent_kind_t) == 4,
               "optional extent tag must be 32-bit");
_Static_assert(sizeof(guiyom_policy_maximum_kind_t) == 4,
               "maximum tag must be 32-bit");
_Static_assert(sizeof(guiyom_axis_size_policy_t) == 40,
               "unexpected guiyom_axis_size_policy_t size");
_Static_assert(offsetof(guiyom_axis_size_policy_t, minimum_kind) == 0,
               "unexpected minimum_kind offset");
_Static_assert(offsetof(guiyom_axis_size_policy_t, preferred_kind) == 4,
               "unexpected preferred_kind offset");
_Static_assert(offsetof(guiyom_axis_size_policy_t, maximum_kind) == 8,
               "unexpected maximum_kind offset");
_Static_assert(offsetof(guiyom_axis_size_policy_t, reserved) == 12,
               "unexpected reserved offset");
_Static_assert(offsetof(guiyom_axis_size_policy_t, minimum_value) == 16,
               "unexpected minimum_value offset");
_Static_assert(offsetof(guiyom_axis_size_policy_t, preferred_value) == 24,
               "unexpected preferred_value offset");
_Static_assert(offsetof(guiyom_axis_size_policy_t, maximum_value) == 32,
               "unexpected maximum_value offset");
_Static_assert(sizeof(guiyom_size_policy_t) == 80,
               "unexpected guiyom_size_policy_t size");
_Static_assert(offsetof(guiyom_size_policy_t, horizontal) == 0,
               "unexpected horizontal offset");
_Static_assert(offsetof(guiyom_size_policy_t, vertical) == 40,
               "unexpected vertical offset");

typedef struct {
  int get_count_calls;
  int create_widget_calls;
  int bind_widget_calls;
  int callback_error;
} smoke_adapter_state_t;

static int
smoke_get_count (void *user_data)
{
  smoke_adapter_state_t *state = (smoke_adapter_state_t *) user_data;
  if (state == NULL) {
    return -1;
  }
  state->get_count_calls += 1;
  return 0;
}

static guiyom_widget_t *
smoke_create_widget (void *user_data)
{
  smoke_adapter_state_t *state = (smoke_adapter_state_t *) user_data;
  if (state == NULL) {
    return NULL;
  }
  state->create_widget_calls += 1;
  return guiyom_widget_button_create ("C API row");
}

static void
smoke_bind_widget (guiyom_widget_t *widget, int index, void *user_data)
{
  smoke_adapter_state_t *state = (smoke_adapter_state_t *) user_data;
  if (state == NULL) {
    return;
  }
  state->bind_widget_calls += 1;
  if (widget == NULL || index <= 0) {
    state->callback_error = 1;
  }
}

static void
reference_public_api (void)
{
  void (*init_fn)(void) = guiyom_init;
  void (*finalize_fn)(void) = guiyom_finalize;
  guiyom_status_t (*context_create_fn)(guiyom_context_t **) =
    guiyom_context_create;
  guiyom_status_t (*context_destroy_fn)(guiyom_context_t **) =
    guiyom_context_destroy;
  guiyom_status_t (*context_iterate_fn)(guiyom_context_t *, int64_t, bool *) =
    guiyom_context_iterate;
  guiyom_status_t (*context_query_usable_area_fn)(
    guiyom_context_t *, int64_t, int64_t, guiyom_usable_area_query_result_t *) =
      guiyom_context_query_usable_area;
  guiyom_status_t (*window_create_fn)(
    guiyom_context_t *, int, int, const char *, guiyom_window_creation_role_t,
    bool *, guiyom_window_t **) = guiyom_window_create;
  guiyom_status_t (*window_destroy_fn)(guiyom_window_t **) =
    guiyom_window_destroy;
  guiyom_status_t (*window_add_fn)(guiyom_window_t *, guiyom_widget_t *, bool *) =
    guiyom_window_add_child;
  guiyom_status_t (*window_set_visible_fn)(guiyom_window_t *, bool) =
    guiyom_window_set_visible;
  guiyom_status_t (*window_request_client_size_fn)(
    guiyom_window_t *, int64_t, int64_t, bool *) =
      guiyom_window_request_client_size;
  guiyom_status_t (*window_request_position_fn)(
    guiyom_window_t *, int64_t, int64_t, bool *) =
      guiyom_window_request_position;
  guiyom_status_t (*window_add_listener_fn)(
    guiyom_window_t *, guiyom_event_type_t, guiyom_event_callback_t, void *,
    guiyom_listener_id_t *) = guiyom_window_add_listener;
  guiyom_status_t (*window_remove_listener_fn)(
    guiyom_window_t *, guiyom_event_type_t, guiyom_listener_id_t) =
    guiyom_window_remove_listener;
  void (*string_free_fn)(char *) = guiyom_string_free;

  guiyom_listener_id_t (*add_listener_fn)(
    guiyom_widget_t *, guiyom_event_type_t, guiyom_event_callback_t, void *) =
      guiyom_widget_add_listener;
  void (*remove_listener_fn)(
    guiyom_widget_t *, guiyom_event_type_t, guiyom_listener_id_t) =
      guiyom_widget_remove_listener;

  guiyom_status_t (*add_fn)(
    guiyom_widget_t *, guiyom_widget_t *, bool *) = guiyom_widget_add_child;
  void (*destroy_fn)(guiyom_widget_t *) = guiyom_widget_destroy;
  void (*set_visible_fn)(guiyom_widget_t *, bool) =
    guiyom_widget_set_visible;
  bool (*set_policy_fn)(guiyom_widget_t *, const guiyom_size_policy_t *) =
    guiyom_widget_set_size_policy;
  bool (*get_policy_fn)(guiyom_widget_t *, guiyom_size_policy_t *) =
    guiyom_widget_get_size_policy;
  bool (*clear_policy_fn)(guiyom_widget_t *) =
    guiyom_widget_clear_size_policy;

  guiyom_widget_t *(*button_create_fn)(const char *) =
    guiyom_widget_button_create;
  void (*button_set_text_fn)(guiyom_widget_t *, const char *) =
    guiyom_widget_button_set_text;
  guiyom_widget_t *(*switch_create_fn)(const char *) =
    guiyom_widget_switch_create;
  guiyom_widget_t *(*check_box_create_fn)(const char *) =
    guiyom_widget_check_box_create;
  guiyom_radio_group_t *(*radio_group_create_fn)(void) =
    guiyom_radio_group_create;
  guiyom_radio_group_t *(*radio_group_ref_fn)(guiyom_radio_group_t *) =
    guiyom_radio_group_ref;
  void (*radio_group_unref_fn)(guiyom_radio_group_t *) =
    guiyom_radio_group_unref;
  guiyom_widget_t *(*radio_button_create_fn)(
    const char *, guiyom_radio_group_t *) = guiyom_widget_radio_button_create;
  bool (*toggle_is_checked_fn)(guiyom_widget_t *) =
    guiyom_widget_toggle_is_checked;
  void (*toggle_set_checked_fn)(guiyom_widget_t *, bool) =
    guiyom_widget_toggle_set_checked;

  guiyom_widget_t *(*combo_create_fn)(void) =
    guiyom_widget_combo_box_create;
  void (*combo_add_item_fn)(guiyom_widget_t *, const char *) =
    guiyom_widget_combo_box_add_item;
  void (*combo_clear_items_fn)(guiyom_widget_t *) =
    guiyom_widget_combo_box_clear_items;
  void (*combo_set_index_fn)(guiyom_widget_t *, int) =
    guiyom_widget_combo_box_set_selected_index;
  int (*combo_get_index_fn)(guiyom_widget_t *) =
    guiyom_widget_combo_box_get_selected_index;
  char *(*combo_get_text_fn)(guiyom_widget_t *) =
    guiyom_widget_combo_box_get_selected_text;

  guiyom_widget_t *(*text_field_create_fn)(const char *) =
    guiyom_widget_text_field_create;
  void (*text_field_set_text_fn)(guiyom_widget_t *, const char *) =
    guiyom_widget_text_field_set_text;
  char *(*text_field_get_text_fn)(guiyom_widget_t *) =
    guiyom_widget_text_field_get_text;

  guiyom_widget_t *(*expander_create_fn)(const char *) =
    guiyom_widget_expander_create;
  guiyom_status_t (*expander_set_content_fn)(
    guiyom_widget_t *, guiyom_widget_t *, bool *) =
      guiyom_widget_expander_set_content;
  void (*expander_set_expanded_fn)(guiyom_widget_t *, bool) =
    guiyom_widget_expander_set_expanded;
  bool (*expander_is_expanded_fn)(guiyom_widget_t *) =
    guiyom_widget_expander_is_expanded;
  guiyom_widget_t *(*scroll_area_create_fn)(void) =
    guiyom_widget_scroll_area_create;
  guiyom_status_t (*scroll_area_set_content_fn)(
    guiyom_widget_t *, guiyom_widget_t *, bool *) =
      guiyom_widget_scroll_area_set_content;
  guiyom_status_t (*scroll_area_set_policies_fn)(
    guiyom_widget_t *, guiyom_scroll_bar_visibility_t,
    guiyom_scroll_bar_visibility_t) =
      guiyom_widget_scroll_area_set_policies;
  guiyom_widget_t *(*scroll_viewport_create_fn)(void) =
    guiyom_widget_scroll_viewport_create;

  guiyom_widget_t *(*row_create_fn)(void) = guiyom_widget_layout_row_create;
  guiyom_widget_t *(*column_create_fn)(void) =
    guiyom_widget_layout_column_create;
  guiyom_widget_t *(*form_create_fn)(void) = guiyom_widget_layout_form_create;
  guiyom_status_t (*form_add_cell_fn)(
    guiyom_widget_t *, guiyom_widget_t *, uint32_t, uint32_t, bool *) =
      guiyom_widget_layout_form_add_cell;
  guiyom_status_t (*form_spacing_fn)(guiyom_widget_t *, int64_t) =
    guiyom_widget_layout_form_set_spacing;
  guiyom_status_t (*form_padding_fn)(
    guiyom_widget_t *, int64_t, int64_t, int64_t, int64_t) =
      guiyom_widget_layout_form_set_padding;
  void (*box_set_spacing_fn)(guiyom_widget_t *, int64_t) =
    guiyom_widget_layout_box_set_spacing;
  bool (*box_set_grow_fn)(guiyom_widget_t *, guiyom_widget_t *, uint64_t) =
    guiyom_widget_layout_box_set_child_grow_weight;
  bool (*box_get_grow_fn)(
    guiyom_widget_t *, guiyom_widget_t *, uint64_t *) =
      guiyom_widget_layout_box_get_child_grow_weight;

  guiyom_adapter_t *(*adapter_create_fn)(
    guiyom_list_view_get_count_cb,
    guiyom_list_view_create_widget_cb,
    guiyom_list_view_bind_widget_cb,
    void *) = guiyom_list_view_adapter_create;
  guiyom_adapter_t *(*adapter_ref_fn)(guiyom_adapter_t *) =
    guiyom_adapter_ref;
  void (*adapter_unref_fn)(guiyom_adapter_t *) = guiyom_adapter_unref;
  guiyom_widget_t *(*list_view_create_fn)(guiyom_adapter_t *, int) =
    guiyom_widget_list_view_create;
  void (*list_view_reload_fn)(guiyom_widget_t *) =
    guiyom_widget_list_view_reload;
  void (*list_view_set_index_fn)(guiyom_widget_t *, int) =
    guiyom_widget_list_view_set_selected_index;
  int (*list_view_get_index_fn)(guiyom_widget_t *) =
    guiyom_widget_list_view_get_selected_index;
  void (*list_view_items_changed_fn)(guiyom_widget_t *, int, int, int) =
    guiyom_widget_list_view_items_changed;

  (void) form_create_fn;
  (void) form_add_cell_fn;
  (void) form_spacing_fn;
  (void) form_padding_fn;
  (void) init_fn;
  (void) finalize_fn;
  (void) context_create_fn;
  (void) context_destroy_fn;
  (void) context_iterate_fn;
  (void) context_query_usable_area_fn;
  (void) window_create_fn;
  (void) window_destroy_fn;
  (void) window_add_fn;
  (void) window_set_visible_fn;
  (void) window_request_client_size_fn;
  (void) window_request_position_fn;
  (void) window_add_listener_fn;
  (void) window_remove_listener_fn;
  (void) string_free_fn;
  (void) add_listener_fn;
  (void) remove_listener_fn;
  (void) add_fn;
  (void) destroy_fn;
  (void) set_visible_fn;
  (void) set_policy_fn;
  (void) get_policy_fn;
  (void) clear_policy_fn;
  (void) button_create_fn;
  (void) button_set_text_fn;
  (void) switch_create_fn;
  (void) check_box_create_fn;
  (void) radio_group_create_fn;
  (void) radio_group_ref_fn;
  (void) radio_group_unref_fn;
  (void) radio_button_create_fn;
  (void) toggle_is_checked_fn;
  (void) toggle_set_checked_fn;
  (void) combo_create_fn;
  (void) combo_add_item_fn;
  (void) combo_clear_items_fn;
  (void) combo_set_index_fn;
  (void) combo_get_index_fn;
  (void) combo_get_text_fn;
  (void) text_field_create_fn;
  (void) text_field_set_text_fn;
  (void) text_field_get_text_fn;
  (void) expander_create_fn;
  (void) expander_set_content_fn;
  (void) expander_set_expanded_fn;
  (void) expander_is_expanded_fn;
  (void) scroll_area_create_fn;
  (void) scroll_area_set_content_fn;
  (void) scroll_area_set_policies_fn;
  (void) scroll_viewport_create_fn;
  (void) row_create_fn;
  (void) column_create_fn;
  (void) box_set_spacing_fn;
  (void) box_set_grow_fn;
  (void) box_get_grow_fn;
  (void) adapter_create_fn;
  (void) adapter_ref_fn;
  (void) adapter_unref_fn;
  (void) list_view_create_fn;
  (void) list_view_reload_fn;
  (void) list_view_set_index_fn;
  (void) list_view_get_index_fn;
  (void) list_view_items_changed_fn;
}

int
main (void)
{
  guiyom_widget_t *button;
  guiyom_widget_t *frame;
  guiyom_widget_t *scroll_area;
  bool transferred = false;
  guiyom_widget_t *radio;
  guiyom_widget_t *text_field;
  guiyom_widget_t *list_view;
  guiyom_radio_group_t *group;
  guiyom_radio_group_t *group_ref;
  guiyom_adapter_t *adapter;
  smoke_adapter_state_t adapter_state = {0};
  guiyom_font_description_t font =
    GUIYOM_FONT_DESCRIPTION_INIT ("sans-serif");
  char *text;

  if (strcmp (font.family, "sans-serif") != 0 ||
      font.size != GUIYOM_DEFAULT_FONT_SIZE ||
      font.weight != GUIYOM_FONT_WEIGHT_NORMAL ||
      font.style != GUIYOM_FONT_STYLE_NORMAL ||
      font.stretch != GUIYOM_FONT_STRETCH_NORMAL) {
    return 1;
  }

  reference_public_api ();
  guiyom_init ();

  frame = guiyom_widget_frame_create ();
  button = guiyom_widget_button_create ("Framed C API smoke");
  if (frame == NULL || button == NULL ||
      guiyom_widget_add_child (frame, button, &transferred) != GUIYOM_STATUS_OK ||
      !transferred) {
    if (!transferred && button != NULL) guiyom_widget_destroy (button);
    if (frame != NULL) guiyom_widget_destroy (frame);
    guiyom_finalize ();
    return 11;
  }
  {
    guiyom_border_policy_t policy = GUIYOM_BORDER_POLICY_INIT;
    guiyom_border_policy_t result = GUIYOM_BORDER_POLICY_INIT;
    guiyom_border_surface_t surface = GUIYOM_NO_BORDER_SURFACE;
    policy.display = GUIYOM_BORDER_HIDDEN;
    policy.width_source = GUIYOM_BORDER_EXPLICIT;
    policy.width = 3;
    policy.color_source = GUIYOM_BORDER_EXPLICIT;
    policy.rgba = UINT32_C(0xB41B4180);
    if (guiyom_widget_set_border_policy(frame, &policy) != GUIYOM_STATUS_OK ||
        guiyom_widget_get_border_policy(frame, &result) != GUIYOM_STATUS_OK ||
        guiyom_widget_get_border_surface(frame, &surface) != GUIYOM_STATUS_OK ||
        surface != GUIYOM_INSET_BORDER_SURFACE ||
        result.display != GUIYOM_BORDER_HIDDEN || result.width != 3 ||
        result.rgba != policy.rgba) {
      guiyom_widget_destroy(frame);
      guiyom_finalize();
      return 12;
    }
    policy.display = UINT32_MAX;
    if (guiyom_widget_set_border_policy(frame, &policy) !=
          GUIYOM_STATUS_INVALID_ARGUMENT ||
        guiyom_widget_reset_border_policy(frame) != GUIYOM_STATUS_OK ||
        guiyom_widget_get_border_policy(frame, &result) != GUIYOM_STATUS_OK ||
        result.width_source != GUIYOM_BORDER_THEME ||
        result.color_source != GUIYOM_BORDER_THEME ||
        result.display != GUIYOM_BORDER_VISIBLE) {
      guiyom_widget_destroy(frame);
      guiyom_finalize();
      return 13;
    }
  }
  guiyom_widget_destroy (frame);

  {
    guiyom_widget_t *form = guiyom_widget_layout_form_create ();
    guiyom_widget_t *cell = guiyom_widget_button_create ("Form field");
    bool adopted = false;
    if (form == NULL || cell == NULL ||
        guiyom_widget_layout_form_set_spacing (form, 8) != GUIYOM_STATUS_OK ||
        guiyom_widget_layout_form_set_padding (form, 1, 2, 3, 4) != GUIYOM_STATUS_OK ||
        guiyom_widget_layout_form_add_cell
          (form, cell, 1, GUIYOM_FORM_VALUE_CELL, &adopted) != GUIYOM_STATUS_OK ||
        !adopted) {
      if (cell != NULL && !adopted) guiyom_widget_destroy (cell);
      if (form != NULL) guiyom_widget_destroy (form);
      guiyom_finalize ();
      return 1;
    }
    guiyom_widget_destroy (form);
  }


  scroll_area = guiyom_widget_scroll_area_create ();
  button = guiyom_widget_button_create ("Scroll Area C API");
  transferred = false;
  if (scroll_area == NULL || button == NULL ||
      guiyom_widget_scroll_area_set_content
        (scroll_area, button, &transferred) != GUIYOM_STATUS_OK ||
      !transferred ||
      guiyom_widget_scroll_area_set_policies
        (scroll_area, GUIYOM_SCROLL_BAR_VISIBILITY_ALWAYS,
         GUIYOM_SCROLL_BAR_VISIBILITY_NEVER) != GUIYOM_STATUS_OK ||
      guiyom_widget_scroll_area_set_policies
        (scroll_area, (guiyom_scroll_bar_visibility_t) 99,
         GUIYOM_SCROLL_BAR_VISIBILITY_AUTOMATIC) !=
           GUIYOM_STATUS_INVALID_ARGUMENT) {
    if (!transferred && button != NULL) guiyom_widget_destroy (button);
    if (scroll_area != NULL) guiyom_widget_destroy (scroll_area);
    guiyom_finalize ();
    return 14;
  }
  guiyom_widget_destroy (scroll_area);

  button = guiyom_widget_button_create ("C API smoke");
  if (button == NULL) {
    guiyom_finalize ();
    return 1;
  }
  guiyom_widget_destroy (button);

  group = guiyom_radio_group_create ();
  if (group == NULL) {
    guiyom_finalize ();
    return 2;
  }
  group_ref = guiyom_radio_group_ref (group);
  if (group_ref != group) {
    guiyom_radio_group_unref (group);
    guiyom_finalize ();
    return 3;
  }
  radio = guiyom_widget_radio_button_create ("C API radio", group);
  if (radio == NULL) {
    guiyom_radio_group_unref (group_ref);
    guiyom_radio_group_unref (group);
    guiyom_finalize ();
    return 4;
  }
  guiyom_radio_group_unref (group_ref);
  guiyom_radio_group_unref (group);
  guiyom_widget_destroy (radio);

  text_field = guiyom_widget_text_field_create ("C API text");
  if (text_field == NULL) {
    guiyom_finalize ();
    return 5;
  }
  text = guiyom_widget_text_field_get_text (text_field);
  if (text == NULL || strcmp (text, "C API text") != 0) {
    guiyom_string_free (text);
    guiyom_widget_destroy (text_field);
    guiyom_finalize ();
    return 6;
  }
  guiyom_string_free (text);
  guiyom_widget_destroy (text_field);

  if (guiyom_list_view_adapter_create
        (NULL, smoke_create_widget, smoke_bind_widget, &adapter_state) != NULL) {
    guiyom_finalize ();
    return 7;
  }

  adapter = guiyom_list_view_adapter_create
    (smoke_get_count, smoke_create_widget, smoke_bind_widget, &adapter_state);
  if (adapter == NULL) {
    guiyom_finalize ();
    return 8;
  }

  list_view = guiyom_widget_list_view_create (adapter, 20);
  if (list_view == NULL) {
    guiyom_adapter_unref (adapter);
    guiyom_finalize ();
    return 9;
  }

  guiyom_adapter_unref (adapter);
  guiyom_widget_list_view_reload (list_view);
  if (adapter_state.get_count_calls != 1 ||
      adapter_state.create_widget_calls != 0 ||
      adapter_state.bind_widget_calls != 0 ||
      adapter_state.callback_error != 0) {
    guiyom_widget_destroy (list_view);
    guiyom_finalize ();
    return 10;
  }
  guiyom_widget_destroy (list_view);

  guiyom_finalize ();
  return 0;
}
