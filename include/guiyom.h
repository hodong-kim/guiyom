/*****************************************************************************
 * guiyom.h
 * Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
 * STRICTLY CONFIDENTIAL & PROPRIETARY
 *****************************************************************************/
#ifndef GUIYOM_H
#define GUIYOM_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Opaque handles. */
typedef struct _GuiyomWidget     guiyom_widget_t;
typedef struct _GuiyomContext    guiyom_context_t;
typedef struct _GuiyomWindow     guiyom_window_t;
typedef struct _GuiyomRadioGroup guiyom_radio_group_t;
typedef struct _GuiyomAdapter    guiyom_adapter_t;
typedef struct _GuiyomEvent      guiyom_event_t;

typedef uint64_t guiyom_listener_id_t;

typedef int32_t guiyom_status_t;

#define GUIYOM_STATUS_OK                 INT32_C(0)
#define GUIYOM_STATUS_INVALID_ARGUMENT   INT32_C(1)
#define GUIYOM_STATUS_INVALID_HANDLE     INT32_C(2)
#define GUIYOM_STATUS_INVALID_STATE      INT32_C(3)
#define GUIYOM_STATUS_CONTRACT_VIOLATION INT32_C(4)
#define GUIYOM_STATUS_OUT_OF_MEMORY      INT32_C(5)
#define GUIYOM_STATUS_EXTERNAL_FAILURE   INT32_C(6)
#define GUIYOM_STATUS_INTERNAL_ERROR     INT32_C(7)

/*
 * Semantic result of one usable-area observation. These values describe the
 * desktop query itself; guiyom_status_t still reports FFI/ownership/lifecycle
 * failure of guiyom_context_query_usable_area().
 */
typedef uint32_t guiyom_usable_area_query_status_t;

#define GUIYOM_USABLE_AREA_AVAILABLE   UINT32_C(0)
#define GUIYOM_USABLE_AREA_UNAVAILABLE UINT32_C(1)
#define GUIYOM_USABLE_AREA_UNSUPPORTED UINT32_C(2)
#define GUIYOM_USABLE_AREA_FAILED      UINT32_C(3)

/*
 * Fixed-size caller-owned result. x/y/width/height are logical desktop
 * coordinates and are meaningful only when status is GUIYOM_USABLE_AREA_AVAILABLE.
 * reserved is always written as zero by Guiyom.
 */
typedef struct {
  guiyom_usable_area_query_status_t status;
  uint32_t                          reserved;
  int64_t                           x;
  int64_t                           y;
  int64_t                           width;
  int64_t                           height;
} guiyom_usable_area_query_result_t;

#define GUIYOM_USABLE_AREA_QUERY_RESULT_INIT \
  { GUIYOM_USABLE_AREA_UNSUPPORTED, UINT32_C(0), \
    INT64_C(0), INT64_C(0), INT64_C(0), INT64_C(0) }

/*
 * Backend-neutral font semantics shared with the Ada Guiyom.Fonts contract.
 * These are native in-process C ABI values, not serialized wire values.
 * Weight uses the common OpenType usWeightClass anchors and Stretch uses the
 * OpenType usWidthClass values directly. Style values are Guiyom-defined fixed
 * 32-bit tags.
 */
typedef uint32_t guiyom_font_weight_t;

#define GUIYOM_FONT_WEIGHT_THIN        UINT32_C(100)
#define GUIYOM_FONT_WEIGHT_EXTRA_LIGHT UINT32_C(200)
#define GUIYOM_FONT_WEIGHT_LIGHT       UINT32_C(300)
#define GUIYOM_FONT_WEIGHT_NORMAL      UINT32_C(400)
#define GUIYOM_FONT_WEIGHT_MEDIUM      UINT32_C(500)
#define GUIYOM_FONT_WEIGHT_SEMI_BOLD   UINT32_C(600)
#define GUIYOM_FONT_WEIGHT_BOLD        UINT32_C(700)
#define GUIYOM_FONT_WEIGHT_EXTRA_BOLD  UINT32_C(800)
#define GUIYOM_FONT_WEIGHT_BLACK       UINT32_C(900)

typedef uint32_t guiyom_font_style_t;

#define GUIYOM_FONT_STYLE_NORMAL  UINT32_C(0)
#define GUIYOM_FONT_STYLE_ITALIC  UINT32_C(1)
#define GUIYOM_FONT_STYLE_OBLIQUE UINT32_C(2)

typedef uint32_t guiyom_font_stretch_t;

#define GUIYOM_FONT_STRETCH_ULTRA_CONDENSED UINT32_C(1)
#define GUIYOM_FONT_STRETCH_EXTRA_CONDENSED UINT32_C(2)
#define GUIYOM_FONT_STRETCH_CONDENSED       UINT32_C(3)
#define GUIYOM_FONT_STRETCH_SEMI_CONDENSED  UINT32_C(4)
#define GUIYOM_FONT_STRETCH_NORMAL          UINT32_C(5)
#define GUIYOM_FONT_STRETCH_SEMI_EXPANDED   UINT32_C(6)
#define GUIYOM_FONT_STRETCH_EXPANDED        UINT32_C(7)
#define GUIYOM_FONT_STRETCH_EXTRA_EXPANDED  UINT32_C(8)
#define GUIYOM_FONT_STRETCH_ULTRA_EXPANDED  UINT32_C(9)

#define GUIYOM_DEFAULT_FONT_SIZE INT64_C(14)

/*
 * Caller-owned font value. family points to caller-owned NUL-terminated string
 * storage and is not copied, retained, reallocated, or freed by this value.
 * A valid description has a non-NULL, non-empty family, a positive logical font
 * size, and only the published Weight, Style, and Stretch constants. The
 * structure owns no resource and requires no constructor, destructor, retain,
 * or release operation.
 */
typedef struct {
  const char            *family;
  int64_t                size;
  guiyom_font_weight_t   weight;
  guiyom_font_style_t    style;
  guiyom_font_stretch_t  stretch;
} guiyom_font_description_t;

#define GUIYOM_FONT_DESCRIPTION_INIT(family_) \
  { (family_), GUIYOM_DEFAULT_FONT_SIZE, GUIYOM_FONT_WEIGHT_NORMAL, \
    GUIYOM_FONT_STYLE_NORMAL, GUIYOM_FONT_STRETCH_NORMAL }

/*
 * In-process ABI representation of Widget Size_Policy.  This is not a wire or
 * serialization format.  All tag fields have a fixed 32-bit representation
 * and all extent values have a fixed signed 64-bit representation.
 *
 * Zero initialization produces the fully unspecified policy.  Finite values
 * must be non-negative.  Only maximum supports explicit unbounded state.
 * Inactive value fields are ignored, but callers must initialize the complete
 * structure and must leave reserved equal to zero.
 */
typedef uint32_t guiyom_optional_extent_kind_t;

#define GUIYOM_OPTIONAL_EXTENT_UNSPECIFIED UINT32_C(0)
#define GUIYOM_OPTIONAL_EXTENT_FINITE      UINT32_C(1)

typedef uint32_t guiyom_policy_maximum_kind_t;

#define GUIYOM_POLICY_MAXIMUM_UNSPECIFIED UINT32_C(0)
#define GUIYOM_POLICY_MAXIMUM_FINITE      UINT32_C(1)
#define GUIYOM_POLICY_MAXIMUM_UNBOUNDED   UINT32_C(2)

typedef struct {
  guiyom_optional_extent_kind_t minimum_kind;
  guiyom_optional_extent_kind_t preferred_kind;
  guiyom_policy_maximum_kind_t  maximum_kind;
  uint32_t                      reserved;
  int64_t                       minimum_value;
  int64_t                       preferred_value;
  int64_t                       maximum_value;
} guiyom_axis_size_policy_t;

typedef struct {
  guiyom_axis_size_policy_t horizontal;
  guiyom_axis_size_policy_t vertical;
} guiyom_size_policy_t;

#define GUIYOM_SIZE_POLICY_INIT {0}

/*
 * Local intent for the Widget's declared border surface. No ancestor lookup.
 * Visible paints it; Hidden retains all border geometry without painting;
 * None removes only the border contribution. Fills, focus, state marks and
 * descendant borders are independent. Not every Widget has such a surface.
 * Width/color source 0 selects the concrete Theme default, 1 an explicit value.
 * Initialize all fields. Theme-source width/rgba must be zero. Width is
 * nonnegative logical units. Explicit color is exact packed 0xRRGGBBAA.
 */
typedef uint32_t guiyom_border_display_t;
typedef uint32_t guiyom_border_source_t;
typedef uint32_t guiyom_border_surface_t;
#define GUIYOM_BORDER_VISIBLE UINT32_C(0)
#define GUIYOM_BORDER_HIDDEN  UINT32_C(1)
#define GUIYOM_BORDER_NONE    UINT32_C(2)
#define GUIYOM_BORDER_THEME   UINT32_C(0)
#define GUIYOM_BORDER_EXPLICIT UINT32_C(1)
#define GUIYOM_NO_BORDER_SURFACE      UINT32_C(0)
#define GUIYOM_PAINTED_BORDER_SURFACE UINT32_C(1)
#define GUIYOM_INSET_BORDER_SURFACE   UINT32_C(2)
typedef struct {
  guiyom_border_display_t display;
  guiyom_border_source_t width_source;
  guiyom_border_source_t color_source;
  uint32_t rgba;
  int64_t width;
} guiyom_border_policy_t;
#define GUIYOM_BORDER_POLICY_INIT {0}

typedef int32_t guiyom_event_type_t;

#define GUIYOM_EVENT_NONE                 INT32_C(0)
#define GUIYOM_EVENT_WINDOW_REALIZED      INT32_C(1)
#define GUIYOM_EVENT_WINDOW_REDRAW_NEEDED INT32_C(2)
#define GUIYOM_EVENT_WINDOW_CLOSE         INT32_C(3)
#define GUIYOM_EVENT_WINDOW_RESIZE        INT32_C(4)
#define GUIYOM_EVENT_MOUSE_BUTTON_PRESS   INT32_C(5)
#define GUIYOM_EVENT_MOUSE_BUTTON_RELEASE INT32_C(6)
#define GUIYOM_EVENT_MOUSE_WHEEL          INT32_C(7)
#define GUIYOM_EVENT_MOUSE_MOTION         INT32_C(8)
#define GUIYOM_EVENT_MOUSE_ENTER          INT32_C(9)
#define GUIYOM_EVENT_MOUSE_LEAVE          INT32_C(10)
#define GUIYOM_EVENT_MOUSE_CANCEL         INT32_C(11)
#define GUIYOM_EVENT_KEY_PRESS            INT32_C(12)
#define GUIYOM_EVENT_KEY_RELEASE          INT32_C(13)
#define GUIYOM_EVENT_KEY_CANCEL           INT32_C(14)
#define GUIYOM_EVENT_FOCUS_IN             INT32_C(15)
#define GUIYOM_EVENT_FOCUS_OUT            INT32_C(16)
#define GUIYOM_EVENT_INPUT_RESET          INT32_C(17)
#define GUIYOM_EVENT_RECOVERY_TICK        INT32_C(18)
#define GUIYOM_EVENT_SYSTEM_ERROR         INT32_C(19)

typedef bool (*guiyom_event_callback_t) (guiyom_widget_t      *sender,
                                         const guiyom_event_t *event,
                                         void                 *user_data);

/*
 * handler and user_data are borrowed exactly as supplied. Returning true
 * consumes the event and stops later listeners for that dispatch. Registration
 * returns 0 when handler is NULL or event_type is outside guiyom_event_type_t.
 * Removing a listener closes new admission but does not join an invocation that
 * was already admitted; callers must synchronize reclamation of callback code
 * and user_data with any concurrent dispatch. Guiyom never frees user_data.
 */
guiyom_listener_id_t
guiyom_widget_add_listener (guiyom_widget_t        *widget,
                            guiyom_event_type_t     event_type,
                            guiyom_event_callback_t handler,
                            void                   *user_data);

void guiyom_widget_remove_listener (guiyom_widget_t     *widget,
                                    guiyom_event_type_t  event_type,
                                    guiyom_listener_id_t id);

/* ==========================================================================
 * [System & Core]
 * ========================================================================== */
/*
 * Bootstrap/finalize the standalone Ada library runtime. Call guiyom_init()
 * once before using other Guiyom C API functions and call guiyom_finalize()
 * once after every Guiyom object has been released. These functions do not
 * create or own a Guiyom Runtime, Session, Window, or event loop.
 */
void guiyom_init (void);
void guiyom_finalize (void);

/*
 * Creates one explicit application-host owner. On success, *context_out is a
 * live context. On failure, *context_out is normally NULL; if rollback cannot
 * complete, a non-NULL cleanup owner is retained and must be passed to
 * guiyom_context_destroy() until that operation releases it. context_out must
 * point to NULL on entry.
 *
 * The context owns one target-selected default Runtime composition, one Session
 * that leases that Runtime, one internal event loop, and the adapter joining the
 * Session to that loop. Creation, iteration, and destruction must occur on the
 * creating thread because the owned event loop is thread-affine.
 */
guiyom_status_t guiyom_context_create (guiyom_context_t **context_out);

/*
 * Releases a context in dependency order. On success, *context is set to NULL.
 * On failure, the handle remains non-NULL while cleanup ownership is retained
 * and the caller may retry destruction from the creating thread.
 */
guiyom_status_t guiyom_context_destroy (guiyom_context_t **context);

/*
 * Processes one bounded event-loop opportunity. timeout_ms is 0 for an
 * immediate poll or a positive maximum wait in milliseconds. Negative values
 * are rejected. dispatched_out is required.
 */
guiyom_status_t guiyom_context_iterate (guiyom_context_t *context,
                                        int64_t           timeout_ms,
                                        bool             *dispatched_out);

/*
 * Returns one bounded current observation of the finite logical desktop area
 * usable for ordinary top-level placement at logical desktop point (x, y).
 * result_out is required and is initialized before handle validation.
 *
 * GUIYOM_STATUS_OK means the query operation returned normally; inspect
 * result_out->status for Available/Unavailable/Unsupported/Failed semantics.
 * No monitor/output object or native handle is retained by this call.
 */
guiyom_status_t guiyom_context_query_usable_area (
  guiyom_context_t                  *context,
  int64_t                            x,
  int64_t                            y,
  guiyom_usable_area_query_result_t *result_out);

/* Release Guiyom-owned strings; passing NULL is allowed. */
void guiyom_string_free (char *text);

/* ==========================================================================
 * [Window]
 * ========================================================================== */
/*
 * Backend-neutral Window role selected once at creation. Ordinary creation maps
 * to Guiyom's default decorated top-level policy. The auxiliary role is the
 * complete non-activating policy; individual native hints are not exposed.
 */
typedef uint32_t guiyom_window_creation_role_t;

#define GUIYOM_WINDOW_CREATION_ROLE_ORDINARY UINT32_C(0)
#define GUIYOM_WINDOW_CREATION_ROLE_NON_ACTIVATING_AUXILIARY \
  UINT32_C(1)

/*
 * Creates a top-level Window owned by context. window_out must point to NULL on
 * entry. width and height must be positive. role must be one of the published
 * guiyom_window_creation_role_t values. accepted_out is required and is cleared
 * before ordinary validation.
 *
 * GUIYOM_STATUS_OK with *accepted_out == true means the requested role was
 * admitted and *window_out contains a live generational Window facade.
 * GUIYOM_STATUS_OK with false means the active Display cannot implement the
 * requested role; no Window identity or native resource was admitted and
 * *window_out remains NULL. Other status values report C facade/lifetime or
 * construction failure.
 *
 * A context cannot be destroyed while any guiyom_window_t facade remains live.
 * width and height are the initial logical client extent. Window creation does
 * not request an absolute desktop position; initial native placement belongs to
 * the active backend/window system.
 */
guiyom_status_t guiyom_window_create (
  guiyom_context_t              *context,
  int                            width,
  int                            height,
  const char                    *title,
  guiyom_window_creation_role_t  role,
  bool                          *accepted_out,
  guiyom_window_t              **window_out);

/* Successful destruction sets *window to NULL. */
guiyom_status_t guiyom_window_destroy (guiyom_window_t **window);

/*
 * child must be live and unattached. ownership_transferred_out is required and
 * is cleared before validation. It becomes true whenever structural ownership
 * reached the Window, including the rare case where a later invalidation step
 * fails. Once true, the caller must not destroy child separately regardless of
 * the returned status.
 */
guiyom_status_t guiyom_window_add_child (
  guiyom_window_t *window,
  guiyom_widget_t *child,
  bool            *ownership_transferred_out);

guiyom_status_t guiyom_window_set_visible (guiyom_window_t *window, bool state);

/*
 * Requests one positive logical client size for a live Window. accepted_out is
 * required and is cleared before handle validation.
 *
 * GUIYOM_STATUS_OK with *accepted_out == true means the active Display accepted
 * the one-shot native client-size request. GUIYOM_STATUS_OK with false means
 * the active Display does not support client-size requests; no size-control
 * revision or DCTR work is committed in that case. A successful request is not a
 * guarantee that an external window manager/compositor will apply the exact
 * requested size.
 */
guiyom_status_t guiyom_window_request_client_size (
  guiyom_window_t *window,
  int64_t          width,
  int64_t          height,
  bool            *accepted_out);

/*
 * Requests one absolute logical desktop position for a live Window.
 * accepted_out is required and is cleared before handle validation.
 *
 * GUIYOM_STATUS_OK with *accepted_out == true means the active Display accepted
 * the generic position request. GUIYOM_STATUS_OK with false means the active
 * Display does not support absolute position requests; no position target is
 * committed in that case. Other status values report C facade/lifetime failure.
 */
guiyom_status_t guiyom_window_request_position (guiyom_window_t *window,
                                                int64_t          x,
                                                int64_t          y,
                                                bool            *accepted_out);

/*
 * Registers a Window event listener and writes a nonzero listener ID on success.
 * The callback sender is the borrowed underlying Window Widget for that callback
 * only; it is not the owning guiyom_window_t facade and must not be destroyed.
 * Callback/user_data lifetime follows guiyom_widget_add_listener().
 */
guiyom_status_t guiyom_window_add_listener (
  guiyom_window_t        *window,
  guiyom_event_type_t     event_type,
  guiyom_event_callback_t handler,
  void                   *user_data,
  guiyom_listener_id_t   *listener_id_out);

guiyom_status_t guiyom_window_remove_listener (guiyom_window_t     *window,
                                               guiyom_event_type_t  event_type,
                                               guiyom_listener_id_t id);

/* ==========================================================================
 * [Base Widget]
 * ========================================================================== */
/*
 * child must be live and structurally unattached. ownership_transferred_out is
 * required and is cleared before validation. It becomes true once structural
 * ownership leaves the caller, including a later post-attach failure. Once
 * true, the caller must not destroy child separately regardless of status.
 */
guiyom_status_t guiyom_widget_add_child (
  guiyom_widget_t *parent,
  guiyom_widget_t *child,
  bool            *ownership_transferred_out);
void guiyom_widget_destroy (guiyom_widget_t *widget);
void guiyom_widget_set_visible (guiyom_widget_t *widget, bool state);

/*
 * All require a live borrowed Widget. Nondefault intent on a Widget with
 * no declared surface is INVALID_ARGUMENT. Equal assignments schedule nothing.
 * Getters leave output unchanged on failure. Reset restores Theme defaults.
 * Internal failures are not INVALID_ARGUMENT; an invalidation failure can
 * occur after intent committed. No new ownership, allocation, clipping, hit
 * region or native decoration.
 */
guiyom_status_t guiyom_widget_set_border_policy(
  guiyom_widget_t *widget, const guiyom_border_policy_t *policy);
guiyom_status_t guiyom_widget_get_border_policy(
  guiyom_widget_t *widget, guiyom_border_policy_t *policy_out);
guiyom_status_t guiyom_widget_reset_border_policy(guiyom_widget_t *widget);
guiyom_status_t guiyom_widget_get_border_surface(
  guiyom_widget_t *widget, guiyom_border_surface_t *surface_out);

/*
 * Size Policy is persistent logical Widget intent.  Set and clear do not
 * directly change geometry; the policy is applied by a later layout pass.
 * Getter output is caller-owned value storage and requires no free operation.
 * These APIs do not request or constrain native top-level Window size.
 */
bool guiyom_widget_set_size_policy (
  guiyom_widget_t            *widget,
  const guiyom_size_policy_t *policy);
bool guiyom_widget_get_size_policy (
  guiyom_widget_t      *widget,
  guiyom_size_policy_t *policy_out);
bool guiyom_widget_clear_size_policy (guiyom_widget_t *widget);

/* ==========================================================================
 * [Interactive Controls] Button, Switch, CheckBox, RadioButton
 * ========================================================================== */
guiyom_widget_t *guiyom_widget_button_create (const char *text);
void guiyom_widget_button_set_text (guiyom_widget_t *button, const char *text);

guiyom_widget_t *guiyom_widget_switch_create (const char *text);
guiyom_widget_t *guiyom_widget_check_box_create (const char *text);
bool             guiyom_widget_toggle_is_checked (guiyom_widget_t *toggle);
void guiyom_widget_toggle_set_checked (guiyom_widget_t *toggle, bool state);

/*
 * A newly created group owns one caller reference. Radio buttons retain the
 * group while attached, so the caller may release its reference afterwards.
 */
guiyom_radio_group_t *guiyom_radio_group_create (void);
guiyom_radio_group_t *guiyom_radio_group_ref (guiyom_radio_group_t *group);
void guiyom_radio_group_unref (guiyom_radio_group_t *group);

guiyom_widget_t *guiyom_widget_radio_button_create (
  const char *text, guiyom_radio_group_t *group);

/* ==========================================================================
 * [Inputs & Data] ComboBox, TextField
 * ========================================================================== */
guiyom_widget_t *guiyom_widget_combo_box_create (void);
void             guiyom_widget_combo_box_add_item (guiyom_widget_t *combo_box,
                                                   const char      *text);
void
guiyom_widget_combo_box_clear_items (guiyom_widget_t *combo_box);
void guiyom_widget_combo_box_set_selected_index (guiyom_widget_t *combo_box,
                                                 int              index);
int  guiyom_widget_combo_box_get_selected_index (guiyom_widget_t *combo_box);

/* Release the returned string with guiyom_string_free(). */
char *guiyom_widget_combo_box_get_selected_text (guiyom_widget_t *combo_box);

guiyom_widget_t *guiyom_widget_text_field_create (const char *initial_text);
void guiyom_widget_text_field_set_text (guiyom_widget_t *text_field,
                                          const char      *text);

/* Release the returned string with guiyom_string_free(). */
char *guiyom_widget_text_field_get_text (guiyom_widget_t *text_field);

/* ==========================================================================
 * [Containers] Frame, Expander, ScrollViewport, Layouts
 * ========================================================================== */
guiyom_widget_t *guiyom_widget_expander_create (const char *title);
/*
 * A non-NULL child must be live and structurally unattached. A NULL child
 * clears owned content and transfers no new ownership. ownership_transferred_out
 * is required and follows guiyom_widget_add_child(): once true, the caller
 * must not
 * destroy child separately even if the returned status is not OK.
 */
guiyom_status_t guiyom_widget_expander_set_content (
  guiyom_widget_t *expander,
  guiyom_widget_t *child,
  bool            *ownership_transferred_out);
void             guiyom_widget_expander_set_expanded (guiyom_widget_t *expander,
                                                      bool             state);
bool             guiyom_widget_expander_is_expanded (guiyom_widget_t *expander);

/* Non-scrolling Theme border. Add at most one child with widget_add_child.
 * No implicit padding or viewport clip; ordinary child ownership applies. */
guiyom_widget_t *guiyom_widget_frame_create (void);

/* High-level scroll container with independently controlled scrollbar visibility.
 * NEVER hides the scrollbar but does not disable wheel/programmatic scrolling. */
typedef enum {
  GUIYOM_SCROLL_BAR_VISIBILITY_AUTOMATIC = 0,
  GUIYOM_SCROLL_BAR_VISIBILITY_ALWAYS = 1,
  GUIYOM_SCROLL_BAR_VISIBILITY_NEVER = 2
} guiyom_scroll_bar_visibility_t;

guiyom_widget_t *guiyom_widget_scroll_area_create (void);
guiyom_status_t guiyom_widget_scroll_area_set_content (
  guiyom_widget_t *area,
  guiyom_widget_t *child,
  bool            *ownership_transferred_out);
guiyom_status_t guiyom_widget_scroll_area_set_policies (
  guiyom_widget_t              *area,
  guiyom_scroll_bar_visibility_t horizontal,
  guiyom_scroll_bar_visibility_t vertical);

guiyom_widget_t *guiyom_widget_scroll_viewport_create (void);

guiyom_widget_t *guiyom_widget_layout_row_create (void);
guiyom_widget_t *guiyom_widget_layout_column_create (void);
/* Shared content-sized label/value columns. Below their combined natural
 * width, all rows stack label then value. Row indices are 1..4096; zero spacing
 * and padding by default. Empty/one-cell rows are valid. No baseline alignment
 * or paint clipping is implied; final parent allocation remains authoritative.
 * C add_cell requires a detached child and a vacant slot. The required transfer
 * result follows widget_add_child, including failure after ownership transfer. */
#define GUIYOM_FORM_LABEL_CELL UINT32_C(0)
#define GUIYOM_FORM_VALUE_CELL UINT32_C(1)
guiyom_widget_t *guiyom_widget_layout_form_create (void);
guiyom_status_t guiyom_widget_layout_form_add_cell (
  guiyom_widget_t *layout, guiyom_widget_t *child, uint32_t row, uint32_t role,
  bool *ownership_transferred_out);
guiyom_status_t guiyom_widget_layout_form_set_spacing (
  guiyom_widget_t *layout, int64_t spacing);
guiyom_status_t guiyom_widget_layout_form_set_padding (
  guiyom_widget_t *layout, int64_t left, int64_t top, int64_t right, int64_t bottom);

/* Negative spacing is invalid and leaves the layout unchanged. */
void guiyom_widget_layout_box_set_spacing (guiyom_widget_t *layout,
                                           int64_t          spacing);

/*
 * Child grow weight is relationship state owned by a Row or Column Box for one
 * direct child. Add the child first. A zero weight receives no surplus share.
 * Removal
 * or reparenting discards the previous relationship value.  This is not a
 * native Window size request.
 */
bool
guiyom_widget_layout_box_set_child_grow_weight (guiyom_widget_t *layout,
                                                guiyom_widget_t *child,
                                                uint64_t         weight);
bool
guiyom_widget_layout_box_get_child_grow_weight (guiyom_widget_t *layout,
                                                guiyom_widget_t *child,
                                                uint64_t        *weight_out);

/* ==========================================================================
 * [Virtual List View]
 * ========================================================================== */
typedef int (*guiyom_list_view_get_count_cb)(void *user_data);
typedef guiyom_widget_t *(*guiyom_list_view_create_widget_cb)(void *user_data);
typedef void (*guiyom_list_view_bind_widget_cb)(guiyom_widget_t *widget,
                                                int              index,
                                                void            *user_data);

/*
 * All callbacks are required. The callback pointers and user_data are borrowed
 * unchanged until the adapter's final unref; Guiyom never frees user_data.
 * get_count_cb must return a non-negative item count. create_widget_cb must
 * return a non-NULL, live, unattached Guiyom Widget whose ownership transfers
 * to the List_View when adopted. bind_widget_cb receives a borrowed Widget and
 * a one-based index. Callback contract violations are fail-fast and are not
 * coerced to an empty list or ignored binding. Callbacks must return normally;
 * foreign-language exceptions must not unwind across these C function pointers.
 * Returns NULL when any required callback pointer is NULL.
 */
guiyom_adapter_t *guiyom_list_view_adapter_create (
  guiyom_list_view_get_count_cb     get_count_cb,
  guiyom_list_view_create_widget_cb create_widget_cb,
  guiyom_list_view_bind_widget_cb   bind_widget_cb,
  void                             *user_data);

guiyom_adapter_t* guiyom_adapter_ref   (guiyom_adapter_t* adapter);
void              guiyom_adapter_unref (guiyom_adapter_t* adapter);

/* item_height: 0 selects automatic default-font line height plus list padding;
 * positive values select an explicit uniform logical height. Automatic rows
 * require an attached Window to prepare font metrics before presentation. */
guiyom_widget_t* guiyom_widget_list_view_create (guiyom_adapter_t* adapter,
                                                 int               item_height);

void guiyom_widget_list_view_reload (guiyom_widget_t* view);

/*
 * Zero clears selection. A negative index or an index above the current
 * adapter item count is rejected without changing selection.
 */
void guiyom_widget_list_view_set_selected_index (guiyom_widget_t *view,
                                                 int              index);
int  guiyom_widget_list_view_get_selected_index (guiyom_widget_t *view);

/*
 * position is one-based and must be positive; removed and added must be
 * non-negative. Malformed scalar-domain input is ignored. A representable but
 * semantically inconsistent splice remains a contract violation.
 */
void guiyom_widget_list_view_items_changed (guiyom_widget_t *view,
                                            int              position,
                                            int              removed,
                                            int              added);

#ifdef __cplusplus
}
#endif

#endif /* GUIYOM_H */
