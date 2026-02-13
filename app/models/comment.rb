class Comment < ApplicationRecord
  scope :oldest_first, -> { order(:created_at, :id) }
  scope :search, lambda { |query|
    normalized_query = query.to_s.strip.downcase
    if normalized_query.blank?
      all
    else
      q = "%#{sanitize_sql_like(normalized_query)}%"
      where("lower(author) LIKE :q ESCAPE '\\' OR lower(content) LIKE :q ESCAPE '\\'", q: q)
    end
  }

  before_validation :normalize_fields

  validates :author, presence: true
  validate :author_minimum_length_without_outer_spaces
  validates :content, presence: true, length: { maximum: 250 }

  private

  def normalize_fields
    self.author = author.to_s.strip
    self.content = content.to_s.strip
  end

  def author_minimum_length_without_outer_spaces
    normalized_author = author.to_s.strip
    return if normalized_author.empty?
    return if normalized_author.length >= 15

    errors.add(:author, "is too short (minimum is 15 characters)")
  end
end
