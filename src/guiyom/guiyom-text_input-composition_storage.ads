-- ============================================================================
-- guiyom-text_input-composition_storage.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;

-- Implementation-only immutable composition storage. Logical publication stays
-- with the concrete editor under its LCBS; this package owns no registry or
-- queue.
package Guiyom.Text_Input.Composition_Storage is
  -- This scalar belongs exclusively to the source Text_Document revision
  -- domain. The document-owning caller captures and validates it; storage never
  -- generates or advances revisions. Zero is the absent-revision sentinel.
  subtype Document_Revision is Interfaces.Unsigned_64;
  NO_DOCUMENT_REVISION : constant Document_Revision := 0;

  type Reference_Count is mod 2**32;
  pragma Atomic (Reference_Count);

  type State is record
    reference_count :
      aliased Guiyom.Text_Input.Composition_Storage.Reference_Count
                    := 1;
    document_revision : Guiyom.Text_Input.Composition_Storage.Document_Revision
                      := NO_DOCUMENT_REVISION;
    value : Guiyom.Text_Input.Composition;
  end record;
  type State_Access is access State;

  -- Extends an already pinned immutable value; never acquires from a raw
  -- concurrently published pointer. False reports bounded retain saturation.
  function retain (value : State_Access) return Boolean;

  -- Consumes one already detached ownership hold. Before this potentially
  -- failing release, the caller must clear usable authority in its by-reference
  -- owner or mark it non-retryable. An exact uncertain identity may be retained
  -- as inert failure evidence; it must never be dereferenced or released again.
  procedure release (value : State_Access);
end Guiyom.Text_Input.Composition_Storage;
