class AddressesController < ApplicationController
  before_action :authenticate_user
  before_action :set_order

  def new
    @onitems = @order.item
  end

  def create
    cart = Cart.find_by(id: @order.cart_id, user_id: @current_user.id, item_id: @order.item_id)
    total = cart&.checkout_total
    unless total && total == @order.total_price
      flash[:notice] = "カートの内容または金額が変わりました。カートから注文し直してください"
      return redirect_to("/carts/index")
    end

    require 'payjp'
    Payjp.api_key = ENV["PAYJP_SECRET_KEY"]
    Payjp::Charge.create(amount: total, card: params['payjp-token'], currency: 'jpy')

    @address = Address.new(
      family_name: params[:family_name],
      given_name: params[:given_name],
      tel: params[:text],
      email: params[:email],
      postal_code: params[:postal_code],
      address_level1: params[:address_level1],
      address_level2: params[:address_level2],
      address_line1: params[:address_line1],
      address_line2: params[:address_line2],
      organization: params[:organization],
      order_id: @order.id,
      user_id: @order.user_id,
      item_id: @order.item_id,
      cart_id: @order.cart_id,
    )
    if @address.save
      flash[:notice] = "注文を確定しました"
      cart.destroy
      redirect_to("/")
    else
      flash[:notice] = "お届け先にエラーがあります"
      redirect_to("/addresses/#{@order.id}/new")
    end
  end

  private

  def set_order
    @order = Order.find_by(id: params[:id], user_id: @current_user.id)
    head :not_found unless @order
  end
end
