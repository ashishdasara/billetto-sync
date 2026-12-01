class CreateEventVoteCounts < ActiveRecord::Migration[8.0]
  def up
    create_table :event_vote_counts do |t|
      t.references :event, null: false, foreign_key: true, index: { unique: true }
      t.integer :up_count, null: false, default: 0
      t.integer :down_count, null: false, default: 0
      t.timestamps
    end
    add_check_constraint :event_vote_counts, "up_count >= 0 AND down_count >= 0", name: "event_vote_counts_nonnegative"
  end

  def down
    drop_table :event_vote_counts
  end
end
