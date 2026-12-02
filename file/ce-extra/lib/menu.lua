-- ============================================================================
-- menu.lua — reusable menu-item helpers for ce-extra
-- ============================================================================
-- ensure() centralizes the scan-by-Name-then-create loop every menu entry
-- needs, so callers only declare { name, caption, onClick?, index? }.
-- Existing items are returned untouched (create-once name guard): executing
-- a script again must never duplicate its menu entries.
-- Loaded via dofile() from init.lua; dofile() again is always safe.

-- CE menus are 0-based arrays: walk [0, parent.Count) and match by Name.
local function find(parent, name)
	for i = 0, parent.Count - 1 do
		if parent[i].Name == name then
			return parent[i]
		end
	end
	return nil
end

-- Return the child named opts.name, creating it under `parent` when absent.
-- opts: name, caption, onClick (optional), index (optional insert position;
-- parent.add() is used when index is omitted). An existing item is never
-- mutated, so re-running a script keeps exactly one entry per name.
local function ensure(parent, opts)
	local item = find(parent, opts.name)
	if item ~= nil then
		return item
	end
	item = createMenuItem(parent)
	item.Name = opts.name
	item.Caption = opts.caption
	if opts.onClick ~= nil then
		item.onClick = opts.onClick
	end
	if opts.index ~= nil then
		parent.insert(opts.index, item)
	else
		parent.add(item)
	end
	return item
end

return {
	find = find,
	ensure = ensure,
}
