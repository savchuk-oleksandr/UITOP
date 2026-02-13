require "rails_helper"

RSpec.describe Comment, type: :model do
  subject(:comment) { described_class.new(author: author, content: content) }

  let(:author) { "William Shakespeare" }
  let(:content) { "Hello Turbo" }
  let(:normalized_comment) do
    described_class.create!(
      author: "   William Shakespeare   ",
      content: "   Hello Turbo   "
    )
  end

  it { is_expected.to validate_presence_of(:author) }

  it { is_expected.to validate_presence_of(:content) }
  it { is_expected.to validate_length_of(:content).is_at_most(250) }

  it "is invalid when author has 14 chars" do
    comment.author = "a" * 14
    expect(comment).not_to be_valid
  end

  it "is valid when author has 15 chars" do
    comment.author = "a" * 15
    expect(comment).to be_valid
  end

  it "is invalid when author has only 1 visible char padded to 15 with spaces" do
    comment.author = (" " * 14) + "a"
    expect(comment).not_to be_valid
  end

  it "does not add minimum length error when author is blank", :aggregate_failures do
    comment.author = "   "
    comment.valid?

    expect(comment.errors[:author]).to include("can't be blank")
    expect(comment.errors[:author]).not_to include("is too short (minimum is 15 characters)")
  end

  it "is valid when content has 250 chars" do
    comment.content = "a" * 250
    expect(comment).to be_valid
  end

  it "is invalid when content has 251 chars" do
    comment.content = "a" * 251
    expect(comment).not_to be_valid
  end

  it "is invalid when content is empty" do
    comment.content = ""
    expect(comment).not_to be_valid
  end

  it "normalizes author by stripping outer spaces before save" do
    expect(normalized_comment.author).to eq("William Shakespeare")
  end

  it "normalizes content by stripping outer spaces before save" do
    expect(normalized_comment.content).to eq("Hello Turbo")
  end

  describe ".search" do
    let!(:shakespeare) { described_class.create!(author: "William Shakespeare", content: "Hello Turbo") }
    let!(:another) { described_class.create!(author: "Another Valid Author", content: "Other content") }

    it "includes matching author case-insensitively" do
      results = described_class.search("WILLIAM")
      expect(results).to include(shakespeare)
    end

    it "excludes non-matching authors when searching by author" do
      results = described_class.search("WILLIAM")
      expect(results).not_to include(another)
    end

    it "includes matching content case-insensitively" do
      results = described_class.search("hello")
      expect(results).to include(shakespeare)
    end

    it "excludes non-matching authors when searching by content" do
      results = described_class.search("hello")
      expect(results).not_to include(another)
    end

    it "returns all records when query is blank" do
      results = described_class.search("   ")
      expect(results).to include(shakespeare, another)
    end

    it "finds literal percent signs in text" do
      with_percent = described_class.create!(author: "100% Valid Author", content: "Percent sign")

      results = described_class.search("%")
      expect(results).to include(with_percent)
    end

    it "finds literal backslash + percent signs in text" do
      with_escaped_percent = described_class.create!(author: "Escaped \\% Author", content: "Escaped percent")

      results = described_class.search("\\%")
      expect(results).to include(with_escaped_percent)
    end

    it "finds literal underscores in text" do
      with_underscore = described_class.create!(author: "Team_Name Author", content: "Underscore sign")

      results = described_class.search("_")
      expect(results).to include(with_underscore)
    end

    it "finds dashes in text" do
      with_dash = described_class.create!(author: "Dash Valid Author", content: "Design-system update")

      results = described_class.search("-")
      expect(results).to include(with_dash)
    end

    it "trims leading/trailing spaces and keeps matching records" do
      results = described_class.search("  shakespeare  ")
      expect(results).to include(shakespeare)
    end

    it "trims leading/trailing spaces and excludes non-matching records" do
      results = described_class.search("  shakespeare  ")
      expect(results).not_to include(another)
    end
  end

  describe ".oldest_first" do
    it "orders comments by created_at ascending" do
      older = described_class.create!(author: "Older Valid Author", content: "Older")
      newer = described_class.create!(author: "Newer Valid Author", content: "Newer")

      older.update_column(:created_at, 2.days.ago)
      newer.update_column(:created_at, 1.day.ago)

      expect(described_class.oldest_first.pluck(:id)).to eq([ older.id, newer.id ])
    end
  end
end
