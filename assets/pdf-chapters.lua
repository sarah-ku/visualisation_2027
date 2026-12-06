-- Keep the individual-topic PDFs in sync with the full book's chapter pages.
function Header(header)
  if FORMAT:match("latex") and header.level == 1 then
    local key = header.identifier:gsub("[^A-Za-z0-9_-]", "")
    return {header, pandoc.RawBlock("latex", "\\CoursePDFPage{" .. key .. "}")}
  end
end

-- The datatype table needs a wide description column for its inline R vectors.
function Table(tbl)
  if not FORMAT:match("latex") or #tbl.colspecs ~= 3 or #tbl.head.rows == 0 then
    return nil
  end
  local cells = tbl.head.rows[1].cells
  if pandoc.utils.stringify(cells[1].contents) == "Datatype"
      and pandoc.utils.stringify(cells[3].contents) == "Beskrivelse" then
    tbl.colspecs = {
      {pandoc.AlignLeft, 0.18},
      {pandoc.AlignLeft, 0.22},
      {pandoc.AlignLeft, 0.60}
    }
    return tbl
  end
end

-- Let long inline R expressions wrap at punctuation without adding hyphens.
-- Keep HTML and the original code text unchanged.
function Code(code)
  if not FORMAT:match("latex") or #code.text < 40 then return nil end
  local latex = pandoc.write(pandoc.Pandoc({pandoc.Plain({code})}), "latex")
  latex = latex:gsub("([,;/(])", "%1\\allowbreak{}")
  return pandoc.RawInline("latex", latex:gsub("%s+$", ""))
end

-- Keep Unicode units and subscripts legible with the book's LaTeX fonts.
function Str(str)
  if not FORMAT:match("latex") then return nil end
  local replacements = {
    ["⁻¹"] = "\\textsuperscript{-1}",
    ["₂"] = "\\textsubscript{2}",
    ["₁"] = "\\textsubscript{1}",
    ["₀"] = "\\textsubscript{0}"
  }
  local needed = false
  for character in pairs(replacements) do
    if str.text:find(character, 1, true) then needed = true end
  end
  if not needed then return nil end
  local latex = pandoc.write(pandoc.Pandoc({pandoc.Plain({str})}), "latex")
  for character, replacement in pairs(replacements) do
    latex = latex:gsub(character, function() return replacement end)
  end
  return pandoc.RawInline("latex", latex:gsub("%s+$", ""))
end

-- The browser accepts encoded fragments; LaTeX needs the actual heading ID.
function Link(link)
  if not FORMAT:match("latex") or link.target:sub(1, 1) ~= "#" then return nil end
  link.target = link.target:gsub("%%(%x%x)", function(hex)
    return string.char(tonumber(hex, 16))
  end)
  return link
end

-- Syntax highlighting can keep a long select() argument list unbreakable.
-- Wrap only bare-column pipeline selections in PDFs; keep HTML code unchanged.
function CodeBlock(block)
  if not FORMAT:match("latex") then return nil end
  local changed = false
  block.text = block.text:gsub("[^\n]+", function(line)
    local prefix, columns, suffix = line:match("^(.-%%>%%%s*select%()([%w_,]+)(%).*)$")
    if prefix and #line > 100 then
      changed = true
      return prefix .. columns:gsub(",", ",\n  ") .. suffix
    end
    return line
  end)
  if changed then return block end
  return nil
end
