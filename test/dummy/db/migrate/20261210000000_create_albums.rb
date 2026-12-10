class CreateAlbums < ActiveRecord::Migration[8.1]
  def change
    create_table :albums, id: :uuid do |t|
      t.string :title, null: false

      t.timestamps
    end
  end
end
