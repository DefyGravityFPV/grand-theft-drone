local Auth = {}

local mask = 0xffffffff
local rounds = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

local function rotate(word, bits)
    return ((word >> bits) | (word << (32-bits))) & mask
end

local function wordBytes(word)
    return string.char((word >> 24) & 255, (word >> 16) & 255, (word >> 8) & 255, word & 255)
end

local function sha256(message)
    local digest = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }
    local length = #message
    -- Save bodies are bounded well below the 32-bit byte-length limit.
    message = message .. "\128" .. string.rep("\0", (55-length)%64) .. "\0\0\0\0" .. wordBytes(length*8)
    local words = {}
    for start = 1, #message, 64 do
        for i = 1, 16 do
            local a, b, c, d = string.byte(message, start+(i-1)*4, start+i*4-1)
            words[i] = (a << 24) | (b << 16) | (c << 8) | d
        end
        for i = 17, 64 do
            local a, b = words[i-15], words[i-2]
            local smallA = rotate(a, 7) ~ rotate(a, 18) ~ (a >> 3)
            local smallB = rotate(b, 17) ~ rotate(b, 19) ~ (b >> 10)
            words[i] = (words[i-16]+smallA+words[i-7]+smallB) & mask
        end
        local a, b, c, d, e, f, g, h = table.unpack(digest)
        for i = 1, 64 do
            local s1 = rotate(e, 6) ~ rotate(e, 11) ~ rotate(e, 25)
            local choose = (e & f) ~ ((~e) & g)
            local first = (h+s1+choose+rounds[i]+words[i]) & mask
            local s0 = rotate(a, 2) ~ rotate(a, 13) ~ rotate(a, 22)
            local majority = (a & b) ~ (a & c) ~ (b & c)
            h, g, f, e, d, c, b, a = g, f, e, (d+first) & mask, c, b, a, (first+s0+majority) & mask
        end
        digest[1], digest[2], digest[3], digest[4] = (digest[1]+a) & mask, (digest[2]+b) & mask,
            (digest[3]+c) & mask, (digest[4]+d) & mask
        digest[5], digest[6], digest[7], digest[8] = (digest[5]+e) & mask, (digest[6]+f) & mask,
            (digest[7]+g) & mask, (digest[8]+h) & mask
    end
    for i = 1, #digest do digest[i] = wordBytes(digest[i]) end
    return table.concat(digest)
end

function Auth.hex(bytes)
    return (string.gsub(bytes, ".", function(byte) return string.format("%02x", string.byte(byte)) end))
end

local function unhex(bytes)
    if #bytes%2 == 1 then return end
    return (string.gsub(bytes, "..", function(pair) return string.char(tonumber(pair, 16)) end))
end

function Auth.hmac(key, message)
    if #key > 64 then key = sha256(key) end
    local inner, outer = {}, {}
    for i = 1, 64 do
        local byte = string.byte(key, i) or 0
        inner[i], outer[i] = string.char(byte ~ 0x36), string.char(byte ~ 0x5c)
    end
    return sha256(table.concat(outer) .. sha256(table.concat(inner) .. message))
end

Auth.keyFile = "gtd-save.key"
Auth.maxBody = 4096
Auth.maxRecord = 2*Auth.maxBody+80

local function isKey(key)
    return type(key) == "string" and #key == 64 and not string.find(key, "[^0-9a-f]")
end

local function deviceBinding(storage)
    local binding = storage.saveDeviceBinding and storage.saveDeviceBinding()
    if isKey(binding) then return unhex(binding) end
end

local function scopedKey(seed, binding)
    return binding and Auth.hmac(seed, "GTD device key\0" .. binding) or seed
end

function Auth.readKey(storage, file)
    local mode, key = string.match(file or "", "^GTDKEY1 ([DI])\n([0-9a-f]+)\n$")
    if not isKey(key) then return end
    local binding = mode == "D" and deviceBinding(storage)
    if mode == "D" and not binding then return end
    return scopedKey(unhex(key), binding)
end

function Auth.newKey(storage)
    local key
    if storage.saveEntropy then
        key = storage.saveEntropy()
    else
        -- EdgeTX exposes device/time input, but has no firmware CSPRNG in the Lua API.
        local sample = storage.saveEntropyContext and storage.saveEntropyContext() or ""
        key = Auth.hex(sha256("GTD radio install\0" .. sample .. tostring({}) .. tostring(math.random(0, 1073741823))))
    end
    if not isKey(key) then return end
    local binding = deviceBinding(storage)
    local file = "GTDKEY1 " .. (binding and "D" or "I") .. "\n" .. key .. "\n"
    if storage.write(Auth.keyFile, file) and storage.read(Auth.keyFile) == file then
        return scopedKey(unhex(key), binding), file
    end
end

local function tag(key, name, body)
    return Auth.hex(Auth.hmac(key, "GTDSEALED1\0" .. name .. "\0" .. body))
end

function Auth.seal(key, name, body)
    if #body <= Auth.maxBody then return "GTDSEALED1\n" .. Auth.hex(body) .. "\n" .. tag(key, name, body) .. "\n" end
end

function Auth.open(key, name, file)
    if not key or type(file) ~= "string" or #file > Auth.maxRecord then return end
    local encoded, signed = string.match(file, "^GTDSEALED1\n([0-9a-f]+)\n([0-9a-f]+)\n$")
    if not encoded or #signed ~= 64 then return end
    local body = unhex(encoded)
    if not body or #body > Auth.maxBody then return end
    local expected, different = tag(key, name, body), 0
    for i = 1, #expected do different = different | (string.byte(expected, i) ~ string.byte(signed, i)) end
    if different == 0 then return body end
end

return Auth
