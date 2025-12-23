class CreateMagicRules < ActiveRecord::Migration[8.1]
  def change
    create_table :magic_rules do |t|
      t.text :content
      t.string :rule_number
      t.string :section_header
      t.vector :embedding, limit: 1536
      
      t.timestamps
    end
    
    add_index :magic_rules, :embedding, using: :hnsw, opclass: :vector_cosine_ops
  end
end