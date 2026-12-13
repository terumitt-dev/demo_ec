class OrdersController < ApplicationController
  before_action :authenticate_user
  before_action :set_cart, only: [:new, :create]
  
  def show
    if @address = Address.where(user_id: @current_user)
       @buyitem = Item.joins(:addresses).where(addresses: {user_id: @current_user})
       @buyorder = Order.joins(:addresses).where(addresses: {user_id: @current_user})
    end
    if @address.empty?
       flash[:notice] = "注文履歴がありません"
       redirect_to("/")
    end
  end
  
  def new
    @order = Order.new
    @onitems = @cart.item
  end

  def create
    total = @cart.checkout_total
    unless total
      flash[:notice] = "カートの内容を確認してください"
      return redirect_to("/carts/index")
    end

    order = Order.new(user_id: @current_user.id, item_id: @cart.item_id,
                      total_price: total, cart_id: @cart.id)
    if order.save
      flash[:notice] = "注文内容の確認"
      redirect_to("/addresses/#{order.id}/new")
    else
      flash[:notice] = "内容にエラーがあります"
      redirect_to("/")
    end
  end

  private

  def set_cart
    @cart = Cart.find_by(id: params[:id], user_id: @current_user.id)
    head :not_found unless @cart
  end
end
