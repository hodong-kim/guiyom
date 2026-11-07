-- ============================================================================
-- guiyom-adapters-adapter.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget;

package Guiyom.Adapters is

  -- Defines the interface for data adapters used in virtualized list views.
  type List_Adapter is limited interface;

  -- Access type for List_Adapter class-wide objects.
  type List_Adapter_Access is access all List_Adapter'class;

  -- retain/release may be invoked from any thread that creates or destroys
  -- a List_View or captures a short-lived Adapter lifetime snapshot.
  -- Implementations using reference counting must provide thread-safe
  -- semantics.  retain may run while List_View holds its LCBS boundary to
  -- convert a published reference into a temporary lifetime hold; it must be
  -- bounded and must not wait on List_View logical state.  Adapters with
  -- static application lifetime may implement these operations as no-op.

  -- Increments the reference count of the adapter instance.
  procedure retain  (self : in out List_Adapter) is abstract;

  -- Decrements the reference count of the adapter instance.
  procedure release (self : in out List_Adapter) is abstract;

  -- Returns the total number of data items managed by the adapter.
  function get_item_count (self : List_Adapter) return Natural is abstract;

  --! Creates one row widget for List_View pooling.
  --!
  --! A successful return transfers exclusive ownership of a non-null,
  --! logically live, unattached Widget to the caller.  The returned Widget
  --! must be valid for Guiyom.Widget.destroy if List_View cannot complete
  --! structural adoption.  If this operation raises, no Widget ownership is
  --! transferred.
  --! A List_View keeps its retained adapter alive through logical finalization
  --! of every row successfully adopted from that adapter.
  function create_widget (self : List_Adapter)
    return Guiyom.Widget.Widget_Access is abstract;

  --! Binds data at the specified 1-based index to a List_View-owned Widget.
  --! The Widget is borrowed for the duration of this call; binding does not
  --! transfer or consume Widget ownership.
  procedure bind_widget
    (self   : List_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive) is abstract;

  -- Explicit Prepared capability, not a promise made by ordinary adapters.
  -- Count and index-to-content mapping remain immutable throughout a retain.
  -- create_widget returns an exclusively owned, Alive, detached, non-boundary,
  -- exact built-in childless Label with no layout/paragraph resources.
  -- bind_widget uses content-intent setters only: no measure/arrange/draw,
  -- factory rebinding or resource cleanup. Binding need not run on warm reuse.
  -- List intent reentry and logical destruction remain possible; callers must
  -- reprove authority after callbacks. No callback-purity guarantee is implied.
  type Immutable_Label_List_Adapter is limited interface and List_Adapter;

end Guiyom.Adapters;
