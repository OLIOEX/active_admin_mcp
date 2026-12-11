RSpec.describe "the MCP tools" do
  let(:client) { E2E::McpClient.new(url: E2E::AppServer.instance.mcp_url, token: E2E.token) }

  describe "list_resources" do
    it "lists the registered resources with their attributes" do
      resources = client.call_tool("list_resources")["resources"]

      expect(resources.map { |resource| resource["name"] }).to include("Post", "Author")

      post = resources.find { |resource| resource["name"] == "Post" }
      expect(post["table"]).to eq("posts")
      expect(post["attributes"]).to include("title", "body", "slug")
    end

    it "omits sensitive attributes from the admin user" do
      resources = client.call_tool("list_resources")["resources"]
      admin_user = resources.find { |resource| resource["name"] == "AdminUser" }

      expect(admin_user["attributes"]).not_to include("encrypted_password")
      expect(admin_user["attributes"]).not_to include("reset_password_token")
    end
  end

  describe "query" do
    it "filters with Ransack syntax" do
      result = client.call_tool("query", resource: "Post", q: { title_cont: "Earthsea" })

      expect(result["count"]).to eq(1)
      expect(result["records"].first["title"]).to eq("A Wizard of Earthsea")
    end

    it "returns every record when no query is given" do
      result = client.call_tool("query", resource: "Post")

      expect(result["count"]).to eq(3)
    end

    it "honours the limit" do
      result = client.call_tool("query", resource: "Post", limit: 1)

      expect(result["count"]).to eq(1)
      expect(result["records"].length).to eq(1)
    end

    # No example asserts the documented 100-record cap (README: "capped at
    # 100"). With only three Posts seeded, any assertion on the result of a
    # limit above 100 (count, records.length, or absence of an error) would
    # be identical whether the clamp fired or not, so it would pass whether
    # or not the clamp exists - see the final-fix-report for the fuller
    # reasoning. Demonstrating the clamp for real needs >100 seeded records,
    # which is a real cost (seed script size, migrate/seed time on every
    # run) we're not paying just for this.

    it "reports an unregistered resource rather than raising" do
      result = client.call_tool("query", resource: "Nonexistent")

      expect(result["error"]).to eq("Resource not found: Nonexistent")
    end
  end

  describe "describe_form" do
    def attribute(result, name)
      result["attributes"].find { |attribute| attribute["name"] == name }
    end

    context "for a resource that declares its own ActiveAdmin form block" do
      let(:result) { client.call_tool("describe_form", resource: "Review") }

      it "reads the description from the declared form, and says that is where it came from" do
        expect(result["source"]).to eq("form")
        expect(result["attributes"].map { |attribute| attribute["name"] }).to eq(%w[body status])
      end

      it "carries the hint, label and input type the form declared for each field" do
        expect(attribute(result, "body")["hint"]).to eq("Shown beneath the post")
        expect(attribute(result, "status")["label"]).to eq("Moderation status")
        expect(attribute(result, "status")["as"]).to eq("select")
      end

      it "carries the allowed values of a select declared with a literal collection" do
        expect(attribute(result, "status")["collection"]).to eq(%w[pending approved])
      end

      it "annotates each field with the column type it is stored in and the model's presence validation" do
        expect(attribute(result, "body")).to include("type" => "text", "required" => true)
        expect(attribute(result, "status")["type"]).to eq("string")
      end
    end

    context "for a resource that declares no form block" do
      let(:result) { client.call_tool("describe_form", resource: "Post") }

      it "derives the description from the resource's permitted params, and says so" do
        expect(result["source"]).to eq("permit_params")
        expect(result["attributes"].map { |attribute| attribute["name"] }).to eq(%w[title body])
      end

      it "annotates the derived fields from the model just as it does a declared form's" do
        expect(attribute(result, "title")).to include("type" => "string", "required" => true)
      end

      it "describes exactly the fields the create tool will accept, and no others" do
        expect(result["attributes"].map { |attribute| attribute["name"] }).not_to include("slug", "status")
      end
    end

    # Two declaration shapes the rest of the fixture application does not use.
    # Both were wrong when first shipped, and neither could fail against a
    # suite whose every resource declared permit_params as a list.
    context "for a resource declared in the less common shapes" do
      let(:result) { client.call_tool("describe_form", resource: "Assignment") }

      it "resolves a permit_params block that reads controller state, rather than reporting the resource as permitting nothing" do
        expect(result["error"]).to be_nil
        expect(result["attributes"].map { |attribute| attribute["name"] }).to eq(%w[name notes])
      end

      it "falls back to permitted params when the form block leaves its inputs to Formtastic" do
        expect(result["source"]).to eq("permit_params")
      end
    end

    it "reports an association's fields as nested rather than as attributes of the record itself" do
      result = client.call_tool("describe_form", resource: "Review")

      expect(result["attributes"].map { |attribute| attribute["name"] }).not_to include("title")
      expect(result["nested"]).to include("name" => "post", "attributes" => [{ "name" => "title" }])
    end

    it "describes the edit form when asked for it" do
      result = client.call_tool("describe_form", resource: "Post", action: "edit")

      expect(result["action"]).to eq("edit")
      expect(result["error"]).to be_nil
    end

    it "refuses the new form of a resource registered without the create action" do
      result = client.call_tool("describe_form", resource: "Author")

      expect(result["error"]).to eq("Resource is not creatable: Author")
    end

    it "refuses to describe a resource that declares no permitted params, since nothing may be written" do
      result = client.call_tool("describe_form", resource: "Tag")

      expect(result["error"]).to match(/permit_params/)
    end

    it "reports an unregistered resource rather than raising" do
      result = client.call_tool("describe_form", resource: "Nonexistent")

      expect(result["error"]).to eq("Resource not found: Nonexistent")
    end
  end

  describe "create" do
    def posts
      client.call_tool("query", resource: "Post")["records"]
    end

    it "creates a record through the resource's own ActiveAdmin create action, so its callbacks run" do
      result = client.call_tool("create", resource: "Post", attributes: { title: "Mort", body: "The fourth." })

      expect(result["error"]).to be_nil
      expect(result["created"]).to contain_exactly("title", "body")

      created = client.call_tool("query", resource: "Post", q: { id_eq: result["id"] })["records"].first
      expect(created["title"]).to eq("Mort")
      expect(created["slug"]).to eq("mort")
    end

    it "drops an attribute the resource's permitted params do not accept" do
      result = client.call_tool(
        "create",
        resource: "Post",
        attributes: { title: "Mort", slug: "tampered" }
      )

      expect(result["created"]).to eq(["title"])

      created = client.call_tool("query", resource: "Post", q: { id_eq: result["id"] })["records"].first
      expect(created["slug"]).to eq("mort")
    end

    it "reports the model's validation messages and creates nothing when the new record is rejected" do
      result = client.call_tool("create", resource: "Post", attributes: { title: "", body: "No title." })

      expect(result["error"]).to match(/validation/i)
      expect(result["details"]).to include("Title can't be blank")
      expect(posts.length).to eq(3)
    end

    it "creates a record for a resource whose permit_params is a block reading controller state" do
      result = client.call_tool(
        "create",
        resource: "Assignment",
        attributes: { name: "Saturday sort", notes: "Two volunteers" }
      )

      expect(result["error"]).to be_nil

      created = client.call_tool("query", resource: "Assignment", q: { id_eq: result["id"] })["records"].first
      expect(created).to include("name" => "Saturday sort", "notes" => "Two volunteers")
    end

    it "creates a record with only the attributes permit_params names, even when the controller widens resource_params to permit everything" do
      result = client.call_tool(
        "create",
        resource: "Venue",
        attributes: { name: "Guildhall", verified: true }
      )

      expect(result["error"]).to be_nil
      expect(result["created"]).to eq(["name"])

      created = client.call_tool("query", resource: "Venue", q: { id_eq: result["id"] })["records"].first
      expect(created).to include("name" => "Guildhall", "verified" => false)
    end

    it "refuses to create a record for a resource registered without the create action" do
      result = client.call_tool("create", resource: "Author", attributes: { name: "Iain" })

      expect(result["error"]).to eq("Resource is not creatable: Author")
      expect(client.call_tool("query", resource: "Author")["count"]).to eq(2)
    end

    it "refuses to create a record for a resource that declares no permitted params" do
      result = client.call_tool("create", resource: "Tag", attributes: { name: "science-fiction" })

      expect(result["error"]).to match(/permit_params/)

      tags = client.call_tool("query", resource: "Tag")["records"]
      expect(tags.map { |tag| tag["name"] }).to eq(["fantasy"])
    end
  end

  describe "update" do
    let(:post_id) do
      client.call_tool("query", resource: "Post", q: { slug_eq: "small-gods" })["records"].first["id"]
    end

    it "updates a permitted attribute and persists it" do
      result = client.call_tool("update", resource: "Post", id: post_id, attributes: { title: "Pyramids" })

      expect(result["error"]).to be_nil
      expect(result["updated"]).to eq(["title"])

      reread = client.call_tool("query", resource: "Post", q: { id_eq: post_id })["records"].first
      expect(reread["title"]).to eq("Pyramids")
    end

    it "drops an attribute the resource does not permit" do
      result = client.call_tool(
        "update",
        resource: "Post",
        id: post_id,
        attributes: { title: "Hogfather", slug: "tampered" }
      )

      expect(result["updated"]).to eq(["title"])

      reread = client.call_tool("query", resource: "Post", q: { id_eq: post_id })["records"].first
      expect(reread["title"]).to eq("Hogfather")
      expect(reread["slug"]).to eq("small-gods")
    end

    it "updates through the resource's own ActiveAdmin update action, so its callbacks run" do
      client.call_tool("update", resource: "Post", id: post_id, attributes: { title: "Pyramids" })

      reread = client.call_tool("query", resource: "Post", q: { id_eq: post_id })["records"].first
      expect(reread["body"]).to eq("Unrelated. (revised)")
    end

    it "reports the model's validation messages and leaves the record alone when the change is rejected" do
      result = client.call_tool("update", resource: "Post", id: post_id, attributes: { title: "" })

      expect(result["error"]).to match(/validation/i)
      expect(result["details"]).to include("Title can't be blank")

      reread = client.call_tool("query", resource: "Post", q: { id_eq: post_id })["records"].first
      expect(reread["title"]).to eq("Small Gods")
    end

    # `resolve_permitted` gates update as well as create, and the block it
    # resolves is the resource's only statement of what may be written.
    context "for a resource whose permit_params is a block reading controller state" do
      def assignment(name)
        client.call_tool("query", resource: "Assignment", q: { name_eq: name })["records"].first
      end

      it "updates the named record, rather than refusing it as a resource that permits nothing" do
        result = client.call_tool(
          "update",
          resource: "Assignment",
          id: assignment("Saturday sort")["id"],
          attributes: { notes: "Three volunteers" }
        )

        expect(result["error"]).to be_nil
        expect(result["updated"]).to eq(["notes"])
        expect(assignment("Saturday sort")["notes"]).to eq("Three volunteers")
        expect(assignment("Sunday sort")["notes"]).to eq("One volunteer")
      end

      it "drops an attribute neither branch of the block permits" do
        result = client.call_tool(
          "update",
          resource: "Assignment",
          id: assignment("Saturday sort")["id"],
          attributes: { notes: "Three volunteers", secret_note: "tampered" }
        )

        expect(result["updated"]).to eq(["notes"])
        expect(assignment("Saturday sort")["secret_note"]).to eq("Not for the rota")
      end
    end

    context "for a resource whose controller widens resource_params to permit every submitted attribute" do
      def venue(name)
        client.call_tool("query", resource: "Venue", q: { name_eq: name })["records"].first
      end

      it "writes the attributes permit_params names and leaves an attribute outside it unchanged" do
        result = client.call_tool(
          "update",
          resource: "Venue",
          id: venue("Corn Exchange")["id"],
          attributes: { name: "Old Corn Exchange", verified: true }
        )

        expect(result["error"]).to be_nil
        expect(result["updated"]).to eq(["name"])
        expect(venue("Old Corn Exchange")["verified"]).to be(false)
        expect(venue("Drill Hall")["verified"]).to be(false)
      end
    end

    it "refuses to update a resource that declares no permitted params" do
      tag_id = client.call_tool("query", resource: "Tag")["records"].first["id"]

      result = client.call_tool("update", resource: "Tag", id: tag_id, attributes: { name: "tampered" })

      expect(result["error"]).to match(/permit_params/)

      reread = client.call_tool("query", resource: "Tag", q: { id_eq: tag_id })["records"].first
      expect(reread["name"]).to eq("fantasy")
    end

    it "refuses a resource that does not register the update action" do
      author_id = client.call_tool("query", resource: "Author", q: { name_eq: "Terry" })["records"].first["id"]

      result = client.call_tool("update", resource: "Author", id: author_id, attributes: { name: "Terence" })

      expect(result["error"]).to eq("Resource is not editable: Author")
    end

    it "reports a missing record rather than raising" do
      result = client.call_tool("update", resource: "Post", id: 999_999, attributes: { title: "Nope" })

      expect(result["error"]).to eq("Record not found: Post#999999")
    end
  end

  # A block-form permit_params is answered for the request the write is
  # dispatched as. Under the fixture's widened resource_params its answer is
  # the only filter, so answering for any other request writes the wrong set.
  describe "a block-form permit_params that narrows by the action and by whether the write came through MCP" do
    def booking(name)
      client.call_tool("query", resource: "Booking", q: { name_eq: name })["records"].first
    end

    it "creates a record with an attribute the block permits only when the action is create" do
      result = client.call_tool("create", resource: "Booking", attributes: { name: "Winter feast", code: "WF1" })

      expect(result["error"]).to be_nil
      expect(result["created"]).to contain_exactly("name", "code")
      expect(booking("Winter feast")["code"]).to eq("WF1")
    end

    it "does not update an attribute the block permits only when the action is create" do
      client.call_tool(
        "update",
        resource: "Booking",
        id: booking("Harvest supper")["id"],
        attributes: { name: "Autumn supper", code: "tampered" }
      )

      expect(booking("Autumn supper")["code"]).to eq("HS1")
    end

    it "never writes an attribute the block withholds from requests ActiveadminMcp.dispatched? recognises" do
      result = client.call_tool(
        "update",
        resource: "Booking",
        id: booking("Harvest supper")["id"],
        attributes: { name: "Autumn supper", secret_note: "tampered" }
      )

      expect(result["updated"]).to eq(["name"])
      expect(booking("Autumn supper")["secret_note"]).to eq("Allergies on file")
      expect(booking("Spring lunch")["secret_note"]).to eq("Booked by phone")
    end
  end

  # ActiveadminMcp.dispatched? lets host code tell an MCP write from the same
  # write made in the admin UI. The fixture's Venue controller withholds
  # secret_note from MCP writes with a before_action that asks it.
  describe "host code recognising a write made through the MCP server" do
    def venue(name)
      client.call_tool("query", resource: "Venue", q: { name_eq: name })["records"].first
    end

    it "lets a before_action withhold an attribute from an MCP update that permit_params would otherwise allow" do
      client.call_tool(
        "update",
        resource: "Venue",
        id: venue("Corn Exchange")["id"],
        attributes: { name: "Old Corn Exchange", secret_note: "Front door code 9999" }
      )

      expect(venue("Old Corn Exchange")["secret_note"]).to eq("Side door code 1234")
    end

    it "does not treat an admin UI update as an MCP write, even when the browser sends a header named like the marker" do
      browser = E2E::AdminBrowser.new(base_url: E2E::AppServer.instance.base_url).sign_in

      browser.update(
        "/admin/venues/#{venue('Corn Exchange')['id']}",
        { "venue[secret_note]" => "Front door code 9999" },
        headers: { "Activeadmin-Mcp-Dispatch" => "true" }
      )

      expect(venue("Corn Exchange")["secret_note"]).to eq("Front door code 9999")
      expect(venue("Drill Hall")["secret_note"]).to eq("Keys with the caretaker")
    end
  end
end
