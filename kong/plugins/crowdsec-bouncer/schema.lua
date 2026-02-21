-- CrowdSec Bouncer Plugin Schema

return {
  name = "crowdsec-bouncer",
  fields = {
    { config = {
        type = "record",
        fields = {
          { crowdsec_lapi_url = {
              type = "string",
              required = true,
              default = "http://crowdsec-service.kong-api-ns:8080",
          }},
          { crowdsec_lapi_key = {
              type = "string",
              required = true,
              referenceable = true,
          }},
          { fail_open = {
              type = "boolean",
              required = false,
              default = true,
          }},
        },
    }},
  },
}
