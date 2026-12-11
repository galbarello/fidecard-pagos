class UsersController < ApplicationController
  before_action :login_required, except: [ :new, :create ]

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)
    if @user.save
      session[:user_id] = @user.id
      redirect_to root_url, notice: "Thank you for signing up! You are now logged in."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    @user = current_user
  end

  def update
    @user = current_user
    if @user.update(user_params)
      redirect_to root_url, notice: "Your profile has been updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def user_params
    params.fetch(:user, {}).permit(
      :comercio, :nombre, :username, :email, :password, :password_confirmation
    )
  end
end
