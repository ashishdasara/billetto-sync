class Event < ApplicationRecord
  has_many :votes, dependent: :destroy
  has_one :event_vote_count, dependent: :destroy
  belongs_to :organizer
  belongs_to :organization

  validates :billetto_id, :object_type, :kind, :state, :title, :url, :branded_url,
            :image_link, :minimum_price_cents, :minimum_price_currency, :location_name,
            :category_name, presence: true
end
