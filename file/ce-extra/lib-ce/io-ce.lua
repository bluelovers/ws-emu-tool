-- Guard: depending on the CE build, getFileList returns either bare file
-- names or absolute paths. Only join bare names; never re-join a full path.
local function toFullPath(dir, entry)
	if type(entry) ~= "string" or entry == "" then
		return nil
	end
	if entry:match("^%a:[/\\]") or entry:match("^[/\\][/\\]") then
		return entry
	end
	return dir .. "/" .. entry
end

-- Reusable: detect every *.lua in `dir` and append the paths into `files`.
local function appendDir(files, dir, mask)
	local list = getFileList(dir, mask or "*.lua", false) or {}
	for i = 1, #list do
		local path = toFullPath(dir, list[i])
		if path then
			files[#files + 1] = path
		end
	end
end

return {
	appendDir = appendDir,
	toFullPath = toFullPath,
}
