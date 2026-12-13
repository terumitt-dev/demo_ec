require "test_helper"
require "payjp"

class CheckoutAuthorizationTest < ActionDispatch::IntegrationTest
  self.fixture_table_names = []

  setup do
    @buyer = User.create!(name: "Buyer", email: "buyer@example.test", password: "buyer-password")
    @other = User.create!(name: "Other", email: "other@example.test", password: "other-password")
    @item = Item.create!(name: "Item", content: "Description", price: 400, user_id: @other.id)
    @cart = Cart.create!(user_id: @buyer.id, item: @item, quantity: 2)
  end

  test "checkout requires login" do
    get "/carts/index"
    assert_redirected_to "/login"
    get "/orders/show"
    assert_redirected_to "/login"
  end

  test "checkout resources are scoped to their owner" do
    order = create_order(800)
    log_in(@other, "other-password")

    get "/carts/#{@cart.id}/edit"
    assert_response :not_found
    assert_no_difference "Cart.count" do
      post "/carts/#{@cart.id}/destroy"
      assert_response :not_found
    end
    assert_no_difference "Order.count" do
      post "/orders/#{@cart.id}/create"
      assert_response :not_found
    end
    get "/addresses/#{order.id}/new"
    assert_response :not_found
    post "/addresses/#{order.id}/create"
    assert_response :not_found
  end

  test "account editing requires ownership" do
    log_in(@other, "other-password")
    get "/users/#{@buyer.id}/edit"
    assert_redirected_to "/items/index"
    post "/users/#{@buyer.id}/update", params: {name: "Changed"}
    assert_redirected_to "/items/index"
    assert_equal "Buyer", @buyer.reload.name
  end

  test "checkout uses the server total and preserves the buyer's payment flow" do
    log_in(@buyer, "buyer-password")
    assert_difference "Order.count", 1 do
      post "/orders/#{@cart.id}/create", params: {total_price: 1}
    end
    order = Order.find_by!(cart_id: @cart.id)
    assert_equal 800, order.total_price
    assert_redirected_to "/addresses/#{order.id}/new"

    charge = ->(options) { assert_equal({amount: 800, card: "test-token", currency: "jpy"}, options) }
    with_charge_stub(charge) do
      assert_difference "Address.count", 1 do
        post "/addresses/#{order.id}/create", params: {"payjp-token" => "test-token"}
      end
    end
    assert_redirected_to "/"
    assert_not Cart.exists?(@cart.id)
  end

  test "a stale total returns to the cart before payment" do
    order = create_order(800)
    @cart.update!(quantity: 1)
    log_in(@buyer, "buyer-password")
    with_charge_stub(->(*) { flunk "Payment must wait for a new order" }) do
      post "/addresses/#{order.id}/create"
    end
    assert_redirected_to "/carts/index"
  end

  private

  def with_charge_stub(replacement)
    original = Payjp::Charge.method(:create)
    Payjp::Charge.define_singleton_method(:create) { |*args| replacement.call(*args) }
    yield
  ensure
    Payjp::Charge.define_singleton_method(:create, original)
  end

  def create_order(total)
    Order.create!(user_id: @buyer.id, item: @item, cart_id: @cart.id, total_price: total)
  end

  def log_in(user, password)
    post "/login", params: {email: user.email, password: password}
    assert_redirected_to "/"
  end
end
