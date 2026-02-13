class CreateComments < ActiveRecord::Migration[8.1]
  def change
    create_table :comments do |t|
      t.string :author, null: false
      t.text :content, null: false

      t.timestamps

      t.index :created_at
      t.check_constraint "length(trim(author)) >= 15", name: "comments_author_min_length"
      t.check_constraint "length(trim(content)) > 0", name: "comments_content_not_blank"
      t.check_constraint "length(content) <= 250", name: "comments_content_max_length"
    end
  end
end
