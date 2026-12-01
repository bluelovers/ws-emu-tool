-- https://forum.cheatengine.org/viewtopic.php?p=5793943
do
  local function register3byte(name)
    local function reader(b0,b1,b2)
      return b0 + b1*256 + b2*65536
    end
    local function writer(value)
      local r=dwordToByteTable(value)
      r[4]=nil
      return r
    end
    local ok, err = pcall(registerCustomTypeLua, name, 3, reader, writer)
  end
  register3byte("3 Bytes")
end
