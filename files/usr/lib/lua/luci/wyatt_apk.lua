-- Use the same signed-package installation path as LuCI's Software page.
local dispatcher = require "luci.dispatcher"
local fs = require "nixio.fs"
local json = require "luci.jsonc"
local util = require "luci.util"

local function install(path)
    if type(path) ~= "string" or not path:match("^/.*%.apk$") or path:find("%c")
        or fs.lstat(path, "type") ~= "reg" or not fs.access("/usr/bin/apk") then
        return false
    end
    local sid = dispatcher.context.authsession
    if not sid or not dispatcher.test_post_security() then return false end
    local access = util.ubus("session", "access", {
        ubus_rpc_session = sid, scope = "access-group",
        object = "luci-app-package-manager", ["function"] = "write"
    })
    if type(access) ~= "table" or access.access ~= true then return false end
    local output = util.exec("/usr/libexec/package-manager-call install " .. util.shellquote(path))
    local result = output and json.parse(output)
    return type(result) == "table" and result.code == 0
end

return { install = install }
