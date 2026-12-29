# frozen_string_literal: true

class CashiersController < ApplicationController
  before_action :login_required
  before_action :require_owner!

  def create
    unless current_entitlements.can_add_cashier?
      limit = current_entitlements.max_cashiers
      return redirect_to edit_current_user_path,
                         alert: "Tu plan actual permite hasta #{limit} #{limit == 1 ? 'cajero activo' : 'cajeros activos'}. Pasate a Plan Comercio para sumar más."
    end

    cashier = current_store.users.new(
      cashier_params.merge(
        role: "cashier",
        comercio: current_store.name
      )
    )

    if cashier.save
      redirect_to edit_current_user_path, notice: "Cajero #{cashier.nombre} (@#{cashier.username}) creado."
    else
      redirect_to edit_current_user_path, alert: cashier.errors.full_messages.to_sentence
    end
  end

  def reset_password
    cashier = find_store_cashier
    if params[:password].blank? || params[:password].length < 4
      return redirect_to edit_current_user_path, alert: "La nueva contraseña debe tener al menos 4 caracteres."
    end

    if cashier.update(password: params[:password], password_confirmation: params[:password])
      redirect_to edit_current_user_path, notice: "Contraseña de #{cashier.nombre} actualizada."
    else
      redirect_to edit_current_user_path, alert: cashier.errors.full_messages.to_sentence
    end
  end

  def destroy
    cashier = find_store_cashier
    cashier.update_columns(
      nombre: "Cajero dado de baja",
      username: "cajero-baja-#{cashier.id}-#{SecureRandom.hex(3)}",
      email: "baja-#{cashier.id}-#{SecureRandom.hex(3)}@anonimo.local",
      password_hash: nil,
      password_salt: nil,
      anonymized_at: Time.current,
      updated_at: Time.current
    )
    redirect_to edit_current_user_path, notice: "Acceso de cajero deshabilitado."
  end

  private

  def find_store_cashier
    current_store.users.where(role: "cashier", anonymized_at: nil).find(params[:id])
  end

  def cashier_params
    params.fetch(:cashier, {}).permit(:nombre, :username, :email, :password, :password_confirmation)
  end
end
