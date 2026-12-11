ActiveadminMcp::Engine.routes.draw do
  post "/", to: "mcp#call"
  get ActiveadminMcp::ProtectedResource::METADATA_PATH, to: "protected_resource#show"
end
