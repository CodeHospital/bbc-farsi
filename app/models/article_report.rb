# A reader's anonymous report about an article, for editors to review. Reports
# never hide or change an article by themselves, however many arrive.
class ArticleReport < ApplicationRecord
  REASONS  = %w[inaccurate translation offensive spam copyright other].freeze
  STATUSES = %w[open resolved dismissed].freeze
  MAX_DETAILS_LENGTH = 500
  # Beyond this, further open reports on one article add nothing for editors.
  MAX_OPEN_PER_ARTICLE = 20

  belongs_to :article
  belongs_to :reviewer, class_name: "User", optional: true

  normalizes :details, with: ->(details) { details.to_s.strip.presence }

  validates :reason, inclusion: { in: REASONS }
  validates :status, inclusion: { in: STATUSES }
  validates :edition, inclusion: { in: %w[fa en] }
  validates :details, length: { maximum: MAX_DETAILS_LENGTH }

  scope :open, -> { where(status: "open") }

  def self.full_for?(article) = open.where(article:).count >= MAX_OPEN_PER_ARTICLE

  def review!(status, reviewer:) = update!(status:, reviewer:, reviewed_at: Time.current)
end
