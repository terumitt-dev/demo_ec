class Cart < ApplicationRecord
  belongs_to :item
  
  validates :user_id, {presence: true}
  validates :item_id, {presence: true}
  validates :quantity, numericality: { only_integer: true, greater_than: 0 }

  def checkout_total
    price = item&.price
    return unless price&.positive? && quantity&.positive?

    price * quantity
  end
  
end
