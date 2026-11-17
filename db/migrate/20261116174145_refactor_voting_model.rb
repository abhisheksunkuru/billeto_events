class RefactorVotingModel < ActiveRecord::Migration[8.1]
  def change
    remove_column :events, :upvotes_count, :integer, default: 0, null: false
    remove_column :events, :downvotes_count, :integer, default: 0, null: false

    create_table :event_vote_summaries do |t|
      t.references :event, null: false, foreign_key: true, index: { unique: true }
      t.integer :upvotes_count, default: 0, null: false
      t.integer :downvotes_count, default: 0, null: false
      t.integer :net_score, default: 0, null: false
      t.timestamps
    end

    create_table :processed_projections do |t|
      t.string :projection_name, null: false
      t.string :event_id, null: false
      t.timestamps
    end

    add_index :processed_projections, [:projection_name, :event_id], unique: true
  end
end
