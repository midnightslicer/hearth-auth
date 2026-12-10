ActiveRecord::Schema[8.0].define do
  create_table :groups do |t|
    t.string :name, null: false
    t.timestamps
  end

  create_table :users do |t|
    t.string :display_name
    t.string :color
    t.boolean :admin, null: false, default: false
    t.timestamps
  end

  create_table :memberships do |t|
    t.references :user, null: false
    t.references :group, null: false
    t.timestamps
  end

  create_table :invitations do |t|
    t.references :group
    t.integer :invited_by_id
    t.string :email
    t.string :note
    t.string :token, null: false
    t.datetime :expires_at, null: false
    t.datetime :accepted_at
    t.timestamps
  end
end
