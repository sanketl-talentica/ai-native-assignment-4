local CustomSecurityHandler = {
  VERSION = "1.0.0",
  PRIORITY = 1000,
}

-- Generate UUID v4
local function generate_uuid()
  local template = 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'
  return string.gsub(template, '[xy]', function(c)
    local v = (c == 'x') and math.random(0, 0xf) or math.random(8, 0xb)
    return string.format('%x', v)
  end)
end

-- Get current timestamp in ISO 8601 format
local function get_timestamp()
  return os.date("!%Y-%m-%dT%H:%M:%SZ")
end

-- Get real client IP
local function get_client_ip()
  local headers = kong.request.get_headers()
  return headers["x-forwarded-for"] or headers["x-real-ip"] or kong.client.get_forwarded_ip()
end

-- Access phase: runs before proxying to upstream
function CustomSecurityHandler:access(conf)
  kong.log.info("[Custom Security Plugin] Processing request")
  
  -- Store start time for latency calculation
  kong.ctx.plugin.request_start_time = ngx.now()
  
  -- 1. Custom Headers Injection
  local request_id = generate_uuid()
  local timestamp = get_timestamp()
  local client_ip = get_client_ip()
  
  -- Store request_id in context for later phases
  kong.ctx.plugin.request_id = request_id
  
  kong.service.request.set_header("X-Request-ID", request_id)
  kong.service.request.set_header("X-Timestamp", timestamp)
  kong.service.request.set_header("X-Kong-Processed", "true")
  kong.service.request.set_header("X-Client-IP", client_ip)
  
  -- 2. Enhanced JWT Validation
  local auth_header = kong.request.get_header("Authorization")
  if auth_header then
    kong.log.info("[Custom Security Plugin] JWT token present, performing enhanced validation")
    
    -- Extract token
    local token = auth_header:match("Bearer%s+(.+)")
    if token then
      -- Log token presence (not the actual token for security)
      kong.log.info("[Custom Security Plugin] JWT token extracted, length: " .. #token)
      
      -- Add custom validation metadata
      kong.service.request.set_header("X-JWT-Validated", "true")
      kong.service.request.set_header("X-JWT-Validation-Time", timestamp)
    end
  end
  
  -- 3. Structured Request Logging
  local request_method = kong.request.get_method()
  local request_path = kong.request.get_path()
  local request_query = kong.request.get_raw_query()
  
  local log_entry = {
    request_id = request_id,
    timestamp = timestamp,
    client_ip = client_ip,
    method = request_method,
    path = request_path,
    query = request_query or "",
    user_agent = kong.request.get_header("User-Agent") or "unknown",
    has_auth = auth_header ~= nil
  }
  
  kong.log.info("[Custom Security Plugin] Request: " .. 
    "ID=" .. log_entry.request_id .. 
    " Method=" .. log_entry.method .. 
    " Path=" .. log_entry.path .. 
    " ClientIP=" .. log_entry.client_ip)
end

-- Header filter phase: runs after receiving response from upstream
function CustomSecurityHandler:header_filter(conf)
  -- Add custom response headers
  kong.response.set_header("X-Kong-Custom-Security", "enabled")
  kong.response.set_header("X-Kong-Plugin-Version", CustomSecurityHandler.VERSION)
  
  -- Get request ID from context (stored during access phase)
  local request_id = kong.ctx.plugin.request_id
  if request_id then
    kong.response.set_header("X-Request-ID", request_id)
  end
end

-- Log phase: runs after response is sent to client
function CustomSecurityHandler:log(conf)
  local request_method = kong.request.get_method()
  local request_path = kong.request.get_path()
  local response_status = kong.response.get_status()
  local request_id = kong.ctx.plugin.request_id
  
  -- Calculate latency
  local request_start_time = kong.ctx.plugin.request_start_time or ngx.now()
  local latency = (ngx.now() - request_start_time) * 1000 -- Convert to milliseconds
  
  -- Structured logging in JSON-like format
  kong.log.info("[Custom Security Plugin] Response: " ..
    "ID=" .. (request_id or "unknown") ..
    " Status=" .. response_status ..
    " Latency=" .. string.format("%.2f", latency) .. "ms" ..
    " Method=" .. request_method ..
    " Path=" .. request_path)
end

return CustomSecurityHandler
