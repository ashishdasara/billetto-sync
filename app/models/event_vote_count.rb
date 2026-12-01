class EventVoteCount < ApplicationRecord
  belongs_to :event

  validates :up_count, :down_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
