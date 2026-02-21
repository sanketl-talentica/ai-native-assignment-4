local typedefs = require "kong.db.schema.typedefs"

return {
  name = "custom-security",
  fields = {
    { protocols = typedefs.protocols_http },
    { config = {
        type = "record",
        fields = {
          { log_level = {
              type = "string",
              default = "info",
              one_of = { "debug", "info", "warn", "error" },
          }},
          { add_custom_headers = {
              type = "boolean",
              default = true,
          }},
          { enhanced_jwt_validation = {
              type = "boolean",
              default = true,
          }},
          { structured_logging = {
              type = "boolean",
              default = true,
          }},
        },
    }},
  },
}
