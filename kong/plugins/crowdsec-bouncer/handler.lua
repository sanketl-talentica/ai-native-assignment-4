-- CrowdSec Bouncer Plugin for Kong
-- Checks client IPs against CrowdSec LAPI decisions

local http = require "resty.http"
local cjson = require "cjson"

local CrowdSecBouncer = {
  PRIORITY = 3000,
  VERSION = "1.0.0",
}

-- Get real client IP from headers or connection
local function get_client_ip()
  local headers = kong.request.get_headers()
  
  -- Check X-Forwarded-For header first
  local xff = headers["x-forwarded-for"]
  if xff then
    local ips = {}
    for ip in string.gmatch(xff, "[^,]+") do
      table.insert(ips, ip:match("^%s*(.-)%s*$"))  -- trim whitespace
    end
    if #ips > 0 then
      return ips[1]  -- Return first IP (original client)
    end
  end
  
  -- Check X-Real-IP header
  local real_ip = headers["x-real-ip"]
  if real_ip then
    return real_ip
  end
  
  -- Fall back to remote address
  return kong.client.get_forwarded_ip()
end

-- Check if IP is banned in CrowdSec
local function check_crowdsec_decision(ip, api_url, api_key)
  local httpc = http.new()
  httpc:set_timeout(1000)  -- 1 second timeout
  
  local url = api_url .. "/v1/decisions?ip=" .. ip
  
  local res, err = httpc:request_uri(url, {
    method = "GET",
    headers = {
      ["X-Api-Key"] = api_key,
      ["Content-Type"] = "application/json",
    },
  })
  
  if not res then
    kong.log.err("Failed to query CrowdSec LAPI: ", err)
    return false, nil  -- Fail open - allow traffic if LAPI is unreachable
  end
  
  if res.status == 200 then
    local body = res.body or "null"
    local ok, decisions = pcall(cjson.decode, body)
    
    if ok and decisions and type(decisions) == "table" and next(decisions) then
      -- IP is banned
      return true, decisions[1]
    end
  end
  
  return false, nil
end

function CrowdSecBouncer:access(conf)
  local client_ip = get_client_ip()
  
  kong.log.info("[CrowdSec] Checking IP: ", client_ip)
  
  -- Check if IP is banned
  local is_banned, decision = check_crowdsec_decision(
    client_ip,
    conf.crowdsec_lapi_url,
    conf.crowdsec_lapi_key
  )
  
  if is_banned then
    kong.log.warn("[CrowdSec] Blocked IP: ", client_ip, " - Reason: ", decision.type or "unknown")
    
    -- Add custom headers
    kong.response.set_header("X-CrowdSec-Action", "blocked")
    kong.response.set_header("X-CrowdSec-Reason", decision.type or "banned")
    
    -- Return 403 Forbidden
    return kong.response.exit(403, {
      message = "Access denied by security policy",
      blocked_by = "CrowdSec",
    })
  end
  
  -- IP is allowed
  kong.log.info("[CrowdSec] Allowed IP: ", client_ip)
  kong.response.set_header("X-CrowdSec-Action", "allowed")
end

return CrowdSecBouncer
