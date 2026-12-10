class ApplicationController < ActionController::Base
  include HearthAuth::SetupGate

  before_action :set_current_context

  private

  # Like the apps' own: looks up current_user on every request.
  def set_current_context
    @current_context = current_user
  end
end
