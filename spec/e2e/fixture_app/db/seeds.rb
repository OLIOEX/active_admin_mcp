# Restorative by design: the e2e suite's `update` examples rewrite a post's
# title, and the MCP action examples rewrite a post's status (directly and via
# a batch action), and the generated application is cached between runs, so
# seeding has to reset existing rows rather than only create missing ones.
# Records are keyed on stable natural keys (email, slug) that no example
# mutates.

admin_email = ENV.fetch("E2E_ADMIN_EMAIL")
admin_password = ENV.fetch("E2E_ADMIN_PASSWORD")
outsider_email = ENV.fetch("E2E_OUTSIDER_EMAIL")
disabled_email = ENV.fetch("E2E_MCP_DISABLED_EMAIL")

# The second admin user is outside the email domain the MCP server allows, and
# the third is inside it but has MCP switched off, so the suite can prove each
# user requirement refuses a user who has a valid token by every
# authentication method.
{
  admin_email => true,
  outsider_email => true,
  disabled_email => false,
}.each do |email, mcp_enabled|
  AdminUser.find_or_initialize_by(email: email).tap do |user|
    user.password = admin_password
    user.password_confirmation = admin_password
    user.mcp_enabled = mcp_enabled
    user.save!
  end
end

{
  "ursula@example.com" => "Ursula",
  "terry@example.com" => "Terry",
}.each do |email, name|
  Author.find_or_initialize_by(email: email).tap do |author|
    author.name = name
    author.save!
  end
end

{
  "a-wizard-of-earthsea" => ["A Wizard of Earthsea", "The first."],
  "the-tombs-of-atuan" => ["The Tombs of Atuan", "The second."],
  "small-gods" => ["Small Gods", "Unrelated."],
}.each do |slug, (title, body)|
  Post.find_or_initialize_by(slug: slug).tap do |post|
    post.title = title
    post.body = body
    post.status = "draft"
    post.save!
  end
end

# A resource registered without `permit_params`, so the write tools have
# something to refuse. Nothing mutates it: the examples that name it assert it
# is unchanged.
Tag.find_or_initialize_by(name: "fantasy").save!

# Written through the MCP tools by the examples covering a block-form
# `permit_params`, so seeded restoratively on a name no example rewrites. Two
# rows, so an example rewriting one can assert the other was left alone.
# `secret_note` is permitted by neither branch of that block, so an example
# can prove a write never reaches it.
{
  "Saturday sort" => "Two volunteers",
  "Sunday sort" => "One volunteer",
}.each do |name, notes|
  Assignment.find_or_initialize_by(name: name).tap do |assignment|
    assignment.notes = notes
    assignment.secret_note = "Not for the rota"
    assignment.save!
  end
end

# Written by the examples covering a widened `resource_params` and a
# `before_action` that recognises MCP writes. Two rows, so an example rewriting
# one can assert the other was left alone. Neither is `verified`, which is
# outside `permit_params`, so an example can prove a write never reaches it.
{
  "Corn Exchange" => "Side door code 1234",
  "Drill Hall" => "Keys with the caretaker",
}.each do |name, secret_note|
  Venue.find_or_initialize_by(name: name).tap do |venue|
    venue.secret_note = secret_note
    venue.verified = false
    venue.save!
  end
end

# Written by the examples covering a block-form `permit_params` that narrows by
# the action and by `ActiveadminMcp.dispatched?`. Two rows, so an example
# rewriting one can assert the other was left alone.
{
  "Harvest supper" => ["HS1", "Allergies on file"],
  "Spring lunch" => ["SL1", "Booked by phone"],
}.each do |name, (code, secret_note)|
  Booking.find_or_initialize_by(name: name).tap do |booking|
    booking.code = code
    booking.secret_note = secret_note
    booking.save!
  end
end
