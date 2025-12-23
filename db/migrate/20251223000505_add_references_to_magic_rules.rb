class AddReferencesToMagicRules < ActiveRecord::Migration[8.1]
  def change
    add_column :magic_rules, :section_number, :string
  end
end
