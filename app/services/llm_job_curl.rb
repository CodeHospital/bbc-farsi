# Builds a copy-pasteable `curl` command for the admin "debug" panels so an
# operator can reproduce an LLM call by hand: the llmondemand (llmarkt) job
# request LlmarktSubmitter would send. The API key is left as the
# $LLMARKT_API_KEY shell variable — never printed. No webhook is set, so the
# result is read back with GET /jobs/:id.
class LlmJobCurl
  def self.command(model:, system_prompt:, user_text:, web_tools: LlmarktClient::WEB_TOOLS)
    api_url = Llmarkt.api_url || "https://www.llmondemand.com/api/v1"
    payload = JSON.pretty_generate(
      model:       model,
      model_match: Llmarkt.model_match,
      web_tools:   web_tools,
      prompt:      [ system_prompt, user_text ].join("\n\n")
    )
    <<~SHELL.strip
      curl #{api_url}/jobs \\
        -H "Authorization: Bearer $LLMARKT_API_KEY" \\
        -H 'Content-Type: application/json' \\
        -d @- << 'PAYLOAD'
      #{payload}
      PAYLOAD
    SHELL
  end
end
