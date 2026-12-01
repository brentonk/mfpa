-- Editorial asides — un-boxed "remark"/"pitfall" blocks and a collapsible
-- "optional" disclosure, replacing distracting Quarto callouts for content that
-- is the author's voice rather than formal mathematical structure. Boxes are
-- reserved for theorems/definitions/examples/exercises/proofs; these are not
-- boxes. Styling lives in mfpa.scss (`.remark` / `.pitfall`); `.optional`
-- reuses `details.answer-block` (see _filters/answer.lua).
--
--   ::: {.remark title="Doing the exercises..."}    -> ◆ teal title + left rule
--   ::: {.pitfall title="Inclusion $\in$ vs $\subseteq$"} -> ▲ red title + left rule
--   ::: {.optional title="Extension to..."}          -> collapsible <details>, "Optional"
--
-- The title is parsed as Markdown inlines so math / @refs / emphasis resolve,
-- mirroring _filters/answer.lua. Using `title=` (not a `## heading` inside the
-- div) keeps these out of the section TOC.

local function md_inlines(s)
  return pandoc.utils.blocks_to_inlines(pandoc.read(s, "markdown").blocks)
end

-- True for any non-HTML target (the print PDF via Typst). For print,
-- remark/pitfall asides become a Typst `mfpa-aside` block (left rule + coloured
-- title; defined in print/paper-override.typ), and `optional` blocks lose their
-- collapsible affordance in favor of a plain bold title. HTML behaviour is
-- unchanged.
local function is_print()
  if quarto and quarto.doc and quarto.doc.is_format then
    return not quarto.doc.is_format("html")
  end
  return FORMAT ~= "html"
end

function Div(el)
  -- Print: margin content (`::: {.aside}` / `.column-margin`) is set inline as
  -- an untitled remark-style aside, as the website already does. Left alone,
  -- a single margin block makes Quarto's Typst book format switch on the
  -- marginalia layout for the WHOLE book (a ~1.6in sidenote column plus
  -- gutters on every page). Must run pre-ast, before Quarto scans for margin
  -- content.
  if is_print() and (el.classes:includes("aside") or el.classes:includes("column-margin")) then
    local blocks = pandoc.List()
    blocks:insert(pandoc.RawBlock("typst", '#mfpa-aside("remark")['))
    blocks:extend(el.content)
    blocks:insert(pandoc.RawBlock("typst", ']'))
    return blocks
  end

  local is_remark   = el.classes:includes("remark")
  local is_pitfall  = el.classes:includes("pitfall")
  local is_optional = el.classes:includes("optional")
  if not (is_remark or is_pitfall or is_optional) then
    return nil
  end

  local title = el.attributes["title"]

  if is_print() then
    -- Remark / pitfall: wrap the content in a Typst content block passed to
    -- mfpa-aside, with the marker + title as its first line. The raw opening
    -- and closing brackets enclose whatever Typst Pandoc writes for the body.
    if is_remark or is_pitfall then
      local kind = is_pitfall and "pitfall" or "remark"
      local blocks = pandoc.List()
      blocks:insert(pandoc.RawBlock("typst", '#mfpa-aside("' .. kind .. '")['))
      if title ~= nil and title ~= "" then
        local titleline = pandoc.List()
        titleline:insert(pandoc.RawInline("typst", '#mfpa-aside-title("' .. kind .. '")['))
        titleline:extend(md_inlines(title))
        titleline:insert(pandoc.RawInline("typst", ']'))
        blocks:insert(pandoc.Para(titleline))
      end
      blocks:extend(el.content)
      blocks:insert(pandoc.RawBlock("typst", ']'))
      return blocks
    end
    -- `.optional` blocks are kept, expanded, with a plain bold title in place
    -- of the collapsible affordance.
    local blocks = pandoc.List()
    if title == nil or title == "" then title = "Optional" end
    local titleline = pandoc.List()
    titleline:extend(md_inlines(title))
    blocks:insert(pandoc.Para({ pandoc.Strong(titleline) }))
    blocks:extend(el.content)
    return blocks
  end

  -- Collapsible "optional / technical" disclosure: same chassis as the answer
  -- block, defaulting to the label "Optional".
  if is_optional then
    if title == nil or title == "" then title = "Optional" end
    local summary = pandoc.List()
    summary:insert(pandoc.RawInline("html",
      '<summary class="answer-summary">' ..
      '<span class="answer-affordance" aria-hidden="true"></span>' ..
      '<span class="answer-label">'))
    summary:extend(md_inlines(title))
    summary:insert(pandoc.RawInline("html", '</span></summary>'))

    local blocks = pandoc.List()
    blocks:insert(pandoc.RawBlock("html", '<details class="answer-block optional">'))
    blocks:insert(pandoc.Plain(summary))
    blocks:insert(pandoc.RawBlock("html", '<div class="answer-body">'))
    blocks:extend(el.content)
    blocks:insert(pandoc.RawBlock("html", '</div></details>'))
    return blocks
  end

  -- Un-boxed remark / pitfall: accent left rule + diamond-marked title.
  local cls = is_pitfall and "pitfall" or "remark"
  local blocks = pandoc.List()
  blocks:insert(pandoc.RawBlock("html", '<div class="' .. cls .. '">'))
  if title ~= nil and title ~= "" then
    local titleline = pandoc.List()
    titleline:insert(pandoc.RawInline("html", '<span class="remark-title">'))
    titleline:extend(md_inlines(title))
    titleline:insert(pandoc.RawInline("html", '</span>'))
    blocks:insert(pandoc.Plain(titleline))
  end
  blocks:extend(el.content)
  blocks:insert(pandoc.RawBlock("html", '</div>'))
  return blocks
end
