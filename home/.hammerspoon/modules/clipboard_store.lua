local Store = {}
Store.__index = Store

function Store.open(directory, limit)
  if not hs.fs.attributes(directory) then assert(hs.fs.mkdir(directory)) end
  local path = directory .. "/clipboard.sqlite3"
  local db = assert(hs.sqlite3.open(path))
  if hs.fs.attributes(path, "permissions") ~= "rw-------" then
    local chmod = assert(hs.task.new("/bin/chmod", nil, {"600", path}):start())
    chmod:waitUntilExit()
    assert(chmod:terminationStatus() == 0, "Could not make clipboard history private")
  end
  local trim = string.format([[DELETE FROM clips WHERE id IN
    (SELECT id FROM clips ORDER BY id DESC LIMIT -1 OFFSET %d)]], limit)
  local status = db:exec([[
    CREATE TABLE IF NOT EXISTS clips (
      id INTEGER PRIMARY KEY, signature TEXT UNIQUE NOT NULL, label TEXT NOT NULL,
      preview TEXT, payload BLOB NOT NULL
    );
    CREATE TEMP TRIGGER trim_history AFTER INSERT ON clips BEGIN ]] .. trim .. "; END;" .. trim)
  assert(status == hs.sqlite3.OK, db:errmsg())
  return setmetatable({db = db}, Store)
end

function Store:put(data, label, image)
  local parts = {}
  for kind, value in pairs(data) do
    parts[#parts + 1] = kind .. ":" .. hs.hash.SHA256(value)
  end
  table.sort(parts)
  local payload = assert(hs.plist.writeString(data, true))
  local preview = image and image:setSize({w = 64, h = 64}):encodeAsURLString(false, "PNG")
  local insert = assert(self.db:prepare([[INSERT OR REPLACE INTO clips
    (signature, label, preview, payload) VALUES (?, ?, ?, ?)]]))
  insert:bind_values(table.concat(parts, "\n"), label, preview, nil)
  insert:bind_blob(4, payload)
  local status = insert:step()
  insert:finalize()
  assert(status == hs.sqlite3.DONE, self.db:errmsg())
end

function Store:choices()
  local choices = {}
  for row in self.db:nrows("SELECT id, label, preview FROM clips ORDER BY id DESC") do
    choices[#choices + 1] = {id = row.id, text = row.label,
      image = row.preview and hs.image.imageFromURL(row.preview)}
  end
  return choices
end

function Store:read(id)
  local query = assert(self.db:prepare("SELECT payload FROM clips WHERE id = ?"))
  query:bind(1, id)
  local payload = query:step() == hs.sqlite3.ROW and query:get_value(0)
  query:finalize()
  return payload and hs.plist.readString(payload, true)
end

return Store
