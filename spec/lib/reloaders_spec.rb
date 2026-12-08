require "rails_helper"

RSpec.describe Lookbook::Reloaders do
  let(:directory) { Rails.root.join("../fixtures/to_watch").expand_path.to_s }
  let(:reloaders) { Lookbook::Reloaders.new }
  let(:received) { [] }

  before do
    reloader = Lookbook::Reloaders::Reloader.new(:test, [directory], ["rb"]) { |changes| received << changes }
    reloaders.reloaders.push(reloader)
  end

  def path(name)
    File.join(directory, name)
  end

  def register(modified: [], added: [], removed: [])
    reloaders.register_changes({modified: modified, added: added, removed: removed})
  end

  it "passes the changes to the reloader callback" do
    register(added: [path("alice_preview.rb")])
    reloaders.execute

    expect(received).to eq [{modified: [], added: [path("alice_preview.rb")], removed: []}]
  end

  it "keeps every batch of changes registered between two reloads" do
    register(added: [path("alice_preview.rb")])
    register(modified: [path("bob_preview.rb")])
    register(removed: [path("carol_preview.rb")])
    reloaders.execute

    expect(received).to eq [{
      modified: [path("bob_preview.rb")],
      added: [path("alice_preview.rb")],
      removed: [path("carol_preview.rb")]
    }]
  end

  it "reports a path changed again after being added as modified" do
    register(added: [path("alice_preview.rb")])
    register(modified: [path("alice_preview.rb")])
    reloaders.execute

    expect(received).to eq [{modified: [path("alice_preview.rb")], added: [], removed: []}]
  end

  it "reports a path added again after being removed as modified" do
    register(removed: [path("alice_preview.rb")])
    register(added: [path("alice_preview.rb")])
    reloaders.execute

    expect(received).to eq [{modified: [path("alice_preview.rb")], added: [], removed: []}]
  end

  it "reports a path removed after being added as removed" do
    register(added: [path("alice_preview.rb")])
    register(removed: [path("alice_preview.rb")])
    reloaders.execute

    expect(received).to eq [{modified: [], added: [], removed: [path("alice_preview.rb")]}]
  end

  it "keeps changes registered during a reload for the next one" do
    reloader = Lookbook::Reloaders::Reloader.new(:test, [directory], ["rb"]) do |changes|
      register(added: [path("bob_preview.rb")]) if received.empty?
      received << changes
    end
    reloaders.reloaders.replace([reloader])

    register(added: [path("alice_preview.rb")])
    reloaders.execute
    reloaders.execute

    expect(received.last).to eq({modified: [], added: [path("bob_preview.rb")], removed: []})
  end

  it "clears the changes once reloaded" do
    register(added: [path("alice_preview.rb")])
    reloaders.execute
    reloaders.execute

    expect(received.last).to be_nil
  end
end
