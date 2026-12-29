-- Cuts s to n characters: sketchybar's own max_chars clips the text of rows that are rebuilt
return function(s, n)
  local cut = utf8.len(s) and utf8.len(s) > n and utf8.offset(s, n)
  return cut and s:sub(1, cut - 1) .. "…" or s
end
